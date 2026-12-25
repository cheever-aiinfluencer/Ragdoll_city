--!strict
-- Minimal Layered Smoked-Glass, Subtle Shade-Line & Etched 45° Diamond-Grid UI Engine.
-- Single shared Heartbeat loop; preserves Workspace GlassTuning_* live overrides and ReducedMotion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CustomAssetIds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomAssetIds"))
local View = require(script.Parent.Parent.Physics.PresentationView)

export type GlassOptions = {
	CornerRadius: number?,
	StrokeThickness: number?,
	StrokeTransparency: number?,
	Transparency: number?,
	ImageTransparency: number?,
	SheenPeriod: number?,
	RippleOnInteract: boolean?,
	PhaseOffset: number?,
	TintBottom: boolean?,
	CornerBolts: boolean?,
	SteelFrame: boolean?,
	DiamondGrid: boolean?,
	GridAlpha: number?,
	FrameKind: ("Modal" | "Card" | "Pill" | "None")?,
	SliceScale: number?,
	RimTransparency: number?,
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

local GLASS_TOP = Color3.fromRGB(36, 44, 56)
local GLASS_MID = Color3.fromRGB(18, 24, 33)
local GLASS_BOT = Color3.fromRGB(12, 16, 24)
local SHADE_LIGHT = Color3.fromRGB(186, 206, 230)
local SHADE_DIM = Color3.fromRGB(64, 78, 98)

local function syncPaddingFullBleed(host: GuiObject, target: GuiObject)
	local function apply()
		local pad = host:FindFirstChildOfClass("UIPadding")
		local pL = if pad then pad.PaddingLeft.Offset else 0
		local pR = if pad then pad.PaddingRight.Offset else 0
		local pT = if pad then pad.PaddingTop.Offset else 0
		local pB = if pad then pad.PaddingBottom.Offset else 0
		if target.Parent == host then
			target.Position = UDim2.fromOffset(-pL, -pT)
			target.Size = UDim2.new(1, pL + pR, 1, pT + pB)
		end
	end
	apply()
	host.ChildAdded:Connect(function(child)
		if child:IsA("UIPadding") then
			task.defer(apply)
			child.Changed:Connect(apply)
		end
	end)
	local existingPad = host:FindFirstChildOfClass("UIPadding")
	if existingPad then existingPad.Changed:Connect(apply) end
end

-- Etches a razor-sharp, DPI-independent 45° / -45° tactical diamond grid inside a clipped glass layer.
function GlassFx.attachDiamondGrid(clip: Frame, accent: Color3, lineTransparency: number?, density: number?)
	local old = clip:FindFirstChild("DiamondGridLayer")
	if old then old:Destroy() end

	local grid = Instance.new("Frame")
	grid.Name = "DiamondGridLayer"
	grid.Size = UDim2.fromScale(1, 1)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ZIndex = clip.ZIndex
	grid.Parent = clip

	local lineCol = Color3.fromRGB(178, 214, 236):Lerp(accent, 0.22)
	local lineTrans = if lineTransparency ~= nil then lineTransparency else 0.89
	local count = math.clamp(density or 7, 3, 11)

	-- Two crossed sets of thin 45° & -45° hairlines form crisp diamond cells at any panel aspect ratio
	for dir = -1, 1, 2 do
		local rot = 45 * dir
		for i = 1, count do
			local frac = (i - 0.5) / count
			local line = Instance.new("Frame")
			line.Name = if dir == 1 then ("DiagA_" .. tostring(i)) else ("DiagB_" .. tostring(i))
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromScale(frac, 0.5)
			line.Size = UDim2.new(0, 1, 2.4, 0)
			line.Rotation = rot
			line.BackgroundColor3 = lineCol
			line.BackgroundTransparency = lineTrans
			line.BorderSizePixel = 0
			line.ZIndex = grid.ZIndex
			line.Parent = grid
		end
	end
end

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
		local rimSpeed = if type(rimOverride) == "number" then rimOverride else 12
		for i = #entries, 1, -1 do
			local e = entries[i]
			if not e.Host.Parent or not e.SheenGrad.Parent then
				table.remove(entries, i)
				continue
			end
			if type(transOverride) == "number" then
				e.Host.BackgroundTransparency = math.clamp(transOverride, 0.12, 0.85)
			end
			if not allow then
				e.SheenGrad.Offset = Vector2.new(-1.35, 0)
				if e.RimGrad then e.RimGrad.Rotation = 38 end
				continue
			end
			if not isEffectivelyVisible(e.Host) then continue end
			local period = if type(periodOverride) == "number" and periodOverride >= 1.5 then periodOverride else e.Period
			local cycle = ((t + e.Phase) % period) / period
			if cycle < 0.28 then
				local p = cycle / 0.28
				local eased = p * p * (3 - 2 * p)
				e.SheenGrad.Offset = Vector2.new(-1.25 + eased * 2.5, 0)
			else
				e.SheenGrad.Offset = Vector2.new(-1.35, 0)
			end
			if e.RimGrad then
				e.RimGrad.Rotation = (t * rimSpeed + e.Phase * 55) % 360
			end
			if e.CausticBar then
				local wave = 0.5 + 0.5 * math.sin(t * 1.4 + e.Phase * 2.1)
				e.CausticBar.BackgroundTransparency = 0.68 + wave * 0.18
			end
		end
	end)
