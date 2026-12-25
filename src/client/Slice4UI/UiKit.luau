--!strict
-- Machined Grey-Steel & Cyan Bio-Lab UI primitives for Slice 4 Alchemy/Codex/Scan terminal.

local UiKit = {}

UiKit.Theme = table.freeze({
	BgPanel = Color3.fromRGB(22, 28, 37),
	BgCard = Color3.fromRGB(34, 42, 54),
	BgCardDim = Color3.fromRGB(24, 30, 40),
	BgSlot = Color3.fromRGB(14, 18, 25),
	StrokeMuted = Color3.fromRGB(84, 100, 124),
	SteelBright = Color3.fromRGB(150, 168, 194),
	NeonPurple = Color3.fromRGB(168, 122, 255),
	NeonCyan = Color3.fromRGB(34, 232, 210),
	NeonGreen = Color3.fromRGB(58, 228, 154),
	NeonAmber = Color3.fromRGB(246, 192, 66),
	NeonRed = Color3.fromRGB(240, 82, 102),
	NeonGold = Color3.fromRGB(246, 192, 66),
	TextBright = Color3.fromRGB(242, 246, 252),
	TextSoft = Color3.fromRGB(178, 192, 212),
	TextMuted = Color3.fromRGB(142, 158, 182),
})

function UiKit.Corner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

function UiKit.Stroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1.2
	s.Transparency = transparency or 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UiKit.Padding(parent: Instance, top: number, right: number, bottom: number, left: number): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top)
	p.PaddingRight = UDim.new(0, right)
	p.PaddingBottom = UDim.new(0, bottom)
	p.PaddingLeft = UDim.new(0, left)
	p.Parent = parent
	return p
end

function UiKit.Frame(parent: Instance, name: string, size: UDim2, pos: UDim2, bg: Color3?, bgTrans: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bg or UiKit.Theme.BgCard
	f.BackgroundTransparency = if bgTrans ~= nil then bgTrans else 0.18
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

function UiKit.Label(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	pos: UDim2,
	textSize: number,
	color: Color3?,
	font: Enum.Font?,
	alignX: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Text = text
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.TextColor3 = color or UiKit.Theme.TextBright
	l.TextSize = textSize
	l.Font = font or Enum.Font.GothamMedium
	l.TextXAlignment = alignX or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

function UiKit.Button(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	pos: UDim2,
	bg: Color3,
	textSize: number,
	textColor: Color3?
): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = text
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = textSize
	b.TextColor3 = textColor or UiKit.Theme.TextBright
	b.Parent = parent
	return b
end

return table.freeze(UiKit)
