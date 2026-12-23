--!strict
-- AAA Preset-driven Anime Combat VFX Renderer + Mocap Animation Hook (100% Debris-cleaned).
-- Drives helical wind-ribbon cyclones, curved crescent slash arcs, upturned crater rocks, radial sparks & camera punch.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)
local View = require(script.Parent.PresentationView)
local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local Director = require(script.Parent.CameraDirector)
local Prim = require(script.Parent.AnimeVfxPrimitives)
local JuggleVfx = require(script.Parent.RagdollJuggleVfx)

local CombatVfxRenderer = {}

local function isLocalActor(actor: Instance?): boolean
	local lp = Players.LocalPlayer
	return lp ~= nil and lp.Character ~= nil and actor == lp.Character
end

local function isNearCamera(pos: Vector3, maxDist: number): boolean
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude <= maxDist
end

local function playSfx(parent: BasePart, file: string, vol: number, pitch: number, dur: number)
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.SoundGroup = "CombatSfx", "rbxasset://sounds/" .. file, Mix.groups.Impact
	s.Volume, s.PlaybackSpeed, s.RollOffMinDistance, s.RollOffMaxDistance = vol, pitch, 12, 85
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

local function spawnRing(pos: Vector3, r0: number, r1: number, col: Color3, dur: number, thick: number?)
	local th = thick or 0.32
	local p = makeFx("CombatRing", Enum.PartType.Cylinder, Vector3.new(th, r0, r0), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), col, 0.1)
	TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(th * 0.35, r1, r1), Transparency = 1 }):Play()
	Debris:AddItem(p, dur + 0.08)
	return p
end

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
	local a = Instance.new("Animation"); a.AnimationId = id
	local ok, track = pcall(function() return animator:LoadAnimation(a) end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action3
		track:Play(0.08, 1, if type(anim.Speed) == "number" then anim.Speed else 1)
	end
	a:Destroy()
end

local function spawnVortex(origin: Vector3, actor: Instance?, radius: number, c1: Color3, c2: Color3, reduced: boolean)
	local anchor = makeFx("VortexCore", Enum.PartType.Ball, Vector3.new(1.5, 1.5, 1.5), CFrame.new(origin), c1, 1)
	playSfx(anchor, "action_falling.ogg", 0.4, 1.48, 1.5); Debris:AddItem(anchor, 1.8)
	if isNearCamera(origin, 45) then Director.shake(0.32, 0.45, 3.5) end
	if reduced then spawnRing(origin + Vector3.new(0, 1, 0), 3, radius * 1.4, c1, 0.55, 0.45); return end

	-- Helical curved Beam wind ribbons + swirling plasma sparks + low dust vortex
	Prim.SpawnSpiralRibbons(anchor, 11, radius * 0.58, c1, c2, 1.32, false)
	local swirl = Instance.new("ParticleEmitter")
	swirl.Color, swirl.Size = ColorSequence.new(c1, c2), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
	swirl.Lifetime, swirl.Speed, swirl.Rate = NumberRange.new(0.4, 0.75), NumberRange.new(14, 28), 70
	swirl.SpreadAngle, swirl.RotSpeed, swirl.LightEmission, swirl.Acceleration, swirl.Parent = Vector2.new(180, 32), NumberRange.new(-360, 360), 1, Vector3.new(0, 18, 0), anchor

	local t0, dur, nextBolt = os.clock(), 1.32, 0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local root = if actor and actor:IsA("Model") then actor:FindFirstChild("HumanoidRootPart") else nil
		local center = if root and root:IsA("BasePart") then root.Position else origin
		anchor.CFrame = CFrame.new(center)
		if elapsed >= nextBolt and elapsed < dur - 0.15 then
			nextBolt = elapsed + 0.24
			local a = math.random() * math.pi * 2
			Prim.SpawnLightningArc(center + Vector3.new(math.cos(a) * 3, -1.5, math.sin(a) * 3), center + Vector3.new(-math.cos(a) * 6, 6.5, -math.sin(a) * 6), c1, 0.16, 1.3)
		end
		if elapsed >= dur then
			if conn then conn:Disconnect(); conn = nil end
			swirl.Enabled = false
			playSfx(anchor, "impact_explosion_03.mp3", 0.5, 1.3, 0.85)
			Prim.SpawnGroundCrater(center, radius * 0.8, c1, c2, 7, false)
			Prim.SpawnRadialSparks(center + Vector3.new(0, 1.5, 0), c1, c2, 10, 12, false)
			if isNearCamera(center, 55) then Director.shake(0.7, 0.3, 5.5) end
		end
	end)
