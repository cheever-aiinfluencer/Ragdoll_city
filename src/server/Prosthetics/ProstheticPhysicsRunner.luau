--!strict
-- Manages installed cybernetic prosthetics and drives all active prosthetic physics on one 0.25s Heartbeat loop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RigBuilder = require(script.Parent:WaitForChild("ProstheticRigBuilder") :: ModuleScript)

export type ProstheticRunnerDeps = { RagdollRig: { [string]: any }?, LimbDamage: { [string]: any }?, NpcBrain: { [string]: any }? }
type DummyRecord = {
	Model: Model, Installed: { [string]: string }, Timers: { [string]: number },
	SavedPhys: { [BasePart]: PhysicalProperties? }, DestroyingConn: RBXScriptConnection?,
}

local TICK_SEC, MAGNET_RADIUS = 0.25, 22
local BOUNCY_PHYS = PhysicalProperties.new(0.7, 0.25, 0.96, 1, 100)
local SLOTS: { string } = { "Legs", "Arms", "Head", "Back" }

local ProstheticPhysicsRunner = {}
local depsRef: ProstheticRunnerDeps = {}
local tracked: { [Model]: DummyRecord } = {}
local heartbeatConn: RBXScriptConnection? = nil
local accumulator = 0

local function getRoot(model: Model): BasePart?
	local p = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
	return if p and p:IsA("BasePart") then p else nil
end
local function isRagdolled(model: Model): boolean
	return model:GetAttribute("IsRagdolled") == true or (depsRef.RagdollRig ~= nil and type(depsRef.RagdollRig.IsRagdolled) == "function" and depsRef.RagdollRig.IsRagdolled(model) == true)
end
local function getMood(model: Model): string
	if depsRef.NpcBrain and type(depsRef.NpcBrain.GetNpcState) == "function" then
		local m = depsRef.NpcBrain.GetNpcState(model)
		if type(m) == "string" and m ~= "" then return m end
	end
	local attr = model:GetAttribute("Mood")
	return if type(attr) == "string" then attr else "Idle"
end
local function isLooseProp(part: BasePart): boolean
	if part.Anchored or part.AssemblyMass > 65 then return false end
	local anc = part:FindFirstAncestorOfClass("Model")
	return anc == nil or (anc:GetAttribute("IsDummy") ~= true and Players:GetPlayerFromCharacter(anc) == nil)
end
local function queryRadius(origin: Vector3, radius: number, exclude: Model): { BasePart }
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { exclude }
	return workspace:GetPartBoundsInRadius(origin, radius, params)
end
local function setSpringElasticity(rec: DummyRecord, enable: boolean)
	if enable then
		for _, key in { "LeftLeg", "RightLeg", "Torso" } do
			local limb = RigBuilder.FindLimb(rec.Model, key)
			if limb then
				if rec.SavedPhys[limb] == nil then rec.SavedPhys[limb] = limb.CustomPhysicalProperties end
				limb.CustomPhysicalProperties = BOUNCY_PHYS
			end
		end
		return
	end
	for part, orig in rec.SavedPhys do
		if part.Parent then part.CustomPhysicalProperties = orig end
	end
	table.clear(rec.SavedPhys)
end
local function cleanupRecord(model: Model, stripParts: boolean)
	local rec = tracked[model]
	if not rec then return end
	tracked[model] = nil
	if rec.DestroyingConn then rec.DestroyingConn:Disconnect(); rec.DestroyingConn = nil end
	if stripParts and model.Parent then
		setSpringElasticity(rec, false)
		for slot in rec.Installed do RigBuilder.ClearSlot(model, slot :: Types.ProstheticSlot) end
	end
end

local function stepSpringLegs(rec: DummyRecord, root: BasePart, rag: boolean, now: number)
	local mass = math.clamp(root.AssemblyMass, 1, 18)
	if rag and (root.AssemblyLinearVelocity.Y < -10 or root.Position.Y < 4.5) and now >= (rec.Timers.Bounce or 0) then
		rec.Timers.Bounce = now + 0.85
		root:ApplyImpulse(Vector3.new(math.random(-14, 14), 52, math.random(-14, 14)) * mass)
	elseif not rag and rec.Model:GetAttribute("IsGrabbed") ~= true and now >= (rec.Timers.Leap or 0) then
		local hum = rec.Model:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and math.abs(root.AssemblyLinearVelocity.Y) < 4 then
			rec.Timers.Leap, hum.Jump = now + 2.8, true
			root:ApplyImpulse((root.CFrame.LookVector * 18 + Vector3.new(0, 56, 0)) * mass)
		end
	end
