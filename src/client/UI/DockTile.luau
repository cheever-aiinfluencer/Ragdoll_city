--!strict
-- Machined Grey-Steel + Translucent Glass Icon Rail Tiles with top-left keycaps and tactile hover/click ripples.

local TweenService = game:GetService("TweenService")
local View = require(script.Parent.Parent.Physics.PresentationView)
local GlassFx = require(script.Parent.GlassFx)
local SteelWidgets = require(script.Parent.SteelWidgets)

local DockTile = {}
local KEY_COLORS: { [string]: Color3 } = {
	B = Color3.fromRGB(34, 232, 210),
	Y = Color3.fromRGB(246, 192, 66),
	C = Color3.fromRGB(98, 178, 255),
	F2 = Color3.fromRGB(34, 232, 210),
	F3 = Color3.fromRGB(168, 122, 255),
	F4 = Color3.fromRGB(246, 192, 66),
	M = Color3.fromRGB(248, 148, 66),
	G = Color3.fromRGB(162, 134, 255),
	F8 = Color3.fromRGB(240, 82, 102),
}
local INK = Color3.fromRGB(12, 16, 22)

local function round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function DockTile.flashSheen(btn: GuiObject)
	if not View.allowMotion(true) then return end
	local face = btn:FindFirstChild("GlassFace")
	local target: GuiObject = if face and face:IsA("GuiObject") then face else btn
	GlassFx.spawnRipple(target, Color3.fromRGB(34, 232, 210), 0.14)
end

function DockTile.decorate(btn: TextButton, image: string?, key: string, title: string, accent: Color3): UIStroke
	local base = KEY_COLORS[key] or accent
	local face = Instance.new("Frame")
	face.Name = "GlassFace"
	face.Size = UDim2.fromScale(1, 1)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.ZIndex = btn.ZIndex + 1
	face.Parent = btn

	local stroke = GlassFx.attachGlass(face, base, {
		CornerRadius = 9,
		FrameKind = "Card",
		SliceScale = 0.34,
		ImageTransparency = 0.12,
		RimTransparency = 0.30,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.50,
		Transparency = 0.54,
		DiamondGrid = true,
		GridAlpha = 0.90,
		SheenPeriod = 5.8,
		TintBottom = true,
	})

	-- Recessed frosted glass icon backplate inside the steel tile
	local well = Instance.new("Frame")
	well.Name = "IconWell"
	well.AnchorPoint = Vector2.new(0.5, 0)
	well.Size = UDim2.fromOffset(38, 38)
	well.Position = UDim2.new(0.5, 0, 0, 6)
	well.BackgroundColor3 = Color3.fromRGB(14, 19, 26)
	well.BackgroundTransparency = 0.34
	well.BorderSizePixel = 0
	well.ZIndex = face.ZIndex + 1
	well.Parent = face
	round(well, 8)
	local wStroke = Instance.new("UIStroke")
	wStroke.Color = base:Lerp(Color3.fromRGB(148, 168, 194), 0.55)
	wStroke.Thickness = 1
	wStroke.Transparency = 0.55
	wStroke.Parent = well

	local icon = Instance.new("ImageLabel")
	icon.Name = "CustomIcon"
	icon.BackgroundTransparency = 1
	icon.Image = image or ""
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(32, 32)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = well.ZIndex + 1
	icon.Parent = well

	-- Subtle bottom steel status indicator strip
	local aura = Instance.new("Frame")
	aura.Name = "NeonAura"
	aura.Size = UDim2.new(0.56, 0, 0, 2)
	aura.AnchorPoint = Vector2.new(0.5, 1)
	aura.Position = UDim2.new(0.5, 0, 1, -2)
	aura.BackgroundColor3 = base
	aura.BackgroundTransparency = 0.16
	aura.BorderSizePixel = 0
	aura.ZIndex = face.ZIndex + 2
	aura.Parent = face
	round(aura, 2)

	local label = Instance.new("TextLabel")
	label.Name = "TileTitle"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -6, 0, 15)
	label.Position = UDim2.new(0, 3, 1, -19)
	label.Text = string.upper(title)
	label.Font = Enum.Font.GothamBold
	label.TextSize = if #title > 6 then 8 else 9
	label.TextColor3 = Color3.fromRGB(234, 242, 252)
	label.TextStrokeColor3 = INK
	label.TextStrokeTransparency = 0.45
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = face.ZIndex + 3
	label.Parent = face

	if key ~= "" then
		local cap = SteelWidgets.makeKeycap(btn, key, base, UDim2.fromOffset(-3, -3), face.ZIndex + 6)
		cap.Name = "HotkeyBadge"
	end

	local scale = Instance.new("UIScale")
	scale.Parent = face
	local function pulse(value: number)
		if not View.allowMotion(true) then scale.Scale = 1; return end
		TweenService:Create(scale, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = value }):Play()
	end
	btn.MouseEnter:Connect(function()
		pulse(1.05)
		GlassFx.spawnRipple(face, base, 0.22)
	end)
	btn.MouseButton1Down:Connect(function()
		pulse(0.94)
		GlassFx.spawnRipple(face, base:Lerp(Color3.new(1, 1, 1), 0.35), 0.14)
	end)
	btn.MouseButton1Up:Connect(function() pulse(1.02) end)
	btn.MouseLeave:Connect(function() pulse(1) end)
	return stroke
end

return DockTile
