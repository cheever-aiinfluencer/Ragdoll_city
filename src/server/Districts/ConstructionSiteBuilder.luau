--!strict
-- Slice 5: West District — Grounded GTA Construction Site with tower crane, jobsite props, and 4-story collapsible steel tower.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("WorldPartUtil"))
local Decor = require(script.Parent:WaitForChild("DistrictDecorUtil"))

export type DistrictHandle = {
	Root: Folder,
	TriggerAction: (player: Player?) -> number,
}

local ConstructionSiteBuilder = {}
local CHAOS_SCORE = 36
local P = Decor.Palette

local function buildSiteGroundAndPerimeter(root: Folder)
	local roadY, swY, padY = WorldAnchors.Y.RoadTop, WorldAnchors.Y.SidewalkTop, 0.4
	-- Seamless West connector asphalt road X[-178,-140] + Main Street curb/sidewalk transition X[-168,-140]
	Decor.MakeGroundedSlab(root, "SiteConnectorRoad", -178, -140, -17, 17, roadY, P.Asphalt, Enum.Material.Asphalt)
	Decor.MakeGroundedSlab(root, "EntrySidewalkN", -168, -140, -29, -17, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "EntrySidewalkS", -168, -140, 17, 29, swY, P.SidewalkConcrete, Enum.Material.Concrete)
	for _, z in { -17.35, 17.35 } do
		PartUtil.MakePart({ Name = "EntryCurb", Size = Vector3.new(22, 0.22, 0.7), CFrame = CFrame.new(-157, swY + 0.11, z), Color = P.CurbConcrete, Material = Enum.Material.Concrete, Parent = root })
	end
	Decor.AddRoadMarkings(root, "X", -178, -140, 0, 17, roadY, { -143 })

	-- Strictly non-overlapping concrete work pad + compacted-dirt jobsite yard (X[-274,-140], Z[-58,56], meets ParkNW/SW flush)
	Decor.MakeGroundedSlab(root, "ConcreteWorkPad", -248, -178, -30, 24, padY, P.WeatheredConcrete, Enum.Material.Concrete)
	Decor.MakeGroundedSlab(root, "DirtWest", -274, -248, -58, 56, padY, P.CompactedDirt, Enum.Material.Ground)
	Decor.MakeGroundedSlab(root, "DirtNorth", -248, -178, -58, -30, padY, P.CompactedDirt, Enum.Material.Ground)
	Decor.MakeGroundedSlab(root, "DirtSouth", -248, -178, 24, 56, padY, P.CompactedDirt, Enum.Material.Ground)
	Decor.MakeGroundedSlab(root, "DirtEntryN", -178, -140, -58, -29, padY, P.CompactedDirt, Enum.Material.Ground)
	Decor.MakeGroundedSlab(root, "DirtEntryS", -178, -140, 29, 56, padY, P.CompactedDirt, Enum.Material.Ground)
	Decor.MakeGroundedSlab(root, "DirtGateN", -178, -168, -29, -17, padY, P.CompactedDirt, Enum.Material.Ground)
	Decor.MakeGroundedSlab(root, "DirtGateS", -178, -168, 17, 29, padY, P.CompactedDirt, Enum.Material.Ground)
	-- Matching outer western grass fringe X[-306,-274]
	Decor.MakeGroundedSlab(root, "SiteWestGrass", -306, -274, -58, 56, padY, P.RealisticGrass, Enum.Material.Grass)

	-- Chain-link perimeter fencing (open east gate along Z[-17,17])
	Decor.BuildChainLinkFence(root, "FenceNorth", Vector3.new(-273, 0, -56), Vector3.new(-142, 0, -56), padY, 8.0)
	Decor.BuildChainLinkFence(root, "FenceSouth", Vector3.new(-273, 0, 54), Vector3.new(-142, 0, 54), padY, 8.0)
	Decor.BuildChainLinkFence(root, "FenceWest", Vector3.new(-273, 0, -56), Vector3.new(-273, 0, 54), padY, 8.0)
	Decor.BuildChainLinkFence(root, "FenceEastN", Vector3.new(-142, 0, -56), Vector3.new(-142, 0, -29), padY, 8.0)
	Decor.BuildChainLinkFence(root, "FenceEastS", Vector3.new(-142, 0, 29), Vector3.new(-142, 0, 54), padY, 8.0)

	-- Entrance concrete Jersey barriers & reflective orange/white barricades + overhead steel entry gantry
	for _, side in { -1, 1 } do
		Decor.BuildJerseyBarrier(root, "GateBarrier", CFrame.new(-150, swY, side * 19.5), 14, true, nil)
		PartUtil.MakePart({ Name = "SawhorseBoard", Size = Vector3.new(0.4, 1.2, 6.2), CFrame = CFrame.new(-145.5, swY + 2.2, side * 23), Color = P.HazardOrange, Material = Enum.Material.Metal, Parent = root })
		PartUtil.MakePart({ Name = "SawhorseStripe", Size = Vector3.new(0.46, 0.4, 5.8), CFrame = CFrame.new(-145.5, swY + 2.2, side * 23), Color = P.RoadWhite, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
		PartUtil.MakePart({ Name = "SignPost", Size = Vector3.new(1.3, 16.0, 1.3), CFrame = CFrame.new(-150, swY + 8.0, side * 17.8), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = root })
	end
	local sign = PartUtil.MakePart({ Name = "SiteSignBoard", Size = Vector3.new(0.8, 4.2, 34), CFrame = CFrame.new(-150, swY + 14.8, 0), Color = P.IndustrialYellow, Material = Enum.Material.Metal, Parent = root })
	PartUtil.AddSign(sign, "APEX TOWER — HARD HAT ZONE", Enum.NormalId.Right, P.IndustrialYellow, Color3.fromRGB(28, 30, 34), 0)
	PartUtil.AddSign(sign, "APEX TOWER — HARD HAT ZONE", Enum.NormalId.Left, P.IndustrialYellow, Color3.fromRGB(28, 30, 34), 0)

	-- Muted olive/dark-green perimeter trees outside the fence (clear of Cedar St North X[-264,-240])
	for i, pt in { Vector3.new(-160, padY, -64), Vector3.new(-205, padY, -65), Vector3.new(-255, padY, -64), Vector3.new(-160, padY, 64), Vector3.new(-210, padY, 65), Vector3.new(-276, padY, 64), Vector3.new(-288, padY, -20), Vector3.new(-288, padY, 20) } do
		Decor.BuildTree(root, "SiteTree_" .. i, pt, 1.05)
	end
end

local function buildCraneAndJobsiteProps(root: Folder, collapsibleList: { BasePart })
	local padY, cx, cz = 0.4, -232, -18
	-- Industrial yellow/charcoal tower crane with grounded concrete footing & counterweight blocks
	Decor.MakeGroundedSlab(root, "CraneFooting", cx - 5, cx + 5, cz - 5, cz + 5, padY + 2.2, P.DarkConcrete, Enum.Material.Concrete)
	PartUtil.MakePart({ Name = "CraneMast", Size = Vector3.new(3.2, 52, 3.2), CFrame = CFrame.new(cx, padY + 28.2, cz), Color = P.IndustrialYellow, Material = Enum.Material.DiamondPlate, Parent = root })
	for my = 10, 46, 9 do
		PartUtil.MakePart({ Name = "MastCollar", Size = Vector3.new(3.7, 0.7, 3.7), CFrame = CFrame.new(cx, padY + my, cz), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = root })
	end
	PartUtil.MakePart({ Name = "CraneCab", Size = Vector3.new(5.4, 5.2, 5.0), CFrame = CFrame.new(cx + 3.4, padY + 48, cz), Color = Color3.fromRGB(214, 212, 204), Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "CraneCabGlass", Size = Vector3.new(0.3, 2.8, 4.2), CFrame = CFrame.new(cx + 6.15, padY + 48.3, cz), Color = Color3.fromRGB(48, 62, 74), Material = Enum.Material.Glass, Transparency = 0.2, Parent = root })
	PartUtil.MakePart({ Name = "CraneJib", Size = Vector3.new(56, 2.6, 2.8), CFrame = CFrame.new(cx + 12, padY + 53.5, cz), Color = P.IndustrialYellow, Material = Enum.Material.DiamondPlate, Parent = root })
	PartUtil.MakePart({ Name = "CraneApex", Size = Vector3.new(2.2, 7.0, 2.2), CFrame = CFrame.new(cx, padY + 58.0, cz), Color = P.Gunmetal, Material = Enum.Material.Metal, Parent = root })
	for i = 0, 2 do
		PartUtil.MakePart({ Name = "Counterweight_" .. i, Size = Vector3.new(2.2, 4.4, 5.4), CFrame = CFrame.new(cx - 10.5 - i * 2.5, padY + 53.0, cz), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Parent = root })
	end
	PartUtil.MakePart({ Name = "CraneCable", Size = Vector3.new(0.35, 25, 0.35), CFrame = CFrame.new(cx + 24, padY + 40, cz), Color = P.Gunmetal, Material = Enum.Material.Metal, CanCollide = false, Parent = root })
	local beam = PartUtil.MakePart({ Name = "SuspendedSteelBeam", Size = Vector3.new(16, 1.4, 1.8), CFrame = CFrame.new(cx + 24, padY + 27, cz), Color = P.RustSteel, Material = Enum.Material.CorrodedMetal, Anchored = true, Parent = root })
	beam:SetAttribute("Collapsible", true); beam:SetAttribute("FloorLevel", 3); beam:SetAttribute("Destructible", true); beam:SetAttribute("Grabbable", true); beam:SetAttribute("PropZone", "ConstructionSite")
	table.insert(collapsibleList, beam)

	-- Dark steel shipping container / site office trailer at (-258, 0.4, 24)
	PartUtil.MakePart({ Name = "SiteContainer", Size = Vector3.new(10, 8.6, 24), CFrame = CFrame.new(-258, padY + 4.3, 24), Color = Color3.fromRGB(52, 68, 82), Material = Enum.Material.CorrodedMetal, Parent = root })
	PartUtil.MakePart({ Name = "ContainerWin", Size = Vector3.new(0.3, 2.8, 5.4), CFrame = CFrame.new(-252.9, padY + 5.2, 24), Color = Color3.fromRGB(58, 76, 90), Material = Enum.Material.Glass, Transparency = 0.2, Parent = root })
	-- Stacked concrete drainage pipes at (-196, 0.4, -38)
	for _, off in { Vector3.new(0, 1.5, -2.0), Vector3.new(0, 1.5, 2.0), Vector3.new(0, 4.2, 0) } do
		PartUtil.MakePart({ Name = "ConcretePipe", Size = Vector3.new(12, 3.0, 3.0), CFrame = CFrame.new(Vector3.new(-196, padY, -38) + off), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Shape = Enum.PartType.Cylinder, Parent = root })
	end
	-- Lumber pallets at (-220, 0.4, 34) + portable generator at (-256, 0.4, -34)
	for row = 0, 1 do
		PartUtil.MakePart({ Name = "LumberStack", Size = Vector3.new(12, 1.8, 4.8), CFrame = CFrame.new(-220, padY + 0.9 + row * 2.0, 34), Color = Color3.fromRGB(148, 118, 80), Material = Enum.Material.WoodPlanks, Parent = root })
	end
	PartUtil.MakePart({ Name = "GeneratorBody", Size = Vector3.new(7.5, 4.4, 4.6), CFrame = CFrame.new(-256, padY + 2.2, -34), Color = Color3.fromRGB(178, 134, 34), Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "GeneratorExhaust", Size = Vector3.new(2.2, 0.6, 0.6), CFrame = CFrame.new(-253, padY + 5.4, -34) * CFrame.Angles(0, 0, math.rad(90)), Color = P.Gunmetal, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = root })
	-- Floodlight towers + unanchored entrance traffic cones
	Decor.BuildStreetlight(root, "FloodlightN", Vector3.new(-182, padY, -36), Vector3.new(-1, 0, 1), 18, true)
	Decor.BuildStreetlight(root, "FloodlightS", Vector3.new(-182, padY, 34), Vector3.new(-1, 0, -1), 18, true)
	for i, pos in { Vector3.new(-174, padY + 1.1, -13), Vector3.new(-174, padY + 1.1, 13), Vector3.new(-186, padY + 1.1, -18), Vector3.new(-186, padY + 1.1, 20) } do
		local cone = PartUtil.MakePart({ Name = "SiteCone_" .. i, Size = Vector3.new(1.3, 2.2, 1.3), CFrame = CFrame.new(pos), Color = P.HazardOrange, Material = Enum.Material.SmoothPlastic, Anchored = false, Parent = root })
		cone:SetAttribute("Destructible", true); cone:SetAttribute("Grabbable", true); cone:SetAttribute("PropZone", "ConstructionSite")
	end
end

local function tagCollapsible(part: Part, floorLevel: number, list: { BasePart })
	part:SetAttribute("Collapsible", true); part:SetAttribute("FloorLevel", floorLevel)
	part:SetAttribute("Destructible", true); part:SetAttribute("Grabbable", true); part:SetAttribute("PropZone", "ConstructionSite")
	table.insert(list, part)
end

function ConstructionSiteBuilder.Build(parent: Folder, onPromptAction: ((player: Player?) -> ())?): DistrictHandle
	local root = Instance.new("Folder")
	root.Name = "ConstructionSite"
	root.Parent = parent

	local collapsibleParts: { BasePart } = {}
	buildSiteGroundAndPerimeter(root)
	buildCraneAndJobsiteProps(root, collapsibleParts)

	local tower = Instance.new("Folder")
	tower.Name = "ApexTower"
	tower.Parent = root

	local tc = WorldAnchors.Districts.ConstructionSite.TowerCenter
	local storyH, halfSpan = 9.5, 11
	local woodC = Color3.fromRGB(138, 108, 76)
	local demoStruts: { Part } = {}
	local collapsed = false

	local triggerAction: (Player?) -> number
	local function requestTrigger(plr: Player?)
		if onPromptAction then onPromptAction(plr) else triggerAction(plr) end
	end

	-- 4 industrial steel columns rigged with glowing red C4 demolition charges at Floor 0 -> Floor 1
	local corners = { { -halfSpan, -halfSpan }, { halfSpan, -halfSpan }, { -halfSpan, halfSpan }, { halfSpan, halfSpan } }
	for i, c in corners do
		local strut = PartUtil.MakePart({
			Name = "DemoStrut_" .. i,
			Size = Vector3.new(2.2, storyH, 2.2),
			CFrame = CFrame.new(tc.X + c[1], tc.Y + storyH * 0.5, tc.Z + c[2]),
			Color = Color3.fromRGB(214, 42, 42),
			Material = Enum.Material.Neon,
			Anchored = true,
			Parent = tower,
		})
		strut:SetAttribute("IsDemoStrut", true)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.HoldDuration = "DETONATE DEMO CHARGES", "Demo Strut #" .. i, 14, 0
		prompt.Parent = strut
		prompt.Triggered:Connect(function(plr: Player) requestTrigger(plr) end)
		strut.Touched:Connect(function(hit: BasePart)
			if not collapsed and hit.AssemblyLinearVelocity.Magnitude >= 36 then requestTrigger(nil) end
		end)
		table.insert(demoStruts, strut)
	end

	-- 4 stories of weathered concrete slabs, rusty/gunmetal I-beam girders, columns, scaffolding & supply crates
	for floor = 1, 4 do
		local deckY = tc.Y + floor * storyH
		local girderC = if floor % 2 == 0 then P.Gunmetal else P.RustSteel
		for _, sx in { -6, 6 } do
			for _, sz in { -6, 6 } do
				tagCollapsible(PartUtil.MakePart({ Name = "Slab_F" .. floor, Size = Vector3.new(11.6, 1.0, 11.6), CFrame = CFrame.new(tc.X + sx, deckY, tc.Z + sz), Color = P.WeatheredConcrete, Material = Enum.Material.Concrete, Anchored = true, Parent = tower }), floor, collapsibleParts)
			end
		end
		for _, side in { -halfSpan, halfSpan } do
			tagCollapsible(PartUtil.MakePart({ Name = "GirderX_F" .. floor, Size = Vector3.new(halfSpan * 2, 1.3, 1.1), CFrame = CFrame.new(tc.X, deckY - 1.1, tc.Z + side), Color = girderC, Material = Enum.Material.CorrodedMetal, Anchored = true, Parent = tower }), floor, collapsibleParts)
			tagCollapsible(PartUtil.MakePart({ Name = "GirderZ_F" .. floor, Size = Vector3.new(1.1, 1.3, halfSpan * 2), CFrame = CFrame.new(tc.X + side, deckY - 1.1, tc.Z), Color = girderC, Material = Enum.Material.CorrodedMetal, Anchored = true, Parent = tower }), floor, collapsibleParts)
		end
		if floor < 4 then
			for _, c in corners do
				tagCollapsible(PartUtil.MakePart({ Name = "SteelCol_F" .. floor, Size = Vector3.new(1.6, storyH - 1.0, 1.6), CFrame = CFrame.new(tc.X + c[1], deckY + storyH * 0.5, tc.Z + c[2]), Color = P.RustSteel, Material = Enum.Material.CorrodedMetal, Anchored = true, Parent = tower }), floor, collapsibleParts)
			end
		end
		tagCollapsible(PartUtil.MakePart({ Name = "ScaffoldPlank_F" .. floor, Size = Vector3.new(10, 0.5, 2.4), CFrame = CFrame.new(tc.X + 4, deckY + 0.75, tc.Z + halfSpan + 1.5), Color = woodC, Material = Enum.Material.WoodPlanks, Anchored = true, Parent = tower }), floor, collapsibleParts)
		tagCollapsible(PartUtil.MakePart({ Name = "CargoCrateA_F" .. floor, Size = Vector3.new(3.4, 3.4, 3.4), CFrame = CFrame.new(tc.X - 5, deckY + 2.2, tc.Z - 4), Color = woodC, Material = Enum.Material.WoodPlanks, Anchored = true, Parent = tower }), floor, collapsibleParts)
		tagCollapsible(PartUtil.MakePart({ Name = "CargoCrateB_F" .. floor, Size = Vector3.new(3.0, 3.0, 3.0), CFrame = CFrame.new(tc.X + 5, deckY + 2.0, tc.Z + 3), Color = Color3.fromRGB(96, 104, 112), Material = Enum.Material.Metal, Anchored = true, Parent = tower }), floor, collapsibleParts)
	end

	triggerAction = function(_player: Player?): number
		if collapsed then return 0 end
		collapsed = true
		for _, strut in demoStruts do
			if strut.Parent then
				local p = strut.Position
				local exp = Instance.new("Explosion")
				exp.Position, exp.BlastRadius, exp.BlastPressure, exp.DestroyJointRadiusPercent, exp.Parent = p, 18, 0, 0, workspace
				local flash = PartUtil.MakePart({ Name = "DemoBurst", Size = Vector3.new(9, 9, 9), CFrame = CFrame.new(p), Color = Color3.fromRGB(255, 118, 36), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Transparency = 0.25, Parent = workspace })
				Debris:AddItem(flash, 0.35)
				strut:Destroy()
			end
		end
		for _, part in collapsibleParts do
			local floorLvl = (part:GetAttribute("FloorLevel") :: number?) or 1
			task.delay((floorLvl - 1) * 0.09, function()
				if not part.Parent then return end
				part:SetAttribute("IsDebris", true); part:SetAttribute("Broken", true); part.Anchored = false
				local outward = Vector3.new(part.Position.X - tc.X, 0, part.Position.Z - tc.Z)
				local dir = if outward.Magnitude > 0.2 then outward.Unit else Vector3.new(1, 0, 0)
				part:ApplyImpulse((dir * 26 + Vector3.new(0, -18, 0)) * math.clamp(part.AssemblyMass, 1, 14))
				part.AssemblyAngularVelocity = Vector3.new((math.random() - 0.5) * 4, (math.random() - 0.5) * 3, (math.random() - 0.5) * 4)
			end)
		end
		return CHAOS_SCORE
	end

	return { Root = root, TriggerAction = triggerAction }
end

return ConstructionSiteBuilder
