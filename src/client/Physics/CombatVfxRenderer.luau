--!strict
-- Preset-driven Anime & FF Combat VFX Renderer + Mocap Animation Hook (100% Debris-cleaned).
-- Reads interchangeable Vfx blocks (Pillar, Vortex, Shockwave, SlashFlurry, RingBurst + GroundRipple + ImpactFlash).

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)
local View = require(script.Parent.PresentationView)
local Mix = require(script.Parent.Parent.Audio.AudioMixController)

local CombatVfxRenderer = {}

local function playSfx(parent: BasePart, file: string, vol: number, pitch: number, dur: number)
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.SoundGroup = "CombatSfx", "rbxasset://sounds/" .. file, Mix.groups.Impact
	s.Volume, s.PlaybackSpeed, s.RollOffMinDistance, s.RollOffMaxDistance = vol, pitch, 10, 75
	s.Parent = parent; s:Play(); Debris:AddItem(s, dur)
end

local function makeFx(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, col: Color3, trans: number): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.CFrame = name, shape, size, cf
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, col, trans
	p.Parent = Workspace
	return p
end

local function tweenFade(p: Part, dur: number, goalSize: Vector3, goalCF: CFrame?)
	local props: { [string]: any } = { Size = goalSize, Transparency = 1 }
	if goalCF then props.CFrame = goalCF end
	TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
	Debris:AddItem(p, dur + 0.08)
end

local function spawnRing(pos: Vector3, r0: number, r1: number, col: Color3, dur: number, thick: number?)
	local th = thick or 0.35
	local cf = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	local p = makeFx("CombatRing", Enum.PartType.Cylinder, Vector3.new(th, r0, r0), cf, col, 0.12)
	tweenFade(p, dur, Vector3.new(th * 0.4, r1, r1))
	return p
end

-- Anime 3-frame impact flash (1 dark dim beat + 2 crisp flash beats), skipped in ReducedMotion.
local function playImpactFlash(col: Color3, reduced: boolean)
	if reduced then return end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name, cc.Brightness, cc.Contrast, cc.Parent = "AnimeImpactFlash", -0.22, 0.45, Lighting
	task.delay(0.025, function()
		if cc.Parent then cc.Brightness, cc.Contrast, cc.TintColor = 0.24, 0.2, col:Lerp(Color3.new(1, 1, 1), 0.72) end
	end)
	Debris:AddItem(cc, 0.075)
end

local function playOptionalMocap(actor: Instance?, anim: any)
	if not actor or not actor:IsA("Model") or type(anim) ~= "table" then return end
	local id = anim.AnimationId
	if type(id) ~= "string" or id == "" then return end
	local hum = actor:FindFirstChildOfClass("Humanoid")
	local animator = if hum then hum:FindFirstChildOfClass("Animator") else nil
	if not animator then return end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, track = pcall(function() return animator:LoadAnimation(a) end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action3
		track:Play(0.08, 1, if type(anim.Speed) == "number" then anim.Speed else 1)
	end
	a:Destroy()
end

local function spawnVortex(origin: Vector3, actor: Instance?, radius: number, c1: Color3, c2: Color3, reduced: boolean)
	local anchor = makeFx("VortexCore", Enum.PartType.Ball, Vector3.new(2, 2, 2), CFrame.new(origin), c1, 1)
	playSfx(anchor, "action_falling.ogg", 0.36, 1.48, 1.5); Debris:AddItem(anchor, 1.7)
	if reduced then spawnRing(origin + Vector3.new(0, 1.2, 0), 3, radius * 1.4, c1, 0.55, 0.5); return end
	local rings: { { p: Part, yOff: number, baseR: number, speed: number } } = {}
	local cols = { c1, c2, c1:Lerp(Color3.new(1, 1, 1), 0.55), c1:Lerp(c2, 0.35) }
	for i = 1, 4 do
		local yOff, baseR = (i - 1) * 2.1 - 0.5, 4.5 + i * 2.6
		local band = makeFx("VortexBand" .. i, Enum.PartType.Cylinder, Vector3.new(0.42, baseR, baseR), CFrame.new(origin + Vector3.new(0, yOff, 0)) * CFrame.Angles(0, 0, math.rad(90)), cols[i], 0.28)
		table.insert(rings, { p = band, yOff = yOff, baseR = baseR, speed = (if i % 2 == 0 then 1 else -1) * (6 + i * 2.2) })
		Debris:AddItem(band, 1.55)
	end
	local swirl = Instance.new("ParticleEmitter")
	swirl.Color, swirl.Size = ColorSequence.new(c1, c2), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	swirl.Lifetime, swirl.Speed, swirl.Rate = NumberRange.new(0.45, 0.8), NumberRange.new(12, 26), 65
	swirl.SpreadAngle, swirl.RotSpeed, swirl.LightEmission, swirl.Acceleration, swirl.Parent = Vector2.new(180, 30), NumberRange.new(-360, 360), 1, Vector3.new(0, 16, 0), anchor

	local t0, dur = os.clock(), 1.32
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local alpha = math.clamp(elapsed / dur, 0, 1)
		local root = if actor and actor:IsA("Model") then actor:FindFirstChild("HumanoidRootPart") else nil
		local center = if root and root:IsA("BasePart") then root.Position else origin
		anchor.CFrame = CFrame.new(center)
		for idx, item in rings do
			if item.p.Parent then
				local wobble, r = math.sin(elapsed * 9 + idx) * 0.22, item.baseR * (0.75 + alpha * 0.95)
				item.p.Size = Vector3.new(0.38, r, r)
				item.p.CFrame = CFrame.new(center + Vector3.new(0, item.yOff + alpha * 1.4, 0)) * CFrame.Angles(wobble, elapsed * item.speed, math.rad(90))
				item.p.Transparency = 0.25 + alpha * 0.65
			end
		end
		if alpha >= 1 then
			if conn then conn:Disconnect(); conn = nil end
			swirl.Enabled = false
			playSfx(anchor, "impact_explosion_03.mp3", 0.45, 1.35, 0.8)
			spawnRing(center + Vector3.new(0, 1, 0), 4, radius * 1.8, c1:Lerp(Color3.new(1, 1, 1), 0.3), 0.42, 0.6)
		end
	end)
