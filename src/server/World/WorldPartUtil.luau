--!strict
-- Shared low-level part, weld, signage, and prop-tagging helpers for World builders.

local WorldPartUtil = {}

export type PartSpec = {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Reflectance: number?,
	Shape: Enum.PartType?,
	Parent: Instance,
}

function WorldPartUtil.MakePart(spec: PartSpec): Part
	local part = Instance.new("Part")
	part.Name = spec.Name
	part.Size = spec.Size
	part.CFrame = spec.CFrame
	part.Color = spec.Color
	part.Material = spec.Material or Enum.Material.SmoothPlastic
	part.Anchored = if spec.Anchored ~= nil then spec.Anchored else true
	part.CanCollide = if spec.CanCollide ~= nil then spec.CanCollide else true
	if spec.CastShadow ~= nil then
		part.CastShadow = spec.CastShadow
	end
	part.Transparency = spec.Transparency or 0
	if spec.Reflectance ~= nil then
		part.Reflectance = spec.Reflectance
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if spec.Shape then
		part.Shape = spec.Shape
	end
	part.Parent = spec.Parent
	return part
end

function WorldPartUtil.WeldTo(part: BasePart, root: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

function WorldPartUtil.AddSign(part: BasePart, text: string, face: Enum.NormalId, bg: Color3, fg: Color3, lightInfluence: number?, padPx: number?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 90
	if lightInfluence ~= nil then
		gui.LightInfluence = lightInfluence
	end
	gui.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bg
	lbl.BorderSizePixel = 0
	lbl.TextColor3 = fg
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = gui
	if padPx and padPx > 0 then
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, padPx)
		pad.PaddingRight = UDim.new(0, padPx)
		pad.PaddingTop = UDim.new(0, padPx)
		pad.PaddingBottom = UDim.new(0, padPx)
		pad.Parent = lbl
	end
end

function WorldPartUtil.TagProp(model: Model, zone: string, propType: string)
	model:SetAttribute("Destructible", true)
	model:SetAttribute("Grabbable", true)
	model:SetAttribute("PropZone", zone)
	model:SetAttribute("PropType", propType)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc:SetAttribute("Destructible", true)
			desc:SetAttribute("Grabbable", true)
			desc:SetAttribute("PropZone", zone)
		end
	end
end

return WorldPartUtil
