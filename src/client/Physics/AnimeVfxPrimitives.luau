--!strict
-- Reusable AAA Anime Combat VFX Primitives:
-- Ground craters (upturned asphalt rocks + glowing fissures + flying rubble + rolling dust),
-- Curved crescent slash arcs (layered dual Beams), radial hit-sparks, helical wind ribbons & zigzag lightning.
-- 100% Debris-cleaned, CastShadow = false, strictly respects ReducedMotion.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

export type SpiralHandle = {
	Release: () -> (),
	Revive: (newDur: number) -> (),
	Destroy: () -> (),
}

local AnimeVfxPrimitives = {}
local INK_BLACK = Color3.fromRGB(10, 12, 18)
local activeSpirals: { [BasePart]: SpiralHandle } = {}

-- Builds a sleek 3-layer translucent cel-shaded ribbon: crisp black ink outline, airy neon fill, subtle white core.
function AnimeVfxPrimitives.AddOutlinedBeam(
	parent: Instance, a0: Attachment, a1: Attachment, c1: Color3, c2: Color3,
	w0: number, w1: number, curve0: number, curve1: number, segs: number, faceCam: boolean,
	name: string?, tracked: { Instance }?, dur: number?
): Beam
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, 0.26),
		NumberSequenceKeypoint.new(0.84, 0.26), NumberSequenceKeypoint.new(1, 1),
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
	local pad0, pad1 = math.max(0.16, w0 * 0.28), math.max(0.20, w1 * 0.28)
	mk((name or "AnimeRibbon") .. "_Ink", ColorSequence.new(INK_BLACK), w0 + pad0, w1 + pad1, -0.18, 0, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, 0.22),
		NumberSequenceKeypoint.new(0.84, 0.22), NumberSequenceKeypoint.new(1, 1),
	}))
	local fill = mk(name or "AnimeRibbon", ColorSequence.new(c1, c2), w0, w1, 0, 0.72, fade)
	mk((name or "AnimeRibbon") .. "_Core", ColorSequence.new(Color3.new(1, 1, 1)), w0 * 0.26, w1 * 0.22, 0.08, 0.9, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.32),
		NumberSequenceKeypoint.new(0.78, 0.32), NumberSequenceKeypoint.new(1, 1),
	}))
	return fill
end

local function isAnchorOnGround(anchor: BasePart): boolean
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = {}
	local dFolder = Workspace:FindFirstChild("Dummies")
	if dFolder then table.insert(excl, dFolder) end
	if anchor.Parent then table.insert(excl, anchor.Parent) end
	for _, plr in Players:GetPlayers() do
		if plr.Character then table.insert(excl, plr.Character) end
	end
	rp.FilterDescendantsInstances = excl
	local hit = Workspace:Raycast(anchor.Position + Vector3.new(0, 0.6, 0), Vector3.new(0, -3.4, 0), rp)
	return hit ~= nil and (hit.Distance - 0.6) <= 2.6
end
AnimeVfxPrimitives.IsOnGround = isAnchorOnGround

local function makeBeamFade(peak: number, fade: number): NumberSequence
	local mid = math.clamp(peak + (1 - peak) * fade, 0, 1)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, mid),
		NumberSequenceKeypoint.new(0.85, mid), NumberSequenceKeypoint.new(1, 1),
	})
end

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

-- Expanding layered ForceField shock dome blowout for Quake slams & heavy ragdoll impacts.
function AnimeVfxPrimitives.SpawnForceFieldBlowout(pos: Vector3, maxRadius: number, c1: Color3, c2: Color3, dur: number, reduced: boolean)
	local d = math.max(0.22, dur)
	local targetD = math.clamp(maxRadius * 2.1, 12, 48)
	local outer = makePart("QuakeForceField", Enum.PartType.Ball, Vector3.new(2.8, 2.8, 2.8), CFrame.new(pos), Enum.Material.ForceField, c1, 0.06)
	addFlashLight(outer, c1, 5.5, targetD * 1.15, d * 0.75)
	TweenService:Create(outer, TweenInfo.new(d, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetD, targetD, targetD),
		Transparency = 1,
	}):Play()
	Debris:AddItem(outer, d + 0.08)
	if reduced then return end

	-- Secondary inner white-gold ForceField pressure wave + crisp equatorial ring
	local inner = makePart("QuakeForceFieldCore", Enum.PartType.Ball, Vector3.new(1.8, 1.8, 1.8), CFrame.new(pos), Enum.Material.ForceField, c2:Lerp(Color3.new(1, 1, 1), 0.42), 0.14)
	TweenService:Create(inner, TweenInfo.new(d * 0.82, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetD * 0.74, targetD * 0.74, targetD * 0.74),
		Transparency = 1,
	}):Play()
	Debris:AddItem(inner, d + 0.05)

	local eq = makePart("QuakeForceRing", Enum.PartType.Cylinder, Vector3.new(0.32, 3.2, 3.2), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Neon, c2, 0.2)
	TweenService:Create(eq, TweenInfo.new(d * 0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, targetD * 1.06, targetD * 1.06),
		Transparency = 1,
	}):Play()
	Debris:AddItem(eq, d + 0.05)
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

