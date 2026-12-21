--!strict
-- Smooth 60fps client-side wheel rolling & front-axle steering for multi-part custom vehicles
-- (applies to both player-driven vehicles and NPC traffic cars within render range).

local RunService = game:GetService("RunService")
local VehicleDriveClient = require((script.Parent :: Instance):WaitForChild("VehicleDriveClient") :: ModuleScript)

type WheelEntry = {
	Weld: Weld,
	BaseC0: CFrame,
	Radius: number,
	IsSteer: boolean,
}

type CarRig = {
	Model: Model,
	Chassis: BasePart,
	Seat: VehicleSeat?,
	Wheels: { WheelEntry },
	Spin: number,
	Steer: number,
}

local MAX_ANIM_DIST = 220
local MAX_STEER_RAD = math.rad(28)
local TWO_PI = math.pi * 2

local VehicleWheelAnimClient = {}
local rigs: { [Model]: CarRig } = {}
local pendingConns: { [Model]: RBXScriptConnection } = {}
local conns: { RBXScriptConnection } = {}
local initialized = false

local function collectWheels(inst: Model): { WheelEntry }
	local wheels: { WheelEntry } = {}
	for _, desc in inst:GetDescendants() do
		if desc:IsA("BasePart") and desc:GetAttribute("IsSpinWheel") == true then
			local w = desc:FindFirstChildOfClass("Weld")
			if w then
				local baseAttr = w:GetAttribute("BaseC0")
				local baseC0 = if typeof(baseAttr) == "CFrame" then baseAttr else w.C0
				local radiusAttr = desc:GetAttribute("WheelRadius")
				local radius = if typeof(radiusAttr) == "number" and radiusAttr > 0.2 then radiusAttr else math.max(desc.Size.Y * 0.5, 0.5)
				table.insert(wheels, {
					Weld = w,
					BaseC0 = baseC0,
					Radius = radius,
					IsSteer = desc:GetAttribute("IsSteerWheel") == true,
				})
			end
		end
	end
	return wheels
end

local function tryRegisterVehicle(inst: Model): boolean
	local chassis = inst:FindFirstChild("Chassis")
	if not (chassis and chassis:IsA("BasePart")) then return false end
	local wheels = collectWheels(inst)
	if #wheels == 0 then return false end

	local existing = rigs[inst]
	if existing then
		existing.Wheels = wheels
		return #wheels >= 4
	end

	local seat = inst:FindFirstChild("DriverSeat")
	rigs[inst] = {
		Model = inst,
		Chassis = chassis,
		Seat = if seat and seat:IsA("VehicleSeat") then seat else nil,
		Wheels = wheels,
		Spin = 0,
		Steer = 0,
	}
	return #wheels >= 4
end

local function registerVehicle(inst: Instance)
	if not inst:IsA("Model") then return end
	if tryRegisterVehicle(inst) then
		local pc = pendingConns[inst]
		if pc then pc:Disconnect(); pendingConns[inst] = nil end
		return
	end
	if not pendingConns[inst] then
		pendingConns[inst] = inst.DescendantAdded:Connect(function()
			if not inst.Parent then
				local pc = pendingConns[inst]
				if pc then pc:Disconnect(); pendingConns[inst] = nil end
				return
			end
			if tryRegisterVehicle(inst) then
				local pc = pendingConns[inst]
				if pc then pc:Disconnect(); pendingConns[inst] = nil end
			end
		end)
	end
end

local function unregisterVehicle(inst: Instance)
	if inst:IsA("Model") then
		rigs[inst] = nil
		local pc = pendingConns[inst]
		if pc then pc:Disconnect(); pendingConns[inst] = nil end
	end
end

local function onRenderStep(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else nil
	local activeMdl = VehicleDriveClient.GetActiveModel()
	local localSteer = VehicleDriveClient.GetSteerInput()
	local steerBlend = math.clamp(dt * 12, 0, 1)

	for mdl, rig in rigs do
		if not mdl.Parent or not rig.Chassis.Parent then
			rigs[mdl] = nil
			continue
		end
		local ch = rig.Chassis
		if camPos and (ch.Position - camPos).Magnitude > MAX_ANIM_DIST then
			continue
		end

		local vel = ch.AssemblyLinearVelocity
		local fwdSpeed = vel:Dot(ch.CFrame.LookVector)
		local targetSteer = 0
		if mdl == activeMdl then
			targetSteer = -localSteer * MAX_STEER_RAD
		elseif rig.Seat and rig.Seat.Occupant then
			targetSteer = -rig.Seat.SteerFloat * MAX_STEER_RAD
		elseif math.abs(fwdSpeed) > 1.5 then
			targetSteer = math.clamp(ch.AssemblyAngularVelocity.Y * 0.24, -MAX_STEER_RAD, MAX_STEER_RAD)
		end

		rig.Steer += (targetSteer - rig.Steer) * steerBlend
		local steerCF = CFrame.Angles(0, rig.Steer, 0)
		local avgR = rig.Wheels[1].Radius
		rig.Spin = (rig.Spin + (fwdSpeed / avgR) * dt) % TWO_PI
		local spinCF = CFrame.Angles(-rig.Spin, 0, 0)

		for _, wheel in rig.Wheels do
			if wheel.Weld.Parent then
				wheel.Weld.C0 = if wheel.IsSteer then (wheel.BaseC0 * steerCF * spinCF) else (wheel.BaseC0 * spinCF)
			end
		end
	end
end

local function watchFolder(folder: Instance)
	for _, child in folder:GetChildren() do
		registerVehicle(child)
	end
	table.insert(conns, folder.ChildAdded:Connect(function(child: Instance)
		-- Defer one frame so replicated custom body + WheelWelds are parented
		task.defer(function()
			if child.Parent then registerVehicle(child) end
		end)
	end))
	table.insert(conns, folder.ChildRemoved:Connect(unregisterVehicle))
end

function VehicleWheelAnimClient.Init()
	if initialized then return end
	initialized = true
	local vf = workspace:FindFirstChild("Vehicles")
	if vf then
		watchFolder(vf)
	else
		table.insert(conns, workspace.ChildAdded:Connect(function(c: Instance)
			if c.Name == "Vehicles" then watchFolder(c) end
		end))
	end
	table.insert(conns, RunService.RenderStepped:Connect(onRenderStep))
end

function VehicleWheelAnimClient.Destroy()
	if not initialized then return end
	initialized = false
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	for _, pc in pendingConns do pc:Disconnect() end
	table.clear(pendingConns)
	table.clear(rigs)
end

return VehicleWheelAnimClient
