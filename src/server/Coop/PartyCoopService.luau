--!strict
-- Solo-default + optional 2-4 player Co-op Party service with invite/join, shared build toggle, and timed modes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local CoopModesRunner = require((script.Parent :: Instance):WaitForChild("CoopModesRunner") :: ModuleScript)
local StuntRematchService = require(((script.Parent :: Instance).Parent :: Instance):WaitForChild("Combat"):WaitForChild("StuntRematchService") :: ModuleScript)

export type PartyCoopDeps = {
	DummySpawner: { SpawnDummy: (string, CFrame?, string?) -> Model?, DespawnDummy: (Model) -> (), GetActiveDummies: () -> { Model } }?,
	NpcBrain: { TriggerAggro: (Model, Instance) -> () }?,
	ProvocationService: { EmitBark: (Model, string, string?) -> () }?,
	AwardCash: ((Player, number, string?) -> ())?,
	StuntClipboard: { [string]: any }?, ProfileService: { [string]: any }?,
}
type PartyRecord = { Id: string, HostUserId: number, Members: { number }, CoopBuildEnabled: boolean }

local RATE_LIMIT_SEC = 0.4
local PartyCoopService = {}
local depsRef: PartyCoopDeps = {}
local parties: { [string]: PartyRecord } = {}
local playerPartyId: { [number]: string } = {}
local pendingInvites: { [number]: string } = {}
local soloCoopBuild: { [number]: boolean } = {}
local rateLimits: { [Player]: number } = {}
local partySeq, lastSyncAt, initialized = 0, 0, false

local function toast(p: Player, msg: string, accent: "Info" | "Reward" | "Alert") Remotes.get(Remotes.Names.ToastEvent):FireClient(p, msg, accent) end
local function toastParty(party: PartyRecord, msg: string, accent: "Info" | "Reward" | "Alert")
	for _, uid in party.Members do local p = Players:GetPlayerByUserId(uid); if p then toast(p, msg, accent) end end
end
local function awardCash(player: Player, amount: number, reason: string?)
	if amount <= 0 then return end
	if depsRef.AwardCash then depsRef.AwardCash(player, amount, reason)
	elseif depsRef.StuntClipboard and type(depsRef.StuntClipboard.AddCash) == "function" then depsRef.StuntClipboard.AddCash(player, amount, reason)
	elseif depsRef.ProfileService and type(depsRef.ProfileService.AddCash) == "function" then depsRef.ProfileService.AddCash(player, amount) end
end
local function refreshWorkspaceCoopBuild(preferred: boolean?)
	if preferred ~= nil then workspace:SetAttribute("CoopBuildEnabled", preferred); return end
	local on = false
	for _, party in parties do if party.CoopBuildEnabled then on = true; break end end
	if not on then for _, flag in soloCoopBuild do if flag then on = true; break end end end
	workspace:SetAttribute("CoopBuildEnabled", on)
end
local function getPartyOf(player: Player): PartyRecord?
	local pid = playerPartyId[player.UserId]; return if pid then parties[pid] else nil
end
local function syncAll()
	lastSyncAt = os.clock()
	local remote = Remotes.get(Remotes.Names.CoopStateSync)
	for _, p in Players:GetPlayers() do remote:FireClient(p, PartyCoopService.GetSnapshotForPlayer(p)) end
end
local function createPartyFor(host: Player): PartyRecord
	partySeq += 1
	local id = "Party_" .. tostring(partySeq)
	local party: PartyRecord = { Id = id, HostUserId = host.UserId, Members = { host.UserId }, CoopBuildEnabled = true }
	parties[id], playerPartyId[host.UserId] = party, id
	refreshWorkspaceCoopBuild(true); return party
end
local function removeMember(userId: number, silent: boolean?)
	local pid = playerPartyId[userId]
	if not pid then return end
	playerPartyId[userId] = nil
	local party = parties[pid]
	if not party then return end
	local idx = table.find(party.Members, userId)
	if idx then table.remove(party.Members, idx) end
	if #party.Members == 0 then
		parties[pid] = nil
		for targetUid, invPid in pendingInvites do if invPid == pid then pendingInvites[targetUid] = nil end end
	else
		if party.HostUserId == userId then
			party.HostUserId = party.Members[1]
			local newHost = Players:GetPlayerByUserId(party.HostUserId)
			if newHost and not silent then toast(newHost, "You are now the Co-op Party Host!", "Info") end
		end
		if not silent then toastParty(party, "A player left the Co-op Party.", "Info") end
	end
	refreshWorkspaceCoopBuild(nil)
