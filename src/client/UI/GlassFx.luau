--!strict
-- Liquid Dark-Glass Reflection Sheen & Clean Water-Ripple Engine (shared single Heartbeat loop).
-- Respects ReducedMotion via PresentationView.allowMotion(true) and auto-cleans destroyed GuiObjects.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local View = require(script.Parent.Parent.Physics.PresentationView)

export type GlassOptions = {
	CornerRadius: number?,
	StrokeThickness: number?,
	Transparency: number?,
	SheenPeriod: number?,
	RippleOnInteract: boolean?,
	PhaseOffset: number?,
	TintBottom: boolean?,
}

type SheenEntry = {
	Host: GuiObject,
	SheenGrad: UIGradient,
	RimGrad: UIGradient?,
	CausticBar: Frame?,
	Period: number,
	Phase: number,
}

local GlassFx = {}
local entries: { SheenEntry } = {}
local loopConn: RBXScriptConnection? = nil
local nextPhase = 0

local function isEffectivelyVisible(obj: GuiObject): boolean
	if not obj.Visible then return false end
	local cur: Instance? = obj.Parent
	while cur do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("ScreenGui") then return cur.Enabled end
		cur = cur.Parent
	end
	return false
end

local function ensureLoop()
	if loopConn then return end
	loopConn = RunService.Heartbeat:Connect(function()
		if #entries == 0 then return end
		local allow = View.allowMotion(true)
		local t = os.clock()
		local periodOverride = Workspace:GetAttribute("GlassTuning_SheenPeriod")
		local rimOverride = Workspace:GetAttribute("GlassTuning_RimSpeed")
		local transOverride = Workspace:GetAttribute("GlassTuning_Transparency")
		local rimSpeed = if type(rimOverride) == "number" then rimOverride else 28
		for i = #entries, 1, -1 do
			local e = entries[i]
			if not e.Host.Parent or not e.SheenGrad.Parent then
				table.remove(entries, i)
				continue
			end
			if type(transOverride) == "number" then e.Host.BackgroundTransparency = math.clamp(transOverride, 0.04, 0.6) end
			if not allow then
				e.SheenGrad.Offset = Vector2.new(-1.35, 0)
				if e.RimGrad then e.RimGrad.Rotation = 35 end
				continue
			end
			if not isEffectivelyVisible(e.Host) then continue end
			-- Smooth reflection wave sweeps gently across glass, then rests cleanly
			local period = if type(periodOverride) == "number" and periodOverride >= 1.5 then periodOverride else e.Period
			local cycle = ((t + e.Phase) % period) / period
			if cycle < 0.36 then
				local p = cycle / 0.36
				local eased = p * p * (3 - 2 * p)
				e.SheenGrad.Offset = Vector2.new(-1.25 + eased * 2.5, 0)
			else
				e.SheenGrad.Offset = Vector2.new(-1.35, 0)
			end
			if e.RimGrad then
				e.RimGrad.Rotation = (t * rimSpeed + e.Phase * 70) % 360
			end
			if e.CausticBar then
				local wave = 0.5 + 0.5 * math.sin(t * 2.1 + e.Phase * 2.4)
				e.CausticBar.BackgroundTransparency = 0.62 + wave * 0.24
			end
		end
	end)
end

