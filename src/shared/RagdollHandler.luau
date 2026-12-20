--!strict
-- Lightweight pre-built BallSocketConstraint ragdoll, hit-reaction stumble, and death cleanup handler.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)

export type RagdollDeps = {
	OnRagdollChanged: ((model: Model, ragdolled: boolean) -> ())?,
	OnCorpseCleanup: ((model: Model) -> ())?,
}
type JointEntry = { motor: Motor6D, socket: BallSocketConstraint, noCol: NoCollisionConstraint, att0: Attachment, att1: Attachment }
type RigState = {
	model: Model, humanoid: Humanoid, hrp: BasePart,
	joints: { JointEntry }, extraNoCols: { NoCollisionConstraint }, animConstraints: { AnimationConstraint },
	savedCollide: { [BasePart]: boolean }, savedTouch: { [BasePart]: boolean }, savedPhys: { [BasePart]: PhysicalProperties | false },
	isRagdolled: boolean, isDead: boolean, grabbed: boolean, recoveryToken: number,
	lastHitDir: Vector3?, lastHitPart: BasePart?, conns: { RBXScriptConnection },
}

local ROOT_JOINTS: { [string]: boolean } = { RootJoint = true, Root = true, RootHip = true }
local RAGDOLL_PHYS = PhysicalProperties.new(1.15, 0.72, 0.06, 1.5, 2.0)
local CORPSE_FADE_DELAY, CORPSE_FADE_STEPS, CORPSE_FADE_STEP_SEC = 6.5, 6, 0.25

local RagdollHandler = {}
local deps: RagdollDeps = {}
local states: { [Model]: RigState } = {}

local function upperAngleFor(name: string): number
	local l = string.lower(name)
	if string.find(l, "neck") then return 32 end
	if string.find(l, "wrist") or string.find(l, "ankle") then return 25 end
	return 45
end

local function frictionFor(name: string): number
	local l = string.lower(name)
	if string.find(l, "shoulder") or string.find(l, "hip") or string.find(l, "waist") then return 2.2 end
	return 1.4
end

local function setNetOwnerServer(model: Model, hrp: BasePart)
	if not Players:GetPlayerFromCharacter(model) and not hrp.Anchored then
		pcall(function() hrp:SetNetworkOwner(nil) end)
	end
end

local function findTorso(model: Model, fallback: BasePart): BasePart
	local t = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	return if t and t:IsA("BasePart") then t else fallback
end

local function setConstraintsEnabled(st: RigState, enabled: boolean)
	for _, j in st.joints do
		if j.motor.Parent then j.motor.Enabled = not enabled end
		if j.socket.Parent then j.socket.Enabled = enabled end
		if j.noCol.Parent then j.noCol.Enabled = enabled end
	end
	for _, nc in st.extraNoCols do if nc.Parent then nc.Enabled = enabled end end
	for _, ac in st.animConstraints do if ac.Parent then ac.Enabled = not enabled end end
end

local function scheduleRecovery(st: RigState, delaySec: number)
	st.recoveryToken += 1
	local token = st.recoveryToken
	local clamped = math.clamp(delaySec, 0.25, GameConfig.Ragdoll.MaxRagdollDurationSec)
	task.delay(clamped, function()
		if states[st.model] ~= st or st.recoveryToken ~= token then return end
		if st.isRagdolled and not st.isDead and not st.grabbed and st.humanoid.Health > 0 and st.model.Parent then
			RagdollHandler.ExitRagdoll(st.model)
		end
	end)
end

local function scheduleCorpseCleanup(st: RigState)
	task.delay(CORPSE_FADE_DELAY, function()
		if states[st.model] ~= st or not st.model.Parent then return end
		for i = 1, CORPSE_FADE_STEPS do
			if not st.model.Parent then return end
			local alpha = i / CORPSE_FADE_STEPS
			for _, d in st.model:GetDescendants() do
				if (d:IsA("BasePart") and d ~= st.hrp) or d:IsA("Decal") then
					d.Transparency = math.max(d.Transparency, alpha)
				end
			end
			task.wait(CORPSE_FADE_STEP_SEC)
		end
		if not st.model.Parent then return end
		if deps.OnCorpseCleanup then deps.OnCorpseCleanup(st.model)
		else st.model:Destroy() end
	end)
end

function RagdollHandler.Init(initDeps: RagdollDeps?)
	if initDeps then deps = initDeps end
end

function RagdollHandler.DisableIdleStates(humanoid: Humanoid, keepSeated: boolean?)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Flying, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.StrafingNoPhysics, false)
	if not keepSeated then humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end
