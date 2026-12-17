--!strict
local Theme = require(script.Parent.Parent.UI.UiTheme)
local Assets = require(game.ReplicatedStorage.Shared.CustomAssetIds)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local player = game.Players.LocalPlayer
local ink = Color3.fromRGB(13, 18, 41)
local c = Theme.Colors
local Drawer = {}
type Connections = { RBXScriptConnection }

local function modeBar(body: Frame, status: TextLabel, connections: Connections)
	local choices = {
		{ key = "Passive", label = "PASSIVE", color = c.SlowMoCyan, art = "Armor" },
		{ key = "PvP", label = "PVP", color = Color3.fromRGB(255, 109, 117), art = "Mission" },
		{ key = "Solo", label = "SOLO SANDBOX", color = c.AccentGold, art = "CitySkyline" },
	}
	local buttons: { [string]: TextButton } = {}
	local pending: string? = nil
	local request = 0
	local function refresh(message: string?)
		local current = player:GetAttribute("CityMode")
		for _, opt in choices do
			local btn = buttons[opt.key]
			local selected = current == opt.key
			btn.BackgroundColor3 = if selected then opt.color else Color3.fromRGB(48, 62, 97)
			btn.TextColor3 = if selected then ink else c.TextMain
			btn.Text = if pending == opt.key then "Joining…" elseif selected then "✓ " .. opt.label else opt.label
			btn:SetAttribute("SelectedMode", selected)
		end
		status.TextColor3 = if message then Color3.fromRGB(255, 157, 148) else c.TextMain
		status.Text = message
			or (
				if pending
					then "Switching session…"
					elseif current == "PvP" then "Melee duels enabled"
					elseif current == "Solo" then "Solo sandbox"
					else "Public city • PvP off"
			)
	end
	for i, opt in choices do
		local b = Theme.makeButton(body, opt.label, ink, UDim2.new(if i == 3 then 0.4 else 0.3, -6, 0, 46), 14, 10)
		b.Font, b.Name, b.Position = Enum.Font.GothamBlack, "Play" .. opt.key, UDim2.new((i - 1) * 0.3, 2, 0, 3)
		local icon = Theme.attachButtonIcon(b, Assets.GetIcon("HudIcons", opt.art), 27)
		local function resize()
			local narrow = body.AbsoluteSize.X < 490
			if icon then
				icon.Visible = not narrow
			end
			local pad = b:FindFirstChildOfClass("UIPadding")
			if pad then
				pad.PaddingLeft = UDim.new(0, if narrow then 4 else 33)
			end
			b.TextSize = if body.AbsoluteSize.X < 370 then 10 elseif narrow then 12 else 14
		end
		table.insert(connections, body:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
		resize()
		buttons[opt.key] = b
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
						refresh("No response. Try again.")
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
				refresh(message)
			end
		end)
	)
	refresh(nil)
	return buttons.Passive
end

function Drawer.build(gui: ScreenGui, connections: Connections, close: () -> ())
	local drawer =
		Theme.makePanel(gui, UDim2.new(1, -24, 1, -24), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(26, 34, 61), 0, 16)
	drawer.Name, drawer.AnchorPoint, drawer.Visible, drawer.SelectionGroup =
		"CityChaosDrawer", Vector2.new(0.5, 0.5), false, true
	Theme.addStroke(drawer, ink, 3, 0)
	Instance.new("UIScale").Parent = drawer
	local clamp = Instance.new("UISizeConstraint")
	clamp.MaxSize = Vector2.new(640, 650)
	clamp.Parent = drawer
	local title = Theme.makeLabel(drawer, "WORLD", 24, true, c.AccentGold)
	title.Position, title.Size, title.Font = UDim2.fromOffset(14, 6), UDim2.fromOffset(109, 44), Enum.Font.GothamBlack
	local status = Theme.makeLabel(drawer, "", 13, true, c.TextMain)
	status.Name, status.Position, status.Size = "ModeStatus", UDim2.fromOffset(122, 4), UDim2.new(1, -183, 0, 48)
	status.TextWrapped = true
	local x = Theme.makeButton(drawer, "×", c.AccentRed, UDim2.fromOffset(44, 44), 26, 12)
	x.Name, x.Position = "WorldClose", UDim2.new(1, -51, 0, 6)
	table.insert(connections, x.Activated:Connect(close))

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.Size, scroll.Position = "WorldScroll", UDim2.new(1, -12, 1, -66), UDim2.fromOffset(8, 56)
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 5
	scroll.CanvasSize, scroll.ScrollingDirection, scroll.Parent = UDim2.new(), Enum.ScrollingDirection.Y, drawer
	local body = Theme.makePanel(scroll, UDim2.new(1, -15, 0, 218), UDim2.fromOffset(4, 0), nil, 1)
	body.Name = "WorldActions"
	local focus = modeBar(body, status, connections)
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
	local row = Theme.makePanel(parent, UDim2.new(1, -4, 0, 44), UDim2.fromOffset(2, y), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection, layout.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 8)
	layout.SortOrder, layout.Parent = Enum.SortOrder.LayoutOrder, row
	return row
end

function Drawer.action(row: Frame, label: string, color: Color3, asset: string?)
	local btn = Theme.makeButton(row, label, color, UDim2.new(0.25, -6, 1, 0), 13, 9)
	btn.Font, btn.Name = Enum.Font.GothamBlack, label
	local icon = if asset then Theme.attachButtonIcon(btn, Assets.GetIcon("HudIcons", asset), 25) else nil
	local function fit()
		local narrow = btn.AbsoluteSize.X < 112
		if icon then
			icon.Visible = not narrow
		end
		local pad = btn:FindFirstChildOfClass("UIPadding")
		if pad then
			pad.PaddingLeft = UDim.new(0, if narrow then 4 else 31)
		end
		btn.TextSize = if btn.AbsoluteSize.X < 86 then 10 else 13
	end
	btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return btn
end

return Drawer
