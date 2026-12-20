--!strict
-- Server melee against dummies, breakables and consenting duel opponents.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DuelHit = require(script.Parent.DuelHit)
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
	NpcBrain: { TriggerAggro: ((Model, Player, string?) -> ())?, AlertNearby: ((Vector3, number, Player?, string?) -> ())? }?,
	StuntClipboard: { RecordEvent: ((Player?, string, { [string]: any }?) -> ())? }?,
}

local MeleeService = {}
local deps: MeleeDeps = {}
local initialized = false
local lastPunchAt: { [Player]: number }, lastShoveAt: { [Player]: number } = {}, {}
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

local function emitImpactVfx(position: Vector3, normal: Vector3, intensity: number, boneBroken: boolean, limb: Types.LimbId?)
	local payload: Types.VfxImpactPayload = {
		Position = position, Normal = normal, Intensity = math.clamp(intensity, 0, 1), BoneBroken = boneBroken, Limb = limb,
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
			deps.NpcBrain.AlertNearby(hitPos, GameConfig.Provocation.BystanderNoticeRadius, player, "PropSmash")
		end
	end
	if deps.StuntClipboard and deps.StuntClipboard.RecordEvent then
		deps.StuntClipboard.RecordEvent(player, "PropSmash", { PropName = target.Name })
	end
end

local function hitDummy(player: Player, dummy: Model, hitPart: BasePart, action: "Punch" | "Shove", aimDir: Vector3)
	local isShove = action == "Shove"
	local damage = if isShove then 8 else GameConfig.Melee.PunchDamage
	local force = if isShove then GameConfig.Melee.ShoveImpulse else GameConfig.Melee.PunchImpulse
	local limb: Types.LimbId = LIMB_MAP[hitPart.Name] or "Torso"
	local flatAim = Vector3.new(aimDir.X, 0, aimDir.Z)
	local baseDir = if flatAim.Magnitude > 0.05 then flatAim.Unit else aimDir
	local liftY = if isShove then 0.20 else 0.16
	local impulseVec = (baseDir + Vector3.new(0, liftY, 0)).Unit * force * (if (player:GetAttribute("HeavyUntil") or 0) > os.clock() then 1.25 else 1)
	local hitPos = hitPart.Position - baseDir * (math.min(hitPart.Size.X, hitPart.Size.Z) * 0.35) + Vector3.new(0, hitPart.Size.Y * 0.12, 0)

	local fractured = false
	if deps.LimbDamage and deps.LimbDamage.ApplyLimbDamage then
		local res = deps.LimbDamage.ApplyLimbDamage(dummy, limb, damage, baseDir * 0.5, player)
		fractured = res == true or (typeof(res) == "table" and res.Fractured == true)
	else
		emitImpactVfx(hitPos, -baseDir, if isShove then 0.55 else 0.75, false, limb)
	end

	local appliedViaRig = false
	if force >= GameConfig.Ragdoll.ImpactForceToRagdoll and deps.RagdollRig then
		local enterFn = deps.RagdollRig.EnterRagdoll or deps.RagdollRig.EnableRagdoll
		if enterFn then
			enterFn(dummy, GameConfig.Ragdoll.RecoveryDelaySec, impulseVec, hitPart, hitPos)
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
			deps.NpcBrain.AlertNearby(hitPart.Position, GameConfig.Provocation.BystanderNoticeRadius, player, "Assault")
		end
	end
	if deps.StuntClipboard and deps.StuntClipboard.RecordEvent then
		deps.StuntClipboard.RecordEvent(player, if isShove then "MeleeShove" else "MeleePunch", { Dummy = dummy, Limb = limb, Fractured = fractured })
		if fractured then deps.StuntClipboard.RecordEvent(player, "Fracture", { Dummy = dummy, Limb = limb }) end
	end
end

local function onRequestMelee(player: Player, action: unknown, lookDir: unknown)
	if action ~= "Punch" and action ~= "Shove" then return end
	local now = os.clock()
	local cdTable = if action == "Punch" then lastPunchAt else lastShoveAt
	local cd = if action == "Punch" then GameConfig.Melee.PunchCooldownSec else GameConfig.Melee.ShoveCooldownSec
	if now - (cdTable[player] or 0) < cd then return end
	cdTable[player] = now
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not (char and hrp and hrp:IsA("BasePart") and hum and hum.Health > 0) then return end

	local aimDir = if typeof(lookDir) == "Vector3" and lookDir.Magnitude < 1e6 and lookDir.Magnitude > 0.01 then lookDir.Unit else hrp.CFrame.LookVector
	local range = if action == "Shove" then GameConfig.Melee.ShoveRangeStuds else GameConfig.Melee.PunchRangeStuds
	if not hum.Sit and DuelHit(player, char, hrp, aimDir, range, action == "Shove") then return end
	local force = if action == "Shove" then GameConfig.Melee.ShoveImpulse else GameConfig.Melee.PunchImpulse
	local origin = hrp.Position + aimDir * (range * 0.5)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }

	local upVec = if math.abs(aimDir.Y) > 0.98 then Vector3.new(1, 0, 0) else Vector3.yAxis
	local hitDummies: { [Model]: BasePart } = {}
	local hitProps: { [Instance]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInBox(CFrame.lookAt(origin, origin + aimDir, upVec), Vector3.new(5.5, 6.0, range), params) do
		if part.Name == "HeavyBag" and part.Parent == Workspace:FindFirstChild("VenueGames")
			and not hum.Sit and (hrp.Position - part.Position).Magnitude <= range + 1 then
			require(script.Parent.Parent.World.VenueActivitiesService).hit(player, part, aimDir, force)
		end
		if part:GetAttribute("IsDecorative") == true or (part.Position - hrp.Position).Magnitude > range + 4 then continue end
		local dummy = findDummyModel(part)
		if dummy then
			local prev = hitDummies[dummy]
			if not prev or (part.Position - hrp.Position).Magnitude < (prev.Position - hrp.Position).Magnitude then
				hitDummies[dummy] = part
			end
		else
			local prop = findDestructible(part)
			if prop and not hitProps[prop] then
				hitProps[prop] = true
				smashDestructible(player, prop, aimDir, force)
			end
		end
	end
	for dummy, bestPart in hitDummies do hitDummy(player, dummy, bestPart, action :: "Punch" | "Shove", aimDir) end
end

function MeleeService.Init(serviceDeps: MeleeDeps?)
	if initialized then return end
	initialized = true
	deps = serviceDeps or {}
	Remotes.get(Remotes.Names.RequestMelee).OnServerEvent:Connect(onRequestMelee)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastPunchAt[player] = nil
		lastShoveAt[player] = nil
	end)
end
return MeleeService