end

local function stepJetpackArm(rec: DummyRecord, root: BasePart, rag: boolean, mood: string, now: number, force: boolean?)
	local active = force == true or rag or mood == "Fighting"
	local interval = if active then 0.55 else 3.2
	if not force and now < (rec.Timers.JetArm or 0) then return end
	rec.Timers.JetArm = now + interval
	local arm = RigBuilder.FindLimb(rec.Model, "RightArm") or root
	local folder = rec.Model:FindFirstChild(RigBuilder.GetSlotTag("Arms"))
	local sparks = if folder then folder:FindFirstChild("JetArmSparks", true) else nil
	if sparks and sparks:IsA("ParticleEmitter") then sparks:Emit(18) end
	local mass = math.clamp(root.AssemblyMass, 1, 18)
	local raw = -arm.CFrame.UpVector + Vector3.new((math.random() - 0.5) * 1.4, 0.65, (math.random() - 0.5) * 1.4)
	if force and depsRef.RagdollRig and type(depsRef.RagdollRig.EnterRagdoll) == "function" then
		depsRef.RagdollRig.EnterRagdoll(rec.Model, 2.2, (if raw.Magnitude > 0.01 then raw.Unit else Vector3.yAxis) * 44)
	end
	arm:ApplyImpulse((if raw.Magnitude > 0.01 then raw.Unit else Vector3.yAxis) * 58 * mass * 0.78)
	root:ApplyAngularImpulse(Vector3.new(22, 48, 28) * mass)
	if force or now >= (rec.Timers.JetArmFx or 0) then
		rec.Timers.JetArmFx = now + 0.75
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FlameCone", arm.Position, -arm.CFrame.UpVector)
	end
end

local function stepMagnetHead(rec: DummyRecord, now: number)
	if now < (rec.Timers.Magnet or 0) then return end
	rec.Timers.Magnet = now + 0.5
	local head = RigBuilder.FindLimb(rec.Model, "Head")
	if not head then return end
	local pulled, targetPos = 0, head.Position + Vector3.new(0, 1.3, 0)
	for _, part in queryRadius(head.Position, MAGNET_RADIUS, rec.Model) do
		if pulled >= 8 then break end
		local diff = targetPos - part.Position
		if isLooseProp(part) and diff.Magnitude > 1.5 then
			part:ApplyImpulse((diff.Unit * 34 + Vector3.new(0, 11, 0)) * math.clamp(part.AssemblyMass, 0.5, 10))
			pulled += 1
		end
	end
end

local function stepWreckingArm(rec: DummyRecord, root: BasePart, rag: boolean, mood: string, now: number, force: boolean?)
	if not force and (rag or (mood ~= "Fighting" and mood ~= "Chasing") or now < (rec.Timers.Wreck or 0)) then return end
	rec.Timers.Wreck = now + 1.1
	local origin = (RigBuilder.FindLimb(rec.Model, "RightArm") or root).Position
	if force then Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("Shockwave", origin, Vector3.yAxis) end
	local dummies = workspace:FindFirstChild("Dummies")
	if dummies then
		for _, other in dummies:GetChildren() do
			local oRoot = if other ~= rec.Model and other:IsA("Model") then getRoot(other) else nil
			if oRoot and (oRoot.Position - origin).Magnitude <= 8.5 then
				local delta = oRoot.Position - root.Position + Vector3.new(0, 0.45, 0)
				local smash = (if delta.Magnitude > 0.01 then delta.Unit else Vector3.yAxis) * 78
				if depsRef.LimbDamage and type(depsRef.LimbDamage.ApplyLimbDamage) == "function" then depsRef.LimbDamage.ApplyLimbDamage(other, "Torso", 32, smash, nil) end
				if depsRef.RagdollRig and type(depsRef.RagdollRig.EnterRagdoll) == "function" then depsRef.RagdollRig.EnterRagdoll(other, 3.0, smash) end
				break
			end
		end
	end
	for _, part in queryRadius(origin, 9, rec.Model) do
		if isLooseProp(part) then
			local out = part.Position - origin + Vector3.new(0, 0.5, 0)
			part:ApplyImpulse((if out.Magnitude > 0.01 then out.Unit else Vector3.yAxis) * 64 * math.clamp(part.AssemblyMass, 0.5, 10))
		end
	end
end

