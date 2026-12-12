--!strict
-- Realistic suburban house & yard-prop builder for Slice 5 Suburban Cul-de-Sac (preserves all smashable/pool/BBQ mechanics).

local PartUtil = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WorldPartUtil"))
local Decor = require(script.Parent:WaitForChild("DistrictDecorUtil"))

export type HouseSpec = {
	Name: string,
	Origin: Vector3,
	YawDeg: number,
	SidingColor: Color3,
	BrickColor: Color3,
	RoofColor: Color3,
	GarageSide: number, -- -1 = local left, +1 = local right
}

local SuburbanHouseBuilder = {}
local P = Decor.Palette

local function makeSmashable(part: BasePart, list: { BasePart })
	part:SetAttribute("SmashableHousePart", true)
	part:SetAttribute("Destructible", true)
	part:SetAttribute("Grabbable", true)
	part:SetAttribute("PropZone", "SuburbanCulDeSac")
	table.insert(list, part)
	part.Touched:Connect(function(hit: BasePart)
		if part.Anchored and hit.AssemblyLinearVelocity.Magnitude >= 32 then
			part.Anchored = false
			part:SetAttribute("Broken", true)
			part:SetAttribute("IsDebris", true)
			part:ApplyImpulse((hit.AssemblyLinearVelocity.Unit * 35 + Vector3.new(0, 24, 0)) * math.clamp(part.AssemblyMass, 1, 10))
		end
	end)
end

local function addFramedWindow(m: Model, cf: CFrame, localPos: Vector3, trimC: Color3)
	local glassC = Color3.fromRGB(54, 72, 88)
	PartUtil.MakePart({ Name = "WinFrame", Size = Vector3.new(3.8, 3.8, 0.34), CFrame = cf * CFrame.new(localPos), Color = trimC, Material = Enum.Material.Wood, Parent = m })
	PartUtil.MakePart({ Name = "WinGlass", Size = Vector3.new(3.2, 3.2, 0.2), CFrame = cf * CFrame.new(localPos + Vector3.new(0, 0, -0.14)), Color = glassC, Material = Enum.Material.Glass, Transparency = 0.2, Parent = m })
	PartUtil.MakePart({ Name = "WinMullionV", Size = Vector3.new(0.18, 3.3, 0.22), CFrame = cf * CFrame.new(localPos + Vector3.new(0, 0, -0.2)), Color = trimC, Material = Enum.Material.Wood, Parent = m })
	PartUtil.MakePart({ Name = "WinMullionH", Size = Vector3.new(3.3, 0.18, 0.22), CFrame = cf * CFrame.new(localPos + Vector3.new(0, 0, -0.2)), Color = trimC, Material = Enum.Material.Wood, Parent = m })
end

