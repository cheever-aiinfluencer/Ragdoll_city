--!strict
-- Machined Grey-Steel & Glass WORLD / CITY OPS drawer shell and cohesive action tiles.

local Theme = require(script.Parent.Parent.UI.UiTheme)
local SteelWidgets = require(script.Parent.Parent.UI.SteelWidgets)
local Assets = require(game.ReplicatedStorage.Shared.CustomAssetIds)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local player = game.Players.LocalPlayer
local c = Theme.Colors
local Drawer = {}
type Connections = { RBXScriptConnection }

local function modeBar(body: Frame, status: TextLabel, connections: Connections)
	local choices = {
		{ key = "Passive", label = "PASSIVE", color = c.SlowMoCyan, art = "Armor" },
		{ key = "PvP", label = "PVP DUELS", color = c.AccentRed, art = "Mission" },
		{ key = "Solo", label = "SOLO SANDBOX", color = c.AccentGold, art = "CitySkyline" },
	}

	local well = Theme.makePanel(body, UDim2.new(1, -4, 0, 48), UDim2.fromOffset(2, 2), c.SteelDark, 0.16, 10)
	well.Name, well.ZIndex = "ModeSwitchWell", 4
	Theme.addStroke(well, c.PanelStroke, 1.1, 0.42)
	Theme.addPadding(well, 4, 4)

	local buttons: { [string]: { Btn: TextButton, Stroke: UIStroke, Dot: Frame } } = {}
	local pending: string? = nil
	local request = 0

	local function refresh(message: string?)
		local current = player:GetAttribute("CityMode")
		for _, opt in choices do
			local rec = buttons[opt.key]
			local selected = current == opt.key
			rec.Btn.BackgroundColor3 = if selected then opt.color else c.PanelLight
			rec.Btn.BackgroundTransparency = if selected then 0.04 else 0.32
			rec.Btn.TextColor3 = if selected then c.SteelDark else c.TextMain
			rec.Btn.Text = if pending == opt.key then "JOINING..." elseif selected then opt.label else opt.label
			rec.Stroke.Color = if selected then opt.color else c.PanelStroke
			rec.Stroke.Transparency = if selected then 0.08 else 0.52
			rec.Dot.BackgroundColor3 = if selected then c.SteelDark else opt.color
			rec.Dot.Visible = selected or pending == opt.key
			rec.Btn:SetAttribute("SelectedMode", selected)
		end
		status.TextColor3 = if message then c.AccentRed else c.SlowMoCyan
		status.Text = message
			or (
				if pending
					then "SWITCHING SESSION..."
					elseif current == "PvP" then "PVP ACTIVE  •  DUELS ON"
					elseif current == "Solo" then "SOLO SANDBOX  •  PRIVATE"
					else "PUBLIC CITY  •  PVP OFF"
			)
	end

	for i, opt in choices do
		local widthScale = if i == 3 then 0.4 else 0.3
		local xScale = (i - 1) * 0.3
		local b = Theme.makeButton(well, opt.label, c.PanelLight, UDim2.new(widthScale, -4, 1, 0), 12, 8)
		b.Font, b.Name, b.Position, b.ZIndex = Enum.Font.GothamBlack, "Play" .. opt.key, UDim2.new(xScale, 2, 0, 0), 5
		local stroke = b:FindFirstChildOfClass("UIStroke") or Theme.addStroke(b, c.PanelStroke, 1.1, 0.45)

		local dot = Theme.makePanel(b, UDim2.fromOffset(7, 7), UDim2.new(1, -14, 0.5, -3), opt.color, 0, 99)
		dot.ZIndex = 7

		local icon = Theme.attachButtonIcon(b, Assets.GetIcon("HudIcons", opt.art), 20)
		if icon then
			icon.ZIndex = 6
		end

		local function resize()
			local narrow = body.AbsoluteSize.X < 490
			if icon then
				icon.Visible = not narrow
			end
			local pad = b:FindFirstChildOfClass("UIPadding")
			if pad then
				pad.PaddingLeft = UDim.new(0, if narrow then 6 else 28)
			end
			b.TextSize = if body.AbsoluteSize.X < 370 then 10 elseif narrow then 11 else 12
		end
		table.insert(connections, body:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
		resize()
		buttons[opt.key] = { Btn = b, Stroke = stroke, Dot = dot }
		table.insert(
			connections,
			b.Activated:Connect(function()
				local mode = player:GetAttribute("CityMode")
				if pending or mode == opt.key then
					return
				end
				pending = opt.key
				request += 1
				local token = request
				refresh(nil)
				Remotes.get(Remotes.Names.RequestLobbyAction):FireServer("Play" .. opt.key)
				task.delay(if opt.key == "Solo" or mode == "Solo" then 31 else 4, function()
					if body.Parent and token == request and pending then
						pending = nil
						refresh("NO RESPONSE — TRY AGAIN")
					end
				end)
			end)
		)
	end
	table.insert(
		connections,
		player:GetAttributeChangedSignal("CityMode"):Connect(function()
			pending = nil
			refresh(nil)
		end)
	)
	table.insert(
		connections,
		player:GetAttributeChangedSignal("CityModeError"):Connect(function()
			local message = player:GetAttribute("CityModeError")
			if message then
				pending = nil
				refresh(tostring(message))
			end
		end)
	)
	refresh(nil)
	return buttons.Passive.Btn
end

function Drawer.build(gui: ScreenGui, connections: Connections, close: () -> ())
	local drawer = Theme.makePanel(gui, UDim2.fromOffset(620, 560), UDim2.fromScale(0.5, 0.5), c.PanelBg, 0.1, 14)
	drawer.Name, drawer.AnchorPoint, drawer.Visible, drawer.SelectionGroup =
		"CityChaosDrawer", Vector2.new(0.5, 0.5), false, true
	Theme.applyGlass(drawer, c.SlowMoCyan, {
		CornerRadius = 14,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 6.4,
		TintBottom = false,
		CornerBolts = true,
	})
	Theme.addPadding(drawer, 12, 12)

	local scale = Instance.new("UIScale")
	scale.Parent = drawer
	local function fitDrawer()
		local vp = gui.AbsoluteSize
		if vp.X < 1 or vp.Y < 1 then return end
		local ratio = math.clamp(math.min((vp.X - 24) / 620, (vp.Y - 20) / 560), 0.5, 1.05)
		scale.Scale = ratio
		scale:SetAttribute("ResponsiveScale", ratio)
	end
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDrawer))
	fitDrawer()

	-- Machined Header Strip
	local header = Theme.makePanel(drawer, UDim2.new(1, 0, 0, 46), UDim2.fromOffset(0, 0), c.SteelDark, 0.22, 10)
	header.Name, header.ZIndex = "HeaderBar", 4
	Theme.addStroke(header, c.PanelStroke, 1, 0.45)

	local trim = Theme.makePanel(header, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), c.AccentGold, 0, 2)
	trim.ZIndex = 5

	local skyline = Assets.GetIcon("HudIcons", "CitySkyline")
	if skyline then
		Theme.makeIcon(header, skyline, UDim2.fromOffset(26, 26), UDim2.fromOffset(16, 10), 5)
	end

	local title = Theme.makeLabel(header, "WORLD & CITY OPS", 17, true, c.TextMain)
	title.Position, title.Size, title.Font, title.ZIndex = UDim2.fromOffset(48, 5), UDim2.fromOffset(210, 20), Enum.Font.GothamBlack, 5

	local status = Theme.makeLabel(header, "", 10, true, c.SlowMoCyan)
	status.Name, status.Position, status.Size, status.ZIndex = "ModeStatus", UDim2.fromOffset(48, 25), UDim2.new(1, -106, 0, 15), 5
	status.TextTruncate = Enum.TextTruncate.AtEnd

	local x = Theme.makeButton(header, "×", Color3.fromRGB(48, 32, 40), UDim2.fromOffset(34, 34), 20, 8)
	x.Name, x.Position, x.TextColor3, x.ZIndex = "WorldClose", UDim2.new(1, -40, 0.5, -17), c.AccentRed, 6
	local xStroke = x:FindFirstChildOfClass("UIStroke")
	if xStroke then xStroke.Color, xStroke.Transparency = c.AccentRed, 0.35 end
	table.insert(connections, x.Activated:Connect(close))

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.Size, scroll.Position = "WorldScroll", UDim2.new(1, 0, 1, -54), UDim2.fromOffset(0, 54)
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 4
	scroll.ScrollBarImageColor3, scroll.ZIndex = c.SlowMoCyan, 4
	scroll.CanvasSize, scroll.ScrollingDirection, scroll.Parent = UDim2.new(), Enum.ScrollingDirection.Y, drawer

	local body = Theme.makePanel(scroll, UDim2.new(1, -10, 0, 212), UDim2.fromOffset(2, 0), nil, 1)
	body.Name, body.ZIndex = "WorldActions", 4
	local focus = modeBar(body, status, connections)

	-- Section caption for quick tools
	local toolsLbl = Theme.makeLabel(body, "QUICK ACCESS  •  CITY SPAWNERS", 9, true, c.TextMuted)
	toolsLbl.Position, toolsLbl.Size, toolsLbl.ZIndex = UDim2.fromOffset(4, 54), UDim2.new(1, -8, 0, 12), 5
	local _, _ = SteelWidgets.makeBadgePill(body, "FAST OPS", c.SlowMoCyan, UDim2.fromOffset(74, 15), UDim2.new(1, -78, 0, 53), 5)

	table.insert(
		connections,
		drawer:GetPropertyChangedSignal("Visible"):Connect(function()
			if drawer.Visible then
				scroll.CanvasPosition = Vector2.zero
			end
		end)
	)
	return drawer, body, focus
