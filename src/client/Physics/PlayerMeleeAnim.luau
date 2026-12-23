--!strict
-- Client procedural Punch & Shove animations (AnimationConstraint R15 + Motor6D R15/R6) with trails & whoosh SFX.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type PlayerMeleeAnimConfig = { GetPitchScale: (() -> number)? }
type SwingKind = "Punch" | "Shove" | "Uppercut" | "Kick" | "Stomp"
type JointInst = AnimationConstraint | Motor6D
type ActiveSwing = {
	character: Model, isR15: boolean, kind: SwingKind, side: number,
	startedAt: number, duration: number, joints: { [string]: JointInst },
}

local PUNCH_DUR, SHOVE_DUR, UPPERCUT_DUR, KICK_DUR, STOMP_DUR = 0.26, 0.32, 0.34, 0.30, 0.34
local WHOOSH_SFX = "rbxasset://sounds/action_jump.mp3"

local PlayerMeleeAnim = {}
local config: PlayerMeleeAnimConfig = {}
local initialized, nextPunchSide, localCombo, lastPunchAt = false, 1, 0, 0
local blocking, blockJoints: { [string]: JointInst }? = false, nil
local activeSwing: ActiveSwing? = nil
local steppedConn: RBXScriptConnection? = nil
local blockConn: RBXScriptConnection? = nil
local charRemovingConn: RBXScriptConnection? = nil

local function stopActiveSwing()
	if steppedConn then steppedConn:Disconnect(); steppedConn = nil end
	if activeSwing then
		for _, joint in activeSwing.joints do
			if joint.Parent then
				if joint:IsA("Motor6D") then
					local base = joint:GetAttribute("_MeleeBaseC0")
					if typeof(base) == "CFrame" then joint.C0 = base end
				else
					joint.Transform = CFrame.identity
				end
			end
		end
		activeSwing = nil
	end
end

local function collectJoints(character: Model, isR15: boolean): { [string]: JointInst }
	local names = if isR15
		then { "RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow", "RightHip", "RightKnee", "LeftHip", "LeftKnee", "Waist", "Root" }
		else { "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip", "RootJoint" }
	local joints: { [string]: JointInst } = {}
	for _, name in names do
		for _, desc in character:GetDescendants() do
			if desc.Name == name and (desc:IsA("AnimationConstraint") or desc:IsA("Motor6D")) then
				if desc:IsA("Motor6D") and typeof(desc:GetAttribute("_MeleeBaseC0")) ~= "CFrame" then
					desc:SetAttribute("_MeleeBaseC0", desc.C0)
				end
				joints[name] = desc
				break
			end
		end
	end
	return joints
end

local function attachHandTrail(part: BasePart, duration: number, isShove: boolean)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a0.Position, a0.Parent = "MeleeTrailA0", Vector3.new(0, 0.30, 0), part
	a1.Name, a1.Position, a1.Parent = "MeleeTrailA1", Vector3.new(0, -0.30, 0), part

	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "MeleeMotionTrail", a0, a1
	trail.Lifetime, trail.MinLength, trail.LightEmission, trail.FaceCamera = if isShove then 0.18 else 0.14, 0.06, 0.9, true
	trail.Color = if isShove
		then ColorSequence.new(Color3.fromRGB(255, 210, 115), Color3.fromRGB(255, 110, 45))
		else ColorSequence.new(Color3.fromRGB(255, 250, 225), Color3.fromRGB(255, 165, 65))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(0.6, 0.42), NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new(if isShove then 1.3 else 1.05, 0.05)
	trail.Parent = part

	task.delay(duration, function()
		if trail.Parent then trail.Enabled = false end
	end)
	Debris:AddItem(trail, duration + 0.24)
	Debris:AddItem(a0, duration + 0.26)
	Debris:AddItem(a1, duration + 0.26)
end

local function playWhooshSfx(root: BasePart, isShove: boolean)
	local pitchScale = if config.GetPitchScale then config.GetPitchScale() else 1
	local s = Instance.new("Sound")
	s.Name, s.SoundId = if isShove then "MeleeShoveWhoosh" else "MeleePunchWhoosh", WHOOSH_SFX
	s.Volume = if isShove then 0.55 else 0.44
	s.PlaybackSpeed = math.clamp(((if isShove then 1.06 else 1.54) + (math.random() - 0.5) * 0.16) * pitchScale, 0.35, 2.2)
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = Enum.RollOffMode.InverseTapered, 8, 42, root
	s.Ended:Once(function() if s.Parent then s:Destroy() end end)
	s:Play()
	Debris:AddItem(s, 0.85)
