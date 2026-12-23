--!strict
-- Client-side replicated NPC & Player combat motion renderer (guard stance, telegraphed wind-ups,
-- jabs/crosses/haymakers/uppercuts/shoves/baton swings & special move poses).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local CombatVfx = require(script.Parent.CombatVfxRenderer)

type JointInst = AnimationConstraint | Motor6D
type ActiveAnim = {
	Model: Model, IsR15: boolean, Mode: string, Side: number,
	StartedAt: number, Duration: number, Joints: { [string]: JointInst },
}

local CombatMotionClient = {}
local activeAnims: { [Model]: ActiveAnim } = {}
local guardCache: { [Model]: { [string]: JointInst } } = {}
local connections: { RBXScriptConnection } = {}
local initialized, lastGuardScan = false, 0

local function collectJoints(model: Model, isR15: boolean): { [string]: JointInst }
	local names = if isR15
		then { "RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow", "RightHip", "RightKnee", "LeftHip", "LeftKnee", "Waist" }
		else { "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }
	local out: { [string]: JointInst } = {}
	for _, n in names do
		for _, d in model:GetDescendants() do
			if d.Name == n and (d:IsA("AnimationConstraint") or d:IsA("Motor6D")) then
				if d:IsA("Motor6D") and typeof(d:GetAttribute("_BrawlBaseC0")) ~= "CFrame" then
					d:SetAttribute("_BrawlBaseC0", d.C0)
				end
				out[n] = d; break
			end
		end
	end
	return out
end

local function applyJoint(joints: { [string]: JointInst }, name: string, offset: CFrame)
	local j = joints[name]
	if not j or not j.Parent then return end
	if j:IsA("AnimationConstraint") then j.Transform = offset
	else
		local base = j:GetAttribute("_BrawlBaseC0")
		if typeof(base) == "CFrame" then j.C0 = base * offset end
	end
end

local function resetJoints(joints: { [string]: JointInst })
	for _, j in joints do
		if j.Parent then
			if j:IsA("Motor6D") then
				local base = j:GetAttribute("_BrawlBaseC0")
				if typeof(base) == "CFrame" then j.C0 = base end
			else j.Transform = CFrame.identity end
		end
	end
end

local function applyGuardPose(joints: { [string]: JointInst }, isR15: boolean, tight: boolean)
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

local function applySwingPose(anim: ActiveAnim, alpha: number)
	local j, s, m = anim.Joints, anim.Side, anim.Mode
	if not anim.IsR15 then
		if m == "Kick" or m == "Stomp" then
			applyJoint(j, if s == 1 then "Right Hip" else "Left Hip", CFrame.Angles(0, 0, s * math.sin(alpha * math.pi) * 1.25))
			return
		end
		local swing = if m == "Windup" then -0.75 * math.sin(alpha * math.pi * 0.5) else math.sin(alpha * math.pi) * 1.65
		applyJoint(j, if s == 1 then "Right Shoulder" else "Left Shoulder", CFrame.Angles(0, 0, s * swing))
		return
	end
	local actSh, actEl = if s == 1 then "RightShoulder" else "LeftShoulder", if s == 1 then "RightElbow" else "LeftElbow"
	local grdSh, grdEl = if s == 1 then "LeftShoulder" else "RightShoulder", if s == 1 then "LeftElbow" else "RightElbow"
	if m == "Kick" or m == "Stomp" then
		local actHip, actKnee = if s == 1 then "RightHip" else "LeftHip", if s == 1 then "RightKnee" else "LeftKnee"
		local t = math.sin(alpha * math.pi)
		if m == "Stomp" then
			local lift = if alpha < 0.45 then alpha / 0.45 else math.max(0, 1 - (alpha - 0.45) / 0.35)
			applyJoint(j, actHip, CFrame.Angles(math.rad(lift * 92 + (1 - lift) * 18), 0, 0))
			applyJoint(j, actKnee, CFrame.Angles(math.rad(-lift * 98), 0, 0))
			applyJoint(j, "Waist", CFrame.Angles(math.rad(-16 * (1 - lift)), 0, 0))
		else
			applyJoint(j, actHip, CFrame.Angles(math.rad(76 * t), math.rad(-14 * s * t), 0))
			applyJoint(j, actKnee, CFrame.Angles(math.rad(-12 * (1 - t)), 0, 0))
			applyJoint(j, "Waist", CFrame.Angles(math.rad(-10 * t), math.rad(-18 * s * t), 0))
		end
		return
	end
	if m == "Windup" then
		local w = math.sin(alpha * math.pi * 0.5)
		applyJoint(j, actSh, CFrame.Angles(math.rad(-42 * w), math.rad(-26 * s * w), math.rad(22 * s * w)))
		applyJoint(j, actEl, CFrame.Angles(math.rad(88 * w), 0, 0))
		applyJoint(j, grdSh, CFrame.Angles(math.rad(68 * w), math.rad(16 * s * w), 0))
		applyJoint(j, grdEl, CFrame.Angles(math.rad(78 * w), 0, 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(6 * w), math.rad(-26 * s * w), 0))
	elseif m == "Uppercut" or m == "RisingUppercut" then
		local t = math.sin(alpha * math.pi)
		applyJoint(j, actSh, CFrame.Angles(math.rad(148 * t), math.rad(12 * s * t), math.rad(-14 * s * t)))
		applyJoint(j, actEl, CFrame.Angles(math.rad(55 * (1 - t * 0.6)), 0, 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(-16 * t), math.rad(28 * s * t), 0))
	elseif m == "Shove" or m == "MeteorSlam" then
		local t = math.sin(alpha * math.pi)
		local pitch = if m == "MeteorSlam" then (135 - alpha * 185) else (98 * t)
		applyJoint(j, "RightShoulder", CFrame.Angles(math.rad(pitch), math.rad(-10 * t), 0))
		applyJoint(j, "LeftShoulder", CFrame.Angles(math.rad(pitch), math.rad(10 * t), 0))
		applyJoint(j, "RightElbow", CFrame.Angles(math.rad(30), 0, 0))
		applyJoint(j, "LeftElbow", CFrame.Angles(math.rad(30), 0, 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(-22 * t), 0, 0))
	elseif m == "HandPull" then
		local yank = if alpha < 0.4 then alpha / 0.4 else 1 - (alpha - 0.4) / 0.6
		applyJoint(j, "RightShoulder", CFrame.Angles(math.rad(105 * yank + 35), math.rad(-18 * (1 - yank)), 0))
		applyJoint(j, "RightElbow", CFrame.Angles(math.rad(12 + 86 * (1 - yank)), 0, 0))
		applyJoint(j, "LeftShoulder", CFrame.Angles(math.rad(48 * yank), math.rad(20), 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(10 * (1 - yank)), math.rad(-28 * (1 - yank)), 0))
	elseif m == "HandWhip" then
		local sweep = math.sin(alpha * math.pi)
		applyJoint(j, "RightShoulder", CFrame.Angles(math.rad(135 - alpha * 170), math.rad(-26 * sweep), math.rad(-22 * sweep)))
		applyJoint(j, "LeftShoulder", CFrame.Angles(math.rad(125 - alpha * 160), math.rad(26 * sweep), math.rad(22 * sweep)))
		applyJoint(j, "RightElbow", CFrame.Angles(math.rad(22), 0, 0))
		applyJoint(j, "LeftElbow", CFrame.Angles(math.rad(22), 0, 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(-24 * sweep), math.rad(34 * (alpha - 0.5)), 0))
	elseif m == "WhirlingVortex" then
		applyJoint(j, "RightShoulder", CFrame.Angles(math.rad(10), 0, math.rad(82)))
		applyJoint(j, "LeftShoulder", CFrame.Angles(math.rad(10), 0, math.rad(-82)))
		applyJoint(j, "Waist", CFrame.Angles(0, alpha * math.pi * 6, 0))
	else
		local t = math.sin(alpha * math.pi)
		local mult = if m == "Haymaker" or m == "Baton" then 1.2 else 1.0
		applyJoint(j, actSh, CFrame.Angles(math.rad(102 * t * mult), math.rad(22 * s * t), math.rad(-16 * s * t)))
		applyJoint(j, actEl, CFrame.Angles(math.rad(24 * (1 - t)), 0, 0))
		applyJoint(j, grdSh, CFrame.Angles(math.rad(54 * t), 0, 0))
		applyJoint(j, grdEl, CFrame.Angles(math.rad(72 * t), 0, 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(-12 * t), math.rad(30 * s * t), 0))
	end
end

local function addFistTrail(model: Model, isR15: boolean, side: number, dur: number, heavy: boolean)
	local pName = if isR15 then (if side == 1 then "RightHand" else "LeftHand") else (if side == 1 then "Right Arm" else "Left Arm")
	local part = model:FindFirstChild(pName)
	if not part or not part:IsA("BasePart") then return end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position, a0.Parent, a1.Parent = Vector3.new(0, 0.28, 0), Vector3.new(0, -0.28, 0), part, part
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1, tr.Lifetime, tr.LightEmission, tr.FaceCamera = a0, a1, 0.14, 0.85, true
	tr.Color = if heavy then ColorSequence.new(Color3.fromRGB(255, 224, 96), Color3.fromRGB(255, 76, 48))
		else ColorSequence.new(Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 162, 68))
	tr.Transparency = NumberSequence.new(0.15, 1)
	tr.Parent = part
	Debris:AddItem(tr, dur + 0.18); Debris:AddItem(a0, dur + 0.2); Debris:AddItem(a1, dur + 0.2)
