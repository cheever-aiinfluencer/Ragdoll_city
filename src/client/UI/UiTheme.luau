--!strict
-- Shared Machined Grey-Steel + Layered Glass visual tokens & lightweight UI constructors.

local Workspace = game:GetService("Workspace")

local UiTheme = {}

UiTheme.Colors = table.freeze({
	PanelBg = Color3.fromRGB(24, 30, 39),
	PillBg = Color3.fromRGB(15, 20, 27),
	PanelLight = Color3.fromRGB(36, 44, 56),
	PanelStroke = Color3.fromRGB(108, 126, 152),
	SteelBright = Color3.fromRGB(156, 174, 198),
	SteelDark = Color3.fromRGB(14, 18, 25),
	TextMain = Color3.fromRGB(242, 246, 252),
	TextMuted = Color3.fromRGB(154, 169, 191),
	CashGreen = Color3.fromRGB(58, 228, 154),
	StarLit = Color3.fromRGB(246, 194, 66),
	StarDim = Color3.fromRGB(64, 76, 94),
	SlowMoCyan = Color3.fromRGB(34, 232, 210),
	AccentOrange = Color3.fromRGB(248, 142, 62),
	AccentRed = Color3.fromRGB(240, 82, 102),
	AccentBlue = Color3.fromRGB(72, 174, 255),
	AccentPurple = Color3.fromRGB(168, 122, 255),
	AccentGold = Color3.fromRGB(246, 192, 66),
	AccentPink = Color3.fromRGB(248, 92, 148),
	AccentMint = Color3.fromRGB(46, 228, 192),
	ToastInfo = Color3.fromRGB(36, 122, 212),
	ToastReward = Color3.fromRGB(38, 176, 114),
	ToastAlert = Color3.fromRGB(218, 66, 86),
})

function UiTheme.applyGlass(host: GuiObject, accent: Color3?, opts: { [string]: any }?): UIStroke
	return require(script.Parent.GlassFx).attachGlass(host, accent or UiTheme.Colors.SlowMoCyan, opts)
end

function UiTheme.spawnRipple(host: GuiObject, accent: Color3?)
	require(script.Parent.GlassFx).spawnRipple(host, accent)
end

function UiTheme.addCorner(parent: GuiObject, radiusPx: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radiusPx)
	c.Parent = parent
end

