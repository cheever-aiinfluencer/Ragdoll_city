--!strict
-- Lightweight server-side Animator controller for NPCs (official R6 & R15 Idle/Walk/Run blended by velocity,
-- with weight/speed caching to avoid redundant replication calls).

export type AnimRecord = {
	Humanoid: Humanoid,
	Root: BasePart,
	Animator: Animator,
	IdleTrack: AnimationTrack?,
	WalkTrack: AnimationTrack?,
	RunTrack: AnimationTrack?,
	IdleW: number,
	WalkW: number,
	RunW: number,
	WalkSpd: number,
	RunSpd: number,
	Paused: boolean,
	LastMode: string,
}

local R6_IDLE_ID = "rbxassetid://180435571"
local R6_WALK_ID = "rbxassetid://180426354"
local R6_RUN_ID = "rbxassetid://180426354"
local R15_IDLE_ID = "rbxassetid://507766388"
local R15_WALK_ID = "rbxassetid://507777826"
local R15_RUN_ID = "rbxassetid://507767714"

local function makeAnim(name: string, id: string): Animation
	local a = Instance.new("Animation")
	a.Name, a.AnimationId = name, id
	return a
end

local r6Idle = makeAnim("R6Idle", R6_IDLE_ID)
local r6Walk = makeAnim("R6Walk", R6_WALK_ID)
local r6Run = makeAnim("R6Run", R6_RUN_ID)
local r15Idle = makeAnim("R15Idle", R15_IDLE_ID)
local r15Walk = makeAnim("R15Walk", R15_WALK_ID)
local r15Run = makeAnim("R15Run", R15_RUN_ID)

local NpcAnimator = {}
local records: { [Model]: AnimRecord } = {}

local function loadTrack(animator: Animator, anim: Animation, priority: Enum.AnimationPriority): AnimationTrack?
	local ok, track = pcall(function()
		local t = animator:LoadAnimation(anim)
		t.Priority = priority
		t.Looped = true
		return t
	end)
	return if ok and track then track :: AnimationTrack else nil
end

local function applyTrack(
	track: AnimationTrack?,
	weight: number,
	speed: number,
	prevW: number,
	prevSpd: number,
	fadeTime: number
): (number, number)
	if not track then
		return 0, 1
	end
	if weight <= 0.02 then
		if track.IsPlaying then
			track:Stop(fadeTime)
		end
		return 0, 1
	end
	if not track.IsPlaying then
		track:Play(fadeTime, weight, speed)
		return weight, speed
	end
	local outW, outSpd = prevW, prevSpd
	if math.abs(weight - prevW) > 0.02 then
		track:AdjustWeight(weight, fadeTime)
		outW = weight
	end
	if math.abs(speed - prevSpd) > 0.03 then
		track:AdjustSpeed(speed)
		outSpd = speed
	end
	return outW, outSpd
end

function NpcAnimator.Attach(model: Model): AnimRecord?
	if records[model] then return records[model] end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") then return nil end

	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end

	local isR6 = hum.RigType == Enum.HumanoidRigType.R6
	local idleTrack = loadTrack(animator, if isR6 then r6Idle else r15Idle, Enum.AnimationPriority.Idle)
	local walkTrack = loadTrack(animator, if isR6 then r6Walk else r15Walk, Enum.AnimationPriority.Movement)
	local runTrack = loadTrack(animator, if isR6 then r6Run else r15Run, Enum.AnimationPriority.Movement)
	if idleTrack then
		idleTrack:Play(0.15, 1, 1)
	end

	local rec: AnimRecord = {
		Humanoid = hum,
		Root = root,
		Animator = animator,
		IdleTrack = idleTrack,
		WalkTrack = walkTrack,
		RunTrack = runTrack,
		IdleW = if idleTrack then 1 else 0,
		WalkW = 0,
		RunW = 0,
		WalkSpd = 1,
		RunSpd = 1,
		Paused = false,
		LastMode = "Idle",
	}
	records[model] = rec
	model:SetAttribute("AnimState", "Idle")
	return rec
end

function NpcAnimator.Update(model: Model, isRagdolled: boolean)
	local rec = records[model] or NpcAnimator.Attach(model)
	if not rec then return end

	local hum = rec.Humanoid
	local shouldPause = isRagdolled
		or hum.PlatformStand
		or hum.Health <= 0
		or model:GetAttribute("GrabbedByUserId") ~= nil
		or model:GetAttribute("IsKnockedOut") == true

	if shouldPause then
		if not rec.Paused then
			rec.Paused = true
			if rec.IdleTrack and rec.IdleTrack.IsPlaying then rec.IdleTrack:Stop(0.15) end
			if rec.WalkTrack and rec.WalkTrack.IsPlaying then rec.WalkTrack:Stop(0.15) end
			if rec.RunTrack and rec.RunTrack.IsPlaying then rec.RunTrack:Stop(0.15) end
			rec.IdleW, rec.WalkW, rec.RunW = 0, 0, 0
			rec.WalkSpd, rec.RunSpd = 1, 1
			rec.LastMode = "Paused"
			model:SetAttribute("AnimState", "Paused")
		end
		return
	end

	rec.Paused = false
	local vel = rec.Root.AssemblyLinearVelocity
	local hSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude

	local idleW, walkW, runW = 1, 0, 0
	local walkSpd = math.clamp(hSpeed / 11, 0.35, 1.1)
	local runSpd = 1
	local mode = "Idle"

	if model:GetAttribute("IsCrawling") then
		mode = "Crawl"
	elseif model:GetAttribute("IsLimping") and hSpeed >= 0.65 then
		idleW, walkW, walkSpd, mode = 0.15, 0.85, math.clamp(hSpeed / 9, 0.35, 1), "Limp"
	elseif hSpeed >= 11.2 then
		local runT = math.clamp((hSpeed - 11.2) / 3.8, 0, 1)
		idleW, walkW, runW = 0, 1 - runT, runT
		runSpd = math.clamp(hSpeed / 15.5, 0.85, 1.35)
		mode = if runT >= 0.45 then "Run" else "Walk"
	elseif hSpeed >= 0.65 then
		walkW = math.clamp((hSpeed - 0.5) / 2.0, 0.2, 1)
		idleW, runW = 1 - walkW, 0
		mode = "Walk"
	end

	rec.IdleW = select(1, applyTrack(rec.IdleTrack, idleW, 1, rec.IdleW, 1, 0.2))
	rec.WalkW, rec.WalkSpd = applyTrack(rec.WalkTrack, walkW, walkSpd, rec.WalkW, rec.WalkSpd, 0.2)
	rec.RunW, rec.RunSpd = applyTrack(rec.RunTrack, runW, runSpd, rec.RunW, rec.RunSpd, 0.2)

	if mode ~= rec.LastMode then
		rec.LastMode = mode
		model:SetAttribute("AnimState", mode)
	end
end

function NpcAnimator.Detach(model: Model)
	local rec = records[model]
	if not rec then return end
	records[model] = nil
	if rec.IdleTrack and rec.IdleTrack.IsPlaying then rec.IdleTrack:Stop(0.1) end
	if rec.WalkTrack and rec.WalkTrack.IsPlaying then rec.WalkTrack:Stop(0.1) end
	if rec.RunTrack and rec.RunTrack.IsPlaying then rec.RunTrack:Stop(0.1) end
end

return NpcAnimator
