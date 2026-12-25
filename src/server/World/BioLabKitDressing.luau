--!strict
-- Dresses the Main Workshop Bio-Lab with modular 3D Blender Bio-Lab assets (walls, wall tubes, armored vats,
-- floor tiles, ceiling light ring & vents, curved specimen bench, control deck consoles, and biohazard crates).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local BioLabAssetPlacer = require(script.Parent:WaitForChild("BioLabAssetPlacer") :: ModuleScript)

local BioLabKitDressing = {}

local function faceDir(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir)
end

local function buildModularFloor(parent: Folder)
	local yFloor = WorldAnchors.Y.LabFloorTop
	-- 8x8 tile grid spanning X[-32,32] (8 cols) x Z[-84,-32] (6.5 rows), skipping the DropPit cutout X[-8,8], Z[-56,-40]
	local xs = { -28, -20, -12, -4, 4, 12, 20, 28 }
	local zs = { -80, -72, -64, -56, -48, -40, -35 }
	for zi, z in zs do
		for xi, x in xs do
			-- Leave DropPit opening X[-6,6], Z[-56,-44] and its curb completely clear
			if math.abs(x) <= 4 and (z == -48 or z == -56 or z == -40) then
				continue
			end
			-- Avoid Z-fighting at Front Bay Door wall (Z=-31) on the narrow front row
			local assetName = "SM_Floor_Light"
			local yaw = ((xi + zi) % 4) * 90
			if math.abs(x) == 12 and z <= -40 and z >= -64 then
				assetName = "SM_Floor_Strip"
				yaw = if x > 0 then 0 else 180
			elseif z == -64 or z == -40 then
				assetName = "SM_Floor_Band"
				yaw = if z == -64 then 0 else 180
			elseif z == -80 or z == -72 then
				assetName = "SM_Floor_Dark"
				yaw = 0
			end
			local cf = CFrame.new(x, yFloor, z) * CFrame.Angles(0, math.rad(yaw), 0)
			BioLabAssetPlacer.Place(assetName, cf, parent, {
				Name = string.format("LabTile_%d_%d", xi, zi),
				AlignMode = "Top",
				CastShadow = false,
			})
		end
	end
end