end

local function addSubtleCornerTicks(clip: Frame, accent: Color3)
	local col = SHADE_LIGHT:Lerp(accent, 0.38)
	local corners = {
		{ Vector2.new(0, 0), UDim2.fromOffset(3, 3) },
		{ Vector2.new(1, 0), UDim2.new(1, -3, 0, 3) },
		{ Vector2.new(0, 1), UDim2.new(0, 3, 1, -3) },
		{ Vector2.new(1, 1), UDim2.new(1, -3, 1, -3) },
	}
	for idx, spec in corners do
		local hBar = Instance.new("Frame")
		hBar.Name = "CornerTickH_" .. tostring(idx)
		hBar.AnchorPoint = spec[1]
		hBar.Position = spec[2]
		hBar.Size = UDim2.fromOffset(8, 1)
		hBar.BackgroundColor3 = col
		hBar.BackgroundTransparency = 0.42
		hBar.BorderSizePixel = 0
		hBar.ZIndex = clip.ZIndex
		hBar.Parent = clip

		local vBar = Instance.new("Frame")
		vBar.Name = "CornerTickV_" .. tostring(idx)
		vBar.AnchorPoint = spec[1]
		vBar.Position = spec[2]
		vBar.Size = UDim2.fromOffset(1, 8)
		vBar.BackgroundColor3 = col
		vBar.BackgroundTransparency = 0.42
		vBar.BorderSizePixel = 0
		vBar.ZIndex = clip.ZIndex
		vBar.Parent = clip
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
	stroke.Thickness = 1.4
	stroke.Transparency = 0.25
	stroke.Parent = ring

	local ti = TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local twFrame = TweenService:Create(ring, ti, { Size = UDim2.fromScale(1.6, 1.6), BackgroundTransparency = 1 })
	local twStroke = TweenService:Create(stroke, ti, { Transparency = 1, Thickness = 0.5 })
	twFrame:Play()
	twStroke:Play()
	twFrame.Completed:Once(function()
		if ring.Parent then ring:Destroy() end
	end)
end

local function getFrameAsset(kind: ("Modal" | "Card" | "Pill" | "None")?, hasCornerBolts: boolean?): (string?, Rect?, number)
	if kind == "None" then return nil, nil, 1 end
	local key = if kind == "Pill" then "SteelPill9Slice"
		elseif kind == "Modal" then "SteelModal9Slice"
		elseif kind == "Card" then "SteelCard9Slice"
		elseif hasCornerBolts then "SteelModal9Slice"
		else "SteelCard9Slice"
	local id = CustomAssetIds.GetIcon("UiFrames", key)
	if not id then return nil, nil, 1 end
	local s = CustomAssetIds.UiFrameSlices[key]
	local rect = if s then Rect.new(s[1], s[2], s[3], s[4]) else Rect.new(36, 36, 156, 156)
	local defScale = if key == "SteelModal9Slice" then 0.50 elseif key == "SteelPill9Slice" then 0.42 else 0.38
	return id, rect, defScale
end

