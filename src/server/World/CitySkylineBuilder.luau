--!strict
-- Builds the seamless 3000x3000 urban ground perimeter, outer aprons, and anchored downtown skyline towers.

local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))

local CitySkylineBuilder = {}

local TOWER_ANCHOR_Y = -20

type TowerStyle = {
	wall: Color3,
	mat: Enum.Material,
	reflectance: number,
	spandrel: Color3,
	mullion: Color3,
}

local STYLES: { TowerStyle } = {
	{ wall = Color3.fromRGB(48, 62, 76), mat = Enum.Material.Glass, reflectance = 0.36, spandrel = Color3.fromRGB(34, 40, 48), mullion = Color3.fromRGB(28, 32, 38) },
	{ wall = Color3.fromRGB(124, 126, 128), mat = Enum.Material.Concrete, reflectance = 0.0, spandrel = Color3.fromRGB(52, 58, 66), mullion = Color3.fromRGB(42, 46, 52) },
	{ wall = Color3.fromRGB(150, 144, 132), mat = Enum.Material.Limestone, reflectance = 0.0, spandrel = Color3.fromRGB(64, 68, 74), mullion = Color3.fromRGB(46, 48, 52) },
	{ wall = Color3.fromRGB(42, 50, 60), mat = Enum.Material.SmoothPlastic, reflectance = 0.28, spandrel = Color3.fromRGB(62, 68, 76), mullion = Color3.fromRGB(30, 34, 40) },
	{ wall = Color3.fromRGB(84, 90, 98), mat = Enum.Material.Metal, reflectance = 0.14, spandrel = Color3.fromRGB(40, 44, 50), mullion = Color3.fromRGB(32, 36, 42) },
}

-- Inner hero skyline ring strictly clear of the expanded 3x playable city & landmarks (|X|>=560, Z<=-390, Z>=470)
local INNER_TOWERS = {
	-- North downtown skyline (south edges <= -395, strictly clear of Z=-360 & North landmarks)
	{ -490, -418, 42, 142, 40 }, { -370, -424, 40, 178, 40 }, { -248, -426, 42, 146, 38 },
	{ -122, -430, 40, 198, 40 }, { 14, -428, 42, 162, 38 }, { 142, -424, 40, 184, 40 },
	{ 274, -420, 40, 148, 40 }, { 402, -418, 40, 166, 38 }, { 508, -416, 40, 136, 38 },
	-- South skyline (north edges >= 475, strictly clear of Z=440 & Skyline Safehouse)
	{ -485, 498, 42, 134, 40 }, { -358, 504, 42, 168, 40 }, { -228, 508, 40, 142, 38 },
	{ -92, 506, 42, 182, 40 }, { 46, 504, 40, 152, 40 }, { 184, 500, 42, 164, 38 },
	{ 322, 496, 40, 138, 38 }, { 456, 494, 40, 128, 38 },
	-- West wing (east edges <= -565, strictly clear of West Police Precinct X=-468)
	{ -588, -300, 40, 138, 42 }, { -594, -175, 40, 172, 42 }, { -592, -45, 42, 188, 40 },
	{ -590, 88, 40, 148, 40 }, { -588, 224, 40, 162, 40 }, { -586, 358, 40, 132, 40 },
	-- East wing (west edges >= 565, strictly clear of East Docks Stunt Yard X=468)
	{ 588, -300, 40, 146, 42 }, { 594, -175, 40, 184, 42 }, { 592, -45, 42, 168, 40 },
	{ 590, 88, 40, 142, 40 }, { 588, 224, 40, 174, 40 }, { 586, 358, 40, 136, 40 },
}