end

function RagdollHandler.PreSetup(model: Model): boolean
	if states[model] then return true end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not hum or not hrp or not hrp:IsA("BasePart") then return false end

	hum.BreakJointsOnDeath = false
	RagdollHandler.DisableIdleStates(hum, model:GetAttribute("IsTrafficDriver") == true)
	local isR6 = hum.RigType == Enum.HumanoidRigType.R6
	local joints: { JointEntry }, extraNoCols: { NoCollisionConstraint }, anims: { AnimationConstraint } = {}, {}, {}

	for _, desc in model:GetDescendants() do
		if desc:IsA("Motor6D") and not ROOT_JOINTS[desc.Name] and desc.Part0 and desc.Part1 then
			local c0, c1 = desc.C0, desc.C1
			if isR6 and (desc.Name == "Left Hip" or desc.Name == "Right Hip") then
				c0 = CFrame.new(if desc.Name == "Left Hip" then -0.5 else 0.5, -1, 0) * desc.C0.Rotation
				c1 = CFrame.new(0, 1, 0) * desc.C1.Rotation
			end
			local p0, p1 = desc.Part0, desc.Part1
			local a0Name, a1Name = "RagdollAtt0_" .. desc.Name, "RagdollAtt1_" .. desc.Name
			local sockName, ncName = "RagdollSocket_" .. desc.Name, "RagdollNoCol_" .. desc.Name
			local exA0 = p0:FindFirstChild(a0Name)
			local a0 = if exA0 and exA0:IsA("Attachment") then exA0 else Instance.new("Attachment")
			a0.Name, a0.CFrame, a0.Parent = a0Name, c0, p0
			local exA1 = p1:FindFirstChild(a1Name)
			local a1 = if exA1 and exA1:IsA("Attachment") then exA1 else Instance.new("Attachment")
			a1.Name, a1.CFrame, a1.Parent = a1Name, c1, p1
			local exSock = p0:FindFirstChild(sockName)
			local sock = if exSock and exSock:IsA("BallSocketConstraint") then exSock else Instance.new("BallSocketConstraint")
			sock.Name, sock.Attachment0, sock.Attachment1 = sockName, a0, a1
			sock.LimitsEnabled, sock.UpperAngle = true, upperAngleFor(desc.Name)
			sock.TwistLimitsEnabled, sock.TwistLowerAngle, sock.TwistUpperAngle = true, -35, 35
			sock.MaxFrictionTorque, sock.Enabled, sock.Parent = frictionFor(desc.Name), false, p0
			local exNc = p0:FindFirstChild(ncName)
			local nc = if exNc and exNc:IsA("NoCollisionConstraint") then exNc else Instance.new("NoCollisionConstraint")
			nc.Name, nc.Part0, nc.Part1, nc.Enabled, nc.Parent = ncName, p0, p1, false, p0
			table.insert(joints, { motor = desc, socket = sock, noCol = nc, att0 = a0, att1 = a1 })
		elseif desc:IsA("AnimationConstraint") then
			local a0 = desc.Attachment0
			if not (ROOT_JOINTS[desc.Name] or (a0 ~= nil and a0.Parent == hrp)) then table.insert(anims, desc) end
		end
	end

	local lLeg = model:FindFirstChild(if isR6 then "Left Leg" else "LeftUpperLeg")
	local rLeg = model:FindFirstChild(if isR6 then "Right Leg" else "RightUpperLeg")
	if lLeg and rLeg and lLeg:IsA("BasePart") and rLeg:IsA("BasePart") then
		local exLegNc = lLeg:FindFirstChild("RagdollNoCol_UpperLegs")
		local legNc = if exLegNc and exLegNc:IsA("NoCollisionConstraint") then exLegNc else Instance.new("NoCollisionConstraint")
		legNc.Name, legNc.Part0, legNc.Part1, legNc.Enabled, legNc.Parent = "RagdollNoCol_UpperLegs", lLeg, rLeg, false, lLeg
		table.insert(extraNoCols, legNc)
	end

	local st: RigState = {
		model = model, humanoid = hum, hrp = hrp, joints = joints, extraNoCols = extraNoCols, animConstraints = anims,
		savedCollide = {}, savedTouch = {}, savedPhys = {}, isRagdolled = false, isDead = false, grabbed = false,
		recoveryToken = 0, lastHitDir = nil, lastHitPart = nil, conns = {},
	}
	states[model] = st
	setNetOwnerServer(model, hrp)
	model:SetAttribute("IsRagdolled", false)
	model:SetAttribute("IsGrabbed", false)
	model:SetAttribute("IsDeadRagdoll", false)
	table.insert(st.conns, hum.Died:Connect(function() RagdollHandler.TriggerDeathRagdoll(model, st.lastHitDir, st.lastHitPart) end))
	table.insert(st.conns, model.Destroying:Connect(function() RagdollHandler.Cleanup(model) end))
	return true