local function mountTextProxy(host: GuiObject)
	if not host:IsA("TextButton") and not host:IsA("TextLabel") then return end
	local proxy = Instance.new("TextLabel")
	proxy.Name = "GlassTextProxy"
	proxy.BackgroundTransparency = 1
	proxy.BorderSizePixel = 0
	proxy.Size = UDim2.fromScale(1, 1)
	proxy.ZIndex = math.max(3, host.ZIndex + 2)
	local function sync()
		proxy.Text = host.Text
		proxy.TextColor3 = host.TextColor3
		proxy.Font = host.Font
		proxy.TextSize = host.TextSize
		proxy.TextScaled = host.TextScaled
		proxy.TextWrapped = host.TextWrapped
		proxy.TextXAlignment = host.TextXAlignment
		proxy.TextYAlignment = host.TextYAlignment
		proxy.TextTruncate = host.TextTruncate
		proxy.TextStrokeColor3 = host.TextStrokeColor3
		proxy.TextStrokeTransparency = host.TextStrokeTransparency
	end
	sync()
	host.TextTransparency = 1
	proxy.Parent = host
	for _, prop in { "Text", "TextColor3", "Font", "TextSize", "TextScaled", "TextWrapped", "TextXAlignment", "TextYAlignment" } do
		host:GetPropertyChangedSignal(prop):Connect(sync)
	end
end