end

local function spawnPillar(pos: Vector3, dir: Vector3, c1: Color3, c2: Color3, reduced: boolean)
	local p = makeFx("UppercutPillar", Enum.PartType.Cylinder, Vector3.new(1.5, 3.2, 3.2), CFrame.new(pos + dir * 2.5) * CFrame.Angles(0, 0, math.rad(90)), c1, 0.14)
	playSfx(p, "action_jump.mp3", 0.52, 0.82, 0.8); playSfx(p, "electronicpingshort.wav", 0.24, 1.38, 0.5)
	tweenFade(p, 0.48, Vector3.new(18, 6.2, 6.2), CFrame.new(pos + dir * 3 + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, math.rad(90)))
	if not reduced then
		spawnRing(pos + dir * 2.5 + Vector3.new(0, 1, 0), 2, 14, c2, 0.42, 0.4)
		spawnRing(pos + dir * 2.5 + Vector3.new(0, 5, 0), 1.5, 10, c1:Lerp(Color3.new(1, 1, 1), 0.5), 0.36, 0.3)
	end
end

local function spawnShockwave(pos: Vector3, radius: number, c1: Color3, c2: Color3, flash: boolean, reduced: boolean)
	task.delay(0.24, function()
		if flash then playImpactFlash(c1, reduced) end
		local ground = pos - Vector3.new(0, 2.2, 0)
		local core = spawnRing(ground, 3, radius * 1.9, c1, 0.52, 0.65)
		playSfx(core, "impact_explosion_03.mp3", 0.56, 0.92, 0.9); playSfx(core, "action_jump_land.mp3", 0.55, 0.72, 0.6)
		if not reduced then
			spawnRing(ground + Vector3.new(0, 0.4, 0), 2, radius * 1.35, c2, 0.42, 0.4)
			local burst = Instance.new("ParticleEmitter")
			burst.Color, burst.Size = ColorSequence.new(c2, c1), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
			burst.Lifetime, burst.Speed, burst.Rate = NumberRange.new(0.35, 0.7), NumberRange.new(16, 36), 0
			burst.SpreadAngle, burst.LightEmission, burst.Parent = Vector2.new(180, 50), 1, core
			burst:Emit(24)
		end
	end)
end

