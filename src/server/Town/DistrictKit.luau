--!strict
-- Local coordinates relative to the center of each plot. Front entrances face -Z.
local Kit = {}
local v = Vector3.new
local white = Color3.fromHex("F9FBFF")

function Kit.plot(parent: Instance, name: string, origin: Vector3)
	local model = Instance.new("Model")
	model.Name, model.WorldPivot, model.Parent = name, CFrame.new(origin), parent
	return function(label: string, size: Vector3, offset: Vector3, tint: Color3, solid: boolean?, mat: Enum.Material?)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = label, size, CFrame.new(origin + offset)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, solid == true, false, solid == true
		p.CastShadow = solid == true and size.Y > 4
		p.Color, p.Material = tint, mat or Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
end
export type Plot = typeof(Kit.plot(workspace, "", Vector3.zero))

function Kit.typeOn(part: Part, text: string, color: Color3?)
	local face = Instance.new("SurfaceGui")
	face.Name, face.Face, face.LightInfluence = "Lettering", Enum.NormalId.Front, 0
	face.SizingMode, face.PixelsPerStud, face.MaxDistance = Enum.SurfaceGuiSizingMode.PixelsPerStud, 16, 250
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.fromScale(0.94, 0.84), UDim2.fromScale(0.03, 0.08)
	label.TextScaled, label.Text, label.Font = true, text, Enum.Font.GothamBlack
	label.TextColor3, label.BackgroundTransparency, label.Parent = color or white, 1, face
	face.Parent = part
end

function Kit.hall(plot: Plot, height: number, title: string, primary: Color3, accent: Color3)
	local blue = Color3.fromHex("263453")
	plot("PolishedFloor", v(68, 0.4, 56), v(0, 0.8, 0), Color3.fromHex("B3C6D8"), true)
	plot("RearWall", v(68, height, 1), v(0, 1 + height / 2, 27.5), primary, true)
	plot("Header", v(68, height - 14, 1), v(0, 8 + height / 2, -27.5), primary, true)
	plot("Roof", v(70, 1.5, 58), v(0, 1.75 + height, 0), blue, true)
	plot("Canopy", v(72, 1, 7), v(0, 15.5, -29), accent, true)
	Kit.typeOn(plot("Marquee", v(52, 7, 1), v(0, 19.5, -28.5), blue), title)
	for _, s in { -1, 1 } do
		plot("Side", v(1, height, 54), v(s * 33.5, 1 + height / 2, 0), white, true)
		plot("Kickplate", v(24, 3, 1), v(s * 22, 2.5, -27.5), primary, true)
		local glass =
			plot("Window", v(24, 11, 0.5), v(s * 22, 9.5, -27.5), Color3.fromHex("8FDDFF"), true, Enum.Material.Glass)
		glass.Transparency, glass.CastShadow = 0.68, false
		for _, x in { 10.5, 22, 33.5 } do
			plot("Frame", v(1, 14, 1.5), v(s * x, 8, -27.5), blue, true)
		end
		plot("Lane", v(0.8, 0.2, 52), v(s * 8, 1.1, -1), primary)
		local lamp = plot("Strip", v(1, 0.4, 39), v(s * 16, height + 0.8, 0), white, false, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Brightness, light.Range, light.Shadows, light.Parent = 1.65, 46, false, lamp
	end
end
return Kit
