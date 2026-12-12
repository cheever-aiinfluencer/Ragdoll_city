--!strict
-- Runs optional timed city modes (NPC Faction Wars & 60s Chaos Score Attack) for Solo or 2-4 player Co-op.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)

export type ModeDeps = {
	DummySpawner: { SpawnDummy: (string, CFrame?, string?) -> Model?, DespawnDummy: (Model) -> (), GetActiveDummies: () -> { Model } }?,
	NpcBrain: { TriggerAggro: (Model, Instance) -> () }?,
	ProvocationService: { EmitBark: (Model, string, string?) -> () }?,
	AwardCash: ((Player, number, string?) -> ())?, GetParticipants: (() -> { Player })?,
	OnStateChanged: (() -> ())?, OnModeEnded: ((Types.CoopModeId) -> ())?,
}
export type ModeState = {
	ActiveMode: Types.CoopModeId, TimeRemainingSec: number,
	FactionScores: { Hotheads: number, Cops: number }?, PlayerScores: { [number]: number },
}

local PAIR_SEC, DOWN_CD, FACTION_BONUS = 1.8, 2.2, 200
local COLOR_HOTHEAD, COLOR_COP = Color3.fromRGB(235, 65, 55), Color3.fromRGB(60, 145, 255)
local WEST_SPAWNS = { Vector3.new(-30, 3.2, -8), Vector3.new(-24, 3.2, -2), Vector3.new(-24, 3.2, 4), Vector3.new(-30, 3.2, 10) }
local EAST_SPAWNS = { Vector3.new(30, 3.2, -8), Vector3.new(24, 3.2, -2), Vector3.new(24, 3.2, 4), Vector3.new(30, 3.2, 10) }
local HOTHEAD_BARKS = { "Main Street belongs to the Hotheads!", "Badge boys gonna fly tonight!", "Bring the whole precinct!", "Time to ragdoll some uniforms!" }
local COP_BARKS = { "Hotheads! Hit the pavement!", "All units, clear the block!", "Official turf citation incoming!", "You call that a brawl? Watch this!" }

local CoopModesRunner = {}
local activeMode: Types.CoopModeId = "FreeRoam"
local timeRemainingSec, activeSessionId = 0, 0
local factionScores: { Hotheads: number, Cops: number }? = nil
local playerScores: { [number]: number } = {}
local activeCleanup: (() -> ())? = nil
local activeDeps: ModeDeps = {}

local function toastAll(msg: string, accent: "Info" | "Reward" | "Alert") Remotes.get(Remotes.Names.ToastEvent):FireAllClients(msg, accent) end
local function getParticipants(deps: ModeDeps): { Player }
	local list = if deps.GetParticipants then deps.GetParticipants() else {}
	return if #list > 0 then list else Players:GetPlayers()
end
local function scoreToCash(score: number): number return math.clamp(math.floor(score * GameConfig.Coop.ScoreAttackCashPerPoint), 50, 600) end
local function setFactionVisual(model: Model, team: ("Hotheads" | "Cops")?)
	if not model.Parent then return end
	model:SetAttribute("FactionTeam", team)
	local old = model:FindFirstChild("FactionHighlight")
	if old then old:Destroy() end
	if not team then return end
	local hl = Instance.new("Highlight")
	local col = if team == "Hotheads" then COLOR_HOTHEAD else COLOR_COP
	hl.Name, hl.FillColor, hl.OutlineColor = "FactionHighlight", col, col
	hl.FillTransparency, hl.OutlineTransparency, hl.DepthMode, hl.Parent = 0.85, 0.15, Enum.HighlightDepthMode.Occluded, model
end
local function readyFighters(list: { Model }): { Model }
	local out: { Model } = {}
	for _, m in list do if m.Parent and m:GetAttribute("IsRagdolled") ~= true and m:GetAttribute("IsGrabbed") ~= true then table.insert(out, m) end end
	return out
end
local function fillSquad(deps: ModeDeps, arch: string, offsets: { Vector3 }, list: { Model }, extra: { Model }, target: number)
	if not deps.DummySpawner then return end
	local c = WorldAnchors.Street.Center
	while #list < target do
		local pos = c + offsets[(#list % #offsets) + 1]
		local m = deps.DummySpawner.SpawnDummy(arch, CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z)), "Street")
		if not m then break end
		table.insert(list, m); table.insert(extra, m)
	end
