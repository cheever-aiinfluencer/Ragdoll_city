--!strict
-- Reusable AAA Anime Combat VFX Primitives:
-- Ground craters (upturned asphalt rocks + glowing fissures + flying rubble + rolling dust),
-- Curved crescent slash arcs (layered dual Beams), radial hit-sparks, helical wind ribbons & zigzag lightning.
-- 100% Debris-cleaned, CastShadow = false, strictly respects ReducedMotion.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimeVfxPrimitives = {}
local INK_BLACK = Color3.fromRGB(10, 12, 18)

-- Builds a 3-layer cel-shaded anime ribbon: bold black ink outline (back), vivid neon fill (mid), crisp white core (front).
function AnimeVfxPrimitives.AddOutlinedBeam(
	parent: Instance, a0: Attachment, a1: Attachment, c1: Color3, c2: Color3,
	w0: number, w1: number, curve0: number, curve1: number, segs: number, faceCam: boolean,
	name: string?, tracked: { Instance }?, dur: number?
): Beam
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.14, 0.04),
		NumberSequenceKeypoint.new(0.86, 0.04), NumberSequenceKeypoint.new(1, 1),
	})
	local function mk(n: string, col: ColorSequence, bw0: number, bw1: number, zOff: number, emit: number, trans: NumberSequence): Beam
		local b = Instance.new("Beam")
		b.Name, b.Attachment0, b.Attachment1 = n, a0, a1
		b.Color, b.Width0, b.Width1 = col, bw0, bw1
		b.CurveSize0, b.CurveSize1, b.Segments = curve0, curve1, segs
		b.FaceCamera, b.ZOffset, b.LightEmission, b.LightInfluence = faceCam, zOff, emit, 0
		b.Transparency, b.Parent = trans, parent
		if tracked then table.insert(tracked, b) end
		if dur then Debris:AddItem(b, dur) end
		return b
	end
	local pad0, pad1 = math.max(0.26, w0 * 0.42), math.max(0.32, w1 * 0.40)
	mk((name or "AnimeRibbon") .. "_Ink", ColorSequence.new(INK_BLACK), w0 + pad0, w1 + pad1, -0.18, 0, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.14, 0.02),
		NumberSequenceKeypoint.new(0.86, 0.02), NumberSequenceKeypoint.new(1, 1),
	}))
	local fill = mk(name or "AnimeRibbon", ColorSequence.new(c1, c2), w0, w1, 0, 0.78, fade)
	mk((name or "AnimeRibbon") .. "_Core", ColorSequence.new(Color3.new(1, 1, 1)), w0 * 0.30, w1 * 0.26, 0.08, 1, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.12),
		NumberSequenceKeypoint.new(0.8, 0.12), NumberSequenceKeypoint.new(1, 1),
	}))
	return fill
end

local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Include

local function makePart(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, mat: Enum.Material, col: Color3, trans: number): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.CFrame = name, shape, size, cf
	p.Material, p.Color, p.Transparency = mat, col, trans
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = Workspace
	return p
end

local function addFlashLight(parent: BasePart, col: Color3, brightness: number, range: number, dur: number)
	local lt = Instance.new("PointLight")
	lt.Color, lt.Brightness, lt.Range, lt.Shadows, lt.Parent = col, brightness, range, false, parent
	TweenService:Create(lt, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	Debris:AddItem(lt, dur + 0.05)
end

-- Raycasts downward to snap ground effects flush to the actual street/sidewalk/floor surface.
function AnimeVfxPrimitives.SnapToGround(pos: Vector3): (Vector3, Color3, Enum.Material)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = {}
	local dFolder = Workspace:FindFirstChild("Dummies")
	if dFolder then table.insert(excl, dFolder) end
	rp.FilterDescendantsInstances = excl
	local hit = Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -18, 0), rp)
	if hit and hit.Instance:IsA("BasePart") then
		return hit.Position + Vector3.new(0, 0.08, 0), hit.Instance.Color, hit.Instance.Material
	end
	return pos - Vector3.new(0, 2.4, 0), Color3.fromRGB(58, 62, 70), Enum.Material.Concrete
end

