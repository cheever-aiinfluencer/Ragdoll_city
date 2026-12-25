--!strict
-- Machined Grey-Steel Tactical Circular Radar Minimap & Wanted Threat Banner.

local Workspace = game:GetService("Workspace")
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
local GlassFx = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("GlassFx"))
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets"))

export type RadarUiRefs = {
	RadarFrame: Frame,
	NorthLabel: TextLabel,
	WantedBanner: Frame,
	WantedLabel: TextLabel,
	WantedStroke: UIStroke,
}

local C = UiTheme.Colors
local COLORS = table.freeze({
	RadarBg = Color3.fromRGB(16, 22, 30),
	RadarRing = Color3.fromRGB(116, 138, 166),
	PlayerArrow = Color3.fromRGB(34, 232, 210),
	LabCyan = Color3.fromRGB(34, 232, 210),
	CopBlue = Color3.fromRGB(68, 162, 255),
	CopRed = Color3.fromRGB(240, 82, 102),
	VehicleYellow = Color3.fromRGB(246, 198, 66),
	CrateGreen = Color3.fromRGB(58, 228, 154),
	DummyGray = Color3.fromRGB(186, 198, 216),
	BannerBg = Color3.fromRGB(24, 18, 24),
	StarGold = Color3.fromRGB(246, 192, 66),
})

local RadarUiBuilder = {}
RadarUiBuilder.Colors = COLORS
RadarUiBuilder.RADAR_SIZE = 136
RadarUiBuilder.RADAR_RADIUS_PX = 52

local function attachScale(panel: GuiObject, conns: { RBXScriptConnection })
	local sc = Instance.new("UIScale")
	sc.Parent = panel
	local function refresh()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		sc.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.68, 1.08)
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
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	f.Parent = parent
	return f
end

function RadarUiBuilder.build(gui: ScreenGui, conns: { RBXScriptConnection }): RadarUiRefs
	local radar = makeCircle(gui, RadarUiBuilder.RADAR_SIZE, COLORS.RadarRing, 1.4, 0.42)
	radar.Name = "CircularRadar"
	radar.AnchorPoint = Vector2.new(0, 1)
	radar.Position = UDim2.new(0, 14, 1, -14)
	radar.BackgroundColor3 = COLORS.RadarBg
	radar.BackgroundTransparency = 0.48
	radar.ClipsDescendants = true
	attachScale(radar, conns)

	local bezel = SteelWidgets.makeHeroPlate(radar, "HudRadarBezel", 0, Color3.new(1, 1, 1), 0.04)
	if bezel then
		radar.BackgroundTransparency = 1
		local outerStroke = radar:FindFirstChildOfClass("UIStroke")
		if outerStroke then outerStroke.Enabled = false end
	else
		local radGrad = Instance.new("UIGradient")
		radGrad.Rotation = 90
		radGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 40, 54)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(16, 22, 31)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 22, 30)),
		})
		radGrad.Parent = radar

		local gridClip = Instance.new("Frame")
		gridClip.Name = "RadarGridClip"
		gridClip.Size = UDim2.fromScale(1, 1)
		gridClip.BackgroundTransparency = 1
		gridClip.ClipsDescendants = true
		gridClip.ZIndex = 0
		gridClip.Parent = radar
		UiTheme.addCorner(gridClip, 999)
		GlassFx.attachDiamondGrid(gridClip, COLORS.LabCyan, 0.88, 6)

		local cyanRim = makeCircle(radar, RadarUiBuilder.RADAR_SIZE - 8, COLORS.LabCyan, 1.0, 0.56)
		cyanRim.AnchorPoint, cyanRim.Position, cyanRim.BackgroundTransparency = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 1
	end

	local inner = makeCircle(radar, 68, COLORS.LabCyan, 1.0, 0.80)
	inner.AnchorPoint, inner.Position, inner.BackgroundTransparency, inner.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 1, 2

	local hLine = Instance.new("Frame")
	hLine.AnchorPoint, hLine.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	hLine.Size, hLine.BackgroundColor3, hLine.BackgroundTransparency, hLine.BorderSizePixel, hLine.ZIndex = UDim2.new(0.76, 0, 0, 1), COLORS.LabCyan, 0.84, 0, 2
	hLine.Parent = radar

	local vLine = Instance.new("Frame")
	vLine.AnchorPoint, vLine.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	vLine.Size, vLine.BackgroundColor3, vLine.BackgroundTransparency, vLine.BorderSizePixel, vLine.ZIndex = UDim2.new(0, 1, 0.76, 0), COLORS.LabCyan, 0.84, 0, 2
	vLine.Parent = radar

	local arrow = Instance.new("TextLabel")
	arrow.Name = "PlayerArrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(18, 18)
	arrow.BackgroundTransparency = 1
	arrow.Font = Enum.Font.GothamBlack
	arrow.Text = "▲"
	arrow.TextSize = 14
	arrow.TextColor3 = COLORS.PlayerArrow
	arrow.TextStrokeColor3 = C.SteelDark
	arrow.TextStrokeTransparency = 0.2
	arrow.ZIndex = 6
	arrow.Parent = radar

	local north = Instance.new("TextLabel")
	north.Name = "NorthMarker"
	north.AnchorPoint = Vector2.new(0.5, 0.5)
	north.Position = UDim2.new(0.5, 0, 0.5, -53)
	north.Size = UDim2.fromOffset(16, 16)
	north.BackgroundColor3 = C.SteelDark
	north.BackgroundTransparency = 0.1
	north.Font = Enum.Font.GothamBlack
	north.Text = "N"
	north.TextSize = 9
	north.TextColor3 = COLORS.LabCyan
	north.ZIndex = 7
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(1, 0)
	nc.Parent = north
	UiTheme.addStroke(north, COLORS.LabCyan, 1, 0.4)
	north.Parent = radar

	-- Chamfered steel Wanted Threat banner positioned cleanly right of TopLeftStatus
	local banner, bLbl, bStroke = SteelWidgets.makeBadgePill(gui, "", COLORS.CopRed, UDim2.fromOffset(176, 24), UDim2.fromOffset(250, 12), 8)
	banner.Name, banner.Visible = "WantedThreatBanner", false
	bLbl.TextColor3 = Color3.fromRGB(255, 206, 174)
	attachScale(banner, conns)
	local bannerScale = banner:FindFirstChildOfClass("UIScale")
	local function updateBannerPos()
		local s = if bannerScale then bannerScale.Scale else 1
		banner.Position = UDim2.fromOffset(math.round(16 + 232 * s), 12)
	end
	updateBannerPos()
	if bannerScale then
		table.insert(conns, bannerScale:GetPropertyChangedSignal("Scale"):Connect(updateBannerPos))
	end

	return {
		RadarFrame = radar,
		NorthLabel = north,
		WantedBanner = banner,
		WantedLabel = bLbl,
		WantedStroke = bStroke,
	}
end

return RadarUiBuilder
