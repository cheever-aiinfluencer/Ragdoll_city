--!strict
-- Builds the expanded grounded GTA-style city street, T-intersection, surrounding parklands, spawn, facades, and destructible props.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local WorldLightingBuilder = require(script.Parent:WaitForChild("WorldLightingBuilder"))
local CitySkylineBuilder = require(script.Parent:WaitForChild("CitySkylineBuilder"))
local StorefrontBuilder = require(script.Parent:WaitForChild("StorefrontBuilder"))
local CityDecorBuilder = require(script.Parent:WaitForChild("CityDecorBuilder"))
local OuterCityExpansionBuilder = require(script.Parent:WaitForChild("OuterCityExpansionBuilder"))

local CityBlockBuilder = {}

local streetFolder: Folder? = nil
local destructiblesFolder: Folder? = nil
local debrisCount = 0

local function addParkTree(parent: Instance, name: string, pos: Vector3, scale: number)
	local m = Instance.new("Model")
	m.Name = name
	PartUtil.MakePart({ Name = "Trunk", Size = Vector3.new(9.5 * scale, 1.5 * scale, 1.5 * scale), CFrame = CFrame.new(pos + Vector3.new(0, 4.75 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 54, 42), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	PartUtil.MakePart({ Name = "CanopyLow", Size = Vector3.new(9.2 * scale, 4.8 * scale, 9.2 * scale), CFrame = CFrame.new(pos + Vector3.new(0, 10.2 * scale, 0)), Color = Color3.fromRGB(54, 74, 44), Material = Enum.Material.Grass, CanCollide = false, Shape = Enum.PartType.Ball, Parent = m })
	PartUtil.MakePart({ Name = "CanopyTop", Size = Vector3.new(6.8 * scale, 4.2 * scale, 6.8 * scale), CFrame = CFrame.new(pos + Vector3.new(0.8, 13.0 * scale, -0.6)), Color = Color3.fromRGB(66, 88, 52), Material = Enum.Material.Grass, CanCollide = false, Shape = Enum.PartType.Ball, Parent = m })
	m.Parent = parent
end

local function buildGroundAndSpawn(root: Folder)
	local oldBase = workspace:FindFirstChild("Baseplate")
	if oldBase and oldBase:IsA("BasePart") then oldBase:Destroy() end
	CitySkylineBuilder.BuildPerimeterGround(root)

	-- Expanded grounded urban concrete slabs (X[-540,540], Z[-360,440]) at BaseplateTop = 0.0 leaving exact 12x12 Lab DropPit cutout X[-6,6], Z[-56,-44]
	local y, c = WorldAnchors.Y.BaseplateTop - 2, Color3.fromRGB(92, 94, 92)
	PartUtil.MakePart({ Name = "GroundNorth", Size = Vector3.new(1080, 4, 304), CFrame = CFrame.new(0, y, -208), Color = c, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "GroundSouth", Size = Vector3.new(1080, 4, 484), CFrame = CFrame.new(0, y, 198), Color = c, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "GroundWest", Size = Vector3.new(534, 4, 12), CFrame = CFrame.new(-273, y, -50), Color = c, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "GroundEast", Size = Vector3.new(534, 4, 12), CFrame = CFrame.new(273, y, -50), Color = c, Material = Enum.Material.Concrete, Parent = root })

	-- Seamless green parkland & urban transition lots bridging Core Districts cleanly around extended 30-stud storefronts & Twin North Connectors (top = 0.4, zero overlap)
	local parkC = Color3.fromRGB(76, 98, 62)
	local alleyC = Color3.fromRGB(72, 74, 78)
	local lots = {
		-- Paved service alleys directly behind South Storefronts (Z[47,56], strictly clear of South Avenue X[-20,20])
		{ name = "SouthAlleyW", size = Vector3.new(120, 0.2, 9), pos = Vector3.new(-80, 0.1, 51.5), col = alleyC, mat = Enum.Material.Asphalt },
		{ name = "SouthAlleyE", size = Vector3.new(120, 0.2, 9), pos = Vector3.new(80, 0.1, 51.5), col = alleyC, mat = Enum.Material.Asphalt },
		-- Green parklands flanking the North Bio-Lab only (SW/SE & NW_Outer/NE_Outer are now full Suburban Neighborhood & Downtown Skyscraper Districts!)
		{ name = "ParkNW_Inner", size = Vector3.new(99, 0.4, 133), pos = Vector3.new(-83.5, 0.2, -128.5), col = parkC, mat = Enum.Material.Grass },
		{ name = "ParkNE_Inner", size = Vector3.new(99, 0.4, 133), pos = Vector3.new(83.5, 0.2, -128.5), col = parkC, mat = Enum.Material.Grass },
		{ name = "ParkNorthLab", size = Vector3.new(68, 0.4, 108), pos = Vector3.new(0, 0.2, -141), col = parkC, mat = Enum.Material.Grass },
	}
	for _, lot in lots do
		PartUtil.MakePart({ Name = lot.name, Size = lot.size, CFrame = CFrame.new(lot.pos), Color = lot.col, Material = lot.mat, CastShadow = false, Parent = root })
	end
	-- Low brick privacy buffer walls behind South Storefront alleys (clear of extended enterable PawnLoans X[27,57] & MetroGym X[66,94])
	PartUtil.MakePart({ Name = "AlleyPrivacyWallW", Size = Vector3.new(54, 4.2, 1.0), CFrame = CFrame.new(-102, 2.3, 56.0), Color = Color3.fromRGB(118, 92, 78), Material = Enum.Material.Brick, Parent = root })
	PartUtil.MakePart({ Name = "AlleyPrivacyWallE", Size = Vector3.new(31, 4.2, 1.0), CFrame = CFrame.new(113.5, 2.3, 56.0), Color = Color3.fromRGB(118, 92, 78), Material = Enum.Material.Brick, Parent = root })
	-- Scattered parkland trees strictly inside the North Bio-Lab park buffers
	local parkTrees = {
		Vector3.new(-110, 0.4, -92), Vector3.new(110, 0.4, -92),
		Vector3.new(-18, 0.4, -116), Vector3.new(22, 0.4, -124),
	}
	for i, pt in parkTrees do
		addParkTree(root, "ParkTree_" .. i, pt, 1.0 + (i % 3) * 0.14)
	end

	local oldSpawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if oldSpawn then oldSpawn:Destroy() end
	local sp = WorldAnchors.PlayerSpawn
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name, spawnLoc.Size = "StreetSpawn", Vector3.new(6, 0.2, 6)
	spawnLoc.CFrame = CFrame.new(sp.Position.X, WorldAnchors.Y.SidewalkTop + 0.1, sp.Position.Z) * sp.Rotation
	spawnLoc.Anchored, spawnLoc.CanCollide, spawnLoc.Transparency, spawnLoc.Neutral, spawnLoc.Duration = true, false, 1, true, 0
	spawnLoc.Parent = root
	local decal = spawnLoc:FindFirstChildOfClass("Decal")
	if decal then decal:Destroy() end
end

local function buildRoadAndSidewalks(root: Folder)
	local st = WorldAnchors.Street
	local roadY = WorldAnchors.Y.RoadTop
	local swY = WorldAnchors.Y.SidewalkTop
	local aveHalf = st.SouthAvenueHalfW

	-- Flush multi-strip weathered asphalt road across X[-140, 140] at RoadTop = 0.2
	local roadStrips = {
		{ name = "NorthGutter", w = 1.6, z = -16.2, c = Color3.fromRGB(68, 70, 72), m = Enum.Material.Concrete },
		{ name = "MainRoadWestOuter", w = 4.6, z = -13.1, c = Color3.fromRGB(52, 61, 79), m = Enum.Material.Asphalt },
		{ name = "MainRoadWestTrack", w = 6.2, z = -7.7, c = Color3.fromRGB(46, 54, 70), m = Enum.Material.Asphalt },
		{ name = "MainRoadWestInner", w = 3.6, z = -2.8, c = Color3.fromRGB(52, 61, 79), m = Enum.Material.Asphalt },
		{ name = "MainRoad", w = 2.0, z = 0.0, c = Color3.fromRGB(55, 64, 82), m = Enum.Material.Asphalt },
		{ name = "MainRoadEastInner", w = 3.6, z = 2.8, c = Color3.fromRGB(52, 61, 79), m = Enum.Material.Asphalt },
		{ name = "MainRoadEastTrack", w = 6.2, z = 7.7, c = Color3.fromRGB(46, 54, 70), m = Enum.Material.Asphalt },
		{ name = "MainRoadEastOuter", w = 4.6, z = 13.1, c = Color3.fromRGB(52, 61, 79), m = Enum.Material.Asphalt },
		{ name = "SouthGutter", w = 1.6, z = 16.2, c = Color3.fromRGB(68, 70, 72), m = Enum.Material.Concrete },
	}
	for _, s in roadStrips do
		PartUtil.MakePart({ Name = s.name, Size = Vector3.new(st.LengthX, 0.2, s.w), CFrame = CFrame.new(st.Center.X, roadY - 0.1, s.z), Color = s.c, Material = s.m, Parent = root })
	end

	-- Raised concrete sidewalks (top = 0.6) + crisp light-concrete 3D curbstones grounding the GTA storefronts
	local swCol = Color3.fromRGB(162, 170, 184)
	local curbCol = Color3.fromRGB(204, 210, 222)
	PartUtil.MakePart({ Name = "NorthSidewalk", Size = Vector3.new(260, 0.6, st.SidewalkWidthZ), CFrame = CFrame.new(0, swY - 0.3, st.NorthSidewalkZ), Color = swCol, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "NorthCurbLip", Size = Vector3.new(260, 0.66, 0.85), CFrame = CFrame.new(0, swY - 0.27, -17.0), Color = curbCol, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "NorthLabApron", Size = Vector3.new(260, 0.6, 2), CFrame = CFrame.new(0, swY - 0.3, -30), Color = Color3.fromRGB(138, 144, 156), Material = Enum.Material.Concrete, Parent = root })
	for _, cx in { -135, 135 } do
		PartUtil.MakePart({ Name = "NorthConnectorCurbBase", Size = Vector3.new(10, 0.4, 0.9), CFrame = CFrame.new(cx, roadY + 0.2, -17.35), Color = curbCol, Material = Enum.Material.Concrete, Parent = root })
	end

	local wingLen = st.LengthX * 0.5 - aveHalf
	local wingCenterX = aveHalf + wingLen * 0.5
	PartUtil.MakePart({ Name = "SouthSidewalkWest", Size = Vector3.new(wingLen, 0.6, st.SidewalkWidthZ), CFrame = CFrame.new(-wingCenterX, swY - 0.3, st.SouthSidewalkZ), Color = swCol, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "SouthSidewalkEast", Size = Vector3.new(wingLen, 0.6, st.SidewalkWidthZ), CFrame = CFrame.new(wingCenterX, swY - 0.3, st.SouthSidewalkZ), Color = swCol, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "SouthCurbLipWest", Size = Vector3.new(wingLen, 0.66, 0.85), CFrame = CFrame.new(-wingCenterX, swY - 0.27, 17.0), Color = curbCol, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "SouthCurbLipEast", Size = Vector3.new(wingLen, 0.66, 0.85), CFrame = CFrame.new(wingCenterX, swY - 0.27, 17.0), Color = curbCol, Material = Enum.Material.Concrete, Parent = root })

	-- Double yellow centerlines (clear of crosswalks and the T-intersection X[-22, 22])
	local stripeY = roadY + 0.1
	local yellowC, whiteC = Color3.fromRGB(246, 198, 56), Color3.fromRGB(238, 242, 250)
	local spans = { { -138, -104 }, { -88, -32 }, { 32, 88 }, { 104, 138 } }
	for i, sp in spans do
		local len, cx = sp[2] - sp[1], (sp[1] + sp[2]) * 0.5
		for _, dz in { -0.34, 0.34 } do
			PartUtil.MakePart({ Name = "CenterLine_" .. i, Size = Vector3.new(len, 0.2, 0.3), CFrame = CFrame.new(cx, stripeY, dz), Color = yellowC, Material = Enum.Material.Concrete, CanCollide = false, CastShadow = false, Parent = root })
		end
	end
	-- Main Street crosswalks at X = -96, -24, 24, 96 + South Avenue T-intersection crosswalk at Z = 22.5
	for _, cx in { -96, -24, 24, 96 } do
		for z = -13.5, 13.5, 4.5 do
			PartUtil.MakePart({ Name = "CrosswalkStripe", Size = Vector3.new(6.8, 0.2, 2.0), CFrame = CFrame.new(cx, stripeY, z), Color = whiteC, Material = Enum.Material.Concrete, CanCollide = false, CastShadow = false, Parent = root })
		end
	end
	for x = -11, 11, 4.4 do
		PartUtil.MakePart({ Name = "AveCrosswalkStripe", Size = Vector3.new(2.0, 0.2, 6.4), CFrame = CFrame.new(x, stripeY, 22.5), Color = whiteC, Material = Enum.Material.Concrete, CanCollide = false, CastShadow = false, Parent = root })
	end
end

local function spawnProp(parent: Folder, kind: string, pos: Vector3, extra: number?)
	local m = Instance.new("Model")
	m.Name = kind
	if kind == "Crate" then
		m.PrimaryPart = PartUtil.MakePart({ Name = "CrateBody", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)), Color = Color3.fromRGB(132, 98, 64), Material = Enum.Material.WoodPlanks, Anchored = false, Parent = m })
	elseif kind == "TrashBin" then
		local body = PartUtil.MakePart({ Name = "BinBody", Size = Vector3.new(2.2, 3.0, 2.2), CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)), Color = Color3.fromRGB(44, 62, 52), Material = Enum.Material.Metal, Anchored = false, Parent = m })
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "BinLid", Size = Vector3.new(2.4, 0.4, 2.4), CFrame = CFrame.new(pos + Vector3.new(0, 3.2, 0)), Color = Color3.fromRGB(34, 46, 40), Material = Enum.Material.Metal, Anchored = false, Parent = m }), body)
		m.PrimaryPart = body
	elseif kind == "FireHydrant" then
		local body = PartUtil.MakePart({ Name = "HydrantBody", Size = Vector3.new(1.6, 2.8, 1.6), CFrame = CFrame.new(pos + Vector3.new(0, 1.4, 0)), Color = Color3.fromRGB(148, 44, 40), Material = Enum.Material.Metal, Anchored = false, Parent = m })
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "Base", Size = Vector3.new(2.2, 0.4, 2.2), CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)), Color = Color3.fromRGB(118, 36, 34), Material = Enum.Material.Metal, Anchored = false, Parent = m }), body)
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "Cap", Size = Vector3.new(2.2, 0.5, 0.7), CFrame = CFrame.new(pos + Vector3.new(0, 2.0, 0)), Color = Color3.fromRGB(168, 170, 172), Material = Enum.Material.Metal, Anchored = false, Parent = m }), body)
		m.PrimaryPart = body
	elseif kind == "StopSign" then
		local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(extra or 0), 0)
		local base = PartUtil.MakePart({ Name = "SignBase", Size = Vector3.new(2.2, 0.4, 2.2), CFrame = cf * CFrame.new(0, 0.2, 0), Color = Color3.fromRGB(82, 86, 92), Material = Enum.Material.Metal, Anchored = false, Parent = m })
		base.CustomPhysicalProperties = PhysicalProperties.new(6, 0.7, 0.1)
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "Pole", Size = Vector3.new(0.35, 7.2, 0.35), CFrame = cf * CFrame.new(0, 3.8, 0), Color = Color3.fromRGB(118, 122, 128), Material = Enum.Material.Metal, Anchored = false, Parent = m }), base)
		local signPlate = PartUtil.MakePart({ Name = "SignPlate", Size = Vector3.new(2.4, 2.4, 0.25), CFrame = cf * CFrame.new(0, 7.6, 0), Color = Color3.fromRGB(158, 36, 36), Material = Enum.Material.Metal, Anchored = false, Parent = m })
		PartUtil.AddSign(signPlate, "STOP", Enum.NormalId.Front, Color3.fromRGB(158, 36, 36), Color3.fromRGB(235, 232, 224), 0.45, 4)
		PartUtil.AddSign(signPlate, "STOP", Enum.NormalId.Back, Color3.fromRGB(158, 36, 36), Color3.fromRGB(235, 232, 224), 0.45, 4)
		PartUtil.WeldTo(signPlate, base)
		m.PrimaryPart = base
	elseif kind == "Streetlamp" then
		local dirZ = extra or 1
		local steelC = Color3.fromRGB(40, 44, 50)
		local pole = PartUtil.MakePart({ Name = "LampPole", Size = Vector3.new(0.65, 13, 0.65), CFrame = CFrame.new(pos + Vector3.new(0, 6.5, 0)), Color = steelC, Material = Enum.Material.Metal, Anchored = true, Parent = m })
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "LampBase", Size = Vector3.new(1.3, 0.9, 1.3), CFrame = CFrame.new(pos + Vector3.new(0, 0.45, 0)), Color = Color3.fromRGB(32, 36, 42), Material = Enum.Material.Metal, Anchored = false, Parent = m }), pole)
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "LampArm", Size = Vector3.new(0.45, 0.45, 3.6), CFrame = CFrame.new(pos + Vector3.new(0, 12.8, dirZ * 1.8)), Color = steelC, Material = Enum.Material.Metal, Anchored = false, Parent = m }), pole)
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "LampHood", Size = Vector3.new(1.4, 0.3, 2.0), CFrame = CFrame.new(pos + Vector3.new(0, 12.75, dirZ * 3.3)), Color = steelC, Material = Enum.Material.Metal, Anchored = false, Parent = m }), pole)
		local head = PartUtil.MakePart({ Name = "LampHead", Size = Vector3.new(1.1, 0.35, 1.6), CFrame = CFrame.new(pos + Vector3.new(0, 12.42, dirZ * 3.3)), Color = Color3.fromRGB(172, 158, 131), Material = Enum.Material.SmoothPlastic, Anchored = false, Parent = m })
		local pl = Instance.new("PointLight")
		pl.Color, pl.Brightness, pl.Range, pl.Shadows = Color3.fromRGB(255, 230, 186), 0.25, 17, false
		pl.Parent = head
		PartUtil.WeldTo(head, pole)
		m.PrimaryPart = pole
		pole.Touched:Connect(function(hit: BasePart)
			if not pole.Anchored or hit.AssemblyLinearVelocity.Magnitude < 18 then return end
			pole.Anchored = false; m:SetAttribute("Broken", true)
			pole:ApplyImpulse(hit.AssemblyLinearVelocity.Unit * 90 + Vector3.new(0, 45, 0))
			local life = if debrisCount < GameConfig.Limits.MaxDebrisParts then GameConfig.Limits.DebrisLifetimeSec else 2
			debrisCount += 1; Debris:AddItem(m, life)
			task.delay(life, function() debrisCount = math.max(0, debrisCount - 1) end)
		end)
	end
	PartUtil.TagProp(m, "Street", kind)
	m.Parent = parent
