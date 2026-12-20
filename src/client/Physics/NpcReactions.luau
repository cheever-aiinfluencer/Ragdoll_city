--!strict
-- Client-only additive poses. The server owns locomotion, physics and recovery.
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
type Joint = Motor6D | AnimationConstraint
type Pose = {
	joints: { [string]: Joint },
	base: { [Joint]: CFrame },
	phase: number,
	down: boolean,
	rise: number,
	hit: number,
	recoil: Vector3,
}
local Reactions = {}
local poses: { [Model]: Pose } = {}
local initialized = false
local function attach(model: Model): Pose
	local record: Pose = { joints = {}, base = {}, phase = 0, down = false, rise = 0, hit = 0, recoil = Vector3.zero }
	for _, j in model:GetDescendants() do
		if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then
			record.joints[j.Name] = j
		end
	end
	poses[model] = record
	return record
end
local function offset(r: Pose, name: string, cf: CFrame, replace: boolean?)
	local j = r.joints[name]
	if not j or not j.Parent or not j.Enabled then
		return
	end
	local base = j.Transform
	r.base[j] = base
	j.Transform = if replace then cf else base * cf
end
local function tilt(x: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), 0, math.rad(z))
end

local function pose(r: Pose, model: Model, root: BasePart, dt: number)
	local v = root.AssemblyLinearVelocity
	local speed = math.min(Vector3.new(v.X, 0, v.Z).Magnitude, 12)
	r.phase = (r.phase + speed * dt * 1.5) % (math.pi * 2)
	local wave = math.sin(r.phase) * math.min(speed / 3, 1)
	local brace = math.sin(math.pi * r.rise / 0.56)
	local flinch = math.sin(math.pi * (r.hit / 0.32) ^ 2)
	local bend = -29 * brace + 18 * r.recoil.Z * flinch
	local roll = -15 * r.recoil.X * flinch
	local reach = brace * 40 + flinch * 14
	local isR6 = r.joints["RootJoint"] ~= nil
	if model:GetAttribute("IsCrawling") then
		-- Alternate supporting hand and opposite knee, even on an idle animation track.
		if isR6 then
			offset(r, "RootJoint", CFrame.new(0, -1.35, 0) * tilt(47, 0), true)
			offset(r, "Neck", tilt(-39, 0), true)
			offset(r, "Left Shoulder", CFrame.Angles(0, 0, math.rad(-62 - wave * 20)), true)
			offset(r, "Right Shoulder", CFrame.Angles(0, 0, math.rad(62 - wave * 20)), true)
			offset(r, "Left Hip", CFrame.Angles(0, 0, math.rad(-47 + wave * 22)), true)
			offset(r, "Right Hip", CFrame.Angles(0, 0, math.rad(47 + wave * 22)), true)
			return
		end
		offset(r, "Root", CFrame.new(0, -1.35, 0) * tilt(-47, 0), true)
		offset(r, "Waist", tilt(-18, 4 * wave), true)
		offset(r, "Neck", tilt(39, 0), true)
		for _, side in { "Left", "Right" } do
			local step = if side == "Left" then wave else -wave
			offset(r, side .. "Shoulder", tilt(62 + step * 20, 0), true)
			offset(r, side .. "Elbow", tilt(12 + math.max(0, step) * 24, 0), true)
			offset(r, side .. "Hip", tilt(47 - step * 22, 0), true)
			offset(r, side .. "Knee", tilt(-86 + step * 18, 0), true)
		end
		return
	end
	if isR6 then
		if model:GetAttribute("IsLimping") then
			local left = model:GetAttribute("LimbFractured_LeftLeg") == true
			local sign = if left then 1 else -1
			local load = math.max(0, wave * sign)
			bend -= 8 + 6 * load
			roll -= sign * (8 + 7 * load)
			local hipName = if left then "Left Hip" else "Right Hip"
			offset(r, hipName, CFrame.Angles(0, 0, math.rad((if left then -1 else 1) * (12 - 9 * wave * sign))))
			reach += 10
		end
		if brace > 0 then
			offset(r, "RootJoint", CFrame.new(0, 0, -0.24 * brace))
		end
		offset(r, "RootJoint", tilt(-bend * 0.5, roll * 0.5))
		offset(r, "Neck", tilt(bend * 0.4, -roll * 0.3))
		offset(r, "Left Shoulder", CFrame.Angles(0, 0, math.rad(-reach)))
		offset(r, "Right Shoulder", CFrame.Angles(0, 0, math.rad(reach)))
		return
	end
	if model:GetAttribute("IsLimping") then
		local left = model:GetAttribute("LimbFractured_LeftLeg") == true or model:GetAttribute("LimbInjured_LeftLeg") == true
		local side = if left then "Left" else "Right"
		local sign = if left then 1 else -1
		local load = math.max(0, wave * sign)
		bend -= 8 + 6 * load
		roll -= sign * (8 + 7 * load)
		offset(r, side .. "Knee", tilt(-22 - 9 * load, 0))
		offset(r, side .. "Hip", tilt(12 - 9 * wave * sign, 0))
		reach += 10
	end
	local stumbleUntil = model:GetAttribute("StumbleUntil")
	local stumbleLeft = if typeof(stumbleUntil) == "number" then math.max(0, stumbleUntil - os.clock()) else 0
	if stumbleLeft > 0 then
		local amt = math.clamp(stumbleLeft / 0.85, 0, 1)
		local t = os.clock()
		local sway = math.sin(t * 15) * 14 * amt
		local pitch = math.cos(t * 11) * 12 * amt
		offset(r, "Root", CFrame.new(math.sin(t * 12) * 0.14 * amt, -0.18 * amt, 0))
		offset(r, "Waist", tilt(pitch + bend, sway + roll))
		offset(r, "Neck", tilt(-(pitch + bend) * 0.55, -(sway + roll) * 0.65))
		offset(r, "LeftShoulder", tilt(reach + 26 * amt + sway * 0.9, -reach * 0.48 - 22 * amt))
		offset(r, "RightShoulder", tilt(reach + 22 * amt - sway * 0.9, reach * 0.48 + 22 * amt))
		offset(r, "LeftElbow", tilt(24 * amt, 0))
		offset(r, "RightElbow", tilt(24 * amt, 0))
		offset(r, "LeftHip", tilt(-10 * math.sin(t * 12) * amt, 0))
		offset(r, "RightHip", tilt(10 * math.sin(t * 12) * amt, 0))
		return
	end
	if brace > 0 then
		offset(r, "Root", CFrame.new(0, -0.24 * brace, 0))
	end
	offset(r, "Waist", tilt(bend, roll))
	offset(r, "Neck", tilt(-bend * 0.4, -roll * 0.3))
	offset(r, "LeftShoulder", tilt(reach, -reach * 0.48))
	offset(r, "RightShoulder", tilt(reach, reach * 0.48))
