--!strict
-- Sleek recessed dark-glass contraption silhouettes composed at 38px for crisp readability on Desktop & Phone.
local darkBg = Color3.fromRGB(14, 18, 25)
local white = Color3.new(1, 1, 1)

return function(cell: TextButton, id: string, tint: Color3)
	local swatch = Instance.new("Frame")
	swatch.Name, swatch.BackgroundColor3, swatch.BorderSizePixel = "Illustration", darkBg, 0
	swatch.BackgroundTransparency = 0.08
	swatch.Size, swatch.Position, swatch.Parent = UDim2.fromOffset(38, 38), UDim2.new(0, 6, 0.5, -19), cell
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), swatch
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency, stroke.Parent = tint, 1.2, 0.32, swatch

	local bright = tint:Lerp(white, 0.42)
	local function shape(x: number, y: number, w: number, h: number, angle: number?, color: Color3?, round: boolean?)
		local part = Instance.new("Frame")
		part.AnchorPoint, part.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(w, h)
		part.Position, part.Rotation = UDim2.fromOffset(x, y), angle or 0
		part.BackgroundColor3, part.BorderSizePixel, part.Parent = color or tint, 0, swatch
		local edge = Instance.new("UICorner")
		edge.CornerRadius, edge.Parent = UDim.new(0, if round then 20 else 2), part
	end

	if id == "SpringLauncher" then
		shape(19, 8, 26, 4, 0, bright)
		shape(19, 30, 26, 4, 0, bright)
		for i = 1, 3 do
			shape(19, 6 + i * 6, 16, 3, if i == 2 then 23 else -23, tint)
		end
	elseif id == "ConveyorBelt" then
		shape(19, 24, 28, 11, 0, tint, true)
		for i = 1, 3 do
			shape(i * 8 + 3, 24, 5, 5, 0, darkBg, true)
		end
		shape(18, 11, 20, 3, 0, bright)
		shape(24, 9, 8, 3, 30, bright)
		shape(24, 13, 8, 3, -30, bright)
	elseif id == "IndustrialFan" then
		for i = 1, 4 do
			local a = i * math.pi / 2
			shape(19 + 8 * math.cos(a), 19 + 8 * math.sin(a), 13, 7, 35 + i * 90, tint, true)
		end
		shape(19, 19, 7, 7, 0, bright, true)
	elseif id == "PistonCrusher" then
		shape(19, 9, 18, 7, 0, tint)
		shape(19, 15, 7, 10, 0, bright)
		shape(19, 21, 24, 4, 0, bright)
		shape(19, 31, 24, 4, 0, tint)
	elseif id == "WreckingBall" then
		shape(20, 11, 3, 16, 20, bright)
		shape(17, 23, 18, 18, 0, tint, true)
		shape(14, 20, 5, 3, -30, white)
	elseif id == "SpinningHammer" then
		shape(18, 20, 5, 24, 40, bright)
		shape(23, 12, 20, 10, 40, tint)
		shape(24, 11, 10, 2, 40, white)
	elseif id == "LaunchRamp" then
		shape(19, 19, 28, 4, -35, bright)
		shape(29, 21, 4, 20, 0, tint)
		shape(19, 29, 24, 4, 0, tint)
	elseif id == "ExplosiveBarrel" then
		shape(19, 19, 18, 24, 0, tint)
		for _, y in { 10, 28 } do
			shape(19, y, 22, 3, 0, bright)
		end
		shape(19, 19, 9, 9, 45, white)
	else
		shape(19, 26, 26, 5, 0, tint)
		shape(19, 20, 15, 4, 0, bright)
		shape(16, 11, 10, 3, 42, bright)
		shape(22, 11, 10, 3, -42, bright)
	end
end