local function buildPerimeterWalls(parent: Folder)
	local yFloor = WorldAnchors.Y.LabFloorTop
	local deckY = WorldAnchors.Y.ControlDeckTop

	-- West lower wall (X=-30.9, facing East +X): clears Lab Entry (Z=-31) & West Ramp (Z=-56..-71)
	BioLabAssetPlacer.Place("SM_Wall_Plain", faceDir(Vector3.new(-30.9, yFloor, -38), Vector3.xAxis), parent, { Name = "WallW_Front", BackAlign = true })
	BioLabAssetPlacer.PlaceTubeBay(faceDir(Vector3.new(-30.9, yFloor, -46), Vector3.xAxis), parent, "WallW_TubeBay", true)
	BioLabAssetPlacer.Place("SM_Wall_PipePanel", faceDir(Vector3.new(-30.9, yFloor, -54), Vector3.xAxis), parent, { Name = "WallW_Pipe", BackAlign = true })

	-- East lower wall (X=+30.9, facing West -X): clears WindTunnel Fan opening at Z[-56,-44]
	BioLabAssetPlacer.Place("SM_Wall_PipePanel", faceDir(Vector3.new(30.9, yFloor, -38), -Vector3.xAxis), parent, { Name = "WallE_Pipe", BackAlign = true })
	BioLabAssetPlacer.PlaceTubeBay(faceDir(Vector3.new(30.9, yFloor, -62), -Vector3.xAxis), parent, "WallE_TubeBay", true)
	BioLabAssetPlacer.Place("SM_Wall_DarkPanel", faceDir(Vector3.new(30.9, yFloor, -70), -Vector3.xAxis), parent, { Name = "WallE_Dark", BackAlign = true })

	-- Control Deck Back Wall (Y=10.6, Z=-83.9, facing South +Z): flanks the 16x16 Hero Octagonal Vault Door at X[-8,8]
	BioLabAssetPlacer.PlaceTubeBay(faceDir(Vector3.new(-12, deckY, -83.9), Vector3.zAxis), parent, "DeckWallW_TubeBay", true)
	BioLabAssetPlacer.Place("SM_Corridor_WallBay", faceDir(Vector3.new(-20, deckY, -83.9), Vector3.zAxis), parent, { Name = "DeckWallW_Bay", BackAlign = true })
	BioLabAssetPlacer.Place("SM_Wall_DarkPanel", faceDir(Vector3.new(-27.2, deckY, -83.9), Vector3.zAxis), parent, { Name = "DeckWallW_End", BackAlign = true })

	BioLabAssetPlacer.PlaceTubeBay(faceDir(Vector3.new(12, deckY, -83.9), Vector3.zAxis), parent, "DeckWallE_TubeBay", true)
	BioLabAssetPlacer.Place("SM_Corridor_WallBay", faceDir(Vector3.new(20, deckY, -83.9), Vector3.zAxis), parent, { Name = "DeckWallE_Bay", BackAlign = true })
	BioLabAssetPlacer.Place("SM_Wall_DarkPanel", faceDir(Vector3.new(27.2, deckY, -83.9), Vector3.zAxis), parent, { Name = "DeckWallE_End", BackAlign = true })

	-- Control Deck side accent panels (Y=10.6, Z=-78)
	BioLabAssetPlacer.Place("SM_Wall_DarkPanel", faceDir(Vector3.new(-30.9, deckY, -78), Vector3.xAxis), parent, { Name = "DeckSideW", BackAlign = true })
	BioLabAssetPlacer.Place("SM_Wall_PipePanel", faceDir(Vector3.new(30.9, deckY, -78), -Vector3.xAxis), parent, { Name = "DeckSideE", BackAlign = true })
end

local function buildCeilingRingAndVents(parent: Folder)
	local yCeil = WorldAnchors.Y.LabFloorTop + 24.9
	local center = Vector3.new(3, yCeil, -51) -- shifted +3 X so CrusherRod at (-13,-50) stays cleanly outside the ring
	local ringRadius = 13.8
	for k = 0, 7 do
		local ang = k * (math.pi / 4)
		local segPos = center + Vector3.new(math.sin(ang) * ringRadius, 0, math.cos(ang) * ringRadius)
		local segCF = CFrame.lookAt(segPos, center)
		BioLabAssetPlacer.Place("SM_Ceiling_LightRingSeg", segCF, parent, {
			Name = "CeilingLightRing_" .. (k + 1),
			AlignMode = "Top",
			CanCollide = false,
			CastShadow = false,
		})
	end
	BioLabAssetPlacer.Place("SM_Ceiling_VentMain", CFrame.new(center), parent, {
		Name = "CeilingVentMain",
		AlignMode = "Top",
		CanCollide = false,
		CastShadow = false,
	})
	BioLabAssetPlacer.Place("SM_Ceiling_VentSmall", CFrame.new(0, yCeil, -68), parent, {
		Name = "CeilingVentNorth",
		AlignMode = "Top",
		CanCollide = false,
		CastShadow = false,
	})
	BioLabAssetPlacer.Place("SM_Ceiling_VentSmall", CFrame.new(0, yCeil, -37), parent, {
		Name = "CeilingVentSouth",
		AlignMode = "Top",
		CanCollide = false,
		CastShadow = false,
	})
end