end

local function evalCurve(alpha: number): (number, number)
	if alpha < 0.20 then
		return math.sin((alpha / 0.20) * math.pi * 0.5), 0
	elseif alpha < 0.54 then
		local t = (alpha - 0.20) / 0.34
		local snap = 1 - (1 - t) ^ 3
		return 1 - snap, snap
	end
	local t = (alpha - 0.54) / 0.46
	return 0, 1 - (t * t * (3 - 2 * t))
end

local function applyJoint(joints: { [string]: JointInst }, name: string, offset: CFrame, additive: boolean)
	local j = joints[name]
	if not j or not j.Parent then return end
	if j:IsA("AnimationConstraint") then
		j.Transform = if additive then j.Transform * offset else offset
	else
		local base = j:GetAttribute("_MeleeBaseC0")
		if typeof(base) == "CFrame" then j.C0 = base * offset end
	end
end

local function applyPose(swing: ActiveSwing, wind: number, thrust: number)
	local j, s = swing.joints, swing.side
	if swing.isR15 then
		if swing.kind == "Kick" then
			local actHip, actKnee = if s == 1 then "RightHip" else "LeftHip", if s == 1 then "RightKnee" else "LeftKnee"
			applyJoint(j, actHip, CFrame.Angles(math.rad(-wind * 38 + thrust * 76), math.rad(thrust * s * -16), math.rad(thrust * s * 10)), false)
			applyJoint(j, actKnee, CFrame.Angles(math.rad(-wind * 74 - thrust * 8), 0, 0), false)
			applyJoint(j, "RightShoulder", CFrame.Angles(math.rad(thrust * -24), 0, math.rad(thrust * 22)), false)
			applyJoint(j, "LeftShoulder", CFrame.Angles(math.rad(thrust * -24), 0, math.rad(thrust * -22)), false)
			applyJoint(j, "Waist", CFrame.Angles(math.rad(-thrust * 12), math.rad(-thrust * s * 22), 0), true)
			applyJoint(j, "Root", CFrame.new(0, 0, -thrust * 0.18) * CFrame.Angles(math.rad(thrust * 10), 0, 0), true)
		elseif swing.kind == "Stomp" then
			local actHip, actKnee = if s == 1 then "RightHip" else "LeftHip", if s == 1 then "RightKnee" else "LeftKnee"
			applyJoint(j, actHip, CFrame.Angles(math.rad(wind * 96 + thrust * 24), 0, 0), false)
			applyJoint(j, actKnee, CFrame.Angles(math.rad(-wind * 102 - thrust * 6), 0, 0), false)
			applyJoint(j, "RightShoulder", CFrame.Angles(math.rad(wind * 32 - thrust * 18), 0, math.rad(18)), false)
			applyJoint(j, "LeftShoulder", CFrame.Angles(math.rad(wind * 32 - thrust * 18), 0, math.rad(-18)), false)
			applyJoint(j, "Waist", CFrame.Angles(math.rad(wind * 10 - thrust * 20), 0, 0), true)
			applyJoint(j, "Root", CFrame.new(0, wind * 0.14 - thrust * 0.22, -thrust * 0.16) * CFrame.Angles(math.rad(-thrust * 10), 0, 0), true)
		elseif swing.kind == "Uppercut" then
			local actSh, actEl = if s == 1 then "RightShoulder" else "LeftShoulder", if s == 1 then "RightElbow" else "LeftElbow"
			applyJoint(j, actSh, CFrame.new(0, thrust * 0.22, wind * 0.14 - thrust * 0.30)
				* CFrame.Angles(math.rad(-wind * 36 + thrust * 144), math.rad(thrust * s * 16), math.rad(thrust * s * -12)), false)
			applyJoint(j, actEl, CFrame.Angles(math.rad(wind * 84 + thrust * 42), 0, 0), false)
			applyJoint(j, "Waist", CFrame.Angles(math.rad(wind * 10 - thrust * 22), math.rad(wind * s * -22 + thrust * s * 32), 0), true)
			applyJoint(j, "Root", CFrame.new(0, thrust * 0.16, -thrust * 0.26) * CFrame.Angles(math.rad(-thrust * 12), 0, 0), true)
		elseif swing.kind == "Kick" or swing.kind == "Stomp" then
		local leg = if s == 1 then "Right Hip" else "Left Hip"
		local ang = if swing.kind == "Stomp" then (wind * 84 + thrust * 24) else (-wind * 34 + thrust * 72)
		applyJoint(j, leg, CFrame.Angles(0, 0, math.rad(s * ang)), false)
		applyJoint(j, "RootJoint", CFrame.Angles(math.rad(if swing.kind == "Stomp" then thrust * 14 else -thrust * 10), 0, 0), false)
	elseif swing.kind == "Punch" then
			local actSh, actEl = if s == 1 then "RightShoulder" else "LeftShoulder", if s == 1 then "RightElbow" else "LeftElbow"
			local grdSh, grdEl = if s == 1 then "LeftShoulder" else "RightShoulder", if s == 1 then "LeftElbow" else "RightElbow"
			applyJoint(j, actSh, CFrame.new(0, thrust * 0.08, wind * 0.16 - thrust * 0.36)
				* CFrame.Angles(math.rad(-wind * 32 + thrust * 98), math.rad(wind * s * -16 + thrust * s * 18), math.rad(thrust * s * -10)), false)
			applyJoint(j, actEl, CFrame.Angles(math.rad(wind * 74 + thrust * 6), 0, 0), false)
			applyJoint(j, grdSh, CFrame.Angles(math.rad((wind + thrust) * 38), math.rad(thrust * s * -14), 0), false)
			applyJoint(j, grdEl, CFrame.Angles(math.rad((wind + thrust) * 68), 0, 0), false)
			applyJoint(j, "Waist", CFrame.Angles(math.rad(wind * 5 - thrust * 14), math.rad(wind * s * -18 + thrust * s * 28), 0), true)
			applyJoint(j, "Root", CFrame.new(0, -thrust * 0.08, -thrust * 0.22) * CFrame.Angles(math.rad(-thrust * 8), 0, 0), true)
		else
			local zOff = wind * 0.18 - thrust * 0.42
			for _, sideSign in { -1, 1 } do
				applyJoint(j, if sideSign == 1 then "RightShoulder" else "LeftShoulder",
					CFrame.new(sideSign * thrust * 0.08, thrust * 0.06, zOff)
					* CFrame.Angles(math.rad(wind * 42 + thrust * 96), math.rad(thrust * sideSign * -12), math.rad(thrust * sideSign * 10)), false)
				applyJoint(j, if sideSign == 1 then "RightElbow" else "LeftElbow", CFrame.Angles(math.rad(wind * 80 + thrust * 6), 0, 0), false)
			end
			applyJoint(j, "Waist", CFrame.Angles(math.rad(wind * 7 - thrust * 18), 0, 0), true)
			applyJoint(j, "Root", CFrame.new(0, -thrust * 0.10, -thrust * 0.28) * CFrame.Angles(math.rad(-thrust * 10), 0, 0), true)
		end
	elseif swing.kind == "Kick" or swing.kind == "Stomp" then
		local leg = if s == 1 then "Right Hip" else "Left Hip"
		local ang = if swing.kind == "Stomp" then (wind * 84 + thrust * 24) else (-wind * 34 + thrust * 72)
		applyJoint(j, leg, CFrame.Angles(0, 0, math.rad(s * ang)), false)
		applyJoint(j, "RootJoint", CFrame.Angles(math.rad(if swing.kind == "Stomp" then thrust * 14 else -thrust * 10), 0, 0), false)
	elseif swing.kind == "Punch" then
		applyJoint(j, if s == 1 then "Right Shoulder" else "Left Shoulder",
			CFrame.new(0, 0, -thrust * 0.25) * CFrame.Angles(0, 0, math.rad(s * (wind * 20 + thrust * 95))), false)
		applyJoint(j, if s == 1 then "Left Shoulder" else "Right Shoulder", CFrame.Angles(0, 0, math.rad(-s * thrust * 32)), false)
		applyJoint(j, "RootJoint", CFrame.Angles(math.rad(thrust * 12 - wind * 4), 0, math.rad(s * (thrust * 22 - wind * 14))), false)
	else
		applyJoint(j, "Right Shoulder", CFrame.Angles(0, math.rad(thrust * 10), math.rad(wind * 42 + thrust * 94)), false)
		applyJoint(j, "Left Shoulder", CFrame.Angles(0, math.rad(-thrust * 10), math.rad(-(wind * 42 + thrust * 94))), false)
		applyJoint(j, "RootJoint", CFrame.Angles(math.rad(thrust * 16 - wind * 6), 0, 0), false)
	end