end

local function startModelAnim(model: Model, mode: string, side: number, dur: number, trail: boolean, heavy: boolean)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or model:GetAttribute("IsRagdolled") == true then return end
	local isR15 = hum.RigType == Enum.HumanoidRigType.R15
	local prev = activeAnims[model]
	if prev then resetJoints(prev.Joints) end
	local joints = collectJoints(model, isR15)
	activeAnims[model] = { Model = model, IsR15 = isR15, Mode = mode, Side = side, StartedAt = os.clock(), Duration = dur, Joints = joints }
	if trail then addFistTrail(model, isR15, side, dur, heavy) end
end

local function stepGuards(now: number)
	local localChar = Players.LocalPlayer and Players.LocalPlayer.Character
	local checked: { [Model]: boolean } = {}
	local function checkModel(m: Model)
		if checked[m] or m == localChar or activeAnims[m] or m:GetAttribute("IsRagdolled") == true then return end
		checked[m] = true
		local pose = m:GetAttribute("NpcCombatPose") or m:GetAttribute("PlayerCombatPose")
		local blk = m:GetAttribute("NpcBlockingUntil")
		local isBlk = (type(blk) == "number" and blk > now) or pose == "Block"
		if pose == "Guard" or isBlk then
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local isR15 = hum.RigType == Enum.HumanoidRigType.R15
				local joints = guardCache[m] or collectJoints(m, isR15)
				guardCache[m] = joints
				applyGuardPose(joints, isR15, isBlk)
				return
			end
		end
		if guardCache[m] then resetJoints(guardCache[m]); guardCache[m] = nil end
	end
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then for _, m in dummies:GetChildren() do if m:IsA("Model") then checkModel(m) end end end
	for _, p in Players:GetPlayers() do if p.Character then checkModel(p.Character) end end
	for m, j in guardCache do if not m.Parent or not checked[m] then resetJoints(j); guardCache[m] = nil end end
