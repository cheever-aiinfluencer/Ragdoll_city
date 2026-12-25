--!strict
-- Machined Grey-Steel & Glass modal shell shared by City Shop, Daily Free, and Personal Garage.
-- CoreUISafeInsets define the available area. Keep headers fixed and scroll only the body.

local Theme = require(script.Parent.Parent.UI.UiTheme)
local C = Theme.Colors
local Shell = {}

function Shell.build(
	gui: ScreenGui,
	conns: { RBXScriptConnection },
	name: string,
	title: string,
	accent: Color3,
	height: number,
	onClose: (() -> ())?
)
	local drawer = Theme.makePanel(gui, UDim2.fromOffset(580, height), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.1, 14)
	drawer.Name, drawer.AnchorPoint, drawer.Visible, drawer.SelectionGroup = name, Vector2.new(0.5, 0.5), false, true
	drawer.SelectionBehaviorUp, drawer.SelectionBehaviorDown = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	drawer.SelectionBehaviorLeft, drawer.SelectionBehaviorRight =
		Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	Theme.applyGlass(drawer, accent, {
		CornerRadius = 14,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 6.2,
		TintBottom = false,
		CornerBolts = true,
	})
	Theme.addPadding(drawer, 12, 12)

	local scale = Instance.new("UIScale")
	scale.Parent = drawer
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local ratio = math.clamp(math.min((size.X - 24) / 580, (size.Y - 20) / height), 0.5, 1.08)
		scale.Scale = ratio
		scale:SetAttribute("ResponsiveScale", ratio)
		drawer.Size = UDim2.fromOffset(580, height)
	end
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()

	-- Machined header strip
	local header = Theme.makePanel(drawer, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 0), C.SteelDark, 0.22, 10)
	header.Name, header.ZIndex = "HeaderBar", 4
	Theme.addStroke(header, C.PanelStroke, 1, 0.45)

	local trim = Theme.makePanel(header, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), accent, 0, 2)
	trim.ZIndex = 5

	local heading = Theme.makeLabel(header, title, 18, true, C.TextMain)
	heading.Font, heading.Size, heading.Position, heading.ZIndex =
		Enum.Font.GothamBlack, UDim2.fromOffset(240, 44), UDim2.fromOffset(18, 0), 5

	local close = Theme.makeButton(header, "×", Color3.fromRGB(48, 32, 40), UDim2.fromOffset(34, 34), 20, 8)
	close.Name, close.Position, close.TextColor3, close.ZIndex = "Close", UDim2.new(1, -40, 0.5, -17), C.AccentRed, 6
	local cStroke = close:FindFirstChildOfClass("UIStroke")
	if cStroke then cStroke.Color, cStroke.Transparency = C.AccentRed, 0.35 end
	table.insert(
		conns,
		close.Activated:Connect(function()
			if onClose then
				onClose()
			else
				drawer.Visible = false
			end
		end)
	)
	return drawer, close
end

function Shell.scroll(drawer: Frame, name: string, top: number, bottom: number)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.Size, scroll.Position, scroll.ZIndex =
		name, UDim2.new(1, 0, 1, -top - bottom), UDim2.fromOffset(0, top), 4
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 4
	scroll.ScrollBarImageColor3 = C.SlowMoCyan
	scroll.CanvasSize, scroll.AutomaticCanvasSize, scroll.ScrollingDirection =
		UDim2.new(), Enum.AutomaticSize.Y, Enum.ScrollingDirection.Y
	scroll.Parent = drawer
	Theme.addPadding(scroll, 4, 4)
	return scroll
end

return Shell
