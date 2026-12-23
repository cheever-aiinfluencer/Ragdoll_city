--!strict
-- Single throttled Heartbeat loop (0.06s tick) animating & simulating all registered contraptions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[TrapPhysicsRunner] Missing ReplicatedStorage.Shared")

local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local Util = require(script.Parent:WaitForChild("TrapPhysicsUtil", 10) :: ModuleScript)
local TrapBounty = require(script.Parent:WaitForChild("TrapBountyAttribution", 10) :: ModuleScript)

export type RunnerDeps = Util.RunnerDeps

local TICK_SEC = 0.06
local PLATE_GREEN, PLATE_YELLOW = Color3.fromRGB(80, 240, 115), Color3.fromRGB(255, 245, 70)

local TrapPhysicsRunner = {}
local depsRef: RunnerDeps = {}
local entries: { [Model]: Util.TrapEntry } = {}
local fxRemote: RemoteEvent?, hbConn: RBXScriptConnection? = nil, nil
local accum = 0

local function fireFx(kind: string, pos: Vector3, dir: Vector3?)
	if fxRemote then fxRemote:FireAllClients(kind, pos, dir) end
end

local function setPartCF(model: Model, name: string, cf: CFrame)
	local p = model:FindFirstChild(name)
	if p and p:IsA("BasePart") then p.CFrame = cf end
end

local function stepConveyor(entry: Util.TrapEntry, bodies: { Util.BodyTarget }, now: number, burst: boolean)
	local push = entry.BaseCF.LookVector * (if burst then 54 else 38)
	local scroll = (entry.Phase * 7) % 3.5
	for idx, name in { "Arrow", "ChevronMid", "ChevronBack" } do
		setPartCF(entry.Model, name, entry.BaseCF * CFrame.new(0, 0.82, 5.0 - ((idx - 1) * 3.5 + scroll) % 10.5))
	end
	for _, b in bodies do
		local loc = entry.BaseCF:PointToObjectSpace(b.Root.Position)
		if math.abs(loc.X) <= 3.2 and math.abs(loc.Z) <= 6.3 and loc.Y >= 0.2 and loc.Y <= 4.8 then
			local vel = Vector3.new(push.X, b.Root.AssemblyLinearVelocity.Y, push.Z)
			if b.Player then
				if Util.CanHit(entry, b.Root, now, 0.5) then TrapBounty.StrikePlayer(depsRef, entry.OwnerUserId, b.Player, b.Root, vel, 0) end
			else
				b.Root.AssemblyLinearVelocity = vel
				if b.Vehicle and Util.CanHit(entry, b.Root, now, 0.5) then TrapBounty.RecordVehicleHit(entry.OwnerUserId, b.Vehicle) end
			end
		end
	end
	for _, p in Util.CollectLooseProps(entry.BaseCF.Position + Vector3.new(0, 1.5, 0), 6.5) do
		p.AssemblyLinearVelocity = Vector3.new(push.X, p.AssemblyLinearVelocity.Y, push.Z)
	end
end

local function stepFan(entry: Util.TrapEntry, bodies: { Util.BodyTarget }, now: number, burst: boolean)
	local spinCF = entry.BaseCF * CFrame.new(0, 3.2, -0.4) * CFrame.Angles(0, 0, entry.Phase * 14)
	setPartCF(entry.Model, "Blades", spinCF)
	setPartCF(entry.Model, "BladesCross", spinCF * CFrame.Angles(0, 0, math.rad(90)))
	local nozzle, fwd = entry.BaseCF.Position + Vector3.new(0, 3.2, 0), entry.BaseCF.LookVector
	local power = if burst then 90 else 65
	for _, b in bodies do
		local delta = b.Root.Position - nozzle
		local dist = delta.Magnitude
		if dist > 0.5 and dist <= 26 and delta.Unit:Dot(fwd) >= 0.72 then
			local vel = fwd * power + Vector3.new(0, 14, 0)
			if b.Dummy and dist <= 15 and Util.CanHit(entry, b.Root, now, 0.55) then
				Util.StrikeDummy(depsRef, entry, b.Dummy, b.Root, vel, 8, 2.2)
			elseif b.Player then
				if dist <= 18 and Util.CanHit(entry, b.Root, now, 0.55) then TrapBounty.StrikePlayer(depsRef, entry.OwnerUserId, b.Player, b.Root, vel, 8) end
			else
				b.Root.AssemblyLinearVelocity = b.Root.AssemblyLinearVelocity:Lerp(vel, 0.45)
				if b.Vehicle and Util.CanHit(entry, b.Root, now, 0.55) then TrapBounty.RecordVehicleHit(entry.OwnerUserId, b.Vehicle) end
			end
		end
	end
	for _, p in Util.CollectLooseProps(nozzle + fwd * 12, 13) do
		local d = p.Position - nozzle
		if d.Magnitude > 0.5 and d.Magnitude <= 26 and d.Unit:Dot(fwd) >= 0.72 then
			p.AssemblyLinearVelocity = p.AssemblyLinearVelocity:Lerp(fwd * power + Vector3.new(0, 12, 0), 0.5)
		end
	end
