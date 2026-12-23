--!strict
-- Sleek Dark Glass + Vibrant Neon Icon Tiles with moving specular reflections and click water ripples.

local TweenService = game:GetService("TweenService")
local View = require(script.Parent.Parent.Physics.PresentationView)
local GlassFx = require(script.Parent.GlassFx)

local DockTile = {}
local KEY_COLORS: { [string]: Color3 } = {
	B = Color3.fromRGB(56, 178, 255),
	Y = Color3.fromRGB(255, 194, 58),
	C = Color3.fromRGB(168, 114, 255),
	M = Color3.fromRGB(255, 138, 56),
	G = Color3.fromRGB(48, 224, 190),
	F8 = Color3.fromRGB(255, 84, 142),
}
local INK = Color3.fromRGB(9, 13, 24)

local function round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function DockTile.flashSheen(btn: GuiObject)
	if not View.allowMotion(true) then return end
	local face = btn:FindFirstChild("GlassFace")
	local target: GuiObject = if face and face:IsA("GuiObject") then face else btn
	GlassFx.spawnRipple(target, Color3.fromRGB(120, 232, 255), 0.12)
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
		CornerRadius = 15,
		StrokeThickness = 1.8,
		Transparency = 0.14,
		SheenPeriod = 4.4,
		TintBottom = true,
	})

	-- Subtle bottom neon aura glow inside tile
	local aura = Instance.new("Frame")
	aura.Name = "NeonAura"
	aura.Size = UDim2.new(0.74, 0, 0, 3)
	aura.AnchorPoint = Vector2.new(0.5, 1)
	aura.Position = UDim2.new(0.5, 0, 1, -2)
	aura.BackgroundColor3 = base
	aura.BackgroundTransparency = 0.18
	aura.BorderSizePixel = 0
	aura.ZIndex = face.ZIndex + 2
	aura.Parent = face
	round(aura, 2)

	-- Soft neon circular glow behind icon so dark/detailed icons pop cleanly on dark glass
	local halo = Instance.new("Frame")
	halo.Name = "IconHalo"
	halo.AnchorPoint = Vector2.new(0.5, 0)
	halo.Size = UDim2.fromOffset(38, 38)
	halo.Position = UDim2.new(0.5, 0, 0, 6)
	halo.BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.35)
	halo.BackgroundTransparency = 0.78
	halo.BorderSizePixel = 0
	halo.ZIndex = face.ZIndex + 2
	halo.Parent = face
	local hCorner = Instance.new("UICorner")
	hCorner.CornerRadius = UDim.new(1, 0)
	hCorner.Parent = halo

	local icon = Instance.new("ImageLabel")
	icon.Name = "CustomIcon"
	icon.BackgroundTransparency = 1
	icon.Image = image or ""
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Size = UDim2.fromOffset(38, 38)
	icon.Position = UDim2.new(0.5, 0, 0, 6)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = face.ZIndex + 3
	icon.Parent = face

	local label = Instance.new("TextLabel")
	label.Name = "TileTitle"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -6, 0, 16)
	label.Position = UDim2.new(0, 3, 1, -20)
	label.Text = string.upper(title)
	label.Font = Enum.Font.GothamBold
	label.TextSize = if #title > 6 then 9 else 10
	label.TextColor3 = Color3.fromRGB(238, 246, 255)
	label.TextStrokeColor3 = INK
	label.TextStrokeTransparency = 0.55
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = face.ZIndex + 4
	label.Parent = face

	if key ~= "" then
		local badgeW = if #key > 1 then 24 else 18
		local badge = Instance.new("TextLabel")
		badge.Name = "HotkeyBadge"
		badge.Text = key
		badge.Font = Enum.Font.GothamBold
		badge.TextColor3 = base:Lerp(Color3.new(1, 1, 1), 0.35)
		badge.BackgroundColor3 = INK
		badge.BackgroundTransparency = 0.08
		badge.TextSize = 10
		badge.Size = UDim2.fromOffset(badgeW, 17)
		badge.Position = UDim2.new(1, -(badgeW - 3), 0, -4)
		badge.ZIndex = face.ZIndex + 6
		badge.Parent = btn
		round(badge, 5)
		local bStroke = Instance.new("UIStroke")
		bStroke.Color = base
		bStroke.Thickness = 1.1
		bStroke.Transparency = 0.35
		bStroke.Parent = badge
	end

	local scale = Instance.new("UIScale")
	scale.Parent = face
	local function pulse(value: number)
		if not View.allowMotion(true) then scale.Scale = 1; return end
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = value }):Play()
	end
	btn.MouseEnter:Connect(function()
		pulse(1.06)
		GlassFx.spawnRipple(face, base, 0.22)
	end)
	btn.MouseButton1Down:Connect(function()
		pulse(0.93)
		GlassFx.spawnRipple(face, base:Lerp(Color3.new(1, 1, 1), 0.4), 0.12)
	end)
	btn.MouseButton1Up:Connect(function() pulse(1.02) end)
	btn.MouseLeave:Connect(function() pulse(1) end)
	return stroke
end

return DockTile