-- Spawns a clean expanding water-ripple ring inside a clipped glass host.
function GlassFx.spawnRipple(host: GuiObject, accent: Color3?, startSize: number?)
	if not host.Parent or not View.allowMotion(true) then return end
	local clip = host:FindFirstChild("GlassClipLayer")
	local targetParent: Instance = if clip and clip:IsA("Frame") then clip else host
	local col = accent or Color3.fromRGB(92, 224, 255)
	local ring = Instance.new("Frame")
	ring.Name = "WaterRipple"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	local s0 = startSize or 0.16
	ring.Size = UDim2.fromScale(s0, s0)
	ring.BackgroundColor3 = col
	ring.BackgroundTransparency = 0.84
	ring.BorderSizePixel = 0
	ring.ZIndex = host.ZIndex + 6
	ring.Parent = targetParent

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = ring
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = col:Lerp(Color3.new(1, 1, 1), 0.45)
	stroke.Thickness = 2
	stroke.Transparency = 0.15
	stroke.Parent = ring

	local ti = TweenInfo.new(0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local twFrame = TweenService:Create(ring, ti, { Size = UDim2.fromScale(1.65, 1.65), BackgroundTransparency = 1 })
	local twStroke = TweenService:Create(stroke, ti, { Transparency = 1, Thickness = 0.6 })
	twFrame:Play()
	twStroke:Play()
	twFrame.Completed:Once(function()
		if ring.Parent then ring:Destroy() end
	end)
end

-- Applies Sleek Dark Glass base, rotating neon light rim, sweeping specular reflection, and optional ripple hook.
function GlassFx.attachGlass(host: GuiObject, accent: Color3, opts: GlassOptions?): UIStroke
	local o: GlassOptions = opts or {}
	local radius = o.CornerRadius or 12
	local thickness = o.StrokeThickness or 1.6
	local bgTrans = if o.Transparency ~= nil then o.Transparency else 0.14

	host.BackgroundColor3 = Color3.fromRGB(11, 16, 28)
	host.BackgroundTransparency = bgTrans
	host.BorderSizePixel = 0

	if not host:FindFirstChildOfClass("UICorner") then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = host
	end

	-- Subtle dark-obsidian-to-tinted-mist glass depth gradient (skip directly on TextButton/TextLabel so text color stays bright)
	local baseGrad = host:FindFirstChild("GlassBaseGrad")
	if not baseGrad and not host:IsA("TextButton") and not host:IsA("TextLabel") then
		local bg = Instance.new("UIGradient")
		bg.Name = "GlassBaseGrad"
		bg.Rotation = 90
		if o.TintBottom ~= false then
			bg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 30, 48)),
				ColorSequenceKeypoint.new(0.48, Color3.fromRGB(11, 15, 26)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 15, 26):Lerp(accent, 0.24)),
			})
		else
			bg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 28, 44)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 14, 24)),
			})
		end
		bg.Parent = host
	end

	-- Rotating liquid-neon border stroke
	local stroke = host:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = thickness
	stroke.Transparency = 0.12
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = host

	local rimGrad = stroke:FindFirstChild("RimSheenGrad")
	local rimGradient: UIGradient
	if rimGrad and rimGrad:IsA("UIGradient") then
		rimGradient = rimGrad
	else
		rimGradient = Instance.new("UIGradient")
		rimGradient.Name = "RimSheenGrad"
		rimGradient.Parent = stroke
	end
	rimGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accent:Lerp(Color3.new(1, 1, 1), 0.55)),
		ColorSequenceKeypoint.new(0.28, accent),
		ColorSequenceKeypoint.new(0.65, accent:Lerp(Color3.fromRGB(24, 34, 54), 0.55)),
		ColorSequenceKeypoint.new(1, accent:Lerp(Color3.new(1, 1, 1), 0.4)),
	})

	-- Clipped layer for moving diagonal light reflection + soft top water-caustic edge + click ripples
	local existingClip = host:FindFirstChild("GlassClipLayer")
	if existingClip then existingClip:Destroy() end
	local clip = Instance.new("Frame")
	clip.Name = "GlassClipLayer"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = host.ZIndex + 1
	clip.Parent = host
	local clipCorner = Instance.new("UICorner")
	clipCorner.CornerRadius = UDim.new(0, radius)
	clipCorner.Parent = clip

	-- Top liquid specular edge highlight
	local caustic = Instance.new("Frame")
	caustic.Name = "TopCaustic"
	caustic.Size = UDim2.new(0.82, 0, 0, 2)
	caustic.AnchorPoint = Vector2.new(0.5, 0)
	caustic.Position = UDim2.new(0.5, 0, 0, 1)
	caustic.BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.72)
	caustic.BackgroundTransparency = 0.68
	caustic.BorderSizePixel = 0
	caustic.ZIndex = clip.ZIndex + 1
	caustic.Parent = clip
	local cGrad = Instance.new("UIGradient")
	cGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	cGrad.Parent = caustic

	-- Sweeping angled glass reflection shimmer
	local sheen = Instance.new("Frame")
	sheen.Name = "ReflectionSheen"
	sheen.Size = UDim2.fromScale(1, 1)
	sheen.BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.78)
	sheen.BackgroundTransparency = 0.82
	sheen.BorderSizePixel = 0
	sheen.ZIndex = clip.ZIndex + 1
	sheen.Parent = clip
	local sGrad = Instance.new("UIGradient")
	sGrad.Rotation = -28
	sGrad.Offset = Vector2.new(-1.35, 0)
	sGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.49, 0.18),
		NumberSequenceKeypoint.new(0.54, 0.55),
		NumberSequenceKeypoint.new(0.64, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sGrad.Parent = sheen

	nextPhase += 0.65
	table.insert(entries, {
		Host = host,
		SheenGrad = sGrad,
		RimGrad = rimGradient,
		CausticBar = caustic,
		Period = o.SheenPeriod or 4.6,
		Phase = o.PhaseOffset or nextPhase,
	})
	ensureLoop()

	if o.RippleOnInteract and host:IsA("GuiButton") then
		host.MouseEnter:Connect(function() GlassFx.spawnRipple(host, accent, 0.25) end)
		host.MouseButton1Down:Connect(function() GlassFx.spawnRipple(host, accent:Lerp(Color3.new(1, 1, 1), 0.35), 0.14) end)
	end
	return stroke
end

return GlassFx
