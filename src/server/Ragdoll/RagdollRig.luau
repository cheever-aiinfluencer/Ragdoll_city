--!strict
-- Server-authoritative ragdoll rig manager (R6 & R15). Tracks Motor6Ds, constraints, and safe recovery.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)

export type RagdollDeps = { OnRagdollChanged: ((model: Model, ragdolled: boolean) -> ())? }
type JointRecord = { motor: Motor6D, att0: Attachment, att1: Attachment, upperAngle: number, frictionTorque: number }
type RigState = {
	model: Model, humanoid: Humanoid, hrp: BasePart,
	joints: { JointRecord }, animConstraints: { AnimationConstraint }, constraints: { Instance },
	savedCollide: { [BasePart]: boolean }, savedPhys: { [BasePart]: PhysicalProperties | false },
	isRagdolled: boolean, grabbed: boolean, recoveryToken: number, destroyingConn: RBXScriptConnection?,
}

local RagdollRig = {}
local deps: RagdollDeps = {}
local rigStates: { [Model]: RigState } = {}
local ROOT_JOINTS: { [string]: boolean } = { RootJoint = true, Root = true, RootHip = true }
local RAGDOLL_PHYS = PhysicalProperties.new(1.15, 0.72, 0.06, 1.5, 2.0)

local function getUpperAngle(name: string): number
	local lower = string.lower(name)
	if string.find(lower, "neck") then return 32 end
	if string.find(lower, "waist") or string.find(lower, "spine") then return 36 end
	if string.find(lower, "elbow") or string.find(lower, "knee") then return 62 end
	if string.find(lower, "shoulder") or string.find(lower, "hip") then return 68 end
	if string.find(lower, "wrist") or string.find(lower, "ankle") then return 34 end
	return 58
end

local function getFrictionTorque(name: string): number
	local lower = string.lower(name)
	if string.find(lower, "spine") or string.find(lower, "waist") or string.find(lower, "hip") or string.find(lower, "shoulder") then
		return 2.6
	end
	if string.find(lower, "knee") or string.find(lower, "elbow") or string.find(lower, "neck") then
		return 1.6
	end
	if string.find(lower, "wrist") or string.find(lower, "ankle") then
		return 1.0
	end
	return 1.6
end

local function destroyConstraints(state: RigState)
	for _, inst in state.constraints do
		if inst.Parent then inst:Destroy() end
	end
	table.clear(state.constraints)
end

local function scheduleRecovery(state: RigState, delaySec: number)
	state.recoveryToken += 1
	local token = state.recoveryToken
	local safeDelay = math.clamp(delaySec, 0.4, GameConfig.Ragdoll.MaxRagdollDurationSec)
	task.delay(safeDelay, function()
		if rigStates[state.model] ~= state or state.recoveryToken ~= token then return end
		if state.isRagdolled and not state.grabbed and state.humanoid.Health > 0 and state.model.Parent then
			RagdollRig.ExitRagdoll(state.model)
		end
	end)
end

function RagdollRig.Init(initDeps: RagdollDeps?)
	if initDeps then deps = initDeps end
end

local function ensureHeadNeckJoint(model: Model)
	local head = model:FindFirstChild("Head")
	local upperTorso = model:FindFirstChild("UpperTorso")
	if not head or not head:IsA("BasePart") or not upperTorso or not upperTorso:IsA("BasePart") then return end

	local validNeck: Motor6D? = nil
	for _, desc in model:GetDescendants() do
		if desc:IsA("Motor6D") and (desc.Name == "Neck" or (desc.Part0 == upperTorso and desc.Part1 == head)) then
			if desc.Part0 == upperTorso and desc.Part1 == head then
				validNeck = desc
			else
				desc:Destroy()
			end
		elseif desc:IsA("AnimationConstraint") then
			local a0, a1 = desc.Attachment0, desc.Attachment1
			if desc.Name == "Neck" or (a0 and a0:IsDescendantOf(head)) or (a1 and a1:IsDescendantOf(head)) then
				desc:Destroy()
			end
		end
	end
	if validNeck then return end

	local torsoAtt = upperTorso:FindFirstChild("NeckRigAttachment")
	local headAtt = head:FindFirstChild("NeckRigAttachment")
	local c0 = if torsoAtt and torsoAtt:IsA("Attachment") then torsoAtt.CFrame else CFrame.new(0, upperTorso.Size.Y * 0.5, 0)
	local c1 = if headAtt and headAtt:IsA("Attachment") then headAtt.CFrame else CFrame.new(0, -head.Size.Y * 0.5, 0)
	head.CFrame = upperTorso.CFrame * c0 * c1:Inverse()
	local neck = Instance.new("Motor6D")
	neck.Name, neck.Part0, neck.Part1, neck.C0, neck.C1, neck.Parent = "Neck", upperTorso, head, c0, c1, head
