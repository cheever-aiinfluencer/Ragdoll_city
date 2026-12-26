--!strict
-- Server melee against dummies, breakables and consenting duel opponents.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DuelHit = require(script.Parent.DuelHit)
local FighterMovesService = require(script.Parent.FighterMovesService)
local RagdollJuggle = require(script.Parent.RagdollJugglePhysics)
local NpcBrawl = require(script.Parent.Parent:WaitForChild("AI"):WaitForChild("NpcBrawlHelper") :: ModuleScript)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

export type MeleeDeps = {
	RagdollRig: {
		EnterRagdoll: ((Model, number?, Vector3?, BasePart?, Vector3?) -> ())?,
		SetRagdoll: ((Model, boolean, number?) -> ())?,
		EnableRagdoll: ((Model, number?, Vector3?, BasePart?, Vector3?) -> ())?,
	}?,
	LimbDamage: { ApplyLimbDamage: ((Model, Types.LimbId, number, Vector3?, Player?) -> any)? }?,
	NpcBrain: { TriggerAggro: ((Model, Instance, string?) -> ())?, AlertNearby: ((Vector3, number, string, Instance?, Model?) -> ())? }?,
	StuntClipboard: { RecordEvent: ((Player?, string, { [string]: any }?) -> ())? }?,
}

local MeleeService = {}
local deps: MeleeDeps = {}
local initialized = false
local lastPunchAt: { [Player]: number }, lastShoveAt: { [Player]: number } = {}, {}
local lastDodgeAt: { [Player]: number }, lastParryArmAt: { [Player]: number }, comboStep: { [Player]: number }, comboAt: { [Player]: number } = {}, {}, {}, {}
local activeDebris: { BasePart } = {}

local LIMB_MAP: { [string]: Types.LimbId } = {
	Head = "Head",
	LeftArm = "LeftArm", ["Left Arm"] = "LeftArm", LeftUpperArm = "LeftArm", LeftLowerArm = "LeftArm", LeftHand = "LeftArm",
	RightArm = "RightArm", ["Right Arm"] = "RightArm", RightUpperArm = "RightArm", RightLowerArm = "RightArm", RightHand = "RightArm",
	LeftLeg = "LeftLeg", ["Left Leg"] = "LeftLeg", LeftUpperLeg = "LeftLeg", LeftLowerLeg = "LeftLeg", LeftFoot = "LeftLeg",
	RightLeg = "RightLeg", ["Right Leg"] = "RightLeg", RightUpperLeg = "RightLeg", RightLowerLeg = "RightLeg", RightFoot = "RightLeg",
}

local function findDummyModel(part: BasePart): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	if not model or Players:GetPlayerFromCharacter(model) then return nil end
	if model:GetAttribute("IsDummy") == true or model:GetAttribute("DummyId") ~= nil or model:FindFirstChildOfClass("Humanoid") then
		return model
	end
	return nil
end

local function findDestructible(part: BasePart): Instance?
	if part:GetAttribute("Destructible") == true then return part end
	local model = part:FindFirstAncestorOfClass("Model")
	return if model and model:GetAttribute("Destructible") == true then model else nil
end

local function pruneDebrisQueue()
	local writeIdx = 1
	for i = 1, #activeDebris do
		if activeDebris[i].Parent ~= nil then
			activeDebris[writeIdx] = activeDebris[i]
			writeIdx += 1
		end
	end
	for i = writeIdx, #activeDebris do activeDebris[i] = nil end
	while #activeDebris >= GameConfig.Limits.MaxDebrisParts do
		local oldest = table.remove(activeDebris, 1)
		if oldest and oldest.Parent then oldest:Destroy() end
	end
end