end
local function beginSession(mode: Types.CoopModeId, dur: number, deps: ModeDeps): number
	CoopModesRunner.StopActiveMode()
	activeSessionId += 1; activeDeps, activeMode, timeRemainingSec = deps, mode, dur
	factionScores = if mode == "FactionWars" then { Hotheads = 0, Cops = 0 } else nil
	table.clear(playerScores); return activeSessionId
end
local function endSession(mySession: number, endedMode: Types.CoopModeId, deps: ModeDeps)
	if activeSessionId ~= mySession then return end
	activeSessionId += 1; activeCleanup, activeMode, timeRemainingSec, factionScores = nil, "FreeRoam", 0, nil
	table.clear(playerScores)
	if deps.OnModeEnded then deps.OnModeEnded(endedMode) end
	if deps.OnStateChanged then deps.OnStateChanged() end
end
local function runTimedLoop(mySession: number, dur: number, deps: ModeDeps, onTick: ((number) -> ())?, onComplete: () -> ())
	task.spawn(function()
		local endAt = os.clock() + dur
		while activeSessionId == mySession do
			local now = os.clock()
			if now >= endAt then break end
			local rem = math.max(0, math.ceil(endAt - now))
			if rem ~= timeRemainingSec then timeRemainingSec = rem; if deps.OnStateChanged then deps.OnStateChanged() end end
			if onTick then onTick(now) end
			task.wait(0.25)
		end
		if activeSessionId == mySession then onComplete() end
	end)
end

local function cleanupList(list: { Model }) for _, m in list do setFactionVisual(m, nil) end end
local function cleanupConns(conns: { RBXScriptConnection }) for _, c in conns do c:Disconnect() end; table.clear(conns) end

function CoopModesRunner.StopActiveMode()
	if activeCleanup then local fn = activeCleanup; activeCleanup = nil; fn()
	else activeSessionId += 1; activeMode, timeRemainingSec, factionScores = "FreeRoam", 0, nil; table.clear(playerScores) end
end

