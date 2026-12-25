--!strict
-- Shared local and observer joint ownership, timing and follow-through.
local Fx = require(script.Parent.CombatFxBudget)
local Prim = require(script.Parent.AnimeVfxPrimitives)
local View = require(script.Parent.PresentationView)
local Pose = {}
export type JointInst = AnimationConstraint | Motor6D
type Joints = { [string]: JointInst }

function Pose.collect(model: Model, isR15: boolean): Joints
	local names = if isR15
		then { "RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow", "RightHip", "RightKnee", "LeftHip", "LeftKnee", "Waist", "Root" }
		else { "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip", "RootJoint" }
	local out: Joints = {}
	for _, d in model:GetDescendants() do
		if (d:IsA("AnimationConstraint") or d:IsA("Motor6D")) and table.find(names, d.Name) and not out[d.Name] then
			if d:IsA("Motor6D") and typeof(d:GetAttribute("_BrawlBaseC0")) ~= "CFrame" then
				d:SetAttribute("_BrawlBaseC0", d.C0)
			end
			out[d.Name] = d
		end
	end
	return out
end

local function applyJoint(joints: { [string]: JointInst }, name: string, offset: CFrame, additive: boolean?)
	local j = joints[name]
	if not j or not j.Parent then return end
	if j:IsA("AnimationConstraint") then j.Transform = if additive then j.Transform * offset else offset
	else
		local base = j:GetAttribute("_BrawlBaseC0")
		if typeof(base) == "CFrame" then j.C0 = base * offset end
	end
end

function Pose.reset(joints: { [string]: JointInst })
	for _, j in joints do
		if j.Parent then
			if j:IsA("Motor6D") then
				local base = j:GetAttribute("_BrawlBaseC0")
				if typeof(base) == "CFrame" then j.C0 = base end
			else j.Transform = CFrame.identity end
		end
	end
end

function Pose.guard(joints: { [string]: JointInst }, isR15: boolean, tight: boolean)
	if isR15 then
		local raise = if tight then 86 else 58
		local elbow = if tight then 94 else 72
		applyJoint(joints, "RightShoulder", CFrame.Angles(math.rad(raise), math.rad(-18), math.rad(-10)))
		applyJoint(joints, "RightElbow", CFrame.Angles(math.rad(elbow), 0, 0))
		applyJoint(joints, "LeftShoulder", CFrame.Angles(math.rad(raise + 8), math.rad(18), math.rad(10)))
		applyJoint(joints, "LeftElbow", CFrame.Angles(math.rad(elbow + 6), 0, 0))
	else
		local z = if tight then 1.3 else 0.85
		applyJoint(joints, "Right Shoulder", CFrame.Angles(0, 0, z))
		applyJoint(joints, "Left Shoulder", CFrame.Angles(0, 0, -z))
	end
end

Pose.apply = applyJoint
Pose.duration = { Kick = 0.29, Stomp = 0.33, Uppercut = 0.32 } :: { [string]: number }
function Pose.contactAt(kind: string): number
	return if kind == "Stomp" then 0.47 else 0.39
end

local function limb(model: Model, isR15: boolean, kind: string, side: number): BasePart?
	local foot = kind == "Kick" or kind == "Stomp"
	local prefix = if side == 1 then "Right" else "Left"
	local name = if isR15 then (if foot then "Foot" else "Hand") else (if foot then " Leg" else " Arm")
	local part = model:FindFirstChild(prefix .. name)
	return if part and part:IsA("BasePart") then part else nil
end

function Pose.trail(model: Model, isR15: boolean, kind: string, side: number, duration: number, heavy: boolean)
	if not View.allowMotion(true) then return end
	local part = limb(model, isR15, kind, side)
	if not part or not Fx.near(part.Position, 65) then return end
	local col = if heavy then Color3.fromRGB(255, 222, 96) else Color3.fromRGB(255, 250, 225)
	local accent = if heavy then Color3.fromRGB(255, 98, 48) else Color3.fromRGB(255, 165, 65)
	Fx.trail(part, col, accent, duration * 0.75, if heavy then 0.38 else 0.28, 0.11, nil)