end

local function spawnPillar(pos: Vector3, dir: Vector3, c1: Color3, c2: Color3, reduced: boolean)
	local origin = pos + dir * 2.5
	local hub = makeFx("UppercutHub", Enum.PartType.Ball, Vector3.new(1, 1, 1), CFrame.new(origin), c1, 1)
	playSfx(hub, "action_jump.mp3", 0.54, 0.82, 0.8); playSfx(hub, "electronicpingshort.wav", 0.28, 1.4, 0.5)
	Debris:AddItem(hub, 0.75)
	if isNearCamera(origin, 45) then Director.shake(0.45, 0.24, 4.5) end
	Prim.SpawnRadialSparks(origin + Vector3.new(0, 1.5, 0), c1, c2, 8, 9, reduced)
	if not reduced then
		Prim.SpawnSpiralRibbons(hub, 13, 4.2, c1, c2, 0.52, false)
		local upCF = CFrame.lookAt(origin + Vector3.new(0, 3.5, 0), origin + dir * 5 + Vector3.new(0, 3.5, 0)) * CFrame.Angles(math.rad(65), 0, math.rad(18))
		Prim.SpawnCrescentSlash(upCF, 7.5, c1, c2, 0.34, false)
		Prim.SpawnLightningArc(origin - Vector3.new(0, 1.5, 0), origin + Vector3.new(0, 10, 0), c1, 0.22, 1.1)
	end
end

local function spawnShockwave(pos: Vector3, radius: number, c1: Color3, c2: Color3, flash: boolean, reduced: boolean)
	task.delay(0.24, function()
		if flash then playImpactFlash(c1, reduced) end
		local core = spawnRing(pos - Vector3.new(0, 2.0, 0), 3, radius * 1.85, c1, 0.48, 0.55)
		playSfx(core, "impact_explosion_03.mp3", 0.72, 0.84, 1.0); playSfx(core, "action_jump_land.mp3", 0.66, 0.65, 0.7)
		Prim.SpawnForceFieldBlowout(pos, radius * 1.15, c1, c2, 0.58, reduced)
		Prim.SpawnGroundCrater(pos, radius, c1, c2, 10, reduced)
		Prim.SpawnRadialSparks(pos - Vector3.new(0, 1.2, 0), c2, c1, 10, 13, reduced)
		if isNearCamera(pos, 110) then Director.shake(2.7, 0.82, 10.5) end
	end)
end

