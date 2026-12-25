--!strict
-- Machined Grey-Steel & Layered Translucent Glass Engine (single shared Heartbeat loop).
-- Preserves Workspace GlassTuning_* live overrides and ReducedMotion via PresentationView.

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
	CornerBolts: boolean?,
	SteelFrame: boolean?,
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

local STEEL_TOP = Color3.fromRGB(48, 58, 74)
local STEEL_MID = Color3.fromRGB(25, 31, 41)
local STEEL_BOT = Color3.fromRGB(16, 21, 29)
local RIM_SILVER = Color3.fromRGB(162, 180, 206)
local RIM_DARK = Color3.fromRGB(54, 66, 84)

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
		local rimSpeed = if type(rimOverride) == "number" then rimOverride else 14
		for i = #entries, 1, -1 do
			local e = entries[i]
			if not e.Host.Parent or not e.SheenGrad.Parent then
				table.remove(entries, i)
				continue
			end
			if type(transOverride) == "number" then
				e.Host.BackgroundTransparency = math.clamp(transOverride, 0.05, 0.65)
			end
			if not allow then
				e.SheenGrad.Offset = Vector2.new(-1.35, 0)
				if e.RimGrad then e.RimGrad.Rotation = 38 end
				continue
			end
			if not isEffectivelyVisible(e.Host) then continue end
			local period = if type(periodOverride) == "number" and periodOverride >= 1.5 then periodOverride else e.Period
			local cycle = ((t + e.Phase) % period) / period
			if cycle < 0.30 then
				local p = cycle / 0.30
				local eased = p * p * (3 - 2 * p)
				e.SheenGrad.Offset = Vector2.new(-1.25 + eased * 2.5, 0)
			else
				e.SheenGrad.Offset = Vector2.new(-1.35, 0)
			end
			if e.RimGrad then
				e.RimGrad.Rotation = (t * rimSpeed + e.Phase * 55) % 360
			end
			if e.CausticBar then
				local wave = 0.5 + 0.5 * math.sin(t * 1.6 + e.Phase * 2.1)
				e.CausticBar.BackgroundTransparency = 0.56 + wave * 0.22
			end
		end
	end)
end

local function addCornerBolts(clip: Frame)
	local offsets = {
		{ Vector2.new(0, 0), UDim2.fromOffset(6, 6) },
		{ Vector2.new(1, 0), UDim2.new(1, -6, 0, 6) },
		{ Vector2.new(0, 1), UDim2.new(0, 6, 1, -6) },
		{ Vector2.new(1, 1), UDim2.new(1, -6, 1, -6) },
	}
	for idx, spec in offsets do
		local rivet = Instance.new("Frame")
		rivet.Name = "SteelRivet_" .. tostring(idx)
		rivet.AnchorPoint = spec[1]
		rivet.Position = spec[2]
		rivet.Size = UDim2.fromOffset(4, 4)
		rivet.BackgroundColor3 = RIM_SILVER
		rivet.BackgroundTransparency = 0.42
		rivet.BorderSizePixel = 0
		rivet.ZIndex = clip.ZIndex
		rivet.Parent = clip
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(1, 0)
		rc.Parent = rivet
	end
end

function GlassFx.spawnRipple(host: GuiObject, accent: Color3?, startSize: number?)
	if not host.Parent or not View.allowMotion(true) then return end
	local clip = host:FindFirstChild("GlassClipLayer")
	local targetParent: Instance = if clip and clip:IsA("Frame") then clip else host
	local col = accent or Color3.fromRGB(34, 232, 210)
	local ring = Instance.new("Frame")
	ring.Name = "WaterRipple"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	local s0 = startSize or 0.16
	ring.Size = UDim2.fromScale(s0, s0)
	ring.BackgroundColor3 = col
	ring.BackgroundTransparency = 0.88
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
	stroke.Thickness = 1.6
	stroke.Transparency = 0.22
	stroke.Parent = ring

	local ti = TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local twFrame = TweenService:Create(ring, ti, { Size = UDim2.fromScale(1.6, 1.6), BackgroundTransparency = 1 })
	local twStroke = TweenService:Create(stroke, ti, { Transparency = 1, Thickness = 0.5 })
	twFrame:Play()
	twStroke:Play()
	twFrame.Completed:Once(function()
		if ring.Parent then ring:Destroy() end
	end)
end

