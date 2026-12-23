--!strict
-- Server-authoritative Fighter XP, Ranks 1-5, XP/Cash move unlocks & composable Special Move dispatch.
-- Preserves Passive protections & mutual PvP consent; zero DataStore schema changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local ServerRoot = (script.Parent :: Instance).Parent :: Instance
local Lobby = require(ServerRoot:WaitForChild("Data"):WaitForChild("MultiplayerLobbyService") :: ModuleScript)
local Bounties = require(ServerRoot:WaitForChild("Vehicles"):WaitForChild("Bounties") :: ModuleScript)
local NpcBrawl = require(ServerRoot:WaitForChild("AI"):WaitForChild("NpcBrawlHelper") :: ModuleScript)
local MoveRunner = require((script.Parent :: Instance):WaitForChild("MoveDeliveryRunner") :: ModuleScript)
local RagdollJuggle = require((script.Parent :: Instance):WaitForChild("RagdollJugglePhysics") :: ModuleScript)

export type FighterDeps = {
	ProfileService: any,
	StuntClipboard: any,
	RagdollRig: any,
	LimbDamage: any,
	NpcBrain: any,
}

local FighterMovesService = {}
local depsRef: FighterDeps = {} :: any
local moveCooldowns: { [Player]: { [string]: number } } = {}
local activeVortex: { [Player]: number } = {}
local initialized = false

