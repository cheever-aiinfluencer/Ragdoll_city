--!strict
-- Minimal Layered Smoked-Glass, Subtle Shade-Line & Diamond-Grid UI primitives (keycaps, badges, meters, cards, emblems).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CustomAssetIds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomAssetIds"))
local UiTheme = require(script.Parent.UiTheme)
local GlassFx = require(script.Parent.GlassFx)
local C = UiTheme.Colors

local SteelWidgets = {}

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
	local existing = host:FindFirstChildOfClass("UIPadding")
	if existing then existing.Changed:Connect(apply) end
end

-- Mounts a sculpted Group-owned hero plate PNG (HudPlayerPlate, HudClockPlate, HudCombatDockPlate, HudRadarBezel).
function SteelWidgets.makeHeroPlate(parent: GuiObject, frameKey: string, zIndex: number?, tint: Color3?, imageTrans: number?): ImageLabel?
	local id = CustomAssetIds.GetIcon("UiFrames", frameKey)
	if not id then return nil end
	local old = parent:FindFirstChild("HeroPlate_" .. frameKey)
	if old then old:Destroy() end
	local img = Instance.new("ImageLabel")
	img.Name = "HeroPlate_" .. frameKey
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Size = UDim2.fromScale(1, 1)
	img.Position = UDim2.fromOffset(0, 0)
	img.Image = id
	img.ImageColor3 = tint or Color3.new(1, 1, 1)
	img.ImageTransparency = if imageTrans ~= nil then imageTrans else 0.06
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = if zIndex ~= nil then zIndex else 0
	img.Parent = parent
	syncPaddingFullBleed(parent, img)
	return img
end