end

function RagdollRig.SetupCharacter(model: Model): boolean
	if rigStates[model] then return true end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not humanoid or not hrp or not hrp:IsA("BasePart") then return false end

	humanoid.BreakJointsOnDeath = false
	ensureHeadNeckJoint(model)
	local joints: { JointRecord } = {}
	local animConstraints: { AnimationConstraint } = {}
	for _, desc in model:GetDescendants() do
		if desc:IsA("Motor6D") and not ROOT_JOINTS[desc.Name] and desc.Part0 and desc.Part1 then
			local att0 = Instance.new("Attachment")
			att0.Name, att0.CFrame, att0.Parent = "RagdollAtt0_" .. desc.Name, desc.C0, desc.Part0
			local att1 = Instance.new("Attachment")
			att1.Name, att1.CFrame, att1.Parent = "RagdollAtt1_" .. desc.Name, desc.C1, desc.Part1
			table.insert(joints, {
				motor = desc,
				att0 = att0,
				att1 = att1,
				upperAngle = getUpperAngle(desc.Name),
				frictionTorque = getFrictionTorque(desc.Name),
			})
		elseif desc:IsA("AnimationConstraint") then
			local att0 = desc.Attachment0
			local isRoot = ROOT_JOINTS[desc.Name] or (att0 ~= nil and att0.Parent == hrp)
			if not isRoot then
				table.insert(animConstraints, desc)
			end
		end
	end

	rigStates[model] = {
		model = model, humanoid = humanoid, hrp = hrp, joints = joints, animConstraints = animConstraints,
		constraints = {}, savedCollide = {}, savedPhys = {}, isRagdolled = false, grabbed = false, recoveryToken = 0,
		destroyingConn = model.Destroying:Connect(function() RagdollRig.Cleanup(model) end),
	}
	model:SetAttribute("IsRagdolled", false)
	model:SetAttribute("IsGrabbed", false)
	return true
end

function RagdollRig.EnterRagdoll(model: Model, duration: number?, impulse: Vector3?, hitPart: BasePart?, hitPos: Vector3?)
	if not model or not model.Parent or (not rigStates[model] and not RagdollRig.SetupCharacter(model)) then return end
	local state = rigStates[model]
	if not state then return end

	if not state.isRagdolled then
		state.isRagdolled = true
		destroyConstraints(state)
		table.clear(state.savedCollide)
		table.clear(state.savedPhys)

		for _, desc in model:GetDescendants() do
			if desc:IsA("BasePart") and not desc:GetAttribute("IsDecorative") and not desc:GetAttribute("ProstheticSlot") then
				state.savedCollide[desc] = desc.CanCollide
				desc.CanCollide = (desc ~= state.hrp)
				if desc ~= state.hrp then
					state.savedPhys[desc] = desc.CustomPhysicalProperties or false
					desc.CustomPhysicalProperties = RAGDOLL_PHYS
				end
			end
		end
		for _, rec in state.joints do
			local p0, p1 = rec.motor.Part0, rec.motor.Part1
			if rec.motor.Parent and p0 and p1 and rec.att0.Parent and rec.att1.Parent then
				rec.motor.Enabled = false
				local socket = Instance.new("BallSocketConstraint")
				socket.Name = "RagdollSocket_" .. rec.motor.Name
				socket.Attachment0, socket.Attachment1 = rec.att0, rec.att1
				socket.LimitsEnabled, socket.UpperAngle = true, rec.upperAngle
				socket.TwistLimitsEnabled, socket.TwistLowerAngle, socket.TwistUpperAngle = true, -32, 32
				socket.MaxFrictionTorque, socket.Parent = rec.frictionTorque, p0

				local noCol = Instance.new("NoCollisionConstraint")
				noCol.Name, noCol.Part0, noCol.Part1, noCol.Parent = "RagdollNoCol_" .. rec.motor.Name, p0, p1, p0
				table.insert(state.constraints, socket)
				table.insert(state.constraints, noCol)
			end
		end
		for _, ac in state.animConstraints do
			if ac.Parent then ac.Enabled = false end
		end

		if not Players:GetPlayerFromCharacter(model) and not state.hrp.Anchored then
			pcall(function() state.hrp:SetNetworkOwner(nil) end)
		end
		state.humanoid.PlatformStand = true
		state.humanoid.AutoRotate = false
		state.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		model:SetAttribute("IsRagdolled", true)
		if deps.OnRagdollChanged then deps.OnRagdollChanged(model, true) end
	end

	if impulse and impulse == impulse and impulse.Magnitude > 0.01 then
		local maxSpeed = GameConfig.Grab.MaxThrowSpeed * 1.15
		local clamped = if impulse.Magnitude > maxSpeed then impulse.Unit * maxSpeed else impulse
		local validHitPart = if hitPart and hitPart:IsDescendantOf(model) then hitPart else nil
		if validHitPart and hitPos and hitPos == hitPos then
			if not validHitPart.Anchored then
				validHitPart:ApplyImpulseAtPosition(clamped * 0.65 * math.clamp(validHitPart.AssemblyMass, 0.8, 14), hitPos)
			end
			local upper = model:FindFirstChild("UpperTorso")
			local torsoPart: BasePart = if upper and upper:IsA("BasePart") then upper else state.hrp
			if not torsoPart.Anchored then
				torsoPart:ApplyImpulse(clamped * 0.35 * math.clamp(torsoPart.AssemblyMass, 1.5, 18))
			end
		else
			local target = validHitPart or state.hrp
			if not target.Anchored then
				target:ApplyImpulse(clamped * math.clamp(target.AssemblyMass, 1, 18))
			end
		end
	end
	if model:GetAttribute("IsKnockedOut") == true or (duration ~= nil and duration <= 0) then
		state.recoveryToken += 1
	elseif not state.grabbed and state.humanoid.Health > 0 then
		scheduleRecovery(state, duration or GameConfig.Ragdoll.RecoveryDelaySec)
	end