-- Watches Quake-launched ragdolls so when they smash into ground/walls, a ForceField dome blows out + whole camera shakes!
local function watchQuakeRagdollImpacts(tbl: { [string]: any }, reduced: boolean)
	local targets = tbl.Targets
	if type(targets) ~= "table" then return end
	local c1 = tbl.PrimaryColor or Color3.fromRGB(255, 96, 52)
	local c2 = tbl.SecondaryColor or Color3.fromRGB(255, 206, 72)
	local watched = 0
	for _, m in targets :: { any } do
		if watched >= 4 then break end
		if typeof(m) ~= "Instance" or not m:IsA("Model") then continue end
		local torso = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or m.PrimaryPart
		if not (torso and torso:IsA("BasePart")) then continue end
		watched += 1
		local t0 = os.clock()
		local prevVel = torso.AssemblyLinearVelocity
		local conn: RBXScriptConnection? = nil
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - t0
			if elapsed >= 2.4 or not m.Parent or not torso.Parent then
				if conn then conn:Disconnect(); conn = nil end
				return
			end
			local vel = torso.AssemblyLinearVelocity
			local hardWall = elapsed >= 0.16 and prevVel.Magnitude >= 28 and (vel - prevVel).Magnitude >= 24
			local groundHit = elapsed >= 0.22 and vel.Y <= 6 and Prim.IsOnGround(torso)
			prevVel = vel
			if hardWall or groundHit then
				if conn then conn:Disconnect(); conn = nil end
				local hitPos = torso.Position
				Prim.SpawnForceFieldBlowout(hitPos, 13.5, c1, c2, 0.50, reduced)
				Prim.SpawnGroundCrater(hitPos, 7.5, c1, c2, 5, reduced)
				Prim.SpawnRadialSparks(hitPos, c2, c1, 8, 9.5, reduced)
				local sfx = makeFx("QuakeImpactSfx", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(hitPos), c1, 1)
				playSfx(sfx, "impact_explosion_03.mp3", 0.65, 0.92, 0.85)
				Debris:AddItem(sfx, 0.9)
				if isNearCamera(hitPos, 110) then Director.shake(2.2, 0.65, 8.5) end
			end
		end)
	end
end

local function spawnSlashFlurry(pos: Vector3, dir: Vector3, c1: Color3, c2: Color3, flash: boolean, reduced: boolean)
	local count = if reduced then 2 else 5
	for i = 1, count do
		task.delay((i - 1) * 0.11, function()
			local isLast = i == count
			if isLast and flash then playImpactFlash(c2, reduced) end
			local pt = pos + dir * (2.6 + i * 2.1) + Vector3.new(math.sin(i * 2.1) * 0.9, 0.5, math.cos(i * 1.7) * 0.9)
			local tilt = CFrame.lookAt(pt, pt + dir) * CFrame.Angles(math.rad((i - 3) * 14), 0, math.rad(i * 48))
			Prim.SpawnCrescentSlash(tilt, if isLast then 9.5 else 6.4, if isLast then c2 else c1, if isLast then c1 else c2, if isLast then 0.32 else 0.24, reduced)
			local sfxHub = makeFx("FlurrySfx", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pt), c1, 1)
			playSfx(sfxHub, if isLast then "impact_explosion_03.mp3" else "action_jump.mp3", if isLast then 0.52 else 0.34, 1.25 + i * 0.1, 0.5)
			Debris:AddItem(sfxHub, 0.55)
			if isLast then
				Prim.SpawnRadialSparks(pt, c2, c1, 10, 12, reduced)
				if isNearCamera(pt, 50) then Director.shake(0.65, 0.28, 5.0) end
			end
		end)
	end
end