function SuburbanHouseBuilder.BuildHouse(parent: Folder, spec: HouseSpec, smashList: { BasePart })
	local m = Instance.new("Model")
	m.Name = spec.Name
	local cf = CFrame.new(spec.Origin) * CFrame.Angles(0, math.rad(spec.YawDeg), 0)
	local trimC = Color3.fromRGB(224, 222, 214)
	local gutterC = P.Gunmetal

	-- Grounded concrete foundation plinth (extends below lawn so zero floating gaps)
	PartUtil.MakePart({ Name = "Foundation", Size = Vector3.new(17.2, 2.4, 15.2), CFrame = cf * CFrame.new(0, -0.8, 0), Color = P.DarkConcrete, Material = Enum.Material.Concrete, Parent = m })
	-- Lower weathered brick wainscot + upper muted siding core
	PartUtil.MakePart({ Name = "BrickBase", Size = Vector3.new(16.4, 3.8, 14.4), CFrame = cf * CFrame.new(0, 2.3, 0), Color = spec.BrickColor, Material = Enum.Material.Brick, Parent = m })
	PartUtil.MakePart({ Name = "HouseCore", Size = Vector3.new(16.0, 6.8, 14.0), CFrame = cf * CFrame.new(0, 7.4, 0), Color = spec.SidingColor, Material = Enum.Material.WoodPlanks, Parent = m })
	PartUtil.MakePart({ Name = "BeltTrim", Size = Vector3.new(16.6, 0.35, 14.6), CFrame = cf * CFrame.new(0, 4.2, 0), Color = trimC, Material = Enum.Material.Wood, Parent = m })

	-- Attached garage wing aligned with driveway (local X = garageSide * 10.5)
	local gx = spec.GarageSide * 10.5
	PartUtil.MakePart({ Name = "GarageFoundation", Size = Vector3.new(9.4, 2.4, 13.4), CFrame = cf * CFrame.new(gx, -0.8, 0), Color = P.DarkConcrete, Material = Enum.Material.Concrete, Parent = m })
	PartUtil.MakePart({ Name = "GarageBody", Size = Vector3.new(9.0, 8.6, 13.0), CFrame = cf * CFrame.new(gx, 4.7, 0), Color = spec.SidingColor, Material = Enum.Material.WoodPlanks, Parent = m })
	PartUtil.MakePart({ Name = "GarageDoor", Size = Vector3.new(7.4, 6.6, 0.35), CFrame = cf * CFrame.new(gx, 3.7, -6.55), Color = Color3.fromRGB(208, 206, 198), Material = Enum.Material.Metal, Parent = m })
	local garageRoof = PartUtil.MakePart({ Name = "GarageRoof", Size = Vector3.new(9.8, 0.9, 13.8), CFrame = cf * CFrame.new(gx, 9.4, 0), Color = spec.RoofColor, Material = Enum.Material.Slate, Parent = m })
	makeSmashable(garageRoof, smashList)

	-- Porch deck, steps, front door, and framed mullioned windows
	PartUtil.MakePart({ Name = "PorchDeck", Size = Vector3.new(10.6, 0.9, 3.8), CFrame = cf * CFrame.new(0, 0.45, -8.8), Color = Color3.fromRGB(136, 114, 92), Material = Enum.Material.WoodPlanks, Parent = m })
	PartUtil.MakePart({ Name = "DoorFrame", Size = Vector3.new(4.2, 7.2, 0.4), CFrame = cf * CFrame.new(0, 4.2, -7.15), Color = trimC, Material = Enum.Material.Wood, Parent = m })
	PartUtil.MakePart({ Name = "FrontDoor", Size = Vector3.new(3.5, 6.7, 0.45), CFrame = cf * CFrame.new(0, 4.05, -7.25), Color = Color3.fromRGB(92, 54, 38), Material = Enum.Material.Wood, Parent = m })
	addFramedWindow(m, cf, Vector3.new(-5.1, 6.6, -7.12), trimC)
	addFramedWindow(m, cf, Vector3.new(5.1, 6.6, -7.12), trimC)

	-- Smashable upper architectural parts: porch canopy, columns, shutters, gutters, chimney & charcoal shingle roofs
	makeSmashable(PartUtil.MakePart({ Name = "PorchCanopy", Size = Vector3.new(11.4, 0.75, 4.4), CFrame = cf * CFrame.new(0, 8.6, -9.0), Color = spec.RoofColor, Material = Enum.Material.Slate, Parent = m }), smashList)
	for _, px in { -4.6, 4.6 } do
		makeSmashable(PartUtil.MakePart({ Name = "PorchPost", Size = Vector3.new(0.65, 7.4, 0.65), CFrame = cf * CFrame.new(px, 4.5, -10.3), Color = trimC, Material = Enum.Material.Wood, Parent = m }), smashList)
	end
	makeSmashable(PartUtil.MakePart({ Name = "Chimney", Size = Vector3.new(2.3, 5.8, 2.3), CFrame = cf * CFrame.new(-4.8 * spec.GarageSide, 14.2, 3.2), Color = spec.BrickColor, Material = Enum.Material.Brick, Parent = m }), smashList)
	for _, side in { { -4.4, 90, -8.5 }, { 4.4, -90, 8.5 } } do
		local w = Instance.new("WedgePart")
		w.Name, w.Size = "RoofSlope", Vector3.new(15.6, 4.8, 8.8)
		w.CFrame = cf * CFrame.new(side[1], 13.1, 0) * CFrame.Angles(0, math.rad(side[2]), 0)
		w.Color, w.Material, w.Anchored, w.CanCollide = spec.RoofColor, Enum.Material.Slate, true, true
		w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		w.Parent = m
		makeSmashable(w, smashList)
		makeSmashable(PartUtil.MakePart({ Name = "Gutter", Size = Vector3.new(0.45, 0.45, 15.8), CFrame = cf * CFrame.new(side[3], 10.6, 0), Color = gutterC, Material = Enum.Material.Metal, Parent = m }), smashList)
	end
	m.Parent = parent