-- Machined 9-slice steel slot treatment (with sheer shade-line fallback) for interactive 1-8 hotbar buttons & quick slots.
function SteelWidgets.skinSteelSlot(btn: GuiObject, accent: Color3, sliceScale: number?, rimTrans: number?): UIStroke
	for _, oldName in { "SlotSteel9Slice", "SlotRimGlow9Slice", "SlotGridClip" } do
		local old = btn:FindFirstChild(oldName)
		if old then old:Destroy() end
	end

	local cardId = CustomAssetIds.GetIcon("UiFrames", "SteelCard9Slice")
	local rimId = CustomAssetIds.GetIcon("UiFrames", "SteelRimGlow9Slice")
	local cardSlice = CustomAssetIds.UiFrameSlices.SteelCard9Slice
	local rimSlice = CustomAssetIds.UiFrameSlices.SteelRimGlow9Slice
	local targetRimTrans = if rimTrans ~= nil then rimTrans else 0.44

	if cardId and cardSlice then
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		local sc = sliceScale or 0.34

		local frameImg = Instance.new("ImageLabel")
		frameImg.Name = "SlotSteel9Slice"
		frameImg.BackgroundTransparency = 1
		frameImg.BorderSizePixel = 0
		frameImg.Size = UDim2.fromScale(1, 1)
		frameImg.Image = cardId
		frameImg.ImageTransparency = 0.14
		frameImg.ScaleType = Enum.ScaleType.Slice
		frameImg.SliceCenter = Rect.new(cardSlice[1], cardSlice[2], cardSlice[3], cardSlice[4])
		frameImg.SliceScale = sc
		frameImg.ZIndex = 0
		frameImg.Parent = btn

		local treadId = CustomAssetIds.GetIcon("UiFrames", "DiamondTreadTile")
		if treadId then
			local tread = Instance.new("ImageLabel")
			tread.Name = "SlotTreadOverlay"
			tread.BackgroundTransparency = 1
			tread.AnchorPoint = Vector2.new(0.5, 0.5)
			tread.Position = UDim2.fromScale(0.5, 0.5)
			tread.Size = UDim2.new(1, -8, 1, -8)
			tread.Image = treadId
			tread.ImageTransparency = 0.48
			tread.ScaleType = Enum.ScaleType.Tile
			tread.TileSize = UDim2.fromOffset(48, 48)
			tread.ZIndex = 0
			tread.Parent = btn
			UiTheme.addCorner(tread, 4)
		end

		local rimImg: ImageLabel? = nil
		if rimId and rimSlice then
			local glow = Instance.new("ImageLabel")
			glow.Name = "SlotRimGlow9Slice"
			glow.BackgroundTransparency = 1
			glow.BorderSizePixel = 0
			glow.Size = UDim2.fromScale(1, 1)
			glow.Image = rimId
			glow.ImageColor3 = accent
			glow.ImageTransparency = targetRimTrans
			glow.ScaleType = Enum.ScaleType.Slice
			glow.SliceCenter = Rect.new(rimSlice[1], rimSlice[2], rimSlice[3], rimSlice[4])
			glow.SliceScale = sc
			glow.ZIndex = 0
			glow.Parent = btn
			rimImg = glow
		end

		local stroke = btn:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
		stroke.Color = accent
		stroke.Thickness = 1.0
		stroke.Transparency = targetRimTrans
		stroke.Enabled = false
		stroke.Parent = btn
		if rimImg then
			local targetGlow = rimImg
			stroke:GetPropertyChangedSignal("Color"):Connect(function()
				if targetGlow.Parent then targetGlow.ImageColor3 = stroke.Color end
			end)
			stroke:GetPropertyChangedSignal("Transparency"):Connect(function()
				if targetGlow.Parent then targetGlow.ImageTransparency = stroke.Transparency end
			end)
		end
		return stroke
	end

	btn.BackgroundColor3 = Color3.fromRGB(16, 22, 31)
	btn.BackgroundTransparency = 0.62
	btn.BorderSizePixel = 0
	if not btn:FindFirstChildOfClass("UICorner") then
		UiTheme.addCorner(btn, 7)
	end

	local clip = Instance.new("Frame")
	clip.Name = "SlotGridClip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = 0
	clip.Parent = btn
	UiTheme.addCorner(clip, 7)
	GlassFx.attachDiamondGrid(clip, accent, 0.93, 4)

	local stroke = btn:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Enabled = true
	stroke.Color = accent
	stroke.Thickness = 1.0
	stroke.Transparency = if rimTrans ~= nil then rimTrans else 0.58
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn
	return stroke
end

-- Crisp top-left machined keycap badge ([1], [B], [E], [Y], [F8]).
function SteelWidgets.makeKeycap(parent: Instance, keyText: string, accent: Color3?, pos: UDim2?, zIndex: number?): TextLabel
	local w = if #keyText > 2 then 28 elseif #keyText > 1 then 22 else 17
	local cap = Instance.new("TextLabel")
	cap.Name = "HotkeyBadge"
	cap.Text = keyText
	cap.Font = Enum.Font.GothamBold
	cap.TextSize = if #keyText > 2 then 8 else 9
	cap.TextColor3 = if accent then accent:Lerp(Color3.new(1, 1, 1), 0.55) else C.TextMain
	cap.BackgroundColor3 = C.SteelDark
	cap.BackgroundTransparency = 0.24
	cap.BorderSizePixel = 0
	cap.Size = UDim2.fromOffset(w, 16)
	cap.Position = pos or UDim2.fromOffset(4, 4)
	cap.TextXAlignment = Enum.TextXAlignment.Center
	cap.TextYAlignment = Enum.TextYAlignment.Center
	cap.ZIndex = zIndex or 8
	UiTheme.addCorner(cap, 4)
	UiTheme.addStroke(cap, accent or C.PanelStroke, 1, 0.42)
	cap.Parent = parent
	return cap
end