local function emitImpactVfx(position: Vector3, normal: Vector3, intensity: number, boneBroken: boolean, limb: Types.LimbId?, attackerUserId: number?, targetModel: Model?, damage: number?, popText: string?)
	local payload: Types.VfxImpactPayload = {
		AttackerUserId = attackerUserId,
		Position = position,
		Normal = normal,
		Intensity = math.clamp(intensity, 0, 1),
		BoneBroken = boneBroken,
		Limb = limb,
		TargetModel = targetModel,
		Damage = damage,
		PopText = popText,
	}
	Remotes.get(Remotes.Names.VfxImpactEvent):FireAllClients(payload)
end

local function smashDestructible(player: Player, target: Instance, aimDir: Vector3, force: number)
	if target:GetAttribute("Smashed") == true then return end
	target:SetAttribute("Smashed", true)

	local parts: { BasePart } = {}
	if target:IsA("BasePart") then
		table.insert(parts, target)
	else
		for _, desc in target:GetDescendants() do
			if desc:IsA("BasePart") then table.insert(parts, desc) end
		end
	end

	local speed = math.min(force, 75)
	local launchDir = (aimDir + Vector3.new(0, 0.45, 0)).Unit
	local hitPos: Vector3? = nil
	for _, p in parts do
		pruneDebrisQueue()
		hitPos = hitPos or p.Position
		p.Anchored = false
		p.CanCollide = true
		p.AssemblyLinearVelocity = launchDir * speed + Vector3.new(math.random(-8, 8), math.random(4, 12), math.random(-8, 8))
		p.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10))
		table.insert(activeDebris, p)
		Debris:AddItem(p, GameConfig.Limits.DebrisLifetimeSec)
	end

	if hitPos then
		emitImpactVfx(hitPos, -aimDir, 0.65, false, nil)
		if deps.NpcBrain and deps.NpcBrain.AlertNearby then
			deps.NpcBrain.AlertNearby(hitPos, GameConfig.Provocation.BystanderNoticeRadius, "PropSmash", player)
		end
	end
	if deps.StuntClipboard and deps.StuntClipboard.RecordEvent then
		deps.StuntClipboard.RecordEvent(player, "PropSmash", { PropName = target.Name })
	end
end

local function isGroundedDummy(dummy: Model, hitPart: BasePart, hrp: BasePart): boolean
	return dummy:GetAttribute("IsRagdolled") == true
		or dummy:GetAttribute("IsCrawling") == true
		or dummy:GetAttribute("IsKnockedOut") == true
		or hitPart.Position.Y <= hrp.Position.Y - 1.35
end

