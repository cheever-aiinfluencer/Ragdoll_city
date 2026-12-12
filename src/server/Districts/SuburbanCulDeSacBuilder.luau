--!strict
-- South District — Spacious GTA Suburban Cul-de-Sac connected via open Main Street T-intersection boulevard (Z[17,236]).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WorldPartUtil"))
local Decor = require(script.Parent:WaitForChild("DistrictDecorUtil"))
local HouseBuilder = require(script.Parent:WaitForChild("SuburbanHouseBuilder"))
local NeighborhoodBuilder = require(script.Parent:WaitForChild("SuburbanNeighborhoodBuilder"))

export type DistrictHandle = {
	Root: Folder,
	TriggerAction: (player: Player?) -> number,
}

local SuburbanCulDeSacBuilder = {}
local CHAOS_SCORE = 26
local P = Decor.Palette

local function buildRoadSidewalksAndLawns(root: Folder, onPrompt: (Player) -> ())
	local roadY, lawnY, swY = WorldAnchors.Y.RoadTop, 0.4, WorldAnchors.Y.SidewalkTop

	-- Open South Avenue running flush from Main Street T-intersection (Z=17) straight into Cul-de-Sac court (Z[136,196])
	Decor.MakeGroundedSlab(root, "SouthConnectorRoad", -14, 14, 17, 136, roadY, P.Asphalt, Enum.Material.Asphalt)
	Decor.MakeGroundedSlab(root, "CulDeSacCourt", -34, 34, 136, 196, roadY, P.Asphalt, Enum.Material.Asphalt)
	Decor.AddRoadMarkings(root, "Z", 30, 99, 0, 14, roadY, { 76, 95 })
	Decor.AddRoadMarkings(root, "Z", 125, 136, 0, 14, roadY, { 129 })

	-- Concrete sidewalks continuing flush from Main Street SouthSidewalkWest/East (Z=29), open at Z[100,124] for Maple Lane
	Decor.MakeGroundedSlab(root, "AvenueSidewalkW_N", -20, -14, 29, 100, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "AvenueSidewalkW_S", -20, -14, 124, 136, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "AvenueSidewalkE_N", 14, 20, 29, 100, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "AvenueSidewalkE_S", 14, 20, 124, 136, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkNW", -38, -20, 132, 136, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkNE", 20, 38, 132, 136, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkWN", -38, -34, 136, 158, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkWS", -38, -34, 168, 200, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkEN", 34, 38, 136, 158, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkES", 34, 38, 168, 200, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkSW", -34, 6, 196, 200, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "CourtSidewalkSE", 16, 34, 196, 200, swY, P.SidewalkConcrete, Enum.Material.Concrete)

	-- Landscaped setback strips flanking the South Avenue intersection cleanly clear of NeonArcade (X=-27) & PawnLoans (X=27)
	Decor.MakeGroundedSlab(root, "BoulevardSetbackW", -27, -20, 29, 56, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "BoulevardSetbackE", 20, 27, 29, 56, lawnY, P.RealisticGrass, Enum.Material.Grass)

	-- Concrete driveways running flush from cul-de-sac asphalt to each garage (top=0.4)
	Decor.MakeGroundedSlab(root, "DrivewayWest", -48, -34, 158, 168, lawnY, P.DrivewayConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "DrivewayEast", 34, 48, 158, 168, lawnY, P.DrivewayConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "DrivewaySouth", 6, 16, 196, 206, lawnY, P.DrivewayConcrete, Enum.Material.Concrete)

	-- Watertight non-overlapping suburban lawns & Maple Lane sidewalks (X[-108,108], open flush crossing for Maple Lane at Z[100,124])
	Decor.MakeGroundedSlab(root, "TransLawnW_N", -108, -20, 56, 94, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "MapleSidewalkCulNW", -108, -20, 94, 100, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "MapleSidewalkCulSW", -108, -20, 124, 130, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "TransLawnW_S", -108, -20, 130, 132, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "TransLawnE_N", 20, 108, 57, 94, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "TransLawnE_GapW", 20, 27, 56, 57, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "TransLawnE_GapM", 57, 66, 56, 57, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "TransLawnE_GapE", 94, 108, 56, 57, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "MapleSidewalkCulNE", 20, 108, 94, 100, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "MapleSidewalkCulSE", 20, 108, 124, 130, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "TransLawnE_S", 20, 108, 130, 132, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "TransCornerW", -108, -38, 132, 136, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "TransCornerE", 38, 108, 132, 136, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "WestYardN", -108, -38, 136, 158, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "WestYardBack", -108, -48, 158, 168, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "WestYardS", -108, -38, 168, 236, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "EastYardN", 38, 108, 136, 158, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "EastYardBack", 48, 108, 158, 168, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "EastYardS", 38, 108, 168, 236, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "SouthYardW", -38, 6, 200, 236, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "SouthYardBack", 6, 16, 206, 236, lawnY, P.RealisticGrass, Enum.Material.Grass)
	Decor.MakeGroundedSlab(root, "SouthYardE", 16, 38, 200, 236, lawnY, P.RealisticGrass, Enum.Material.Grass)

	-- Stone edging along driveway borders (top=0.6, +0.2 above lawn)
	for _, z in { 157.7, 168.3 } do
		PartUtil.MakePart({ Name = "StoneEdgeW", Size = Vector3.new(10, 0.2, 0.55), CFrame = CFrame.new(-43, lawnY + 0.1, z), Color = P.CurbConcrete, Material = Enum.Material.Cobblestone, Parent = root })
		PartUtil.MakePart({ Name = "StoneEdgeE", Size = Vector3.new(10, 0.2, 0.55), CFrame = CFrame.new(43, lawnY + 0.1, z), Color = P.CurbConcrete, Material = Enum.Material.Cobblestone, Parent = root })
	end

	-- Center cul-de-sac planter island at (0, 0.4, 166) + tree & Yard Havoc trigger
	PartUtil.MakePart({ Name = "IslandCurb", Size = Vector3.new(0.4, 18.0, 18.0), CFrame = CFrame.new(0, 0.4, 166) * CFrame.Angles(0, 0, math.rad(90)), Color = P.CurbConcrete, Material = Enum.Material.Cobblestone, Shape = Enum.PartType.Cylinder, Parent = root })
	PartUtil.MakePart({ Name = "CenterIsland", Size = Vector3.new(0.2, 16.0, 16.0), CFrame = CFrame.new(0, 0.7, 166) * CFrame.Angles(0, 0, math.rad(90)), Color = P.RealisticGrass, Material = Enum.Material.Grass, Shape = Enum.PartType.Cylinder, Parent = root })
	Decor.BuildTree(root, "IslandTree", Vector3.new(-2.4, 0.8, 166), 1.0)
	Decor.BuildBush(root, "IslandBush", Vector3.new(-0.5, 0.8, 171.0), 0.9)
	local post = PartUtil.MakePart({ Name = "YardHavocPost", Size = Vector3.new(1.6, 4.2, 1.6), CFrame = CFrame.new(3.4, 2.9, 166), Color = Color3.fromRGB(218, 48, 48), Material = Enum.Material.Neon, Parent = root })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.HoldDuration = "TRIGGER YARD HAVOC", "Cul-de-Sac Shockwave", 14, 0
	prompt.Parent = post
	prompt.Triggered:Connect(onPrompt)

	-- Grounded brick & limestone neighborhood entrance arch at Z=128 (south of Maple Lane, wide 28+ stud roadway clearance!)
	local brickC, headerC = Color3.fromRGB(132, 88, 72), Color3.fromRGB(48, 56, 64)
	for _, px in { -16.8, 16.8 } do
		Decor.MakeGroundedSlab(root, "ArchFooting", px - 1.7, px + 1.7, 126.3, 129.7, swY + 0.4, P.DarkConcrete, Enum.Material.Concrete)
		PartUtil.MakePart({ Name = "ArchPillar", Size = Vector3.new(2.5, 14.0, 2.5), CFrame = CFrame.new(px, swY + 7.4, 128), Color = brickC, Material = Enum.Material.Brick, Parent = root })
		PartUtil.MakePart({ Name = "ArchCap", Size = Vector3.new(3.0, 0.7, 3.0), CFrame = CFrame.new(px, swY + 14.6, 128), Color = P.SidewalkConcrete, Material = Enum.Material.Concrete, Parent = root })
	end
	local archSign = PartUtil.MakePart({ Name = "ArchSign", Size = Vector3.new(36.6, 3.6, 1.1), CFrame = CFrame.new(0, swY + 13.6, 128), Color = headerC, Material = Enum.Material.Metal, Parent = root })
	PartUtil.AddSign(archSign, "SUNNY CUL-DE-SAC", Enum.NormalId.Front, headerC, Color3.fromRGB(238, 234, 220), 0)
	PartUtil.AddSign(archSign, "SUNNY CUL-DE-SAC", Enum.NormalId.Back, headerC, Color3.fromRGB(238, 234, 220), 0)

	-- Suburban streetlights & lush trees/bushes framing the boulevard & yards
	Decor.BuildStreetlight(root, "SubLampNW", Vector3.new(-16.5, swY, 52), Vector3.new(1, 0, 0), 12, false)
	Decor.BuildStreetlight(root, "SubLampNE", Vector3.new(16.5, swY, 78), Vector3.new(-1, 0, 0), 12, false)
	Decor.BuildStreetlight(root, "SubLampMW", Vector3.new(-16.5, swY, 96), Vector3.new(1, 0, 0), 12, false)
	Decor.BuildStreetlight(root, "SubLampCW", Vector3.new(-36.2, swY, 146), Vector3.new(1, 0, 0), 12, false)
	Decor.BuildStreetlight(root, "SubLampCE", Vector3.new(36.2, swY, 184), Vector3.new(-1, 0, 0), 12, false)
	Decor.BuildStreetlight(root, "SubLampCS", Vector3.new(-14, swY, 198.2), Vector3.new(0, 0, -1), 12, false)

	local trees = {
		Vector3.new(-28, lawnY, 74), Vector3.new(28, lawnY, 74), Vector3.new(-68, lawnY, 82), Vector3.new(68, lawnY, 82),
		Vector3.new(-92, lawnY, 84), Vector3.new(92, lawnY, 84), Vector3.new(-82, lawnY, 148), Vector3.new(82, lawnY, 148),
		Vector3.new(-88, lawnY, 192), Vector3.new(88, lawnY, 192), Vector3.new(-28, lawnY, 222), Vector3.new(28, lawnY, 222),
	}
	for i, pos in trees do
		Decor.BuildTree(root, "YardTree_" .. i, pos, 0.98 + (i % 3) * 0.12)
	end
	for i, pos in {
		Vector3.new(-23.5, lawnY, 38), Vector3.new(23.5, lawnY, 38),
		Vector3.new(-44, lawnY, 150), Vector3.new(44, lawnY, 150),
		Vector3.new(-44, lawnY, 190), Vector3.new(44, lawnY, 190),
		Vector3.new(-14, lawnY, 203), Vector3.new(22, lawnY, 203),
	} do
		Decor.BuildBush(root, "YardBush_" .. i, pos, 1.0)
	end
end

function SuburbanCulDeSacBuilder.Build(parent: Folder, onPromptAction: ((player: Player?) -> ())?): DistrictHandle
	local root = Instance.new("Folder")
	root.Name, root.Parent = "SuburbanCulDeSac", parent

	local smashList: { BasePart } = {}
	local havocTriggered = false
	local triggerAction: (Player?) -> number
	local function handlePrompt(plr: Player)
		if onPromptAction then onPromptAction(plr) else triggerAction(plr) end
	end

	buildRoadSidewalksAndLawns(root, handlePrompt)

	local houses = Instance.new("Folder")
	houses.Name, houses.Parent = "SuburbanHouses", root
	HouseBuilder.BuildHouse(houses, {
		Name = "YellowHouse", Origin = Vector3.new(-54, 0.4, 173), YawDeg = -90, GarageSide = -1,
		SidingColor = Color3.fromRGB(194, 182, 160), BrickColor = Color3.fromRGB(128, 86, 72), RoofColor = Color3.fromRGB(54, 56, 60),
	}, smashList)
	HouseBuilder.BuildHouse(houses, {
		Name = "BlueHouse", Origin = Vector3.new(0, 0.4, 212), YawDeg = 0, GarageSide = 1,
		SidingColor = Color3.fromRGB(116, 134, 150), BrickColor = Color3.fromRGB(114, 110, 104), RoofColor = Color3.fromRGB(48, 52, 58),
	}, smashList)
	HouseBuilder.BuildHouse(houses, {
		Name = "CoralHouse", Origin = Vector3.new(54, 0.4, 173), YawDeg = 90, GarageSide = 1,
		SidingColor = Color3.fromRGB(142, 152, 138), BrickColor = Color3.fromRGB(124, 88, 74), RoofColor = Color3.fromRGB(60, 56, 54),
	}, smashList)

	local props = Instance.new("Folder")
	props.Name, props.Parent = "YardProps", root
	HouseBuilder.BuildYardProps(props)

	-- Build the 4 flanking connected suburban neighborhood blocks (16 houses, street grid, Maple Bodega & Open-House Villa)
	NeighborhoodBuilder.Build(root, smashList)

	triggerAction = function(_player: Player?): number
		if havocTriggered then return 0 end
		havocTriggered = true
		local center = Vector3.new(0, 4, 172)
		local ring = PartUtil.MakePart({ Name = "YardHavocShockwave", Size = Vector3.new(1.2, 52, 52), CFrame = CFrame.new(0, 2.2, 168) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(96, 244, 156), Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, CanCollide = false, Transparency = 0.35, Parent = workspace })
		Debris:AddItem(ring, 0.45)

		for _, part in smashList do
			if part.Parent then
				part.Anchored = false
				part:SetAttribute("Broken", true); part:SetAttribute("IsDebris", true)
				local dir = part.Position - center
				local unit = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 1, 0)
				part:ApplyImpulse((unit * 48 + Vector3.new(0, 56, 0)) * math.clamp(part.AssemblyMass, 1, 12))
			end
		end
		for _, desc in props:GetDescendants() do
			if desc:IsA("BasePart") and not desc.Anchored then
				local dir = desc.Position - center
				local unit = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 1, 0)
				desc:ApplyImpulse((unit * 68 + Vector3.new(0, 62, 0)) * math.clamp(desc.AssemblyMass, 1, 10))
			end
		end
		return CHAOS_SCORE
	end

	return { Root = root, TriggerAction = triggerAction }
end

return SuburbanCulDeSacBuilder
