--!strict
-- Slice 5: East District — Grounded GTA Highway Overpass with stunt jump gap, pileup wrecks, and industrial fuel barrels.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WorldPartUtil"))
local Decor = require(script.Parent:WaitForChild("DistrictDecorUtil"))

export type DistrictHandle = { Root: Folder, TriggerAction: (player: Player?) -> number }
local HighwayOverpassBuilder = {}
local CHAOS_SCORE, P = 28, Decor.Palette

local function makeRampWithGuardrails(parent: Instance, name: string, x0: number, y0: number, x1: number, y1: number, widthZ: number)
	local dx, dy = x1 - x0, y1 - y0
	local len, theta, thickness = math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx), 1.6
	local mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
	PartUtil.MakePart({ Name = name, Size = Vector3.new(len, thickness, widthZ), CFrame = CFrame.new(mx + math.sin(theta) * thickness * 0.5, my - math.cos(theta) * thickness * 0.5, 0) * CFrame.Angles(0, 0, theta), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Parent = parent })
	for _, side in { -1, 1 } do
		PartUtil.MakePart({ Name = name .. "_Guardrail", Size = Vector3.new(len, 0.9, 0.4), CFrame = CFrame.new(mx - math.sin(theta) * 1.4, my + math.cos(theta) * 1.4, side * (widthZ * 0.5 - 0.35)) * CFrame.Angles(0, 0, theta), Color = P.Galvanized, Material = Enum.Material.Metal, Parent = parent })
	end
end

