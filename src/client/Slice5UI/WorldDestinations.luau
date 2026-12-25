--!strict
-- Featured fast-travel destination cards inside the Districts tab (machined steel-glass cards).

local UiTheme = require(script.Parent.Parent.UI.UiTheme)
local SteelWidgets = require(script.Parent.Parent.UI.SteelWidgets)
local Assets = require(game.ReplicatedStorage.Shared.CustomAssetIds)
local C = UiTheme.Colors

return function(parent: Frame, conns: { RBXScriptConnection }, travel: (string) -> ())
	local function featured(idx: number, id: string, name: string, sub: string, asset: string, accent: Color3)
		local btn = UiTheme.makeButton(parent, "", C.PanelLight, UDim2.new(0.5, -5, 0, 74), 14, 10)
		btn.Position = UDim2.new(0.5 * idx, idx * 5, 0, 0)
		btn.BackgroundTransparency = 0.22
		btn.Name, btn.ZIndex = "Travel" .. id, 5
		table.insert(
			conns,
			btn.Activated:Connect(function()
				travel(id)
			end)
		)

		local stroke = btn:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color, stroke.Thickness, stroke.Transparency = accent, 1.3, 0.34
		end

		-- Colored left stripe
		local stripe = UiTheme.makePanel(btn, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), accent, 0, 2)
		stripe.ZIndex = 6

		-- Recessed dark-glass icon well
		local well = UiTheme.makePanel(btn, UDim2.fromOffset(50, 50), UDim2.fromOffset(16, 12), C.SteelDark, 0.14, 9)
		well.ZIndex = 6
		UiTheme.addStroke(well, accent, 1.1, 0.42)
		local icon = UiTheme.makeIcon(well, Assets.GetIcon("HudIcons", asset) or "", UDim2.fromOffset(38, 38), UDim2.fromScale(0.5, 0.5), 7)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)

		local title = UiTheme.makeLabel(btn, string.upper(name), 14, true, C.TextMain)
		title.Font, title.ZIndex = Enum.Font.GothamBlack, 6
		local hint = UiTheme.makeLabel(btn, sub, 11, false, C.TextMuted)
		hint.ZIndex = 6

		local pill = SteelWidgets.makeBadgePill(btn, "TRAVEL ›", accent, UDim2.fromOffset(70, 16), UDim2.new(1, -8, 0, 8), 6)
		pill.AnchorPoint = Vector2.new(1, 0)

		local function fit()
			local compact = btn.AbsoluteSize.X < 218
			well.Visible = not compact
			local left = if compact then 16 else 74
			title.Position, title.Size = UDim2.fromOffset(left, 16), UDim2.new(1, -left - 74, 0, 22)
			hint.Position, hint.Size = UDim2.fromOffset(left, 40), UDim2.new(1, -left - 8, 0, 20)
			title.TextSize, hint.TextSize = if compact then 12 else 14, if compact then 10 else 11
		end
		table.insert(conns, btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
		fit()
	end
	featured(0, "MainStreet", "Main Street", "Shops, plaza & street brawls", "CitySkyline", C.SlowMoCyan)
	featured(1, "HarborHeights", "Harbor Heights", "Clinic, ramps & Air Park", "DoctorMedkit", C.CashGreen)
end
