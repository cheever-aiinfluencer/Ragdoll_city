--!strict
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Fx = require(script.Parent.CombatFxBudget)
local Prim = require(script.Parent.AnimeVfxPrimitives)
local Director = require(script.Parent.CameraDirector)
local View = require(script.Parent.PresentationView)
local Special = {}
local playSfx, isNearCamera = Fx.sound, Fx.near
local spawnRing = Fx.ring

function Special.playImpactFlash(col: Color3, reduced: boolean)
	if reduced then return end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name, cc.Brightness, cc.Contrast, cc.Parent = "AnimeImpactFlash", -0.22, 0.45, Lighting
	task.delay(0.025, function()
		if cc.Parent then cc.Brightness, cc.Contrast, cc.TintColor = 0.24, 0.2, col:Lerp(Color3.new(1, 1, 1), 0.72) end
	end)
	Debris:AddItem(cc, 0.075)
end

function Special.spawnVortex(origin: Vector3, actor: Instance?, radius: number, c1: Color3, c2: Color3, reduced: boolean)
	if not Fx.space(1) then return end
	local anchor = Fx.part("VortexCore", Enum.PartType.Ball, Vector3.new(1.5, 1.5, 1.5), CFrame.new(origin), Enum.Material.Neon, c1, 1, 1.8)
	playSfx(anchor, "action_falling.ogg", 0.4, 1.48, 1.5)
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
		if not anchor.Parent then if conn then conn:Disconnect() end; return end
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

function Special.spawnPillar(pos: Vector3, dir: Vector3, c1: Color3, c2: Color3, reduced: boolean)
	local origin = pos + dir * 2.5
	if not Fx.space(1) then return end
	local hub = Fx.part("UppercutHub", Enum.PartType.Ball, Vector3.new(1, 1, 1), CFrame.new(origin), Enum.Material.Neon, c1, 1, 0.75)
	playSfx(hub, "action_jump.mp3", 0.54, 0.82, 0.8); playSfx(hub, "electronicpingshort.wav", 0.28, 1.4, 0.5)
	if isNearCamera(origin, 45) then Director.shake(0.45, 0.24, 4.5) end
	Prim.SpawnRadialSparks(origin + Vector3.new(0, 1.5, 0), c1, c2, 8, 9, reduced)
	if not reduced then
		Prim.SpawnSpiralRibbons(hub, 13, 4.2, c1, c2, 0.52, false)
		local upCF = CFrame.lookAt(origin + Vector3.new(0, 3.5, 0), origin + dir * 5 + Vector3.new(0, 3.5, 0)) * CFrame.Angles(math.rad(65), 0, math.rad(18))
		Prim.SpawnCrescentSlash(upCF, 7.5, c1, c2, 0.34, false)
		Prim.SpawnLightningArc(origin - Vector3.new(0, 1.5, 0), origin + Vector3.new(0, 10, 0), c1, 0.22, 1.1)
	end
end

function Special.spawnShockwave(pos: Vector3, radius: number, c1: Color3, c2: Color3, flash: boolean, reduced: boolean)
	task.delay(0.24, function()
		if flash then Special.playImpactFlash(c1, reduced) end
		local core = spawnRing(pos - Vector3.new(0, 2.0, 0), 3, radius * 1.85, c1, 0.48, 0.55)
		playSfx(core, "impact_explosion_03.mp3", 0.72, 0.84, 1.0); playSfx(core, "action_jump_land.mp3", 0.66, 0.65, 0.7)
		Prim.SpawnForceFieldBlowout(pos, radius * 1.15, c1, c2, 0.58, reduced)
		Prim.SpawnGroundCrater(pos, radius, c1, c2, 10, reduced)
		Prim.SpawnRadialSparks(pos - Vector3.new(0, 1.2, 0), c2, c1, 10, 13, reduced)
		if isNearCamera(pos, 110) then Director.shake(2.7, 0.82, 10.5) end
	end)
end

-- Watches Quake-launched ragdolls so when they smash into ground/walls, a ForceField dome blows out + whole camera shakes!
function Special.watchQuakeRagdollImpacts(tbl: { [string]: any }, reduced: boolean)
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
				if not Fx.space(1) then return end
				local sfx = Fx.part("QuakeImpactSfx", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(hitPos), Enum.Material.Neon, c1, 1, 0.9)
				playSfx(sfx, "impact_explosion_03.mp3", 0.65, 0.92, 0.85)
				if isNearCamera(hitPos, 110) then Director.shake(2.2, 0.65, 8.5) end
			end
		end)
	end
end

function Special.spawnSlashFlurry(pos: Vector3, dir: Vector3, c1: Color3, c2: Color3, flash: boolean, reduced: boolean)
	if reduced then
		Prim.contact(pos + dir * 4, c1, c2, 3, 3, false, true)
		return
	end
	local count = 5
	for i = 1, count do
		task.delay((i - 1) * 0.13, function()
			if not View.allowMotion(true) then return end
			local isLast = i == count
			if isLast and flash then Special.playImpactFlash(c2, reduced) end
			local pt = pos + dir * (2.6 + i * 2.1) + Vector3.new(math.sin(i * 2.1) * 0.9, 0.5, math.cos(i * 1.7) * 0.9)
			local tilt = CFrame.lookAt(pt, pt + dir) * CFrame.Angles(math.rad((i - 3) * 14), 0, math.rad(i * 48))
			Prim.SpawnCrescentSlash(tilt, if isLast then 9.5 else 6.4, if isLast then c2 else c1, if isLast then c1 else c2, if isLast then 0.32 else 0.24, reduced)
			if not Fx.space(1) then return end
			local sfxHub = Fx.part("FlurrySfx", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pt), Enum.Material.Neon, c1, 1, 0.55)
			playSfx(sfxHub, if isLast then "impact_explosion_03.mp3" else "action_jump.mp3", if isLast then 0.52 else 0.34, 1.25 + i * 0.1, 0.5)
			if isLast then
				Prim.SpawnRadialSparks(pt, c2, c1, 10, 12, reduced)
				if isNearCamera(pt, 50) then Director.shake(0.65, 0.28, 5.0) end
			end
		end)
	end
end

return Special