end

function RagdollHandler.RecordHit(model: Model, hitPart: BasePart?, hitDir: Vector3?)
	local st = states[model]
	if not st then return end
	if hitPart and hitPart:IsDescendantOf(model) then st.lastHitPart = hitPart end
	if hitDir and hitDir == hitDir and hitDir.Magnitude > 0.01 then st.lastHitDir = hitDir.Unit end
end

function RagdollHandler.EnterRagdoll(model: Model, duration: number?, impulse: Vector3?, hitPart: BasePart?, hitPos: Vector3?)
	if not model or not model.Parent or (not states[model] and not RagdollHandler.PreSetup(model)) then return end
	local st = states[model]
	if not st or st.isDead then return end
	if not st.isRagdolled then
		st.isRagdolled = true
		table.clear(st.savedCollide); table.clear(st.savedTouch); table.clear(st.savedPhys)
		for _, desc in model:GetDescendants() do
			if desc:IsA("BasePart") and not desc:GetAttribute("IsDecorative") and not desc:GetAttribute("ProstheticSlot") then
				st.savedCollide[desc], st.savedTouch[desc] = desc.CanCollide, desc.CanTouch
				desc.CanCollide, desc.CanTouch = (desc ~= st.hrp), false
				if desc ~= st.hrp then
					st.savedPhys[desc] = desc.CustomPhysicalProperties or false
					desc.CustomPhysicalProperties = RAGDOLL_PHYS
				end
			end
		end
		setConstraintsEnabled(st, true)
		setNetOwnerServer(model, st.hrp)
		st.humanoid.PlatformStand, st.humanoid.AutoRotate = true, false
		st.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		model:SetAttribute("IsRagdolled", true)
		if deps.OnRagdollChanged then deps.OnRagdollChanged(model, true) end
	end
	if impulse and impulse == impulse and impulse.Magnitude > 0.01 then
		local maxSpd = GameConfig.Grab.MaxThrowSpeed * 1.15
		local vec = if impulse.Magnitude > maxSpd then impulse.Unit * maxSpd else impulse
		local valid = if hitPart and hitPart:IsDescendantOf(model) then hitPart else nil
		local target = valid or st.hrp
		if not target.Anchored then
			if valid and hitPos and hitPos == hitPos then valid:ApplyImpulseAtPosition(vec * 0.65 * math.clamp(valid.AssemblyMass, 0.8, 14), hitPos)
			else target:ApplyImpulse(vec * math.clamp(target.AssemblyMass, 1, 18)) end
		end
		local torso = findTorso(model, st.hrp)
		if valid and torso ~= valid and not torso.Anchored then torso:ApplyImpulse(vec * 0.35 * math.clamp(torso.AssemblyMass, 1.5, 18)) end
	end
	if model:GetAttribute("IsKnockedOut") == true or (duration ~= nil and duration <= 0) then st.recoveryToken += 1
	elseif not st.grabbed and st.humanoid.Health > 0 then scheduleRecovery(st, duration or GameConfig.Ragdoll.RecoveryDelaySec) end
end

function RagdollHandler.ApplyHitReaction(model: Model, hitPart: BasePart?, hitDir: Vector3, impulseSpeed: number?, stumbleSec: number?)
	if not model or not model.Parent or (not states[model] and not RagdollHandler.PreSetup(model)) then return end
	local st = states[model]
	if not st then return end
	local dir = if hitDir == hitDir and hitDir.Magnitude > 0.01 then hitDir.Unit else -st.hrp.CFrame.LookVector
	RagdollHandler.RecordHit(model, hitPart, dir)
	local dur, now = stumbleSec or 0.6, os.clock()
	model:SetAttribute("LastHitAt", now)
	model:SetAttribute("LastHitDir", dir)
	model:SetAttribute("StumbleUntil", now + dur + 0.85)
	if st.isDead or st.humanoid.Health <= 0 or model:GetAttribute("IsKnockedOut") == true then
		RagdollHandler.TriggerDeathRagdoll(model, dir, hitPart)
		return
	end
	RagdollHandler.EnterRagdoll(model, dur, dir * (impulseSpeed or 16), hitPart)
end