local function makeLaunchWedge(parent: Instance, name: string, pos: Vector3, yawDeg: number)
	local w = Instance.new("WedgePart")
	w.Name, w.Size, w.CFrame = name, Vector3.new(18, 3.2, 6), CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	w.Color, w.Material, w.Anchored, w.CanCollide, w.TopSurface, w.BottomSurface, w.Parent = P.Gunmetal, Enum.Material.DiamondPlate, true, true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, parent
	PartUtil.MakePart({ Name = name .. "_Lip", Size = Vector3.new(0.45, 0.35, 18.2), CFrame = CFrame.new(pos + Vector3.new(if yawDeg > 0 then 2.8 else -2.8, 1.5, 0)), Color = P.IndustrialYellow, Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
end

local function spawnWreck(parent: Folder, name: string, cf: CFrame, bodyColor: Color3)
	local m = Instance.new("Model")
	m.Name = name
	local chassis = PartUtil.MakePart({ Name = "Chassis", Size = Vector3.new(11.6, 1.9, 5.4), CFrame = cf * CFrame.new(0, 1.45, 0), Color = bodyColor, Material = Enum.Material.Metal, Anchored = false, Parent = m })
	PartUtil.WeldTo(PartUtil.MakePart({ Name = "Cabin", Size = Vector3.new(5.4, 1.9, 4.7), CFrame = cf * CFrame.new(-0.7, 3.3, 0), Color = Color3.fromRGB(48, 58, 68), Material = Enum.Material.Glass, Transparency = 0.2, Anchored = false, Parent = m }), chassis)
	PartUtil.WeldTo(PartUtil.MakePart({ Name = "RoofCap", Size = Vector3.new(5.2, 0.3, 4.7), CFrame = cf * CFrame.new(-0.7, 4.35, 0), Color = bodyColor, Material = Enum.Material.Metal, Anchored = false, Parent = m }), chassis)
	PartUtil.WeldTo(PartUtil.MakePart({ Name = "Hood", Size = Vector3.new(3.5, 0.35, 5.0), CFrame = cf * CFrame.new(3.6, 2.55, 0) * CFrame.Angles(0, 0, math.rad(9)), Color = bodyColor, Material = Enum.Material.Metal, Anchored = false, Parent = m }), chassis)
	for _, bx in { -5.85, 5.85 } do
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "Bumper", Size = Vector3.new(0.5, 0.85, 5.5), CFrame = cf * CFrame.new(bx, 1.0, 0), Color = P.Gunmetal, Material = Enum.Material.Metal, Anchored = false, Parent = m }), chassis)
	end
	for _, ox in { -3.6, 3.6 } do
		for _, oz in { -2.75, 2.75 } do
			PartUtil.WeldTo(PartUtil.MakePart({ Name = "Wheel", Size = Vector3.new(0.95, 2.2, 2.2), CFrame = cf * CFrame.new(ox, 1.1, oz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(30, 32, 36), Material = Enum.Material.Rubber, Shape = Enum.PartType.Cylinder, Anchored = false, Parent = m }), chassis)
		end
	end
	m.PrimaryPart = chassis; m:SetAttribute("IsPileupWreck", true)
	PartUtil.TagProp(m, "HighwayOverpass", "PileupWreck")
	m.Parent = parent
end

local function spawnBarrel(parent: Folder, idx: number, pos: Vector3, isYellow: boolean, onPrompt: (Player) -> ()): Part
	local cf = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	local barrel = PartUtil.MakePart({ Name = "FuelBarrel_" .. idx, Size = Vector3.new(4.2, 2.7, 2.7), CFrame = cf, Color = if isYellow then P.IndustrialYellow else Color3.fromRGB(168, 44, 38), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Anchored = false, Parent = parent })
	PartUtil.WeldTo(PartUtil.MakePart({ Name = "HazardBand", Size = Vector3.new(0.65, 2.8, 2.8), CFrame = cf, Color = if isYellow then P.Gunmetal else P.IndustrialYellow, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Anchored = false, CanCollide = false, Parent = barrel }), barrel)
	for _, dy in { -1.95, 1.95 } do
		PartUtil.WeldTo(PartUtil.MakePart({ Name = "SteelRim", Size = Vector3.new(0.32, 2.86, 2.86), CFrame = CFrame.new(pos + Vector3.new(0, dy, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = P.Gunmetal, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Anchored = false, CanCollide = false, Parent = barrel }), barrel)
	end
	barrel:SetAttribute("IsDistrictBarrel", true); barrel:SetAttribute("Destructible", true); barrel:SetAttribute("Grabbable", true); barrel:SetAttribute("PropZone", "HighwayOverpass")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.HoldDuration, prompt.Parent = "DETONATE PILEUP", "Explosive Fuel Barrel", 14, 0, barrel
	prompt.Triggered:Connect(onPrompt)
	return barrel
end

local function buildGroundAndPerimeter(root: Folder)
	local roadY, swY = WorldAnchors.Y.RoadTop, WorldAnchors.Y.SidewalkTop
	-- Seamless asphalt connector road X[140,274] at top=0.2 + concrete sidewalks top=0.6 + utility lots top=0.4 (meets ParkNE/SE flush)
	Decor.MakeGroundedSlab(root, "GroundHighwayRoad", 140, 274, -17, 17, roadY, P.Asphalt, Enum.Material.Asphalt)
	Decor.MakeGroundedSlab(root, "NorthSidewalk", 140, 274, -29, -17, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "SouthSidewalk", 140, 274, 17, 29, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "NorthUtilityLot", 140, 274, -58, -29, 0.4, P.GravelLot, Enum.Material.Slate)
	Decor.MakeGroundedSlab(root, "SouthUtilityLot", 140, 274, 29, 56, 0.4, P.GravelLot, Enum.Material.Slate)
	Decor.MakeGroundedSlab(root, "OverpassEastGrass", 274, 306, -58, 56, 0.4, P.RealisticGrass, Enum.Material.Grass)
	for _, z in { -17.35, 17.35 } do
		PartUtil.MakePart({ Name = "RoadCurb", Size = Vector3.new(128, 0.22, 0.7), CFrame = CFrame.new(210, swY + 0.11, z), Color = P.CurbConcrete, Material = Enum.Material.Concrete, Parent = root })
	end
	Decor.AddRoadMarkings(root, "X", 140, 274, 0, 17, roadY, { 143 })

	-- Perimeter chain-link fencing, underpass jersey barriers, cobra-head streetlights & roadside trees
	for i, seg in { { Vector3.new(142, 0, -56), Vector3.new(273, 0, -56) }, { Vector3.new(142, 0, 55), Vector3.new(273, 0, 55) }, { Vector3.new(273, 0, -56), Vector3.new(273, 0, -29) }, { Vector3.new(273, 0, 29), Vector3.new(273, 0, 55) } } do
		Decor.BuildChainLinkFence(root, "OverpassFence_" .. i, seg[1], seg[2], 0.4, 7.5)
	end
	for _, bx in { 186, 202, 232, 248 } do
		Decor.BuildJerseyBarrier(root, "UnderpassBarrierN", CFrame.new(bx, swY, -18.5), 11, true, nil)
		Decor.BuildJerseyBarrier(root, "UnderpassBarrierS", CFrame.new(bx, swY, 18.5), 11, true, nil)
	end
	for _, lx in { 152, 190, 238, 268 } do
		Decor.BuildStreetlight(root, "HighwayLampN_" .. lx, Vector3.new(lx, swY, -21), Vector3.new(0, 0, 1), 16, true)
		Decor.BuildStreetlight(root, "HighwayLampS_" .. lx, Vector3.new(lx, swY, 21), Vector3.new(0, 0, -1), 16, true)
	end
	for i, pt in { Vector3.new(158, 0.4, -44), Vector3.new(196, 0.4, -48), Vector3.new(242, 0.4, -45), Vector3.new(162, 0.4, 44), Vector3.new(208, 0.4, 47), Vector3.new(252, 0.4, 44) } do
		Decor.BuildTree(root, "FreewayTree_" .. i, pt, 1.05); Decor.BuildBush(root, "FreewayBush_" .. i, pt + Vector3.new(5.5, 0, if pt.Z < 0 then 3 else -3), 1.1)
	end
end

local function buildElevatedDeck(root: Folder)
	local roadY, deckY = WorldAnchors.Y.RoadTop, WorldAnchors.Districts.HighwayOverpass.DeckY
	-- Box-girder concrete deck spans X[176,210] & X[222,256] with stunt jump gap X[210,222]
	for i, span in { { 193, 34 }, { 239, 34 } } do
		local sx, len = span[1], span[2]
		PartUtil.MakePart({ Name = "DeckGirder_" .. i, Size = Vector3.new(len, 1.6, 25.2), CFrame = CFrame.new(sx, deckY - 1.2, 0), Color = P.DarkConcrete, Material = Enum.Material.Concrete, Parent = root })
		PartUtil.MakePart({ Name = "DeckSurface_" .. i, Size = Vector3.new(len, 0.4, 26), CFrame = CFrame.new(sx, deckY - 0.2, 0), Color = P.Asphalt, Material = Enum.Material.Asphalt, Parent = root })
		for _, gz in { -12.1, 12.1 } do
			Decor.BuildJerseyBarrier(root, "DeckBarrier_" .. i, CFrame.new(sx, deckY, gz), len, true, nil)
		end
	end
	for _, x in { 182, 194, 234, 248 } do
		PartUtil.MakePart({ Name = "DeckDash", Size = Vector3.new(6.5, 0.2, 0.5), CFrame = CFrame.new(x, deckY + 0.1, 0), Color = P.RoadYellow, CanCollide = false, Parent = root })
	end
	for _, sx in { 201, 229 } do
		for _, sz in { -2.4, 2.4 } do
			PartUtil.MakePart({ Name = "SkidMark", Size = Vector3.new(11, 0.2, 0.9), CFrame = CFrame.new(sx, deckY + 0.1, sz), Color = P.SkidMark, Material = Enum.Material.SmoothPlastic, Transparency = 0.25, CanCollide = false, Parent = root })
		end
	end
	for _, px in { 178, 206, 226, 254 } do
		PartUtil.MakePart({ Name = "CapBeam", Size = Vector3.new(3.6, 2.0, 25.4), CFrame = CFrame.new(px, deckY - 3.0, 0), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Parent = root })
		for _, pz in { -10.8, 10.8 } do
			Decor.MakeGroundedSlab(root, "PierFooting", px - 2.3, px + 2.3, pz - 2.3, pz + 2.3, 1.4, P.DarkConcrete, Enum.Material.Concrete)
			PartUtil.MakePart({ Name = "SupportPier", Size = Vector3.new(3.2, deckY - 5.4, 3.2), CFrame = CFrame.new(px, 1.4 + (deckY - 5.4) * 0.5, pz), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Parent = root })
			PartUtil.MakePart({ Name = "PierChamfer", Size = Vector3.new(3.8, 1.8, 3.8), CFrame = CFrame.new(px, deckY - 4.6, pz), Color = P.DarkConcrete, Material = Enum.Material.Concrete, Parent = root })
		end
	end
	Decor.MakeGroundedSlab(root, "WestAbutmentHigh", 166, 176, -10.4, 10.4, 7.6, P.DarkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "WestAbutmentLow", 154, 166, -10.4, 10.4, 2.8, P.DarkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "EastAbutment", 256, 262, -10.4, 10.4, 5.8, P.DarkConcrete, Enum.Material.Concrete)
	makeRampWithGuardrails(root, "WestOnRamp", 144, roadY, 176, deckY, 22)
	makeRampWithGuardrails(root, "EastExitRamp", 256, deckY, 270, roadY, 22)
	makeLaunchWedge(root, "WestLaunchWedge", Vector3.new(207, deckY + 1.6, 0), 90)
	makeLaunchWedge(root, "EastLaunchWedge", Vector3.new(225, deckY + 1.6, 0), -90)

	for _, pz in { -14.2, 14.2 } do
		Decor.MakeGroundedSlab(root, "GantryFoot", 182.8, 185.2, pz - 1.2, pz + 1.2, 1.0, P.DarkConcrete, Enum.Material.Concrete)
		PartUtil.MakePart({ Name = "GantryPillar", Size = Vector3.new(1.3, deckY + 12.6, 1.3), CFrame = CFrame.new(184, (deckY + 12.6) * 0.5 + 1.0, pz), Color = P.Galvanized, Material = Enum.Material.Metal, Parent = root })
	end
	for _, py in { deckY + 11.4, deckY + 13.2 } do
		PartUtil.MakePart({ Name = "GantryTrussBar", Size = Vector3.new(0.9, 0.7, 29.6), CFrame = CFrame.new(184, py, 0), Color = P.Galvanized, Material = Enum.Material.Metal, Parent = root })
	end
	local signBoard = PartUtil.MakePart({ Name = "FreewaySign", Size = Vector3.new(0.7, 4.8, 22), CFrame = CFrame.new(184, deckY + 10.6, 0), Color = Color3.fromRGB(22, 92, 56), Material = Enum.Material.Metal, Parent = root })
	PartUtil.AddSign(signBoard, "I-95 RAGDOLL EXPY — PILEUP ZONE", Enum.NormalId.Left, Color3.fromRGB(22, 92, 56), Color3.fromRGB(242, 244, 240), 0)
	PartUtil.AddSign(signBoard, "I-95 RAGDOLL EXPY — PILEUP ZONE", Enum.NormalId.Right, Color3.fromRGB(22, 92, 56), Color3.fromRGB(242, 244, 240), 0)
	Decor.BuildStreetlight(root, "DeckLampW", Vector3.new(196, deckY, -11.4), Vector3.new(0, 0, 1), 13, true)
	Decor.BuildStreetlight(root, "DeckLampE", Vector3.new(242, deckY, 11.4), Vector3.new(0, 0, -1), 13, true)
end

local function detonateBarrels(barrels: { Part }, props: Folder): number
	local blastCenters: { Vector3 } = {}
	for _, barrel in barrels do
		if barrel.Parent and barrel:GetAttribute("Detonated") ~= true then
			local p = barrel.Position
			table.insert(blastCenters, p)
			local exp = Instance.new("Explosion")
			exp.Position, exp.BlastRadius, exp.BlastPressure, exp.DestroyJointRadiusPercent, exp.Parent = p, 20, 0, 0, workspace
			local flash = PartUtil.MakePart({ Name = "BlastFlash", Size = Vector3.new(10, 10, 10), CFrame = CFrame.new(p), Color = Color3.fromRGB(255, 152, 42), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Transparency = 0.25, Parent = workspace })
			Debris:AddItem(flash, 0.35)
			barrel:SetAttribute("Detonated", true); barrel:Destroy()
		end
	end
	if #blastCenters == 0 then return 0 end
	for _, desc in props:GetDescendants() do
		if desc:IsA("BasePart") and not desc.Anchored then
			local origin, bestDist = blastCenters[1], math.huge
			for _, c in blastCenters do
				local d = (desc.Position - c).Magnitude
				if d < bestDist then bestDist, origin = d, c end
			end
			if bestDist < 48 then
				local dir = desc.Position - origin
				local flat = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 1, 0)
				desc:ApplyImpulse((flat * 75 + Vector3.new(0, 68, 0)) * math.clamp(desc.AssemblyMass, 1, 16))
			end
		end
	end
	return CHAOS_SCORE
end

function HighwayOverpassBuilder.Build(parent: Folder, onPromptAction: ((player: Player?) -> ())?): DistrictHandle
	local root = Instance.new("Folder")
	root.Name, root.Parent = "HighwayOverpass", parent
	buildGroundAndPerimeter(root)
	buildElevatedDeck(root)

	local props = Instance.new("Folder")
	props.Name, props.Parent = "InteractiveProps", root
	local deckY, barrels, detonated = WorldAnchors.Districts.HighwayOverpass.DeckY, {} :: { Part }, false

	for i, pos in { Vector3.new(188, deckY, -7.2), Vector3.new(196, deckY, 7.2), Vector3.new(230, deckY, -7.2), Vector3.new(238, deckY, 7.2) } do
		Decor.BuildJerseyBarrier(props, "JerseyBarrier_" .. i, CFrame.new(pos), 6.5, false, "HighwayOverpass")
	end
	for i, pos in { Vector3.new(202, deckY + 1.1, -9.5), Vector3.new(203.5, deckY + 1.1, -8.2), Vector3.new(202, deckY + 1.1, 9.5), Vector3.new(229, deckY + 1.1, 9.5), Vector3.new(229, deckY + 1.1, -9.5) } do
		local cone = PartUtil.MakePart({ Name = "TrafficCone_" .. i, Size = Vector3.new(1.3, 2.2, 1.3), CFrame = CFrame.new(pos), Color = P.HazardOrange, Material = Enum.Material.SmoothPlastic, Anchored = false, Parent = props })
		cone:SetAttribute("Destructible", true); cone:SetAttribute("Grabbable", true); cone:SetAttribute("PropZone", "HighwayOverpass")
	end

	-- Realistic muted vehicle wreck colors (silver, dark navy, matte burgundy)
	spawnWreck(props, "PileupWreck_1", CFrame.new(195, deckY, -2.5) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(158, 164, 170))
	spawnWreck(props, "PileupWreck_2", CFrame.new(236, deckY, 2.8) * CFrame.Angles(0, math.rad(-22), 0), Color3.fromRGB(42, 58, 82))
	spawnWreck(props, "PileupWreck_3", CFrame.new(246, deckY, -4.6) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(104, 44, 48))

	local triggerAction: (Player?) -> number
	local function handlePrompt(plr: Player)
		if onPromptAction then onPromptAction(plr) else triggerAction(plr) end
	end
	for i, spec in { { Vector3.new(190, deckY + 2.1, 4.5), false }, { Vector3.new(199, deckY + 2.1, -1.5), true }, { Vector3.new(202, deckY + 2.1, 4.5), false }, { Vector3.new(231, deckY + 2.1, -3.0), true }, { Vector3.new(240, deckY + 2.1, 3.8), false } } do
		table.insert(barrels, spawnBarrel(props, i, spec[1], spec[2], handlePrompt))
	end

	triggerAction = function(_player: Player?): number
		if detonated then return 0 end
		detonated = true
		return detonateBarrels(barrels, props)
	end
	return { Root = root, TriggerAction = triggerAction }
end

return HighwayOverpassBuilder