-- Layered impact crater: scorched disc, glowing fissure ring, upturned angled crater rocks, flying rubble & low rolling dust.
function AnimeVfxPrimitives.SpawnGroundCrater(pos: Vector3, radius: number, glowCol: Color3, accentCol: Color3, rockCount: number, reduced: boolean)
	local gPos, surfCol, surfMat = AnimeVfxPrimitives.SnapToGround(pos)
	local rockMat = if surfMat == Enum.Material.Grass then Enum.Material.Slate else Enum.Material.Concrete
	local darkCol = surfCol:Lerp(Color3.fromRGB(22, 24, 28), 0.45)

	-- Inner glowing energy fissure disc + dark crater shadow ring
	local scorch = makePart("CraterScorch", Enum.PartType.Cylinder, Vector3.new(0.14, radius * 0.9, radius * 0.9), CFrame.new(gPos) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.SmoothPlastic, Color3.fromRGB(18, 20, 24), 0.25)
	TweenService:Create(scorch, TweenInfo.new(2.0, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	Debris:AddItem(scorch, 2.1)

	local fissure = makePart("CraterFissure", Enum.PartType.Cylinder, Vector3.new(0.18, 2, 2), CFrame.new(gPos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Neon, glowCol, 0.08)
	addFlashLight(fissure, glowCol, 4.5, radius * 2.2, 0.35)
	TweenService:Create(fissure, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.12, radius * 1.45, radius * 1.45), Transparency = 1 }):Play()
	Debris:AddItem(fissure, 0.5)

	-- Rolling low ground dust cloud (lingers longer than fast energy flash for mass/weight)
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(accentCol:Lerp(Color3.fromRGB(220, 215, 205), 0.72), Color3.fromRGB(90, 92, 98))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.5, 3.6), NumberSequenceKeypoint.new(1, 5.2) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime, dust.Speed, dust.Drag, dust.Rate = NumberRange.new(0.55, 1.05), NumberRange.new(10, 24), 4.2, 0
	dust.SpreadAngle, dust.RotSpeed, dust.Parent = Vector2.new(82, 82), NumberRange.new(-120, 120), scorch
	dust:Emit(if reduced then 6 else 18)

	if reduced then return end
	local count = math.clamp(rockCount, 5, 12)
	local ringR = math.clamp(radius * 0.48, 3.2, 10.5)
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.25
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local sz = Vector3.new(1.2 + math.random() * 1.3, 0.7 + math.random() * 0.9, 1.4 + math.random() * 1.4)
		local rPos = gPos + dir * (ringR + (math.random() - 0.5) * 1.2)
		local finalCF = CFrame.lookAt(rPos + Vector3.new(0, sz.Y * 0.28, 0), gPos + Vector3.new(0, 2.2, 0)) * CFrame.Angles(math.rad(-26 - math.random() * 18), 0, math.rad((math.random() - 0.5) * 16))
		local startCF = finalCF * CFrame.new(0, -1.3, 0)
		local rock = makePart("CraterRock", Enum.PartType.Block, sz, startCF, rockMat, darkCol, 0)
		TweenService:Create(rock, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = finalCF }):Play()
		task.delay(1.35 + math.random() * 0.4, function()
			if rock.Parent then
				TweenService:Create(rock, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = startCF, Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(rock, 2.25)
	end

	-- 6 spinning flying rubble chunks arcing outward
	for _ = 1, 6 do
		local chunk = makePart("FlyRubble", Enum.PartType.Block, Vector3.new(0.55, 0.45, 0.65) * (0.7 + math.random() * 0.7), CFrame.new(gPos + Vector3.new(0, 0.6, 0)), rockMat, darkCol, 0)
		chunk.Anchored, chunk.CanCollide = false, true
		chunk.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 34, 18 + math.random() * 20, (math.random() - 0.5) * 34)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
		Debris:AddItem(chunk, 1.4)
	end
end

-- True curved glowing anime Crescent Slash Arc built from dual layered curved Beams sweeping across 130 degrees.
function AnimeVfxPrimitives.SpawnCrescentSlash(cf: CFrame, radius: number, c1: Color3, c2: Color3, dur: number, reduced: boolean)
	local hub = makePart("CrescentHub", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), cf, Enum.Material.Neon, c1, 1)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(-radius * 0.72, 0, -radius * 0.35), Vector3.new(radius * 0.72, 0, -radius * 0.35)
	a0.Parent, a1.Parent = hub, hub

	AnimeVfxPrimitives.AddOutlinedBeam(hub, a0, a1, c1, c2, 1.35, 1.35, -radius * 0.92, -radius * 0.92, 18, false, "CrescentSlash", nil, nil)
	if not reduced then
		addFlashLight(hub, c1, 3.2, radius * 2.4, dur)
	end

	local startCF = cf * CFrame.Angles(0, math.rad(-52), 0)
	local endCF = cf * CFrame.Angles(0, math.rad(68), 0) * CFrame.new(0, 0, -radius * 0.35)
	hub.CFrame = startCF
	TweenService:Create(hub, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = endCF }):Play()
	Debris:AddItem(hub, dur + 0.06)
end