end

local function startSwing(kind: SwingKind)
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (char and hum and hum.Health > 0 and hrp and hrp:IsA("BasePart")) then return end

	stopActiveSwing()
	local isR15, side = hum.RigType == Enum.HumanoidRigType.R15, nextPunchSide
	if kind == "Punch" or kind == "Uppercut" or kind == "Kick" then nextPunchSide = -nextPunchSide end
	local duration = if kind == "Shove" then SHOVE_DUR elseif kind == "Uppercut" then UPPERCUT_DUR elseif kind == "Stomp" then STOMP_DUR elseif kind == "Kick" then KICK_DUR else PUNCH_DUR

	activeSwing = {
		character = char, isR15 = isR15, kind = kind, side = side,
		startedAt = os.clock(), duration = duration, joints = collectJoints(char, isR15),
	}
	playWhooshSfx(hrp, kind == "Shove" or kind == "Stomp")

	local trailParts: { string } = if kind == "Kick" or kind == "Stomp"
		then (if side == 1 then (if isR15 then { "RightFoot" } else { "Right Leg" }) else (if isR15 then { "LeftFoot" } else { "Left Leg" }))
		elseif kind == "Shove" then (if isR15 then { "RightHand", "LeftHand" } else { "Right Arm", "Left Arm" })
		elseif side == 1 then (if isR15 then { "RightHand" } else { "Right Arm" })
		else (if isR15 then { "LeftHand" } else { "Left Arm" })
	for _, pName in trailParts do
		local hand = char:FindFirstChild(pName)
		if hand and hand:IsA("BasePart") then attachHandTrail(hand, duration, kind == "Shove") end
	end

	steppedConn = RunService.Stepped:Connect(function()
		local cur = activeSwing
		if not cur or not cur.character.Parent then stopActiveSwing(); return end
		local alpha = (os.clock() - cur.startedAt) / cur.duration
		if alpha >= 1 then stopActiveSwing(); return end
		local wind, thrust = evalCurve(alpha)
		applyPose(cur, wind, thrust)
	end)