-- Floating brushed-steel / smoked-glass badge pill (single-line safe).
function SteelWidgets.makeBadgePill(parent: Instance, text: string, accent: Color3?, size: UDim2, pos: UDim2?, zIndex: number?): (Frame, TextLabel, UIStroke)
	local col = accent or C.SlowMoCyan
	local z = zIndex or 2
	local pillId = CustomAssetIds.GetIcon("UiFrames", "SteelPill9Slice")
	local pillSlice = CustomAssetIds.UiFrameSlices.SteelPill9Slice
	local pill = UiTheme.makePanel(parent, size, pos, C.PillBg, if pillId then 1 else 0.48, 6)
	pill.ZIndex = z
	local stroke: UIStroke
	if pillId and pillSlice then
		local img = Instance.new("ImageLabel")
		img.Name = "PillSteel9Slice"
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Size = UDim2.fromScale(1, 1)
		img.Image = pillId
		img.ImageColor3 = Color3.new(1, 1, 1):Lerp(col, 0.22)
		img.ImageTransparency = 0.14
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = Rect.new(pillSlice[1], pillSlice[2], pillSlice[3], pillSlice[4])
		img.SliceScale = 0.34
		img.ZIndex = z
		img.Parent = pill
		stroke = Instance.new("UIStroke")
		stroke.Color = col
		stroke.Thickness = 1
		stroke.Transparency = 0.38
		stroke.Enabled = false
		stroke.Parent = pill
		stroke:GetPropertyChangedSignal("Color"):Connect(function()
			if img.Parent then img.ImageColor3 = Color3.new(1, 1, 1):Lerp(stroke.Color, 0.28) end
		end)
	else
		stroke = UiTheme.addStroke(pill, col, 1.0, 0.44)
	end
	local lbl = UiTheme.makeLabel(pill, text, 10, true, col:Lerp(Color3.new(1, 1, 1), 0.48))
	lbl.Size = UDim2.new(1, -10, 1, 0)
	lbl.Position = UDim2.fromOffset(5, 0)
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.TextWrapped = false
	lbl.TextScaled = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = z + 1
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize, tc.MaxTextSize, tc.Parent = 5, 10, lbl
	return pill, lbl, stroke
end

-- Segmented tactical gauge bar (clean translucent backing + subtle shade outline).
function SteelWidgets.makeSegmentedBar(
	parent: Instance,
	segments: number,
	fillColor: Color3,
	size: UDim2,
	pos: UDim2?,
	zIndex: number?
): { Root: Frame, Fill: Frame, SetRatio: (number, Color3?) -> () }
	local track = UiTheme.makePanel(parent, size, pos, C.SteelDark, 0.36, 3)
	track.ClipsDescendants = true
	if zIndex then track.ZIndex = zIndex end
	UiTheme.addStroke(track, C.SteelBright, 1, 0.56)

	local fill = UiTheme.makePanel(track, UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 0, 2)
	fill.Name = "Fill"
	fill.ZIndex = (zIndex or 2) + 1
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, fillColor:Lerp(Color3.new(1, 1, 1), 0.25)),
		ColorSequenceKeypoint.new(1, fillColor),
	})
	grad.Parent = fill

	local count = math.clamp(segments, 2, 16)
	for i = 1, count - 1 do
		local notch = Instance.new("Frame")
		notch.Name = "Seg_" .. tostring(i)
		notch.Size = UDim2.new(0, 2, 1, 0)
		notch.Position = UDim2.fromScale(i / count, 0)
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.BackgroundColor3 = C.SteelDark
		notch.BackgroundTransparency = 0.2
		notch.BorderSizePixel = 0
		notch.ZIndex = (zIndex or 2) + 2
		notch.Parent = track
	end

	local function setRatio(ratio: number, overrideColor: Color3?)
		fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
		if overrideColor then
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, overrideColor:Lerp(Color3.new(1, 1, 1), 0.25)),
				ColorSequenceKeypoint.new(1, overrideColor),
			})
		end
	end
	return { Root = track, Fill = fill, SetRatio = setRatio }
