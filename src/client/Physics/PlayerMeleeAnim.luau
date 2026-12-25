--!strict
-- Client procedural Punch & Shove animations (AnimationConstraint R15 + Motor6D R15/R6) with trails & whoosh SFX.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type PlayerMeleeAnimConfig = { GetPitchScale: (() -> number)? }
type SwingKind = "Punch" | "Shove" | "Uppercut" | "Kick" | "Stomp"
local Pose = require(script.Parent.CombatPose)
local View = require(script.Parent.PresentationView)
type JointInst = Pose.JointInst
type ActiveSwing = {
	character: Model, isR15: boolean, kind: SwingKind, side: number,
	startedAt: number, duration: number, joints: { [string]: JointInst },
}

local PUNCH_DUR, SHOVE_DUR = 0.26, 0.32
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
	if activeSwing then Pose.reset(activeSwing.joints); activeSwing = nil end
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

local applyJoint = Pose.apply
local function applyPose(swing: ActiveSwing, wind: number, thrust: number)
	local j, s = swing.joints, swing.side
	if swing.isR15 then
		if swing.kind == "Punch" then
			local actSh, actEl = if s == 1 then "RightShoulder" else "LeftShoulder", if s == 1 then "RightElbow" else "LeftElbow"
			local grdSh, grdEl = if s == 1 then "LeftShoulder" else "RightShoulder", if s == 1 then "LeftElbow" else "RightElbow"
			applyJoint(j, actSh, CFrame.new(0, thrust * 0.08, wind * 0.16 - thrust * 0.36)
				* CFrame.Angles(math.rad(-wind * 32 + thrust * 98), math.rad(wind * s * -16 + thrust * s * 18), math.rad(thrust * s * -10)))
			applyJoint(j, actEl, CFrame.Angles(math.rad(wind * 74 + thrust * 6), 0, 0))
			applyJoint(j, grdSh, CFrame.Angles(math.rad((wind + thrust) * 38), math.rad(thrust * s * -14), 0))
			applyJoint(j, grdEl, CFrame.Angles(math.rad((wind + thrust) * 68), 0, 0))
			applyJoint(j, "Waist", CFrame.Angles(math.rad(wind * 5 - thrust * 14), math.rad(wind * s * -18 + thrust * s * 28), 0), true)
			applyJoint(j, "Root", CFrame.new(0, -thrust * 0.08, -thrust * 0.22) * CFrame.Angles(math.rad(-thrust * 8), 0, 0), true)
		else
			local zOff = wind * 0.18 - thrust * 0.42
			for _, sideSign in { -1, 1 } do
				applyJoint(j, if sideSign == 1 then "RightShoulder" else "LeftShoulder",
					CFrame.new(sideSign * thrust * 0.08, thrust * 0.06, zOff)
					* CFrame.Angles(math.rad(wind * 42 + thrust * 96), math.rad(thrust * sideSign * -12), math.rad(thrust * sideSign * 10)))
				applyJoint(j, if sideSign == 1 then "RightElbow" else "LeftElbow", CFrame.Angles(math.rad(wind * 80 + thrust * 6), 0, 0))
			end
			applyJoint(j, "Waist", CFrame.Angles(math.rad(wind * 7 - thrust * 18), 0, 0), true)
			applyJoint(j, "Root", CFrame.new(0, -thrust * 0.10, -thrust * 0.28) * CFrame.Angles(math.rad(-thrust * 10), 0, 0), true)
		end
	elseif swing.kind == "Punch" then
		applyJoint(j, if s == 1 then "Right Shoulder" else "Left Shoulder",
			CFrame.new(0, 0, -thrust * 0.25) * CFrame.Angles(0, 0, math.rad(s * (wind * 20 + thrust * 95))))
		applyJoint(j, if s == 1 then "Left Shoulder" else "Right Shoulder", CFrame.Angles(0, 0, math.rad(-s * thrust * 32)))
		applyJoint(j, "RootJoint", CFrame.Angles(math.rad(thrust * 12 - wind * 4), 0, math.rad(s * (thrust * 22 - wind * 14))))
	else
		applyJoint(j, "Right Shoulder", CFrame.Angles(0, math.rad(thrust * 10), math.rad(wind * 42 + thrust * 94)))
		applyJoint(j, "Left Shoulder", CFrame.Angles(0, math.rad(-thrust * 10), math.rad(-(wind * 42 + thrust * 94))))
		applyJoint(j, "RootJoint", CFrame.Angles(math.rad(thrust * 16 - wind * 6), 0, 0))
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
	local duration = Pose.duration[kind] or (if kind == "Shove" then SHOVE_DUR else PUNCH_DUR)
	local flashed = false
	activeSwing = {
		character = char, isR15 = isR15, kind = kind, side = side,
		startedAt = os.clock(), duration = duration, joints = Pose.collect(char, isR15),
	}
	playWhooshSfx(hrp, kind == "Shove" or kind == "Stomp")

	Pose.trail(char, isR15, kind, side, duration, kind ~= "Punch")
	if kind == "Shove" then Pose.trail(char, isR15, kind, -side, duration, true) end

	steppedConn = RunService.Stepped:Connect(function()
		local cur = activeSwing
		if not cur or not cur.character.Parent or hum.Health <= 0 or char:GetAttribute("IsRagdolled") then stopActiveSwing(); return end
		local alpha = (os.clock() - cur.startedAt) / cur.duration
		if alpha >= 1 then stopActiveSwing(); return end
		if Pose.duration[kind] then
			Pose.finish(cur.joints, isR15, kind, side, alpha)
			if not flashed and alpha >= Pose.contactAt(kind) then
				flashed = true
				Pose.flash(char, isR15, kind, side)
			end
		else
			local wind, thrust = evalCurve(alpha)
			applyPose(cur, wind, thrust)
		end
	end)
end

function PlayerMeleeAnim.Init(initConfig: PlayerMeleeAnimConfig?)
	if initConfig then config = initConfig end
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if player then
		charRemovingConn = player.CharacterRemoving:Connect(function()
			stopActiveSwing()
			PlayerMeleeAnim.SetBlocking(false)
			localCombo, nextPunchSide, lastPunchAt = 0, 1, 0
		end)
	end
end

local function stopBlockPose()
	if blockConn then blockConn:Disconnect(); blockConn = nil end
	if blockJoints then Pose.reset(blockJoints); blockJoints = nil end
end

local parryStart = -math.huge
function PlayerMeleeAnim.Parry()
	if not View.allowMotion(true) then return end
	if not blocking then PlayerMeleeAnim.SetBlocking(true); blocking = false end
	parryStart = os.clock()
end

function PlayerMeleeAnim.SetBlocking(active: boolean)
	blocking = active
	parryStart = -math.huge
	if not active then stopBlockPose(); return end
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not (char and hum and hum.Health > 0) then return end
	stopBlockPose()
	local isR15 = hum.RigType == Enum.HumanoidRigType.R15
	local joints = Pose.collect(char, isR15)
	blockJoints = joints
	blockConn = RunService.Stepped:Connect(function()
		local elapsed = os.clock() - parryStart
		if (not blocking and elapsed >= 0.16) or not char.Parent or hum.Health <= 0 or char:GetAttribute("IsRagdolled") then stopBlockPose(); return end
		if activeSwing then return end
		Pose.guard(joints, isR15, true)
		if isR15 and elapsed < 0.16 then
			local snap = math.sin(math.pi * elapsed / 0.16)
			for _, arm in { "Right", "Left" } do
				applyJoint(joints, arm .. "Elbow", CFrame.Angles(math.rad(94 - 52 * snap), 0, 0))
			end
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