-- Helical multi-ribbon anime cyclone; when groundDecay=true, halves immediately on ground hit, slowly dies, and revives on re-tether.
function AnimeVfxPrimitives.SpawnSpiralRibbons(
	anchor: BasePart, height: number, radius: number, c1: Color3, c2: Color3,
	dur: number, reduced: boolean, groundDecay: boolean?
): SpiralHandle?
	if reduced then return nil end
	local useGround = groundDecay == true
	if useGround then
		local existing = activeSpirals[anchor]
		if existing then existing.Revive(dur); return existing end
	end

	local ribbons = 2
	local owned: { Instance } = {}
	local beamItems: { { beam: Beam, w0: number, w1: number, c0: number, c1: number, peak: number } } = {}
	local attachPairs: { { a0: Attachment, a1: Attachment, phase: number, y0: number, y1: number, rMul: number } } = {}
	for i = 1, ribbons do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = anchor, anchor
		table.insert(owned, a0); table.insert(owned, a1)
		local cA, cB = if i % 2 == 0 then c1 else c2, if i % 2 == 0 then c2 else c1
		local added: { Instance } = {}
		AnimeVfxPrimitives.AddOutlinedBeam(anchor, a0, a1, cA, cB, 0.42, 0.84, radius * 0.52, -radius * 0.52, 16, true, "SpiralRibbon", added, nil)
		for _, inst in added do
			table.insert(owned, inst)
			if inst:IsA("Beam") then
				local peak = if string.find(inst.Name, "_Ink") then 0.22 elseif string.find(inst.Name, "_Core") then 0.32 else 0.26
				table.insert(beamItems, { beam = inst, w0 = inst.Width0, w1 = inst.Width1, c0 = inst.CurveSize0, c1 = inst.CurveSize1, peak = peak })
			end
		end
		table.insert(attachPairs, { a0 = a0, a1 = a1, phase = (i / ribbons) * math.pi * 2, y0 = -1.4 + (i - 1) * 1.5, y1 = height * (0.62 + i * 0.16), rMul = 0.64 + i * 0.18 })
	end
	local lt = Instance.new("PointLight")
	lt.Color, lt.Brightness, lt.Range, lt.Shadows, lt.Parent = c1, 4.2, radius * 2.2, false, anchor
	table.insert(owned, lt)

	local t0, lastT, maxDur = os.clock(), os.clock(), dur
	local tethered, releasedAt, releaseGraceUntil = useGround, nil :: number?, 0
	local decayStart, reviveStart: number? = nil, nil
	local DECAY_DUR, REVIVE_DUR = 1.6, 0.22
	local curScale, curFade, reviveFromScale, reviveFromFade = 1.0, 0.0, 1.0, 0.0
	local lastScaleApplied, lastFadeApplied, nextFadeApply, nextGroundCheck, spinAngle = 1.0, 0.0, 0, 0, 0
	local conn: RBXScriptConnection? = nil
	local alive = true

	local handle: SpiralHandle
	local function destroyAll()
		if not alive then return end
		alive = false
		if conn then conn:Disconnect(); conn = nil end
		if activeSpirals[anchor] == handle then activeSpirals[anchor] = nil end
		for _, inst in owned do if inst.Parent then inst:Destroy() end end
		table.clear(owned)
	end

	handle = {
		Release = function()
			if not alive or not tethered then return end
			tethered = false
			local now = os.clock()
			releasedAt = now
			releaseGraceUntil = if anchor.Parent and anchor.AssemblyLinearVelocity.Y > 10 then now + 0.18 else 0
			nextGroundCheck = 0
		end,
		Revive = function(newDur: number)
			if not alive then return end
			local now = os.clock()
			tethered, releasedAt, t0, maxDur = true, nil, now, newDur
			if decayStart ~= nil or curScale < 0.99 or curFade > 0.01 then
				decayStart, reviveStart = nil, now
				reviveFromScale, reviveFromFade = curScale, curFade
				nextFadeApply = 0
			end
		end,
		Destroy = destroyAll,
	}
	if useGround then activeSpirals[anchor] = handle end

	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastT, 0, 0.05)
		lastT = now
		local elapsed = now - t0
		if not anchor.Parent then destroyAll(); return end

		local spinRate = 10.5
		if useGround then
			if not tethered and decayStart == nil and now >= nextGroundCheck then
				nextGroundCheck = now + 0.05
				if now >= releaseGraceUntil and (isAnchorOnGround(anchor) or (releasedAt ~= nil and now - releasedAt >= 2.8)) then
					decayStart, reviveStart, nextFadeApply = now, nil, 0
				end
			end
			if decayStart ~= nil then
				local dAlpha = math.clamp((now - decayStart) / DECAY_DUR, 0, 1)
				if dAlpha >= 1 then destroyAll(); return end
				curScale = 0.5 * (1 - dAlpha * 0.84)
				curFade = 0.24 + (dAlpha ^ 1.15) * 0.76
				spinRate = 5.2 * (1 - dAlpha * 0.72)
				lt.Brightness, lt.Range = 2.1 * (1 - dAlpha), radius * 2.2 * curScale
			elseif reviveStart ~= nil then
				local rAlpha = math.clamp((now - reviveStart) / REVIVE_DUR, 0, 1)
				local e = 1 - (1 - rAlpha) * (1 - rAlpha)
				curScale = reviveFromScale + (1 - reviveFromScale) * e
				curFade = reviveFromFade * (1 - e)
				spinRate = 5.5 + 5.0 * e
				lt.Brightness, lt.Range = 4.2 * (0.5 + 0.5 * curScale), radius * 2.2 * curScale
				if rAlpha >= 1 then reviveStart, curScale, curFade, nextFadeApply = nil, 1.0, 0.0, 0 end
			elseif tethered and elapsed >= maxDur + 0.5 then
				handle.Release()
			else
				curScale, curFade = 1.0, 0.0
				lt.Brightness, lt.Range = 4.2, radius * 2.2
			end
		else
			local alpha = math.clamp(elapsed / maxDur, 0, 1)
			if alpha >= 1 then destroyAll(); return end
			lt.Brightness = 4.2 * (1 - alpha)
		end

		spinAngle += dt * spinRate
		local alpha = math.clamp(elapsed / math.max(0.05, maxDur), 0, 1)
		local baseGrow = if useGround then (0.65 + math.min(1, elapsed / 0.45) * 0.28) else (0.5 + alpha * 0.65)
		for _, item in attachPairs do
			local ang0 = spinAngle + item.phase
			local ang1 = ang0 + 2.1
			local r0 = radius * item.rMul * baseGrow * curScale
			local r1 = r0 * 1.45
			item.a0.Position = Vector3.new(math.cos(ang0) * r0, item.y0 * curScale, math.sin(ang0) * r0)
			item.a1.Position = Vector3.new(math.cos(ang1) * r1, (item.y1 + (if useGround then 0.6 else alpha * 2.5)) * curScale, math.sin(ang1) * r1)
		end

		local scaleChanged = math.abs(curScale - lastScaleApplied) > 0.002
		local fadeChanged = (math.abs(curFade - lastFadeApplied) > 0.015 and now >= nextFadeApply) or (curFade == 0 and lastFadeApplied ~= 0)
		if scaleChanged or fadeChanged then
			for _, tb in beamItems do
				if scaleChanged then
					tb.beam.Width0, tb.beam.Width1 = tb.w0 * curScale, tb.w1 * curScale
					tb.beam.CurveSize0, tb.beam.CurveSize1 = tb.c0 * curScale, tb.c1 * curScale
				end
				if fadeChanged then tb.beam.Transparency = makeBeamFade(tb.peak, curFade) end
			end
			if scaleChanged then lastScaleApplied = curScale end
			if fadeChanged then lastFadeApplied = curFade; nextFadeApply = now + 0.045 end
		end
	end)
	return handle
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