end
local function findOpenParty(excludeId: string?): PartyRecord?
	local cap = GameConfig.Coop.MaxPartySize
	for id, party in parties do if id ~= excludeId and #party.Members < cap then return party end end
	return nil
end
local function buildModeDeps(starter: Player): CoopModesRunner.ModeDeps
	local startPartyId = playerPartyId[starter.UserId]
	return {
		DummySpawner = depsRef.DummySpawner, NpcBrain = depsRef.NpcBrain,
		ProvocationService = depsRef.ProvocationService, AwardCash = awardCash,
		GetParticipants = function(): { Player }
			local out: { Player } = {}
			if startPartyId and parties[startPartyId] then
				for _, uid in parties[startPartyId].Members do local p = Players:GetPlayerByUserId(uid); if p then table.insert(out, p) end end
			elseif starter.Parent then table.insert(out, starter) end
			return if #out > 0 then out else Players:GetPlayers()
		end,
		OnStateChanged = function() if os.clock() - lastSyncAt >= 0.2 then syncAll() end end,
		OnModeEnded = function(_mode: Types.CoopModeId) syncAll() end,
	}
end
local function canControlMode(player: Player): boolean
	local party = getPartyOf(player)
	if party and party.HostUserId ~= player.UserId then toast(player, "Only the Party Host can control timed modes.", "Info"); return false end
	return true
end