local function hitDummy(player: Player, dummy: Model, hitPart: BasePart, action: "Punch" | "Shove", aimDir: Vector3, step: number, grounded: boolean)
	local isShove = action == "Shove"
	local isStomp = grounded and (isShove or step == 3)
	local isKick = grounded and not isStomp
	local isFinisher = (not isShove) and step == 3
	local dmgMult, forceMult = FighterMovesService.GetRankMultipliers(player)
	local now = os.clock()
	local countered = NpcBrawl.TryInterrupt(dummy)
	local npcBlocked = NpcBrawl.IsBlocking(dummy, now) and not isShove and not isFinisher and not countered and not grounded
	if isShove or isFinisher or countered or grounded then dummy:SetAttribute("NpcBlockingUntil", nil) end

	local baseDmg = if isStomp then GameConfig.Melee.PunchDamage * 1.4
		elseif isKick then GameConfig.Melee.PunchDamage * 1.1
		elseif isShove then 8
		elseif isFinisher then GameConfig.Melee.PunchDamage * 1.45
		else GameConfig.Melee.PunchDamage
	local baseForce = if isStomp then GameConfig.Melee.PunchImpulse * 1.25
		elseif isKick then GameConfig.Melee.PunchImpulse * 1.15
		elseif isShove then GameConfig.Melee.ShoveImpulse
		elseif isFinisher then GameConfig.Melee.PunchImpulse * 1.4
		else GameConfig.Melee.PunchImpulse
	local damage = baseDmg * dmgMult * (if npcBlocked then 0.35 elseif countered then 1.35 else 1)
	local force = baseForce * forceMult * (if npcBlocked then 0.4 elseif countered then 1.3 else 1)
	local limb: Types.LimbId = LIMB_MAP[hitPart.Name] or "Torso"
	local flatAim = Vector3.new(aimDir.X, 0, aimDir.Z)
	local baseDir = if flatAim.Magnitude > 0.05 then flatAim.Unit else aimDir
	local liftY = if isStomp then 0.32 elseif isKick then 0.24 elseif isFinisher then 0.44 elseif isShove then 0.22 else 0.16
	local impulseVec = (baseDir * (if isStomp then 0.45 else 1) + Vector3.new(0, liftY, 0)).Unit * force * (if (player:GetAttribute("HeavyUntil") or 0) > now then 1.25 else 1)
	local hitPos = hitPart.Position - baseDir * (math.min(hitPart.Size.X, hitPart.Size.Z) * 0.35) + Vector3.new(0, hitPart.Size.Y * 0.12, 0)
	if isStomp then
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterStomp", hitPart.Position, baseDir, { Actor = player.Character })
	elseif npcBlocked then
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterBlock", hitPos, -baseDir, { Actor = dummy })
	elseif countered then
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterParry", hitPos, baseDir, { Actor = player.Character, Attacker = dummy })
	end

	local fractured = false
	local humBefore = dummy:FindFirstChildOfClass("Humanoid")
	local wasAlive = humBefore ~= nil and humBefore.Health > 0 and dummy:GetAttribute("IsKnockedOut") ~= true
	if deps.LimbDamage and deps.LimbDamage.ApplyLimbDamage then
		local res = deps.LimbDamage.ApplyLimbDamage(dummy, limb, damage, baseDir * 0.5, player)
		fractured = res == true or (typeof(res) == "table" and res.Fractured == true)
	end
	local popLabel = if countered then "COUNTER!"
		elseif npcBlocked then "BLOCKED"
		elseif isStomp then "STOMP!"
		elseif isFinisher then "UPPERCUT!"
		elseif fractured then "CRACK!"
		else nil
	emitImpactVfx(hitPos, -baseDir, if isFinisher or isStomp or countered then 0.92 elseif isShove then 0.55 else 0.72, fractured, limb, player.UserId, dummy, damage, popLabel)

	local isKoNow = wasAlive and ((humBefore ~= nil and humBefore.Health <= 0) or dummy:GetAttribute("IsKnockedOut") == true)
	local appliedViaRig = false
	if isKoNow then
		RagdollJuggle.TriggerKoOverdrive(player, dummy, baseDir, force, 1.75, {
			RagdollRig = deps.RagdollRig, LimbDamage = deps.LimbDamage, NpcBrain = deps.NpcBrain,
			StuntClipboard = deps.StuntClipboard, AwardXp = FighterMovesService.AwardXp,
		})
		appliedViaRig = true
	elseif force >= GameConfig.Ragdoll.ImpactForceToRagdoll and deps.RagdollRig then
		local enterFn = deps.RagdollRig.EnterRagdoll or deps.RagdollRig.EnableRagdoll
		if enterFn then
			enterFn(dummy, GameConfig.Ragdoll.RecoveryDelaySec, impulseVec, hitPart, hitPos)
			if isFinisher then RagdollJuggle.ApplySpin(dummy, "Backflip", 22, baseDir)
			elseif isKick then RagdollJuggle.ApplySpin(dummy, "Cartwheel", 18, baseDir) end
			appliedViaRig = true
		elseif deps.RagdollRig.SetRagdoll then
			deps.RagdollRig.SetRagdoll(dummy, true, GameConfig.Ragdoll.RecoveryDelaySec)
		end
	end

	if not appliedViaRig then
		if not hitPart.Anchored then
			hitPart:ApplyImpulseAtPosition(impulseVec * 0.65 * math.clamp(hitPart.AssemblyMass, 0.8, 14), hitPos)
		end
		local torso = dummy:FindFirstChild("UpperTorso") or dummy:FindFirstChild("Torso") or dummy.PrimaryPart
		if torso and torso:IsA("BasePart") and not torso.Anchored then
			torso:ApplyImpulse(impulseVec * 0.35 * math.clamp(torso.AssemblyMass, 1.5, 18))
		end
	end

	if deps.NpcBrain then
		if deps.NpcBrain.TriggerAggro then deps.NpcBrain.TriggerAggro(dummy, player, action) end
		if deps.NpcBrain.AlertNearby then
			deps.NpcBrain.AlertNearby(hitPart.Position, GameConfig.Provocation.BystanderNoticeRadius, "Assault", player, dummy)
		end
	end
	if deps.StuntClipboard and deps.StuntClipboard.RecordEvent then
		deps.StuntClipboard.RecordEvent(player, if isShove then "MeleeShove" else "MeleePunch", { Dummy = dummy, Limb = limb, Fractured = fractured })
		if fractured then deps.StuntClipboard.RecordEvent(player, "Fracture", { Dummy = dummy, Limb = limb }) end
	end
	FighterMovesService.AwardXp(player, if countered then 12 elseif isStomp then 9 elseif isFinisher then 8 elseif isKick then 6 elseif isShove then 5 else 4, if isStomp then "Stomp" elseif isKick then "Kick" elseif countered then "Counter" else action)
