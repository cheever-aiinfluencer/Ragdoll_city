--!strict
-- Multi-Colored Live Hand-to-Ragdoll Energy Tethers, Spinning Prism Aura, Lightning Crackles & KO Plasma Trails.
-- 100% Debris/release-cleaned, CastShadow = false, strictly respects ReducedMotion.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local Director = require(script.Parent.CameraDirector)
local Prim = require(script.Parent.AnimeVfxPrimitives)

local PRISM = {
	Color3.fromRGB(56, 238, 255), -- Electric Cyan
	Color3.fromRGB(186, 94, 255), -- Cyber Violet
	Color3.fromRGB(255, 76, 168), -- Neon Magenta
	Color3.fromRGB(255, 214, 62), -- Solar Gold
}

local RagdollJuggleVfx = {}
local activeVisuals: { [Instance]: () -> () } = {}

local function playSfx(parent: BasePart, file: string, vol: number, pitch: number, dur: number)
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.SoundGroup = "JuggleSfx", "rbxasset://sounds/" .. file, Mix.groups.Impact
	s.Volume, s.PlaybackSpeed, s.RollOffMinDistance, s.RollOffMaxDistance = vol, pitch, 12, 85
	s.Parent = parent; s:Play(); Debris:AddItem(s, dur)
end

local function spawnRing(pos: Vector3, r0: number, r1: number, col: Color3, dur: number, thick: number?): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Material, p.Color, p.Transparency = "JuggleRing", Enum.PartType.Cylinder, Enum.Material.Neon, col, 0.1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local th = thick or 0.34
	p.Size, p.CFrame, p.Parent = Vector3.new(th, r0, r0), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Workspace
	TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(th * 0.35, r1, r1), Transparency = 1 }):Play()
	Debris:AddItem(p, dur + 0.08)
	return p
end

local function attachLimbTrail(part: BasePart, c1: Color3, c2: Color3, dur: number, halfH: number)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position, a0.Parent, a1.Parent = Vector3.new(0, halfH, 0), Vector3.new(0, -halfH, 0), part, part
	local tr = Instance.new("Trail")
	tr.Name, tr.Attachment0, tr.Attachment1 = "RagdollJuggleTrail", a0, a1
	tr.Lifetime, tr.LightEmission, tr.FaceCamera = 0.45, 1, true
	tr.Color = ColorSequence.new(c1, c2)
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.04), NumberSequenceKeypoint.new(1, 1) })
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.15), NumberSequenceKeypoint.new(1, 0.1) })
	tr.Parent = part
	Debris:AddItem(tr, dur); Debris:AddItem(a0, dur + 0.05); Debris:AddItem(a1, dur + 0.05)
end

local function attachMultiColorTrails(target: Instance?, dur: number)
	if not target or not target:IsA("Model") then return end
	local pairsList = {
		{ target:FindFirstChild("UpperTorso") or target:FindFirstChild("Torso"), PRISM[1], PRISM[2], 0.9 },
		{ target:FindFirstChild("RightHand") or target:FindFirstChild("Right Arm"), PRISM[3], PRISM[4], 0.38 },
		{ target:FindFirstChild("LeftFoot") or target:FindFirstChild("Left Leg"), PRISM[4], PRISM[1], 0.38 },
	}
	for _, item in pairsList do
		local pt = item[1]
		if pt and pt:IsA("BasePart") then attachLimbTrail(pt, item[2] :: Color3, item[3] :: Color3, dur, item[4] :: number) end
	end
end

function RagdollJuggleVfx.ClearTether(actor: Instance?)
	if actor and activeVisuals[actor] then
		local cleanup = activeVisuals[actor]
		activeVisuals[actor] = nil
		cleanup()
	end
end