-- Sharp radial anime hit-spark needles + core star flash.
function AnimeVfxPrimitives.SpawnRadialSparks(pos: Vector3, c1: Color3, c2: Color3, count: number, spread: number, reduced: boolean)
	local core = makePart("ImpactStar", Enum.PartType.Ball, Vector3.new(1.1, 1.1, 1.1), CFrame.new(pos), Enum.Material.Neon, Color3.new(1, 1, 1), 0.05)
	addFlashLight(core, c1, 4.0, spread * 1.8, 0.22)
	TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(spread * 0.55, spread * 0.55, spread * 0.55), Transparency = 1 }):Play()
	Debris:AddItem(core, 0.24)
	if reduced then return end
	local n = math.clamp(count, 4, 12)
	for i = 1, n do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.35) * 0.9, math.random() - 0.5).Unit
		local needle = makePart("ImpactNeedle", Enum.PartType.Block, Vector3.new(0.14, 0.14, 1.6), CFrame.lookAt(pos + dir * 0.6, pos + dir * 3), Enum.Material.Neon, if i % 2 == 0 then c1 else c2, 0.05)
		TweenService:Create(needle, TweenInfo.new(0.24 + math.random() * 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(pos + dir * (spread * (0.65 + math.random() * 0.5)), pos + dir * (spread * 1.8)),
			Size = Vector3.new(0.04, 0.04, 3.8),
			Transparency = 1,
		}):Play()
		Debris:AddItem(needle, 0.38)
	end
end

-- Helical multi-ribbon anime cyclone (curved vertical/orbital Beams wrapping an anchor + orbiting rubble).
function AnimeVfxPrimitives.SpawnSpiralRibbons(anchor: BasePart, height: number, radius: number, c1: Color3, c2: Color3, dur: number, reduced: boolean)
	if reduced then return end
	local ribbons = 4
	local attachPairs: { { a0: Attachment, a1: Attachment, phase: number, y0: number, y1: number, rMul: number } } = {}
	for i = 1, ribbons do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = anchor, anchor
		local cA, cB = if i % 2 == 0 then c1 else c2, if i % 2 == 0 then c2 else c1
		AnimeVfxPrimitives.AddOutlinedBeam(anchor, a0, a1, cA, cB, 0.68, 1.28, radius * 0.55, -radius * 0.55, 16, true, "SpiralRibbon", nil, dur + 0.08)
		Debris:AddItem(a0, dur + 0.1); Debris:AddItem(a1, dur + 0.1)
		table.insert(attachPairs, { a0 = a0, a1 = a1, phase = (i / ribbons) * math.pi * 2, y0 = -1.6 + (i - 1) * 1.1, y1 = height * (0.55 + i * 0.14), rMul = 0.55 + i * 0.16 })
	end
	addFlashLight(anchor, c1, 4.2, radius * 2.2, dur)

	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local alpha = math.clamp(elapsed / dur, 0, 1)
		if alpha >= 1 or not anchor.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		for _, item in attachPairs do
			local ang0 = elapsed * 10.5 + item.phase
			local ang1 = ang0 + 2.1
			local r0 = radius * item.rMul * (0.5 + alpha * 0.65)
			local r1 = r0 * 1.45
			item.a0.Position = Vector3.new(math.cos(ang0) * r0, item.y0, math.sin(ang0) * r0)
			item.a1.Position = Vector3.new(math.cos(ang1) * r1, item.y1 + alpha * 2.5, math.sin(ang1) * r1)
		end
	end)
end

-- Jagged crackling anime lightning arc between two world points (hands -> ragdoll, uppercut surge, KO shock).
function AnimeVfxPrimitives.SpawnLightningArc(p0: Vector3, p1: Vector3, col: Color3, dur: number, jitter: number?)
	local segs = 5
	local jit = jitter or 1.4
	local pts: { Vector3 } = { p0 }
	for i = 1, segs - 1 do
		local t = i / segs
		local base = p0:Lerp(p1, t)
		pts[i + 1] = base + Vector3.new((math.random() - 0.5) * jit * 2, (math.random() - 0.5) * jit * 1.6, (math.random() - 0.5) * jit * 2)
	end
	pts[segs + 1] = p1
	for i = 1, segs do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		if len < 0.05 then continue end
		local bolt = makePart("LightningSeg", Enum.PartType.Block, Vector3.new(0.16, 0.16, len), CFrame.lookAt((a + b) * 0.5, b), Enum.Material.Neon, col:Lerp(Color3.new(1, 1, 1), 0.35), 0.04)
		TweenService:Create(bolt, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.03, 0.03, len), Transparency = 1 }):Play()
		Debris:AddItem(bolt, dur + 0.05)
	end
end

return AnimeVfxPrimitives
