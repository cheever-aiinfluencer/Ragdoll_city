--!strict
-- Zero-lag client-side GTA arcade vehicle driving physics (runs on the seated NetworkOwner).
-- Supports WASD + Arrow Keys (sinking Left/Right arrows so Roblox Camera never steals steering),
-- Gamepad sticks, and Mobile thumbstick via VehicleSeat.ThrottleFloat / SteerFloat.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ARROW_SINK_ACTION = "VehicleDrive_SinkSteerArrows"

local VehicleDriveClient = {}

local activeSeat: VehicleSeat? = nil
local activeChassis: BasePart? = nil
local activeModel: Model? = nil
local activeLV: LinearVelocity? = nil
local activeAV: AngularVelocity? = nil
local rayParams: RaycastParams? = nil
local hbConn: RBXScriptConnection? = nil

local driveSpeed = 0
local velXZ = Vector3.zero
local wasAirborne = false
local handbrake = false
local drifting = false
local steerInput = 0
local smoothSteer = 0

local function readControls(seat: VehicleSeat): (number, number)
	local thr = seat.ThrottleFloat
	local str = seat.SteerFloat
	if UserInputService:GetFocusedTextBox() == nil and not GuiService.MenuIsOpen then
		local kThr = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then kThr += 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then kThr -= 1 end
		local kStr = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then kStr += 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then kStr -= 1 end
		if math.abs(kThr) > math.abs(thr) then thr = kThr end
		if math.abs(kStr) > math.abs(str) then str = kStr end
	end
	return math.clamp(thr, -1, 1), math.clamp(str, -1, 1)
end

local function stepDrive(dt: number)
	local seat, ch, mdl, lv, av = activeSeat, activeChassis, activeModel, activeLV, activeAV
	if not (seat and ch and mdl and lv and av) or not ch.Parent or not seat.Parent then return end
	if mdl:GetAttribute("IsGrabbed") == true then
		driveSpeed, velXZ, drifting = 0, Vector3.zero, false
		lv.Enabled, av.Enabled = false, false
		return
	end

	local cf = ch.CFrame
	local halfH = ch.Size.Y * 0.5
	local rayReach = halfH + 0.80
	local halfZ = math.max(ch.Size.Z * 0.32, 2.4)
	local down = Vector3.new(0, -rayReach, 0)
	local hitF = workspace:Raycast((cf * CFrame.new(0, 0, -halfZ)).Position, down, rayParams)
	local hitR = workspace:Raycast((cf * CFrame.new(0, 0, halfZ)).Position, down, rayParams)
	local hitC = if not hitF and not hitR then workspace:Raycast(cf.Position, down, rayParams) else nil
	local grounded = cf.UpVector.Y > 0.35 and (hitF ~= nil or hitR ~= nil or hitC ~= nil)
	if not grounded then
		wasAirborne, drifting = true, false
		smoothSteer += (0 - smoothSteer) * math.clamp(dt * 8, 0, 1)
		if lv.Enabled then lv.Enabled = false end
		if av.Enabled then av.Enabled = false end
		return
	end

	-- Compute valid road/ramp surface normal (ignore steep curbs/walls so bumps never tilt us sideways)
	local normalSum = Vector3.zero
	local minClearance = math.huge
	for _, h in { hitF, hitR, hitC } do
		if h then
			if h.Normal.Y >= 0.72 then
				normalSum += h.Normal
			end
			local clearance = h.Distance - halfH
			if clearance < minClearance then
				minClearance = clearance
			end
		end
	end
	local targetUp = if normalSum.Magnitude > 0.01 then normalSum.Unit else Vector3.yAxis

	local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local fwd = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local realVel = ch.AssemblyLinearVelocity
	local realXZ = Vector3.new(realVel.X, 0, realVel.Z)
	local realFwd = realXZ:Dot(fwd)

	if wasAirborne then
		velXZ, driveSpeed, wasAirborne = realXZ, realFwd, false
	elseif math.abs(driveSpeed - realFwd) > 12 then
		-- Prevent phantom speed lockup when bumping a wall or heavy obstacle
		driveSpeed += (realFwd - driveSpeed) * math.clamp(dt * 8, 0, 1)
	end

	local maxSpd = (mdl:GetAttribute("DriveMaxSpeed") :: number?) or 40
	local nitroUntil = mdl:GetAttribute("NitroUntil")
	if typeof(nitroUntil) == "number" and nitroUntil > workspace:GetServerTimeNow() then maxSpd *= 1.35 end
	local accel = (mdl:GetAttribute("DriveAccel") :: number?) or 32
	local turnRate = (mdl:GetAttribute("DriveTurn") :: number?) or 1.85
	local thr, str = readControls(seat)
	local steerRamp = if math.abs(str) > math.abs(smoothSteer) then 6.5 else 11.0
	smoothSteer += (str - smoothSteer) * math.clamp(dt * steerRamp, 0, 1)
	if math.abs(smoothSteer) < 0.01 and math.abs(str) < 0.01 then smoothSteer = 0 end
	steerInput = smoothSteer

	local target = if handbrake then 0 elseif math.abs(thr) > 0.05 then thr * (if thr >= 0 then maxSpd else maxSpd * 0.48) else 0
	local braking = handbrake or (math.abs(thr) > 0.05 and math.abs(driveSpeed) > 3 and math.sign(thr) ~= math.sign(driveSpeed))
	local rate = if handbrake then accel * 2.0 elseif braking then accel * 2.6 elseif target == 0 then accel * 1.15 else accel
	driveSpeed += math.clamp(target - driveSpeed, -rate * dt, rate * dt)

	-- Only drift when handbrake is intentionally held at speed (prevents twitchy spinouts on normal turns)
	local hardDrift = handbrake and math.abs(smoothSteer) > 0.25 and math.abs(driveSpeed) >= 18
	local grip = if hardDrift then 3.6 else 11.5
	velXZ = velXZ:Lerp(fwd * driveSpeed, math.clamp(grip * dt, 0, 1))
	drifting = hardDrift or math.abs(velXZ:Dot(right)) > 11

	local mass = math.max(ch.AssemblyMass, 14)
	lv.Enabled = true
	lv.MaxForce = mass * 1400
	lv.PlaneVelocity = Vector2.new(velXZ.X, velXZ.Z)

	-- Keep tires firmly planted on flat asphalt after minor bumps (never hop upward!)
	if targetUp.Y > 0.96 and minClearance > 0.14 and realVel.Y > -3 then
		ch:ApplyImpulse(Vector3.new(0, -mass * math.min(minClearance * 3.2, 2.2) * math.min(dt * 60, 1.5), 0))
	end

	-- Speed-sensitive smooth steering: no turret-spinning when stopped, calmer steering at highway speed
	local absSpd = math.abs(driveSpeed)
	local lowScale = math.clamp(absSpd / 9, 0, 1)
	local highTaper = 1 - 0.38 * math.clamp((absSpd - 18) / 36, 0, 1)
	local revSign = if driveSpeed < -1.0 then -1 elseif thr < -0.1 and absSpd <= 1.0 then -1 else 1
	local yaw = -smoothSteer * turnRate * lowScale * highTaper * (if hardDrift then 1.22 else 1.0) * revSign

	-- Active self-leveling pitch/roll correction toward road/ramp normal so bumps never leave the car crooked
	local tiltAxis = cf.UpVector:Cross(targetUp)
	local corrX = math.clamp(tiltAxis.X * 8.5, -5.0, 5.0)
	local corrZ = math.clamp(tiltAxis.Z * 8.5, -5.0, 5.0)
	av.Enabled = true
	av.MaxTorque = mass * 1400
	av.AngularVelocity = Vector3.new(corrX, yaw, corrZ)
