--!strict
-- Server-authoritative per-limb HP, fractures, limp/crawl penalties, and impact VFX broadcasts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type RagdollRigLike = {
	EnterRagdoll: (model: Model, duration: number?, impulse: Vector3?, hitPart: BasePart?) -> (),
	ExitRagdoll: (model: Model) -> (),
	IsRagdolled: (model: Model) -> boolean,
}
export type LimbDamageDeps = {
	RagdollRig: RagdollRigLike,
	OnLimbFracture: ((model: Model, limb: Types.LimbId, attacker: Player?) -> ())?,
	OnDummyKnockedOut: ((model: Model, attacker: Player?) -> ())?,
	OnStuntEvent: ((eventName: string, player: Player?, data: { [string]: any }?) -> ())?,
}
export type LimbStateSnapshot = {
	HP: { [Types.LimbId]: number }, Fractured: { [Types.LimbId]: boolean },
	Injured: { [Types.LimbId]: boolean },
	IsLimping: boolean, IsCrawling: boolean, IsKnockedOut: boolean, FracturedCount: number,
}
type InternalState = {
	model: Model, humanoid: Humanoid, baseWalkSpeed: number,
	hp: { [Types.LimbId]: number }, fractured: { [Types.LimbId]: boolean }, injured: { [Types.LimbId]: boolean },
	isLimping: boolean, isCrawling: boolean, isKnockedOut: boolean, fracturedCount: number,
	destroyingConn: RBXScriptConnection?,
}

local ALL_LIMBS: { Types.LimbId } = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local PART_TO_LIMB: { [string]: Types.LimbId } = {
	Head = "Head",
	Torso = "Torso", UpperTorso = "Torso", LowerTorso = "Torso", HumanoidRootPart = "Torso",
	LeftArm = "LeftArm", ["Left Arm"] = "LeftArm", LeftUpperArm = "LeftArm", LeftLowerArm = "LeftArm", LeftHand = "LeftArm",
	RightArm = "RightArm", ["Right Arm"] = "RightArm", RightUpperArm = "RightArm", RightLowerArm = "RightArm", RightHand = "RightArm",
	LeftLeg = "LeftLeg", ["Left Leg"] = "LeftLeg", LeftUpperLeg = "LeftLeg", LeftLowerLeg = "LeftLeg", LeftFoot = "LeftLeg",
	RightLeg = "RightLeg", ["Right Leg"] = "RightLeg", RightUpperLeg = "RightLeg", RightLowerLeg = "RightLeg", RightFoot = "RightLeg",
}

local LimbDamage = {}
local deps: LimbDamageDeps? = nil
local states: { [Model]: InternalState } = {}
local vfxRemote: RemoteEvent? = nil

local function resolveLimb(partOrLimb: BasePart | string): (Types.LimbId, BasePart?)
	if typeof(partOrLimb) == "Instance" then
		local part = partOrLimb :: BasePart
		return PART_TO_LIMB[part.Name] or "Torso", part
	end
	return PART_TO_LIMB[partOrLimb :: string] or "Torso", nil
end

function LimbDamage.SetMovementSpeed(model: Model, speed: number): boolean
	local state = states[model]
	if not state then return false end
	state.baseWalkSpeed = speed
	state.humanoid.WalkSpeed = if state.isCrawling then math.min(speed, math.max(3, speed * 0.35))
		elseif state.isLimping then math.min(speed, math.max(5.5, speed * 0.58))
		else speed
	return true
end

local function syncMobility(state: InternalState)
	local lLeg, rLeg = state.fractured.LeftLeg, state.fractured.RightLeg
	local lInj, rInj = state.injured.LeftLeg, state.injured.RightLeg
	state.isCrawling = lLeg and rLeg
	state.isLimping = (lLeg or rLeg or lInj or rInj) and not state.isCrawling
	LimbDamage.SetMovementSpeed(state.model, state.baseWalkSpeed)
	state.model:SetAttribute("IsLimping", state.isLimping)
	state.model:SetAttribute("IsCrawling", state.isCrawling)
	state.model:SetAttribute("IsKnockedOut", state.isKnockedOut)
	state.model:SetAttribute("FracturedCount", state.fracturedCount)
end

function LimbDamage.Init(initDeps: LimbDamageDeps)
	assert(initDeps and initDeps.RagdollRig, "[LimbDamage] Init requires deps.RagdollRig")
	deps = initDeps
	vfxRemote = Remotes.get(Remotes.Names.VfxImpactEvent)