-- Distant outer perimeter blocks & mid-rises for layered metropolitan depth
local OUTER_BLOCKS = {
	{ -540, -528, 56, 108, 52 }, { -370, -538, 52, 148, 50 }, { -195, -544, 54, 122, 52 },
	{ -15, -542, 52, 164, 50 }, { 165, -538, 54, 132, 52 }, { 345, -532, 52, 118, 50 }, { 520, -524, 52, 104, 50 },
	{ -520, 598, 54, 106, 50 }, { -345, 608, 52, 138, 52 }, { -165, 614, 56, 118, 50 },
	{ 20, 612, 52, 154, 52 }, { 205, 606, 54, 126, 50 }, { 385, 600, 52, 112, 50 }, { 540, 592, 52, 102, 50 },
	{ -692, -310, 52, 110, 54 }, { -698, -145, 54, 146, 52 }, { -696, 25, 52, 128, 54 },
	{ -692, 195, 54, 118, 52 }, { -688, 365, 52, 104, 52 },
	{ 692, -310, 52, 116, 54 }, { 698, -145, 54, 152, 52 }, { 696, 25, 52, 124, 54 },
	{ 692, 195, 54, 134, 52 }, { 688, 365, 52, 108, 52 },
}

function CitySkylineBuilder.BuildPerimeterGround(root: Folder): Folder
	local perim = Instance.new("Folder")
	perim.Name = "UrbanPerimeterGround"
	perim.Parent = root

	-- Seamless 3000x16x3000 urban ground expanse with top strictly at Y = -0.25 (below BaseplateTop = 0.0, zero Z-fighting)
	local groundY = -8.25
	local groundC = Color3.fromRGB(64, 66, 70)
	PartUtil.MakePart({ Name = "PerimeterGroundNorth", Size = Vector3.new(3000, 16, 1442), CFrame = CFrame.new(0, groundY, -779), Color = groundC, Material = Enum.Material.Concrete, CastShadow = false, Parent = perim })
	PartUtil.MakePart({ Name = "PerimeterGroundSouth", Size = Vector3.new(3000, 16, 1542), CFrame = CFrame.new(0, groundY, 729), Color = groundC, Material = Enum.Material.Concrete, CastShadow = false, Parent = perim })
	PartUtil.MakePart({ Name = "PerimeterGroundWest", Size = Vector3.new(1492, 16, 16), CFrame = CFrame.new(-754, groundY, -50), Color = groundC, Material = Enum.Material.Concrete, CastShadow = false, Parent = perim })
	PartUtil.MakePart({ Name = "PerimeterGroundEast", Size = Vector3.new(1492, 16, 16), CFrame = CFrame.new(754, groundY, -50), Color = groundC, Material = Enum.Material.Concrete, CastShadow = false, Parent = perim })

	-- Perimeter concrete aprons (top = 0.0, +0.25 above PerimeterGround) strictly outside expanded playable basin X[-540,540], Z[-360,440]
	local apronC = Color3.fromRGB(96, 98, 100)
	local roadC = Color3.fromRGB(46, 48, 52)
	local aprons = {
		{ name = "NorthApron", size = Vector3.new(1560, 0.25, 220), pos = Vector3.new(0, -0.125, -470) },
		{ name = "SouthApron", size = Vector3.new(1560, 0.25, 220), pos = Vector3.new(0, -0.125, 550) },
		{ name = "WestApron", size = Vector3.new(240, 0.25, 800), pos = Vector3.new(-660, -0.125, 40) },
		{ name = "EastApron", size = Vector3.new(240, 0.25, 800), pos = Vector3.new(660, -0.125, 40) },
	}
	for _, a in aprons do
		PartUtil.MakePart({ Name = a.name, Size = a.size, CFrame = CFrame.new(a.pos), Color = apronC, Material = Enum.Material.Concrete, CastShadow = false, Parent = perim })
	end

	-- Distant perimeter avenues (top = 0.2, +0.20 above aprons) framing the outer skyline ring
	local avenues = {
		{ name = "NorthRingRoad", size = Vector3.new(1320, 0.2, 26), pos = Vector3.new(0, 0.1, -460) },
		{ name = "SouthRingRoad", size = Vector3.new(1320, 0.2, 26), pos = Vector3.new(0, 0.1, 540) },
		{ name = "WestRingRoad", size = Vector3.new(26, 0.2, 974), pos = Vector3.new(-647, 0.1, 40) },
		{ name = "EastRingRoad", size = Vector3.new(26, 0.2, 974), pos = Vector3.new(647, 0.1, 40) },
	}
	for _, r in avenues do
		PartUtil.MakePart({ Name = r.name, Size = r.size, CFrame = CFrame.new(r.pos), Color = roadC, Material = Enum.Material.Asphalt, CastShadow = false, Parent = perim })
	end

	return perim