end

function CityBlockBuilder.Init(_deps: { [string]: any }?) end

function CityBlockBuilder.RebuildDestructibles()
	local root = CityBlockBuilder.GetStreetFolder()
	if destructiblesFolder then destructiblesFolder:Destroy() end
	local df = Instance.new("Folder")
	df.Name, df.Parent = "Destructibles", root
	destructiblesFolder, debrisCount = df, 0

	local y = WorldAnchors.Y.SidewalkTop
	for _, x in { -112, -68, -32, 32, 68, 112 } do
		spawnProp(df, "Streetlamp", Vector3.new(x, y, -18.5), 1)
		spawnProp(df, "Streetlamp", Vector3.new(x, y, 18.5), -1)
	end
	spawnProp(df, "StopSign", Vector3.new(-88, y, -18.5), 0)
	spawnProp(df, "StopSign", Vector3.new(88, y, 18.5), 180)
	for _, p in { Vector3.new(-54, y, -18.5), Vector3.new(54, y, 18.5), Vector3.new(-102, y, 18.5), Vector3.new(102, y, -18.5) } do
		spawnProp(df, "FireHydrant", p)
	end
	for _, p in { Vector3.new(-98, y, 26.5), Vector3.new(-30, y, 26.5), Vector3.new(30, y, 26.5), Vector3.new(98, y, 26.5), Vector3.new(-64, y, -26.5), Vector3.new(64, y, -26.5) } do
		spawnProp(df, "TrashBin", p)
	end
	for _, p in { Vector3.new(-62, y, 26.5), Vector3.new(-58.5, y, 26.5), Vector3.new(62, y, -26.5), Vector3.new(65.5, y, -26.5) } do
		spawnProp(df, "Crate", p)
	end