function RagdollHandler.TriggerDeathRagdoll(model: Model, hitDir: Vector3?, hitPart: BasePart?)
	if not model or not model.Parent or (not states[model] and not RagdollHandler.PreSetup(model)) then return end
	local st = states[model]
	if not st or st.isDead then return end
	st.isDead, st.isRagdolled, st.recoveryToken = true, true, st.recoveryToken + 1
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") and not desc:GetAttribute("IsDecorative") and not desc:GetAttribute("ProstheticSlot") then
			desc.CanCollide, desc.CanTouch, desc.CanQuery = (desc ~= st.hrp), false, false
		end
	end
	setConstraintsEnabled(st, true)
	setNetOwnerServer(model, st.hrp)
	st.humanoid.PlatformStand, st.humanoid.AutoRotate = true, false
	st.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	local dir = if hitDir and hitDir == hitDir and hitDir.Magnitude > 0.01 then hitDir.Unit else (st.lastHitDir or -st.hrp.CFrame.LookVector)
	local torso = findTorso(model, st.hrp)
	if not torso.Anchored then torso.AssemblyLinearVelocity = dir * 12 + Vector3.new(0, 2, 0) end
	if hitPart and hitPart:IsDescendantOf(model) and hitPart ~= st.hrp and not hitPart.Anchored then
		hitPart.AssemblyLinearVelocity = dir * 16 + Vector3.new(0, 2.5, 0)
	end
	model:SetAttribute("IsRagdolled", true); model:SetAttribute("IsDeadRagdoll", true); model:SetAttribute("IsKnockedOut", true)
	if deps.OnRagdollChanged then deps.OnRagdollChanged(model, true) end
	scheduleCorpseCleanup(st)
end

function RagdollHandler.ExitRagdoll(model: Model)
	local st = states[model]
	if not st or not st.isRagdolled or st.isDead or st.humanoid.Health <= 0 or model:GetAttribute("IsKnockedOut") == true or not model.Parent then return end
	st.recoveryToken += 1; st.isRagdolled = false
	setConstraintsEnabled(st, false)
	for part, prev in st.savedCollide do if part.Parent then part.CanCollide = prev end end
	for part, prev in st.savedTouch do if part.Parent then part.CanTouch = prev end end
	for part, prev in st.savedPhys do if part.Parent then part.CustomPhysicalProperties = if prev == false then nil else prev end end
	st.hrp.CanCollide = false
	table.clear(st.savedCollide); table.clear(st.savedTouch); table.clear(st.savedPhys)
	local flat = Vector3.new(st.hrp.CFrame.LookVector.X, 0, st.hrp.CFrame.LookVector.Z)
	local yaw = if flat.Magnitude > 0.01 then math.atan2(-flat.X, -flat.Z) else 0
	st.hrp.AssemblyLinearVelocity, st.hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	st.hrp.CFrame = CFrame.new(st.hrp.Position + Vector3.new(0, 1.25, 0)) * CFrame.Angles(0, yaw, 0)
	st.humanoid.PlatformStand, st.humanoid.AutoRotate = false, true
	st.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	model:SetAttribute("IsRagdolled", false)
	if deps.OnRagdollChanged then deps.OnRagdollChanged(model, false) end
end

function RagdollHandler.IsRagdolled(model: Model): boolean return states[model] ~= nil and states[model].isRagdolled end
function RagdollHandler.SetGrabbed(model: Model, grabbed: boolean)
	local st = states[model] or (if grabbed and RagdollHandler.PreSetup(model) then states[model] else nil)
	if not st then return end
	st.grabbed = grabbed; model:SetAttribute("IsGrabbed", grabbed)
	if grabbed then st.recoveryToken += 1
	elseif st.isRagdolled and not st.isDead and st.humanoid.Health > 0 and model:GetAttribute("IsKnockedOut") ~= true then
		scheduleRecovery(st, GameConfig.Ragdoll.RecoveryDelaySec)
	end
end

function RagdollHandler.Cleanup(model: Model)
	local st = states[model]
	if not st then return end
	states[model] = nil; st.recoveryToken += 1
	for _, c in st.conns do c:Disconnect() end
	table.clear(st.conns)
	for _, j in st.joints do
		if j.socket.Parent then j.socket:Destroy() end
		if j.noCol.Parent then j.noCol:Destroy() end
		if j.att0.Parent then j.att0:Destroy() end
		if j.att1.Parent then j.att1:Destroy() end
	end
	for _, nc in st.extraNoCols do if nc.Parent then nc:Destroy() end end
	table.clear(st.joints); table.clear(st.extraNoCols); table.clear(st.savedCollide); table.clear(st.savedTouch); table.clear(st.savedPhys)
end

return RagdollHandler