end

local function update(model: Model, dt: number)
	local root = model.PrimaryPart
	local camera = workspace.CurrentCamera
	if not root or not camera or (root.Position - camera.CFrame.Position).Magnitude > 105 then
		poses[model] = nil
		return
	end
	local r = poses[model]
	local fallen = model:GetAttribute("IsRagdolled") == true
	local wave = model:GetAttribute("WelcomeWave")
	local age = if type(wave)=="number" then workspace:GetServerTimeNow()-wave else 2
	if age>=0 and age<1.2 and not fallen then
		local rec=r or attach(model)
		local t=math.sin(math.pi*age/1.2)
		if rec.joints["Right Shoulder"] then
			offset(rec, "Right Shoulder", CFrame.Angles(0, 0, math.rad((135 + 14 * math.sin(age * 16)) * t)))
		else
			offset(rec,"RightShoulder",tilt(20*t,(135+14*math.sin(age*16))*t))
			offset(rec,"RightElbow",tilt(30*t,0))
		end
		return
	end
	local stumbleUntil = model:GetAttribute("StumbleUntil")
	local stumbling = typeof(stumbleUntil) == "number" and stumbleUntil > os.clock()
	if not r and not fallen and not stumbling and not model:GetAttribute("IsLimping") and not model:GetAttribute("IsCrawling") then
		return
	end
	local rec = r or attach(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if
		fallen
		or not hum
		or hum.PlatformStand
		or hum.Health <= 0
		or model:GetAttribute("GrabbedByUserId") ~= nil
		or model:GetAttribute("IsKnockedOut")
	then
		rec.down, rec.rise, rec.hit = fallen or rec.down, 0, 0
		return
	end
	if rec.down then
		rec.rise = 0.56
		rec.down = false
	end
	rec.rise = math.max(0, rec.rise - dt)
	rec.hit = math.max(0, rec.hit - dt)
	if rec.rise + rec.hit == 0 and not stumbling and not model:GetAttribute("IsLimping") and not model:GetAttribute("IsCrawling") then
		poses[model] = nil
		return
	end
	pose(rec, model, root, dt)
end

function Reactions.impact(model: Model?, normal: Vector3, intensity: number)
	if
		not model
		or not model.PrimaryPart
		or model.Parent ~= workspace:FindFirstChild("Dummies")
		or model:GetAttribute("IsRagdolled")
	then
		return
	end
	local r = poses[model] or attach(model)
	r.hit, r.rise = 0.32, 0
	r.recoil = model.PrimaryPart.CFrame:VectorToObjectSpace(-normal) * math.clamp(intensity * 2, 0.4, 1)
end

local function disableUnusedHumanoidStates(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local function apply(hum: Humanoid)
		hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Flying, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.StrafingNoPhysics, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		if model:GetAttribute("IsTrafficDriver") ~= true then
			hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		end
	end
	local existing = model:FindFirstChildOfClass("Humanoid")
	if existing then
		apply(existing)
		return
	end
	local conn: RBXScriptConnection? = nil
	conn = model.ChildAdded:Connect(function(ch: Instance)
		if ch:IsA("Humanoid") then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			apply(ch)
		end
	end)
	model.Destroying:Once(function()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)
end

local function watchDummiesFolder(folder: Instance)
	for _, m in folder:GetChildren() do
		disableUnusedHumanoidStates(m)
	end
	folder.ChildAdded:Connect(disableUnusedHumanoidStates)
end

function Reactions.init()
	if initialized then
		return
	end
	initialized = true
	local existingDummies = workspace:FindFirstChild("Dummies")
	if existingDummies then
		watchDummiesFolder(existingDummies)
	end
	workspace.ChildAdded:Connect(function(ch: Instance)
		if ch.Name == "Dummies" and ch:IsA("Folder") then
			watchDummiesFolder(ch)
		end
	end)
	-- Remove last frame's contribution before the Animator writes its new pose.
	RunService.PreAnimation:Connect(function()
		for model, r in poses do
			for joint, base in r.base do
				if joint.Parent and joint.Enabled then
					joint.Transform = base
				end
			end
			table.clear(r.base)
			if not model.Parent or model.Parent ~= workspace:FindFirstChild("Dummies") then
				poses[model] = nil
			end
		end
	end)
	-- Keep active poses at the display rate. Only poll idle actors for new states.
	local idleElapsed = 0
	RunService.PreSimulation:Connect(function(dt)
		idleElapsed += dt
		if idleElapsed < .1 then
			for model in poses do
				if model.Parent then update(model,dt) end
			end
			return
		end
		idleElapsed = 0
		local folder = workspace:FindFirstChild("Dummies")
		if not folder then
			return
		end
		local count = 0
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				count += 1
				if count > Config.Limits.MaxActiveDummies then
					break
				end
				update(m, dt)
			end
		end
	end)
end
return Reactions