local function buildPropsAndConsoles(parent: Folder)
	local yFloor = WorldAnchors.Y.LabFloorTop
	local deckY = WorldAnchors.Y.ControlDeckTop

	-- Two sleek high-tech ConsoleBenches flanking the open Control Deck Vault runway
	BioLabAssetPlacer.Place("SM_ConsoleBench", faceDir(Vector3.new(-16.5, deckY, -78.6), Vector3.new(0.25, 0, 1)), parent, { Name = "DeckConsoleBench_W" })
	BioLabAssetPlacer.Place("SM_ConsoleBench", faceDir(Vector3.new(16.5, deckY, -78.6), Vector3.new(-0.25, 0, 1)), parent, { Name = "DeckConsoleBench_E" })

	-- Hero Armored Bio-Vats in open high-ceiling chamber bays (clear of all hazards, ZeroG posts, ramp, and doors)
	local vatSpots = {
		{ pos = Vector3.new(-24.2, yFloor, -67.8), dir = Vector3.new(0.55, 0, 0.84) },
		{ pos = Vector3.new(24.2, yFloor, -67.8), dir = Vector3.new(-0.55, 0, 0.84) },
		{ pos = Vector3.new(27.0, yFloor, -34.8), dir = Vector3.new(-0.7, 0, -0.7) },
	}
	for i, spot in vatSpots do
		local vat = BioLabAssetPlacer.Place("SM_ArmoredVat", faceDir(spot.pos, spot.dir), parent, { Name = "LabArmoredVat_" .. i })
		if vat and vat.PrimaryPart then
			local pl = Instance.new("PointLight")
			pl.Color, pl.Brightness, pl.Range, pl.Shadows = Color3.fromHex("#22E8D2"), 0.85, 16, false
			pl.Parent = vat.PrimaryPart
		end
	end

	-- Under-deck Specimen Lab Bench (curved workbench + tabletop racks, flasks, analyzer & holoscreens)
	local benchPos = Vector3.new(0, yFloor, -77.2)
	local benchCF = faceDir(benchPos, Vector3.zAxis)
	BioLabAssetPlacer.Place("SM_LabBench", benchCF, parent, { Name = "SpecimenLabBench" })
	local topY = yFloor + 3.65
	local tabletop = {
		{ asset = "SM_TestTubeRack", dx = -4.2, dz = 1.0, yaw = -25 },
		{ asset = "SM_Flask", dx = -2.4, dz = 2.0, yaw = 0 },
		{ asset = "SM_LabAnalyzer", dx = 0.0, dz = 2.3, yaw = 0 },
		{ asset = "SM_Flask", dx = 2.4, dz = 2.0, yaw = 30 },
		{ asset = "SM_TestTubeRack", dx = 4.2, dz = 1.0, yaw = 25 },
		{ asset = "SM_HoloScreen", dx = -1.6, dz = 2.1, yaw = -12 },
		{ asset = "SM_HoloScreen", dx = 1.6, dz = 2.1, yaw = 12 },
	}
	for i, item in tabletop do
		local cf = CFrame.new(benchPos.X + item.dx, topY, benchPos.Z + item.dz) * CFrame.Angles(0, math.rad(item.yaw), 0)
		BioLabAssetPlacer.Place(item.asset, cf, parent, {
			Name = item.asset .. "_" .. i,
			CanCollide = false,
		})
	end

	-- Biohazard supply crates tucked cleanly in non-walkway corners
	local crateSpots = {
		{ pos = Vector3.new(-26.8, yFloor, -76.5), yaw = 22 },
		{ pos = Vector3.new(26.5, yFloor, -76.5), yaw = -28 },
		{ pos = Vector3.new(26.0, yFloor, -64.0), yaw = 14 },
	}
	for i, c in crateSpots do
		BioLabAssetPlacer.Place("SM_BiohazardCrate", CFrame.new(c.pos) * CFrame.Angles(0, math.rad(c.yaw), 0), parent, {
			Name = "LabBiohazardCrate_" .. i,
		})
	end
end

function BioLabKitDressing.Build(parent: Folder): boolean
	if not BioLabAssetPlacer.HasAssets() then
		return false
	end
	local kitFolder = Instance.new("Folder")
	kitFolder.Name = "BioLabKit"
	kitFolder.Parent = parent

	buildModularFloor(kitFolder)
	buildPerimeterWalls(kitFolder)
	buildCeilingRingAndVents(kitFolder)
	buildPropsAndConsoles(kitFolder)
	return true
end

return BioLabKitDressing
