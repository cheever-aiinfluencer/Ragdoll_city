--!strict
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
	local drawer = Theme.makePanel(gui, UDim2.fromOffset(550, height), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.01, 17)
	drawer.Name, drawer.AnchorPoint, drawer.Visible, drawer.SelectionGroup = name, Vector2.new(0.5, 0.5), false, true
	drawer.SelectionBehaviorUp, drawer.SelectionBehaviorDown = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	drawer.SelectionBehaviorLeft, drawer.SelectionBehaviorRight =
		Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	Theme.addStroke(drawer, Color3.fromRGB(13, 18, 41), 3, 0)
	Theme.addPadding(drawer, 14, 10)
	local scale = Instance.new("UIScale")
	scale.Parent = drawer
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local ratio = math.min((size.X - 24) / 550, math.clamp(size.Y / 650, 1, 1.12))
		scale.Scale = ratio
		scale:SetAttribute("ResponsiveScale", ratio)
		drawer.Size = UDim2.fromOffset(550, math.min(height, math.floor((size.Y - 24) / ratio)))
	end
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()
	Theme.makePanel(drawer, UDim2.fromOffset(5, 26), UDim2.fromOffset(0, 9), accent, 0, 3)
	local heading = Theme.makeLabel(drawer, title, 22, true, C.TextMain)
	heading.Font, heading.Size, heading.Position =
		Enum.Font.GothamBlack, UDim2.fromOffset(265, 44), UDim2.fromOffset(14, 0)
	local close = Theme.makeButton(drawer, "×", C.AccentRed, UDim2.fromOffset(46, 46), 26, 12)
	close.Name, close.Position = "Close", UDim2.new(1, -46, 0, 0)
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
	scroll.Name, scroll.Size, scroll.Position = name, UDim2.new(1, 0, 1, -top - bottom), UDim2.fromOffset(0, top)
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 4
	scroll.ScrollBarImageColor3 = C.PanelStroke
	scroll.CanvasSize, scroll.AutomaticCanvasSize, scroll.ScrollingDirection =
		UDim2.new(), Enum.AutomaticSize.Y, Enum.ScrollingDirection.Y
	scroll.Parent = drawer
	Theme.addPadding(scroll, 5, 4)
	return scroll
end
return Shell
