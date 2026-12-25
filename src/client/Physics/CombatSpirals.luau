--!strict
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Fx = require(script.Parent.CombatFxBudget)
local Spiral = {}
export type SpiralHandle = {
	Release: () -> (),
	Destroy: () -> (),
}

local activeSpirals: { [BasePart]: SpiralHandle } = {}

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
Spiral.IsOnGround = isAnchorOnGround

local function makeBeamFade(peak: number, fade: number): NumberSequence
	local mid = math.clamp(peak + (1 - peak) * fade, 0, 1)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, mid),
		NumberSequenceKeypoint.new(0.85, mid), NumberSequenceKeypoint.new(1, 1),
	})
end

-- Helical multi-ribbon anime cyclone; when groundDecay=true, halves immediately on ground hit, slowly dies, and resets on re-tether.
function Spiral.SpawnSpiralRibbons(
	anchor: BasePart, height: number, radius: number, c1: Color3, c2: Color3,
	dur: number, reduced: boolean, groundDecay: boolean?
): SpiralHandle?
	if reduced then return nil end
	local useGround = groundDecay == true
	if useGround then
		local existing = activeSpirals[anchor]
		if existing then existing.Destroy() end
	end

	local ribbons = 2
	if not Fx.space(ribbons * 5) then return nil end
	local ttl = dur + (if useGround then 5.2 else 0.1)
	local owned: { Instance } = {}
	local beamItems: { { beam: Beam, w0: number, w1: number, c0: number, c1: number, peak: number } } = {}
	local attachPairs: { { a0: Attachment, a1: Attachment, phase: number, y0: number, y1: number, rMul: number } } = {}
	for i = 1, ribbons do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		Fx.keep(a0, ttl); Fx.keep(a1, ttl)
		a0.Parent, a1.Parent = anchor, anchor
		table.insert(owned, a0); table.insert(owned, a1)
		local cA, cB = if i % 2 == 0 then c1 else c2, if i % 2 == 0 then c2 else c1
		local added: { Instance } = {}
		Fx.beam(anchor, a0, a1, cA, cB, 0.42, 0.84, radius * 0.52, -radius * 0.52, 16, true, "SpiralRibbon", added, ttl)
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
	Debris:AddItem(lt, ttl)

	local t0, lastT, maxDur = os.clock(), os.clock(), dur
	local tethered, releasedAt, releaseGraceUntil = useGround, nil :: number?, 0
	local decayStart: number? = nil
	local DECAY_DUR = 1.6
	local curScale, curFade = 1.0, 0.0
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
		Destroy = destroyAll,
	}
	if useGround then activeSpirals[anchor] = handle end

	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastT, 0, 0.05)
		lastT = now
		local elapsed = now - t0
		if not anchor.Parent or elapsed >= ttl or not attachPairs[1].a0.Parent then destroyAll(); return end

		local spinRate = 10.5
		if useGround then
			if not tethered and decayStart == nil and now >= nextGroundCheck then
				nextGroundCheck = now + 0.05
				if now >= releaseGraceUntil and (isAnchorOnGround(anchor) or (releasedAt ~= nil and now - releasedAt >= 2.8)) then
					decayStart, nextFadeApply = now, 0
				end
			end
			if decayStart ~= nil then
				local dAlpha = math.clamp((now - decayStart) / DECAY_DUR, 0, 1)
				if dAlpha >= 1 then destroyAll(); return end
				curScale = 0.5 * (1 - dAlpha * 0.84)
				curFade = 0.24 + (dAlpha ^ 1.15) * 0.76
				spinRate = 5.2 * (1 - dAlpha * 0.72)
				lt.Brightness, lt.Range = 2.1 * (1 - dAlpha), radius * 2.2 * curScale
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

return Spiral
