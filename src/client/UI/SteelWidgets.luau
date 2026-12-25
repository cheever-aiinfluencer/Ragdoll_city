--!strict
-- Reusable machined grey-steel + layered glass UI primitives (keycaps, badges, segmented meters, modal headers, move emblems).

local UiTheme = require(script.Parent.UiTheme)
local C = UiTheme.Colors

local SteelWidgets = {}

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
	cap.BackgroundTransparency = 0.08
	cap.BorderSizePixel = 0
	cap.Size = UDim2.fromOffset(w, 16)
	cap.Position = pos or UDim2.fromOffset(4, 4)
	cap.TextXAlignment = Enum.TextXAlignment.Center
	cap.TextYAlignment = Enum.TextYAlignment.Center
	cap.ZIndex = zIndex or 8
	UiTheme.addCorner(cap, 4)
	UiTheme.addStroke(cap, accent or C.PanelStroke, 1, 0.35)
	cap.Parent = parent
	return cap
end

-- Floating translucent steel-glass badge pill (PERK, TIER 2, HEAT STAGE, PASSIVE).
function SteelWidgets.makeBadgePill(parent: Instance, text: string, accent: Color3?, size: UDim2, pos: UDim2?, zIndex: number?): (Frame, TextLabel, UIStroke)
	local col = accent or C.SlowMoCyan
	local pill = UiTheme.makePanel(parent, size, pos, C.PillBg, 0.28, 100)
	if zIndex then pill.ZIndex = zIndex end
	local stroke = UiTheme.addStroke(pill, col, 1.1, 0.32)
	local lbl = UiTheme.makeLabel(pill, text, 10, true, col:Lerp(Color3.new(1, 1, 1), 0.45))
	lbl.Size = UDim2.new(1, -10, 1, 0)
	lbl.Position = UDim2.fromOffset(5, 0)
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.TextScaled = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = (zIndex or 2) + 1
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize, tc.MaxTextSize, tc.Parent = 5, 11, lbl
	return pill, lbl, stroke
end

-- Segmented tactical gauge bar (inspired by street-brawler HP / heat bars).
function SteelWidgets.makeSegmentedBar(
	parent: Instance,
	segments: number,
	fillColor: Color3,
	size: UDim2,
	pos: UDim2?,
	zIndex: number?
): { Root: Frame, Fill: Frame, SetRatio: (number, Color3?) -> () }
	local track = UiTheme.makePanel(parent, size, pos, C.SteelDark, 0.14, 4)
	track.ClipsDescendants = true
	if zIndex then track.ZIndex = zIndex end
	UiTheme.addStroke(track, C.PanelStroke, 1, 0.45)

	local fill = UiTheme.makePanel(track, UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 0, 3)
	fill.Name = "Fill"
	fill.ZIndex = (zIndex or 2) + 1
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, fillColor:Lerp(Color3.new(1, 1, 1), 0.25)),
		ColorSequenceKeypoint.new(1, fillColor),
	})
	grad.Parent = fill

	-- Machined divider notches over the fill to create crisp segmented cells
	local count = math.clamp(segments, 2, 16)
	for i = 1, count - 1 do
		local notch = Instance.new("Frame")
		notch.Name = "Seg_" .. tostring(i)
		notch.Size = UDim2.new(0, 2, 1, 0)
		notch.Position = UDim2.fromScale(i / count, 0)
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.BackgroundColor3 = C.SteelDark
		notch.BackgroundTransparency = 0.15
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

	local track = UiTheme.makePanel(row, UDim2.new(1, -66, 0, 6), UDim2.new(0, 32, 0.5, -3), C.SteelDark, 0.12, 3)
	track.ClipsDescendants = true
	track.ZIndex = (zIndex or 2) + 1
	UiTheme.addStroke(track, C.PanelStroke, 1, 0.6)
	local fill = UiTheme.makePanel(track, UDim2.fromScale(math.clamp(ratio, 0.04, 1), 1), nil, fillColor, 0, 3)
	fill.ZIndex = (zIndex or 2) + 2
	return row
end

-- Sleek recessed steel-glass tile/card container with subtle top sheen & accent hairline.
function SteelWidgets.makeGlassCard(parent: Instance, size: UDim2, pos: UDim2?, accent: Color3?, radius: number?): (Frame, UIStroke)
	local card = UiTheme.makePanel(parent, size, pos, C.PanelLight, 0.24, radius or 10)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 58, 74)),
		ColorSequenceKeypoint.new(0.28, Color3.fromRGB(30, 37, 48)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 25, 34)),
	})
	grad.Parent = card
	local stroke = UiTheme.addStroke(card, accent or C.PanelStroke, 1.2, 0.36)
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
		-- Rising double chevron + uppercut fist core
		bar(0.46, 0.14, 0.36, 0.30, -40, bright, 2)
		bar(0.46, 0.14, 0.64, 0.30, 40, bright, 2)
		bar(0.36, 0.12, 0.38, 0.52, -40, accent, 2)
		bar(0.36, 0.12, 0.62, 0.52, 40, accent, 2)
		bar(0.28, 0.34, 0.50, 0.74, 0, accent, 4)
	elseif moveId == "WhirlingVortex" then
		-- Concentric cyclone rings + angled wind arcs
		local outer = bar(0.84, 0.84, 0.5, 0.5, 0, accent, 99)
		outer.BackgroundTransparency = 0.82
		UiTheme.addStroke(outer, accent, 2, 0.1)
		local mid = bar(0.50, 0.50, 0.5, 0.5, 0, bright, 99)
		mid.BackgroundTransparency = 0.72
		UiTheme.addStroke(mid, bright, 1.8, 0.05)
		bar(0.70, 0.12, 0.5, 0.28, -22, bright, 3)
		bar(0.70, 0.12, 0.5, 0.72, -22, accent, 3)
	elseif moveId == "MeteorSlam" then
		-- Heavy impact shockwave rings + downward strike bolt
		local ring = bar(0.86, 0.34, 0.5, 0.76, 0, accent, 99)
		ring.BackgroundTransparency = 0.76
		UiTheme.addStroke(ring, accent, 1.8, 0.1)
		bar(0.20, 0.52, 0.5, 0.36, 0, bright, 3)
		bar(0.36, 0.13, 0.38, 0.56, 38, bright, 2)
		bar(0.36, 0.13, 0.62, 0.56, -38, bright, 2)
	elseif moveId == "PhantomBarrage" then
		-- Triple diagonal anime speed-slash blades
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
	local bar = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, h), UDim2.fromOffset(0, 0), C.SteelDark, 0.28, 10)
	bar.Name = "ModalHeader"
	bar.ZIndex = 4
	UiTheme.addStroke(bar, C.PanelStroke, 1, 0.48)

	local trim = UiTheme.makePanel(bar, UDim2.new(0, 4, 1, -12), UDim2.fromOffset(6, 6), accent, 0, 2)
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
	if cStroke then cStroke.Color, cStroke.Transparency = C.AccentRed, 0.35 end
	closeBtn.Activated:Connect(onClose)

	return bar, title, closeBtn
end

return table.freeze(SteelWidgets)
