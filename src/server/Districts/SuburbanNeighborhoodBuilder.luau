--!strict
-- Expands Sunny Cul-de-Sac into a full 5-block connected GTA Suburban Neighborhood with 4 new residential blocks,
-- drivable street grid, 16 varied houses, white picket fences, Maple Corner Bodega & Deli, and Open-House Suburban Villa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WorldPartUtil"))
local Decor = require(script.Parent:WaitForChild("DistrictDecorUtil"))
local HouseBuilder = require(script.Parent:WaitForChild("SuburbanHouseBuilder"))

type SlidingPiece = { Part: Part, Closed: CFrame, Open: CFrame }
type LotHouse = {
	Name: string,
	X: number,
	Z: number,
	YawDeg: number,
	GarageSide: number,
	DriveEndZ: number,
	Siding: Color3,
	Brick: Color3,
	Roof: Color3,
}

local SuburbanNeighborhoodBuilder = {}

local P = Decor.Palette
local ROAD_Y = WorldAnchors.Y.RoadTop -- 0.2
local LAWN_Y = 0.4
local SW_Y = WorldAnchors.Y.SidewalkTop -- 0.6
local FLOOR_Y = 0.6
local DOOR_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function mk(parent: Instance, name: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, nocoll: boolean?): Part
	return PartUtil.MakePart({
		Name = name,
		Size = sz,
		CFrame = cf,
		Color = col,
		Material = mat or Enum.Material.SmoothPlastic,
		CanCollide = if nocoll then false else true,
		Parent = parent,
	})
end