end

function VehicleDriveClient.SetHandbrake(held: boolean)
	handbrake = held
end

function VehicleDriveClient.IsDrifting(): boolean
	return drifting
end

function VehicleDriveClient.GetSteerInput(): number
	return steerInput
end

function VehicleDriveClient.GetActiveModel(): Model?
	return activeModel
end

function VehicleDriveClient.SetActiveVehicle(seat: VehicleSeat?, chassis: BasePart?, model: Model?)
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	ContextActionService:UnbindAction(ARROW_SINK_ACTION)
	if activeLV and activeLV.Parent and not seat then
		activeLV.Enabled, activeLV.PlaneVelocity = false, Vector2.zero
	end
	if activeAV and activeAV.Parent and not seat then
		activeAV.Enabled, activeAV.AngularVelocity = false, Vector3.zero
	end

	activeSeat, activeChassis, activeModel = seat, chassis, model
	activeLV, activeAV, rayParams = nil, nil, nil
	driveSpeed, velXZ, wasAirborne, handbrake, drifting, steerInput, smoothSteer = 0, Vector3.zero, false, false, false, 0, 0

	if seat and chassis and model then
		local lv = chassis:FindFirstChild("DriveVelocity")
		local av = chassis:FindFirstChild("DriveTurn")
		if lv and lv:IsA("LinearVelocity") and av and av:IsA("AngularVelocity") then
			activeLV, activeAV = lv, av
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.RespectCanCollide = true
			local excl: { Instance } = { model }
			local lpChar = Players.LocalPlayer and Players.LocalPlayer.Character
			if lpChar then table.insert(excl, lpChar) end
			rp.FilterDescendantsInstances = excl
			rayParams = rp
			local curVel = chassis.AssemblyLinearVelocity
			velXZ = Vector3.new(curVel.X, 0, curVel.Z)
			driveSpeed = velXZ:Dot(chassis.CFrame.LookVector)
			ContextActionService:BindActionAtPriority(ARROW_SINK_ACTION, function()
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Left, Enum.KeyCode.Right)
			hbConn = RunService.Heartbeat:Connect(stepDrive)
		end
	end
end

function VehicleDriveClient.Destroy()
	VehicleDriveClient.SetActiveVehicle(nil, nil, nil)
end

return VehicleDriveClient