end

function Drawer.row(parent: Frame, y: number)
	local row = Theme.makePanel(parent, UDim2.new(1, -4, 0, 40), UDim2.fromOffset(2, y), nil, 1)
	row.ZIndex = 4
	local layout = Instance.new("UIListLayout")
	layout.FillDirection, layout.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 6)
	layout.SortOrder, layout.Parent = Enum.SortOrder.LayoutOrder, row
	return row
end

-- Cohesive machined steel-glass action tile with colored left accent trim & non-overlapping icon/label.
function Drawer.action(row: Frame, label: string, accentColor: Color3, asset: string?)
	local iconId = if asset then Assets.GetIcon("HudIcons", asset) else nil
	local btn = Theme.makeButton(row, if iconId then "" else label, c.PanelLight, UDim2.new(0.25, -5, 1, 0), 12, 8)
	btn.Font, btn.Name, btn.ZIndex = Enum.Font.GothamBlack, label, 5
	btn.BackgroundTransparency = 0.22
	btn.TextColor3 = c.TextMain

	local stroke = btn:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = accentColor
		stroke.Thickness = 1.15
		stroke.Transparency = 0.42
	end

	local stripe = Theme.makePanel(btn, UDim2.new(0, 3, 1, -12), UDim2.fromOffset(4, 6), accentColor, 0, 2)
	stripe.Name, stripe.ZIndex = "AccentTrim", 6

	if iconId then
		local icon = Theme.makeIcon(btn, iconId, UDim2.fromOffset(20, 20), UDim2.new(0, 12, 0.5, 0), 6)
		icon.AnchorPoint = Vector2.new(0, 0.5)

		local lbl = Theme.makeLabel(btn, label, 11, true, c.TextMain)
		lbl.Name, lbl.Font, lbl.ZIndex = "ActionText", Enum.Font.GothamBlack, 6
		lbl.TextTruncate = Enum.TextTruncate.AtEnd

		local function fit()
			local narrow = btn.AbsoluteSize.X < 108
			icon.Visible = not narrow
			lbl.Position = UDim2.fromOffset(if narrow then 10 else 36, 0)
			lbl.Size = UDim2.new(1, if narrow then -14 else -40, 1, 0)
			lbl.TextXAlignment = if narrow then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			lbl.TextSize = if btn.AbsoluteSize.X < 84 then 10 else 11
		end
		btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	else
		local function fitPlain()
			btn.TextSize = if btn.AbsoluteSize.X < 84 then 10 else 12
		end
		btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPlain)
		fitPlain()
	end
	return btn
end

return Drawer
