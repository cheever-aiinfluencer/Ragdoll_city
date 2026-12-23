--!strict
-- Builds realistic concrete curbs, storm drains, cast-iron manholes, dark-steel traffic signals, olive street trees, benches, and skyline.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local CitySkylineBuilder = require(script.Parent:WaitForChild("CitySkylineBuilder"))
local StuntRampsAndTrees = require(script.Parent:WaitForChild("StuntRampsAndTrees"))

local CityDecorBuilder = {}

local function buildCurbsAndDrains(parent: Folder)
	local y = WorldAnchors.Y.SidewalkTop -- 0.6; curb top = 0.82 (+0.22 above SidewalkTop, zero Z-fighting)
	local curbC = Color3.fromRGB(122, 122, 118)
	-- North curb segments across X[-140,140] (cuts at crosswalks X[-100,-92], X[-28,-20], X[20,28], X[92,100] and Lab Bay Door X[-12,12])
	local northSpans = { { -140, -100 }, { -92, -28 }, { -20, -12 }, { 12, 20 }, { 28, 92 }, { 100, 140 } }
	for i, span in northSpans do
		local len = span[2] - span[1]
		local cx = (span[1] + span[2]) * 0.5
		PartUtil.MakePart({ Name = "NorthCurb_" .. i, Size = Vector3.new(len, 0.22, 0.7), CFrame = CFrame.new(cx, y + 0.11, -17.35), Color = curbC, Material = Enum.Material.Concrete, Parent = parent })
	end
	-- South curb segments strictly clear of South Avenue T-intersection X[-14, 14] and crosswalks
	local southSpans = { { -140, -100 }, { -92, -28 }, { -20, -14 }, { 14, 20 }, { 28, 92 }, { 100, 140 } }
	for i, span in southSpans do
		local len = span[2] - span[1]
		local cx = (span[1] + span[2]) * 0.5
		PartUtil.MakePart({ Name = "SouthCurb_" .. i, Size = Vector3.new(len, 0.22, 0.7), CFrame = CFrame.new(cx, y + 0.11, 17.35), Color = curbC, Material = Enum.Material.Concrete, Parent = parent })
	end

	-- Cast-iron slotted storm drain grates along curb gutters (top = 0.4, +0.20 above RoadTop, zero overlapping faces)
	local roadMarkY = WorldAnchors.Y.RoadTop + 0.1
	local ironC = Color3.fromRGB(36, 40, 46)
	for _, gx in { -116, -58, 58, 116 } do
		for _, gz in { -16.2, 16.2 } do
			for _, dz in { -0.52, 0.52 } do
				PartUtil.MakePart({ Name = "StormDrainRim", Size = Vector3.new(3.6, 0.2, 0.22), CFrame = CFrame.new(gx, roadMarkY, gz + dz), Color = ironC, Material = Enum.Material.Metal, CanCollide = false, CastShadow = false, Parent = parent })
			end
			for bx = -1.5, 1.5, 0.6 do
				PartUtil.MakePart({ Name = "StormDrainBar", Size = Vector3.new(0.24, 0.2, 0.82), CFrame = CFrame.new(gx + bx, roadMarkY, gz), Color = ironC, Material = Enum.Material.DiamondPlate, CanCollide = false, CastShadow = false, Parent = parent })
			end
		end
	end

	-- Cast-iron utility manholes embedded in asphalt lanes (top = 0.4, +0.20 above RoadTop, CanCollide = false)
	local manholes = {
		Vector3.new(-118, roadMarkY, 4.2),
		Vector3.new(-58, roadMarkY, -4.2),
		Vector3.new(0, roadMarkY, 4.2),
		Vector3.new(58, roadMarkY, -4.2),
		Vector3.new(118, roadMarkY, 4.2),
	}
	for i, pos in manholes do
		PartUtil.MakePart({
			Name = "Manhole_" .. i,
			Size = Vector3.new(0.2, 3.2, 3.2),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(46, 49, 54),
			Material = Enum.Material.DiamondPlate,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function buildTrafficLights(parent: Folder)
	local y = WorldAnchors.Y.SidewalkTop
	local poleC, boxC = Color3.fromRGB(38, 42, 48), Color3.fromRGB(26, 29, 34)
	local specs = {
		{ x = -104, z = -18.5, dirZ = 1, active = "Green" },
		{ x = -18, z = 18.5, dirZ = -1, active = "Green" },
		{ x = 18, z = -18.5, dirZ = 1, active = "Yellow" },
		{ x = 104, z = 18.5, dirZ = -1, active = "Red" },
	}
	for i, s in specs do
		local m = Instance.new("Model")
		m.Name = "TrafficLight_" .. i
		PartUtil.MakePart({ Name = "Base", Size = Vector3.new(1.6, 0.6, 1.6), CFrame = CFrame.new(s.x, y + 0.3, s.z), Color = poleC, Material = Enum.Material.Metal, Parent = m })
		PartUtil.MakePart({ Name = "Pole", Size = Vector3.new(0.7, 16.2, 0.7), CFrame = CFrame.new(s.x, y + 8.4, s.z), Color = poleC, Material = Enum.Material.Metal, Parent = m })
		-- Cantilevered mast arm overhanging the road at Y = 16.4 (clears all vehicles/SWAT vans)
		PartUtil.MakePart({ Name = "MastArm", Size = Vector3.new(0.5, 0.5, 10.5), CFrame = CFrame.new(s.x, y + 15.8, s.z + s.dirZ * 5.25), Color = poleC, Material = Enum.Material.Metal, Parent = m })
		local hz = s.z + s.dirZ * 9.2
		PartUtil.MakePart({ Name = "SignalHousing", Size = Vector3.new(1.5, 3.6, 1.3), CFrame = CFrame.new(s.x, y + 14.3, hz), Color = boxC, Material = Enum.Material.Metal, Parent = m })
		local lenses = {
			{ dy = 1.0, on = s.active == "Red", col = Color3.fromRGB(224, 54, 48), dim = Color3.fromRGB(58, 22, 22) },
			{ dy = 0.0, on = s.active == "Yellow", col = Color3.fromRGB(228, 178, 48), dim = Color3.fromRGB(64, 54, 22) },
			{ dy = -1.0, on = s.active == "Green", col = Color3.fromRGB(56, 198, 96), dim = Color3.fromRGB(22, 56, 32) },
		}
		for _, lens in lenses do
			local c = if lens.on then lens.col else lens.dim
			local mat = if lens.on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			for _, sideX in { -0.78, 0.78 } do
				PartUtil.MakePart({ Name = "Lens", Size = Vector3.new(0.18, 0.68, 0.68), CFrame = CFrame.new(s.x + sideX, y + 14.3 + lens.dy, hz), Color = c, Material = mat, CanCollide = false, Parent = m })
				-- Dark steel sun visor hood over each lens
				PartUtil.MakePart({ Name = "Visor", Size = Vector3.new(0.45, 0.14, 0.8), CFrame = CFrame.new(s.x + sideX * 1.12, y + 14.7 + lens.dy, hz), Color = boxC, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
			end
		end
		m.Parent = parent
	end
end

local function buildBenches(parent: Folder)
	local y = WorldAnchors.Y.SidewalkTop
	local woodC, ironC = Color3.fromRGB(104, 76, 52), Color3.fromRGB(36, 40, 46)
	-- Placed along sidewalk outer edges clear of storefront doors, bins, crates, and patrol corridor
	local specs = {
		{ x = -100, z = 27.2, facing = -1 },
		{ x = -64, z = 27.2, facing = -1 },
		{ x = -28, z = 27.2, facing = -1 },
		{ x = 28, z = 27.2, facing = -1 },
		{ x = 64, z = 27.2, facing = -1 },
		{ x = 100, z = 27.2, facing = -1 },
		{ x = -98, z = -27.2, facing = 1 },
		{ x = 98, z = -27.2, facing = 1 },
	}
	for i, s in specs do
		local m = Instance.new("Model")
		m.Name = "ParkBench_" .. i
		for _, dx in { -2.2, 2.2 } do
			PartUtil.MakePart({ Name = "BenchLeg", Size = Vector3.new(0.35, 1.5, 1.8), CFrame = CFrame.new(s.x + dx, y + 0.75, s.z), Color = ironC, Material = Enum.Material.Metal, Parent = m })
		end
		PartUtil.MakePart({ Name = "Seat", Size = Vector3.new(5.4, 0.3, 1.7), CFrame = CFrame.new(s.x, y + 1.55, s.z), Color = woodC, Material = Enum.Material.WoodPlanks, Parent = m })
		PartUtil.MakePart({ Name = "Backrest", Size = Vector3.new(5.4, 1.4, 0.28), CFrame = CFrame.new(s.x, y + 2.45, s.z - s.facing * 0.75) * CFrame.Angles(math.rad(-s.facing * 12), 0, 0), Color = woodC, Material = Enum.Material.WoodPlanks, Parent = m })
		m.Parent = parent
	end
end

local RAMP_W, RAMP_H, RAMP_L = 8.0, 4.2, 18.0
local RAMP_THETA = math.atan2(RAMP_H, RAMP_L)
local RAMP_HYP = math.sqrt(RAMP_L * RAMP_L + RAMP_H * RAMP_H)
local RAMP_DEBOUNCE, RAMP_MIN_SPEED = 0.8, 38

local function buildSingleRamp(parent: Folder, name: string, pos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	local baseCF = CFrame.new(pos.X, WorldAnchors.Y.RoadTop, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local launchDir = baseCF:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local normalL = Vector3.new(0, math.cos(RAMP_THETA), -math.sin(RAMP_THETA))
	local function slopeCF(x: number, z: number, nOff: number): CFrame
		return baseCF * CFrame.new(Vector3.new(x, RAMP_H * (z + RAMP_L * 0.5) / RAMP_L, z) + normalL * nOff) * CFrame.Angles(-RAMP_THETA, 0, 0)
	end
	local steelC, gunC, yellowC = Color3.fromRGB(30, 34, 40), Color3.fromRGB(44, 48, 56), Color3.fromRGB(246, 196, 36)
	local deck = Instance.new("WedgePart")
	deck.Name, deck.Size = "RampDeck", Vector3.new(RAMP_W, RAMP_H, RAMP_L)
	deck.CFrame, deck.Color, deck.Material = baseCF * CFrame.new(0, RAMP_H * 0.5, 0), gunC, Enum.Material.DiamondPlate
	deck.Anchored, deck.CanCollide, deck.TopSurface, deck.BottomSurface, deck.Parent = true, true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, m

	-- Interleaved glowing yellow & black chevron stripes (+0.19 stud clearance above deck, zero Z-fighting)
	for i = 0, 6 do
		local z, lit = -6.0 + i * 2.0, (i % 2 == 0)
		local col = if lit then yellowC else Color3.fromRGB(22, 24, 28)
		local mat = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		for _, side in { -1, 1 } do
			PartUtil.MakePart({ Name = if lit then "ChevronYellow" else "ChevronBlack", Size = Vector3.new(3.3, 0.22, 0.68), CFrame = slopeCF(side * 1.65, z, 0.08) * CFrame.Angles(0, math.rad(side * 24), 0), Color = col, Material = mat, CanCollide = false, CastShadow = false, Parent = m })
		end
	end
	-- Steel guard rails + glowing amber neon side-rail strips + bolted road gussets
	for _, side in { -1, 1 } do
		local sx = side * (RAMP_W * 0.5 + 0.22)
		PartUtil.MakePart({ Name = "SideRailSteel", Size = Vector3.new(0.44, 0.56, RAMP_HYP), CFrame = slopeCF(sx, 0, 0.24), Color = steelC, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		PartUtil.MakePart({ Name = "SideRailAmber", Size = Vector3.new(0.28, 0.20, RAMP_HYP - 0.4), CFrame = slopeCF(sx, 0, 0.63), Color = Color3.fromRGB(255, 168, 28), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
		PartUtil.MakePart({ Name = "BaseGusset", Size = Vector3.new(0.75, 0.22, 2.4), CFrame = baseCF * CFrame.new(sx, 0.11, -RAMP_L * 0.5 + 1.4), Color = steelC, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	-- Rear steel support struts, horizontal cross-beam & high-vis top lip trim
	local backZ = RAMP_L * 0.5 + 0.36
	for _, sx in { -RAMP_W * 0.5 + 0.7, 0, RAMP_W * 0.5 - 0.7 } do
		PartUtil.MakePart({ Name = "SupportStrut", Size = Vector3.new(0.7, RAMP_H, 0.7), CFrame = baseCF * CFrame.new(sx, RAMP_H * 0.5, backZ), Color = steelC, Material = Enum.Material.Metal, Parent = m })
	end
	PartUtil.MakePart({ Name = "RearCrossBeam", Size = Vector3.new(RAMP_W, 0.5, 0.45), CFrame = baseCF * CFrame.new(0, RAMP_H * 0.5, backZ), Color = steelC, Material = Enum.Material.Metal, Parent = m })
	PartUtil.MakePart({ Name = "RearLipTrim", Size = Vector3.new(RAMP_W + 0.88, 0.26, 0.42), CFrame = baseCF * CFrame.new(0, RAMP_H + 0.08, RAMP_L * 0.5 - 0.18), Color = yellowC, Material = Enum.Material.Metal, CanCollide = false, Parent = m })

	-- Top-lip impulse assist trigger strip (per-model 0.8s debounce, speed >= 38)
	local trigger = PartUtil.MakePart({ Name = "LaunchTrigger", Size = Vector3.new(RAMP_W - 0.6, 2.6, 3.4), CFrame = baseCF * CFrame.new(0, RAMP_H + 1.1, RAMP_L * 0.5 - 1.2), Color = yellowC, CanCollide = false, CastShadow = false, Transparency = 1, Parent = m })
	trigger.CanQuery = false
	local lastLaunch: { [Model]: number } = {}
	trigger.Touched:Connect(function(hit: BasePart)
		if hit.Anchored then return end
		local veh, root, driver = StuntRampsAndTrees.ResolveVehicle(hit)
		if not veh or not root then return end
		local now = os.clock()
		if lastLaunch[veh] and now - lastLaunch[veh] < RAMP_DEBOUNCE then return end
		local vel = root.AssemblyLinearVelocity
		local speed = vel.Magnitude
		if speed < RAMP_MIN_SPEED or vel:Dot(launchDir) < 18 then return end
		if lastLaunch[veh] == nil then
			veh.Destroying:Once(function() lastLaunch[veh] = nil end)
		end
		lastLaunch[veh] = now
		veh:SetAttribute("RampLaunch", workspace:GetServerTimeNow())
		local mass = math.max(root.AssemblyMass, 12)
		root:ApplyImpulse((launchDir * math.clamp(speed * 0.45, 22, 42) + Vector3.new(0, math.clamp(speed * 0.64, 28, 44), 0)) * mass)
		local approachPos = Vector3.new(pos.X, WorldAnchors.Y.RoadTop + 2.2, pos.Z) - launchDir * (RAMP_L * 0.5 + 24)
		StuntRampsAndTrees.AwardDriverCash(driver, trigger.Position + Vector3.new(0, 3, 0), 25, "+$25 STUNT JUMP!", false, CFrame.lookAt(approachPos, approachPos + launchDir))
	end)
	m.PrimaryPart = deck
	m:SetAttribute("StuntRamp", true); m:SetAttribute("RampName", name)
	m.Parent = parent
end

local function buildStuntRamps(parent: Folder)
	local y = WorldAnchors.Y.RoadTop
	for _, s in {
		{ name = "StuntRamp_MainEast", pos = Vector3.new(72, y, -12.4), yaw = -90 },
		{ name = "StuntRamp_MainWest", pos = Vector3.new(-68, y, 12.4), yaw = 90 },
		{ name = "StuntRamp_HighwayApproach", pos = Vector3.new(129, y, 8.2), yaw = 90 },
		{ name = "StuntRamp_SuburbanAve", pos = Vector3.new(-6.2, y, 96), yaw = 0 },
	} do
		buildSingleRamp(parent, s.name, s.pos, s.yaw)
	end
end

function CityDecorBuilder.ResetTrees()
	StuntRampsAndTrees.ResetTrees()
end

function CityDecorBuilder.Build(root: Folder): Folder
	local decor = Instance.new("Folder")
	decor.Name = "StreetDecor"
	decor.Parent = root
	buildCurbsAndDrains(decor)
	buildTrafficLights(decor)
	buildStuntRamps(decor)
	StuntRampsAndTrees.BuildTrees(decor)
	buildBenches(decor)
	CitySkylineBuilder.BuildSkyline(decor)
	return decor
end

return CityDecorBuilder