local function wireSlidingDoor(trigger: BasePart, pieces: { SlidingPiece }, title: string, openText: string, closeText: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "DoorPrompt", openText, title
	prompt.KeyboardKeyCode, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Enum.KeyCode.E, 0, 10, false
	prompt.Parent = trigger

	local isOpen, token = false, 0
	local function setOpen(open: boolean)
		if isOpen == open then return end
		isOpen = open
		token += 1
		local myToken = token
		prompt.ActionText = if open then closeText else openText
		for _, item in pieces do
			if open then item.Part.CanCollide = false end
			local tw = TweenService:Create(item.Part, DOOR_TWEEN, { CFrame = if open then item.Open else item.Closed })
			tw:Play()
			if not open then
				tw.Completed:Once(function()
					if not isOpen and token == myToken and item.Part.Parent then
						item.Part.CanCollide = true
					end
				end)
			end
		end
		if open then
			task.delay(6.0, function()
				if isOpen and token == myToken and trigger.Parent then
					setOpen(false)
				end
			end)
		end
	end
	prompt.Triggered:Connect(function() setOpen(not isOpen) end)
end

local function addSlidingGlassDoubleDoor(m: Model, centerX: number, wallZ: number, facing: number, doorW: number, doorH: number, title: string, openText: string, closeText: string)
	local darkC, glassC, handleC = Color3.fromRGB(34, 38, 44), Color3.fromRGB(168, 212, 232), Color3.fromRGB(204, 198, 182)
	local midY = FLOOR_Y + doorH * 0.5
	local leafZ = wallZ - facing * 0.62
	local leafW = doorW * 0.48
	mk(m, "DoorFrameL", Vector3.new(0.22, doorH, 1.24), CFrame.new(centerX - doorW * 0.5 + 0.11, midY, wallZ), darkC, Enum.Material.Metal)
	mk(m, "DoorFrameR", Vector3.new(0.22, doorH, 1.24), CFrame.new(centerX + doorW * 0.5 - 0.11, midY, wallZ), darkC, Enum.Material.Metal)
	mk(m, "DoorFrameTop", Vector3.new(doorW, 0.24, 1.24), CFrame.new(centerX, FLOOR_Y + doorH - 0.12, wallZ), darkC, Enum.Material.Metal)

	local pieces: { SlidingPiece } = {}
	for _, side in { -1, 1 } do
		local closedX = centerX + side * (leafW * 0.5 + 0.04)
		local openX = centerX + side * (leafW * 1.48)
		local closedCF = CFrame.new(closedX, midY, leafZ)
		local leaf = PartUtil.MakePart({
			Name = if side < 0 then "DoorLeafL" else "DoorLeafR",
			Size = Vector3.new(leafW, doorH - 0.16, 0.16),
			CFrame = closedCF,
			Color = glassC,
			Material = Enum.Material.Glass,
			Transparency = 0.46,
			Reflectance = 0.25,
			Parent = m,
		})
		local hClosed = CFrame.new(centerX + side * 0.42, FLOOR_Y + 3.8, leafZ + facing * 0.16)
		local hOpen = CFrame.new(centerX + side * (0.42 + leafW * 0.96), FLOOR_Y + 3.8, leafZ + facing * 0.16)
		local handle = mk(m, "DoorHandle", Vector3.new(0.14, 1.4, 0.22), hClosed, handleC, Enum.Material.Metal, true)
		table.insert(pieces, { Part = leaf, Closed = closedCF, Open = CFrame.new(openX, midY, leafZ) })
		table.insert(pieces, { Part = handle, Closed = hClosed, Open = hOpen })
	end
	local trigger = PartUtil.MakePart({
		Name = "DoorTrigger",
		Size = Vector3.new(doorW * 0.8, 4.0, 2.2),
		CFrame = CFrame.new(centerX, FLOOR_Y + 3.6, wallZ + facing * 0.4),
		Color = darkC,
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	wireSlidingDoor(trigger, pieces, title, openText, closeText)
end

local function addCeilingLamp(m: Model, pos: Vector3, col: Color3, range: number, brightness: number)
	local lamp = mk(m, "CeilingLamp", Vector3.new(3.6, 0.24, 1.4), CFrame.new(pos), col, Enum.Material.Neon, true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = col, range, brightness, false, lamp
end

local function buildPicketFence(parent: Instance, name: string, p0: Vector3, p1: Vector3, baseY: number)
	local delta = Vector3.new(p1.X - p0.X, 0, p1.Z - p0.Z)
	local len = delta.Magnitude
	if len < 1 then return end
	local mid = Vector3.new((p0.X + p1.X) * 0.5, baseY, (p0.Z + p1.Z) * 0.5)
	local yaw = math.atan2(-delta.Z, delta.X)
	local cf = CFrame.new(mid) * CFrame.Angles(0, yaw, 0)
	local whiteC = Color3.fromRGB(232, 230, 224)
	local m = Instance.new("Model")
	m.Name = name

	-- Crisp low-part white picket fence assembly (top/bottom rails + slat panel + posts every 8 studs)
	mk(m, "FenceBody", Vector3.new(len, 2.6, 0.16), cf * CFrame.new(0, 1.6, 0), whiteC, Enum.Material.WoodPlanks)
	mk(m, "TopRail", Vector3.new(len, 0.26, 0.34), cf * CFrame.new(0, 2.85, 0), whiteC, Enum.Material.Wood)
	mk(m, "BottomRail", Vector3.new(len, 0.24, 0.32), cf * CFrame.new(0, 0.65, 0), whiteC, Enum.Material.Wood)
	local posts = math.max(2, math.floor(len / 8) + 1)
	for i = 0, posts - 1 do
		local lx = -len * 0.5 + (len / (posts - 1)) * i
		mk(m, "PicketPost", Vector3.new(0.42, 3.4, 0.42), cf * CFrame.new(lx, 1.7, 0), whiteC, Enum.Material.Wood)
	end
	m.Parent = parent
end

local function buildRoadGridSidewalksAndLawns(root: Folder)
	local roads = Instance.new("Folder")
	roads.Name, roads.Parent = "NeighborhoodStreets", root

	-- 1. Strictly non-overlapping 24-stud asphalt road grid (RoadTop = 0.2)
	local asphaltSlabs = {
		-- Maple Lane (Z = 112, Z[100,124], split around SouthConnectorRoad X[-14,14])
		{ "MapleLane_W", -403, -14, 100, 124 },
		{ "MapleLane_E", 14, 403, 100, 124 },
		-- Oakwood Drive (Z = 250, Z[238,262], split around SouthConnectorRoad X[-14,14])
		{ "OakwoodDr_W", -403, -14, 238, 262 },
		{ "OakwoodDr_E", 14, 403, 238, 262 },
		-- Cedar Street (X = -252, X[-264,-240], Z[58,293], split cleanly at Maple Lane & Oakwood Drive)
		{ "CedarSt_N", -264, -240, 58, 100 },
		{ "CedarSt_M", -264, -240, 124, 238 },
		{ "CedarSt_S", -264, -240, 262, 293 },
		-- Birch Street (X = 252, X[240,264], Z[58,293], split cleanly at Maple Lane & Oakwood Drive)
		{ "BirchSt_N", 240, 264, 58, 100 },
		{ "BirchSt_M", 240, 264, 124, 238 },
		{ "BirchSt_S", 240, 264, 262, 293 },
		-- Residential Cross-Links framing Sunny Cul-de-Sac (X = -126 & X = 126, Z[124,238])
		{ "WestCrossLink", -138, -114, 124, 238 },
		{ "EastCrossLink", 114, 138, 124, 238 },
	}
	for _, s in asphaltSlabs do
		Decor.MakeGroundedSlab(roads, s[1], s[2], s[3], s[4], s[5], ROAD_Y, P.Asphalt, Enum.Material.Asphalt)
	end

	-- Clean dead-end curb caps & reflective bollards at the North ends of Cedar St & Birch St (Z[56,58])
	for _, cx in { -252, 252 } do
		Decor.MakeGroundedSlab(roads, "DeadEndCap_" .. cx, cx - 12, cx + 12, 56, 58, SW_Y, P.SidewalkConcrete, Enum.Material.Concrete)
		for _, dx in { -8, 0, 8 } do
			mk(roads, "DeadEndBollard", Vector3.new(0.7, 3.0, 0.7), CFrame.new(cx + dx, SW_Y + 1.5, 57.0), P.HazardOrange, Enum.Material.Metal)
		end
	end

	-- 2. Road markings (yellow dashes at 0.3 -> top 0.4, +0.2 above RoadTop = 0.2, crosswalks at intersections)
	local ewSegments = {
		{ -398, -266, { -391, -270 } },
		{ -238, -140, { -234, -144 } },
		{ -112, -16, { -108, -20 } },
		{ 16, 112, { 20, 108 } },
		{ 140, 238, { 144, 234 } },
		{ 266, 398, { 270, 391 } },
	}
	for _, seg in ewSegments do
		Decor.AddRoadMarkings(roads, "X", seg[1], seg[2], 112, 12, ROAD_Y, seg[3])
		Decor.AddRoadMarkings(roads, "X", seg[1], seg[2], 250, 12, ROAD_Y, seg[3])
	end
	for _, rx in { -252, 252 } do
		Decor.AddRoadMarkings(roads, "Z", 60, 98, rx, 12, ROAD_Y, { 94 })
		Decor.AddRoadMarkings(roads, "Z", 126, 236, rx, 12, ROAD_Y, { 130, 232 })
		Decor.AddRoadMarkings(roads, "Z", 264, 290, rx, 12, ROAD_Y, { 268 })
	end
	for _, rx in { -126, 126 } do
		Decor.AddRoadMarkings(roads, "Z", 126, 236, rx, 12, ROAD_Y, { 130, 232 })
	end

	-- 3. Strictly non-overlapping concrete sidewalks (SidewalkTop = 0.6, inside X[-395,395] & Z[56,285])
	local sidewalks = {
		-- West-North Block (Parcel 1A & 1B)
		{ "SW_WN_FarS", -395, -264, 94, 100 }, { "SW_WN_FarE", -270, -264, 56, 94 },
		{ "SW_WN_MidS", -240, -108, 94, 100 }, { "SW_WN_MidW", -240, -234, 56, 94 },
		-- West-South Block (Parcel 2A & 2B)
		{ "SW_WS_FarN", -395, -264, 124, 130 }, { "SW_WS_FarS", -395, -264, 232, 238 }, { "SW_WS_FarE", -270, -264, 130, 232 },
		{ "SW_WS_MidN", -240, -138, 124, 130 }, { "SW_WS_MidS", -240, -138, 232, 238 },
		{ "SW_WS_MidW", -240, -234, 130, 232 }, { "SW_WS_MidE", -144, -138, 130, 232 },
		-- Sunny Cul-de-Sac West/East/South perimeter sidewalks
		{ "SW_CulEdgeW", -114, -108, 124, 238 }, { "SW_CulEdgeE", 108, 114, 124, 238 },
		{ "SW_CulSouthW", -108, -20, 236, 238 }, { "SW_CulSouthE", 20, 108, 236, 238 },
		-- East-North Block (Parcel 3A & 3B)
		{ "SW_EN_MidS", 108, 240, 94, 100 }, { "SW_EN_MidE", 234, 240, 56, 94 },
		{ "SW_EN_FarS", 264, 395, 94, 100 }, { "SW_EN_FarW", 264, 270, 56, 94 },
		-- East-South Block (Parcel 4A & 4B)
		{ "SW_ES_MidN", 138, 240, 124, 130 }, { "SW_ES_MidS", 138, 240, 232, 238 },
		{ "SW_ES_MidW", 138, 144, 130, 232 }, { "SW_ES_MidE", 234, 240, 130, 232 },
		{ "SW_ES_FarN", 264, 395, 124, 130 }, { "SW_ES_FarS", 264, 395, 232, 238 }, { "SW_ES_FarW", 264, 270, 130, 232 },
		-- South Oakwood Parkway sidewalks (Z[262,285], clear of SouthConnector X[-20,20])
		{ "SW_SP_FW_N", -395, -264, 262, 268 }, { "SW_SP_FW_E", -270, -264, 268, 285 },
		{ "SW_SP_CW_N", -240, -20, 262, 268 }, { "SW_SP_CW_W", -240, -234, 268, 285 },
		{ "SW_SP_CE_N", 20, 240, 262, 268 }, { "SW_SP_CE_E", 234, 240, 268, 285 },
		{ "SW_SP_FE_N", 264, 395, 262, 268 }, { "SW_SP_FE_W", 264, 270, 268, 285 },
	}
	for _, sw in sidewalks do
		Decor.MakeGroundedSlab(roads, sw[1], sw[2], sw[3], sw[4], sw[5], SW_Y, P.SidewalkConcrete, Enum.Material.Concrete)
	end

	-- 4. Grounded green grass lawns (LAWN_Y = 0.4, strictly non-overlapping with roads 0.2 & sidewalks 0.6)
	local lawns = {
		{ "Lawn_WN_Far", -395, -270, 56, 94 },
		{ "Lawn_WN_Mid", -234, -108, 56, 94 },
		{ "Lawn_WS_Far", -395, -270, 130, 232 },
		{ "Lawn_WS_Mid", -234, -144, 130, 232 },
		{ "Lawn_EN_Mid", 108, 234, 56, 94 },
		{ "Lawn_EN_Far", 270, 395, 56, 94 },
		{ "Lawn_ES_Mid", 144, 234, 130, 232 },
		{ "Lawn_ES_Far", 270, 395, 130, 232 },
		{ "Lawn_SouthPkwy_FW", -395, -270, 268, 285 },
		{ "Lawn_SouthPkwy_CW", -234, -20, 268, 285 },
		{ "Lawn_SouthPkwy_CE", 20, 234, 268, 285 },
		{ "Lawn_SouthPkwy_FE", 270, 395, 268, 285 },
	}
	for _, l in lawns do
		Decor.MakeGroundedSlab(roads, l[1], l[2], l[3], l[4], l[5], LAWN_Y, P.RealisticGrass, Enum.Material.Grass)
	end

	-- 5. Residential streetlights along Maple Lane, Oakwood Drive, Cedar St, Birch St & Cross-Links
	for _, lx in { -360, -290, -210, -155, -72, 72, 155, 210, 290, 360 } do
		Decor.BuildStreetlight(roads, "MapleLampN_" .. lx, Vector3.new(lx, SW_Y, 96.5), Vector3.new(0, 0, 1), 12, false)
		Decor.BuildStreetlight(roads, "OakwoodLampS_" .. lx, Vector3.new(lx, SW_Y, 265.5), Vector3.new(0, 0, -1), 12, false)
	end
	for _, lz in { 76, 158, 206, 276 } do
		Decor.BuildStreetlight(roads, "CedarLamp_" .. lz, Vector3.new(-266.8, SW_Y, lz), Vector3.new(1, 0, 0), 12, false)
		Decor.BuildStreetlight(roads, "BirchLamp_" .. lz, Vector3.new(266.8, SW_Y, lz), Vector3.new(-1, 0, 0), 12, false)
	end
	for _, lz in { 156, 208 } do
		Decor.BuildStreetlight(roads, "CrossLampW_" .. lz, Vector3.new(-111.0, SW_Y, lz), Vector3.new(-1, 0, 0), 12, false)
		Decor.BuildStreetlight(roads, "CrossLampE_" .. lz, Vector3.new(111.0, SW_Y, lz), Vector3.new(1, 0, 0), 12, false)
	end
end

local function buildSixteenHousesAndFences(root: Folder, smashList: { BasePart })
	local houses = Instance.new("Folder")
	houses.Name, houses.Parent = "NeighborhoodHouses", root

	-- 16 varied suburban homes spanning West-North (3), West-South (6), East-North (3), and East-South (4)
	local lotSpecs: { LotHouse } = {
		-- West-North Block (facing South onto Maple Lane Z = 112)
		{ Name = "MapleWestHouse_1", X = -358, Z = 73, YawDeg = 180, GarageSide = -1, DriveEndZ = 94, Siding = Color3.fromRGB(168, 178, 186), Brick = Color3.fromRGB(122, 82, 68), Roof = Color3.fromRGB(50, 54, 60) },
		{ Name = "MapleWestHouse_2", X = -304, Z = 73, YawDeg = 180, GarageSide = 1, DriveEndZ = 94, Siding = Color3.fromRGB(204, 188, 158), Brick = Color3.fromRGB(134, 96, 76), Roof = Color3.fromRGB(62, 54, 48) },
		{ Name = "MapleWestHouse_3", X = -136, Z = 74, YawDeg = 180, GarageSide = 1, DriveEndZ = 94, Siding = Color3.fromRGB(144, 162, 146), Brick = Color3.fromRGB(118, 108, 98), Roof = Color3.fromRGB(48, 52, 56) },
		-- West-South Block (Parcel 2A: 4 back-to-back houses, Parcel 2B: 2 estate houses)
		{ Name = "CedarWestHouse_1", X = -358, Z = 152, YawDeg = 0, GarageSide = -1, DriveEndZ = 130, Siding = Color3.fromRGB(196, 174, 152), Brick = Color3.fromRGB(136, 86, 72), Roof = Color3.fromRGB(58, 52, 50) },
		{ Name = "CedarWestHouse_2", X = -304, Z = 152, YawDeg = 0, GarageSide = 1, DriveEndZ = 130, Siding = Color3.fromRGB(126, 146, 164), Brick = Color3.fromRGB(112, 110, 106), Roof = Color3.fromRGB(46, 50, 56) },
		{ Name = "OakwoodWestHouse_1", X = -358, Z = 210, YawDeg = 180, GarageSide = 1, DriveEndZ = 232, Siding = Color3.fromRGB(178, 148, 134), Brick = Color3.fromRGB(120, 84, 72), Roof = Color3.fromRGB(52, 50, 52) },
		{ Name = "OakwoodWestHouse_2", X = -304, Z = 210, YawDeg = 180, GarageSide = -1, DriveEndZ = 232, Siding = Color3.fromRGB(186, 184, 164), Brick = Color3.fromRGB(126, 98, 78), Roof = Color3.fromRGB(56, 58, 60) },
		{ Name = "CedarMidHouse_1", X = -188, Z = 154, YawDeg = 0, GarageSide = 1, DriveEndZ = 130, Siding = Color3.fromRGB(206, 194, 168), Brick = Color3.fromRGB(132, 92, 74), Roof = Color3.fromRGB(54, 54, 58) },
		{ Name = "OakwoodMidHouse_1", X = -188, Z = 208, YawDeg = 180, GarageSide = -1, DriveEndZ = 232, Siding = Color3.fromRGB(134, 152, 154), Brick = Color3.fromRGB(114, 102, 94), Roof = Color3.fromRGB(46, 52, 58) },
		-- East-North Block (facing South onto Maple Lane Z = 112)
		{ Name = "MapleEastHouse_1", X = 144, Z = 73, YawDeg = 180, GarageSide = -1, DriveEndZ = 94, Siding = Color3.fromRGB(188, 176, 158), Brick = Color3.fromRGB(128, 86, 70), Roof = Color3.fromRGB(56, 54, 52) },
		{ Name = "MapleEastHouse_2", X = 306, Z = 73, YawDeg = 180, GarageSide = -1, DriveEndZ = 94, Siding = Color3.fromRGB(138, 154, 142), Brick = Color3.fromRGB(118, 104, 92), Roof = Color3.fromRGB(48, 54, 52) },
		{ Name = "MapleEastHouse_3", X = 358, Z = 73, YawDeg = 180, GarageSide = 1, DriveEndZ = 94, Siding = Color3.fromRGB(174, 162, 146), Brick = Color3.fromRGB(126, 84, 72), Roof = Color3.fromRGB(58, 56, 56) },
		-- East-South Block (Parcel 4B: 4 back-to-back houses flanking the Open-House Villa in Parcel 4A)
		{ Name = "BirchEastHouse_1", X = 306, Z = 152, YawDeg = 0, GarageSide = -1, DriveEndZ = 130, Siding = Color3.fromRGB(142, 158, 172), Brick = Color3.fromRGB(116, 112, 108), Roof = Color3.fromRGB(46, 50, 58) },
		{ Name = "BirchEastHouse_2", X = 358, Z = 152, YawDeg = 0, GarageSide = 1, DriveEndZ = 130, Siding = Color3.fromRGB(202, 186, 156), Brick = Color3.fromRGB(134, 92, 74), Roof = Color3.fromRGB(62, 56, 50) },
		{ Name = "OakwoodEastHouse_1", X = 306, Z = 210, YawDeg = 180, GarageSide = 1, DriveEndZ = 232, Siding = Color3.fromRGB(168, 176, 156), Brick = Color3.fromRGB(124, 96, 80), Roof = Color3.fromRGB(52, 56, 54) },
		{ Name = "OakwoodEastHouse_2", X = 358, Z = 210, YawDeg = 180, GarageSide = -1, DriveEndZ = 232, Siding = Color3.fromRGB(186, 154, 140), Brick = Color3.fromRGB(128, 86, 74), Roof = Color3.fromRGB(54, 50, 52) },
	}

	for _, spec in lotSpecs do
		local origin = Vector3.new(spec.X, LAWN_Y, spec.Z)
		HouseBuilder.BuildHouse(houses, {
			Name = spec.Name,
			Origin = origin,
			YawDeg = spec.YawDeg,
			GarageSide = spec.GarageSide,
			SidingColor = spec.Siding,
			BrickColor = spec.Brick,
			RoofColor = spec.Roof,
		}, smashList)

		-- Grounded concrete driveway (top = 0.6, +0.20 above LAWN_Y 0.4, flush with 0.6 sidewalk -> zero Z-fighting!)
		local cf = CFrame.new(origin) * CFrame.Angles(0, math.rad(spec.YawDeg), 0)
		local gFront = cf * Vector3.new(spec.GarageSide * 10.5, 0, -6.55)
		local z0, z1 = math.min(gFront.Z, spec.DriveEndZ), math.max(gFront.Z, spec.DriveEndZ)
		Decor.MakeGroundedSlab(houses, spec.Name .. "_Driveway", gFront.X - 4.5, gFront.X + 4.5, z0, z1, SW_Y, P.DrivewayConcrete, Enum.Material.Concrete)
	end

	-- White picket fences dividing backyards & framing South Parkway + Maple Pocket Park
	local fences = Instance.new("Folder")
	fences.Name, fences.Parent = "WhitePicketFences", root
	-- Backyard dividers in deep South blocks (Z = 181)
	buildPicketFence(fences, "BackFence_WS_Far", Vector3.new(-388, 0, 181), Vector3.new(-276, 0, 181), LAWN_Y)
	buildPicketFence(fences, "BackFence_WS_Mid", Vector3.new(-228, 0, 181), Vector3.new(-150, 0, 181), LAWN_Y)
	buildPicketFence(fences, "BackFence_ES_Far", Vector3.new(276, 0, 181), Vector3.new(388, 0, 181), LAWN_Y)
	-- Side lot dividers between neighboring houses
	buildPicketFence(fences, "LotFence_WN_1", Vector3.new(-331, 0, 62), Vector3.new(-331, 0, 88), LAWN_Y)
	buildPicketFence(fences, "LotFence_WS_1", Vector3.new(-331, 0, 138), Vector3.new(-331, 0, 224), LAWN_Y)
	buildPicketFence(fences, "LotFence_EN_1", Vector3.new(332, 0, 62), Vector3.new(332, 0, 88), LAWN_Y)
	buildPicketFence(fences, "LotFence_ES_1", Vector3.new(332, 0, 138), Vector3.new(332, 0, 224), LAWN_Y)
	-- White picket fences framing the Open-House Villa estate yard & South Parkway border
	buildPicketFence(fences, "VillaFenceW", Vector3.new(150, 0, 134), Vector3.new(150, 0, 228), LAWN_Y)
	buildPicketFence(fences, "VillaFenceE", Vector3.new(228, 0, 134), Vector3.new(228, 0, 228), LAWN_Y)
	buildPicketFence(fences, "PkwyFence_FW", Vector3.new(-388, 0, 272), Vector3.new(-276, 0, 272), LAWN_Y)
	buildPicketFence(fences, "PkwyFence_CW", Vector3.new(-228, 0, 272), Vector3.new(-28, 0, 272), LAWN_Y)
	buildPicketFence(fences, "PkwyFence_CE", Vector3.new(28, 0, 272), Vector3.new(228, 0, 272), LAWN_Y)
	buildPicketFence(fences, "PkwyFence_FE", Vector3.new(276, 0, 272), Vector3.new(388, 0, 272), LAWN_Y)

	-- Maple Pocket Park in East-North Mid parcel (X[182,226], Z[62,90], right across Maple Lane from the Villa!)
	Decor.MakeGroundedSlab(fences, "PocketParkPad", 190, 218, 68, 86, SW_Y, P.DrivewayConcrete, Enum.Material.Cobblestone)
	for _, bx in { 196, 212 } do
		mk(fences, "ParkBenchSeat", Vector3.new(5.6, 0.4, 1.8), CFrame.new(bx, SW_Y + 1.4, 72.0), Color3.fromRGB(122, 86, 56), Enum.Material.WoodPlanks)
		mk(fences, "ParkBenchBack", Vector3.new(5.6, 1.4, 0.3), CFrame.new(bx, SW_Y + 2.2, 71.1), Color3.fromRGB(122, 86, 56), Enum.Material.WoodPlanks)
		mk(fences, "ParkBenchLeg", Vector3.new(4.8, 1.2, 1.4), CFrame.new(bx, SW_Y + 0.6, 72.0), P.Gunmetal, Enum.Material.Metal)
	end
end

local function buildMapleBodega(root: Folder)
	-- Enterable Maple Corner Bodega & Deli at (-188, 0.4, 82), facing South (+Z) onto Maple Lane (Z = 112), 30w x 24d x 11h
	local m = Instance.new("Model")
	m.Name = "MapleCornerBodega"
	local cx, cz, w, d, h = -188, 82, 30, 24, 11
	local frontZ, backZ = cz + d * 0.5, cz - d * 0.5 -- frontZ = 94 (flush with Maple Lane sidewalk!), backZ = 70
	local brickC, greenC, creamC = Color3.fromRGB(148, 86, 70), Color3.fromRGB(42, 86, 62), Color3.fromRGB(234, 228, 214)

	-- Checkered tiled floor (top = 0.6, +0.20 above lawn 0.4, flush with Maple Lane sidewalk -> zero Z-fighting!)
	local cols, rows = 6, 5
	local tw, td = w / cols, d / rows
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			mk(m, "BodegaTile", Vector3.new(tw, FLOOR_Y, td), CFrame.new((cx - w * 0.5) + tw * (i + 0.5), FLOOR_Y * 0.5, backZ + td * (j + 0.5)), if (i + j) % 2 == 0 then creamC else Color3.fromRGB(196, 210, 198), Enum.Material.SmoothPlastic)
		end
	end

	-- Grounded exterior brick shell + glass storefront + working sliding glass double doors ([E])
	local midY = FLOOR_Y + h * 0.5
	local innerD = d - 2.0
	mk(m, "BackWall", Vector3.new(w, h, 1.0), CFrame.new(cx, midY, backZ + 0.5), brickC, Enum.Material.Brick)
	mk(m, "WestWall", Vector3.new(1.0, h, innerD), CFrame.new(cx - w * 0.5 + 0.5, midY, cz), brickC, Enum.Material.Brick)
	mk(m, "EastWall", Vector3.new(1.0, h, innerD), CFrame.new(cx + w * 0.5 - 0.5, midY, cz), brickC, Enum.Material.Brick)
	mk(m, "RoofSlab", Vector3.new(w + 1.0, 1.2, d + 1.0), CFrame.new(cx, FLOOR_Y + h + 0.6, cz), Color3.fromRGB(60, 64, 70), Enum.Material.Concrete)
	mk(m, "RoofAC", Vector3.new(4.2, 2.2, 3.4), CFrame.new(cx - 8, FLOOR_Y + h + 2.3, cz - 3), Color3.fromRGB(122, 126, 132), Enum.Material.Metal)

	local doorW, doorH = 7.0, 8.4
	local sideW = (w - doorW) * 0.5
	for _, side in { -1, 1 } do
		local sx = cx + side * (doorW * 0.5 + sideW * 0.5)
		mk(m, "FrontWainscot", Vector3.new(sideW, 2.4, 1.0), CFrame.new(sx, FLOOR_Y + 1.2, frontZ - 0.5), greenC, Enum.Material.Concrete)
		mk(m, "FrontUpper", Vector3.new(sideW, 2.8, 1.0), CFrame.new(sx, FLOOR_Y + h - 1.4, frontZ - 0.5), brickC, Enum.Material.Brick)
		PartUtil.MakePart({ Name = "BodegaWindow", Size = Vector3.new(sideW - 1.4, h - 5.2, 0.16), CFrame = CFrame.new(sx, FLOOR_Y + 5.3, frontZ - 0.5), Color = Color3.fromRGB(168, 210, 226), Material = Enum.Material.Glass, Transparency = 0.54, Reflectance = 0.24, Parent = m })
	end
	mk(m, "DoorHeader", Vector3.new(doorW, h - doorH, 1.0), CFrame.new(cx, FLOOR_Y + doorH + (h - doorH) * 0.5, frontZ - 0.5), greenC, Enum.Material.Concrete)
	addSlidingGlassDoubleDoor(m, cx, frontZ - 0.5, 1, doorW, doorH, "Maple Corner Bodega", "Open Door", "Close Door")

	-- Striped fabric awning & MAPLE BODEGA & DELI fascia sign facing South (+Z)
	local stripes = 7
	local segW = (w - 2.0) / stripes
	for i = 0, stripes - 1 do
		local ax = cx - (w - 2.0) * 0.5 + segW * (i + 0.5)
		mk(m, "BodegaAwning", Vector3.new(segW, 0.35, 3.0), CFrame.new(ax, FLOOR_Y + 9.0, frontZ + 1.5) * CFrame.Angles(math.rad(14), 0, 0), if i % 2 == 0 then greenC else creamC, Enum.Material.Fabric)
	end
	local fascia = mk(m, "BodegaSign", Vector3.new(20.0, 2.8, 0.6), CFrame.new(cx, FLOOR_Y + h + 1.8, frontZ + 0.35), Color3.fromRGB(24, 44, 32), Enum.Material.Metal)
	PartUtil.AddSign(fascia, "MAPLE BODEGA & DELI", Enum.NormalId.Back, Color3.fromRGB(24, 52, 36), Color3.fromRGB(244, 222, 152), 0.1, 6)

	-- 4 warm overhead ceiling lamps
	for _, dx in { -7.0, 7.0 } do
		for _, dz in { -4.5, 4.5 } do
			addCeilingLamp(m, Vector3.new(cx + dx, FLOOR_Y + h - 0.16, cz + dz), Color3.fromRGB(255, 238, 206), 28, 1.45)
		end
	end

	-- 2 Stocked Grocery Shelves (West aisle) + Back Glass Drink Coolers
	local stockCols = { Color3.fromRGB(214, 68, 54), Color3.fromRGB(238, 192, 64), Color3.fromRGB(68, 152, 218), Color3.fromRGB(76, 174, 96) }
	for idx, sx in { cx - 9.2, cx - 3.6 } do
		mk(m, "GroceryShelf_" .. idx, Vector3.new(2.0, 5.4, 10.0), CFrame.new(sx, FLOOR_Y + 2.7, cz + 1.4), Color3.fromRGB(224, 220, 212), Enum.Material.Metal)
		for row = 1, 3 do
			mk(m, "GroceryStock", Vector3.new(2.24, 0.72, 9.0), CFrame.new(sx, FLOOR_Y + 1.1 + row * 1.3, cz + 1.4), stockCols[((idx + row) % #stockCols) + 1], Enum.Material.SmoothPlastic, true)
		end
	end
	mk(m, "CoolerCabinet", Vector3.new(13.0, 7.4, 2.2), CFrame.new(cx - 6.5, FLOOR_Y + 3.7, backZ + 2.2), Color3.fromRGB(48, 56, 64), Enum.Material.Metal)
	mk(m, "CoolerGlow", Vector3.new(11.4, 5.8, 0.24), CFrame.new(cx - 6.5, FLOOR_Y + 3.9, backZ + 3.35), Color3.fromRGB(168, 232, 255), Enum.Material.Neon, true)

	-- East Deli Counter, Glass Sneeze-Guard Display & Robbable Cash Register
	local counterX, counterZ = cx + 8.2, cz - 2.0
	mk(m, "DeliCounterBase", Vector3.new(2.6, 3.0, 12.0), CFrame.new(counterX, FLOOR_Y + 1.5, counterZ), greenC, Enum.Material.WoodPlanks)
	mk(m, "DeliCounterTop", Vector3.new(3.0, 0.28, 12.4), CFrame.new(counterX, FLOOR_Y + 3.14, counterZ), Color3.fromRGB(242, 240, 234), Enum.Material.Marble)
	PartUtil.MakePart({ Name = "DeliGlassCase", Size = Vector3.new(2.2, 1.8, 6.4), CFrame = CFrame.new(counterX - 0.1, FLOOR_Y + 4.18, counterZ - 2.2), Color = Color3.fromRGB(204, 234, 244), Material = Enum.Material.Glass, Transparency = 0.56, Reflectance = 0.22, Parent = m })
	for sIdx = -1, 1 do
		mk(m, "DeliTray", Vector3.new(1.5, 0.38, 1.6), CFrame.new(counterX - 0.1, FLOOR_Y + 3.55, counterZ - 2.2 + sIdx * 2.0), Color3.fromRGB(216, 152, 92), Enum.Material.SmoothPlastic, true)
	end
	local deliSign = mk(m, "DeliMenuSign", Vector3.new(0.28, 2.2, 9.6), CFrame.new(cx + w * 0.5 - 1.25, FLOOR_Y + 7.8, counterZ), Color3.fromRGB(34, 28, 24), Enum.Material.Metal, true)
	PartUtil.AddSign(deliSign, "FRESH DELI  |  SUBS & COFFEE", Enum.NormalId.Left, Color3.fromRGB(32, 48, 36), Color3.fromRGB(248, 224, 146), 0.12, 6)

	-- Robbable Cash Register (auto-wired by StoreRobberyService!)
	local regPos = Vector3.new(counterX, FLOOR_Y + 3.78, counterZ + 3.6)
	local reg = mk(m, "CashRegister", Vector3.new(1.8, 1.0, 1.4), CFrame.new(regPos) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(48, 54, 64), Enum.Material.Metal)
	mk(m, "RegScreen", Vector3.new(0.2, 0.5, 1.3), CFrame.new(regPos + Vector3.new(0.35, 0.75, 0)), Color3.fromRGB(72, 228, 134), Enum.Material.Neon, true)
	mk(m, "RegDrawer", Vector3.new(0.16, 0.22, 1.45), CFrame.new(regPos + Vector3.new(-0.72, -0.22, 0)), Color3.fromRGB(224, 184, 64), Enum.Material.Metal, true)
	reg:SetAttribute("RobbableRegister", true)
	reg:SetAttribute("StoreName", "Maple Bodega")
	reg:SetAttribute("Payout", 135)
	reg:SetAttribute("CooldownSec", 45)
	reg:SetAttribute("IsVault", false)
	local robPrompt = Instance.new("ProximityPrompt")
	robPrompt.Name, robPrompt.ActionText, robPrompt.ObjectText = "RobPrompt", "Rob Register", "Maple Bodega ($135)"
	robPrompt.HoldDuration, robPrompt.MaxActivationDistance, robPrompt.RequiresLineOfSight, robPrompt.KeyboardKeyCode = 1.4, 12, false, Enum.KeyCode.E
	robPrompt.Parent = reg

	local beacon = mk(m, "AlarmBeacon", Vector3.new(0.9, 0.7, 0.9), CFrame.new(cx + 10.4, FLOOR_Y + 9.8, frontZ - 2.0), Color3.fromRGB(110, 22, 22), Enum.Material.Neon, true)
	beacon:SetAttribute("AlarmBeacon", true)
	beacon:SetAttribute("StoreName", "Maple Bodega")
	local alarmLight = Instance.new("PointLight")
	alarmLight.Name, alarmLight.Color, alarmLight.Range, alarmLight.Brightness, alarmLight.Enabled, alarmLight.Parent = "AlarmLight", Color3.fromRGB(255, 32, 32), 34, 0, false, beacon

	m.Parent = root
end

local function buildOpenHouseVilla(root: Folder)
	-- Spacious Enterable Open-House Suburban Villa at (188, 0.4, 182), facing North (-Z) onto Maple Lane (Z = 112), 34w x 28d x 12h
	local m = Instance.new("Model")
	m.Name = "OpenHouseSuburbanVilla"
	local cx, cz, w, d, h = 188, 182, 34, 28, 12
	local frontZ, backZ = cz - d * 0.5, cz + d * 0.5 -- frontZ = 168 (North), backZ = 196 (South)
	local stuccoC, stoneC, roofC, trimC = Color3.fromRGB(224, 216, 202), Color3.fromRGB(132, 126, 118), Color3.fromRGB(54, 58, 64), Color3.fromRGB(238, 236, 230)

	-- Flagstone front walkway (Z[130,168], top = 0.6) + Backyard patio slab (Z[196,210], top = 0.6) + Open House yard sign
	Decor.MakeGroundedSlab(m, "VillaFrontWalkway", cx - 4.0, cx + 4.0, 130, frontZ, FLOOR_Y, P.DrivewayConcrete, Enum.Material.Cobblestone)
	Decor.MakeGroundedSlab(m, "VillaBackPatio", cx - 13.0, cx + 13.0, backZ, backZ + 14.0, FLOOR_Y, P.DrivewayConcrete, Enum.Material.Concrete)
	mk(m, "OpenHousePost", Vector3.new(0.35, 3.8, 0.35), CFrame.new(cx - 7.5, LAWN_Y + 1.9, 140), trimC, Enum.Material.Wood)
	local yardSign = mk(m, "OpenHouseSign", Vector3.new(3.6, 2.0, 0.22), CFrame.new(cx - 7.5, LAWN_Y + 3.4, 140), Color3.fromRGB(36, 82, 132), Enum.Material.Metal)
	PartUtil.AddSign(yardSign, "OPEN HOUSE", Enum.NormalId.Front, Color3.fromRGB(32, 76, 124), Color3.fromRGB(246, 244, 238), 0.15, 6)
	PartUtil.AddSign(yardSign, "OPEN HOUSE", Enum.NormalId.Back, Color3.fromRGB(32, 76, 124), Color3.fromRGB(246, 244, 238), 0.15, 6)

	-- Warm honey-oak hardwood interior floor (top = 0.6, +0.20 above LAWN_Y 0.4 -> zero Z-fighting!)
	Decor.MakeGroundedSlab(m, "VillaHardwoodFloor", cx - w * 0.5, cx + w * 0.5, frontZ, backZ, FLOOR_Y, Color3.fromRGB(148, 112, 76), Enum.Material.WoodPlanks)

	-- Exterior stucco walls with framed windows, North working front door ([E]), and South backyard sliding glass patio door ([E])
	local midY, innerD = FLOOR_Y + h * 0.5, d - 2.0
	local function addSideWallWithWindow(wallX: number, tag: string)
		mk(m, tag .. "_Base", Vector3.new(1.0, 3.0, innerD), CFrame.new(wallX, FLOOR_Y + 1.5, cz), stoneC, Enum.Material.Cobblestone)
		mk(m, tag .. "_Top", Vector3.new(1.0, 3.2, innerD), CFrame.new(wallX, FLOOR_Y + h - 1.6, cz), stuccoC, Enum.Material.Plaster)
		for _, dz in { -11.0, 0, 11.0 } do
			mk(m, tag .. "_Pier", Vector3.new(1.0, 5.8, 4.0), CFrame.new(wallX, FLOOR_Y + 5.9, cz + dz), stuccoC, Enum.Material.Plaster)
		end
		for _, wz in { -5.5, 5.5 } do
			PartUtil.MakePart({ Name = tag .. "_Glass", Size = Vector3.new(0.16, 5.8, 7.0), CFrame = CFrame.new(wallX, FLOOR_Y + 5.9, cz + wz), Color = Color3.fromRGB(168, 210, 226), Material = Enum.Material.Glass, Transparency = 0.56, Reflectance = 0.24, Parent = m })
		end
	end
	addSideWallWithWindow(cx - w * 0.5 + 0.5, "WestWall")
	addSideWallWithWindow(cx + w * 0.5 - 0.5, "EastWall")

	-- North Front Wall (Z = frontZ + 0.5) with 5.4-stud working front entry door ([E]) & front porch canopy
	local frontDoorW, frontDoorH = 5.4, 8.4
	local frontSideW = (w - frontDoorW) * 0.5
	for _, side in { -1, 1 } do
		local sx = cx + side * (frontDoorW * 0.5 + frontSideW * 0.5)
		mk(m, "FrontStoneBase", Vector3.new(frontSideW, 2.8, 1.0), CFrame.new(sx, FLOOR_Y + 1.4, frontZ + 0.5), stoneC, Enum.Material.Cobblestone)
		mk(m, "FrontUpperWall", Vector3.new(frontSideW, 3.4, 1.0), CFrame.new(sx, FLOOR_Y + h - 1.7, frontZ + 0.5), stuccoC, Enum.Material.Plaster)
		mk(m, "FrontCornerPier", Vector3.new(3.2, 5.8, 1.0), CFrame.new(cx + side * (w * 0.5 - 1.6), FLOOR_Y + 5.9, frontZ + 0.5), stuccoC, Enum.Material.Plaster)
		mk(m, "FrontInnerPier", Vector3.new(2.2, 5.8, 1.0), CFrame.new(cx + side * (frontDoorW * 0.5 + 1.1), FLOOR_Y + 5.9, frontZ + 0.5), stuccoC, Enum.Material.Plaster)
		PartUtil.MakePart({ Name = "FrontPictureGlass", Size = Vector3.new(frontSideW - 5.4, 5.8, 0.16), CFrame = CFrame.new(sx - side * 0.5, FLOOR_Y + 5.9, frontZ + 0.5), Color = Color3.fromRGB(168, 210, 226), Material = Enum.Material.Glass, Transparency = 0.54, Reflectance = 0.25, Parent = m })
	end
	mk(m, "FrontDoorHeader", Vector3.new(frontDoorW, h - frontDoorH, 1.0), CFrame.new(cx, FLOOR_Y + frontDoorH + (h - frontDoorH) * 0.5, frontZ + 0.5), stuccoC, Enum.Material.Plaster)
	-- Working wooden front entry door (slides smoothly aside along inner wall on [E])
	local fDoorClosed = CFrame.new(cx, FLOOR_Y + frontDoorH * 0.5, frontZ + 1.18)
	local fDoorOpen = CFrame.new(cx + 4.8, FLOOR_Y + frontDoorH * 0.5, frontZ + 1.18)
	local frontDoor = mk(m, "VillaFrontDoor", Vector3.new(frontDoorW - 0.3, frontDoorH - 0.16, 0.28), fDoorClosed, Color3.fromRGB(108, 66, 42), Enum.Material.Wood)
	local fKnobClosed = CFrame.new(cx - 1.8, FLOOR_Y + 3.8, frontZ + 0.96)
	local fKnobOpen = CFrame.new(cx + 3.0, FLOOR_Y + 3.8, frontZ + 0.96)
	local fKnob = mk(m, "FrontDoorHandle", Vector3.new(0.24, 1.2, 0.28), fKnobClosed, Color3.fromRGB(214, 184, 96), Enum.Material.Metal, true)
	local fTrig = PartUtil.MakePart({ Name = "FrontDoorTrigger", Size = Vector3.new(5.4, 4.2, 2.4), CFrame = CFrame.new(cx, FLOOR_Y + 3.6, frontZ + 0.2), Color = trimC, Transparency = 1, CanCollide = false, CastShadow = false, Parent = m })
	wireSlidingDoor(fTrig, { { Part = frontDoor, Closed = fDoorClosed, Open = fDoorOpen }, { Part = fKnob, Closed = fKnobClosed, Open = fKnobOpen } }, "Suburban Villa", "Open Front Door", "Close Front Door")
	-- Welcoming front porch canopy & columns
	mk(m, "PorchCanopy", Vector3.new(12.6, 0.8, 5.2), CFrame.new(cx, FLOOR_Y + 9.4, frontZ - 2.4), roofC, Enum.Material.Slate)
	for _, px in { cx - 5.2, cx + 5.2 } do
		mk(m, "PorchColumn", Vector3.new(0.8, 9.0, 0.8), CFrame.new(px, FLOOR_Y + 4.5, frontZ - 4.4), trimC, Enum.Material.Wood)
	end

	-- South Back Wall (Z = backZ - 0.5) with wide 7.6-stud working Backyard Sliding Glass Patio Door ([E])
	local patioW, patioH = 7.6, 8.6
	local backSideW = (w - patioW) * 0.5
	for _, side in { -1, 1 } do
		local sx = cx + side * (patioW * 0.5 + backSideW * 0.5)
		mk(m, "BackWallSolid", Vector3.new(backSideW, h, 1.0), CFrame.new(sx, midY, backZ - 0.5), stuccoC, Enum.Material.Plaster)
	end
	mk(m, "PatioDoorHeader", Vector3.new(patioW, h - patioH, 1.0), CFrame.new(cx, FLOOR_Y + patioH + (h - patioH) * 0.5, backZ - 0.5), stuccoC, Enum.Material.Plaster)
	addSlidingGlassDoubleDoor(m, cx, backZ - 0.5, 1, patioW, patioH, "Backyard Patio", "Open Patio Door", "Close Patio Door")

	-- Ceiling slab + Pitched slate roof slopes + Brick chimney
	mk(m, "VillaCeiling", Vector3.new(w + 1.6, 1.0, d + 1.6), CFrame.new(cx, FLOOR_Y + h + 0.5, cz), trimC, Enum.Material.Concrete)
	for _, side in { { -7.5, 0 }, { 7.5, 180 } } do
		local slope = Instance.new("WedgePart")
		slope.Name, slope.Size = "VillaRoofSlope", Vector3.new(w + 2.4, 5.8, 15.2)
		slope.CFrame = CFrame.new(cx, FLOOR_Y + h + 3.9, cz + side[1]) * CFrame.Angles(0, math.rad(side[2]), 0)
		slope.Color, slope.Material, slope.Anchored, slope.CanCollide = roofC, Enum.Material.Slate, true, true
		slope.TopSurface, slope.BottomSurface, slope.Parent = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, m
	end
	mk(m, "VillaChimney", Vector3.new(2.8, 7.2, 2.8), CFrame.new(cx - 10.5, FLOOR_Y + h + 5.6, cz - 4.0), Color3.fromRGB(134, 86, 72), Enum.Material.Brick)

	-- 4 warm residential ceiling lamps
	for _, dx in { -8.5, 8.5 } do
		for _, dz in { -6.0, 6.0 } do
			addCeilingLamp(m, Vector3.new(cx + dx, FLOOR_Y + h - 0.16, cz + dz), Color3.fromRGB(255, 236, 198), 32, 1.45)
		end
	end

	-- 1. Living Room (North-West quadrant): plush rug (top = 0.82, +0.22 above floor), L-couch, coffee table, media console & TV
	mk(m, "LivingRug", Vector3.new(10.5, 0.22, 8.8), CFrame.new(cx - 9.2, FLOOR_Y + 0.11, frontZ + 7.2), Color3.fromRGB(218, 208, 192), Enum.Material.Fabric, true)
	mk(m, "LivingCouchMain", Vector3.new(2.8, 1.8, 7.6), CFrame.new(cx - 6.0, FLOOR_Y + 0.9, frontZ + 7.2), Color3.fromRGB(72, 86, 102), Enum.Material.Fabric)
	mk(m, "LivingCouchBack", Vector3.new(0.8, 2.0, 7.6), CFrame.new(cx - 4.9, FLOOR_Y + 2.2, frontZ + 7.2), Color3.fromRGB(62, 74, 88), Enum.Material.Fabric)
	mk(m, "LivingCouchChaise", Vector3.new(5.4, 1.8, 2.6), CFrame.new(cx - 7.8, FLOOR_Y + 0.9, frontZ + 10.0), Color3.fromRGB(72, 86, 102), Enum.Material.Fabric)
	mk(m, "CoffeeTable", Vector3.new(2.6, 1.4, 4.4), CFrame.new(cx - 9.8, FLOOR_Y + 0.7, frontZ + 6.8), Color3.fromRGB(92, 66, 46), Enum.Material.Wood)
	mk(m, "MediaConsole", Vector3.new(1.8, 2.0, 7.8), CFrame.new(cx - 14.8, FLOOR_Y + 1.0, frontZ + 7.2), Color3.fromRGB(62, 48, 38), Enum.Material.Wood)
	mk(m, "FlatscreenTVFrame", Vector3.new(0.35, 3.8, 6.8), CFrame.new(cx - 15.6, FLOOR_Y + 5.0, frontZ + 7.2), Color3.fromRGB(22, 24, 28), Enum.Material.Metal)
	mk(m, "FlatscreenTVGlow", Vector3.new(0.18, 3.2, 6.2), CFrame.new(cx - 15.32, FLOOR_Y + 5.0, frontZ + 7.2), Color3.fromRGB(64, 152, 214), Enum.Material.Neon, true)

	-- 2. Dining Area (North-East quadrant): walnut dining table & 4 chairs
	local dx, dz = cx + 9.2, frontZ + 6.4
	mk(m, "DiningTableTop", Vector3.new(6.8, 0.32, 3.8), CFrame.new(dx, FLOOR_Y + 2.5, dz), Color3.fromRGB(102, 68, 44), Enum.Material.Wood)
	mk(m, "DiningTableBase", Vector3.new(4.4, 2.35, 1.8), CFrame.new(dx, FLOOR_Y + 1.18, dz), Color3.fromRGB(82, 54, 36), Enum.Material.Wood)
	for _, cxOff in { -2.0, 2.0 } do
		for _, czOff in { -2.5, 2.5 } do
			mk(m, "DiningChair", Vector3.new(1.6, 1.5, 1.6), CFrame.new(dx + cxOff, FLOOR_Y + 0.75, dz + czOff), Color3.fromRGB(132, 98, 72), Enum.Material.Wood)
			mk(m, "DiningChairBack", Vector3.new(1.6, 1.8, 0.28), CFrame.new(dx + cxOff, FLOOR_Y + 2.2, dz + czOff * 1.28), Color3.fromRGB(116, 86, 62), Enum.Material.Wood)
		end
	end

	-- 3. Modern Kitchen (South-East quadrant): L-shaped marble counters, stove, stainless fridge & island with barstools
	mk(m, "KitchenCounterE", Vector3.new(2.6, 3.0, 10.6), CFrame.new(cx + 14.5, FLOOR_Y + 1.5, backZ - 6.8), Color3.fromRGB(224, 220, 212), Enum.Material.SmoothPlastic)
	mk(m, "KitchenMarbleE", Vector3.new(2.8, 0.28, 10.8), CFrame.new(cx + 14.5, FLOOR_Y + 3.14, backZ - 6.8), Color3.fromRGB(246, 244, 238), Enum.Material.Marble)
	mk(m, "KitchenCounterS", Vector3.new(8.6, 3.0, 2.6), CFrame.new(cx + 9.4, FLOOR_Y + 1.5, backZ - 2.4), Color3.fromRGB(224, 220, 212), Enum.Material.SmoothPlastic)
	mk(m, "KitchenMarbleS", Vector3.new(8.8, 0.28, 2.8), CFrame.new(cx + 9.4, FLOOR_Y + 3.14, backZ - 2.4), Color3.fromRGB(246, 244, 238), Enum.Material.Marble)
	mk(m, "KitchenStoveTop", Vector3.new(2.0, 0.22, 3.2), CFrame.new(cx + 14.4, FLOOR_Y + 3.39, backZ - 7.8), Color3.fromRGB(32, 34, 38), Enum.Material.Glass, true)
	mk(m, "StainlessFridge", Vector3.new(3.0, 7.4, 3.4), CFrame.new(cx + 14.2, FLOOR_Y + 3.7, backZ - 13.8), Color3.fromRGB(178, 184, 192), Enum.Material.Metal)
	mk(m, "KitchenIsland", Vector3.new(3.0, 3.0, 6.4), CFrame.new(cx + 8.6, FLOOR_Y + 1.5, backZ - 7.8), Color3.fromRGB(64, 72, 82), Enum.Material.SmoothPlastic)
	mk(m, "KitchenIslandTop", Vector3.new(3.4, 0.28, 6.8), CFrame.new(cx + 8.6, FLOOR_Y + 3.14, backZ - 7.8), Color3.fromRGB(246, 244, 238), Enum.Material.Marble)
	for _, sz in { -1.6, 1.6 } do
		PartUtil.MakePart({ Name = "IslandStool", Size = Vector3.new(2.0, 1.4, 1.4), CFrame = CFrame.new(cx + 5.8, FLOOR_Y + 1.0, backZ - 7.8 + sz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(154, 114, 76), Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, Parent = m })
	end

	-- 4. Master Bedroom (South-West quadrant): partial privacy divider, king bed, nightstands & dresser
	mk(m, "BedroomDivider", Vector3.new(10.0, h, 0.8), CFrame.new(cx - 11.0, midY, backZ - 11.4), stuccoC, Enum.Material.Plaster)
	local bx, bz = cx - 11.2, backZ - 5.6
	mk(m, "KingBedFrame", Vector3.new(8.2, 1.3, 6.8), CFrame.new(bx, FLOOR_Y + 0.65, bz), Color3.fromRGB(82, 56, 38), Enum.Material.Wood)
	mk(m, "KingMattress", Vector3.new(7.6, 1.1, 6.2), CFrame.new(bx, FLOOR_Y + 1.85, bz), Color3.fromRGB(240, 238, 232), Enum.Material.Fabric)
	mk(m, "KingBlanket", Vector3.new(5.0, 0.36, 6.4), CFrame.new(bx + 1.1, FLOOR_Y + 2.58, bz), Color3.fromRGB(96, 126, 112), Enum.Material.Fabric, true)
	mk(m, "KingHeadboard", Vector3.new(0.65, 4.2, 7.0), CFrame.new(bx - 4.0, FLOOR_Y + 2.1, bz), Color3.fromRGB(72, 48, 34), Enum.Material.Wood)
	for _, nz in { -4.4, 4.4 } do
		mk(m, "Nightstand", Vector3.new(2.0, 2.0, 1.8), CFrame.new(cx - 14.5, FLOOR_Y + 1.0, bz + nz), Color3.fromRGB(82, 56, 38), Enum.Material.Wood)
	end
	mk(m, "BedroomDresser", Vector3.new(2.0, 3.2, 5.2), CFrame.new(cx - 5.2, FLOOR_Y + 1.6, backZ - 3.6), Color3.fromRGB(92, 64, 44), Enum.Material.Wood)

	-- Backyard Patio Table & Lounge Chairs outside the sliding glass patio doors
	mk(m, "PatioTableTop", Vector3.new(4.6, 0.28, 3.0), CFrame.new(cx + 6.0, FLOOR_Y + 2.4, backZ + 6.5), Color3.fromRGB(122, 88, 60), Enum.Material.Wood)
	mk(m, "PatioTableBase", Vector3.new(2.8, 2.25, 1.6), CFrame.new(cx + 6.0, FLOOR_Y + 1.12, backZ + 6.5), P.Gunmetal, Enum.Material.Metal)
	for _, chx in { -5.5, -8.5 } do
		mk(m, "PatioLoungeChair", Vector3.new(2.4, 1.2, 5.2), CFrame.new(cx + chx, FLOOR_Y + 0.6, backZ + 6.8), Color3.fromRGB(224, 218, 206), Enum.Material.Fabric)
	end

	m.Parent = root
end

local function buildNeighborhoodTreesAndBushes(root: Folder)
	local foliage = Instance.new("Folder")
	foliage.Name, foliage.Parent = "NeighborhoodFoliage", root

	local trees = {
		-- West-North & West-South yards
		Vector3.new(-384, LAWN_Y, 82), Vector3.new(-280, LAWN_Y, 82), Vector3.new(-220, LAWN_Y, 74),
		Vector3.new(-384, LAWN_Y, 174), Vector3.new(-280, LAWN_Y, 188), Vector3.new(-330, LAWN_Y, 186),
		Vector3.new(-218, LAWN_Y, 186), Vector3.new(-158, LAWN_Y, 174),
		-- East-North (including Maple Pocket Park) & East-South yards
		Vector3.new(118, LAWN_Y, 82), Vector3.new(184, LAWN_Y, 68), Vector3.new(224, LAWN_Y, 78),
		Vector3.new(282, LAWN_Y, 82), Vector3.new(384, LAWN_Y, 82),
		Vector3.new(160, LAWN_Y, 152), Vector3.new(218, LAWN_Y, 152), Vector3.new(160, LAWN_Y, 216), Vector3.new(218, LAWN_Y, 216),
		Vector3.new(282, LAWN_Y, 186), Vector3.new(332, LAWN_Y, 176), Vector3.new(384, LAWN_Y, 186),
		-- South Oakwood Parkway tree-lined boulevard strip (Z = 278)
		Vector3.new(-362, LAWN_Y, 278), Vector3.new(-302, LAWN_Y, 278),
		Vector3.new(-204, LAWN_Y, 278), Vector3.new(-132, LAWN_Y, 278), Vector3.new(-58, LAWN_Y, 278),
		Vector3.new(58, LAWN_Y, 278), Vector3.new(132, LAWN_Y, 278), Vector3.new(204, LAWN_Y, 278),
		Vector3.new(302, LAWN_Y, 278), Vector3.new(362, LAWN_Y, 278),
	}
	for i, pos in trees do
		Decor.BuildTree(foliage, "SuburbTree_" .. i, pos, 0.96 + (i % 3) * 0.12)
	end

	local bushes = {
		Vector3.new(-208, LAWN_Y, 90), Vector3.new(-168, LAWN_Y, 90),
		Vector3.new(178, LAWN_Y, 166), Vector3.new(198, LAWN_Y, 166),
		Vector3.new(172, LAWN_Y, 200), Vector3.new(204, LAWN_Y, 200),
		Vector3.new(190, LAWN_Y, 88), Vector3.new(218, LAWN_Y, 88),
		Vector3.new(-384, LAWN_Y, 140), Vector3.new(-280, LAWN_Y, 222),
		Vector3.new(282, LAWN_Y, 140), Vector3.new(384, LAWN_Y, 222),
		Vector3.new(-168, LAWN_Y, 278), Vector3.new(168, LAWN_Y, 278),
	}
	for i, pos in bushes do
		Decor.BuildBush(foliage, "SuburbBush_" .. i, pos, 1.0)
	end
end

function SuburbanNeighborhoodBuilder.Build(parent: Folder, smashList: { BasePart }): Folder
	local root = Instance.new("Folder")
	root.Name, root.Parent = "SuburbanNeighborhood", parent

	buildRoadGridSidewalksAndLawns(root)
	buildSixteenHousesAndFences(root, smashList)
	buildMapleBodega(root)
	buildOpenHouseVilla(root)
	buildNeighborhoodTreesAndBushes(root)

	return root
end

return SuburbanNeighborhoodBuilder
