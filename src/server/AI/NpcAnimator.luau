--!strict
-- Lightweight server-side R15 Animator controller for NPCs (official Idle/Walk/Run blended by velocity).

export type AnimRecord = {
	Humanoid: Humanoid,
	Root: BasePart,
	Animator: Animator,
	IdleTrack: AnimationTrack?,
	WalkTrack: AnimationTrack?,
	RunTrack: AnimationTrack?,
	Paused: boolean,
	LastMode: string,
}

local IDLE_ANIM_ID = "rbxassetid://507766388"
local WALK_ANIM_ID = "rbxassetid://507777826"
local RUN_ANIM_ID = "rbxassetid://507767714"

local idleAnim = Instance.new("Animation")
idleAnim.Name, idleAnim.AnimationId = "R15Idle", IDLE_ANIM_ID

local walkAnim = Instance.new("Animation")
walkAnim.Name, walkAnim.AnimationId = "R15Walk", WALK_ANIM_ID

local runAnim = Instance.new("Animation")
runAnim.Name, runAnim.AnimationId = "R15Run", RUN_ANIM_ID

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

local function applyTrack(track: AnimationTrack?, weight: number, speed: number, fadeTime: number)
	if not track then return end
	if weight <= 0.02 then
		if track.IsPlaying then
			track:Stop(fadeTime)
		end
	else
		if not track.IsPlaying then
			track:Play(fadeTime, weight, speed)
		else
			track:AdjustWeight(weight, fadeTime)
			track:AdjustSpeed(speed)
		end
	end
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

	local idleTrack = loadTrack(animator, idleAnim, Enum.AnimationPriority.Idle)
	local walkTrack = loadTrack(animator, walkAnim, Enum.AnimationPriority.Movement)
	local runTrack = loadTrack(animator, runAnim, Enum.AnimationPriority.Movement)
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

	applyTrack(rec.IdleTrack, idleW, 1, 0.2)
	applyTrack(rec.WalkTrack, walkW, walkSpd, 0.2)
	applyTrack(rec.RunTrack, runW, runSpd, 0.2)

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
