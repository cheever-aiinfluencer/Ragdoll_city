--!strict
-- Server-authoritative Creator Admin Service (Events & World, Players & Testing, Spawner & Chaos).
-- Strict creator-only / Solo-Studio authorization, rate limiting, clamping, and sanitized broadcasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[CreatorAdminService] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local FighterMoves = require(Shared:WaitForChild("FighterMoves", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)

export type AdminDeps = {
	ChaosBreachService: any?, SandboxRulesService: any?, WorldResetService: any?,
	ProfileService: any?, ProgressionAndCrates: any?, StuntClipboard: any?,
	FighterMovesService: any?, WantedEscalationService: any?,
	VehicleFactory: any?, DummySpawner: any?, RagdollRig: any?, LimbDamage: any?,
}

local ADMIN_USER_IDS: { [number]: boolean } = {}
local VALID_VEHICLES: { [string]: boolean } = { MuscleCar = true, SuperCar = true, CitySedan = true, Lowrider = true, ArmoredSUV = true, PoliceCruiser = true, SwatVan = true }
local VALID_NPCS: { [string]: boolean } = { Hothead = true, Coward = true, Medic = true, Cop = true }
local VALID_SCOPES: { [string]: boolean } = { Street = true, Lab = true, All = true }
local VALID_HOSTILITY: { [string]: boolean } = { Peaceful = true, Normal = true, Aggressive = true, Riot = true }
local MAX_CASH_GRANT, MAX_XP_GRANT, MAX_ANNOUNCE_LEN = 50000, 2000, 80

local CreatorAdminService = {}
local deps: AdminDeps = {}
local lastActionAt: { [Player]: number }, lastAnnounceAt: { [Player]: number } = {}, {}
local initialized = false

local function isFiniteNumber(v: unknown): boolean return type(v) == "number" and v == v and math.abs(v) ~= math.huge end
local function toast(p: Player, msg: string, accent: "Info" | "Reward" | "Alert") Remotes.get(Remotes.Names.ToastEvent):FireClient(p, msg, accent) end
local function isCreatorUserId(userId: number): boolean return game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and userId == game.CreatorId end

function CreatorAdminService.IsAuthorized(player: Player): (boolean, string)
	if not player or player.Parent ~= Players then return false, "Disconnected" end
	if ADMIN_USER_IDS[player.UserId] == true then return true, "Whitelist" end
	if isCreatorUserId(player.UserId) then return true, "Creator" end
	if RunService:IsStudio() and #Players:GetPlayers() <= 1 then return true, "Solo Studio" end
	return false, "Creator access required"
end

function CreatorAdminService.SanitizeText(raw: unknown): string?
	if type(raw) ~= "string" then return nil end
	local cleaned = string.gsub(raw, "[%c]", " ")
	cleaned = string.gsub(cleaned, "%s+", " ")
	cleaned = string.match(cleaned, "^%s*(.-)%s*$") or ""
	if cleaned == "" then return nil end
	if #cleaned > MAX_ANNOUNCE_LEN then cleaned = string.sub(cleaned, 1, MAX_ANNOUNCE_LEN) end
	return cleaned
end

local function filterBroadcast(sender: Player, text: string): string
	if RunService:IsStudio() then return text end
	local ok, res = pcall(function()
		local f = TextService:FilterStringAsync(text, sender.UserId)
		return f:GetNonChatStringForBroadcastAsync()
	end)
	return if ok and type(res) == "string" and res ~= "" then res else text
end

local function resolveTarget(actor: Player, payload: { [string]: any }): Player?
	local rawId = payload.TargetUserId
	if rawId == nil then return actor end
	if not isFiniteNumber(rawId) then return nil end
	return Players:GetPlayerByUserId(math.floor(rawId :: number))
end

local function getAheadCFrame(player: Player, dist: number, yOffset: number): CFrame
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local dir = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
		local pos = root.Position + dir * dist + Vector3.new(0, yOffset, 0)
		return CFrame.lookAlong(pos, dir)
	end
	return CFrame.new(0, 5 + yOffset, 0)
end

local function handleEventsTab(player: Player, action: string, payload: { [string]: any }): (boolean, string)
	if action == "TriggerBreach" then
		local id = payload.BreachId
		if type(id) ~= "string" or (GameConfig.Breaches.Catalog :: { [string]: any })[id] == nil then
			return false, "Invalid breach id"
		end
		if not deps.ChaosBreachService or not deps.ChaosBreachService.TriggerBreach(id, player) then
			return false, "Wait for active breach to finish (or Stop it first)"
		end
		return true, "Triggered " .. id
	elseif action == "StopBreach" then
		if deps.ChaosBreachService then deps.ChaosBreachService.StopActiveBreach() end
		return true, "Active breach stopped"
	elseif action == "MoneyRain" then
		for _, p in Players:GetPlayers() do
			local pos = if p.Character then p.Character:GetPivot().Position + Vector3.yAxis * 7 else nil
			if deps.ProgressionAndCrates then deps.ProgressionAndCrates.AwardCash(p, 50, pos, "Admin Money Rain") end
		end
		Remotes.get(Remotes.Names.ToastEvent):FireAllClients("MONEY RAIN • +$50 for everyone!", "Reward")
		return true, "Money rain launched"
	elseif action == "Announce" then
		local now = os.clock()
		if now - (lastAnnounceAt[player] or 0) < 2.0 then return false, "Wait 2s between announcements" end
		local clean = CreatorAdminService.SanitizeText(payload.Text)
		if not clean then return false, "Enter a message first" end
		lastAnnounceAt[player] = now
		local filtered = filterBroadcast(player, clean)
		Remotes.get(Remotes.Names.ToastEvent):FireAllClients("ADMIN • " .. filtered, "Alert")
		return true, "Announcement sent"
	elseif action == "SetGravity" then
		local pct = payload.Percent
		if not isFiniteNumber(pct) then return false, "Invalid gravity" end
		local clamped = math.clamp(math.floor((pct :: number) + 0.5), 25, 150)
		if deps.SandboxRulesService and deps.SandboxRulesService.SetRule then
			deps.SandboxRulesService.SetRule("GravityPercent", clamped)
		else
			Workspace.Gravity = 196.2 * (clamped / 100)
		end
		return true, string.format("Gravity set to %d%%", clamped)
	elseif action == "SetHostility" then
		local mode = payload.Mode
		if type(mode) ~= "string" or not VALID_HOSTILITY[mode] then return false, "Invalid hostility" end
		if deps.SandboxRulesService and deps.SandboxRulesService.SetRule then
			deps.SandboxRulesService.SetRule("Hostility", mode)
		end
		return true, "NPC Hostility: " .. mode
	elseif action == "ResetWorld" then
		local scope = payload.Scope
		if type(scope) ~= "string" or not VALID_SCOPES[scope] then return false, "Invalid scope" end
		if deps.WorldResetService then deps.WorldResetService.ResetScope(scope, player) end
		return true, "Reset " .. scope
	end
	return false, "Unknown action"
end

local function handlePlayersTab(player: Player, action: string, payload: { [string]: any }): (boolean, string)
	local target = resolveTarget(player, payload)
	if not target or target.Parent ~= Players then return false, "Player not found" end

	if action == "GiveCash" then
		local amt = payload.Amount
		if not isFiniteNumber(amt) or (amt :: number) <= 0 then return false, "Invalid amount" end
		local clamped = math.clamp(math.floor(amt :: number), 1, MAX_CASH_GRANT)
		if deps.ProfileService then deps.ProfileService.AddCash(target, clamped) end
		if deps.StuntClipboard then deps.StuntClipboard.AwardCash(target, clamped, "Admin Grant", true) end
		toast(target, string.format("ADMIN GIFT: +$%d Cash!", clamped), "Reward")
		return true, string.format("Gave $%d to %s", clamped, target.Name)
	elseif action == "GiveXp" then
		local amt = payload.Amount
		if not isFiniteNumber(amt) or (amt :: number) <= 0 then return false, "Invalid XP" end
		local clamped = math.clamp(math.floor(amt :: number), 1, MAX_XP_GRANT)
		if deps.FighterMovesService then deps.FighterMovesService.AwardXp(target, clamped, "Admin") end
		return true, string.format("Gave %d XP to %s", clamped, target.Name)
	elseif action == "UnlockAll" then
		if deps.ProfileService then
			for _, toyId in GameConfig.Toys.Order do deps.ProfileService.UnlockToy(target, toyId) end
			for _, moveId in FighterMoves.Order do deps.ProfileService.UnlockPerk(target, FighterMoves.PerkKey(moveId)) end
		end
		if deps.StuntClipboard then deps.StuntClipboard.SyncPlayer(target) end
		if deps.FighterMovesService then deps.FighterMovesService.SyncPlayer(target) end
		toast(target, "ADMIN: All Weapons & Fighter Moves Unlocked!", "Reward")
		return true, "Unlocked all for " .. target.Name
	elseif action == "HealPlayer" then
		local ch = target.Character
		local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
		if hum then hum.Health = hum.MaxHealth end
		if ch then ch:SetAttribute("BodyArmor", 100) end
		if ch and deps.RagdollRig and deps.RagdollRig.ExitRagdoll then deps.RagdollRig.ExitRagdoll(ch) end
		return true, "Healed " .. target.Name
	elseif action == "ClearWanted" then
		if deps.WantedEscalationService then deps.WantedEscalationService.ClearWanted(target) end
		return true, "Cleared wanted for " .. target.Name
	elseif action == "BringPlayer" then
		if target == player then return false, "Already at your position" end
		if target.Character then target.Character:PivotTo(getAheadCFrame(player, 6, 1)) end
		return true, "Brought " .. target.Name
	elseif action == "GotoPlayer" then
		if target == player then return false, "Already at target" end
		if player.Character then player.Character:PivotTo(getAheadCFrame(target, 6, 1)) end
		return true, "Teleported to " .. target.Name
	elseif action == "KickPlayer" then
		if target == player or isCreatorUserId(target.UserId) then return false, "Cannot kick creator or self" end
		local reason = CreatorAdminService.SanitizeText(payload.Reason) or "Removed by server creator"
		warn(string.format("[CreatorAdmin] %s (%d) kicked %s (%d): %s", player.Name, player.UserId, target.Name, target.UserId, reason))
		target:Kick(reason)
		return true, "Kicked " .. target.Name
	end
	return false, "Unknown action"
end

local function handleSpawnerTab(player: Player, action: string, payload: { [string]: any }): (boolean, string)
	if action == "SpawnVehicle" then
		local vId = payload.VehicleId
		if type(vId) ~= "string" or not VALID_VEHICLES[vId] then return false, "Invalid vehicle" end
		if not deps.VehicleFactory then return false, "Vehicle service unavailable" end
		local cf = getAheadCFrame(player, 16, 2.2)
		local model = deps.VehicleFactory.SpawnVehicle(vId, cf, false)
		if model then model:SetAttribute("OwnerUserId", player.UserId) end
		return true, "Spawned " .. vId
	elseif action == "SpawnNpc" then
		local arch = payload.Archetype
		if type(arch) ~= "string" or not VALID_NPCS[arch] then return false, "Invalid NPC type" end
		if not deps.DummySpawner then return false, "Spawner unavailable" end
		local spawned = deps.DummySpawner.SpawnDummy(arch, getAheadCFrame(player, 10, 1.5), "Street")
		if not spawned then return false, "Dummy cap reached (reset or clear first)" end
		return true, "Spawned " .. arch
	elseif action == "RagdollAllNpcs" then
		local dummies = if deps.DummySpawner then deps.DummySpawner.GetActiveDummies() else {}
		local count = 0
		for _, m in dummies do
			local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and deps.RagdollRig then
				deps.RagdollRig.EnterRagdoll(m, 4.0, Vector3.new(math.random(-22, 22), 34, math.random(-22, 22)), root, root.Position)
				count += 1
			end
		end
		return true, string.format("Ragdolled %d NPCs!", count)
	elseif action == "ClearRagdolls" then
		local dummies = if deps.DummySpawner then deps.DummySpawner.GetActiveDummies() else {}
		for _, m in dummies do
			if deps.RagdollRig then deps.RagdollRig.ExitRagdoll(m) end
			if deps.LimbDamage then deps.LimbDamage.HealDummy(m) end
		end
		return true, "Recovered all NPCs"
	end
	return false, "Unknown action"
end

function CreatorAdminService.HandleRequest(player: Player, action: string, rawPayload: unknown): (boolean, string)
	local allowed, reason = CreatorAdminService.IsAuthorized(player)
	if not allowed then return false, reason end
	local now = os.clock()
	if now - (lastActionAt[player] or 0) < 0.3 then return false, "Slow down" end
	lastActionAt[player] = now
	local payload: { [string]: any } = if type(rawPayload) == "table" then rawPayload :: any else {}

	local ok, msg = handleEventsTab(player, action, payload)
	if msg == "Unknown action" then ok, msg = handlePlayersTab(player, action, payload) end
	if msg == "Unknown action" then ok, msg = handleSpawnerTab(player, action, payload) end
	toast(player, (if ok then "ADMIN • " else "DENIED • ") .. msg, if ok then "Reward" else "Info")
	return ok, msg
end

local function syncAdminAttr(player: Player)
	local ok = CreatorAdminService.IsAuthorized(player)
	player:SetAttribute("IsCityAdmin", ok)
	if ok then player:SetAttribute("CityLiveConsole", true) end
end

function CreatorAdminService.Init(initDeps: AdminDeps)
	deps = initDeps or {}
	if initialized then return end
	initialized = true
	Players.PlayerAdded:Connect(syncAdminAttr)
	Players.PlayerRemoving:Connect(function(p: Player) lastActionAt[p] = nil; lastAnnounceAt[p] = nil end)
	for _, p in Players:GetPlayers() do syncAdminAttr(p) end
end

return CreatorAdminService