function CombatVfxRenderer.HandleEvent(kind: string, pos: Vector3, dir: Vector3, extra: any)
	local reduced = not View.allowMotion(true)
	local tbl = if type(extra) == "table" then extra else {}
	if kind == "FighterWindup" then
		local glint = makeFx("WindupGlint", Enum.PartType.Ball, Vector3.new(0.75, 0.75, 0.75), CFrame.new(pos), Color3.fromRGB(255, 86, 68), 0.1)
		TweenService:Create(glint, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(2.6, 2.6, 2.6), Transparency = 1 }):Play()
		Debris:AddItem(glint, 0.35)
	elseif kind == "FighterParry" then
		local r = spawnRing(pos, 1.2, 10.5, Color3.fromRGB(255, 224, 88), 0.34, 0.42)
		playSfx(r, "electronicpingshort.wav", 0.52, 1.65, 0.5); playSfx(r, "button.wav", 0.52, 1.4, 0.25)
		Prim.SpawnRadialSparks(pos, Color3.fromRGB(255, 232, 112), Color3.fromRGB(96, 232, 255), 8, 8.5, reduced)
		if isLocalActor(tbl.Actor) then Director.shake(0.45, 0.2, 4.5) end
	elseif kind == "FighterBlock" then
		local r = spawnRing(pos, 1.0, 5.6, Color3.fromRGB(88, 220, 255), 0.24, 0.28)
		playSfx(r, "action_jump_land.mp3", 0.38, 1.35, 0.3)
	elseif kind == "FighterStomp" then
		local r = spawnRing(pos - Vector3.new(0, 0.35, 0), 1.4, 7.6, Color3.fromRGB(255, 194, 92), 0.3, 0.32)
		playSfx(r, "action_jump_land.mp3", 0.58, 0.76, 0.45)
		Prim.SpawnGroundCrater(pos, 6.2, Color3.fromRGB(255, 188, 72), Color3.fromRGB(255, 118, 52), 5, reduced)
		if isNearCamera(pos, 32) then Director.shake(0.38, 0.18, 2.8) end
	elseif kind == "FighterDodge" then
		local ghost = makeFx("DodgeBlur", Enum.PartType.Ball, Vector3.new(2.2, 3.6, 2.2), CFrame.new(pos), Color3.fromRGB(96, 228, 255), 0.42)
		playSfx(ghost, "action_jump.mp3", 0.32, 1.62, 0.4)
		TweenService:Create(ghost, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(1.1, 4.4, 1.1), CFrame = CFrame.new(pos + dir * 2.5), Transparency = 1 }):Play()
		Debris:AddItem(ghost, 0.32)
	elseif kind == "HandTetherControl" then
		JuggleVfx.PlayHandTether(pos, tbl, reduced)
	elseif kind == "HandTetherRelease" then
		JuggleVfx.ClearTether(tbl.Actor)
	elseif kind == "RagdollKoLaunch" then
		JuggleVfx.PlayKoLaunch(pos, tbl, reduced)
	elseif kind == "QuakeRagdollWatch" then
		watchQuakeRagdollImpacts(tbl, reduced)
	elseif kind == "FighterSpecial" then
		local spec = if type(tbl.MoveId) == "string" then FighterMoves.Catalog[tbl.MoveId] else nil
		local vfx = tbl.Vfx or (if spec then spec.Vfx else nil)
		local radius = if type(tbl.Radius) == "number" then tbl.Radius else (if spec then spec.Range else 16)
		playOptionalMocap(tbl.Actor, tbl.Animation or (if spec then spec.Animation else nil))
		if not vfx then return end
		local c1, c2 = vfx.PrimaryColor or Color3.fromRGB(82, 232, 255), vfx.SecondaryColor or Color3.fromRGB(168, 128, 255)
		if vfx.GroundRipple and vfx.Preset ~= "Shockwave" and not reduced then
			spawnRing(pos - Vector3.new(0, 2.3, 0), 2.0, radius * 1.2, c2, 0.44, 0.24)
		end
		if vfx.Preset == "Vortex" then spawnVortex(pos, tbl.Actor, radius, c1, c2, reduced)
		elseif vfx.Preset == "Pillar" then spawnPillar(pos, dir, c1, c2, reduced)
		elseif vfx.Preset == "Shockwave" then spawnShockwave(pos, radius, c1, c2, vfx.ImpactFlash == true, reduced)
		elseif vfx.Preset == "SlashFlurry" then spawnSlashFlurry(pos, dir, c1, c2, vfx.ImpactFlash == true, reduced)
		elseif vfx.Preset == "RingBurst" then
			if vfx.ImpactFlash then playImpactFlash(c1, reduced) end
			Prim.SpawnCrescentSlash(CFrame.lookAt(pos, pos + dir), radius * 0.72, c1, c2, 0.36, reduced)
			Prim.SpawnRadialSparks(pos, c1, c2, 8, radius * 0.7, reduced)
			if vfx.GroundRipple then Prim.SpawnGroundCrater(pos, radius * 0.75, c1, c2, 6, reduced) end
			if isNearCamera(pos, 48) then Director.shake(0.55, 0.25, 4.0) end
		end
	end
end

return CombatVfxRenderer