end

function LimbDamage.RegisterDummy(model: Model)
	if states[model] or not model.Parent then return end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	local baseHp = GameConfig.Ragdoll.BaseLimbHP
	local hpMap: { [Types.LimbId]: number }, fracMap: { [Types.LimbId]: boolean }, injMap: { [Types.LimbId]: boolean } = {}, {}, {}
	for _, limb in ALL_LIMBS do
		hpMap[limb], fracMap[limb], injMap[limb] = baseHp, false, false
		model:SetAttribute("LimbHP_" .. limb, baseHp)
		model:SetAttribute("LimbFractured_" .. limb, false)
		model:SetAttribute("LimbInjured_" .. limb, false)
	end

	local state: InternalState = {
		model = model, humanoid = humanoid,
		baseWalkSpeed = if humanoid.WalkSpeed > 0 then humanoid.WalkSpeed else 16,
		hp = hpMap, fractured = fracMap, injured = injMap,
		isLimping = false, isCrawling = false, isKnockedOut = false, fracturedCount = 0,
		destroyingConn = model.Destroying:Connect(function() LimbDamage.Cleanup(model) end),
	}
	states[model] = state
	syncMobility(state)
end

function LimbDamage.ApplyLimbDamage(
	model: Model, partOrLimb: BasePart | string, amount: number, impulse: Vector3?, attacker: Player?
)
	if not model or not model.Parent then return end
	if not states[model] then LimbDamage.RegisterDummy(model) end
	local state = states[model]
	if not state then return end

	local pendingKind = model:GetAttribute("_PendingHitKind")
	local pendingPos = model:GetAttribute("_PendingHitPos")
	local pendingNormal = model:GetAttribute("_PendingHitNormal")
	if pendingKind ~= nil then model:SetAttribute("_PendingHitKind", nil) end
	if pendingPos ~= nil then model:SetAttribute("_PendingHitPos", nil) end
	if pendingNormal ~= nil then model:SetAttribute("_PendingHitNormal", nil) end
	local hitKind: ("Impact" | "Gun" | "Explosion") = if pendingKind == "Gun" or pendingKind == "Explosion" then pendingKind else "Impact"
	model:SetAttribute("LastHitKind", hitKind)

	local welcome = attacker ~= nil and attacker:GetAttribute("CityIntroStep")==1 and model:GetAttribute("Zone")=="Street"
		and not state.isKnockedOut and amount>0 and not attacker:GetAttribute("StreetPaid")
	if welcome and attacker then
		require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(attacker,2,"FirstNpcInteraction")
		require(script.Parent.Parent.Data.StarterOnboardingService).NotifyEvent(attacker,"StreetWelcome")
		impulse=(impulse or Vector3.new(-9,16,-15))*1.4
	end
	local dmg = math.max(0, amount)
	if dmg > 0 then
		if attacker then
			model:SetAttribute("LastAttackerUserId", attacker.UserId)
			model:SetAttribute("LastAttackerAt", os.clock())
		else
			model:SetAttribute("LastAttackerUserId", nil)
			model:SetAttribute("LastAttackerAt", nil)
		end
	end
	local limbId, hitPart = resolveLimb(partOrLimb)
	local newHp = math.max(0, state.hp[limbId] - dmg)
	state.hp[limbId] = newHp
	model:SetAttribute("LimbHP_" .. limbId, newHp)
	if (limbId == "LeftLeg" or limbId == "RightLeg") and dmg >= 10 and not state.injured[limbId] then
		state.injured[limbId] = true
		model:SetAttribute("LimbInjured_" .. limbId, true)
	end

	local impMag = if impulse and impulse == impulse then impulse.Magnitude else 0
	local justFractured = false
	if not state.fractured[limbId]
		and (welcome or newHp <= GameConfig.Ragdoll.FractureThresholdHP or impMag >= GameConfig.Ragdoll.ImpactForceToFracture)
	then
		state.fractured[limbId] = true
		state.fracturedCount += 1
		model:SetAttribute("LimbFractured_" .. limbId, true)
		justFractured = true
	end

	if dmg > 0 and state.humanoid.Health > 1 then
		state.humanoid.Health = math.max(1, state.humanoid.Health - dmg * 0.45)
	end
	local justKO = false
	if not state.isKnockedOut and (state.hp.Head <= 0 or state.hp.Torso <= 0 or state.fracturedCount >= 4 or state.humanoid.Health <= 1) then
		state.isKnockedOut, justKO = true, true
		state.humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		state.humanoid.Health = 0
	end
	syncMobility(state)

	local d = deps
	local isNonLethalGun = hitKind == "Gun" and not justKO and not state.isKnockedOut and not justFractured
	if d and not isNonLethalGun and not state.isKnockedOut and (justFractured or impMag >= GameConfig.Ragdoll.ImpactForceToRagdoll or dmg >= 25) then
		local dur = if justFractured then GameConfig.Ragdoll.RecoveryDelaySec + 1.1 else GameConfig.Ragdoll.RecoveryDelaySec
		d.RagdollRig.EnterRagdoll(model, dur, impulse, hitPart)
	end

	if vfxRemote and (dmg >= 4 or justFractured or impMag >= GameConfig.Ragdoll.ImpactForceToRagdoll) then
		model:SetAttribute("LastHitAt", os.clock())
		local anchor = hitPart or model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		local pos = if typeof(pendingPos) == "Vector3"
			then pendingPos
			elseif anchor and anchor:IsA("BasePart") then anchor.Position
			else model:GetPivot().Position
		local normal = if typeof(pendingNormal) == "Vector3" and pendingNormal.Magnitude > 0.01
			then pendingNormal.Unit
			elseif impulse and impMag > 0.01 then -impulse.Unit
			else Vector3.yAxis
		local payload: Types.VfxImpactPayload = {
			Position = pos,
			Normal = normal,
			Intensity = math.clamp(math.max(dmg / 60, impMag / 90), 0.2, 1),
			BoneBroken = justFractured,
			AttackerUserId = if attacker then attacker.UserId else nil,
			WelcomeUserId = if welcome and attacker then attacker.UserId else nil,
			Limb = limbId,
			TargetModel = model,
			HitKind = hitKind,
		}
		vfxRemote:FireAllClients(payload)
	end

	if d then
		if justFractured then
			if d.OnLimbFracture then d.OnLimbFracture(model, limbId, attacker) end
			if d.OnStuntEvent then d.OnStuntEvent("BoneCrack", attacker, { Model = model, Limb = limbId }) end
		end
		if justKO then
			if model:GetAttribute("GangLeader") and not model:GetAttribute("DroppedGold") then
				model:SetAttribute("DroppedGold", true)
				task.spawn(require(script.Parent.Parent.World.Briefcase), model:GetPivot().Position)
			end
			if d.OnDummyKnockedOut then d.OnDummyKnockedOut(model, attacker) end
			if d.OnStuntEvent then d.OnStuntEvent("DummyKO", attacker, { Model = model, Limb = limbId }) end
		end
	end