end

function CityBlockBuilder.Build(): Folder
	local existing = workspace:FindFirstChild("CityBlock")
	if existing then existing:Destroy() end
	local root = Instance.new("Folder")
	root.Name, root.Parent = "CityBlock", workspace
	streetFolder = root
	WorldLightingBuilder.ConfigureCityLighting()
	buildGroundAndSpawn(root)
	buildRoadAndSidewalks(root)
	StorefrontBuilder.Build(root)
	CityDecorBuilder.Build(root)
	OuterCityExpansionBuilder.Build(root)
	require(script.Parent.Parent.Town.Neighborhood).Build(root)
	local route = Color3.fromRGB(15, 74, 99)
	for _, z in { 42, 186 } do
		local pole = PartUtil.MakePart({Name="HarborSignPost",Size=Vector3.new(.5,13,.5),CFrame=CFrame.new(15,7.1,z),Color=Color3.fromRGB(53,66,90),Material=Enum.Material.Metal,Parent=root})
		local sign = PartUtil.MakePart({Name="HarborGuide",Size=Vector3.new(18,4,.4),CFrame=CFrame.new(7,13.8,z),Color=route,Material=Enum.Material.Metal,Parent=root})
		pole.CanCollide,sign.CanCollide=false,false
		PartUtil.AddSign(sign,"↑  HARBOR HEIGHTS",Enum.NormalId.Front,route,Color3.fromRGB(210,255,241),0.15,2)
	end
	CityBlockBuilder.RebuildDestructibles()
	return root
end

function CityBlockBuilder.GetStreetFolder(): Folder
	if not streetFolder or not streetFolder.Parent then return CityBlockBuilder.Build() end
	return streetFolder
end

return CityBlockBuilder
