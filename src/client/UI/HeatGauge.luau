--!strict
local player = game:GetService("Players").LocalPlayer
local tween = game:GetService("TweenService")
local theme = require(script.Parent.UiTheme)

return function(card: Frame, stars: Frame, connections: {RBXScriptConnection})
	local rail = theme.makePanel(card, UDim2.fromOffset(78, 6), UDim2.fromOffset(0, 58), Color3.fromRGB(64, 47, 63), 0, 3)
	rail.Name = "HeatGauge"
	local fill = theme.makePanel(rail, UDim2.fromScale(0, 1), UDim2.new(), Color3.fromRGB(255, 96, 62), 0, 3)
	local label = theme.makeLabel(card, "", 12, true, Color3.fromRGB(255, 197, 133))
	label.Name = "HeatProgress"
	label.Position, label.Size = UDim2.fromOffset(80, 53), UDim2.fromOffset(58, 15)
	local function refresh()
		local heat = player:GetAttribute("WantedHeat") or 0
		local goal = math.max(1, player:GetAttribute("WantedNext") or 40)
		local active = heat > 0
		card.Size = UDim2.fromOffset(158, if active then 76 else 42)
		stars.Visible, rail.Visible, label.Visible = active, active, active
		label.Text = string.format("%d/%d", heat, goal)
		tween:Create(fill, TweenInfo.new(0.25), {Size = UDim2.fromScale(math.min(heat / goal, 1), 1)}):Play()
	end
	for _, name in {"WantedHeat", "WantedNext"} do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(refresh))
	end
	refresh()
end