end

function LimbDamage.HealDummy(model: Model)
	local state = states[model]
	if not state or not model.Parent then return end
	local baseHp = GameConfig.Ragdoll.BaseLimbHP
	for _, limb in ALL_LIMBS do
		state.hp[limb], state.fractured[limb], state.injured[limb] = baseHp, false, false
		model:SetAttribute("LimbHP_" .. limb, baseHp)
		model:SetAttribute("LimbFractured_" .. limb, false)
		model:SetAttribute("LimbInjured_" .. limb, false)
	end
	state.isKnockedOut, state.fracturedCount = false, 0
	model:SetAttribute("LastHitKind", nil)
	model:SetAttribute("LastAttackerUserId", nil)
	model:SetAttribute("LastAttackerAt", nil)
	state.humanoid.Health = state.humanoid.MaxHealth
	state.humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	syncMobility(state)
	if deps and deps.RagdollRig.IsRagdolled(model) then deps.RagdollRig.ExitRagdoll(model) end
end

function LimbDamage.GetLimbState(model: Model): LimbStateSnapshot?
	local state = states[model]
	if not state then return nil end
	return {
		HP = table.clone(state.hp), Fractured = table.clone(state.fractured),
		Injured = table.clone(state.injured),
		IsLimping = state.isLimping, IsCrawling = state.isCrawling,
		IsKnockedOut = state.isKnockedOut, FracturedCount = state.fracturedCount,
	}
end

function LimbDamage.Cleanup(model: Model)
	local state = states[model]
	if not state then return end
	states[model] = nil
	if state.destroyingConn then state.destroyingConn:Disconnect(); state.destroyingConn = nil end
end

return LimbDamage
