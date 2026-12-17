--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared.CustomAssetIds)
local Vehicles = require(Shared.GameConfig).GarageVehicles
local Theme = require(script.Parent.Parent.UI.UiTheme)
local Shell = require(script.Parent.CityDrawer)
local C = Theme.Colors
local colors = { C.AccentBlue, C.AccentOrange, C.AccentPurple, C.AccentGold, C.SlowMoCyan }

return function(gui: ScreenGui, conns: { RBXScriptConnection }, close: () -> (), spawnRide: (string) -> ())
	local modal, x = Shell.build(gui, conns, "PersonalGarageModal", "PERSONAL GARAGE", C.AccentGold, 586, close)
	local note = Theme.makeLabel(modal, "MISSION RIDES", 13, true, C.AccentGold)
	note.Size, note.Position = UDim2.fromOffset(130, 44), UDim2.fromOffset(320, 0)
	local list = Shell.scroll(modal, "VehicleList", 52, 0)
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.SortOrder, layout.Parent = UDim.new(0, 8), Enum.SortOrder.LayoutOrder, list
	local fastest = 1
	for _, id in Vehicles.Order do
		fastest = math.max(fastest, tonumber(Vehicles.Catalog[id].Speed) or 0)
	end
	local rows = {}
	for index, id in Vehicles.Order do
		local entry = Vehicles.Catalog[id]
		local accent = colors[index] or C.AccentBlue
		local row = Theme.makePanel(list, UDim2.new(1, -5, 0, 94), nil, C.PanelLight, 0, 13)
		row.LayoutOrder, row.Name = index, id
		local stroke = Theme.addStroke(row, C.PanelStroke, 1.6, 0.1)
		local art = Theme.makePanel(row, UDim2.fromOffset(82, 80), UDim2.fromOffset(7, 7), Color3.new(1, 1, 1), 0, 11)
		art.Name = "VehicleIconBox"
		local gradient = Instance.new("UIGradient")
		gradient.Color, gradient.Rotation, gradient.Parent =
			ColorSequence.new(accent, accent:Lerp(C.PanelBg, 0.72)), 70, art
		local icon = Assets.GetIcon("Vehicles", id)
		if icon then
			Theme.makeIcon(art, icon, UDim2.fromOffset(80, 80), UDim2.fromOffset(1, 0)).Name = "VehicleIcon"
		end
		local name = Theme.makeLabel(row, entry.Name, 18, true, C.TextMain)
		name.Font, name.Position, name.Size = Enum.Font.GothamBlack, UDim2.fromOffset(101, 5), UDim2.fromOffset(270, 24)
		local hint = Theme.makeLabel(row, entry.UnlockHint, 13, false, C.TextMuted)
		hint.Position, hint.Size = UDim2.fromOffset(101, 29), UDim2.fromOffset(282, 22)
		local speed = Theme.makeLabel(row, "TOP SPEED   " .. entry.Speed, 12, true, accent)
		speed.Position, speed.Size = UDim2.fromOffset(101, 58), UDim2.fromOffset(116, 24)
		local bar = Theme.makePanel(row, UDim2.fromOffset(149, 9), UDim2.fromOffset(223, 65), C.PillBg, 0, 5)
		Theme.makePanel(bar, UDim2.fromScale((tonumber(entry.Speed) or 0) / fastest, 1), nil, accent, 0, 5).Name =
			"SpeedFill"
		local btn = Theme.makeButton(row, "LOCKED", C.PillBg, UDim2.fromOffset(102, 50), 14, 11)
		btn.Name, btn.Position = "SpawnRide", UDim2.new(1, -114, 0.5, -25)
		table.insert(
			conns,
			btn.Activated:Connect(function()
				spawnRide(id)
			end)
		)
		table.insert(rows, { VehicleId = id, ActionBtn = btn, HintLabel = hint, Stroke = stroke })
	end
	x.NextSelectionDown = rows[1].ActionBtn
	rows[1].ActionBtn.NextSelectionUp = x
	return modal, rows
end