end

local function onRequestMelee(player: Player, action: unknown, arg2: unknown)
	if type(action) ~= "string" then return end
	local now = os.clock()
	if action == "BlockStart" then
		player:SetAttribute("IsBlocking", true); player:SetAttribute("BlockStartedAt", now)
		if now - (lastParryArmAt[player] or 0) >= 0.62 then
			lastParryArmAt[player] = now
			player:SetAttribute("ParryUntil", now + 0.58)
		end
		if player.Character then player.Character:SetAttribute("PlayerCombatPose", "Block") end
		return
	elseif action == "BlockEnd" then
		player:SetAttribute("IsBlocking", false)
		if player.Character then player.Character:SetAttribute("PlayerCombatPose", nil) end
		return
	elseif action == "UnlockMove" then
		FighterMovesService.UnlockMoveWithCash(player, arg2); return
	elseif action == "HandPull" then
		FighterMovesService.ExecuteHandControl(player, "PullToHand", arg2); return
	elseif action == "HandWhip" then
		FighterMovesService.ExecuteHandControl(player, "WhipBounce", arg2); return
	elseif string.sub(action, 1, 8) == "Special:" then
		FighterMovesService.ExecuteMove(player, string.sub(action, 9), arg2); return
	elseif action == "Dodge" then
		if now - (lastDodgeAt[player] or 0) < 1.05 then return end
		local ch = player.Character; local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
		local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
		if not (ch and hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 and not hum.Sit) then return end
		lastDodgeAt[player] = now; player:SetAttribute("DodgeUntil", now + 0.35); player:SetAttribute("IsBlocking", false)
		local raw = if typeof(arg2) == "Vector3" and arg2.Magnitude > 0.01 then Vector3.new(arg2.X, 0, arg2.Z) else -Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		local dDir = if raw.Magnitude > 0.05 then raw.Unit else Vector3.new(0, 0, 1)
		hrp:ApplyImpulse((dDir * 44 + Vector3.new(0, 8, 0)) * hrp.AssemblyMass)
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterDodge", hrp.Position, dDir, { Actor = ch })
		return
	end
	if action ~= "Punch" and action ~= "Shove" then return end
	local cdTable = if action == "Punch" then lastPunchAt else lastShoveAt
	local cd = if action == "Punch" then GameConfig.Melee.PunchCooldownSec else GameConfig.Melee.ShoveCooldownSec
	if now - (cdTable[player] or 0) < cd then return end
	cdTable[player] = now
	player:SetAttribute("IsBlocking", false)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not (char and hrp and hrp:IsA("BasePart") and hum and hum.Health > 0) then return end
	char:SetAttribute("PlayerCombatPose", nil)

	local step = 1
	if action == "Punch" then
		step = if now - (comboAt[player] or 0) <= 1.25 then ((comboStep[player] or 0) % 3) + 1 else 1
		comboStep[player], comboAt[player] = step, now
	end
	local aimDir = if typeof(arg2) == "Vector3" and arg2.Magnitude < 1e6 and arg2.Magnitude > 0.01 then arg2.Unit else hrp.CFrame.LookVector
	local range = if action == "Shove" then GameConfig.Melee.ShoveRangeStuds else GameConfig.Melee.PunchRangeStuds + (if step == 3 then 1.0 else 0)
	if not hum.Sit and DuelHit(player, char, hrp, aimDir, range, action == "Shove") then
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterSwing", hrp.Position + aimDir * 2, aimDir, {
			Actor = char, Kind = if action == "Shove" then "Shove" elseif step == 3 then "Uppercut" elseif step == 2 then "Cross" else "Jab",
			Side = if step == 2 then -1 else 1, Heavy = step == 3,
		})
		return
	end
	local force = if action == "Shove" then GameConfig.Melee.ShoveImpulse else GameConfig.Melee.PunchImpulse
	local origin = hrp.Position + aimDir * (range * 0.45) - Vector3.new(0, 0.85, 0)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }

	local upVec = if math.abs(aimDir.Y) > 0.98 then Vector3.new(1, 0, 0) else Vector3.yAxis
	local hitDummies: { [Model]: BasePart } = {}
	local hitProps: { [Instance]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInBox(CFrame.lookAt(origin, origin + aimDir, upVec), Vector3.new(5.5, 7.2, range), params) do
		if part.Name == "HeavyBag" and part.Parent == Workspace:FindFirstChild("VenueGames")
			and not hum.Sit and (hrp.Position - part.Position).Magnitude <= range + 1 then
			require(script.Parent.Parent.World.VenueActivitiesService).hit(player, part, aimDir, force)
		end
		if part:GetAttribute("IsDecorative") == true or (part.Position - hrp.Position).Magnitude > range + 4 then continue end
		local dummy = findDummyModel(part)
		if dummy then
			local prev = hitDummies[dummy]
			if not prev or (part.Position - hrp.Position).Magnitude < (prev.Position - hrp.Position).Magnitude then hitDummies[dummy] = part end
		else
			local prop = findDestructible(part)
			if prop and not hitProps[prop] then hitProps[prop] = true; smashDestructible(player, prop, aimDir, force) end
		end
	end
	local anyGrounded = false
	for dummy, bestPart in hitDummies do
		if isGroundedDummy(dummy, bestPart, hrp) then anyGrounded = true; break end
	end
	local swingKind = if anyGrounded then (if action == "Shove" or step == 3 then "Stomp" else "Kick")
		elseif action == "Shove" then "Shove"
		elseif step == 3 then "Uppercut"
		elseif step == 2 then "Cross"
		else "Jab"
	Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterSwing", hrp.Position + aimDir * 2, aimDir, {
		Actor = char, Kind = swingKind, Side = if step == 2 then -1 else 1, Heavy = step == 3 or swingKind == "Stomp",
	})
	for dummy, bestPart in hitDummies do hitDummy(player, dummy, bestPart, action :: "Punch" | "Shove", aimDir, step, isGroundedDummy(dummy, bestPart, hrp)) end
end

function MeleeService.Init(serviceDeps: MeleeDeps?)
	if initialized then return end
	initialized = true
	deps = serviceDeps or {}
	Remotes.get(Remotes.Names.RequestMelee).OnServerEvent:Connect(onRequestMelee)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastPunchAt[player], lastShoveAt[player], lastDodgeAt[player], lastParryArmAt[player], comboStep[player], comboAt[player] = nil, nil, nil, nil, nil, nil
	end)
end
return MeleeService