end

-- Compact horizontal stat meter with label, recessed track, and numeric readout.
function SteelWidgets.makeStatMeter(
	parent: Instance,
	label: string,
	valueText: string,
	ratio: number,
	fillColor: Color3,
	size: UDim2,
	pos: UDim2?,
	zIndex: number?
): Frame
	local row = UiTheme.makePanel(parent, size, pos, nil, 1)
	if zIndex then row.ZIndex = zIndex end
	local lbl = UiTheme.makeLabel(row, label, 9, true, C.TextMuted)
	lbl.Size = UDim2.fromOffset(30, 12)
	lbl.ZIndex = (zIndex or 2) + 1
	local val = UiTheme.makeLabel(row, valueText, 9, true, fillColor:Lerp(Color3.new(1, 1, 1), 0.3))
	val.AnchorPoint, val.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	val.Size, val.TextXAlignment = UDim2.fromOffset(32, 12), Enum.TextXAlignment.Right
	val.ZIndex = (zIndex or 2) + 1

	local track = UiTheme.makePanel(row, UDim2.new(1, -66, 0, 6), UDim2.new(0, 32, 0.5, -3), C.SteelDark, 0.22, 3)
	track.ClipsDescendants = true
	track.ZIndex = (zIndex or 2) + 1
	UiTheme.addStroke(track, C.PanelStroke, 1, 0.62)
	local fill = UiTheme.makePanel(track, UDim2.fromScale(math.clamp(ratio, 0.04, 1), 1), nil, fillColor, 0, 3)
	fill.ZIndex = (zIndex or 2) + 2
	return row
end

