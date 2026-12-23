--!strict
-- Server-authoritative Fighter XP, Ranks 1-5, XP/Cash move unlocks & Anime/FF Special Move execution.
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
		toast(player, string.format("🥊 FIGHTER RANK %d: %s!", newRank.Rank, newRank.Title), "Reward")
	end
	for _, id in FighterMoves.Order do
		if not prevUnlocked[id] and FighterMoves.IsUnlocked(newXp, newPerks, id) then
			local spec = FighterMoves.Catalog[id]
			toast(player, string.format("⚡ MOVE UNLOCKED: %s [%s]!", spec.Name, spec.Hotkey), "Reward")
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
	toast(player, string.format("⚡ LEARNED %s [%s]!", spec.Name, spec.Hotkey), "Reward")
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

local function strikeDummy(player: Player, m: Model, dmg: number, impulse: Vector3, ragSec: number)
	local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
	if not r or not r:IsA("BasePart") then return end
	NpcBrawl.TryInterrupt(m)
	m:SetAttribute("NpcBlockingUntil", nil)
	if depsRef.LimbDamage and depsRef.LimbDamage.ApplyLimbDamage then
		depsRef.LimbDamage.ApplyLimbDamage(m, "Torso", dmg, impulse.Unit * 0.6, player)
	end
	if depsRef.RagdollRig and depsRef.RagdollRig.EnterRagdoll then
		depsRef.RagdollRig.EnterRagdoll(m, ragSec, impulse, r, r.Position)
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
	broadcastFx("FighterSpecial", hrp.Position, dir, { Actor = ch, MoveId = spec.Id, Radius = spec.Range })

	if spec.Id == "RisingUppercut" then
		hrp:ApplyImpulse((dir * 16 + Vector3.new(0, 34, 0)) * hrp.AssemblyMass)
		local dummies, pvps = collectTargets(player, hrp.Position + dir * 4, spec.Range, dir, 0.15)
		for _, m in dummies do strikeDummy(player, m, dmg, (dir * 0.45 + Vector3.new(0, 0.9, 0)).Unit * imp, 3.2) end
		for _, v in pvps do strikePvpPlayer(player, v, dmg, (dir * 0.45 + Vector3.new(0, 0.9, 0)).Unit * imp) end
		if #dummies + #pvps > 0 then FighterMovesService.AwardXp(player, spec.XpReward, spec.Id) end
	elseif spec.Id == "WhirlingVortex" then
		local tok = (activeVortex[player] or 0) + 1; activeVortex[player] = tok
		local hitsAny = false
		task.spawn(function()
			local steps = 6
			for s = 1, steps do
				if activeVortex[player] ~= tok or not ch.Parent or hum.Health <= 0 then return end
				local center = hrp.Position
				local dummies, pvps = collectTargets(player, center, spec.Range, nil, nil)
				for _, m in dummies do
					hitsAny = true
					local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
					if r and r:IsA("BasePart") then
						local rel = r.Position - center
						local out = if rel.Magnitude > 0.2 then Vector3.new(rel.X, 0, rel.Z).Unit else Vector3.new(1, 0, 0)
						local tangent = Vector3.new(-out.Z, 0, out.X)
						if s < steps then
							local pull = (tangent * 38 - out * math.clamp(rel.Magnitude * 2.2, 6, 30) + Vector3.new(0, 14, 0))
							if s == 1 and depsRef.RagdollRig and depsRef.RagdollRig.EnterRagdoll then depsRef.RagdollRig.EnterRagdoll(m, 3.4, pull, r, r.Position)
							else r.AssemblyLinearVelocity = pull end
							if depsRef.LimbDamage then depsRef.LimbDamage.ApplyLimbDamage(m, "Torso", dmg * 0.18, tangent, player) end
						else
							strikeDummy(player, m, dmg * 0.45, (out * 0.75 + Vector3.new(0, 0.65, 0)).Unit * imp, 3.6)
						end
					end
				end
				if s == steps then
					for _, v in pvps do hitsAny = true; strikePvpPlayer(player, v, dmg, (dir + Vector3.new(0, 0.6, 0)).Unit * imp) end
				end
				task.wait(0.22)
			end
			if hitsAny then FighterMovesService.AwardXp(player, spec.XpReward, spec.Id) end
		end)
	elseif spec.Id == "MeteorSlam" then
		hrp:ApplyImpulse((dir * 12 + Vector3.new(0, 24, 0)) * hrp.AssemblyMass)
		task.delay(0.24, function()
			if not ch.Parent or hum.Health <= 0 then return end
			local center = hrp.Position
			local dummies, pvps = collectTargets(player, center, spec.Range, nil, nil)
			for _, m in dummies do
				local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
				local away = if r and r:IsA("BasePart") and (r.Position - center).Magnitude > 0.2 then (r.Position - center).Unit else dir
				strikeDummy(player, m, dmg, (Vector3.new(away.X, 0, away.Z).Unit * 0.7 + Vector3.new(0, 0.72, 0)).Unit * imp, 3.8)
			end
			for _, v in pvps do strikePvpPlayer(player, v, dmg, (dir + Vector3.new(0, 0.65, 0)).Unit * imp) end
			if #dummies + #pvps > 0 then FighterMovesService.AwardXp(player, spec.XpReward, spec.Id) end
		end)
	elseif spec.Id == "PhantomBarrage" then
		hrp:ApplyImpulse(dir * 42 * hrp.AssemblyMass)
		local hitsAny = false
		task.spawn(function()
			for hitIdx = 1, 5 do
				if not ch.Parent or hum.Health <= 0 then return end
				local dummies, pvps = collectTargets(player, hrp.Position + dir * 5, 11, dir, 0.2)
				local isLast = hitIdx == 5
				for _, m in dummies do
					hitsAny = true
					if isLast then strikeDummy(player, m, dmg * 0.45, (dir * 0.85 + Vector3.new(0, 0.45, 0)).Unit * imp, 3.6)
					elseif depsRef.LimbDamage then depsRef.LimbDamage.ApplyLimbDamage(m, "Torso", dmg * 0.16, dir, player) end
				end
				if isLast then for _, v in pvps do hitsAny = true; strikePvpPlayer(player, v, dmg, (dir + Vector3.new(0, 0.45, 0)).Unit * imp) end end
				task.wait(0.13)
			end
			if hitsAny then FighterMovesService.AwardXp(player, spec.XpReward, spec.Id) end
		end)
	end
	if depsRef.StuntClipboard then depsRef.StuntClipboard.RecordEvent(player, "MeleeHit", { Pos = hrp.Position }) end
	return true
end

function FighterMovesService.Init(deps: FighterDeps)
	depsRef = deps
	if initialized then return end
	initialized = true
	for _, p in Players:GetPlayers() do task.defer(FighterMovesService.SyncPlayer, p) end
	Players.PlayerAdded:Connect(function(p: Player) task.delay(0.5, FighterMovesService.SyncPlayer, p) end)
	Players.PlayerRemoving:Connect(function(p: Player) moveCooldowns[p] = nil; activeVortex[p] = nil end)
end

return FighterMovesService