function GlassFx.attachGlass(host: GuiObject, accent: Color3, opts: GlassOptions?): UIStroke
	local o: GlassOptions = opts or {}
	local radius = o.CornerRadius or 10
	local thickness = o.StrokeThickness or 1.4
	local bgTrans = if o.Transparency ~= nil then o.Transparency else 0.16

	host.BackgroundColor3 = STEEL_MID
	host.BackgroundTransparency = bgTrans
	host.BorderSizePixel = 0

	if not host:FindFirstChildOfClass("UICorner") then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = host
	end

	-- Brushed gunmetal steel + layered dark-glass depth gradient
	local baseGrad = host:FindFirstChild("GlassBaseGrad")
	if not baseGrad and not host:IsA("TextButton") and not host:IsA("TextLabel") then
		local bg = Instance.new("UIGradient")
		bg.Name = "GlassBaseGrad"
		bg.Rotation = 90
		if o.TintBottom ~= false then
			bg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, STEEL_TOP),
				ColorSequenceKeypoint.new(0.18, STEEL_MID),
				ColorSequenceKeypoint.new(0.82, STEEL_BOT),
				ColorSequenceKeypoint.new(1, STEEL_BOT:Lerp(accent, 0.16)),
			})
		else
			bg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, STEEL_TOP),
				ColorSequenceKeypoint.new(0.16, STEEL_MID),
				ColorSequenceKeypoint.new(1, STEEL_BOT),
			})
		end
		bg.Parent = host
	end

	-- Machined steel-and-accent bevel border stroke
	local stroke = host:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = thickness
	stroke.Transparency = 0.16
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
		ColorSequenceKeypoint.new(0, RIM_SILVER:Lerp(accent, 0.35)),
		ColorSequenceKeypoint.new(0.24, accent:Lerp(RIM_SILVER, 0.25)),
		ColorSequenceKeypoint.new(0.58, RIM_DARK),
		ColorSequenceKeypoint.new(0.84, RIM_SILVER:Lerp(RIM_DARK, 0.35)),
		ColorSequenceKeypoint.new(1, RIM_SILVER:Lerp(accent, 0.35)),
	})

	-- Clipped glass reflection & top machined chamfer edge (same ZIndex as host so children never dim)
	local existingClip = host:FindFirstChild("GlassClipLayer")
	if existingClip then existingClip:Destroy() end
	local clip = Instance.new("Frame")
	clip.Name = "GlassClipLayer"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = host.ZIndex
	clip.Parent = host
	local clipCorner = Instance.new("UICorner")
	clipCorner.CornerRadius = UDim.new(0, radius)
	clipCorner.Parent = clip

	-- Crisp machined top chamfer gleam
	local caustic = Instance.new("Frame")
	caustic.Name = "TopCaustic"
	caustic.Size = UDim2.new(0.88, 0, 0, 2)
	caustic.AnchorPoint = Vector2.new(0.5, 0)
	caustic.Position = UDim2.new(0.5, 0, 0, 1)
	caustic.BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.72)
	caustic.BackgroundTransparency = 0.62
	caustic.BorderSizePixel = 0
	caustic.ZIndex = clip.ZIndex
	caustic.Parent = clip
	local cGrad = Instance.new("UIGradient")
	cGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, 0.08),
		NumberSequenceKeypoint.new(0.78, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	cGrad.Parent = caustic

	-- Subtle angled glass specular sweep
	local sheen = Instance.new("Frame")
	sheen.Name = "ReflectionSheen"
	sheen.Size = UDim2.fromScale(1, 1)
	sheen.BackgroundColor3 = Color3.fromRGB(228, 240, 255)
	sheen.BackgroundTransparency = 0.88
	sheen.BorderSizePixel = 0
	sheen.ZIndex = clip.ZIndex
	sheen.Parent = clip
	local sGrad = Instance.new("UIGradient")
	sGrad.Rotation = -26
	sGrad.Offset = Vector2.new(-1.35, 0)
	sGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.40, 1),
		NumberSequenceKeypoint.new(0.49, 0.28),
		NumberSequenceKeypoint.new(0.54, 0.64),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sGrad.Parent = sheen

	if o.CornerBolts then
		addCornerBolts(clip)
	end

	nextPhase += 0.65
	table.insert(entries, {
		Host = host,
		SheenGrad = sGrad,
		RimGrad = rimGradient,
		CausticBar = caustic,
		Period = o.SheenPeriod or 5.6,
		Phase = o.PhaseOffset or nextPhase,
	})
	ensureLoop()

	if o.RippleOnInteract and host:IsA("GuiButton") then
		host.MouseEnter:Connect(function() GlassFx.spawnRipple(host, accent, 0.24) end)
		host.MouseButton1Down:Connect(function() GlassFx.spawnRipple(host, accent:Lerp(Color3.new(1, 1, 1), 0.35), 0.14) end)
	end
	return stroke
end

return GlassFx
