--!strict
local UiTheme = require(script.Parent.Parent.UI.UiTheme)
local Assets = require(game.ReplicatedStorage.Shared.CustomAssetIds)
local C = UiTheme.Colors

return function(parent: Frame, conns: { RBXScriptConnection }, travel: (string) -> ())
	local function featured(idx: number, id: string, name: string, sub: string, asset: string, tint: Color3)
		local btn = UiTheme.makeButton(parent, "", tint, UDim2.new(0.5, -5, 0, 72), 14, 10)
		btn.Position = UDim2.new(0.5 * idx, idx * 5, 0, 0)
		table.insert(
			conns,
			btn.Activated:Connect(function()
				travel(id)
			end)
		)
		btn.Name = "Travel" .. id
		local stroke = btn:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color, stroke.Thickness, stroke.Transparency = Color3.fromRGB(13, 18, 41), 3, 0
		end
		local icon = UiTheme.makeIcon(
			btn,
			Assets.GetIcon("HudIcons", asset) or "",
			UDim2.fromOffset(54, 54),
			UDim2.fromOffset(6, 9)
		)
		local title = UiTheme.makeLabel(btn, name, 17, true, C.TextMain)
		title.Font = Enum.Font.GothamBlack
		local hint = UiTheme.makeLabel(btn, sub, 13, true, C.TextMain)
		local function fit()
			local compact = btn.AbsoluteSize.X < 224
			icon.Visible = not compact
			local left = if compact then 8 else 68
			title.Position, title.Size = UDim2.fromOffset(left, 9), UDim2.new(1, -left - 4, 0, 26)
			hint.Position, hint.Size = UDim2.fromOffset(left, 35), UDim2.new(1, -left - 5, 0, 25)
			title.TextSize, hint.TextSize = if compact then 14 else 17, if compact then 11 else 13
		end
		table.insert(conns, btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
		fit()
	end
	featured(0, "MainStreet", "Main Street", "Shops & street life  ›", "CitySkyline", Color3.fromRGB(41, 81, 171))
	featured(
		1,
		"HarborHeights",
		"Harbor Heights",
		"Clinic & Air Park  ›",
		"DoctorMedkit",
		Color3.fromRGB(14, 110, 104)
	)
end
