--!strict
-- Machined Grey-Steel & Glass Personal Garage vehicle roster with segmented speed gauges.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared.CustomAssetIds)
local Vehicles = require(Shared.GameConfig).GarageVehicles
local Theme = require(script.Parent.Parent.UI.UiTheme)
local SteelWidgets = require(script.Parent.Parent.UI.SteelWidgets)
local Shell = require(script.Parent.CityDrawer)

local C = Theme.Colors
local colors = { C.SlowMoCyan, C.AccentOrange, C.AccentPurple, C.AccentGold, C.CashGreen }

return function(gui: ScreenGui, conns: { RBXScriptConnection }, close: () -> (), spawnRide: (string) -> ())
	local modal, x = Shell.build(gui, conns, "PersonalGarageModal", "PERSONAL GARAGE", C.AccentGold, 550, close)
	local header = modal:FindFirstChild("HeaderBar")
	if header then
		local pill = SteelWidgets.makeBadgePill(header, "MISSION RIDES", C.AccentGold, UDim2.fromOffset(108, 22), UDim2.new(1, -48, 0.5, 0), 6)
		pill.AnchorPoint = Vector2.new(1, 0.5)
	end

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
		local accent = colors[index] or C.SlowMoCyan
		local row = Theme.makePanel(list, UDim2.new(1, -6, 0, 88), nil, C.PanelLight, 0.22, 11)
		row.LayoutOrder, row.Name, row.ZIndex = index, id, 5
		local stroke = Theme.addStroke(row, C.PanelStroke, 1.3, 0.36)

		local stripe = Theme.makePanel(row, UDim2.new(0, 4, 1, -16), UDim2.fromOffset(6, 8), accent, 0, 2)
		stripe.ZIndex = 6

		-- Recessed dark-glass vehicle bay
		local art = Theme.makePanel(row, UDim2.fromOffset(74, 72), UDim2.fromOffset(16, 8), C.SteelDark, 0.12, 9)
		art.Name, art.ZIndex = "VehicleIconBox", 6
		Theme.addStroke(art, accent, 1.15, 0.36)
		local icon = Assets.GetIcon("Vehicles", id)
		if icon then
			local img = Theme.makeIcon(art, icon, UDim2.fromOffset(66, 66), UDim2.fromScale(0.5, 0.5), 7)
			img.Name, img.AnchorPoint = "VehicleIcon", Vector2.new(0.5, 0.5)
		end

		local name = Theme.makeLabel(row, string.upper(entry.Name), 16, true, C.TextMain)
		name.Font, name.Position, name.Size, name.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(102, 8), UDim2.new(1, -216, 0, 22), 6

		local hint = Theme.makeLabel(row, entry.UnlockHint, 11, false, C.TextMuted)
		hint.Position, hint.Size, hint.ZIndex, hint.TextTruncate = UDim2.fromOffset(102, 31), UDim2.new(1, -216, 0, 18), 6, Enum.TextTruncate.AtEnd

		local speed = Theme.makeLabel(row, "SPEED  " .. tostring(entry.Speed), 10, true, accent)
		speed.Position, speed.Size, speed.ZIndex = UDim2.fromOffset(102, 56), UDim2.fromOffset(78, 16), 6

		local segBar = SteelWidgets.makeSegmentedBar(row, 8, accent, UDim2.new(1, -304, 0, 9), UDim2.fromOffset(184, 60), 6)
		segBar.SetRatio((tonumber(entry.Speed) or 0) / fastest, accent)

		local btn = Theme.makeButton(row, "LOCKED", C.SteelDark, UDim2.fromOffset(96, 44), 13, 9)
		btn.Name, btn.Position, btn.ZIndex = "SpawnRide", UDim2.new(1, -108, 0.5, -22), 6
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