end

function SuburbanHouseBuilder.BuildYardProps(props: Folder)
	local lawnY = 0.4
	local fenceC = Color3.fromRGB(134, 108, 80)

	-- Unanchored knockable wooden privacy fences along front & side yard edges
	local fences = {
		{ Vector3.new(-39, lawnY + 2.1, 148), 90 }, { Vector3.new(-39, lawnY + 2.1, 186), 90 },
		{ Vector3.new(39, lawnY + 2.1, 148), 90 }, { Vector3.new(39, lawnY + 2.1, 186), 90 },
		{ Vector3.new(-18, lawnY + 2.1, 201), 0 }, { Vector3.new(24, lawnY + 2.1, 201), 0 },
		{ Vector3.new(-70, lawnY + 2.4, 188), 0 }, { Vector3.new(70, lawnY + 2.4, 188), 0 },
	}
	for i, f in fences do
		local p = PartUtil.MakePart({ Name = "PrivacyFence_" .. i, Size = Vector3.new(11, 4.2, 0.55), CFrame = CFrame.new(f[1]) * CFrame.Angles(0, math.rad(f[2]), 0), Color = fenceC, Material = Enum.Material.WoodPlanks, Anchored = false, Parent = props })
		p:SetAttribute("Destructible", true); p:SetAttribute("Grabbable", true); p:SetAttribute("PropZone", "SuburbanCulDeSac")
	end

	-- 3 unanchored curbside mailboxes + rolling residential trash bins
	for i, pos in { Vector3.new(-36, 0.6, 170), Vector3.new(3.5, 0.6, 198), Vector3.new(36, 0.6, 170) } do
		local m = Instance.new("Model")
		m.Name = "Mailbox_" .. i
		local post = PartUtil.MakePart({ Name = "Post", Size = Vector3.new(0.45, 3.8, 0.45), CFrame = CFrame.new(pos + Vector3.new(0, 1.9, 0)), Color = P.Bark, Material = Enum.Material.Wood, Anchored = false, Parent = m })
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "Box", Size = Vector3.new(1.1, 0.95, 1.9), CFrame = CFrame.new(pos + Vector3.new(0, 4.1, 0)), Color = P.Gunmetal, Material = Enum.Material.Metal, Anchored = false, Parent = m }), post)
		m.PrimaryPart = post
		PartUtil.TagProp(m, "SuburbanCulDeSac", "Mailbox")
		m.Parent = props
	end
	for i, pos in { Vector3.new(-36.5, 0.6, 156.5), Vector3.new(36.5, 0.6, 156.5), Vector3.new(18, 0.6, 198) } do
		local bin = PartUtil.MakePart({ Name = "TrashBin_" .. i, Size = Vector3.new(2.0, 3.1, 2.0), CFrame = CFrame.new(pos + Vector3.new(0, 1.55, 0)), Color = if i % 2 == 0 then P.Gunmetal else Color3.fromRGB(54, 86, 62), Material = Enum.Material.SmoothPlastic, Anchored = false, Parent = props })
		bin:SetAttribute("Destructible", true); bin:SetAttribute("Grabbable", true); bin:SetAttribute("PropZone", "SuburbanCulDeSac")
	end

	-- Parked driveway basketball hoop (West driveway) + utility trailer (East driveway)
	PartUtil.MakePart({ Name = "HoopPole", Size = Vector3.new(0.45, 9.6, 0.45), CFrame = CFrame.new(-41, lawnY + 4.8, 156.8), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = props })
	PartUtil.MakePart({ Name = "HoopBoard", Size = Vector3.new(3.6, 2.4, 0.22), CFrame = CFrame.new(-41, lawnY + 9.2, 157.6), Color = Color3.fromRGB(224, 224, 220), Material = Enum.Material.SmoothPlastic, Parent = props })
	local trailer = PartUtil.MakePart({ Name = "DrivewayTrailer", Size = Vector3.new(6.8, 1.8, 4.2), CFrame = CFrame.new(40.5, lawnY + 1.4, 163), Color = Color3.fromRGB(78, 86, 94), Material = Enum.Material.Metal, Anchored = false, Parent = props })
	trailer:SetAttribute("Destructible", true); trailer:SetAttribute("Grabbable", true); trailer:SetAttribute("PropZone", "SuburbanCulDeSac")

	-- Backyard Swimming Pool (West yard at -58, 206) with stone coping rim, teal water & bouncy floatie
	local px, pz = -58, 206
	PartUtil.MakePart({ Name = "PoolWater", Size = Vector3.new(18, 0.2, 11), CFrame = CFrame.new(px, lawnY + 0.1, pz), Color = Color3.fromRGB(48, 152, 178), Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false, Parent = props })
	for _, rim in { { 0, -6.1, 20.4, 1.2 }, { 0, 6.1, 20.4, 1.2 }, { -9.6, 0, 1.2, 11 }, { 9.6, 0, 1.2, 11 } } do
		PartUtil.MakePart({ Name = "PoolRim", Size = Vector3.new(rim[3], 0.4, rim[4]), CFrame = CFrame.new(px + rim[1], lawnY + 0.2, pz + rim[2]), Color = P.SidewalkConcrete, Material = Enum.Material.Concrete, Parent = props })
	end
	local floatie = PartUtil.MakePart({ Name = "PoolFloatie", Size = Vector3.new(0.9, 4.6, 4.6), CFrame = CFrame.new(px + 2, lawnY + 1.2, pz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(204, 86, 128), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Anchored = false, Parent = props })
	floatie.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.3, 0.92)
	floatie:SetAttribute("Destructible", true); floatie:SetAttribute("Grabbable", true); floatie:SetAttribute("PropZone", "SuburbanCulDeSac")

	-- Backyard Concrete Patio, BBQ Grill & Muted Patio Chairs (East yard at 58, 206)
	local bx, bz = 58, 206
	PartUtil.MakePart({ Name = "PatioSlab", Size = Vector3.new(18, 0.2, 14), CFrame = CFrame.new(bx, lawnY + 0.1, bz), Color = P.DrivewayConcrete, Material = Enum.Material.Concrete, Parent = props })
	local bbq = Instance.new("Model")
	bbq.Name = "BBQGrill"
	local body = PartUtil.MakePart({ Name = "GrillBody", Size = Vector3.new(3.2, 1.6, 2.2), CFrame = CFrame.new(bx, lawnY + 3.0, bz), Color = Color3.fromRGB(36, 38, 44), Material = Enum.Material.Metal, Anchored = false, Parent = bbq })
	PartUtil.WeldTo(PartUtil.MakePart({ Name = "GrillCoals", Size = Vector3.new(2.8, 0.3, 1.8), CFrame = CFrame.new(bx, lawnY + 3.9, bz), Color = Color3.fromRGB(238, 86, 32), Material = Enum.Material.Neon, Anchored = false, Parent = bbq }), body)
	PartUtil.WeldTo(PartUtil.MakePart({ Name = "GrillStand", Size = Vector3.new(2.4, 2.0, 1.6), CFrame = CFrame.new(bx, lawnY + 1.2, bz), Color = P.Gunmetal, Material = Enum.Material.Metal, Anchored = false, Parent = bbq }), body)
	bbq.PrimaryPart = body
	PartUtil.TagProp(bbq, "SuburbanCulDeSac", "BBQGrill")
	bbq.Parent = props

	local chairColors = { Color3.fromRGB(142, 108, 78), Color3.fromRGB(82, 102, 98), Color3.fromRGB(128, 96, 86) }
	for i, offset in { Vector3.new(-5.5, 0, -2), Vector3.new(-5.5, 0, 3.5), Vector3.new(5.5, 0, 1.5) } do
		local c = PartUtil.MakePart({ Name = "PatioChair_" .. i, Size = Vector3.new(2.3, 2.3, 2.3), CFrame = CFrame.new(bx + offset.X, lawnY + 1.35, bz + offset.Z), Color = chairColors[i], Material = Enum.Material.WoodPlanks, Anchored = false, Parent = props })
		c:SetAttribute("Destructible", true); c:SetAttribute("Grabbable", true); c:SetAttribute("PropZone", "SuburbanCulDeSac")
	end
end

return SuburbanHouseBuilder
