--!strict
-- Builds the 3x open-world Grand Outer Loop Boulevards, Drivable Connector Roads, Outer Parklands, Stunt Ramps, and 5 Enterable Outer-Loop Landmarks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local StuntRampsAndTrees = require(script.Parent:WaitForChild("StuntRampsAndTrees"))
local ElevatedExpresswayBuilder = require(script.Parent:WaitForChild("ElevatedExpresswayBuilder"))
local DowntownTowersBuilder = require(script.Parent:WaitForChild("DowntownTowersBuilder"))

local OuterCityExpansionBuilder = {}

type SlidingPiece = { Part: Part, Closed: CFrame, Open: CFrame }

local ROAD_Y = WorldAnchors.Y.RoadTop -- 0.2
local SW_Y = WorldAnchors.Y.SidewalkTop -- 0.6
local MARK_Y = ROAD_Y + 0.1 -- 0.3 (top = 0.4, +0.20 above RoadTop)
local PARK_Y = 0.4
local DOOR_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local ASPHALT_C = Color3.fromRGB(46, 48, 52)
local SIDEWALK_C = Color3.fromRGB(144, 142, 136)
local YELLOW_C = Color3.fromRGB(204, 168, 56)
local WHITE_C = Color3.fromRGB(212, 212, 208)
local PARK_C = Color3.fromRGB(76, 98, 62)
local STEEL_C = Color3.fromRGB(42, 46, 52)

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

local function makeSlab(parent: Instance, name: string, x0: number, x1: number, z0: number, z1: number, topY: number, col: Color3, mat: Enum.Material)
	local sx, sz = math.abs(x1 - x0), math.abs(z1 - z0)
	if sx < 0.1 or sz < 0.1 then return end
	PartUtil.MakePart({
		Name = name,
		Size = Vector3.new(sx, topY, sz),
		CFrame = CFrame.new((x0 + x1) * 0.5, topY * 0.5, (z0 + z1) * 0.5),
		Color = col,
		Material = mat,
		CastShadow = false,
		Parent = parent,
	})
end