end

local function stepPiston(entry: Util.TrapEntry, bodies: { Util.BodyTarget }, now: number)
	local headY = 4.2 + math.sin(entry.Phase * 2.6) * 3.0
	setPartCF(entry.Model, "Head", entry.BaseCF * CFrame.new(0, headY, 0))
	local rod = entry.Model:FindFirstChild("Rod")
	if rod and rod:IsA("BasePart") then
		rod.Size = Vector3.new(math.max(0.8, 8.6 - headY), 0.85, 0.85)
		rod.CFrame = entry.BaseCF * CFrame.new(0, (8.6 + headY) * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	if headY >= 3.6 then return end
	for _, b in bodies do
		if b.Dummy or b.Player then
			local loc = entry.BaseCF:PointToObjectSpace(b.Root.Position)
			if math.abs(loc.X) <= 2.9 and math.abs(loc.Z) <= 2.9 and loc.Y <= headY + 1.0 and Util.CanHit(entry, b.Root, now, 0.65) then
				if b.Dummy then Util.StrikeDummy(depsRef, entry, b.Dummy, b.Root, Vector3.new(0, -30, 0), 62, 3.4, "Head")
				elseif b.Player then TrapBounty.StrikePlayer(depsRef, entry.OwnerUserId, b.Player, b.Root, Vector3.new(0, -30, 0), 62) end
			end
		end
	end
end

local function stepWreckingBall(entry: Util.TrapEntry, bodies: { Util.BodyTarget }, now: number)
	local pivotCF = entry.BaseCF * CFrame.new(0, 13.2, 0) * CFrame.Angles(math.sin(entry.Phase * 2.3) * 0.95, 0, 0)
	local ballPos = (pivotCF * CFrame.new(0, -8.6, 0)).Position
	setPartCF(entry.Model, "Ball", CFrame.new(ballPos))
	setPartCF(entry.Model, "Chain", pivotCF * CFrame.new(0, -4.3, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local swingSign = if math.cos(entry.Phase * 2.3) >= 0 then 1 else -1
	local flingDir = (entry.BaseCF.LookVector * swingSign + Vector3.new(0, 0.35, 0)).Unit
	for _, b in bodies do
		if (b.Root.Position - ballPos).Magnitude <= 4.8 and Util.CanHit(entry, b.Root, now, 0.5) then
			if b.Dummy then Util.StrikeDummy(depsRef, entry, b.Dummy, b.Root, flingDir * 82, 42, 3.2)
			elseif b.Player then TrapBounty.StrikePlayer(depsRef, entry.OwnerUserId, b.Player, b.Root, flingDir * 82, 42)
			else b.Root.AssemblyLinearVelocity = flingDir * 68; if b.Vehicle then TrapBounty.RecordVehicleHit(entry.OwnerUserId, b.Vehicle) end end
		end
	end
end

local function stepHammer(entry: Util.TrapEntry, bodies: { Util.BodyTarget }, now: number)
	local spinCF = entry.BaseCF * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, entry.Phase * 4.4, 0)
	setPartCF(entry.Model, "Arm", spinCF * CFrame.new(0, 0, -4.1))
	local headCF = spinCF * CFrame.new(0, 0, -8.4)
	setPartCF(entry.Model, "HammerHead", headCF)
	local tangent = (-spinCF.RightVector + Vector3.new(0, 0.3, 0)).Unit
	for _, b in bodies do
		if (b.Root.Position - headCF.Position).Magnitude <= 3.8 and Util.CanHit(entry, b.Root, now, 0.45) then
			if b.Dummy then Util.StrikeDummy(depsRef, entry, b.Dummy, b.Root, tangent * 78, 36, 3.0)
			elseif b.Player then TrapBounty.StrikePlayer(depsRef, entry.OwnerUserId, b.Player, b.Root, tangent * 78, 36)
			else b.Root.AssemblyLinearVelocity += tangent * 45; if b.Vehicle then TrapBounty.RecordVehicleHit(entry.OwnerUserId, b.Vehicle) end end
		end
	end
	for _, p in Util.CollectLooseProps(headCF.Position, 3.8) do
		if Util.CanHit(entry, p, now, 0.45) then p.AssemblyLinearVelocity = tangent * 82 end
	end
end

local function stepTrap(entry: Util.TrapEntry, bodies: { Util.BodyTarget }, dt: number, now: number)
	local burst = now < entry.BurstUntil
	entry.Phase += dt * (if burst then 1.75 else 1.0)
	local id = entry.PartId
	if id == "SpringLauncher" then Util.FireSpring(depsRef, entry, bodies, now, 4.5, 95, false, fireFx)
	elseif id == "ConveyorBelt" then stepConveyor(entry, bodies, now, burst)
	elseif id == "IndustrialFan" then stepFan(entry, bodies, now, burst)
	elseif id == "PistonCrusher" then stepPiston(entry, bodies, now)
	elseif id == "WreckingBall" then stepWreckingBall(entry, bodies, now)
	elseif id == "SpinningHammer" then stepHammer(entry, bodies, now)
	elseif id == "ExplosiveBarrel" then
		if entry.Model:GetAttribute("Exploded") == true then return end
		local center = entry.BaseCF.Position + Vector3.new(0, 2.2, 0)
		for _, b in bodies do
			local minSpeed = if b.Player then 10 else 22
			if (b.Root.Position - center).Magnitude <= 4.6 and b.Root.AssemblyLinearVelocity.Magnitude >= minSpeed then
				if b.Player and entry.OwnerUserId == b.Player.UserId then continue end
				Util.DetonateBarrel(depsRef, entry, entries, fireFx); return
			end
		end
	elseif id == "PressurePlate" then
		local plate = entry.Model:FindFirstChild("Plate")
		if plate and plate:IsA("BasePart") and now >= entry.FlashUntil and plate.Color ~= PLATE_GREEN then plate.Color = PLATE_GREEN end
		if now < entry.CooldownUntil or not Util.IsSteppedOn(entry.BaseCF.Position, bodies) then return end
		entry.CooldownUntil, entry.FlashUntil = now + 1.2, now + 0.65
		if plate and plate:IsA("BasePart") then plate.Color = PLATE_YELLOW end
		for otherModel, otherEntry in entries do
			if otherModel ~= entry.Model and (otherEntry.BaseCF.Position - entry.BaseCF.Position).Magnitude <= 18 then
				TrapPhysicsRunner.TriggerBurst(otherModel)
			end
		end
	end
end

function TrapPhysicsRunner.Init(deps: RunnerDeps?)
	depsRef = deps or {}
	fxRemote = Remotes.get(Remotes.Names.ToyFxEvent)
	if hbConn then hbConn:Disconnect() end
	accum = 0
	hbConn = RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < TICK_SEC then return end
		local stepDt = accum; accum = 0
		if next(entries) == nil then return end
		local now, bodies = os.clock(), Util.CollectBodies()
		for model, entry in entries do
			if not model.Parent then entries[model] = nil else stepTrap(entry, bodies, stepDt, now) end
		end
	end)
end

function TrapPhysicsRunner.Register(model: Model)
	local partId, anchor = model:GetAttribute("TrapPartId"), model:GetAttribute("AnchorPos")
	local yaw, uid = model:GetAttribute("YawDeg"), model:GetAttribute("OwnerUserId")
	if type(partId) ~= "string" or typeof(anchor) ~= "Vector3" then return end
	entries[model] = {
		Model = model, PartId = partId :: Types.TrapPartId,
		BaseCF = CFrame.new(anchor) * CFrame.Angles(0, math.rad(if type(yaw) == "number" then yaw else 0), 0),
		OwnerUserId = if type(uid) == "number" then uid else 0,
		Phase = 0, CooldownUntil = 0, BurstUntil = 0, FlashUntil = 0, HitTimes = {},
	}
end

function TrapPhysicsRunner.Unregister(model: Model) entries[model] = nil end
function TrapPhysicsRunner.ClearAll() table.clear(entries) end

function TrapPhysicsRunner.TriggerBurst(model: Model)
	local entry = entries[model]
	if not entry or not model.Parent then return end
	local now = os.clock()
	entry.BurstUntil = now + 2.4
	if entry.PartId == "ExplosiveBarrel" then Util.DetonateBarrel(depsRef, entry, entries, fireFx)
	elseif entry.PartId == "SpringLauncher" then Util.FireSpring(depsRef, entry, Util.CollectBodies(), now, 6.5, 105, true, fireFx)
	elseif entry.PartId == "IndustrialFan" then fireFx("GravityBlast", entry.BaseCF.Position + Vector3.new(0, 3.2, 0), entry.BaseCF.LookVector)
	elseif entry.PartId == "PistonCrusher" then entry.Phase = (math.pi * 1.15) / 2.6 end
end

return TrapPhysicsRunner