-- Continuous live multi-colored 4-ribbon Hand Tether + swirling prism aura wrapped around the spinning ragdoll!
local function startLivePrismTether(actor: Model, target: Model, dur: number, reduced: boolean)
	RagdollJuggleVfx.ClearTether(actor)
	local rHand = actor:FindFirstChild("RightHand") or actor:FindFirstChild("Right Arm") or actor:FindFirstChild("HumanoidRootPart")
	local lHand = actor:FindFirstChild("LeftHand") or actor:FindFirstChild("Left Arm") or rHand
	local tTorso = target:FindFirstChild("UpperTorso") or target:FindFirstChild("Torso") or target.PrimaryPart
	if not (rHand and rHand:IsA("BasePart") and lHand and lHand:IsA("BasePart") and tTorso and tTorso:IsA("BasePart")) then return end

	local owned: { Instance } = {}
	local function track<T>(inst: T & Instance): T
		table.insert(owned, inst); return inst
	end

	-- 4 bold vibrant multi-colored curved energy tether Beams (Cyan, Violet, Magenta, Gold) from hands -> torso/head/foot/hand!
	local anchors = {
		{ rHand, tTorso, PRISM[1], PRISM[2], 3.0, 0.72 },
		{ lHand, target:FindFirstChild("Head") or tTorso, PRISM[3], PRISM[4], -2.8, 0.56 },
		{ rHand, target:FindFirstChild("LeftFoot") or target:FindFirstChild("Left Leg") or tTorso, PRISM[2], PRISM[3], 3.8, 0.52 },
		{ lHand, target:FindFirstChild("RightHand") or target:FindFirstChild("Right Arm") or tTorso, PRISM[4], PRISM[1], -3.4, 0.52 },
	}
	local beamPairs: { { a: BasePart, b: BasePart, col: Color3 } } = {}
	for i, spec in anchors do
		if reduced and i > 2 then break end
		local fromP, toP = spec[1], spec[2]
		if fromP and fromP:IsA("BasePart") and toP and toP:IsA("BasePart") then
			local a0, a1 = track(Instance.new("Attachment")), track(Instance.new("Attachment"))
			a0.Parent, a1.Parent = fromP, toP
			local b = track(Instance.new("Beam"))
			b.Name, b.Attachment0, b.Attachment1 = "HandTetherBeam", a0, a1
			b.Color = ColorSequence.new(spec[3] :: Color3, spec[4] :: Color3)
			b.Width0, b.Width1, b.LightEmission, b.FaceCamera = (spec[6] :: number) * 0.65, spec[6] :: number, 1, true
			b.CurveSize0, b.CurveSize1, b.Segments = spec[5] :: number, -(spec[5] :: number) * 0.7, 18
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(0.85, 0.08), NumberSequenceKeypoint.new(1, 0.35) })
			b.Parent = fromP
			table.insert(beamPairs, { a = fromP, b = toP, col = spec[3] :: Color3 })
		end
	end

	-- Glowing prism energy orbs welded around your hands while controlling the spinning ragdoll
	local function addHandOrb(hand: BasePart, col: Color3): Part
		local orb = track(Instance.new("Part"))
		orb.Name, orb.Shape, orb.Material, orb.Color, orb.Transparency = "PrismHandOrb", Enum.PartType.Ball, Enum.Material.Neon, col, 0.18
		orb.Size, orb.Anchored, orb.CanCollide, orb.CanTouch, orb.CanQuery, orb.CastShadow = Vector3.new(1.15, 1.15, 1.15), true, false, false, false, false
		orb.CFrame, orb.Parent = hand.CFrame, Workspace
		return orb
	end
	local orbR = addHandOrb(rHand, PRISM[1])
	local orbL = addHandOrb(lHand, PRISM[3])

	-- Two perpendicular glowing prism aura rings orbiting right around the spinning ragdoll body!
	local ringA = track(Instance.new("Part"))
	ringA.Name, ringA.Shape, ringA.Material, ringA.Color, ringA.Transparency = "PrismOrbitRingA", Enum.PartType.Cylinder, Enum.Material.Neon, PRISM[1], 0.32
	ringA.Anchored, ringA.CanCollide, ringA.CanTouch, ringA.CanQuery, ringA.CastShadow = true, false, false, false, false
	ringA.Size, ringA.Parent = Vector3.new(0.22, 6.2, 6.2), Workspace
	local ringB = track(Instance.new("Part"))
	ringB.Name, ringB.Shape, ringB.Material, ringB.Color, ringB.Transparency = "PrismOrbitRingB", Enum.PartType.Cylinder, Enum.Material.Neon, PRISM[3], 0.36
	ringB.Anchored, ringB.CanCollide, ringB.CanTouch, ringB.CanQuery, ringB.CastShadow = true, false, false, false, false
	ringB.Size, ringB.Parent = Vector3.new(0.20, 5.4, 5.4), Workspace

	-- Vibrant pulsing color Highlight + orbiting prism sparks + dynamic PointLight wrapped around the spinning ragdoll!
	local hl = track(Instance.new("Highlight"))
	hl.Name, hl.FillColor, hl.OutlineColor = "TetherPrismGlow", PRISM[1], PRISM[3]
	hl.FillTransparency, hl.OutlineTransparency, hl.Parent = 0.78, 0.05, target
	local lt = track(Instance.new("PointLight"))
	lt.Color, lt.Brightness, lt.Range, lt.Shadows, lt.Parent = PRISM[1], 3.4, 16, false, tTorso
	local sparks = track(Instance.new("ParticleEmitter"))
	sparks.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PRISM[1]), ColorSequenceKeypoint.new(0.35, PRISM[2]), ColorSequenceKeypoint.new(0.7, PRISM[3]), ColorSequenceKeypoint.new(1, PRISM[4]) })
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime, sparks.Speed, sparks.Rate = NumberRange.new(0.28, 0.55), NumberRange.new(6, 16), if reduced then 18 else 60
	sparks.SpreadAngle, sparks.RotSpeed, sparks.LightEmission, sparks.Parent = Vector2.new(180, 180), NumberRange.new(-360, 360), 1, tTorso

	if not reduced then
		Prim.SpawnSpiralRibbons(tTorso, 6.5, 4.2, PRISM[1], PRISM[3], dur, false)
	end
	attachMultiColorTrails(target, dur + 0.8)

	local t0, nextBolt = os.clock(), 0
	local conn: RBXScriptConnection? = nil
	local function cleanup()
		if conn then conn:Disconnect(); conn = nil end
		for _, inst in owned do if inst.Parent then inst:Destroy() end end
		table.clear(owned)
	end
	activeVisuals[actor] = cleanup

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		if elapsed >= dur or not actor.Parent or not target.Parent or not tTorso.Parent then
			RagdollJuggleVfx.ClearTether(actor)
			return
		end
		-- Smooth rainbow prism color cycle around the spinning ragdoll
		local idx = (math.floor(elapsed * 4) % #PRISM) + 1
		local nextIdx = (idx % #PRISM) + 1
		local blend = (elapsed * 4) % 1
		local curCol = PRISM[idx]:Lerp(PRISM[nextIdx], blend)
		local altCol = PRISM[nextIdx]:Lerp(PRISM[(nextIdx % #PRISM) + 1], blend)
		hl.OutlineColor, lt.Color = curCol, curCol
		ringA.Color, ringB.Color = curCol, altCol
		orbR.Color, orbL.Color = curCol, altCol
		if rHand.Parent then orbR.CFrame = rHand.CFrame end
		if lHand.Parent then orbL.CFrame = lHand.CFrame end
		ringA.CFrame = CFrame.new(tTorso.Position) * CFrame.Angles(elapsed * 5.2, elapsed * 3.8, math.rad(90))
		ringB.CFrame = CFrame.new(tTorso.Position) * CFrame.Angles(-elapsed * 4.4, elapsed * 6.0, math.rad(35))
		if not reduced and elapsed >= nextBolt then
			nextBolt = elapsed + 0.24
			local pair = beamPairs[(math.floor(elapsed * 5) % math.max(1, #beamPairs)) + 1]
			if pair and pair.a.Parent and pair.b.Parent then
				Prim.SpawnLightningArc(pair.a.Position, pair.b.Position, curCol, 0.16, 1.5)
			end
		end
	end)
end

function RagdollJuggleVfx.PlayHandTether(pos: Vector3, tbl: { [string]: any }, reduced: boolean)
	local mode = tostring(tbl.Mode or "PullToHand")
	local isPull = mode == "PullToHand"
	local c1 = if isPull then PRISM[1] elseif mode == "BounceSlam" then PRISM[4] else PRISM[3]
	local c2 = if isPull then PRISM[2] else PRISM[1]

	local ring = spawnRing(pos, 1.4, if isPull then 10 else 13.5, c1, 0.38, 0.36)
	playSfx(ring, if isPull then "electronicpingshort.wav" else "action_jump.mp3", 0.56, if isPull then 1.55 else 0.78, 0.65)
	Prim.SpawnRadialSparks(pos, c1, c2, 8, 9.5, reduced)
	if not reduced then Director.shake(if isPull then 0.35 else 0.68, 0.25, if isPull then 3.2 else 5.2) end

	local actor, target = tbl.Actor, tbl.Target
	if isPull and actor and actor:IsA("Model") and target and target:IsA("Model") then
		startLivePrismTether(actor, target, tonumber(tbl.Duration) or 3.2, reduced)
		return
	end

	-- Throw-while-spinning / Bounce-Slam release burst with multi-colored trails + final whip flash!
	if actor and actor:IsA("Model") then RagdollJuggleVfx.ClearTether(actor) end
	if not reduced then
		attachMultiColorTrails(target, 1.55)
		if actor and actor:IsA("Model") and target and target:IsA("Model") then
			local rHand = actor:FindFirstChild("RightHand") or actor:FindFirstChild("Right Arm") or actor:FindFirstChild("HumanoidRootPart")
			local tTorso = target:FindFirstChild("UpperTorso") or target:FindFirstChild("Torso") or target.PrimaryPart
			if rHand and rHand:IsA("BasePart") and tTorso and tTorso:IsA("BasePart") then
				Prim.SpawnLightningArc(rHand.Position, tTorso.Position, PRISM[3], 0.25, 1.8)
				Prim.SpawnCrescentSlash(CFrame.lookAt(tTorso.Position, tTorso.Position + (tTorso.Position - rHand.Position).Unit), 7.5, PRISM[3], PRISM[4], 0.32, false)
			end
		end
	end
	if mode == "BounceSlam" then
		task.delay(0.16, function()
			Prim.SpawnGroundCrater(pos, 10, PRISM[4], PRISM[3], 8, reduced)
			if not reduced then Director.shake(0.8, 0.28, 5.5) end
		end)
	end
end

function RagdollJuggleVfx.PlayKoLaunch(pos: Vector3, tbl: { [string]: any }, reduced: boolean)
	local c1, c2 = PRISM[4], PRISM[3]
	local r = spawnRing(pos, 2.0, 17, c1, 0.44, 0.54)
	playSfx(r, "impact_explosion_03.mp3", 0.65, 0.94, 0.95)
	playSfx(r, "electronicpingshort.wav", 0.34, 1.72, 0.45)
	Prim.SpawnRadialSparks(pos, c1, c2, 12, 14, reduced)
	if not reduced then
		spawnRing(pos + Vector3.new(0, 0.5, 0), 1.5, 11.5, c2, 0.34, 0.35)
		attachMultiColorTrails(tbl.Target, 1.85)
		Prim.SpawnLightningArc(pos - Vector3.new(0, 1, 0), pos + Vector3.new(0, 8, 0), c1, 0.22, 1.6)
		Director.shake(0.88, 0.34, 6.2)
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name, cc.Brightness, cc.Contrast, cc.Parent = "KoImpactFlash", -0.22, 0.42, Lighting
		task.delay(0.025, function()
			if cc.Parent then cc.Brightness, cc.Contrast, cc.TintColor = 0.24, 0.2, Color3.fromRGB(255, 244, 212) end
		end)
		Debris:AddItem(cc, 0.075)
	end
end

return RagdollJuggleVfx
