--!strict
-- Zero-lag client-side GTA arcade vehicle driving physics (runs on the seated NetworkOwner).
-- Supports WASD + Arrow Keys (sinking Left/Right arrows so Roblox Camera never steals steering),
-- Gamepad sticks, and Mobile thumbstick via VehicleSeat.ThrottleFloat / SteerFloat.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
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
	local grounded = cf.UpVector.Y > 0.32 and workspace:Raycast(cf.Position, -cf.UpVector * (ch.Size.Y * 0.5 + 2.6), rayParams) ~= nil
	if not grounded then
		wasAirborne, drifting = true, false
		if lv.Enabled then lv.Enabled = false end
		if av.Enabled then av.Enabled = false end
		return
	end

	local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local fwd = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local realVel = ch.AssemblyLinearVelocity
	local realXZ = Vector3.new(realVel.X, 0, realVel.Z)
	local realFwd = realXZ:Dot(fwd)

	if wasAirborne then
		velXZ, driveSpeed, wasAirborne = realXZ, realFwd, false
	elseif math.abs(driveSpeed - realFwd) > 14 then
		-- Prevent phantom speed lockup when bumping a wall or heavy obstacle
		driveSpeed += (realFwd - driveSpeed) * math.clamp(dt * 8, 0, 1)
	end

	local maxSpd = (mdl:GetAttribute("DriveMaxSpeed") :: number?) or 48
	local nitroUntil = mdl:GetAttribute("NitroUntil")
	if typeof(nitroUntil) == "number" and nitroUntil > workspace:GetServerTimeNow() then maxSpd *= 1.35 end
	local accel = (mdl:GetAttribute("DriveAccel") :: number?) or 40
	local turnRate = (mdl:GetAttribute("DriveTurn") :: number?) or 2.50
	local thr, str = readControls(seat)
	steerInput = str

	local target = if handbrake then 0 elseif math.abs(thr) > 0.05 then thr * (if thr >= 0 then maxSpd else maxSpd * 0.52) else 0
	local braking = handbrake or (math.abs(thr) > 0.05 and math.abs(driveSpeed) > 4 and math.sign(thr) ~= math.sign(driveSpeed))
	local rate = if handbrake then accel * 1.8 elseif braking then accel * 2.5 elseif target == 0 then accel * 1.1 else accel
	driveSpeed += math.clamp(target - driveSpeed, -rate * dt, rate * dt)

	local hardDrift = (handbrake or math.abs(str) > 0.65) and math.abs(driveSpeed) >= 26
	local grip = if hardDrift then 3.2 else 13.5
	velXZ = velXZ:Lerp(fwd * driveSpeed, math.clamp(grip * dt, 0, 1))
	drifting = hardDrift or math.abs(velXZ:Dot(right)) > 10

	local mass = math.max(ch.AssemblyMass, 14)
	lv.Enabled = true
	lv.MaxForce = mass * 1600
	lv.PlaneVelocity = Vector2.new(velXZ.X, velXZ.Z)

	-- Gentle anti-snag hop if pressing throttle while snagged on a low curb/prop/ragdoll
	if math.abs(thr) > 0.5 and math.abs(realFwd) < 1.8 and math.abs(realVel.Y) < 1.5 then
		ch:ApplyImpulse(Vector3.new(0, mass * 1.6, 0))
	end

	local steerActive = math.abs(str) > 0.05
	local tScale = if steerActive then math.clamp(math.abs(driveSpeed) / 7, 0.55, 1.0) else 0
	local revSign = if driveSpeed < -1.0 then -1 elseif thr < -0.1 and math.abs(driveSpeed) <= 1.0 then -1 else 1
	local yaw = -str * turnRate * tScale * (if hardDrift then 1.32 else 1.08) * revSign
	local curAng = ch.AssemblyAngularVelocity
	av.Enabled = true
	av.MaxTorque = mass * 2600
	av.AngularVelocity = Vector3.new(curAng.X * 0.85, yaw, curAng.Z * 0.85)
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
	driveSpeed, velXZ, wasAirborne, handbrake, drifting, steerInput = 0, Vector3.zero, false, false, false, 0

	if seat and chassis and model then
		local lv = chassis:FindFirstChild("DriveVelocity")
		local av = chassis:FindFirstChild("DriveTurn")
		if lv and lv:IsA("LinearVelocity") and av and av:IsA("AngularVelocity") then
			activeLV, activeAV = lv, av
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { model }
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