end

local function makeStatic(parent: Folder, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, refl: number?, shape: Enum.PartType?)
	PartUtil.MakePart({ Name = name, Size = size, CFrame = cf, Color = col, Material = mat, Reflectance = refl, Shape = shape, CanCollide = false, CastShadow = false, Parent = parent })
end

local function buildHeroTower(parent: Folder, idx: number, t: { number })
	local x, z, w, topH, d = t[1], t[2], t[3], t[4], t[5]
	local style = STYLES[((idx - 1) % #STYLES) + 1]
	local totalH = topH - TOWER_ANCHOR_Y
	local centerY = TOWER_ANCHOR_Y + totalH * 0.5
	makeStatic(parent, "SkyTower_" .. idx, Vector3.new(w, totalH, d), CFrame.new(x, centerY, z), style.wall, style.mat, style.reflectance)

	local bandStep = if topH >= 150 then 22 else 20
	for by = 18, topH - 10, bandStep do
		makeStatic(parent, "TowerSpandrel", Vector3.new(w + 0.9, 2.2, d + 0.9), CFrame.new(x, by, z), style.spandrel, Enum.Material.SmoothPlastic)
	end
	local hx, hz = w * 0.5 + 0.2, d * 0.5 + 0.2
	for _, sx in { -hx, hx } do
		for _, sz in { -hz, hz } do
			makeStatic(parent, "CornerMullion", Vector3.new(1.2, totalH, 1.2), CFrame.new(x + sx, centerY, z + sz), style.mullion, Enum.Material.Metal)
		end
	end

	makeStatic(parent, "RoofParapet_" .. idx, Vector3.new(w + 1.4, 2.4, d + 1.4), CFrame.new(x, topH + 1.2, z), style.spandrel, Enum.Material.Concrete)
	local phH = 7 + (idx % 3) * 3
	makeStatic(parent, "MechPenthouse_" .. idx, Vector3.new(w * 0.56, phH, d * 0.56), CFrame.new(x, topH + 2.4 + phH * 0.5, z), Color3.fromRGB(64, 68, 74), Enum.Material.Metal)
	if idx % 2 == 1 then
		local spireH = 16 + (idx % 3) * 6
		local spireBase = topH + 2.4 + phH
		makeStatic(parent, "SkySpire_" .. idx, Vector3.new(1.1, spireH, 1.1), CFrame.new(x, spireBase + spireH * 0.5, z), Color3.fromRGB(98, 104, 112), Enum.Material.Metal)
		makeStatic(parent, "AviationBeacon_" .. idx, Vector3.new(1.5, 1.5, 1.5), CFrame.new(x, spireBase + spireH + 0.75, z), Color3.fromRGB(190, 42, 42), Enum.Material.Neon, nil, Enum.PartType.Ball)
	end
end

function CitySkylineBuilder.BuildSkyline(parent: Folder): Folder
	local skyline = Instance.new("Folder")
	skyline.Name = "DistantSkyline"
	skyline.Parent = parent

	for i, t in INNER_TOWERS do
		buildHeroTower(skyline, i, t)
	end
	for i, b in OUTER_BLOCKS do
		local x, z, w, topH, d = b[1], b[2], b[3], b[4], b[5]
		local style = STYLES[((i + 1) % #STYLES) + 1]
		local totalH = topH - TOWER_ANCHOR_Y
		local centerY = TOWER_ANCHOR_Y + totalH * 0.5
		makeStatic(skyline, "OuterCityBlock_" .. i, Vector3.new(w, totalH, d), CFrame.new(x, centerY, z), style.wall, style.mat, style.reflectance * 0.8)
		makeStatic(skyline, "OuterCap_" .. i, Vector3.new(w * 0.62, 5, d * 0.62), CFrame.new(x, topH + 2.5, z), style.spandrel, Enum.Material.Concrete)
	end
	return skyline
end

return CitySkylineBuilder
