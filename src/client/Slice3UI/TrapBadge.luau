--!strict
-- Each icon is composed at a fixed 38px size to keep silhouettes legible on phones.
local ink, white = Color3.fromRGB(13, 18, 41), Color3.new(1, 1, 1)
return function(cell: TextButton, id: string, tint: Color3)
	local swatch = Instance.new("Frame")
	swatch.Name, swatch.BackgroundColor3, swatch.BorderSizePixel = "Illustration", white, 0
	swatch.Size, swatch.Position, swatch.Parent = UDim2.fromOffset(38, 38), UDim2.new(0, 5, 0.5, -19), cell
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 9), swatch
	local gradient = Instance.new("UIGradient")
	gradient.Color, gradient.Rotation, gradient.Parent = ColorSequence.new(tint:Lerp(white, 0.53), tint), 65, swatch
	local function shape(x: number, y: number, w: number, h: number, angle: number?, color: Color3?, round: boolean?)
		local part = Instance.new("Frame")
		part.AnchorPoint, part.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(w, h)
		part.Position, part.Rotation = UDim2.fromOffset(x, y), angle or 0
		part.BackgroundColor3, part.BorderSizePixel, part.Parent = color or ink, 0, swatch
		local edge = Instance.new("UICorner")
		edge.CornerRadius, edge.Parent = UDim.new(0, if round then 20 else 1), part
	end
	if id == "SpringLauncher" then
		shape(19, 8, 26, 5)
		shape(19, 30, 26, 5)
		for i = 1, 3 do
			shape(19, 6 + i * 6, 16, 4, if i == 2 then 23 else -23)
		end
	elseif id == "ConveyorBelt" then
		shape(19, 24, 30, 12, 0, ink, true)
		for i = 1, 3 do
			shape(i * 9 + 1, 24, 6, 6, 0, white, true)
		end
		shape(18, 11, 20, 3)
		shape(24, 9, 9, 3, 30)
		shape(24, 13, 9, 3, -30)
	elseif id == "IndustrialFan" then
		for i = 1, 4 do
			local a = i * math.pi / 2
			shape(19 + 8 * math.cos(a), 19 + 8 * math.sin(a), 14, 8, 35 + i * 90, ink, true)
		end
		shape(19, 19, 7, 7, 0, white, true)
	elseif id == "PistonCrusher" then
		shape(19, 9, 20, 8)
		shape(19, 15, 8, 10)
		shape(19, 21, 26, 5)
		shape(19, 31, 26, 4)
	elseif id == "WreckingBall" then
		shape(20, 11, 3, 17, 20)
		shape(17, 23, 19, 19, 0, ink, true)
		shape(14, 20, 6, 3, -30, white)
	elseif id == "SpinningHammer" then
		shape(18, 20, 6, 25, 40)
		shape(23, 12, 22, 11, 40)
		shape(24, 11, 12, 2, 40, white)
	elseif id == "LaunchRamp" then
		shape(19, 19, 30, 5, -35)
		shape(30, 21, 5, 22)
		shape(19, 29, 26, 4)
	elseif id == "ExplosiveBarrel" then
		shape(19, 19, 19, 26)
		for _, y in { 10, 28 } do
			shape(19, y, 23, 3)
		end
		shape(19, 19, 10, 10, 45, white)
	else
		shape(19, 26, 28, 6)
		shape(19, 20, 16, 5)
		shape(16, 11, 11, 4, 42)
		shape(22, 11, 11, 4, -42)
	end
end
