--!strict
-- Client-side replicated NPC & Player combat motion renderer (guard stance, telegraphed wind-ups,
-- jabs/crosses/haymakers/uppercuts/shoves/baton swings & special move poses).

local Pose = require(script.Parent.CombatPose)
local Fx = require(script.Parent.CombatFxBudget)
local View = require(script.Parent.PresentationView)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local CombatVfx = require(script.Parent.CombatVfxRenderer)

type JointInst = Pose.JointInst
type ActiveAnim = { Model: Model, IsR15: boolean, Mode: string, Side: number, StartedAt: number, Duration: number, Flashed: boolean?, Joints: { [string]: JointInst } }
type ActiveDash = { Actor: Model, Root: BasePart, Hum: Humanoid, Dir: Vector3, Speed: number, StartedAt: number, Duration: number }

local CombatMotionClient = {}
local activeAnims: { [Model]: ActiveAnim } = {}
local guardCache: { [Model]: { [string]: JointInst } } = {}
local activeDash: ActiveDash? = nil
local connections: { RBXScriptConnection } = {}
local initialized, lastGuardScan = false, 0

local applyJoint, resetJoints = Pose.apply, Pose.reset

local function applySwingPose(anim: ActiveAnim, alpha: number)
	local j, s, m = anim.Joints, anim.Side, anim.Mode
	if Pose.duration[m] then
		Pose.finish(j, anim.IsR15, m, s, alpha)
		if not anim.Flashed and alpha >= Pose.contactAt(m) then
			anim.Flashed = true
			Pose.flash(anim.Model, anim.IsR15, m, s)
		end
		return
	end
	if not anim.IsR15 then
		local swing = if m == "Windup" then -0.75 * math.sin(alpha * math.pi * 0.5) else math.sin(alpha * math.pi) * 1.65
		applyJoint(j, if s == 1 then "Right Shoulder" else "Left Shoulder", CFrame.Angles(0, 0, s * swing))
		return
	end
	local actSh, actEl = if s == 1 then "RightShoulder" else "LeftShoulder", if s == 1 then "RightElbow" else "LeftElbow"
	local grdSh, grdEl = if s == 1 then "LeftShoulder" else "RightShoulder", if s == 1 then "LeftElbow" else "RightElbow"
	if m == "Windup" then
		local w = math.sin(alpha * math.pi * 0.5)
		applyJoint(j, actSh, CFrame.Angles(math.rad(-42 * w), math.rad(-26 * s * w), math.rad(22 * s * w)))
		applyJoint(j, actEl, CFrame.Angles(math.rad(88 * w), 0, 0))
		applyJoint(j, grdSh, CFrame.Angles(math.rad(68 * w), math.rad(16 * s * w), 0))
		applyJoint(j, grdEl, CFrame.Angles(math.rad(78 * w), 0, 0))
		applyJoint(j, "Waist", CFrame.Angles(math.rad(6 * w), math.rad(-26 * s * w), 0))
	elseif m == "RisingUppercut" then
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
	elseif m == "PhantomBarrage" and View.allowMotion(true) then
		local beat = alpha * 5
		local side = if math.floor(beat) % 2 == 0 then 1 else -1
		local snap = math.sin((beat % 1) * math.pi)
		for _, sign in { 1, -1 } do
			local arm = if sign == 1 then "Right" else "Left"
			local thrust = if sign == side then snap else 0
			applyJoint(j, arm .. "Shoulder", CFrame.Angles(math.rad(48 + 58 * thrust), 0, 0))
			applyJoint(j, arm .. "Elbow", CFrame.Angles(math.rad(78 - 72 * thrust), 0, 0))
		end
		applyJoint(j, "Waist", CFrame.Angles(-0.16, side * snap * 0.44, 0))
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

local function startModelAnim(model: Model, mode: string, side: number, dur: number, trail: boolean, heavy: boolean)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or model:GetAttribute("IsRagdolled") == true then return end
	local isR15 = hum.RigType == Enum.HumanoidRigType.R15
	local prev = activeAnims[model]
	if prev then resetJoints(prev.Joints) end
	local joints = guardCache[model] or Pose.collect(model, isR15)
	guardCache[model] = nil
	activeAnims[model] = { Model = model, IsR15 = isR15, Mode = mode, Side = side, StartedAt = os.clock(), Duration = Pose.duration[mode] or dur, Joints = joints }
	if trail then Pose.trail(model, isR15, mode, side, Pose.duration[mode] or dur, heavy or Pose.duration[mode] ~= nil) end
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
				local joints = guardCache[m] or Pose.collect(m, isR15)
				guardCache[m] = joints
				Pose.guard(joints, isR15, isBlk)
				return
			end
		end
		if guardCache[m] then resetJoints(guardCache[m]); guardCache[m] = nil end
	end
	local dummies = if Workspace then Workspace:FindFirstChild("Dummies") else nil
	if dummies then for _, m in dummies:GetChildren() do if m:IsA("Model") then checkModel(m) end end end
	for _, p in Players:GetPlayers() do if p.Character then checkModel(p.Character) end end
	for m, j in guardCache do if not m.Parent or not checked[m] then resetJoints(j); guardCache[m] = nil end end
