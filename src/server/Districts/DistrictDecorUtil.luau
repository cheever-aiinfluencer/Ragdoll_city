--!strict
-- Shared grounded dressing utilities for Slice 5 GTA city districts (roads, foundations, fences, lights, trees, barriers).

local PartUtil = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WorldPartUtil"))

local DistrictDecorUtil = {}

DistrictDecorUtil.BOTTOM_Y = -4.0

DistrictDecorUtil.Palette = table.freeze({
	Asphalt = Color3.fromRGB(48, 50, 54),
	WeatheredConcrete = Color3.fromRGB(142, 140, 134),
	SidewalkConcrete = Color3.fromRGB(168, 166, 160),
	CurbConcrete = Color3.fromRGB(128, 126, 122),
	DarkConcrete = Color3.fromRGB(98, 100, 104),
	DrivewayConcrete = Color3.fromRGB(154, 152, 146),
	CompactedDirt = Color3.fromRGB(112, 100, 84),
	GravelLot = Color3.fromRGB(108, 106, 100),
	RealisticGrass = Color3.fromRGB(76, 98, 62),
	RoadYellow = Color3.fromRGB(204, 168, 56),
	RoadWhite = Color3.fromRGB(214, 214, 210),
	SkidMark = Color3.fromRGB(26, 26, 28),
	Gunmetal = Color3.fromRGB(64, 68, 74),
	Galvanized = Color3.fromRGB(108, 114, 120),
	RustSteel = Color3.fromRGB(124, 62, 44),
	IndustrialYellow = Color3.fromRGB(196, 148, 34),
	HazardOrange = Color3.fromRGB(208, 92, 30),
	Bark = Color3.fromRGB(82, 62, 46),
	FoliageDark = Color3.fromRGB(56, 82, 48),
	FoliageMid = Color3.fromRGB(68, 94, 54),
	FoliageOlive = Color3.fromRGB(82, 104, 58),
	LampGlow = Color3.fromRGB(255, 232, 184),
})

local P = DistrictDecorUtil.Palette