function UiTheme.addStroke(parent: GuiObject, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UiTheme.Colors.PanelStroke
	s.Thickness = thickness or 1.3
	s.Transparency = transparency or 0.28
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UiTheme.addPadding(parent: GuiObject, hPx: number, vPx: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, hPx)
	p.PaddingRight = UDim.new(0, hPx)
	p.PaddingTop = UDim.new(0, vPx)
	p.PaddingBottom = UDim.new(0, vPx)
	p.Parent = parent
end

function UiTheme.makeLabel(parent: Instance, text: string, textSize: number, bold: boolean?, color: Color3?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = color or UiTheme.Colors.TextMain
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Parent = parent
	return lbl
end

function UiTheme.makeButton(parent: Instance, text: string, bg: Color3, size: UDim2, textSize: number?, radius: number?): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.BackgroundColor3 = bg
	btn.AutoButtonColor = true
	btn.Font = Enum.Font.GothamBold
	btn.Text = text
	btn.TextSize = textSize or 13
	btn.TextColor3 = UiTheme.Colors.TextMain
	btn.BorderSizePixel = 0
	UiTheme.addCorner(btn, radius or 8)
	UiTheme.addStroke(btn, UiTheme.Colors.SteelBright, 1.1, 0.58)
	btn.Parent = parent
	return btn
end

function UiTheme.makePanel(parent: Instance, size: UDim2, pos: UDim2?, bg: Color3?, transparency: number?, radius: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	if pos then f.Position = pos end
	f.BackgroundColor3 = bg or UiTheme.Colors.PanelBg
	f.BackgroundTransparency = if transparency ~= nil then transparency else 0.16
	f.BorderSizePixel = 0
	if radius and radius > 0 then UiTheme.addCorner(f, radius) end
	f.Parent = parent
	return f
end

function UiTheme.makePill(parent: Instance, size: UDim2, pos: UDim2?, hPad: number?, vPad: number?): Frame
	local pill = UiTheme.makePanel(parent, size, pos, UiTheme.Colors.PillBg, 0.26)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	UiTheme.addStroke(pill, UiTheme.Colors.SteelBright, 1.1, 0.52)
	UiTheme.addPadding(pill, hPad or 12, vPad or 4)
	return pill
end

function UiTheme.makeIcon(parent: Instance, imageId: string, size: UDim2, pos: UDim2?, zIndex: number?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = imageId
	img.ScaleType = Enum.ScaleType.Fit
	img.Size = size
	if pos then img.Position = pos end
	if zIndex then img.ZIndex = zIndex end
	img.Parent = parent
	return img
end

function UiTheme.attachButtonIcon(btn: TextButton, imageId: string?, iconPx: number?): ImageLabel?
	if not imageId then return nil end
	local px = iconPx or 18
	local pad = btn:FindFirstChildOfClass("UIPadding")
	if not pad then
		pad = Instance.new("UIPadding")
		pad.Parent = btn
	end
	pad.PaddingLeft = UDim.new(0, px + 6)
	pad.PaddingRight = UDim.new(0, 4)
	local icon = UiTheme.makeIcon(btn, imageId, UDim2.fromOffset(px, px), UDim2.new(0, -(px + 2), 0.5, 0), btn.ZIndex + 1)
	icon.Name = "CustomIcon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	return icon
end

function UiTheme.makeIconTile(
	parent: Instance,
	name: string,
	imageId: string?,
	accentColor: Color3,
	_sizePx: number?,
	hotkey: string?,
	tooltipText: string?,
	fallbackText: string?
): (TextButton, UIStroke)
	local btn = Instance.new("TextButton")
	btn.Name, btn.Text, btn.AutoButtonColor = name, "", false
	btn.Size, btn.BackgroundTransparency = UDim2.fromOffset(66, 66), 1
	btn.Parent = parent
	local stroke = require(script.Parent.DockTile).decorate(btn, imageId, hotkey or "", fallbackText or tooltipText or "", accentColor)
	return btn, stroke
end

function UiTheme.attachResponsiveScale(panel: GuiObject, connections: { RBXScriptConnection }, minimum: number?)
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = panel
	local function refresh()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), minimum or 0.65, 1.12)
		uiScale:SetAttribute("ResponsiveScale", uiScale.Scale)
	end
	refresh()
	local cam = Workspace.CurrentCamera
	if cam then
		table.insert(connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh))
	end
end

function UiTheme.getLeftDock(playerGui: PlayerGui): Frame
	local existingGui = playerGui:FindFirstChild("RagdollLeftDockGui")
	if existingGui and existingGui:IsA("ScreenGui") then
		local existingDock = existingGui:FindFirstChild("LeftActionDock")
		if existingDock and existingDock:IsA("Frame") then
			return existingDock
		end
	end

	local dockGui = Instance.new("ScreenGui")
	dockGui.Name = "RagdollLeftDockGui"
	dockGui.ResetOnSpawn = false
	dockGui.IgnoreGuiInset = false
	dockGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	dockGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	dockGui.DisplayOrder = 15
	dockGui.Parent = playerGui

	local dock = Instance.new("Frame")
	dock.Name = "LeftActionDock"
	dock.AnchorPoint = Vector2.new(0, 0.5)
	dock.Position = UDim2.new(0, 14, 0.5, 0)
	dock.Size = UDim2.fromOffset(104, 104)
	dock.BackgroundTransparency = 1
	dock.BorderSizePixel = 0
	dock.Parent = dockGui

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(48, 48)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.FillDirectionMaxCells = 2
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = dock

	local dockConns: { RBXScriptConnection } = {}
	UiTheme.attachResponsiveScale(dock, dockConns)
	dockGui.Destroying:Connect(function()
		for _, c in dockConns do c:Disconnect() end
		table.clear(dockConns)
	end)
	return dock
end

return UiTheme
