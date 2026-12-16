--!strict
local TweenService = game:GetService("TweenService")
local DockTile = {}
local colors = {
	B = Color3.fromRGB(44, 158, 255),
	M = Color3.fromRGB(255, 150, 25),
	G = Color3.fromRGB(0, 181, 168),
	C = Color3.fromRGB(123, 104, 255),
}
local ink = Color3.fromRGB(13, 22, 39)
local function round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function DockTile.decorate(btn: TextButton, image: string?, key: string, title: string, accent: Color3)
	local face = Instance.new("Frame")
	face.Size = UDim2.fromScale(1, 1)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Parent = btn
	round(face, 17)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color, stroke.Parent = 3, ink, face
	local base = colors[key] or accent
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, base:Lerp(Color3.new(1, 1, 1), 0.68)),
		ColorSequenceKeypoint.new(0.65, base),
		ColorSequenceKeypoint.new(1, base:Lerp(ink, 0.36)),
	})
	gradient.Rotation, gradient.Parent = 90, face
	local icon = Instance.new("ImageLabel")
	icon.Name, icon.BackgroundTransparency, icon.Image = "CustomIcon", 1, image or ""
	icon.Size, icon.Position = UDim2.fromOffset(58, 58), UDim2.fromOffset(10, 1)
	icon.ScaleType, icon.Parent = Enum.ScaleType.Fit, face
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.Size = 1, UDim2.new(1, -4, 0, 20)
	label.Position, label.Text = UDim2.new(0, 2, 1, -23), title
	label.Font, label.TextSize = Enum.Font.GothamBlack, if #title > 6 then 13 else 16
	label.TextColor3, label.TextStrokeColor3, label.TextStrokeTransparency = Color3.new(1, 1, 1), ink, 0
	label.ZIndex, label.Parent = 3, face
	local badge = Instance.new("TextLabel")
	badge.Name, badge.Text, badge.Font = "HotkeyBadge", key, Enum.Font.GothamBold
	badge.TextColor3, badge.BackgroundColor3, badge.TextSize = Color3.new(1, 1, 1), ink, 14
	badge.Size, badge.Position = UDim2.fromOffset(20, 20), UDim2.new(1, -16, 0, -4)
	badge.ZIndex, badge.Parent = 4, btn
	round(badge, 6)
	local scale = Instance.new("UIScale")
	scale.Parent = face
	local function pulse(value: number)
		TweenService:Create(scale, TweenInfo.new(0.11, Enum.EasingStyle.Quad), { Scale = value }):Play()
	end
	btn.MouseEnter:Connect(function()
		pulse(1.04)
	end)
	btn.MouseButton1Down:Connect(function()
		pulse(0.94)
	end)
	btn.MouseButton1Up:Connect(function()
		pulse(1)
	end)
	btn.MouseLeave:Connect(function()
		pulse(1)
	end)
	return stroke
end
return DockTile
