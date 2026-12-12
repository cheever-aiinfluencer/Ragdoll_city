--!strict
-- UI builder for the bottom-left Circular GTA Radar Minimap and Top-Left Wanted Threat Banner.

local Workspace = game:GetService("Workspace")

export type RadarUiRefs = {
	RadarFrame: Frame,
	NorthLabel: TextLabel,
	WantedBanner: Frame,
	WantedLabel: TextLabel,
	WantedStroke: UIStroke,
}

local COLORS = table.freeze({
	RadarBg = Color3.fromRGB(16, 22, 32),
	RadarRing = Color3.fromRGB(64, 86, 118),
	PlayerArrow = Color3.fromRGB(245, 250, 255),
	LabCyan = Color3.fromRGB(56, 208, 255),
	CopBlue = Color3.fromRGB(58, 148, 255),
	CopRed = Color3.fromRGB(245, 58, 72),
	VehicleYellow = Color3.fromRGB(255, 214, 64),
	CrateGreen = Color3.fromRGB(68, 245, 118),
	DummyGray = Color3.fromRGB(190, 202, 220),
	BannerBg = Color3.fromRGB(24, 18, 28),
	StarGold = Color3.fromRGB(255, 202, 58),
})

local RadarUiBuilder = {}
RadarUiBuilder.Colors = COLORS
RadarUiBuilder.RADAR_SIZE = 124
RadarUiBuilder.RADAR_RADIUS_PX = 53

local function attachScale(panel: GuiObject, conns: { RBXScriptConnection })
	local sc = Instance.new("UIScale")
	sc.Parent = panel
	local function refresh()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		sc.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.68, 1.1)
	end
	refresh()
	local cam = Workspace.CurrentCamera
	if cam then
		table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh))
	end
end

local function makeCircle(parent: Instance, sizePx: number, strokeColor: Color3, thick: number, strokeTrans: number): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(sizePx, sizePx)
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = strokeColor
	s.Thickness = thick
	s.Transparency = strokeTrans
	s.Parent = f
	f.Parent = parent
	return f
end

function RadarUiBuilder.build(gui: ScreenGui, conns: { RBXScriptConnection }): RadarUiRefs
	local radar = makeCircle(gui, RadarUiBuilder.RADAR_SIZE, COLORS.RadarRing, 2, 0.15)
	radar.Name = "CircularRadar"
	radar.AnchorPoint = Vector2.new(0, 1)
	radar.Position = UDim2.new(0, 16, 1, -16)
	radar.BackgroundColor3 = COLORS.RadarBg
	radar.BackgroundTransparency = 0.1
	radar.ClipsDescendants = true
	attachScale(radar, conns)

	local inner = makeCircle(radar, 64, COLORS.RadarRing, 1, 0.65)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.BackgroundTransparency = 1

	local arrow = Instance.new("TextLabel")
	arrow.Name = "PlayerArrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(16, 16)
	arrow.BackgroundTransparency = 1
	arrow.Font = Enum.Font.GothamBold
	arrow.Text = "▲"
	arrow.TextSize = 13
	arrow.TextColor3 = COLORS.PlayerArrow
	arrow.ZIndex = 6
	arrow.Parent = radar

	local north = Instance.new("TextLabel")
	north.Name = "NorthMarker"
	north.AnchorPoint = Vector2.new(0.5, 0.5)
	north.Position = UDim2.new(0.5, 0, 0.5, -52)
	north.Size = UDim2.fromOffset(14, 14)
	north.BackgroundColor3 = COLORS.RadarBg
	north.BackgroundTransparency = 0.25
	north.Font = Enum.Font.GothamBold
	north.Text = "N"
	north.TextSize = 9
	north.TextColor3 = COLORS.LabCyan
	north.ZIndex = 7
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(1, 0)
	nc.Parent = north
	north.Parent = radar

	-- Wanted Threat Banner cleanly right below the 5 Wanted Stars (scales Y with viewport so it never hits LeftActionDock)
	local banner = Instance.new("Frame")
	banner.Name = "WantedThreatBanner"
	banner.Position = UDim2.fromOffset(12, 80)
	banner.Size = UDim2.fromOffset(212, 24)
	banner.BackgroundColor3 = COLORS.BannerBg
	banner.BackgroundTransparency = 0.08
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = gui
	attachScale(banner, conns)
	local bannerScale = banner:FindFirstChildOfClass("UIScale")
	local function updateBannerY()
		local s = if bannerScale then bannerScale.Scale else 1
		banner.Position = UDim2.fromOffset(12, math.round(10 + 70 * s))
	end
	updateBannerY()
	if bannerScale then
		table.insert(conns, bannerScale:GetPropertyChangedSignal("Scale"):Connect(updateBannerY))
	end

	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 7)
	bc.Parent = banner

	local bStroke = Instance.new("UIStroke")
	bStroke.Color = COLORS.CopRed
	bStroke.Thickness = 1.5
	bStroke.Transparency = 0.1
	bStroke.Parent = banner

	local bLbl = Instance.new("TextLabel")
	bLbl.BackgroundTransparency = 1
	bLbl.Size = UDim2.fromScale(1, 1)
	bLbl.Font = Enum.Font.GothamBold
	bLbl.Text = ""
	bLbl.TextSize = 11
	bLbl.TextColor3 = COLORS.StarGold
	bLbl.TextXAlignment = Enum.TextXAlignment.Center
	bLbl.Parent = banner

	return {
		RadarFrame = radar,
		NorthLabel = north,
		WantedBanner = banner,
		WantedLabel = bLbl,
		WantedStroke = bStroke,
	}
end

return RadarUiBuilder