end

function PlayerMeleeAnim.Init(initConfig: PlayerMeleeAnimConfig?)
	if initConfig then config = initConfig end
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if player then charRemovingConn = player.CharacterRemoving:Connect(stopActiveSwing) end
end

local function stopBlockPose()
	if blockConn then blockConn:Disconnect(); blockConn = nil end
	if blockJoints then
		for _, joint in blockJoints do
			if joint.Parent then
				if joint:IsA("Motor6D") then
					local base = joint:GetAttribute("_MeleeBaseC0")
					if typeof(base) == "CFrame" then joint.C0 = base end
				else joint.Transform = CFrame.identity end
			end
		end
		blockJoints = nil
	end
end

function PlayerMeleeAnim.SetBlocking(active: boolean)
	blocking = active
	if not active then stopBlockPose(); return end
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not (char and hum and hum.Health > 0) then return end
	stopBlockPose()
	local isR15 = hum.RigType == Enum.HumanoidRigType.R15
	local joints = collectJoints(char, isR15)
	blockJoints = joints
	blockConn = RunService.Stepped:Connect(function()
		if not blocking or not char.Parent or hum.Health <= 0 then stopBlockPose(); return end
		if activeSwing then return end
		if isR15 then
			applyJoint(joints, "RightShoulder", CFrame.Angles(math.rad(82), math.rad(-20), math.rad(-10)), false)
			applyJoint(joints, "RightElbow", CFrame.Angles(math.rad(92), 0, 0), false)
			applyJoint(joints, "LeftShoulder", CFrame.Angles(math.rad(88), math.rad(20), math.rad(10)), false)
			applyJoint(joints, "LeftElbow", CFrame.Angles(math.rad(98), 0, 0), false)
		else
			applyJoint(joints, "Right Shoulder", CFrame.Angles(0, 0, 1.25), false)
			applyJoint(joints, "Left Shoulder", CFrame.Angles(0, 0, -1.25), false)
		end
	end)
end

function PlayerMeleeAnim.PlayPunch()
	local now = os.clock()
	localCombo = if now - lastPunchAt <= 1.25 then (localCombo % 3) + 1 else 1
	lastPunchAt = now
	startSwing(if localCombo == 3 then "Uppercut" else "Punch")
end
function PlayerMeleeAnim.PlayKick()
	local now = os.clock()
	localCombo = if now - lastPunchAt <= 1.25 then (localCombo % 3) + 1 else 1
	lastPunchAt = now
	startSwing(if localCombo == 3 then "Stomp" else "Kick")
end
function PlayerMeleeAnim.PlayStomp() startSwing("Stomp") end
function PlayerMeleeAnim.PlayShove() startSwing("Shove") end
function PlayerMeleeAnim.Destroy()
	stopActiveSwing()
	blocking = false
	stopBlockPose()
	if charRemovingConn then charRemovingConn:Disconnect(); charRemovingConn = nil end
	initialized = false
end

return PlayerMeleeAnim