end

function CombatMotionClient.Init()
	if initialized then return end
	initialized = true
	table.insert(connections, Remotes.get(Remotes.Names.ToyFxEvent).OnClientEvent:Connect(function(kind: any, pos: any, dir: any, extra: any)
		if type(kind) ~= "string" then return end
		if kind == "FighterWindup" or kind == "FighterSwing" or kind == "FighterBlock" or kind == "FighterParry" or kind == "FighterDodge" or kind == "FighterSpecial" or kind == "FighterStomp" or kind == "HandTetherControl" or kind == "HandTetherRelease" or kind == "RagdollKoLaunch" then
			local p = if typeof(pos) == "Vector3" then pos else Vector3.zero
			local d = if typeof(dir) == "Vector3" then dir else Vector3.new(0, 0, -1)
			CombatVfx.HandleEvent(kind, p, d, extra)
			local tbl = if type(extra) == "table" then extra else nil
			local actor = if tbl and typeof(tbl.Actor) == "Instance" and tbl.Actor:IsA("Model") then tbl.Actor :: Model else nil
			if not actor then return end
			local localChar = Players.LocalPlayer and Players.LocalPlayer.Character
			if kind == "FighterWindup" then
				startModelAnim(actor, "Windup", 1, tonumber(tbl and tbl.Duration) or 0.36, false, false)
			elseif kind == "HandTetherControl" then
				local mode = if tbl and tbl.Mode == "PullToHand" then "HandPull" else "HandWhip"
				startModelAnim(actor, mode, 1, 0.38, true, true)
			elseif kind == "FighterSwing" and actor ~= localChar then
				startModelAnim(actor, tostring(tbl and tbl.Kind or "Jab"), tonumber(tbl and tbl.Side) or 1, 0.28, true, (tbl and tbl.Heavy) == true)
			elseif kind == "FighterSpecial" then
				local moveId = tostring(tbl and tbl.MoveId or "Uppercut")
				local dur = if moveId == "WhirlingVortex" then 1.32 elseif moveId == "PhantomBarrage" then 0.65 else 0.45
				startModelAnim(actor, moveId, 1, dur, true, true)
			end
		end
	end))
	table.insert(connections, RunService.Stepped:Connect(function()
		local now = os.clock()
		for m, anim in activeAnims do
			if not m.Parent or m:GetAttribute("IsRagdolled") == true then resetJoints(anim.Joints); activeAnims[m] = nil; continue end
			local alpha = (now - anim.StartedAt) / math.max(0.05, anim.Duration)
			if alpha >= 1 then resetJoints(anim.Joints); activeAnims[m] = nil
			else applySwingPose(anim, alpha) end
		end
		if now - lastGuardScan >= 0.05 then lastGuardScan = now; stepGuards(now) end
	end))
end

function CombatMotionClient.Destroy()
	for _, c in connections do c:Disconnect() end; table.clear(connections)
	for _, a in activeAnims do resetJoints(a.Joints) end; table.clear(activeAnims)
	for _, j in guardCache do resetJoints(j) end; table.clear(guardCache)
	initialized = false
end

return CombatMotionClient