local function stepThrusterPack(rec: DummyRecord, root: BasePart, rag: boolean, mood: string, now: number, force: boolean?)
	local active = force == true or rag or mood == "Panicking"
	local interval = if active then 0.55 else 3.4
	if not force and now < (rec.Timers.Thruster or 0) then return end
	rec.Timers.Thruster = now + interval
	local torso = RigBuilder.FindLimb(rec.Model, "Torso") or root
	local flat = Vector3.new(torso.CFrame.LookVector.X, 0, torso.CFrame.LookVector.Z)
	local fwd = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, 1)
	if force and depsRef.RagdollRig and type(depsRef.RagdollRig.EnterRagdoll) == "function" then
		depsRef.RagdollRig.EnterRagdoll(rec.Model, 2.0, fwd * 52 + Vector3.new(0, 24, 0))
	end
	root:ApplyImpulse((fwd * 66 + Vector3.new(0, 28, 0)) * math.clamp(root.AssemblyMass, 1, 18))
	Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FlameCone", torso.Position - fwd * 1.1, -fwd)
end
local function tickAll(now: number)
	for model, rec in tracked do
		local root = if model.Parent then getRoot(model) else nil
		if not model.Parent then cleanupRecord(model, false); continue end
		if not root then continue end
		local rag, mood = isRagdolled(model), getMood(model)
		if rec.Installed.Legs == "SpringLegs" then stepSpringLegs(rec, root, rag, now) end
		if rec.Installed.Arms == "JetpackArm" then stepJetpackArm(rec, root, rag, mood, now) end
		if rec.Installed.Head == "MagnetHead" then stepMagnetHead(rec, now) end
		if rec.Installed.Arms == "WreckingArm" then stepWreckingArm(rec, root, rag, mood, now) end
		if rec.Installed.Back == "ThrusterPack" then stepThrusterPack(rec, root, rag, mood, now) end
	end
end
function ProstheticPhysicsRunner.Init(deps: ProstheticRunnerDeps?)
	if deps then depsRef = deps end
	if heartbeatConn then return end
	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= TICK_SEC then accumulator = 0; tickAll(os.clock()) end
	end)
end
function ProstheticPhysicsRunner.InstallProsthetic(dummy: Model, prostheticId: Types.ProstheticId): boolean
	local spec = if dummy and dummy.Parent then AlchemyCatalog.Prosthetics[prostheticId] else nil
	if not spec then return false end
	if not heartbeatConn then ProstheticPhysicsRunner.Init(nil) end
	local rec = tracked[dummy]
	if not rec then
		rec = { Model = dummy, Installed = {}, Timers = {}, SavedPhys = {}, DestroyingConn = dummy.Destroying:Connect(function() cleanupRecord(dummy, false) end) }
		tracked[dummy] = rec
	end
	if spec.Slot == "Legs" and rec.Installed.Legs == "SpringLegs" and prostheticId ~= "SpringLegs" then setSpringElasticity(rec, false) end
	if not RigBuilder.Build(dummy, prostheticId, spec.Slot) then return false end
	rec.Installed[spec.Slot] = prostheticId
	if prostheticId == "SpringLegs" then setSpringElasticity(rec, true) end
	local root = getRoot(dummy)
	if root then
		local now = os.clock()
		if prostheticId == "SpringLegs" then rec.Timers.Leap, rec.Timers.Bounce = 0, 0; stepSpringLegs(rec, root, isRagdolled(dummy), now)
		elseif prostheticId == "JetpackArm" then stepJetpackArm(rec, root, true, "Fighting", now, true)
		elseif prostheticId == "MagnetHead" then rec.Timers.Magnet = 0; stepMagnetHead(rec, now); Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FreezeBeam", root.Position + Vector3.new(0, 2, 0), Vector3.yAxis)
		elseif prostheticId == "WreckingArm" then stepWreckingArm(rec, root, false, "Fighting", now, true)
		elseif prostheticId == "ThrusterPack" then stepThrusterPack(rec, root, true, "Panicking", now, true) end
	end
	return true
end

function ProstheticPhysicsRunner.GetInstalledMap(dummy: Model): { [string]: string }
	local out: { [string]: string } = {}
	local rec = tracked[dummy]
	if rec then
		for slot, id in rec.Installed do out[slot] = id end
		return out
	end
	for _, slot in SLOTS do
		local val = dummy:GetAttribute("Prosthetic_" .. slot)
		if type(val) == "string" and val ~= "" then out[slot] = val end
	end
	return out
end
function ProstheticPhysicsRunner.ClearAll()
	local models: { Model } = {}
	for model in tracked do table.insert(models, model) end
	for _, model in models do cleanupRecord(model, true) end
end
return ProstheticPhysicsRunner