end

-- Short load, sharp extension, readable hold, then a smooth recovery.
function Pose.curve(alpha: number, kind: string): (number, number)
	local load = if kind == "Stomp" then 0.27 else 0.17
	if alpha < load then return math.sin(alpha / load * math.pi * 0.5), 0 end
	if alpha < load + 0.18 then
		local wind = (1 - (alpha - load) / 0.18) ^ 3
		return wind, 1 - wind
	end
	local t = math.clamp((alpha - 0.58) / 0.42, 0, 1)
	return 0, 1 - t * t * (3 - 2 * t)
end

function Pose.flash(model: Model, isR15: boolean, kind: string, side: number)
	local part = limb(model, isR15, kind, side)
	if not part or not Fx.near(part.Position, 55) or not View.allowMotion(true) then return end
	Prim.contact(part.Position, Color3.fromRGB(255, 239, 152), Color3.fromRGB(255, 126, 50),
		if kind == "Kick" then 2.6 else 3.6, if kind == "Kick" then 5 else 7, false, false)
end

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function Pose.finish(j: Joints, isR15: boolean, kind: string, s: number, alpha: number)
	local wind, hit = Pose.curve(alpha, kind)
	local active, guard = if s == 1 then "Right" else "Left", if s == 1 then "Left" else "Right"
	if not isR15 then
		local arm = kind == "Uppercut"
		local angle = if arm then 148 * hit - 32 * wind elseif kind == "Kick" then 78 * hit - 24 * wind else 92 * wind + 18 * hit
		applyJoint(j, active .. (if arm then " Shoulder" else " Hip"), angles(0, 0, s * angle))
		applyJoint(j, "RootJoint", angles(if kind == "Stomp" then hit * 16 else -hit * 10, 0, 0))
		return
	end
	local shoulder, hip, knee = active .. "Shoulder", active .. "Hip", active .. "Knee"
	if kind == "Uppercut" then
		applyJoint(j, shoulder, CFrame.new(0, 0.2 * hit, wind * 0.12 - hit * 0.32)
			* angles(149 * hit - 42 * wind, 18 * s * hit, -14 * s * hit))
		applyJoint(j, active .. "Elbow", angles(wind * 86 + hit * 34, 0, 0))
		applyJoint(j, guard .. "Shoulder", angles(44 * wind + 26 * hit, 0, -12 * s * hit))
		applyJoint(j, guard .. "Elbow", angles(74 * (wind + hit), 0, 0))
		applyJoint(j, "Waist", angles(12 * wind - 16 * hit, s * (39 * hit - 28 * wind), 6 * s * hit))
		applyJoint(j, "Root", CFrame.new(0, 0.19 * hit - 0.14 * wind, -0.29 * hit))
	elseif kind == "Kick" then
		applyJoint(j, hip, angles(32 * wind + 67 * hit, -16 * s * hit, 9 * s * hit))
		applyJoint(j, knee, angles(-86 * wind - 5 * hit, 0, 0))
		applyJoint(j, shoulder, angles(-35 * hit, 0, s * 32 * hit))
		applyJoint(j, guard .. "Shoulder", angles(26 * hit, 0, -s * 23 * hit))
		applyJoint(j, "Waist", angles(12 * hit, -26 * s * hit, -8 * s * hit))
		applyJoint(j, "Root", CFrame.new(0, -0.12 * hit, -0.24 * hit))
	else
		applyJoint(j, hip, angles(102 * wind + 20 * hit, 0, 0))
		applyJoint(j, knee, angles(-108 * wind - 6 * hit, 0, 0))
		applyJoint(j, "RightShoulder", angles(38 * wind - 28 * hit, 0, 23 * (wind + hit)))
		applyJoint(j, "LeftShoulder", angles(38 * wind - 28 * hit, 0, -23 * (wind + hit)))
		applyJoint(j, "Waist", angles(9 * wind - 27 * hit, 9 * s * hit, 0))
		applyJoint(j, "Root", CFrame.new(0, wind * 0.16 - hit * 0.27, -hit * 0.22))
	end
end

return Pose