function CoopModesRunner.StartFactionWars(deps: ModeDeps): () -> ()
	local dur, target = GameConfig.Coop.FactionWarsDurationSec, GameConfig.Coop.FactionTargetPerSide
	local mySession = beginSession("FactionWars", dur, deps)
	local hotheads: { Model }, cops: { Model }, extra: { Model } = {}, {}, {}
	local conns: { RBXScriptConnection }, lastDown: { [Model]: number } = {}, {}
	local cleaned = false

	local function bindTeam(model: Model, team: "Hotheads" | "Cops")
		setFactionVisual(model, team)
		local function onDowned()
			if activeSessionId ~= mySession or not factionScores then return end
			if model:GetAttribute("IsRagdolled") ~= true and model:GetAttribute("Mood") ~= "Downed" then return end
			local now = os.clock()
			if now - (lastDown[model] or 0) < DOWN_CD then return end
			lastDown[model] = now
			if team == "Hotheads" then factionScores.Cops += 1 else factionScores.Hotheads += 1 end
			if deps.OnStateChanged then deps.OnStateChanged() end
		end
		table.insert(conns, model:GetAttributeChangedSignal("IsRagdolled"):Connect(onDowned))
		table.insert(conns, model:GetAttributeChangedSignal("Mood"):Connect(onDowned))
	end

	if deps.DummySpawner then
		for _, m in deps.DummySpawner.GetActiveDummies() do
			if m.Parent and m:GetAttribute("Zone") == "Street" then
				local arch = m:GetAttribute("Archetype")
				if arch == "Hothead" and #hotheads < target then table.insert(hotheads, m)
				elseif arch == "Cop" and #cops < target then table.insert(cops, m) end
			end
		end
		fillSquad(deps, "Hothead", WEST_SPAWNS, hotheads, extra, target)
		fillSquad(deps, "Cop", EAST_SPAWNS, cops, extra, target)
	end
	for _, m in hotheads do bindTeam(m, "Hotheads") end
	for _, m in cops do bindTeam(m, "Cops") end
	toastAll("FACTION WARS! Hotheads (Red) vs Cops (Blue) — 75s!", "Alert")
	if deps.OnStateChanged then deps.OnStateChanged() end

	local function cleanup()
		if cleaned then return end
		cleaned = true
		cleanupConns(conns); cleanupList(hotheads); cleanupList(cops)
		if deps.DummySpawner then for _, m in extra do if m.Parent then deps.DummySpawner.DespawnDummy(m) end end end
		endSession(mySession, "FactionWars", deps)
	end
	activeCleanup = cleanup
	local nextPairAt = 0
	runTimedLoop(mySession, dur, deps, function(now: number)
		if now < nextPairAt then return end
		nextPairAt = now + PAIR_SEC
		local ah, ac = readyFighters(hotheads), readyFighters(cops)
		if deps.NpcBrain and #ah > 0 and #ac > 0 then
			for i, h in ah do deps.NpcBrain.TriggerAggro(h, ac[((i - 1) % #ac) + 1]) end
			for i, c in ac do deps.NpcBrain.TriggerAggro(c, ah[((i - 1) % #ah) + 1]) end
		end
		if deps.ProvocationService then
			if #ah > 0 then deps.ProvocationService.EmitBark(ah[math.random(1, #ah)], "FightStart", HOTHEAD_BARKS[math.random(1, #HOTHEAD_BARKS)]) end
			if #ac > 0 then deps.ProvocationService.EmitBark(ac[math.random(1, #ac)], "Cop", COP_BARKS[math.random(1, #COP_BARKS)]) end
		end
	end, function()
		local hs, cs = if factionScores then factionScores.Hotheads else 0, if factionScores then factionScores.Cops else 0
		local win = if hs > cs then "HOTHEADS WIN" elseif cs > hs then "COPS WIN" else "FACTION WARS TIE"
		toastAll(string.format("%s! (%d - %d) +$%d Bonus!", win, hs, cs, FACTION_BONUS), "Reward")
		if deps.AwardCash then for _, p in getParticipants(deps) do deps.AwardCash(p, FACTION_BONUS, "Faction Wars") end end
		cleanup()
	end)
	return cleanup
end

function CoopModesRunner.StartScoreAttack(deps: ModeDeps): () -> ()
	local dur = GameConfig.Coop.ScoreAttackDurationSec
	local mySession = beginSession("ScoreAttack", dur, deps)
	for _, p in getParticipants(deps) do playerScores[p.UserId] = 0 end
	toastAll("60s CHAOS SCORE ATTACK! Stunts, fractures & breaches score points!", "Alert")
	if deps.OnStateChanged then deps.OnStateChanged() end

	local cleaned = false
	local function cleanup() if not cleaned then cleaned = true; endSession(mySession, "ScoreAttack", deps) end end
	activeCleanup = cleanup
	runTimedLoop(mySession, dur, deps, nil, function()
		local participants, topName, topScore, total = getParticipants(deps), "Nobody", -1, 0
		for _, p in participants do
			local s = playerScores[p.UserId] or 0
			total += s
			if s > topScore then topScore, topName = s, p.Name end
			if deps.AwardCash then deps.AwardCash(p, scoreToCash(s), "Score Attack") end
		end
		local best = math.max(0, topScore)
		toastAll(if #participants <= 1 then string.format("SCORE ATTACK DONE! %d pts (+$%d)!", best, scoreToCash(best))
			else string.format("SCORE ATTACK OVER! MVP: %s (%d pts) | Team: %d pts!", topName, best, total), "Reward")
		cleanup()
	end)
	return cleanup
end

function CoopModesRunner.RecordScoreEvent(player: Player?, points: number)
	if activeMode ~= "ScoreAttack" or not player or type(points) ~= "number" or points ~= points or math.abs(points) == math.huge then return end
	local add = math.floor(points)
	if add <= 0 then return end
	playerScores[player.UserId] = (playerScores[player.UserId] or 0) + add
	if activeDeps.OnStateChanged then activeDeps.OnStateChanged() end
end

function CoopModesRunner.GetModeState(): ModeState
	local copy: { [number]: number } = table.clone(playerScores)
	return { ActiveMode = activeMode, TimeRemainingSec = timeRemainingSec, PlayerScores = copy,
		FactionScores = if factionScores then { Hotheads = factionScores.Hotheads, Cops = factionScores.Cops } else nil }
end

return CoopModesRunner