local function makePrompt(parent: BasePart, name: string, actionText: string, objectText: string, dist: number, holdSec: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = dist
	prompt.HoldDuration = holdSec or 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function wireSlidingDoor(trigger: BasePart, pieces: { SlidingPiece }, title: string)
	local prompt = makePrompt(trigger, "DoorPrompt", "Open Door", title, 11, 0)
	local isOpen, token = false, 0
	local function setOpen(open: boolean)
		if isOpen == open then return end
		isOpen = open
		token += 1
		local myToken = token
		prompt.ActionText = if open then "Close Door" else "Open Door"
		for _, item in pieces do
			if open then item.Part.CanCollide = false end
			local tw = TweenService:Create(item.Part, DOOR_TWEEN, { CFrame = if open then item.Open else item.Closed })
			tw:Play()
			if not open then
				tw.Completed:Once(function()
					if not isOpen and token == myToken and item.Part.Parent then item.Part.CanCollide = true end
				end)
			end
		end
		if open then
			task.delay(6.0, function()
				if isOpen and token == myToken and trigger.Parent then setOpen(false) end
			end)
		end
	end
	prompt.Triggered:Connect(function() setOpen(not isOpen) end)
end

local function addSlidingDoubleDoor(parent: Model, centerPos: Vector3, yawDeg: number, doorW: number, doorH: number, title: string)
	local cf = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local glassC, darkC, handleC = Color3.fromRGB(162, 206, 228), Color3.fromRGB(34, 38, 44), Color3.fromRGB(204, 198, 182)
	local leafW = doorW * 0.48
	mk(parent, "DoorFrameL", Vector3.new(0.24, doorH, 1.2), cf * CFrame.new(-doorW * 0.5, doorH * 0.5, 0), darkC, Enum.Material.Metal)
	mk(parent, "DoorFrameR", Vector3.new(0.24, doorH, 1.2), cf * CFrame.new(doorW * 0.5, doorH * 0.5, 0), darkC, Enum.Material.Metal)
	mk(parent, "DoorFrameTop", Vector3.new(doorW + 0.3, 0.28, 1.2), cf * CFrame.new(0, doorH, 0), darkC, Enum.Material.Metal)
	local pieces: { SlidingPiece } = {}
	for _, side in { -1, 1 } do
		local cX, oX = side * (leafW * 0.5 + 0.04), side * (leafW * 1.48)
		local closedCF = cf * CFrame.new(cX, doorH * 0.5, 0)
		local openCF = cf * CFrame.new(oX, doorH * 0.5, 0)
		local leaf = PartUtil.MakePart({
			Name = if side < 0 then "DoorLeafL" else "DoorLeafR",
			Size = Vector3.new(leafW, doorH - 0.16, 0.16),
			CFrame = closedCF,
			Color = glassC,
			Material = Enum.Material.Glass,
			Transparency = 0.45,
			Reflectance = 0.25,
			Parent = parent,
		})
		local hClosed = cf * CFrame.new(side * 0.45, 3.8, 0.16)
		local hOpen = cf * CFrame.new(side * (0.45 + leafW * 0.96), 3.8, 0.16)
		local handle = mk(parent, "DoorHandle", Vector3.new(0.14, 1.4, 0.22), hClosed, handleC, Enum.Material.Metal, true)
		table.insert(pieces, { Part = leaf, Closed = closedCF, Open = openCF })
		table.insert(pieces, { Part = handle, Closed = hClosed, Open = hOpen })
	end
	local trigger = PartUtil.MakePart({
		Name = "DoorTrigger",
		Size = Vector3.new(doorW * 0.75, 4.2, 2.2),
		CFrame = cf * CFrame.new(0, 3.6, 0),
		Color = darkC,
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	wireSlidingDoor(trigger, pieces, title)
end

local function addStreetlight(parent: Instance, name: string, pos: Vector3, armDir: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	local dir = Vector3.new(armDir.X, 0, armDir.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, 1) else dir = dir.Unit end
	local yaw = math.atan2(-dir.Z, dir.X)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	mk(m, "Base", Vector3.new(1.4, 0.8, 1.4), cf * CFrame.new(0, 0.4, 0), Color3.fromRGB(72, 76, 82), Enum.Material.Concrete)
	mk(m, "Pole", Vector3.new(0.55, 14.5, 0.55), cf * CFrame.new(0, 7.65, 0), STEEL_C, Enum.Material.Metal)
	mk(m, "Arm", Vector3.new(4.6, 0.36, 0.36), cf * CFrame.new(2.3, 14.7, 0), STEEL_C, Enum.Material.Metal)
	local head = mk(m, "LampHead", Vector3.new(1.8, 0.32, 1.0), cf * CFrame.new(4.2, 14.35, 0), Color3.fromRGB(255, 228, 174), Enum.Material.Neon, true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = Color3.fromRGB(255, 224, 168), 0.6, 28, false, head
	m.Parent = parent
end

local function addBoulevardTree(parent: Instance, name: string, pos: Vector3, scale: number)
	local m = Instance.new("Model")
	m.Name = name
	local h = 8.4 * scale
	PartUtil.MakePart({ Name = "Trunk", Size = Vector3.new(h, 1.3 * scale, 1.3 * scale), CFrame = CFrame.new(pos + Vector3.new(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(72, 56, 42), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	PartUtil.MakePart({ Name = "CanopyLow", Size = Vector3.new(8.2 * scale, 4.4 * scale, 8.2 * scale), CFrame = CFrame.new(pos + Vector3.new(0, h + 1.2 * scale, 0)), Color = Color3.fromRGB(54, 78, 46), Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	PartUtil.MakePart({ Name = "CanopyTop", Size = Vector3.new(6.0 * scale, 3.6 * scale, 6.0 * scale), CFrame = CFrame.new(pos + Vector3.new(0.7, h + 3.4 * scale, -0.5)), Color = Color3.fromRGB(68, 92, 54), Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	m.Parent = parent
end

local function buildStuntRamp(parent: Instance, name: string, pos: Vector3, yawDeg: number, rampW: number, rampH: number, rampL: number, rewardCash: number, rewardLabel: string)
	local m = Instance.new("Model")
	m.Name = name
	local baseCF = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local launchDir = baseCF:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local theta = math.atan2(rampH, rampL)
	local hyp = math.sqrt(rampL * rampL + rampH * rampH)
	local normalL = Vector3.new(0, math.cos(theta), -math.sin(theta))
	local function slopeCF(lx: number, lz: number, nOff: number): CFrame
		return baseCF * CFrame.new(Vector3.new(lx, rampH * (lz + rampL * 0.5) / rampL, lz) + normalL * nOff) * CFrame.Angles(-theta, 0, 0)
	end
	local deck = Instance.new("WedgePart")
	deck.Name, deck.Size = "RampDeck", Vector3.new(rampW, rampH, rampL)
	deck.CFrame, deck.Color, deck.Material = baseCF * CFrame.new(0, rampH * 0.5, 0), Color3.fromRGB(46, 50, 58), Enum.Material.DiamondPlate
	deck.Anchored, deck.CanCollide, deck.TopSurface, deck.BottomSurface, deck.Parent = true, true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, m

	local yellowC = Color3.fromRGB(246, 196, 36)
	for i = 0, 5 do
		local lz = -rampL * 0.34 + i * (rampL * 0.13)
		local lit = i % 2 == 0
		for _, side in { -1, 1 } do
			mk(m, if lit then "ChevronYellow" else "ChevronDark", Vector3.new(rampW * 0.34, 0.22, 0.72), slopeCF(side * rampW * 0.17, lz, 0.09) * CFrame.Angles(0, math.rad(side * 24), 0), if lit then yellowC else Color3.fromRGB(22, 24, 28), if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic, true)
		end
	end
	for _, side in { -1, 1 } do
		local sx = side * (rampW * 0.5 + 0.24)
		mk(m, "SideRail", Vector3.new(0.46, 0.58, hyp), slopeCF(sx, 0, 0.24), STEEL_C, Enum.Material.Metal)
		mk(m, "SideNeon", Vector3.new(0.28, 0.22, hyp - 0.5), slopeCF(sx, 0, 0.65), Color3.fromRGB(255, 168, 28), Enum.Material.Neon, true)
	end
	mk(m, "RearLipTrim", Vector3.new(rampW + 0.8, 0.28, 0.45), baseCF * CFrame.new(0, rampH + 0.1, rampL * 0.5 - 0.2), yellowC, Enum.Material.Metal, true)

	local trigger = PartUtil.MakePart({ Name = "LaunchTrigger", Size = Vector3.new(rampW - 0.6, 3.0, 3.8), CFrame = baseCF * CFrame.new(0, rampH + 1.3, rampL * 0.5 - 1.2), Color = yellowC, CanCollide = false, CastShadow = false, Transparency = 1, Parent = m })
	trigger.CanQuery = false
	local lastLaunch: { [Model]: number } = {}
	trigger.Touched:Connect(function(hit: BasePart)
		if hit.Anchored then return end
		local veh, root, driver = StuntRampsAndTrees.ResolveVehicle(hit)
		if not veh or not root then return end
		local now = os.clock()
		if lastLaunch[veh] and now - lastLaunch[veh] < 0.85 then return end
		local vel = root.AssemblyLinearVelocity
		local speed = vel.Magnitude
		if speed < 36 or vel:Dot(launchDir) < 16 then return end
		if lastLaunch[veh] == nil then
			veh.Destroying:Once(function() lastLaunch[veh] = nil end)
		end
		lastLaunch[veh] = now
		local mass = math.max(root.AssemblyMass, 12)
		root:ApplyImpulse((launchDir * math.clamp(speed * 0.48, 24, 46) + Vector3.new(0, math.clamp(speed * 0.68, 30, 48), 0)) * mass)
		local approachPos = Vector3.new(pos.X, pos.Y + 2.2, pos.Z) - launchDir * (rampL * 0.5 + 24)
		StuntRampsAndTrees.AwardDriverCash(driver, trigger.Position + Vector3.new(0, 3, 0), rewardCash, rewardLabel, false, CFrame.lookAt(approachPos, approachPos + launchDir))
	end)
	m.PrimaryPart = deck
	m:SetAttribute("StuntRamp", true)
	m:SetAttribute("RampName", name)
	m.Parent = parent
end

local function addRoadLinesX(parent: Folder, x0: number, x1: number, zCenter: number, fourLane: boolean)
	local len, cx = x1 - x0, (x0 + x1) * 0.5
	for _, dz in { -0.42, 0.42 } do
		mk(parent, "DoubleYellowX", Vector3.new(len, 0.2, 0.32), CFrame.new(cx, MARK_Y, zCenter + dz), YELLOW_C, Enum.Material.Concrete, true)
	end
	if fourLane then
		for x = x0 + 10, x1 - 10, 22 do
			for _, dz in { -8.5, 8.5 } do
				mk(parent, "LaneDashX", Vector3.new(8.5, 0.2, 0.32), CFrame.new(x, MARK_Y, zCenter + dz), WHITE_C, Enum.Material.Concrete, true)
			end
		end
	end
end

local function addRoadLinesZ(parent: Folder, z0: number, z1: number, xCenter: number, fourLane: boolean)
	local len, cz = z1 - z0, (z0 + z1) * 0.5
	for _, dx in { -0.42, 0.42 } do
		mk(parent, "DoubleYellowZ", Vector3.new(0.32, 0.2, len), CFrame.new(xCenter + dx, MARK_Y, cz), YELLOW_C, Enum.Material.Concrete, true)
	end
	if fourLane then
		for z = z0 + 10, z1 - 10, 22 do
			for _, dx in { -8.5, 8.5 } do
				mk(parent, "LaneDashZ", Vector3.new(0.32, 0.2, 8.5), CFrame.new(xCenter + dx, MARK_Y, z), WHITE_C, Enum.Material.Concrete, true)
			end
		end
	end
end

local function addRaisedCauseway(parent: Folder, name: string, x0: number, x1: number, z0: number, z1: number, axis: "X" | "Z")
	-- Smooth raised asphalt bridge (top = 0.6, +0.20 above 0.4 grass) with flush 2.8-stud approach wedges on both ends
	local sx, sz = x1 - x0, z1 - z0
	local cx, cz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
	PartUtil.MakePart({ Name = name, Size = Vector3.new(sx, 0.2, sz), CFrame = CFrame.new(cx, 0.5, cz), Color = ASPHALT_C, Material = Enum.Material.Asphalt, CastShadow = false, Parent = parent })
	if axis == "X" then
		for _, spec in { { x0 - 1.4, 90 }, { x1 + 1.4, -90 } } do
			local w = Instance.new("WedgePart")
			w.Name, w.Size = name .. "_Ramp", Vector3.new(sz, 0.4, 2.8)
			w.CFrame = CFrame.new(spec[1], 0.4, cz) * CFrame.Angles(0, math.rad(spec[2]), 0)
			w.Color, w.Material, w.Anchored, w.CanCollide, w.Parent = ASPHALT_C, Enum.Material.Asphalt, true, true, parent
		end
	else
		for _, spec in { { z0 - 1.4, 0 }, { z1 + 1.4, 180 } } do
			local w = Instance.new("WedgePart")
			w.Name, w.Size = name .. "_Ramp", Vector3.new(sx, 0.4, 2.8)
			w.CFrame = CFrame.new(cx, 0.4, spec[1]) * CFrame.Angles(0, math.rad(spec[2]), 0)
			w.Color, w.Material, w.Anchored, w.CanCollide, w.Parent = ASPHALT_C, Enum.Material.Asphalt, true, true, parent
		end
	end
end

local function buildBoulevardsAndConnectors(root: Folder)
	local roads = Instance.new("Folder")
	roads.Name = "OuterBoulevardsAndConnectors"
	roads.Parent = root

	-- 1. Four 4-lane Grand Outer Loop Boulevards (zero overlapping corner asphalt)
	makeSlab(roads, "NorthUptownBlvd", -440, 440, -237, -203, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(roads, "SouthCoastalBlvd", -440, 440, 293, 327, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(roads, "WestIndustrialAve", -437, -403, -203, 293, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(roads, "EastExpresswayAve", 403, 437, -203, 293, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)

	-- Centerlines & 4-lane white dashes (clear of major intersections)
	addRoadLinesX(roads, -396, -162, -220, true)
	addRoadLinesX(roads, -134, 134, -220, true)
	addRoadLinesX(roads, 162, 396, -220, true)
	addRoadLinesX(roads, -396, -20, 310, true)
	addRoadLinesX(roads, 20, 396, 310, true)
	addRoadLinesZ(roads, -196, -22, -420, true)
	addRoadLinesZ(roads, 22, 286, -420, true)
	addRoadLinesZ(roads, -196, -22, 420, true)
	addRoadLinesZ(roads, 22, 286, 420, true)

	-- Raised Concrete Boulevard Sidewalks (top = 0.6, cleanly gapped at every connector, Downtown avenue, Skyline Blvd, On-Ramp & landmark entrance)
	local swSpecs = {
		-- North Uptown Blvd outer & inner sidewalks (inner gapped at NW/NE On-Ramps X[±374,±300] and West/East Downtown Aves X[±295,±269])
		{ "NorthBlvdSW_NW", -445, -202, -245, -237 }, { "NorthBlvdSW_NM", -158, 198, -245, -237 }, { "NorthBlvdSW_NE", 242, 445, -245, -237 },
		{ "NorthBlvdSW_SW1", -395, -374, -203, -195 }, { "NorthBlvdSW_SW2", -255, -163, -203, -195 }, { "NorthBlvdSW_SM", -133, 133, -203, -195 },
		{ "NorthBlvdSW_SE1", 163, 255, -203, -195 }, { "NorthBlvdSW_SE2", 374, 395, -203, -195 },
		-- South Coastal Blvd outer & inner sidewalks (inner gapped at SW/SE On-Ramps X[±374,±300] and Cedar/Birch Streets X[±264,±240])
		{ "SouthBlvdSW_SW", -445, -236, 327, 335 }, { "SouthBlvdSW_SE", -204, -14, 327, 335 }, { "SouthBlvdSW_Harbor", 14, 445, 327, 335 },
		{ "SouthBlvdSW_NW1", -395, -374, 285, 293 }, { "SouthBlvdSW_NW2", -240, -20, 285, 293 },
		{ "SouthBlvdSW_NE1", 20, 240, 285, 293 }, { "SouthBlvdSW_NE2", 374, 395, 285, 293 },
		-- West Industrial Ave outer & inner sidewalks (inner gapped at Skyline Blvd Z[-144,-116], West Connector Z[-23,23], Maple Lane Z[100,124], Oakwood Dr Z[238,262])
		{ "WestAveSW_WN", -445, -437, -237, -96 }, { "WestAveSW_WS", -445, -437, -44, 327 },
		{ "WestAveSW_EN1", -403, -395, -195, -144 }, { "WestAveSW_EN2", -403, -395, -116, -23 },
		{ "WestAveSW_ES1", -403, -395, 23, 100 }, { "WestAveSW_ES2", -403, -395, 124, 238 }, { "WestAveSW_ES3", -403, -395, 262, 285 },
		-- East Expressway Ave outer & inner sidewalks (inner gapped at Skyline Blvd Z[-144,-116], East Connector Z[-23,23], Maple Lane Z[100,124], Oakwood Dr Z[238,262])
		{ "EastAveSW_EN", 437, 445, -237, 44 }, { "EastAveSW_ES", 437, 445, 116, 327 },
		{ "EastAveSW_WN1", 395, 403, -195, -144 }, { "EastAveSW_WN2", 395, 403, -116, -23 },
		{ "EastAveSW_WS1", 395, 403, 23, 100 }, { "EastAveSW_WS2", 395, 403, 124, 238 }, { "EastAveSW_WS3", 395, 403, 262, 285 },
	}
	for _, s in swSpecs do
		makeSlab(roads, s[1], s[2], s[3], s[4], s[5], SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	end

	-- 2. Drivable Connector Roads linking all Core Districts flush into the Grand Outer Loop
	-- West Connector (Z=0, X[-403,-306], links Construction Site straight to West Industrial Ave)
	makeSlab(roads, "WestConnectorRoad", -403, -306, -17, 17, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(roads, "WestConnSW_N", -395, -306, -23, -17, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	makeSlab(roads, "WestConnSW_S", -395, -306, 17, 23, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	addRoadLinesX(roads, -398, -310, 0, false)

	-- East Connector (Z=0, X[306,403] + raised bridge over OverpassEastGrass X[274,306], links Highway Overpass straight to East Expressway)
	makeSlab(roads, "EastConnectorRoad", 306, 403, -17, 17, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	addRaisedCauseway(roads, "EastOverpassBridge", 274, 306, -17, 17, "X")
	makeSlab(roads, "EastConnSW_N", 306, 395, -23, -17, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	makeSlab(roads, "EastConnSW_S", 306, 395, 17, 23, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	addRoadLinesX(roads, 310, 398, 0, false)

	-- South Connector (X=0, Z[236,293] + smooth transition Z[224,236] clear of BlueHouse Z=219.6, gapped cleanly at Oakwood Dr Z[238,262])
	makeSlab(roads, "SouthConnectorRoad", -14, 14, 236, 293, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	addRaisedCauseway(roads, "SouthSuburbLink", -14, 14, 224, 236, "Z")
	makeSlab(roads, "SouthConnSW_W", -20, -14, 262, 285, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	makeSlab(roads, "SouthConnSW_E", 14, 20, 262, 285, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
	addRoadLinesZ(roads, 266, 289, 0, false)

	-- Twin North Connectors (X = -148 and X = 148, Z[-203,-58] + flush Main Street slip-avenues X[-140,-130] & X[130,140] Z[-58,-17])
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "West" else "East"
		local cx = side * 148
		local loX, hiX = cx - 10, cx + 10
		makeSlab(roads, "NorthConn_" .. tag, loX, hiX, -203, -68, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
		local pLo, pHi = if side < 0 then -158 else 130, if side < 0 then -130 else 158
		makeSlab(roads, "NorthConnPlaza_" .. tag, pLo, pHi, -68, -58, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
		local sLo, sHi = if side < 0 then -140 else 130, if side < 0 then -130 else 140
		makeSlab(roads, "NorthConnSlip_" .. tag, sLo, sHi, -58, -17, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
		makeSlab(roads, "NorthConnSW_OuterN_" .. tag, cx + side * 10, cx + side * 15, -195, -144, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
		makeSlab(roads, "NorthConnSW_OuterS_" .. tag, cx + side * 10, cx + side * 15, -116, -58, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
		makeSlab(roads, "NorthConnSW_Inner_" .. tag, cx - side * 15, cx - side * 10, -195, -62, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
		addRoadLinesZ(roads, -198, -148, cx, false)
		addRoadLinesZ(roads, -112, -72, cx, false)
	end

	-- 3. Narrow Outer Green Buffer Strips ONLY (NW/NE Downtown High-Rises & SW/SE Suburban Quadrants cleared of grass!)
	local outerParks = {
		{ "OuterParkW_MidN", -395, -306, -58, -23 },
		{ "OuterParkW_MidS", -395, -306, 23, 56 },
		{ "OuterParkE_MidN", 306, 395, -58, -23 },
		{ "OuterParkE_MidS", 306, 395, 23, 56 },
		{ "OuterParkS_CenterW", -108, -20, 262, 285 },
		{ "OuterParkS_CenterE", 20, 108, 262, 285 },
	}
	for _, p in outerParks do
		makeSlab(roads, p[1], p[2], p[3], p[4], p[5], PARK_Y, PARK_C, Enum.Material.Grass)
	end

	-- 4. Boulevard Streetlights, Buffer Trees & 4 Grand Outer-Loop Stunt Ramps
	for _, x in { -384, -220, -100, 0, 100, 220, 384 } do
		addStreetlight(roads, "NorthLamp_" .. x, Vector3.new(x, SW_Y, -198.5), Vector3.new(0, 0, -1))
		addStreetlight(roads, "SouthLamp_" .. x, Vector3.new(if x == 0 then 17 else x, SW_Y, 288.5), Vector3.new(0, 0, 1))
	end
	for _, z in { -168, -80, 80, 210 } do
		addStreetlight(roads, "WestLamp_" .. z, Vector3.new(-398.5, SW_Y, z), Vector3.new(-1, 0, 0))
		addStreetlight(roads, "EastLamp_" .. z, Vector3.new(398.5, SW_Y, z), Vector3.new(1, 0, 0))
	end
	local treeCoords = {
		Vector3.new(-350, PARK_Y, -40), Vector3.new(-350, PARK_Y, 40),
		Vector3.new(350, PARK_Y, -40), Vector3.new(350, PARK_Y, 40),
		Vector3.new(-68, PARK_Y, 274), Vector3.new(68, PARK_Y, 274),
	}
	for i, pt in treeCoords do
		addBoulevardTree(roads, "OuterBlvdTree_" .. i, pt, 1.05 + (i % 3) * 0.12)
	end

	-- 4 Boulevard Stunt Ramps placed on wide straightaways clear of intersections & driveways
	buildStuntRamp(roads, "OuterRamp_NorthBlvd", Vector3.new(20, ROAD_Y, -211.5), 90, 10.0, 4.4, 18.0, 30, "+$30 UPTOWN JUMP!")
	buildStuntRamp(roads, "OuterRamp_SouthBlvd", Vector3.new(120, ROAD_Y, 318.5), -90, 10.0, 4.4, 18.0, 30, "+$30 COASTAL JUMP!")
	buildStuntRamp(roads, "OuterRamp_WestAve", Vector3.new(-411.5, ROAD_Y, 145), 180, 10.0, 4.4, 18.0, 30, "+$30 INDUSTRIAL JUMP!")
	buildStuntRamp(roads, "OuterRamp_EastAve", Vector3.new(411.5, ROAD_Y, -110), 0, 10.0, 4.4, 18.0, 30, "+$30 EXPRESSWAY JUMP!")
end

local function buildPayNSpray(parent: Folder)
	-- Pay-n-Spray Customs Garage at (X=220, Z=-265), facing South toward Z=-220; 40w x 34d x 15h, wide 16-stud open bay archway
	local m = Instance.new("Model")
	m.Name = "PayNSprayGarage"
	local cx, cz, w, d, h = 220, -265, 40, 34, 15
	local frontZ, backZ, floorTop = cz + d * 0.5, cz - d * 0.5, 0.4 -- frontZ = -248, backZ = -282
	local wallC, trimC, neonGreen = Color3.fromRGB(148, 152, 158), Color3.fromRGB(42, 48, 56), Color3.fromRGB(52, 232, 118)

	-- Drive-in apron flush from North Uptown Blvd (Z=-237) into garage + smooth approach wedge
	makeSlab(m, "DriveInApron", cx - 22, cx + 22, frontZ, -237, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(m, "GarageFloor", cx - w * 0.5, cx + w * 0.5, backZ, frontZ, floorTop, Color3.fromRGB(102, 106, 112), Enum.Material.Concrete)
	local lip = Instance.new("WedgePart")
	lip.Name, lip.Size = "DriveInLip", Vector3.new(18, 0.2, 2.2)
	lip.CFrame = CFrame.new(cx, 0.3, frontZ + 1.1) * CFrame.Angles(0, math.rad(180), 0)
	lip.Color, lip.Material, lip.Anchored, lip.CanCollide, lip.Parent = Color3.fromRGB(102, 106, 112), Enum.Material.Concrete, true, true, m

	-- Outer walls & roof leaving wide 16-stud open bay archway (X[212,228], height 11.5)
	mk(m, "BackWall", Vector3.new(w, h, 1.2), CFrame.new(cx, floorTop + h * 0.5, backZ + 0.6), wallC, Enum.Material.CorrodedMetal)
	mk(m, "WestWall", Vector3.new(1.2, h, d - 1.2), CFrame.new(cx - w * 0.5 + 0.6, floorTop + h * 0.5, cz), wallC, Enum.Material.CorrodedMetal)
	mk(m, "EastWall", Vector3.new(1.2, h, d - 1.2), CFrame.new(cx + w * 0.5 - 0.6, floorTop + h * 0.5, cz), wallC, Enum.Material.CorrodedMetal)
	mk(m, "RoofSlab", Vector3.new(w + 1.2, 1.2, d + 1.2), CFrame.new(cx, floorTop + h + 0.6, cz), trimC, Enum.Material.Concrete)
	mk(m, "FrontWallL", Vector3.new(12, h, 1.2), CFrame.new(cx - 14, floorTop + h * 0.5, frontZ - 0.6), wallC, Enum.Material.CorrodedMetal)
	mk(m, "FrontWallR", Vector3.new(12, h, 1.2), CFrame.new(cx + 14, floorTop + h * 0.5, frontZ - 0.6), wallC, Enum.Material.CorrodedMetal)
	mk(m, "BayHeader", Vector3.new(16, 3.5, 1.2), CFrame.new(cx, floorTop + 13.25, frontZ - 0.6), trimC, Enum.Material.Metal)
	-- Yellow/black hazard pillars framing the 16-stud open bay
	for _, side in { -1, 1 } do
		mk(m, "BayBollard", Vector3.new(0.8, 3.6, 0.8), CFrame.new(cx + side * 8.4, floorTop + 1.8, frontZ + 0.8), YELLOW_C, Enum.Material.Metal)
	end

	-- Bright neon PAY-N-SPRAY fascia sign + neon accent bars
	local signBoard = mk(m, "PayNSpraySign", Vector3.new(28, 4.0, 0.7), CFrame.new(cx, floorTop + h + 3.2, frontZ + 0.4), Color3.fromRGB(22, 28, 36), Enum.Material.Metal)
	PartUtil.AddSign(signBoard, "PAY-N-SPRAY CUSTOMS", Enum.NormalId.Back, Color3.fromRGB(18, 30, 26), neonGreen, 0.05, 8)
	mk(m, "NeonAccentTop", Vector3.new(38, 0.35, 0.35), CFrame.new(cx, floorTop + h + 0.8, frontZ + 0.75), neonGreen, Enum.Material.Neon, true)
	mk(m, "NeonAccentBay", Vector3.new(16.6, 0.32, 0.32), CFrame.new(cx, floorTop + 11.6, frontZ + 0.2), Color3.fromRGB(52, 206, 255), Enum.Material.Neon, true)

	-- Furnished interior: flanking hydraulic lift posts, red tool chests, tires, spray nozzles & overhead shop lights
	for _, side in { -1, 1 } do
		local sx = cx + side * 12.2
		mk(m, "LiftPost", Vector3.new(1.0, 10.5, 1.0), CFrame.new(sx, floorTop + 5.25, cz), Color3.fromRGB(42, 102, 186), Enum.Material.Metal)
		mk(m, "ToolChest", Vector3.new(4.6, 3.8, 2.4), CFrame.new(cx + side * 14.5, floorTop + 1.9, backZ + 3.0), Color3.fromRGB(192, 38, 36), Enum.Material.Metal)
		mk(m, "SprayNozzleBar", Vector3.new(0.5, 0.5, 16), CFrame.new(cx + side * 9.5, floorTop + 10.8, cz), Color3.fromRGB(174, 180, 188), Enum.Material.Metal, true)
		local lamp = mk(m, "GarageLamp", Vector3.new(4.0, 0.25, 1.6), CFrame.new(cx + side * 8.0, floorTop + 14.6, cz), Color3.fromRGB(238, 248, 255), Enum.Material.Neon, true)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = Color3.fromRGB(232, 246, 255), 36, 1.7, false, lamp
	end
	for stack = 0, 2 do
		PartUtil.MakePart({ Name = "GarageTire", Size = Vector3.new(0.9, 2.5, 2.5), CFrame = CFrame.new(cx - 16.5, floorTop + 0.45 + stack * 0.92, cz + 6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(30, 32, 36), Material = Enum.Material.Rubber, Shape = Enum.PartType.Cylinder, Parent = m })
	end

	-- Glowing green Floor Trigger Pad (top = 0.64, +0.24 above GarageFloor 0.40, zero Z-fighting!)
	local pad = mk(m, "PayNSprayPad", Vector3.new(12, 0.24, 14), CFrame.new(cx, floorTop + 0.12, cz + 1), neonGreen, Enum.Material.Neon, true)
	pad:SetAttribute("LandmarkAction", "PayNSpray")
	local padLight = Instance.new("PointLight")
	padLight.Color, padLight.Brightness, padLight.Range, padLight.Parent = neonGreen, 1.4, 24, pad
	makePrompt(pad, "PayNSprayPrompt", "Respray & Clear Stars ($150)", "Pay-n-Spray Garage", 16, 0)
	m.Parent = parent
end

local function buildSkylineSafehouse(parent: Folder)
	-- Skyline Safehouse Apartment Tower at (X=-220, Z=360), facing North toward Z=310
	-- Grand street-level enterable Safehouse Penthouse Lobby & Suite: 46w x 38d x 13h
	local m = Instance.new("Model")
	m.Name = "SkylineSafehouseTower"
	local cx, cz, w, d, h = -220, 360, 46, 38, 13
	local frontZ, backZ, floorTop = cz - d * 0.5, cz + d * 0.5, SW_Y -- frontZ = 341, backZ = 379, floorTop = 0.6
	local wallC, trimC, glassC = Color3.fromRGB(218, 212, 202), Color3.fromRGB(46, 52, 62), Color3.fromRGB(78, 114, 138)

	-- Wide front driveway at (-220, 0.2, 330) flush to South Coastal Blvd (Z=327)
	makeSlab(m, "SafehouseDriveway", cx - 16, cx + 16, 327, frontZ, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(m, "SuiteFloor", cx - w * 0.5, cx + w * 0.5, frontZ, backZ, floorTop, Color3.fromRGB(124, 92, 64), Enum.Material.WoodPlanks)

	-- Ground-floor suite shell (opening centered on North wall at Z=341, width 8 studs)
	local midY = floorTop + h * 0.5
	mk(m, "BackWall", Vector3.new(w, h, 1.2), CFrame.new(cx, midY, backZ - 0.6), wallC, Enum.Material.Limestone)
	mk(m, "WestWall", Vector3.new(1.2, h, d - 1.2), CFrame.new(cx - w * 0.5 + 0.6, midY, cz), wallC, Enum.Material.Limestone)
	mk(m, "EastWall", Vector3.new(1.2, h, d - 1.2), CFrame.new(cx + w * 0.5 - 0.6, midY, cz), wallC, Enum.Material.Limestone)
	mk(m, "SuiteCeiling", Vector3.new(w, 1.0, d), CFrame.new(cx, floorTop + h + 0.5, cz), Color3.fromRGB(238, 236, 230), Enum.Material.Concrete)
	-- Front North glass-and-limestone lobby facade flanking the 8-stud sliding double door
	local sideW = (w - 8.0) * 0.5
	for _, side in { -1, 1 } do
		local sx = cx + side * (4.0 + sideW * 0.5)
		mk(m, "FrontBase", Vector3.new(sideW, 2.2, 1.0), CFrame.new(sx, floorTop + 1.1, frontZ + 0.5), trimC, Enum.Material.Concrete)
		mk(m, "FrontTop", Vector3.new(sideW, 3.0, 1.0), CFrame.new(sx, floorTop + h - 1.5, frontZ + 0.5), wallC, Enum.Material.Limestone)
		PartUtil.MakePart({ Name = "LobbyWindow", Size = Vector3.new(sideW - 1.6, h - 5.2, 0.18), CFrame = CFrame.new(sx, floorTop + 6.1, frontZ + 0.5), Color = glassC, Material = Enum.Material.Glass, Transparency = 0.52, Reflectance = 0.30, Parent = m })
	end
	mk(m, "DoorHeader", Vector3.new(8.0, 3.8, 1.0), CFrame.new(cx, floorTop + h - 1.9, frontZ + 0.5), trimC, Enum.Material.Metal)
	addSlidingDoubleDoor(m, Vector3.new(cx, floorTop, frontZ + 0.5), 180, 8.0, 9.0, "Skyline Safehouse")
	-- Grand entryway marquee awning & glowing sign
	mk(m, "EntryCanopy", Vector3.new(18, 0.7, 5.5), CFrame.new(cx, floorTop + 10.6, frontZ - 2.6), trimC, Enum.Material.Metal)
	local sign = mk(m, "SafehouseSign", Vector3.new(18, 2.6, 0.5), CFrame.new(cx, floorTop + 12.2, frontZ - 5.2), Color3.fromRGB(24, 30, 40), Enum.Material.Metal)
	PartUtil.AddSign(sign, "SKYLINE SAFEHOUSE", Enum.NormalId.Front, Color3.fromRGB(20, 26, 38), Color3.fromRGB(118, 224, 255), 0.08, 6)

	-- Sleek Luxury Condo Tower rising above the suite (Y = 14.6 to Y = 92)
	local towerH = 77
	mk(m, "CondoTowerCore", Vector3.new(w - 4, towerH, d - 4), CFrame.new(cx, floorTop + h + 1.0 + towerH * 0.5, cz), Color3.fromRGB(52, 68, 86), Enum.Material.Glass)
	for floorY = 22, 86, 12 do
		mk(m, "BalconyBand", Vector3.new(w - 1.2, 1.4, d - 1.2), CFrame.new(cx, floorY, cz), wallC, Enum.Material.Limestone)
	end
	mk(m, "TowerCrown", Vector3.new(w - 2.4, 3.0, d - 2.4), CFrame.new(cx, floorTop + h + 1.0 + towerH + 1.5, cz), trimC, Enum.Material.Metal)
	mk(m, "TowerCrownGlow", Vector3.new(w - 1.6, 0.6, d - 1.6), CFrame.new(cx, floorTop + h + 1.0 + towerH + 3.3, cz), Color3.fromRGB(92, 204, 255), Enum.Material.Neon, true)

	-- Furnished Luxury Penthouse Suite Interior (46 x 38 x 13)
	for _, dx in { -11, 11 } do
		for _, dz in { -7, 7 } do
			local lamp = mk(m, "SuiteLight", Vector3.new(3.6, 0.24, 3.6), CFrame.new(cx + dx, floorTop + h - 0.15, cz + dz), Color3.fromRGB(255, 236, 198), Enum.Material.Neon, true)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = Color3.fromRGB(255, 232, 192), 34, 1.45, false, lamp
		end
	end
	-- Plush area rug (top = floorTop + 0.22 = 0.82, zero Z-fighting!)
	mk(m, "LivingRug", Vector3.new(18, 0.22, 14), CFrame.new(cx, floorTop + 0.11, cz + 4), Color3.fromRGB(218, 208, 192), Enum.Material.Fabric, true)
	-- L-shaped sectional sofa + coffee table + giant flatscreen TV on back wall
	mk(m, "SofaMain", Vector3.new(13, 2.0, 3.6), CFrame.new(cx, floorTop + 1.0, cz + 1.5), Color3.fromRGB(64, 72, 84), Enum.Material.Fabric)
	mk(m, "SofaBack", Vector3.new(13, 2.2, 0.9), CFrame.new(cx, floorTop + 2.5, cz + 0.1), Color3.fromRGB(54, 62, 74), Enum.Material.Fabric)
	mk(m, "SofaChaise", Vector3.new(3.6, 2.0, 7.6), CFrame.new(cx - 4.7, floorTop + 1.0, cz + 5.2), Color3.fromRGB(64, 72, 84), Enum.Material.Fabric)
	mk(m, "CoffeeTable", Vector3.new(6.2, 1.5, 3.2), CFrame.new(cx + 1.2, floorTop + 0.75, cz + 6.4), Color3.fromRGB(72, 52, 38), Enum.Material.Wood)
	mk(m, "MediaConsole", Vector3.new(13, 2.2, 2.0), CFrame.new(cx, floorTop + 1.1, backZ - 2.4), Color3.fromRGB(48, 42, 38), Enum.Material.Wood)
	mk(m, "BigScreenTVFrame", Vector3.new(11.6, 6.2, 0.4), CFrame.new(cx, floorTop + 6.2, backZ - 1.5), Color3.fromRGB(22, 24, 28), Enum.Material.Metal)
	mk(m, "BigScreenTVGlow", Vector3.new(10.8, 5.4, 0.2), CFrame.new(cx, floorTop + 6.2, backZ - 1.78), Color3.fromRGB(58, 152, 214), Enum.Material.Neon, true)

	-- Modern Kitchen Island, Stools & Stainless Appliances on East wing
	local kx = cx + 14.5
	mk(m, "KitchenIsland", Vector3.new(4.2, 3.2, 12.0), CFrame.new(kx - 2.5, floorTop + 1.6, cz - 1.5), Color3.fromRGB(56, 62, 70), Enum.Material.SmoothPlastic)
	mk(m, "IslandMarble", Vector3.new(4.8, 0.3, 12.6), CFrame.new(kx - 2.5, floorTop + 3.35, cz - 1.5), Color3.fromRGB(242, 240, 234), Enum.Material.Marble)
	for _, dz in { -4.5, -1.5, 1.5 } do
		PartUtil.MakePart({ Name = "BarStool", Size = Vector3.new(2.1, 1.5, 1.5), CFrame = CFrame.new(kx - 5.9, floorTop + 1.05, cz + dz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(168, 124, 82), Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, Parent = m })
	end
	mk(m, "KitchenCounters", Vector3.new(3.0, 3.2, 16.0), CFrame.new(cx + w * 0.5 - 2.8, floorTop + 1.6, cz - 1.5), Color3.fromRGB(224, 220, 212), Enum.Material.Concrete)
	mk(m, "StainlessFridge", Vector3.new(3.2, 7.6, 4.0), CFrame.new(cx + w * 0.5 - 2.8, floorTop + 3.8, cz + 9.2), Color3.fromRGB(178, 184, 192), Enum.Material.Metal)

	-- Glowing Blue Armor Locker on West wing (LandmarkAction = "ArmorLocker")
	local armorGlow = Color3.fromRGB(56, 188, 255)
	local locker = mk(m, "ArmorLocker", Vector3.new(3.0, 7.8, 5.2), CFrame.new(cx - w * 0.5 + 2.8, floorTop + 3.9, cz - 2.0), Color3.fromRGB(34, 42, 54), Enum.Material.Metal)
	locker:SetAttribute("LandmarkAction", "ArmorLocker")
	mk(m, "ArmorLockerGlow", Vector3.new(0.24, 6.4, 4.2), CFrame.new(cx - w * 0.5 + 4.35, floorTop + 3.9, cz - 2.0), armorGlow, Enum.Material.Neon, true)
	local armLight = Instance.new("PointLight")
	armLight.Color, armLight.Brightness, armLight.Range, armLight.Parent = armorGlow, 1.2, 18, locker
	makePrompt(locker, "ArmorPrompt", "Equip Kevlar Armor", "Safehouse Armor Locker", 12, 0)

	-- Cozy Safehouse Bed in SW Suite Nook (LandmarkAction = "SafehouseRest")
	local bx, bz = cx - 15.2, backZ - 7.0
	mk(m, "BedFrame", Vector3.new(7.4, 1.4, 8.6), CFrame.new(bx, floorTop + 0.7, bz), Color3.fromRGB(76, 52, 38), Enum.Material.Wood)
	local bed = mk(m, "SafehouseBed", Vector3.new(6.8, 1.2, 8.0), CFrame.new(bx, floorTop + 2.0, bz), Color3.fromRGB(236, 232, 224), Enum.Material.Fabric)
	bed:SetAttribute("LandmarkAction", "SafehouseRest")
	mk(m, "BedBlanket", Vector3.new(7.0, 0.45, 5.2), CFrame.new(bx, floorTop + 2.7, bz - 1.1), Color3.fromRGB(56, 98, 134), Enum.Material.Fabric, true)
	mk(m, "BedHeadboard", Vector3.new(7.6, 4.4, 0.7), CFrame.new(bx, floorTop + 2.2, bz + 4.2), Color3.fromRGB(64, 44, 32), Enum.Material.Wood)
	makePrompt(bed, "SafehouseRestPrompt", "Rest, Heal & Clear Stars", "Safehouse Suite", 12, 0)
	m.Parent = parent
end

local function buildUptown247Mart(parent: Folder)
	-- Uptown 24/7 SuperMart at (X=-180, Z=-265), facing South toward Z=-220; 34w x 28d x 12h
	local m = Instance.new("Model")
	m.Name = "Uptown247Mart"
	local cx, cz, w, d, h = -180, -265, 34, 28, 12
	local frontZ, backZ, floorTop = cz + d * 0.5, cz - d * 0.5, SW_Y -- frontZ = -251, backZ = -279
	local wallC, greenC, orangeC = Color3.fromRGB(224, 220, 210), Color3.fromRGB(36, 118, 68), Color3.fromRGB(224, 112, 36)

	-- Parking apron flush to North Uptown Blvd (Z=-237) + painted stalls
	makeSlab(m, "MartParkingLot", cx - 22, cx + 22, frontZ, -237, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	for _, px in { cx - 16, cx - 8, cx + 8, cx + 16 } do
		mk(m, "ParkingLine", Vector3.new(0.32, 0.2, 8.0), CFrame.new(px, MARK_Y, -246), WHITE_C, Enum.Material.Concrete, true)
	end
	-- Checkered vinyl floor spanning full footprint (top = 0.6) so all walls sit 100% grounded
	local innerD = d - 2
	local tw, td = w / 6, d / 6
	for i = 0, 5 do
		for j = 0, 5 do
			mk(m, "MartTile", Vector3.new(tw, floorTop, td), CFrame.new((cx - w * 0.5) + tw * (i + 0.5), floorTop * 0.5, backZ + td * (j + 0.5)), if (i + j) % 2 == 0 then Color3.fromRGB(238, 236, 230) else Color3.fromRGB(204, 218, 208), Enum.Material.SmoothPlastic)
		end
	end

	-- Store shell + big glass storefront + working sliding glass double doors
	local midY = floorTop + h * 0.5
	mk(m, "BackWall", Vector3.new(w, h, 1.0), CFrame.new(cx, midY, backZ + 0.5), wallC, Enum.Material.Concrete)
	mk(m, "WestWall", Vector3.new(1.0, h, innerD), CFrame.new(cx - w * 0.5 + 0.5, midY, cz), wallC, Enum.Material.Concrete)
	mk(m, "EastWall", Vector3.new(1.0, h, innerD), CFrame.new(cx + w * 0.5 - 0.5, midY, cz), wallC, Enum.Material.Concrete)
	mk(m, "RoofSlab", Vector3.new(w + 1.0, 1.2, d + 1.0), CFrame.new(cx, floorTop + h + 0.6, cz), Color3.fromRGB(58, 62, 68), Enum.Material.Concrete)
	local sideW = (w - 7.4) * 0.5
	for _, side in { -1, 1 } do
		local sx = cx + side * (3.7 + sideW * 0.5)
		mk(m, "FrontWainscot", Vector3.new(sideW, 2.4, 1.0), CFrame.new(sx, floorTop + 1.2, frontZ - 0.5), greenC, Enum.Material.Concrete)
		mk(m, "FrontUpper", Vector3.new(sideW, 3.0, 1.0), CFrame.new(sx, floorTop + h - 1.5, frontZ - 0.5), wallC, Enum.Material.Concrete)
		PartUtil.MakePart({ Name = "MartWindow", Size = Vector3.new(sideW - 1.4, h - 5.4, 0.16), CFrame = CFrame.new(sx, floorTop + 5.7, frontZ - 0.5), Color = Color3.fromRGB(168, 210, 226), Material = Enum.Material.Glass, Transparency = 0.56, Reflectance = 0.25, Parent = m })
	end
	mk(m, "DoorHeader", Vector3.new(7.4, 3.2, 1.0), CFrame.new(cx, floorTop + h - 1.6, frontZ - 0.5), greenC, Enum.Material.Concrete)
	addSlidingDoubleDoor(m, Vector3.new(cx, floorTop, frontZ - 0.5), 0, 7.4, 8.6, "Uptown 24/7 Mart")
	-- Iconic 24/7 green/orange fascia stripes & sign
	mk(m, "StripeGreen", Vector3.new(w + 0.8, 1.1, 0.5), CFrame.new(cx, floorTop + h + 0.2, frontZ + 0.35), greenC, Enum.Material.SmoothPlastic)
	mk(m, "StripeOrange", Vector3.new(w + 0.8, 0.6, 0.5), CFrame.new(cx, floorTop + h - 0.65, frontZ + 0.35), orangeC, Enum.Material.SmoothPlastic)
	local sign = mk(m, "MartSign", Vector3.new(20, 3.2, 0.6), CFrame.new(cx, floorTop + h + 2.4, frontZ + 0.35), Color3.fromRGB(22, 42, 30), Enum.Material.Metal)
	PartUtil.AddSign(sign, "24/7 SUPERMART", Enum.NormalId.Back, Color3.fromRGB(20, 56, 36), Color3.fromRGB(255, 212, 92), 0.08, 6)

	-- Bright overhead store fluorescent lamps
	for _, dx in { -8, 8 } do
		for _, dz in { -5.5, 5.5 } do
			local lamp = mk(m, "MartLamp", Vector3.new(4.2, 0.24, 1.2), CFrame.new(cx + dx, floorTop + h - 0.15, cz + dz), Color3.fromRGB(246, 250, 255), Enum.Material.Neon, true)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = Color3.fromRGB(242, 248, 255), 30, 1.45, false, lamp
		end
	end

	-- 3 Product Aisles stocked with colorful snack/box displays
	local itemColors = { Color3.fromRGB(218, 62, 52), Color3.fromRGB(64, 152, 224), Color3.fromRGB(242, 196, 52), Color3.fromRGB(72, 186, 98) }
	for idx, ax in { cx - 2, cx + 5.5, cx + 12.2 } do
		mk(m, "AisleShelf_" .. idx, Vector3.new(2.2, 5.6, 12.4), CFrame.new(ax, floorTop + 2.8, cz + 0.5), Color3.fromRGB(226, 224, 218), Enum.Material.Metal)
		for row = 1, 3 do
			mk(m, "StockRow", Vector3.new(2.45, 0.75, 11.4), CFrame.new(ax, floorTop + 1.2 + row * 1.35, cz + 0.5), itemColors[((idx + row) % #itemColors) + 1], Enum.Material.SmoothPlastic, true)
		end
	end

	-- Back-wall illuminated Glass Drink Coolers
	mk(m, "DrinkCoolerBody", Vector3.new(24, 7.8, 2.2), CFrame.new(cx + 2, floorTop + 3.9, backZ + 2.2), Color3.fromRGB(48, 56, 66), Enum.Material.Metal)
	mk(m, "DrinkCoolerGlow", Vector3.new(22, 6.2, 0.24), CFrame.new(cx + 2, floorTop + 4.1, backZ + 3.4), Color3.fromRGB(168, 232, 255), Enum.Material.Neon, true)

	-- Checkout Counter + Robbable Cash Register + AlarmBeacon (auto-wired by StoreRobberyService!)
	local regX, regZ = cx - 10.4, frontZ - 7.8
	mk(m, "CheckoutCounter", Vector3.new(6.8, 3.0, 2.4), CFrame.new(regX, floorTop + 1.5, regZ), greenC, Enum.Material.SmoothPlastic)
	mk(m, "CheckoutTop", Vector3.new(7.2, 0.28, 2.8), CFrame.new(regX, floorTop + 3.14, regZ), Color3.fromRGB(238, 236, 230), Enum.Material.Marble)
	local regPos = Vector3.new(regX, floorTop + 3.78, regZ + 0.1)
	local reg = mk(m, "CashRegister", Vector3.new(1.8, 1.0, 1.4), CFrame.new(regPos), Color3.fromRGB(48, 54, 64), Enum.Material.Metal)
	mk(m, "RegScreen", Vector3.new(1.3, 0.5, 0.2), CFrame.new(regPos + Vector3.new(0, 0.75, -0.35)), Color3.fromRGB(72, 228, 134), Enum.Material.Neon, true)
	mk(m, "RegDrawer", Vector3.new(1.45, 0.22, 0.16), CFrame.new(regPos + Vector3.new(0, -0.22, 0.72)), Color3.fromRGB(224, 184, 64), Enum.Material.Metal, true)
	reg:SetAttribute("RobbableRegister", true)
	reg:SetAttribute("StoreName", "Uptown 24/7 Mart")
	reg:SetAttribute("Payout", 140)
	reg:SetAttribute("CooldownSec", 45)
	reg:SetAttribute("IsVault", false)
	makePrompt(reg, "RobPrompt", "Rob Register", "Uptown 24/7 Mart ($140)", 12, 1.4)

	local beacon = mk(m, "AlarmBeacon", Vector3.new(0.9, 0.7, 0.9), CFrame.new(cx + 11.0, floorTop + 10.6, frontZ - 2.0), Color3.fromRGB(110, 22, 22), Enum.Material.Neon, true)
	beacon:SetAttribute("AlarmBeacon", true)
	beacon:SetAttribute("StoreName", "Uptown 24/7 Mart")
	local alarmLight = Instance.new("PointLight")
	alarmLight.Name, alarmLight.Color, alarmLight.Range, alarmLight.Brightness, alarmLight.Enabled, alarmLight.Parent = "AlarmLight", Color3.fromRGB(255, 32, 32), 34, 0, false, beacon
	m.Parent = parent
end

local function buildWestPolicePrecinct(parent: Folder)
	-- West Police Precinct & Impound at (X=-468, Z=-70), facing East toward X=-420
	local m = Instance.new("Model")
	m.Name = "WestPolicePrecinct"
	local cx, cz = -468, -70
	local frontX, floorTop = -450, SW_Y -- 34 deep along X[-484,-450], 42 wide along Z[-91,-49]
	local wallC, navyC, blueGlow = Color3.fromRGB(178, 180, 184), Color3.fromRGB(28, 52, 92), Color3.fromRGB(64, 152, 255)

	-- Paved cruiser parking apron flush to West Industrial Ave (X=-437) + white parking stalls
	makeSlab(m, "CruiserApron", frontX, -437, -96, -44, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	for _, pz in { -88, -80, -60, -52 } do
		mk(m, "CruiserStall", Vector3.new(9.0, 0.2, 0.32), CFrame.new(-444, MARK_Y, pz), WHITE_C, Enum.Material.Concrete, true)
	end
	-- Impound fence along north & south apron borders
	for _, fz in { -95.5, -44.5 } do
		mk(m, "ImpoundFence", Vector3.new(12, 6.8, 0.25), CFrame.new(-444, ROAD_Y + 3.4, fz), Color3.fromRGB(116, 122, 130), Enum.Material.DiamondPlate)
	end

	-- Enterable Front Lobby (X[-470,-450], Z[-84,-56], height 12) + Solid Rear HQ Block & Upper Story (Y up to 24)
	makeSlab(m, "PrecinctLobbyFloor", -484, frontX, -91, -49, floorTop, Color3.fromRGB(214, 218, 224), Enum.Material.Marble)
	mk(m, "RearHQBlock", Vector3.new(14, 24, 42), CFrame.new(-477, floorTop + 12, cz), wallC, Enum.Material.Limestone)
	mk(m, "LobbyNorthWall", Vector3.new(20, 12, 7.0), CFrame.new(-460, floorTop + 6, -87.5), wallC, Enum.Material.Limestone)
	mk(m, "LobbySouthWall", Vector3.new(20, 12, 7.0), CFrame.new(-460, floorTop + 6, -52.5), wallC, Enum.Material.Limestone)
	mk(m, "UpperStory", Vector3.new(20, 12, 42), CFrame.new(-460, floorTop + 18, cz), wallC, Enum.Material.Limestone)
	mk(m, "BlueTrimBand", Vector3.new(34.6, 1.4, 42.6), CFrame.new(cx + 1, floorTop + 12.6, cz), navyC, Enum.Material.SmoothPlastic)
	mk(m, "RoofParapet", Vector3.new(34.8, 1.6, 42.8), CFrame.new(cx + 1, floorTop + 24.8, cz), navyC, Enum.Material.Concrete)

	-- East front lobby wall at X = -450 with working sliding glass doors & glowing precinct lamps
	for _, side in { -1, 1 } do
		local sz = cz + side * 9.0
		mk(m, "LobbyFrontBase", Vector3.new(1.0, 2.4, 10.0), CFrame.new(frontX - 0.5, floorTop + 1.2, sz), navyC, Enum.Material.Concrete)
		mk(m, "LobbyFrontTop", Vector3.new(1.0, 3.0, 10.0), CFrame.new(frontX - 0.5, floorTop + 10.5, sz), wallC, Enum.Material.Limestone)
		PartUtil.MakePart({ Name = "LobbyFrontGlass", Size = Vector3.new(0.18, 6.6, 8.6), CFrame = CFrame.new(frontX - 0.5, floorTop + 5.7, sz), Color = Color3.fromRGB(142, 188, 220), Material = Enum.Material.Glass, Transparency = 0.50, Reflectance = 0.28, Parent = m })
		PartUtil.MakePart({ Name = "PrecinctGlobe", Size = Vector3.new(1.6, 1.6, 1.6), CFrame = CFrame.new(frontX + 0.8, floorTop + 8.6, cz + side * 5.4), Color = blueGlow, Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	end
	mk(m, "LobbyDoorHeader", Vector3.new(1.0, 3.4, 8.0), CFrame.new(frontX - 0.5, floorTop + 10.3, cz), navyC, Enum.Material.Metal)
	addSlidingDoubleDoor(m, Vector3.new(frontX - 0.5, floorTop, cz), 90, 8.0, 8.6, "West Police Precinct")
	local sign = mk(m, "PrecinctSign", Vector3.new(0.8, 3.6, 26), CFrame.new(frontX + 0.5, floorTop + 15.8, cz), navyC, Enum.Material.Metal)
	PartUtil.AddSign(sign, "METRO POLICE PRECINCT", Enum.NormalId.Right, navyC, Color3.fromRGB(236, 242, 255), 0.08, 8)

	-- Furnished Precinct Lobby: reception desk, waiting benches, wanted board & holding cell bars
	local lamp = mk(m, "LobbyLight", Vector3.new(4.0, 0.25, 6.0), CFrame.new(-460, floorTop + 11.8, cz), Color3.fromRGB(236, 246, 255), Enum.Material.Neon, true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = Color3.fromRGB(230, 242, 255), 34, 1.55, false, lamp
	mk(m, "ReceptionDesk", Vector3.new(3.0, 3.4, 12.0), CFrame.new(-463.5, floorTop + 1.7, cz), navyC, Enum.Material.Wood)
	mk(m, "ReceptionTop", Vector3.new(3.4, 0.28, 12.4), CFrame.new(-463.5, floorTop + 3.54, cz), Color3.fromRGB(232, 230, 224), Enum.Material.Marble)
	local deskSign = mk(m, "DeskBadge", Vector3.new(0.3, 2.0, 8.0), CFrame.new(-469.7, floorTop + 6.8, cz), navyC, Enum.Material.Metal)
	PartUtil.AddSign(deskSign, "METRO PD — BOOKING", Enum.NormalId.Right, navyC, Color3.fromRGB(246, 214, 92), 0.1, 6)
	for _, side in { -1, 1 } do
		mk(m, "WaitBench", Vector3.new(2.2, 1.5, 6.8), CFrame.new(-455.5, floorTop + 0.75, cz + side * 9.5), Color3.fromRGB(98, 72, 52), Enum.Material.Wood)
	end
	-- Holding cell bars on north-west lobby corner
	for i = 0, 5 do
		mk(m, "CellBar", Vector3.new(0.22, 9.5, 0.22), CFrame.new(-468.5 + i * 1.1, floorTop + 4.75, -80.2), Color3.fromRGB(92, 98, 108), Enum.Material.Metal)
	end
	m.Parent = parent
end

local function buildEastDocksStuntYard(parent: Folder)
	-- East Docks Stunt Yard at (X=468, Z=80), facing West toward X=420
	local m = Instance.new("Model")
	m.Name = "EastDocksStuntYard"
	local x0, x1, z0, z1 = 437, 514, 44, 116
	makeSlab(m, "DocksPavedYard", x0, x1, z0, z1, ROAD_Y, Color3.fromRGB(58, 60, 64), Enum.Material.Asphalt)

	-- Yard hazard boundary stripe & perimeter chain-link fences on N, E, S edges (wide open entrance on West X=437)
	mk(m, "EntryStripe", Vector3.new(1.0, 0.2, 68), CFrame.new(x0 + 1.5, MARK_Y, 80), YELLOW_C, Enum.Material.Concrete, true)
	mk(m, "DockFenceN", Vector3.new(x1 - x0, 8.0, 0.3), CFrame.new((x0 + x1) * 0.5, ROAD_Y + 4.0, z0 + 0.5), Color3.fromRGB(110, 116, 124), Enum.Material.DiamondPlate)
	mk(m, "DockFenceS", Vector3.new(x1 - x0, 8.0, 0.3), CFrame.new((x0 + x1) * 0.5, ROAD_Y + 4.0, z1 - 0.5), Color3.fromRGB(110, 116, 124), Enum.Material.DiamondPlate)
	mk(m, "DockFenceE", Vector3.new(0.3, 8.0, z1 - z0), CFrame.new(x1 - 0.5, ROAD_Y + 4.0, (z0 + z1) * 0.5), Color3.fromRGB(110, 116, 124), Enum.Material.DiamondPlate)

	-- Overhead Docks Entrance Gantry Sign
	for _, gz in { 52, 108 } do
		mk(m, "GantryPost", Vector3.new(1.4, 15.0, 1.4), CFrame.new(x0 + 3.0, ROAD_Y + 7.5, gz), STEEL_C, Enum.Material.Metal)
	end
	local gantrySign = mk(m, "DocksSign", Vector3.new(0.9, 3.8, 36), CFrame.new(x0 + 3.0, ROAD_Y + 14.2, 80), Color3.fromRGB(28, 40, 56), Enum.Material.Metal)
	PartUtil.AddSign(gantrySign, "EAST DOCKS STUNT YARD", Enum.NormalId.Left, Color3.fromRGB(24, 38, 56), Color3.fromRGB(255, 206, 68), 0.08, 8)
	PartUtil.AddSign(gantrySign, "EAST DOCKS STUNT YARD", Enum.NormalId.Right, Color3.fromRGB(24, 38, 56), Color3.fromRGB(255, 206, 68), 0.08, 8)

	-- Colorful stacked shipping containers (ground level + 2nd tier stacks) framing the stunt arena
	local containers = {
		{ pos = Vector3.new(500, ROAD_Y + 4.5, 58), sz = Vector3.new(10, 9, 22), col = Color3.fromRGB(168, 52, 44) },
		{ pos = Vector3.new(500, ROAD_Y + 13.5, 58), sz = Vector3.new(10, 9, 22), col = Color3.fromRGB(44, 102, 156) },
		{ pos = Vector3.new(500, ROAD_Y + 4.5, 96), sz = Vector3.new(10, 9, 24), col = Color3.fromRGB(196, 148, 38) },
		{ pos = Vector3.new(500, ROAD_Y + 13.5, 96), sz = Vector3.new(10, 9, 24), col = Color3.fromRGB(52, 118, 74) },
		{ pos = Vector3.new(470, ROAD_Y + 4.5, 52), sz = Vector3.new(24, 9, 10), col = Color3.fromRGB(46, 98, 148) },
		{ pos = Vector3.new(470, ROAD_Y + 4.5, 108), sz = Vector3.new(24, 9, 10), col = Color3.fromRGB(178, 72, 42) },
		{ pos = Vector3.new(472, ROAD_Y + 13.5, 108), sz = Vector3.new(20, 9, 10), col = Color3.fromRGB(198, 154, 44) },
	}
	for i, c in containers do
		mk(m, "ShippingContainer_" .. i, c.sz, CFrame.new(c.pos), c.col, Enum.Material.CorrodedMetal)
	end

	-- 2 Big Stunt Jump Ramps inside the yard
	buildStuntRamp(m, "DockStuntRamp_ExpresswayLaunch", Vector3.new(462, ROAD_Y, 80), -90, 12.0, 5.8, 22.0, 35, "+$35 DOCK STUNT!")
	buildStuntRamp(m, "DockStuntRamp_ContainerFly", Vector3.new(484, ROAD_Y, 78), 180, 11.0, 5.4, 20.0, 35, "+$35 CONTAINER JUMP!")
	addStreetlight(m, "DockFloodN", Vector3.new(446, ROAD_Y, 50), Vector3.new(1, 0, 1))
	addStreetlight(m, "DockFloodS", Vector3.new(446, ROAD_Y, 110), Vector3.new(1, 0, -1))
	m.Parent = parent
end

function OuterCityExpansionBuilder.Build(root: Folder): Folder
	local existing = root:FindFirstChild("OuterCityExpansion")
	if existing then existing:Destroy() end
	local exp = Instance.new("Folder")
	exp.Name = "OuterCityExpansion"
	exp.Parent = root

	buildBoulevardsAndConnectors(exp)
	local landmarks = Instance.new("Folder")
	landmarks.Name = "OuterLandmarks"
	landmarks.Parent = exp
	buildPayNSpray(landmarks)
	buildSkylineSafehouse(landmarks)
	buildUptown247Mart(landmarks)
	buildWestPolicePrecinct(landmarks)
	buildEastDocksStuntYard(landmarks)

	ElevatedExpresswayBuilder.Build(root)
	DowntownTowersBuilder.Build(root)
	return exp
end

return OuterCityExpansionBuilder