-- Anchors a slab from Y = -4.0 up to topY so nothing ever floats.
function DistrictDecorUtil.MakeGroundedSlab(
	parent: Instance,
	name: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	topY: number,
	color: Color3,
	material: Enum.Material
): Part
	local bottomY = DistrictDecorUtil.BOTTOM_Y
	local sx, sz = math.abs(x1 - x0), math.abs(z1 - z0)
	local sy = topY - bottomY
	return PartUtil.MakePart({
		Name = name,
		Size = Vector3.new(sx, sy, sz),
		CFrame = CFrame.new((x0 + x1) * 0.5, bottomY + sy * 0.5, (z0 + z1) * 0.5),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

-- Builds road markings (faded yellow center dashes, white edge stripes, crosswalks) along X or Z at roadY + 0.1 (top roadY + 0.2).
function DistrictDecorUtil.AddRoadMarkings(
	parent: Instance,
	axis: "X" | "Z",
	startCoord: number,
	endCoord: number,
	centerCross: number,
	halfWidth: number,
	roadY: number,
	crosswalkCoords: { number }?
)
	local y = roadY + 0.1
	local lo, hi = math.min(startCoord, endCoord), math.max(startCoord, endCoord)
	local len = hi - lo
	local mid = (lo + hi) * 0.5
	local edgeOffset = halfWidth - 1.4

	for _, side in { -1, 1 } do
		if axis == "X" then
			PartUtil.MakePart({ Name = "EdgeStripe", Size = Vector3.new(len, 0.2, 0.45), CFrame = CFrame.new(mid, y, centerCross + side * edgeOffset), Color = P.RoadWhite, CanCollide = false, Parent = parent })
		else
			PartUtil.MakePart({ Name = "EdgeStripe", Size = Vector3.new(0.45, 0.2, len), CFrame = CFrame.new(centerCross + side * edgeOffset, y, mid), Color = P.RoadWhite, CanCollide = false, Parent = parent })
		end
	end

	for c = lo + 6, hi - 6, 14 do
		local skip = false
		if crosswalkCoords then
			for _, cw in crosswalkCoords do
				if math.abs(c - cw) < 6.5 then
					skip = true
					break
				end
			end
		end
		if not skip then
			if axis == "X" then
				PartUtil.MakePart({ Name = "CenterDash", Size = Vector3.new(7.0, 0.2, 0.55), CFrame = CFrame.new(c, y, centerCross), Color = P.RoadYellow, CanCollide = false, Parent = parent })
			else
				PartUtil.MakePart({ Name = "CenterDash", Size = Vector3.new(0.55, 0.2, 7.0), CFrame = CFrame.new(centerCross, y, c), Color = P.RoadYellow, CanCollide = false, Parent = parent })
			end
		end
	end

	if crosswalkCoords then
		for _, cw in crosswalkCoords do
			for o = -(halfWidth - 3.0), (halfWidth - 3.0), 3.6 do
				if axis == "X" then
					PartUtil.MakePart({ Name = "CrosswalkStripe", Size = Vector3.new(5.6, 0.2, 1.8), CFrame = CFrame.new(cw, y, centerCross + o), Color = P.RoadWhite, CanCollide = false, Parent = parent })
				else
					PartUtil.MakePart({ Name = "CrosswalkStripe", Size = Vector3.new(1.8, 0.2, 5.6), CFrame = CFrame.new(centerCross + o, y, cw), Color = P.RoadWhite, CanCollide = false, Parent = parent })
				end
			end
		end
	end
end

-- Builds a grounded concrete Jersey barrier (stepped base + sloped/narrower upper stem).
function DistrictDecorUtil.BuildJerseyBarrier(parent: Instance, name: string, cf: CFrame, len: number, anchored: boolean, zone: string?): Model
	local m = Instance.new("Model")
	m.Name = name
	local base = PartUtil.MakePart({ Name = "BarrierBase", Size = Vector3.new(len, 1.1, 1.9), CFrame = cf * CFrame.new(0, 0.55, 0), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Anchored = anchored, Parent = m })
	local upper = PartUtil.MakePart({ Name = "BarrierWall", Size = Vector3.new(len, 1.9, 0.95), CFrame = cf * CFrame.new(0, 2.05, 0), Color = P.SidewalkConcrete, Material = Enum.Material.Concrete, Anchored = anchored, Parent = m })
	if not anchored then
		PartUtil.WeldTo(upper, base)
	end
	m.PrimaryPart = base
	if zone then
		PartUtil.TagProp(m, zone, "JerseyBarrier")
	end
	m.Parent = parent
	return m
end

-- Builds a realistic chain-link fence run between p0 and p1 on baseY.
function DistrictDecorUtil.BuildChainLinkFence(parent: Instance, name: string, p0: Vector3, p1: Vector3, baseY: number, height: number)
	local delta = Vector3.new(p1.X - p0.X, 0, p1.Z - p0.Z)
	local len = delta.Magnitude
	if len < 0.5 then return end
	local mid = Vector3.new((p0.X + p1.X) * 0.5, baseY, (p0.Z + p1.Z) * 0.5)
	local yaw = math.atan2(-delta.Z, delta.X)
	local cf = CFrame.new(mid) * CFrame.Angles(0, yaw, 0)
	local m = Instance.new("Model")
	m.Name = name

	-- Semi-transparent galvanized mesh panel + top/bottom rails
	PartUtil.MakePart({ Name = "FenceMesh", Size = Vector3.new(len, height - 0.5, 0.15), CFrame = cf * CFrame.new(0, height * 0.5, 0), Color = P.Galvanized, Material = Enum.Material.DiamondPlate, Transparency = 0.62, Parent = m })
	PartUtil.MakePart({ Name = "TopRail", Size = Vector3.new(len, 0.28, 0.28), CFrame = cf * CFrame.new(0, height - 0.14, 0), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = m })
	PartUtil.MakePart({ Name = "BottomRail", Size = Vector3.new(len, 0.24, 0.24), CFrame = cf * CFrame.new(0, 0.25, 0), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = m })

	local posts = math.max(2, math.floor(len / 12) + 1)
	for i = 0, posts - 1 do
		local lx = -len * 0.5 + (len / (posts - 1)) * i
		PartUtil.MakePart({ Name = "FencePost", Size = Vector3.new(0.38, height + 0.6, 0.38), CFrame = cf * CFrame.new(lx, height * 0.5 - 0.1, 0), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = m })
	end
	m.Parent = parent
end

-- Builds a grounded streetlamp (industrial highway cobra-head or residential lamp).
function DistrictDecorUtil.BuildStreetlight(parent: Instance, name: string, pos: Vector3, armDir: Vector3, height: number, industrial: boolean)
	local m = Instance.new("Model")
	m.Name = name
	local poleC = if industrial then P.Galvanized else P.Gunmetal
	local dir = Vector3.new(armDir.X, 0, armDir.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, 1) else dir = dir.Unit end
	local yaw = math.atan2(-dir.Z, dir.X)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	PartUtil.MakePart({ Name = "Foot", Size = Vector3.new(1.5, 1.0, 1.5), CFrame = cf * CFrame.new(0, 0.5, 0), Color = P.DarkConcrete, Material = Enum.Material.Concrete, Parent = m })
	PartUtil.MakePart({ Name = "Pole", Size = Vector3.new(0.55, height, 0.55), CFrame = cf * CFrame.new(0, height * 0.5 + 0.5, 0), Color = poleC, Material = Enum.Material.Metal, Parent = m })
	local armLen = if industrial then 5.4 else 3.2
	PartUtil.MakePart({ Name = "Arm", Size = Vector3.new(armLen, 0.38, 0.38), CFrame = cf * CFrame.new(armLen * 0.5, height + 0.2, 0), Color = poleC, Material = Enum.Material.Metal, Parent = m })
	local head = PartUtil.MakePart({ Name = "Fixture", Size = Vector3.new(if industrial then 2.2 else 1.4, 0.45, 1.0), CFrame = cf * CFrame.new(armLen - 0.4, height - 0.05, 0), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = m })
	local lens = PartUtil.MakePart({ Name = "LampLens", Size = Vector3.new(if industrial then 1.8 else 1.1, 0.2, 0.75), CFrame = head.CFrame * CFrame.new(0, -0.25, 0), Color = P.LampGlow, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range = P.LampGlow, if industrial then 0.85 else 0.65, if industrial then 32 else 24
	pl.Parent = lens
	m.Parent = parent
end

-- Builds a grounded muted realistic tree (dark bark trunk + 3-lobe olive/forest foliage).
function DistrictDecorUtil.BuildTree(parent: Instance, name: string, pos: Vector3, scale: number?)
	local s = scale or 1.0
	local m = Instance.new("Model")
	m.Name = name
	local trunkH = 7.6 * s
	PartUtil.MakePart({ Name = "Trunk", Size = Vector3.new(trunkH, 1.25 * s, 1.25 * s), CFrame = CFrame.new(pos + Vector3.new(0, trunkH * 0.5 - 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = P.Bark, Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	local lobes = {
		{ Vector3.new(0, trunkH + 1.4 * s, 0), Vector3.new(7.4, 4.4, 7.4) * s, P.FoliageDark },
		{ Vector3.new(1.2 * s, trunkH + 3.0 * s, -0.8 * s), Vector3.new(5.8, 3.8, 5.8) * s, P.FoliageMid },
		{ Vector3.new(-1.0 * s, trunkH + 3.6 * s, 0.9 * s), Vector3.new(5.0, 3.4, 5.0) * s, P.FoliageOlive },
	}
	for i, l in lobes do
		PartUtil.MakePart({ Name = "Canopy_" .. i, Size = l[2], CFrame = CFrame.new(pos + l[1]), Color = l[3], Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	end
	m.Parent = parent
end

-- Builds a grounded olive/dark-green shrub cluster.
function DistrictDecorUtil.BuildBush(parent: Instance, name: string, pos: Vector3, scale: number?)
	local s = scale or 1.0
	local m = Instance.new("Model")
	m.Name = name
	PartUtil.MakePart({ Name = "BushMain", Size = Vector3.new(3.6, 2.2, 3.4) * s, CFrame = CFrame.new(pos + Vector3.new(0, 0.9 * s, 0)), Color = P.FoliageDark, Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	PartUtil.MakePart({ Name = "BushSide", Size = Vector3.new(2.6, 1.8, 2.6) * s, CFrame = CFrame.new(pos + Vector3.new(1.1 * s, 0.7 * s, 0.4 * s)), Color = P.FoliageOlive, Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	m.Parent = parent
end

return DistrictDecorUtil