function GlassFx.attachGlass(host: GuiObject, accent: Color3, opts: GlassOptions?): UIStroke
	local o: GlassOptions = opts or {}
	local radius = o.CornerRadius or 8
	local thickness = o.StrokeThickness or 1.1
	local bgTrans = if o.Transparency ~= nil then o.Transparency else 0.34
	local strokeTrans = if o.StrokeTransparency ~= nil then o.StrokeTransparency else 0.44

	for _, oldName in { "SteelFrame9Slice", "SteelRimGlow", "GlassClipLayer", "GlassBaseGrad", "GlassTextProxy", "TreadTileOverlay" } do
		local old = host:FindFirstChild(oldName)
		if old then old:Destroy() end
	end

	local frameId, sliceRect, defaultSliceScale = getFrameAsset(o.FrameKind, o.CornerBolts)
	local useNineSlice = frameId ~= nil and sliceRect ~= nil and o.SteelFrame ~= false
	local treadId = CustomAssetIds.GetIcon("UiFrames", "DiamondTreadTile")

	if useNineSlice and frameId and sliceRect then
		host.BackgroundTransparency = 1
		host.BorderSizePixel = 0

		local sliceScale = o.SliceScale or defaultSliceScale
		local frameImg = Instance.new("ImageLabel")
		frameImg.Name = "SteelFrame9Slice"
		frameImg.BackgroundTransparency = 1
		frameImg.BorderSizePixel = 0
		frameImg.Image = frameId
		frameImg.ImageTransparency = if o.ImageTransparency ~= nil then o.ImageTransparency else 0.08
		frameImg.ScaleType = Enum.ScaleType.Slice
		frameImg.SliceCenter = sliceRect
		frameImg.SliceScale = sliceScale
		frameImg.ZIndex = 0
		frameImg.Parent = host
		syncPaddingFullBleed(host, frameImg)

		-- Clip layer mounted BEFORE SteelRimGlow so micro diamond-tread & sheen stay neatly under the metallic rim!
		local clip = Instance.new("Frame")
		clip.Name = "GlassClipLayer"
		clip.Size = UDim2.fromScale(1, 1)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.ZIndex = 0
		clip.Parent = host
		local clipCorner = Instance.new("UICorner")
		clipCorner.CornerRadius = UDim.new(0, radius)
		clipCorner.Parent = clip
		syncPaddingFullBleed(host, clip)

		if treadId and o.DiamondGrid ~= false then
			local inset = if o.FrameKind == "Modal" then 10 elseif o.FrameKind == "Pill" then 4 else 6
			local tread = Instance.new("ImageLabel")
			tread.Name = "TreadTileOverlay"
			tread.BackgroundTransparency = 1
			tread.AnchorPoint = Vector2.new(0.5, 0.5)
			tread.Position = UDim2.fromScale(0.5, 0.5)
			tread.Size = UDim2.new(1, -inset * 2, 1, -inset * 2)
			tread.Image = treadId
			tread.ImageTransparency = 0.44
			tread.ScaleType = Enum.ScaleType.Tile
			tread.TileSize = UDim2.fromOffset(if o.FrameKind == "Modal" then 64 else 52, if o.FrameKind == "Modal" then 64 else 52)
			tread.ZIndex = 0
			tread.Parent = clip
			local tCorner = Instance.new("UICorner")
			tCorner.CornerRadius = UDim.new(0, math.max(2, radius - 2))
			tCorner.Parent = tread
		end

		local sheen = Instance.new("Frame")
		sheen.Name = "ReflectionSheen"
		sheen.Size = UDim2.fromScale(1, 1)
		sheen.BackgroundColor3 = Color3.fromRGB(228, 240, 255)
		sheen.BackgroundTransparency = 0.93
		sheen.BorderSizePixel = 0
		sheen.ZIndex = 0
		sheen.Parent = clip
		local sGrad = Instance.new("UIGradient")
		sGrad.Rotation = -26
		sGrad.Offset = Vector2.new(-1.35, 0)
		sGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.40, 1),
			NumberSequenceKeypoint.new(0.49, 0.42),
			NumberSequenceKeypoint.new(0.54, 0.72),
			NumberSequenceKeypoint.new(0.62, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		sGrad.Parent = sheen

		local rimId = CustomAssetIds.GetIcon("UiFrames", "SteelRimGlow9Slice")
		local rimSlice = CustomAssetIds.UiFrameSlices.SteelRimGlow9Slice
		local rimImg: ImageLabel? = nil
		local rimTrans = if o.RimTransparency ~= nil then o.RimTransparency else 0.26
		if rimId and rimSlice then
			local glow = Instance.new("ImageLabel")
			glow.Name = "SteelRimGlow"
			glow.BackgroundTransparency = 1
			glow.BorderSizePixel = 0
			glow.Image = rimId
			glow.ImageColor3 = accent
			glow.ImageTransparency = rimTrans
			glow.ScaleType = Enum.ScaleType.Slice
			glow.SliceCenter = Rect.new(rimSlice[1], rimSlice[2], rimSlice[3], rimSlice[4])
			glow.SliceScale = sliceScale
			glow.ZIndex = 0
			glow.Parent = host
			syncPaddingFullBleed(host, glow)
			rimImg = glow
		end

		-- Disabled UIStroke proxy: callers changing Color/Transparency drive SteelRimGlow seamlessly
		local stroke = host:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
		stroke.Color = accent
		stroke.Thickness = thickness
		stroke.Transparency = rimTrans
		stroke.Enabled = false
		stroke.Parent = host
		if rimImg then
			local targetGlow = rimImg
			stroke:GetPropertyChangedSignal("Color"):Connect(function()
				if targetGlow.Parent then targetGlow.ImageColor3 = stroke.Color end
			end)
			stroke:GetPropertyChangedSignal("Transparency"):Connect(function()
				if targetGlow.Parent then targetGlow.ImageTransparency = stroke.Transparency end
			end)
		end

		mountTextProxy(host)

		nextPhase += 0.65
		table.insert(entries, {
			Host = host,
			SheenGrad = sGrad,
			RimGrad = nil,
			CausticBar = nil,
			Period = o.SheenPeriod or 6.2,
			Phase = o.PhaseOffset or nextPhase,
		})
		ensureLoop()

		if o.RippleOnInteract and host:IsA("GuiButton") then
			host.MouseEnter:Connect(function() GlassFx.spawnRipple(host, accent, 0.24) end)
			host.MouseButton1Down:Connect(function() GlassFx.spawnRipple(host, accent:Lerp(Color3.new(1, 1, 1), 0.35), 0.14) end)
		end
		return stroke
	end

	host.BackgroundColor3 = GLASS_MID
	host.BackgroundTransparency = bgTrans
	host.BorderSizePixel = 0

	if not host:FindFirstChildOfClass("UICorner") then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = host
	end

	-- Sheer smoked dark-glass gradient
	if not host:IsA("TextButton") and not host:IsA("TextLabel") then
		local bg = Instance.new("UIGradient")
		bg.Name = "GlassBaseGrad"
		bg.Rotation = 90
		if o.TintBottom ~= false then
			bg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, GLASS_TOP),
				ColorSequenceKeypoint.new(0.24, GLASS_MID),
				ColorSequenceKeypoint.new(0.84, GLASS_BOT),
				ColorSequenceKeypoint.new(1, GLASS_BOT:Lerp(accent, 0.12)),
			})
		else
			bg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, GLASS_TOP),
				ColorSequenceKeypoint.new(0.22, GLASS_MID),
				ColorSequenceKeypoint.new(1, GLASS_BOT),
			})
		end
		bg.Parent = host
	end

	-- Very subtle machined shade-line outline with gentle metallic gradient
	local stroke = host:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Enabled = true
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = thickness
	stroke.Transparency = strokeTrans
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
		ColorSequenceKeypoint.new(0, SHADE_LIGHT:Lerp(accent, 0.25)),
		ColorSequenceKeypoint.new(0.24, accent:Lerp(SHADE_LIGHT, 0.35)),
		ColorSequenceKeypoint.new(0.56, SHADE_DIM),
		ColorSequenceKeypoint.new(0.84, SHADE_LIGHT:Lerp(SHADE_DIM, 0.45)),
		ColorSequenceKeypoint.new(1, SHADE_LIGHT:Lerp(accent, 0.25)),
	})

	-- Clipped interior layer (ZIndex = 0 so it ALWAYS stays behind every child icon & label!)
	local clip = Instance.new("Frame")
	clip.Name = "GlassClipLayer"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = 0
	clip.Parent = host
	local clipCorner = Instance.new("UICorner")
	clipCorner.CornerRadius = UDim.new(0, radius)
	clipCorner.Parent = clip
	syncPaddingFullBleed(host, clip)

	if treadId then
		local tread = Instance.new("ImageLabel")
		tread.Name = "TreadTileOverlay"
		tread.BackgroundTransparency = 1
		tread.Size = UDim2.fromScale(1, 1)
		tread.Image = treadId
		tread.ImageTransparency = 0.52
		tread.ScaleType = Enum.ScaleType.Tile
		tread.TileSize = UDim2.fromOffset(64, 64)
		tread.ZIndex = 0
		tread.Parent = clip
	elseif o.DiamondGrid ~= false then
		GlassFx.attachDiamondGrid(clip, accent, o.GridAlpha or 0.90, if o.CornerBolts then 9 else 6)
	end

	-- Very subtle top edge shade highlight
	local caustic = Instance.new("Frame")
	caustic.Name = "TopCaustic"
	caustic.Size = UDim2.new(0.84, 0, 0, 1)
	caustic.AnchorPoint = Vector2.new(0.5, 0)
	caustic.Position = UDim2.new(0.5, 0, 0, 1)
	caustic.BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.72)
	caustic.BackgroundTransparency = 0.72
	caustic.BorderSizePixel = 0
	caustic.ZIndex = 0
	caustic.Parent = clip
	local cGrad = Instance.new("UIGradient")
	cGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, 0.15),
		NumberSequenceKeypoint.new(0.78, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	cGrad.Parent = caustic

	-- Soft glass specular sweep
	local sheen = Instance.new("Frame")
	sheen.Name = "ReflectionSheen"
	sheen.Size = UDim2.fromScale(1, 1)
	sheen.BackgroundColor3 = Color3.fromRGB(228, 240, 255)
	sheen.BackgroundTransparency = 0.92
	sheen.BorderSizePixel = 0
	sheen.ZIndex = 0
	sheen.Parent = clip
	local sGrad = Instance.new("UIGradient")
	sGrad.Rotation = -26
	sGrad.Offset = Vector2.new(-1.35, 0)
	sGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.40, 1),
		NumberSequenceKeypoint.new(0.49, 0.35),
		NumberSequenceKeypoint.new(0.54, 0.70),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sGrad.Parent = sheen

	if o.CornerBolts then
		addSubtleCornerTicks(clip, accent)
	end

	nextPhase += 0.65
	table.insert(entries, {
		Host = host,
		SheenGrad = sGrad,
		RimGrad = rimGradient,
		CausticBar = caustic,
		Period = o.SheenPeriod or 6.2,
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