local function toast(p: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(p, msg, accent)
end

local function broadcastFx(kind: string, pos: Vector3, dir: Vector3, extra: any)
	Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients(kind, pos, dir, extra)
end

local function getXpAndPerks(p: Player): (number, { [string]: boolean }?)
	local prof = if depsRef.ProfileService then depsRef.ProfileService.GetProfile(p) else nil
	if prof then return math.max(0, math.floor(prof.Xp or 0)), prof.UnlockedPerks end
	local st = if depsRef.StuntClipboard then depsRef.StuntClipboard.GetPlayerState(p) else nil
	return if st then math.max(0, math.floor(st.XP or 0)) else 0, nil
end

function FighterMovesService.SyncPlayer(player: Player)
	if player.Parent ~= Players then return end
	local xp, perks = getXpAndPerks(player)
	local rank, nextRank = FighterMoves.GetRankForXp(xp)
	local unlocked: { string } = {}
	for _, moveId in FighterMoves.Order do
		if FighterMoves.IsUnlocked(xp, perks, moveId) then table.insert(unlocked, moveId) end
	end
	player:SetAttribute("FighterXp", xp)
	player:SetAttribute("FighterRank", rank.Rank)
	player:SetAttribute("FighterRankTitle", rank.Title)
	player:SetAttribute("FighterNextXp", if nextRank then nextRank.MinXp else rank.MinXp)
	player:SetAttribute("FighterMoves", table.concat(unlocked, ","))
end

function FighterMovesService.GetRankMultipliers(player: Player): (number, number, number)
	local xp = getXpAndPerks(player)
	local rank = FighterMoves.GetRankForXp(xp)
	return rank.DamageMult, rank.ForceMult, rank.CooldownMult
end

function FighterMovesService.AwardXp(player: Player?, amount: number, _reason: string?)
	if not player or player.Parent ~= Players or type(amount) ~= "number" or amount <= 0 then return end
	local prevXp, perks = getXpAndPerks(player)
	local prevRank = FighterMoves.GetRankForXp(prevXp)
	local prevUnlocked: { [string]: boolean } = {}
	for _, id in FighterMoves.Order do prevUnlocked[id] = FighterMoves.IsUnlocked(prevXp, perks, id) end

	local add = math.floor(amount)
	if depsRef.ProfileService and type(depsRef.ProfileService.AddXp) == "function" then
		depsRef.ProfileService.AddXp(player, add)
	end
	local st = if depsRef.StuntClipboard then depsRef.StuntClipboard.GetPlayerState(player) else nil
	if st then st.XP += add end

	local newXp, newPerks = getXpAndPerks(player)
	local newRank = FighterMoves.GetRankForXp(newXp)
	FighterMovesService.SyncPlayer(player)
	if newRank.Rank > prevRank.Rank then
		toast(player, string.format("FIGHTER RANK %d: %s!", newRank.Rank, newRank.Title), "Reward")
	end
	for _, id in FighterMoves.Order do
		if not prevUnlocked[id] and FighterMoves.IsUnlocked(newXp, newPerks, id) then
			local spec = FighterMoves.Catalog[id]
			toast(player, string.format("MOVE UNLOCKED: %s [%s]!", spec.Name, spec.Hotkey), "Reward")
		end
	end
end

function FighterMovesService.UnlockMoveWithCash(player: Player, moveId: unknown): boolean
	if player.Parent ~= Players or type(moveId) ~= "string" then return false end
	local spec = FighterMoves.Catalog[moveId :: FighterMoves.FighterMoveId]
	if not spec then return false end
	local xp, perks = getXpAndPerks(player)
	if FighterMoves.IsUnlocked(xp, perks, spec.Id) then toast(player, spec.Name .. " is already unlocked!", "Info"); return false end
	local prof = if depsRef.ProfileService then depsRef.ProfileService.GetProfile(player) else nil
	local st = if depsRef.StuntClipboard then depsRef.StuntClipboard.GetPlayerState(player) else nil
	local cash = if prof then (prof.Cash or 0) elseif st then st.Cash else 0
	if cash < spec.BuyCost then
		toast(player, string.format("Need $%d (or %d Fighter XP) for %s!", spec.BuyCost, spec.UnlockXp, spec.Name), "Info")
		return false
	end
	if depsRef.ProfileService then
		depsRef.ProfileService.AddCash(player, -spec.BuyCost)
		depsRef.ProfileService.UnlockPerk(player, FighterMoves.PerkKey(spec.Id))
	end
	if st then st.Cash = math.max(0, st.Cash - spec.BuyCost); depsRef.StuntClipboard.SyncPlayer(player) end
	FighterMovesService.SyncPlayer(player)
	toast(player, string.format("LEARNED %s [%s]!", spec.Name, spec.Hotkey), "Reward")
	return true
end

local function collectTargets(player: Player, center: Vector3, radius: number, forward: Vector3?, minDot: number?): ({ Model }, { Player })
	local dummies: { Model }, pvpPlayers: { Player } = {}, {}
	local dFolder = Workspace:FindFirstChild("Dummies")
	if dFolder then
		for _, m in dFolder:GetChildren() do
			if not m:IsA("Model") then continue end
			local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			local h = m:FindFirstChildOfClass("Humanoid")
			if r and r:IsA("BasePart") and h and h.Health > 0 then
				local delta = r.Position - center
				if delta.Magnitude <= radius then
					if not forward or not minDot or delta.Magnitude < 2 or Vector3.new(delta.X, 0, delta.Z).Unit:Dot(forward) >= minDot then
						table.insert(dummies, m)
					end
				end
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and Lobby.CanDamagePlayer(player, other) then
			local ch = other.Character
			local r = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
			local h = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
			if r and r:IsA("BasePart") and h and h.Health > 0 and (r.Position - center).Magnitude <= radius then
				table.insert(pvpPlayers, other)
			end
		end
	end
	return dummies, pvpPlayers
end

local function getDummies(): { Model }
	local folder = Workspace:FindFirstChild("Dummies")
	if not folder then return {} end
	local out: { Model } = {}
	for _, c in folder:GetChildren() do
		if c:IsA("Model") and c:GetAttribute("IsDummy") == true then table.insert(out, c) end
	end
	return out
end

local function buildJuggleDeps()
	return {
		RagdollRig = depsRef.RagdollRig,
		LimbDamage = depsRef.LimbDamage,
		NpcBrain = depsRef.NpcBrain,
		StuntClipboard = depsRef.StuntClipboard,
		AwardXp = FighterMovesService.AwardXp,
	}
end

local function strikeDummy(player: Player, m: Model, dmg: number, impulse: Vector3, ragSec: number, ragCfg: any?)
	local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
	if not r or not r:IsA("BasePart") then return end
	NpcBrawl.TryInterrupt(m)
	m:SetAttribute("NpcBlockingUntil", nil)
	local humBefore = m:FindFirstChildOfClass("Humanoid")
	local wasAlive = humBefore ~= nil and humBefore.Health > 0 and m:GetAttribute("IsKnockedOut") ~= true
	if depsRef.LimbDamage and depsRef.LimbDamage.ApplyLimbDamage then
		depsRef.LimbDamage.ApplyLimbDamage(m, "Torso", dmg, impulse.Unit * 0.6, player)
	end
	if depsRef.RagdollRig and depsRef.RagdollRig.EnterRagdoll then
		depsRef.RagdollRig.EnterRagdoll(m, ragSec, impulse, r, r.Position)
	end
	local isKoNow = wasAlive and ((humBefore ~= nil and humBefore.Health <= 0) or m:GetAttribute("IsKnockedOut") == true)
	local jDeps = buildJuggleDeps()
	if isKoNow then
		RagdollJuggle.TriggerKoOverdrive(player, m, impulse.Unit, impulse.Magnitude, if ragCfg then ragCfg.KoLaunchMult else 1.75, jDeps)
	else
		if ragCfg and ragCfg.Spin and ragCfg.Spin ~= "None" then
			RagdollJuggle.ApplySpin(m, ragCfg.Spin, ragCfg.SpinSpeed, impulse.Unit)
		end
		if ragCfg and ragCfg.DominoBowling then
			RagdollJuggle.EnableDominoBowling(player, m, jDeps)
		end
	end
	if depsRef.NpcBrain and depsRef.NpcBrain.TriggerAggro then depsRef.NpcBrain.TriggerAggro(m, player, "Special") end
end

local function strikePvpPlayer(player: Player, victim: Player, dmg: number, impulse: Vector3)
	local ch = victim.Character; local h = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	local r = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if not ch or not h or h.Health <= 0 or not r or not r:IsA("BasePart") then return end
	local untilT = Workspace:GetServerTimeNow() + 5
	player:SetAttribute("DuelUntil", untilT); victim:SetAttribute("DuelUntil", untilT)
	local dealt = dmg
	local armor = ch:GetAttribute("BodyArmor")
	if typeof(armor) == "number" and armor > 0 then
		local abs = math.min(armor, dealt); ch:SetAttribute("BodyArmor", math.max(0, armor - abs)); dealt -= abs
	end
	if dealt > 0 then h:TakeDamage(dealt) end
	r:ApplyImpulse(impulse * r.AssemblyMass * 0.55)
	if h.Health <= 0 then Bounties.claim(player, victim, "Duel") else Bounties.recordAssist(player, victim, "Combat") end
end

function FighterMovesService.ExecuteMove(player: Player, moveId: unknown, lookDir: unknown): boolean
	if player.Parent ~= Players or type(moveId) ~= "string" then return false end
	local spec = FighterMoves.Catalog[moveId :: FighterMoves.FighterMoveId]
	if not spec then return false end
	local xp, perks = getXpAndPerks(player)
	if not FighterMoves.IsUnlocked(xp, perks, spec.Id) then
		toast(player, string.format("Unlock %s with %d XP or $%d (Press [Y] Dojo)!", spec.Name, spec.UnlockXp, spec.BuyCost), "Info")
		return false
	end
	local ch = player.Character; local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if not ch or not hum or hum.Health <= 0 or hum.Sit or not hrp or not hrp:IsA("BasePart") then return false end
	local now = os.clock()
	local dmgMult, forceMult, cdMult = FighterMovesService.GetRankMultipliers(player)
	local cds = moveCooldowns[player] or {}
	moveCooldowns[player] = cds
	if now < (cds[spec.Id] or 0) then return false end
	cds[spec.Id] = now + spec.CooldownSec * cdMult
	player:SetAttribute("MoveCd_" .. spec.Id, Workspace:GetServerTimeNow() + spec.CooldownSec * cdMult)

	local flat = if typeof(lookDir) == "Vector3" and lookDir.Magnitude > 0.01 then Vector3.new(lookDir.X, 0, lookDir.Z) else Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local dmg, imp = spec.Damage * dmgMult, spec.Impulse * forceMult
	broadcastFx("FighterSpecial", hrp.Position, dir, {
		Actor = ch, MoveId = spec.Id, Radius = spec.Range, Vfx = spec.Vfx, Animation = spec.Animation,
	})

	MoveRunner.Execute({
		Player = player, Character = ch, Humanoid = hum, Hrp = hrp,
		CollectTargets = function(c, rad, fwd, dot) return collectTargets(player, c, rad, fwd, dot) end,
		StrikeDummy = function(m, d, v, rs) strikeDummy(player, m, d, v, rs, spec.RagdollControl) end,
		StrikePvp = function(v, d, push) strikePvpPlayer(player, v, d, push) end,
		ChipDummy = function(m, d, f)
			if depsRef.LimbDamage and depsRef.LimbDamage.ApplyLimbDamage then depsRef.LimbDamage.ApplyLimbDamage(m, "Torso", d, f, player) end
		end,
		EnterRagdoll = function(m, dur, vel, r)
			if depsRef.RagdollRig and depsRef.RagdollRig.EnterRagdoll then depsRef.RagdollRig.EnterRagdoll(m, dur, vel, r, r.Position) end
		end,
		AwardXp = function(a, reason) FighterMovesService.AwardXp(player, a, reason) end,
		NextVortexToken = function() local t = (activeVortex[player] or 0) + 1; activeVortex[player] = t; return t end,
		IsVortexToken = function(t) return activeVortex[player] == t end,
		OnShockwaveHit = function(center, dummies)
			broadcastFx("QuakeRagdollWatch", center, dir, {
				Targets = dummies, Radius = spec.Range,
				PrimaryColor = spec.Vfx.PrimaryColor, SecondaryColor = spec.Vfx.SecondaryColor,
			})
			for _, m in dummies do
				Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients({ DummyId = tostring(m:GetAttribute("DummyId") or m.Name), Archetype = m:GetAttribute("Archetype") or "Coward", Category = "QuakeSlam", Text = "EARTHQUAKE! TAKE COVER!", UseTTS = true })
			end
		end,
	}, spec, dir, dmg, imp)

	if depsRef.StuntClipboard then depsRef.StuntClipboard.RecordEvent(player, "MeleeHit", { Pos = hrp.Position }) end
	if depsRef.NpcBrain and type(depsRef.NpcBrain.AlertNearby) == "function" then depsRef.NpcBrain.AlertNearby(hrp.Position, spec.Range + 15, "Fight", player) end
	for _, m in getDummies() do
		local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - hrp.Position).Magnitude <= spec.Range + 15 and m:GetAttribute("IsRagdolled") ~= true then
			Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients({ DummyId = tostring(m:GetAttribute("DummyId") or m.Name), Archetype = m:GetAttribute("Archetype") or "Coward", Category = "StreetBrawl", Text = "Main Street throwing down today!", UseTTS = true })
			break
		end
	end
	return true
end

function FighterMovesService.ExecuteHandControl(player: Player, mode: "PullToHand" | "WhipBounce", lookDir: unknown): boolean
	return RagdollJuggle.ExecuteHandControl(player, mode, lookDir, buildJuggleDeps())
end

function FighterMovesService.Init(deps: FighterDeps)
	depsRef = deps
	if initialized then return end
	initialized = true
	for _, p in Players:GetPlayers() do task.defer(FighterMovesService.SyncPlayer, p) end
	Players.PlayerAdded:Connect(function(p: Player) task.delay(0.5, FighterMovesService.SyncPlayer, p) end)
	Players.PlayerRemoving:Connect(function(p: Player) moveCooldowns[p] = nil; activeVortex[p] = nil; RagdollJuggle.OnPlayerRemoving(p) end)
end

return FighterMovesService