end

function RagdollRig.ExitRagdoll(model: Model)
	local state = rigStates[model]
	if not state or not state.isRagdolled or state.humanoid.Health <= 0 or model:GetAttribute("IsKnockedOut") == true or not model.Parent then return end
	state.recoveryToken += 1
	state.isRagdolled = false
	destroyConstraints(state)

	for _, rec in state.joints do
		if rec.motor.Parent then rec.motor.Enabled = true end
	end
	for _, ac in state.animConstraints do
		if ac.Parent then ac.Enabled = true end
	end
	for part, prev in state.savedCollide do
		if part.Parent then part.CanCollide = prev end
	end
	table.clear(state.savedCollide)
	for part, prevPhys in state.savedPhys do
		if part.Parent then
			part.CustomPhysicalProperties = if prevPhys == false then nil else prevPhys
		end
	end
	table.clear(state.savedPhys)
	state.hrp.CanCollide = true

	local look = state.hrp.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local yaw = if flat.Magnitude > 0.01 then math.atan2(-flat.X, -flat.Z) else 0
	state.hrp.AssemblyLinearVelocity, state.hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	state.hrp.CFrame = CFrame.new(state.hrp.Position + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, yaw, 0)

	state.humanoid.PlatformStand = false
	state.humanoid.AutoRotate = true
	state.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	model:SetAttribute("IsRagdolled", false)
	if deps.OnRagdollChanged then deps.OnRagdollChanged(model, false) end
end

function RagdollRig.IsRagdolled(model: Model): boolean
	local state = rigStates[model]
	return if state then state.isRagdolled else false
end

function RagdollRig.SetGrabbed(model: Model, grabbed: boolean)
	local state = rigStates[model]
	if not state then
		if grabbed and RagdollRig.SetupCharacter(model) then state = rigStates[model] else return end
	end
	if not state then return end
	state.grabbed = grabbed
	model:SetAttribute("IsGrabbed", grabbed)
	if grabbed then
		state.recoveryToken += 1
	elseif state.isRagdolled and state.humanoid.Health > 0 and model:GetAttribute("IsKnockedOut") ~= true then
		scheduleRecovery(state, GameConfig.Ragdoll.RecoveryDelaySec)
	end
end

function RagdollRig.Cleanup(model: Model)
	local state = rigStates[model]
	if not state then return end
	rigStates[model] = nil
	state.recoveryToken += 1
	destroyConstraints(state)
	for _, rec in state.joints do
		if rec.att0.Parent then rec.att0:Destroy() end
		if rec.att1.Parent then rec.att1:Destroy() end
	end
	table.clear(state.joints)
	table.clear(state.savedCollide)
	table.clear(state.savedPhys)
	if state.destroyingConn then state.destroyingConn:Disconnect(); state.destroyingConn = nil end
end

return RagdollRig
