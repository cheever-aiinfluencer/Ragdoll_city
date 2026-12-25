--!strict
-- Machined steel-glass Wanted Heat gauge tucked inside TopLeftStatus.WantedTray alongside the 5 armored Hex Pips.

local player = game:GetService("Players").LocalPlayer
local tween = game:GetService("TweenService")
local theme = require(script.Parent.UiTheme)

local C = theme.Colors

return function(tray: Frame, stars: Frame, connections: { RBXScriptConnection })
	local label = theme.makeLabel(tray, "HEAT 0/40", 9, true, Color3.fromRGB(255, 192, 146))
	label.Name, label.ZIndex = "HeatProgress", 6
	label.Position, label.Size = UDim2.fromOffset(122, 4), UDim2.fromOffset(86, 13)
	label.TextXAlignment = Enum.TextXAlignment.Right

	local rail = theme.makePanel(tray, UDim2.fromOffset(86, 6), UDim2.fromOffset(122, 20), C.SteelDark, 0.1, 3)
	rail.Name, rail.ClipsDescendants, rail.ZIndex = "HeatGauge", true, 6
	theme.addStroke(rail, C.AccentRed, 1, 0.45)

	local fill = theme.makePanel(rail, UDim2.fromScale(0, 1), UDim2.new(), C.AccentRed, 0, 3)
	fill.ZIndex = 7
	local fGrad = Instance.new("UIGradient")
	fGrad.Color = ColorSequence.new(C.AccentRed, C.AccentGold)
	fGrad.Parent = fill

	local function refresh()
		local heat = tonumber(player:GetAttribute("WantedHeat")) or 0
		local goal = math.max(1, tonumber(player:GetAttribute("WantedNext")) or 40)
		local active = heat > 0 or (tonumber(player:GetAttribute("WantedStars")) or 0) > 0
		tray.Visible = active
		stars.Visible, rail.Visible, label.Visible = active, active, active
		label.Text = string.format("HEAT %d/%d", heat, goal)
		tween:Create(fill, TweenInfo.new(0.24), { Size = UDim2.fromScale(math.clamp(heat / goal, 0, 1), 1) }):Play()
	end

	for _, name in { "WantedHeat", "WantedNext", "WantedStars" } do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(refresh))
	end
	refresh()
end
