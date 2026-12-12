--!strict
-- Shared visual tokens & lightweight UI constructors for HUD and Touch controls.

local Workspace = game:GetService("Workspace")

local UiTheme = {}

UiTheme.Colors = table.freeze({
	PanelBg = Color3.fromRGB(20, 24, 34),
	PillBg = Color3.fromRGB(14, 18, 24),
	PanelLight = Color3.fromRGB(32, 39, 54),
	PanelStroke = Color3.fromRGB(68, 82, 110),
	TextMain = Color3.fromRGB(245, 248, 255),
	TextMuted = Color3.fromRGB(165, 178, 204),
	CashGreen = Color3.fromRGB(56, 214, 122),
	StarLit = Color3.fromRGB(255, 202, 58),
	StarDim = Color3.fromRGB(70, 78, 96),
	SlowMoCyan = Color3.fromRGB(56, 208, 255),
	AccentOrange = Color3.fromRGB(255, 122, 62),
	AccentRed = Color3.fromRGB(235, 72, 88),
	AccentBlue = Color3.fromRGB(66, 152, 245),
	AccentPurple = Color3.fromRGB(168, 102, 245),
	AccentGold = Color3.fromRGB(245, 186, 54),
	ToastInfo = Color3.fromRGB(48, 134, 232),
	ToastReward = Color3.fromRGB(42, 178, 102),
	ToastAlert = Color3.fromRGB(224, 68, 78),
})

function UiTheme.addCorner(parent: GuiObject, radiusPx: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radiusPx)
	c.Parent = parent
end

function UiTheme.addStroke(parent: GuiObject, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UiTheme.Colors.PanelStroke
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0.2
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
	UiTheme.addStroke(btn, Color3.fromRGB(255, 255, 255), 1, 0.78)
	btn.Parent = parent
	return btn
end

function UiTheme.makePanel(parent: Instance, size: UDim2, pos: UDim2?, bg: Color3?, transparency: number?, radius: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	if pos then f.Position = pos end
	f.BackgroundColor3 = bg or UiTheme.Colors.PanelBg
	f.BackgroundTransparency = if transparency ~= nil then transparency else 0.12
	f.BorderSizePixel = 0
	if radius and radius > 0 then UiTheme.addCorner(f, radius) end
	f.Parent = parent
	return f
end

function UiTheme.makePill(parent: Instance, size: UDim2, pos: UDim2?, hPad: number?, vPad: number?): Frame
	local pill = UiTheme.makePanel(parent, size, pos, UiTheme.Colors.PillBg, 0.22)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	UiTheme.addStroke(pill, Color3.fromRGB(255, 255, 255), 1, 0.82)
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
	-- Negative X places the icon cleanly at 4px from the button's left edge inside the padding gutter.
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
	sizePx: number?,
	hotkey: string?,
	tooltipText: string?,
	fallbackText: string?
): (TextButton, UIStroke)
	local px = sizePx or 48
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(px, px)
	btn.BackgroundColor3 = UiTheme.Colors.PanelBg
	btn.BackgroundTransparency = 0.08
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.TextColor3 = UiTheme.Colors.TextMain
	btn.Text = if imageId then "" else (fallbackText or tooltipText or "")
	UiTheme.addCorner(btn, 11)
	local stroke = UiTheme.addStroke(btn, accentColor, 1.8, 0.14)
	btn.Parent = parent

	if imageId then
		local iconSz = math.floor(px * 0.78)
		local icon = UiTheme.makeIcon(btn, imageId, UDim2.fromOffset(iconSz, iconSz), UDim2.fromScale(0.5, 0.5), btn.ZIndex + 1)
		icon.Name = "CustomIcon"
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
	end

	if hotkey and hotkey ~= "" then
		local badge = Instance.new("TextLabel")
		badge.Name = "HotkeyBadge"
		badge.AnchorPoint = Vector2.new(1, 1)
		badge.Position = UDim2.new(1, -2, 1, -2)
		badge.Size = UDim2.fromOffset(if #hotkey > 1 then 20 else 15, 14)
		badge.BackgroundColor3 = UiTheme.Colors.PillBg
		badge.BackgroundTransparency = 0.15
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.GothamBold
		badge.Text = hotkey
		badge.TextSize = 9
		badge.TextColor3 = UiTheme.Colors.TextMain
		badge.ZIndex = btn.ZIndex + 3
		UiTheme.addCorner(badge, 4)
		badge.Parent = btn
	end

	if tooltipText and tooltipText ~= "" then
		local tip = Instance.new("TextLabel")
		tip.Name = "HoverTooltip"
		tip.AnchorPoint = Vector2.new(0.5, 0)
		tip.Position = UDim2.new(0.5, 0, 1, 4)
		tip.Size = UDim2.fromOffset(0, 18)
		tip.AutomaticSize = Enum.AutomaticSize.X
		tip.BackgroundColor3 = UiTheme.Colors.PillBg
		tip.BackgroundTransparency = 0.08
		tip.BorderSizePixel = 0
		tip.Font = Enum.Font.GothamBold
		tip.Text = tooltipText
		tip.TextSize = 10
		tip.TextColor3 = UiTheme.Colors.TextMain
		tip.Visible = false
		tip.ZIndex = btn.ZIndex + 10
		UiTheme.addCorner(tip, 5)
		UiTheme.addPadding(tip, 6, 0)
		UiTheme.addStroke(tip, accentColor, 1, 0.35)
		tip.Parent = btn

		btn.MouseEnter:Connect(function() tip.Visible = true end)
		btn.MouseLeave:Connect(function() tip.Visible = false end)
	end

	return btn, stroke
end

function UiTheme.attachResponsiveScale(panel: GuiObject, connections: { RBXScriptConnection })
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = panel
	local function refresh()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.65, 1.12)
	end
	refresh()
	local cam = Workspace.CurrentCamera
	if cam then
		table.insert(connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh))
	end
end

-- Shared vertical left-edge action dock so all 5 buttons (Arsenal, +Car, Lab, Build, Doctor)
-- stay uniformly scaled and centered cleanly between TopLeftStatus (stars) and bottom-left Radar.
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
		for _, c in dockConns do
			c:Disconnect()
		end
		table.clear(dockConns)
	end)

	return dock
end

return UiTheme