end

-- Drive sustained horizontal velocity over the dash window so Humanoid ground traction does not brake it in 1 frame.
local function confirmedDash(actor: Model, kind: string, origin: Vector3, dir: Vector3, data: any)
	local dodge = kind == "FighterDodge" and not data.Evaded
	if not dodge and not (kind == "FighterSpecial" and data.MoveId == "PhantomBarrage") then return end
	local root, hum = actor:FindFirstChild("HumanoidRootPart"), actor:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or root.Anchored or not hum or hum.Health <= 0 or hum.Sit then return end
	if actor:GetAttribute("IsRagdolled") or (root.Position - origin).Magnitude > 10 then return end
	local now, flat = os.clock(), Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 or (activeDash and activeDash.Actor == actor and now - activeDash.StartedAt < 0.15) then return end
	local unit, speed, dur = flat.Unit, if dodge then 72 else 58, if dodge then 0.22 else 0.20
	local vel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(unit.X * speed, math.max(vel.Y, 0), unit.Z * speed)
	activeDash = { Actor = actor, Root = root, Hum = hum, Dir = unit, Speed = speed, StartedAt = now, Duration = dur }
end

local function stepDash(now: number)
	local d = activeDash
	if not d then return end
	if not d.Actor.Parent or not d.Root.Parent or d.Root.Anchored or d.Hum.Health <= 0 or d.Hum.Sit or d.Actor:GetAttribute("IsRagdolled") == true then
		activeDash = nil; return
	end
	local alpha, vel = (now - d.StartedAt) / d.Duration, d.Root.AssemblyLinearVelocity
	if alpha >= 1 then
		local endSpd = math.min(d.Speed * 0.28, 18)
		d.Root.AssemblyLinearVelocity = Vector3.new(d.Dir.X * endSpd, vel.Y, d.Dir.Z * endSpd)
		activeDash = nil; return
	end
	local spd = d.Speed * (1 - 0.45 * alpha)
	d.Root.AssemblyLinearVelocity = Vector3.new(d.Dir.X * spd, vel.Y, d.Dir.Z * spd)
end

function CombatMotionClient.Init()
	if initialized then return end
	initialized = true
	table.insert(connections, Remotes.get(Remotes.Names.ToyFxEvent).OnClientEvent:Connect(function(kind: any, pos: any, dir: any, extra: any)
		if type(kind) ~= "string" then return end
		if kind == "FighterWindup" or kind == "FighterSwing" or kind == "FighterBlock" or kind == "FighterParry" or kind == "FighterDodge" or kind == "FighterSpecial" or kind == "FighterStomp" or kind == "HandTetherControl" or kind == "HandTetherRelease" or kind == "RagdollKoLaunch" then
			local p = if typeof(pos) == "Vector3" then pos else Vector3.zero
			local d = if typeof(dir) == "Vector3" then dir else Vector3.new(0, 0, -1)
			local tbl = if type(extra) == "table" then extra else nil
			local actor = if tbl and typeof(tbl.Actor) == "Instance" and tbl.Actor:IsA("Model") then tbl.Actor :: Model else nil
			local localChar = Players.LocalPlayer and Players.LocalPlayer.Character
			if actor and actor == localChar then confirmedDash(actor, kind, p, d, tbl) end
			CombatVfx.HandleEvent(kind, p, d, extra)
			if not actor or not Fx.near(p, 100) then return end
			if kind == "FighterWindup" then startModelAnim(actor, "Windup", 1, tonumber(tbl and tbl.Duration) or 0.36, false, false)
			elseif kind == "HandTetherControl" then startModelAnim(actor, if tbl and tbl.Mode == "PullToHand" then "HandPull" else "HandWhip", 1, 0.38, true, true)
			elseif kind == "FighterSwing" and actor ~= localChar then startModelAnim(actor, tostring(tbl and tbl.Kind or "Jab"), tonumber(tbl and tbl.Side) or 1, 0.28, true, (tbl and tbl.Heavy) == true)
			elseif kind == "FighterSpecial" then
				local moveId = tostring(tbl and tbl.MoveId or "Uppercut")
				startModelAnim(actor, moveId, 1, if moveId == "WhirlingVortex" then 1.32 elseif moveId == "PhantomBarrage" then 0.65 else 0.45, true, true)
			end
		end
	end))
	table.insert(connections, RunService.Stepped:Connect(function()
		local now = os.clock()
		stepDash(now)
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
	activeDash = nil
	initialized = false
end

return CombatMotionClient