local function spawnSlashFlurry(pos: Vector3, dir: Vector3, c1: Color3, c2: Color3, flash: boolean, reduced: boolean)
	local count = if reduced then 2 else 5
	for i = 1, count do
		task.delay((i - 1) * 0.12, function()
			if i == count and flash then playImpactFlash(c2, reduced) end
			local pt = pos + dir * (2.5 + i * 2.0) + Vector3.new(math.sin(i * 2.1) * 1.2, 0.6, math.cos(i * 1.7) * 1.2)
			local col = if i == count then c2 else c1
			local slash = makeFx("PhantomSlash", Enum.PartType.Block, Vector3.new(0.28, 0.45, 5.2), CFrame.lookAt(pt, pt + dir) * CFrame.Angles(0, 0, math.rad(i * 42)), col, 0.1)
			playSfx(slash, if i == count then "impact_explosion_03.mp3" else "action_jump.mp3", if i == count then 0.48 else 0.3, 1.25 + i * 0.1, 0.5)
			tweenFade(slash, 0.28, Vector3.new(0.1, if i == count then 3.2 else 1.8, if i == count then 11 else 8))
		end)
	end
end

function CombatVfxRenderer.HandleEvent(kind: string, pos: Vector3, dir: Vector3, extra: any)
	local reduced = not View.allowMotion(true)
	local tbl = if type(extra) == "table" then extra else {}
	if kind == "FighterWindup" then
		tweenFade(makeFx("WindupGlint", Enum.PartType.Ball, Vector3.new(0.7, 0.7, 0.7), CFrame.new(pos), Color3.fromRGB(255, 92, 68), 0.15), 0.3, Vector3.new(2.2, 2.2, 2.2))
	elseif kind == "FighterParry" then
		local r = spawnRing(pos, 1.2, 9.5, Color3.fromRGB(255, 224, 88), 0.34, 0.42)
		playSfx(r, "electronicpingshort.wav", 0.48, 1.65, 0.5); playSfx(r, "button.wav", 0.52, 1.4, 0.25)
	elseif kind == "FighterBlock" then
		local r = spawnRing(pos, 1.0, 5.2, Color3.fromRGB(88, 220, 255), 0.24, 0.28)
		playSfx(r, "action_jump_land.mp3", 0.38, 1.35, 0.3)
	elseif kind == "FighterStomp" then
		local r = spawnRing(pos - Vector3.new(0, 0.35, 0), 1.4, 7.2, Color3.fromRGB(255, 194, 92), 0.30, 0.32)
		playSfx(r, "action_jump_land.mp3", 0.56, 0.78, 0.45)
	elseif kind == "FighterDodge" then
		local ghost = makeFx("DodgeBlur", Enum.PartType.Ball, Vector3.new(2.4, 3.6, 2.4), CFrame.new(pos), Color3.fromRGB(96, 228, 255), 0.42)
		playSfx(ghost, "action_jump.mp3", 0.32, 1.62, 0.4)
		tweenFade(ghost, 0.26, Vector3.new(1.2, 4.4, 1.2), CFrame.new(pos + dir * 2.5))
	elseif kind == "FighterSpecial" then
		local spec = if type(tbl.MoveId) == "string" then FighterMoves.Catalog[tbl.MoveId] else nil
		local vfx = tbl.Vfx or (if spec then spec.Vfx else nil)
		local radius = if type(tbl.Radius) == "number" then tbl.Radius else (if spec then spec.Range else 16)
		playOptionalMocap(tbl.Actor, tbl.Animation or (if spec then spec.Animation else nil))
		if not vfx then return end
		local c1, c2 = vfx.PrimaryColor or Color3.fromRGB(82, 232, 255), vfx.SecondaryColor or Color3.fromRGB(168, 128, 255)
		if vfx.GroundRipple and not reduced then
			spawnRing(pos - Vector3.new(0, 2.3, 0), 2.0, radius * 1.2, c2, 0.45, 0.22)
		end
		if vfx.Preset == "Vortex" then spawnVortex(pos, tbl.Actor, radius, c1, c2, reduced)
		elseif vfx.Preset == "Pillar" then spawnPillar(pos, dir, c1, c2, reduced)
		elseif vfx.Preset == "Shockwave" then spawnShockwave(pos, radius, c1, c2, vfx.ImpactFlash == true, reduced)
		elseif vfx.Preset == "SlashFlurry" then spawnSlashFlurry(pos, dir, c1, c2, vfx.ImpactFlash == true, reduced)
		elseif vfx.Preset == "RingBurst" then
			if vfx.ImpactFlash then playImpactFlash(c1, reduced) end
			local r = spawnRing(pos, 2.2, radius * 1.6, c1, 0.44, 0.5)
			playSfx(r, "impact_explosion_03.mp3", 0.5, 1.15, 0.8)
		end
	end
end

return CombatVfxRenderer