local function handleAction(player: Player, action: unknown, payload: unknown)
	if type(action) ~= "string" or (payload ~= nil and type(payload) ~= "table") then return end
	local now = os.clock()
	if now - (rateLimits[player] or 0) < RATE_LIMIT_SEC then return end
	rateLimits[player] = now
	local data = (if type(payload) == "table" then payload else {}) :: { [string]: any }
	local maxSize = GameConfig.Coop.MaxPartySize

	if action == "CreateParty" then
		if getPartyOf(player) then toast(player, "You are already in a Co-op Party.", "Info")
		else createPartyFor(player); toast(player, "Co-op Party created! Invite up to 3 friends.", "Reward") end
		syncAll()
	elseif action == "InvitePlayer" then
		local tid = data.TargetUserId
		if type(tid) ~= "number" or tid ~= tid or math.abs(tid) == math.huge or tid ~= math.floor(tid) or tid == player.UserId then return end
		local target = Players:GetPlayerByUserId(tid)
		if not target then toast(player, "Player is no longer online.", "Info"); return end
		local party = getPartyOf(player) or createPartyFor(player)
		if party.HostUserId ~= player.UserId then toast(player, "Only the Party Host can invite players.", "Info"); return end
		if #party.Members >= maxSize then toast(player, "Party is full (max 4 players).", "Info"); return end
		if table.find(party.Members, tid) then toast(player, target.Name .. " is already in your party.", "Info"); return end
		pendingInvites[tid] = party.Id
		toast(target, string.format("%s invited you to Co-op Party! Click Join Party.", player.Name), "Info")
		toast(player, string.format("Invited %s to your Co-op Party!", target.Name), "Info")
		syncAll()
	elseif action == "JoinParty" then
		local reqId = if type(data.PartyId) == "string" and #data.PartyId <= 48 then data.PartyId else nil
		local curId, invId = playerPartyId[player.UserId], pendingInvites[player.UserId]
		local target = if reqId then parties[reqId] else ((if invId then parties[invId] else nil) or findOpenParty(curId))
		if not target or target.Id == curId then toast(player, "No open Co-op Party available to join.", "Info"); return end
		if #target.Members >= maxSize then toast(player, "That Co-op Party is full.", "Info"); return end
		if curId then removeMember(player.UserId, true) end
		table.insert(target.Members, player.UserId); playerPartyId[player.UserId] = target.Id; pendingInvites[player.UserId] = nil
		toastParty(target, string.format("%s joined the Co-op Party! (%d/%d)", player.Name, #target.Members, maxSize), "Reward"); syncAll()
	elseif action == "LeaveParty" then
		if not getPartyOf(player) then toast(player, "You are already in Solo mode.", "Info"); return end
		removeMember(player.UserId, false); toast(player, "Returned to Solo sandbox mode.", "Info"); syncAll()
	elseif action == "ToggleCoopBuild" then
		local party = getPartyOf(player)
		if party then
			if party.HostUserId ~= player.UserId then toast(player, "Only the Party Host can toggle Co-op Build.", "Info"); return end
			party.CoopBuildEnabled = not party.CoopBuildEnabled; refreshWorkspaceCoopBuild(party.CoopBuildEnabled)
			toastParty(party, "Co-op Trap Building: " .. (if party.CoopBuildEnabled then "ON" else "OFF"), "Info")
		else
			local nextState = not (soloCoopBuild[player.UserId] == true)
			soloCoopBuild[player.UserId] = nextState; refreshWorkspaceCoopBuild(nextState)
			toast(player, "Shared Trap Building: " .. (if nextState then "ON" else "OFF"), "Info")
		end
		syncAll()
	elseif action == "StartFactionWars" and canControlMode(player) then CoopModesRunner.StartFactionWars(buildModeDeps(player)); syncAll()
	elseif action == "StartScoreAttack" and canControlMode(player) then CoopModesRunner.StartScoreAttack(buildModeDeps(player)); syncAll()
	elseif action == "StopMode" and canControlMode(player) then
		if CoopModesRunner.GetModeState().ActiveMode ~= "FreeRoam" then
			CoopModesRunner.StopActiveMode()
			Remotes.get(Remotes.Names.ToastEvent):FireAllClients("Returned to Free Roam sandbox.", "Info")
		end
		syncAll()
	elseif action == "TriggerStuntRematch" or action == "CancelStuntRematch" then
		StuntRematchService.HandleAction(player, action, data)
	end
end
function PartyCoopService.GetPartyMemberUserIds(player: Player): { number }
	local party = getPartyOf(player); return if party then table.clone(party.Members) else { player.UserId }
end
function PartyCoopService.CanCoopBuild(player: Player): boolean
	local party = getPartyOf(player); return if party then party.CoopBuildEnabled else soloCoopBuild[player.UserId] == true
end
function PartyCoopService.RecordChaosScore(player: Player?, points: number)
	CoopModesRunner.RecordScoreEvent(player, points)
	if CoopModesRunner.GetModeState().ActiveMode == "ScoreAttack" and os.clock() - lastSyncAt >= 0.25 then syncAll() end
end

function PartyCoopService.GetSnapshotForPlayer(player: Player): Types.CoopStateSnapshot
	local party, mode = getPartyOf(player), CoopModesRunner.GetModeState()
	local members: { Types.PartyMemberInfo }, online: { { UserId: number, Name: string } } = {}, {}
	if party then
		for _, uid in party.Members do
			local p = Players:GetPlayerByUserId(uid)
			table.insert(members, { UserId = uid, Name = if p then p.Name else "Player", Score = mode.PlayerScores[uid] or 0 })
		end
	else table.insert(members, { UserId = player.UserId, Name = player.Name, Score = mode.PlayerScores[player.UserId] or 0 }) end
	for _, p in Players:GetPlayers() do if p ~= player then table.insert(online, { UserId = p.UserId, Name = p.Name }) end end
	return {
		PartyId = if party then party.Id else nil, HostUserId = if party then party.HostUserId else nil,
		Members = members, CoopBuildEnabled = PartyCoopService.CanCoopBuild(player), ActiveMode = mode.ActiveMode,
		ModeTimeRemainingSec = mode.TimeRemainingSec, FactionScores = mode.FactionScores, OnlinePlayers = online,
	}
end

function PartyCoopService.Init(deps: PartyCoopDeps?)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	workspace:SetAttribute("CoopBuildEnabled", false)
	Remotes.get(Remotes.Names.RequestCoopAction).OnServerEvent:Connect(handleAction)
	Players.PlayerAdded:Connect(function() task.defer(syncAll) end)
	Players.PlayerRemoving:Connect(function(p: Player)
		rateLimits[p], soloCoopBuild[p.UserId], pendingInvites[p.UserId] = nil, nil, nil
		removeMember(p.UserId, false); task.defer(syncAll)
	end)
	task.spawn(function()
		while task.wait(1) do
			if CoopModesRunner.GetModeState().ActiveMode ~= "FreeRoam" and os.clock() - lastSyncAt >= 0.95 then syncAll() end
		end
	end)
	syncAll()
end

return PartyCoopService