-- Machined brushed-steel 9-slice card (with sheer smoked-glass fallback).
function SteelWidgets.makeGlassCard(parent: Instance, size: UDim2, pos: UDim2?, accent: Color3?, radius: number?): (Frame, UIStroke)
	local col = accent or C.SteelBright
	local r = radius or 9
	local cardId = CustomAssetIds.GetIcon("UiFrames", "SteelCard9Slice")
	local rimId = CustomAssetIds.GetIcon("UiFrames", "SteelRimGlow9Slice")
	local cardSlice = CustomAssetIds.UiFrameSlices.SteelCard9Slice
	local rimSlice = CustomAssetIds.UiFrameSlices.SteelRimGlow9Slice

	if cardId and cardSlice then
		local card = UiTheme.makePanel(parent, size, pos, Color3.fromRGB(22, 28, 38), 1, r)
		local frameImg = Instance.new("ImageLabel")
		frameImg.Name = "CardSteel9Slice"
		frameImg.BackgroundTransparency = 1
		frameImg.BorderSizePixel = 0
		frameImg.Image = cardId
		frameImg.ImageTransparency = 0.10
		frameImg.ScaleType = Enum.ScaleType.Slice
		frameImg.SliceCenter = Rect.new(cardSlice[1], cardSlice[2], cardSlice[3], cardSlice[4])
		frameImg.SliceScale = 0.40
		frameImg.ZIndex = 0
		frameImg.Parent = card
		syncPaddingFullBleed(card, frameImg)

		local treadId = CustomAssetIds.GetIcon("UiFrames", "DiamondTreadTile")
		if treadId then
			local treadClip = Instance.new("Frame")
			treadClip.Name = "CardTreadClip"
			treadClip.BackgroundTransparency = 1
			treadClip.ClipsDescendants = true
			treadClip.ZIndex = 0
			treadClip.Parent = card
			syncPaddingFullBleed(card, treadClip)
			local tread = Instance.new("ImageLabel")
			tread.Name = "CardTreadOverlay"
			tread.BackgroundTransparency = 1
			tread.AnchorPoint = Vector2.new(0.5, 0.5)
			tread.Position = UDim2.fromScale(0.5, 0.5)
			tread.Size = UDim2.new(1, -12, 1, -12)
			tread.Image = treadId
			tread.ImageTransparency = 0.44
			tread.ScaleType = Enum.ScaleType.Tile
			tread.TileSize = UDim2.fromOffset(56, 56)
			tread.ZIndex = 0
			tread.Parent = treadClip
			UiTheme.addCorner(tread, math.max(3, r - 3))
		end

		local rimTrans = if accent and accent ~= C.PanelStroke then 0.34 else 0.56
		local rimImg: ImageLabel? = nil
		if rimId and rimSlice then
			local glow = Instance.new("ImageLabel")
			glow.Name = "CardRimGlow9Slice"
			glow.BackgroundTransparency = 1
			glow.BorderSizePixel = 0
			glow.Image = rimId
			glow.ImageColor3 = col
			glow.ImageTransparency = rimTrans
			glow.ScaleType = Enum.ScaleType.Slice
			glow.SliceCenter = Rect.new(rimSlice[1], rimSlice[2], rimSlice[3], rimSlice[4])
			glow.SliceScale = 0.40
			glow.ZIndex = 0
			glow.Parent = card
			syncPaddingFullBleed(card, glow)
			rimImg = glow
		end

		local stroke = Instance.new("UIStroke")
		stroke.Color = col
		stroke.Thickness = 1.0
		stroke.Transparency = rimTrans
		stroke.Enabled = false
		stroke.Parent = card
		if rimImg then
			local targetGlow = rimImg
			stroke:GetPropertyChangedSignal("Color"):Connect(function()
				if targetGlow.Parent then targetGlow.ImageColor3 = stroke.Color end
			end)
			stroke:GetPropertyChangedSignal("Transparency"):Connect(function()
				if targetGlow.Parent then targetGlow.ImageTransparency = stroke.Transparency end
			end)
		end
		return card, stroke
	end

	local card = UiTheme.makePanel(parent, size, pos, Color3.fromRGB(22, 28, 38), 0.36, r)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 50, 66)),
		ColorSequenceKeypoint.new(0.30, Color3.fromRGB(22, 29, 40)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 20, 28)),
	})
	grad.Parent = card

	local clip = Instance.new("Frame")
	clip.Name = "CardGridClip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = 0
	clip.Parent = card
	UiTheme.addCorner(clip, r)
	GlassFx.attachDiamondGrid(clip, col, 0.91, 5)

	local stroke = UiTheme.addStroke(card, col, 1.0, if accent and accent ~= C.PanelStroke then 0.42 else 0.58)
	return card, stroke
end

-- Graphic vector emblems for Fighter Special Moves so [5]-[8] & Dojo cards look like real game icons.
function SteelWidgets.makeMoveEmblem(parent: Instance, moveId: string, accent: Color3, sizePx: number?, zIndex: number?): Frame
	local px = sizePx or 30
	local z = zIndex or 6
	local root = Instance.new("Frame")
	root.Name = "MoveEmblem"
	root.Size = UDim2.fromOffset(px, px)
	root.BackgroundTransparency = 1
	root.ZIndex = z
	root.Parent = parent

	local function bar(w: number, h: number, x: number, y: number, rot: number, col: Color3, r: number?)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromScale(w, h)
		f.Position = UDim2.fromScale(x, y)
		f.Rotation = rot
		f.BackgroundColor3 = col
		f.BorderSizePixel = 0
		f.ZIndex = z + 1
		if r then UiTheme.addCorner(f, r) end
		f.Parent = root
		return f
	end

	local bright = accent:Lerp(Color3.new(1, 1, 1), 0.45)
	if moveId == "RisingUppercut" then
		bar(0.46, 0.14, 0.36, 0.30, -40, bright, 2)
		bar(0.46, 0.14, 0.64, 0.30, 40, bright, 2)
		bar(0.36, 0.12, 0.38, 0.52, -40, accent, 2)
		bar(0.36, 0.12, 0.62, 0.52, 40, accent, 2)
		bar(0.28, 0.34, 0.50, 0.74, 0, accent, 4)
	elseif moveId == "WhirlingVortex" then
		local outer = bar(0.84, 0.84, 0.5, 0.5, 0, accent, 99)
		outer.BackgroundTransparency = 0.82
		UiTheme.addStroke(outer, accent, 2, 0.1)
		local mid = bar(0.50, 0.50, 0.5, 0.5, 0, bright, 99)
		mid.BackgroundTransparency = 0.72
		UiTheme.addStroke(mid, bright, 1.8, 0.05)
		bar(0.70, 0.12, 0.5, 0.28, -22, bright, 3)
		bar(0.70, 0.12, 0.5, 0.72, -22, accent, 3)
	elseif moveId == "MeteorSlam" then
		local ring = bar(0.86, 0.34, 0.5, 0.76, 0, accent, 99)
		ring.BackgroundTransparency = 0.76
		UiTheme.addStroke(ring, accent, 1.8, 0.1)
		bar(0.20, 0.52, 0.5, 0.36, 0, bright, 3)
		bar(0.36, 0.13, 0.38, 0.56, 38, bright, 2)
		bar(0.36, 0.13, 0.62, 0.56, -38, bright, 2)
	elseif moveId == "PhantomBarrage" then
		bar(0.74, 0.12, 0.42, 0.34, -36, bright, 2)
		bar(0.82, 0.14, 0.50, 0.52, -36, accent, 2)
		bar(0.70, 0.12, 0.58, 0.70, -36, bright, 2)
	else
		bar(0.62, 0.62, 0.5, 0.5, 45, accent, 4)
		bar(0.34, 0.34, 0.5, 0.5, 45, bright, 3)
	end
	return root
end

-- Unified machined header bar for modals.
function SteelWidgets.makeModalHeader(
	parent: Instance,
	titleText: string,
	subtitleText: string?,
	accent: Color3,
	onClose: () -> (),
	heightPx: number?
): (Frame, TextLabel, TextButton)
	local h = heightPx or 46
	local bar = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, h), UDim2.fromOffset(0, 0), C.SteelDark, 0.38, 8)
	bar.Name = "ModalHeader"
	bar.ZIndex = 4
	UiTheme.addStroke(bar, C.SteelBright, 1, 0.56)

	local trim = UiTheme.makePanel(bar, UDim2.new(0, 3, 1, -12), UDim2.fromOffset(6, 6), accent, 0, 2)
	trim.ZIndex = 5

	local title = UiTheme.makeLabel(bar, string.upper(titleText), 17, true, C.TextMain)
	title.Name = "Title"
	title.Font = Enum.Font.GothamBlack
	title.Position = UDim2.fromOffset(18, if subtitleText then 4 else 0)
	title.Size = UDim2.new(1, -180, 0, if subtitleText then 22 else h)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 5

	if subtitleText and subtitleText ~= "" then
		local sub = UiTheme.makeLabel(bar, subtitleText, 10, true, accent:Lerp(C.TextMuted, 0.35))
		sub.Name = "Subtitle"
		sub.Position = UDim2.fromOffset(18, 25)
		sub.Size = UDim2.new(1, -180, 0, 15)
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		sub.ZIndex = 5
	end

	local closeBtn = UiTheme.makeButton(bar, "×", Color3.fromRGB(48, 32, 40), UDim2.fromOffset(34, 34), 20, 8)
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -6, 0.5, 0)
	closeBtn.TextColor3 = C.AccentRed
	closeBtn.ZIndex = 6
	local cStroke = closeBtn:FindFirstChildOfClass("UIStroke")
	if cStroke then cStroke.Color, cStroke.Transparency = C.AccentRed, 0.42 end
	closeBtn.Activated:Connect(onClose)

	return bar, title, closeBtn
end

return table.freeze(SteelWidgets)
