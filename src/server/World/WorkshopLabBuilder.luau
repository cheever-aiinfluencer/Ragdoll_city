--!strict
-- Builds the industrial Workshop Bio-Lab, dark tinted observation glass, Control Deck levers, 5 hazards, and Containment Bay Door.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local LabDetailBuilder = require(script.Parent:WaitForChild("LabDetailBuilder"))
local BioLabAssetPlacer = require(script.Parent:WaitForChild("BioLabAssetPlacer"))

local WorkshopLabBuilder = {}

local labFolder: Folder? = nil
local hazardNodes: { [string]: any } = {}
local bayDoorOpen = false
local bayDoorTween: Tween? = nil

local function buildShellAndDeck(root: Folder)
	local yFloor = WorldAnchors.Y.LabFloorTop -- 0.6
	local deckY = WorldAnchors.Y.ControlDeckTop -- 10.6
	local hasKit = BioLabAssetPlacer.HasAssets()
	local wallC = if hasKit then Color3.fromHex("#CBD2D5") else Color3.fromRGB(108, 112, 116)
	local gunmetal = if hasKit then Color3.fromHex("#5C6567") else Color3.fromRGB(46, 52, 58)
	local floorC = if hasKit then Color3.fromHex("#B3BBBB") else Color3.fromRGB(78, 82, 86)
	local tintGlass = if hasKit then Color3.fromHex("#8FE8E6") else Color3.fromRGB(36, 48, 58)
	local shellMat = if hasKit then Enum.Material.SmoothPlastic else Enum.Material.Concrete

	-- 4 structural floor slabs around the DropPit cutout X[-6,6], Z[-56,-44].
	-- When modular 3D floor tiles are active, keep a crisp 16x16 DropPit surround at LabFloorTop and sink outer sub-floor 0.32 studs to prevent Z-fighting.
	local outerFloorY = if hasKit then (yFloor - 0.62) else (yFloor - 0.3)
	PartUtil.MakePart({ Name = "FloorFront", Size = Vector3.new(64, 0.6, 13), CFrame = CFrame.new(0, outerFloorY, -37.5), Color = floorC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "FloorBack", Size = Vector3.new(64, 0.6, 29), CFrame = CFrame.new(0, outerFloorY, -70.5), Color = floorC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "FloorWest", Size = Vector3.new(26, 0.6, 12), CFrame = CFrame.new(-19, outerFloorY, -50), Color = floorC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "FloorEast", Size = Vector3.new(26, 0.6, 12), CFrame = CFrame.new(19, outerFloorY, -50), Color = floorC, Material = shellMat, Parent = root })
	if hasKit then
		-- Flush collar around the DropPit opening (X[-8,8], Z[-60,-36]) bridging the omitted modular tiles cleanly at yFloor
		local collarC = Color3.fromHex("#5C6567")
		PartUtil.MakePart({ Name = "PitCollarN", Size = Vector3.new(16, 0.6, 4), CFrame = CFrame.new(0, yFloor - 0.3, -58), Color = collarC, Material = Enum.Material.Metal, Parent = root })
		PartUtil.MakePart({ Name = "PitCollarS", Size = Vector3.new(16, 0.6, 8), CFrame = CFrame.new(0, yFloor - 0.3, -40), Color = collarC, Material = Enum.Material.Metal, Parent = root })
		PartUtil.MakePart({ Name = "PitCollarW", Size = Vector3.new(2, 0.6, 12), CFrame = CFrame.new(-7, yFloor - 0.3, -50), Color = collarC, Material = Enum.Material.Metal, Parent = root })
		PartUtil.MakePart({ Name = "PitCollarE", Size = Vector3.new(2, 0.6, 12), CFrame = CFrame.new(7, yFloor - 0.3, -50), Color = collarC, Material = Enum.Material.Metal, Parent = root })
	end

	-- Outer structural shell (X[-32,32], Z[-85,-31], Y[0.6,26.6]) + clean high-tech ceiling
	PartUtil.MakePart({ Name = "BackWall", Size = Vector3.new(64, 26, 1), CFrame = CFrame.new(0, yFloor + 13, -84.5), Color = wallC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "WestWall", Size = Vector3.new(1, 26, 54), CFrame = CFrame.new(-31.5, yFloor + 13, -58), Color = wallC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "EastWall", Size = Vector3.new(1, 26, 54), CFrame = CFrame.new(31.5, yFloor + 13, -58), Color = wallC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "Ceiling", Size = Vector3.new(64, 1, 54), CFrame = CFrame.new(0, yFloor + 25.5, -58), Color = if hasKit then Color3.fromHex("#A3B1B0") else Color3.fromRGB(40, 45, 50), Material = Enum.Material.Metal, Parent = root })

	-- Front wall at Z = -31: Bay Door (X[-10,10]), observation windows, pedestrian Lab Entry (X[-28,-21])
	local header = PartUtil.MakePart({ Name = "FrontHeader", Size = Vector3.new(64, 10, 2), CFrame = CFrame.new(0, yFloor + 21, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.AddSign(header, "WORKSHOP BIO-LAB", Enum.NormalId.Back, Color3.fromRGB(16, 26, 32), Color3.fromHex("#22E8D2"), 0.25, 10)
	PartUtil.MakePart({ Name = "PillarE1", Size = Vector3.new(1.5, 16, 2), CFrame = CFrame.new(10.75, yFloor + 8, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "PillarE2", Size = Vector3.new(2.5, 16, 2), CFrame = CFrame.new(30.75, yFloor + 8, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "EastSill", Size = Vector3.new(18, 2.4, 2), CFrame = CFrame.new(20.5, yFloor + 1.2, -31), Color = wallC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "EastTop", Size = Vector3.new(18, 1.6, 2), CFrame = CFrame.new(20.5, yFloor + 15.2, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "EastObsWindow", Size = Vector3.new(18, 12, 0.5), CFrame = CFrame.new(20.5, yFloor + 8.4, -31), Color = tintGlass, Material = Enum.Material.Glass, Transparency = 0.55, Reflectance = 0.28, Parent = root })

	PartUtil.MakePart({ Name = "PillarW1", Size = Vector3.new(1.5, 16, 2), CFrame = CFrame.new(-10.75, yFloor + 8, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "WestSill", Size = Vector3.new(9.5, 2.4, 2), CFrame = CFrame.new(-16.25, yFloor + 1.2, -31), Color = wallC, Material = shellMat, Parent = root })
	PartUtil.MakePart({ Name = "WestTop", Size = Vector3.new(9.5, 1.6, 2), CFrame = CFrame.new(-16.25, yFloor + 15.2, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "WestObsWindow", Size = Vector3.new(9.5, 12, 0.5), CFrame = CFrame.new(-16.25, yFloor + 8.4, -31), Color = tintGlass, Material = Enum.Material.Glass, Transparency = 0.55, Reflectance = 0.28, Parent = root })
	local entryHeader = PartUtil.MakePart({ Name = "EntryHeader", Size = Vector3.new(7, 7, 2), CFrame = CFrame.new(-24.5, yFloor + 12.5, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.AddSign(entryHeader, "LAB ENTRY", Enum.NormalId.Back, Color3.fromRGB(16, 28, 32), Color3.fromHex("#22E8D2"), 0.28, 6)
	PartUtil.MakePart({ Name = "PillarW2", Size = Vector3.new(4, 16, 2), CFrame = CFrame.new(-30, yFloor + 8, -31), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })

	-- Clean High-Tech Control Deck at ControlDeckTop = 10.6 + observation glass + West ramp
	PartUtil.MakePart({ Name = "ControlDeck", Size = Vector3.new(54, 1, 13), CFrame = CFrame.new(0, deckY - 0.5, -77.5), Color = if hasKit then Color3.fromHex("#272C2E") else gunmetal, Material = Enum.Material.Metal, Parent = root })
	PartUtil.MakePart({ Name = "DeckRailing", Size = Vector3.new(50, 2.8, 0.35), CFrame = CFrame.new(0, deckY + 1.4, -71.2), Color = tintGlass, Material = Enum.Material.Glass, Transparency = 0.58, Reflectance = 0.28, Parent = root })
	PartUtil.MakePart({ Name = "RampLanding", Size = Vector3.new(4.5, 1, 4), CFrame = CFrame.new(-28.75, deckY - 0.5, -73), Color = gunmetal, Material = Enum.Material.DiamondPlate, Parent = root })
	local ramp = Instance.new("WedgePart")
	ramp.Name, ramp.Size = "ControlDeckRamp", Vector3.new(4.5, deckY - yFloor, 15)
	ramp.CFrame = CFrame.new(-28.75, yFloor + (deckY - yFloor) * 0.5, -63.5) * CFrame.Angles(0, math.rad(180), 0)
	ramp.Color, ramp.Material, ramp.Anchored, ramp.Parent = gunmetal, Enum.Material.DiamondPlate, true, root
end

local function buildHazards(root: Folder)
	local yFloor, padH = WorldAnchors.Y.LabFloorTop, WorldAnchors.Y.HazardPadTop - WorldAnchors.Y.LabFloorTop
	local gunmetal = Color3.fromRGB(46, 52, 58)
	local coils: { BasePart } = {}
	for i, cpos in { Vector3.new(-18, yFloor, -62), Vector3.new(18, yFloor, -62), Vector3.new(-18, yFloor, -40), Vector3.new(18, yFloor, -40) } do
		PartUtil.MakePart({ Name = "ZeroGPost_" .. i, Size = Vector3.new(1.8, 7, 1.8), CFrame = CFrame.new(cpos + Vector3.new(0, 3.5, 0)), Color = gunmetal, Material = Enum.Material.Metal, Parent = root })
		table.insert(coils, PartUtil.MakePart({ Name = "ZeroGCoil_" .. i, Size = Vector3.new(2.6, 1.4, 2.6), CFrame = CFrame.new(cpos + Vector3.new(0, 7.6, 0)), Color = Color3.fromRGB(48, 120, 150), Material = Enum.Material.Neon, Parent = root }))
	end
	hazardNodes.ZeroG = { Coils = coils }

	-- DropPit shaft (down to Y = -14) + industrial twin hatches flush at LabFloorTop (0.6)
	local pitD, pitC = 14, Color3.fromRGB(36, 40, 46)
	PartUtil.MakePart({ Name = "PitFloor", Size = Vector3.new(12, 1, 12), CFrame = CFrame.new(0, -pitD, -50), Color = Color3.fromRGB(178, 134, 42), Material = Enum.Material.Neon, Parent = root })
	PartUtil.MakePart({ Name = "PitWallN", Size = Vector3.new(12, pitD + 1, 1), CFrame = CFrame.new(0, -pitD * 0.5, -56.5), Color = pitC, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "PitWallS", Size = Vector3.new(12, pitD + 1, 1), CFrame = CFrame.new(0, -pitD * 0.5, -43.5), Color = pitC, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "PitWallW", Size = Vector3.new(1, pitD + 1, 12), CFrame = CFrame.new(-6.5, -pitD * 0.5, -50), Color = pitC, Material = Enum.Material.Concrete, Parent = root })
	PartUtil.MakePart({ Name = "PitWallE", Size = Vector3.new(1, pitD + 1, 12), CFrame = CFrame.new(6.5, -pitD * 0.5, -50), Color = pitC, Material = Enum.Material.Concrete, Parent = root })
	local hatchC = Color3.fromRGB(168, 136, 48)
	local hatchL = PartUtil.MakePart({ Name = "DropHatchL", Size = Vector3.new(6, 0.4, 12), CFrame = CFrame.new(-3, yFloor - 0.2, -50), Color = hatchC, Material = Enum.Material.DiamondPlate, Parent = root })
	local hatchR = PartUtil.MakePart({ Name = "DropHatchR", Size = Vector3.new(6, 0.4, 12), CFrame = CFrame.new(3, yFloor - 0.2, -50), Color = hatchC, Material = Enum.Material.DiamondPlate, Parent = root })
	hazardNodes.DropPit = { HatchL = hatchL, HatchR = hatchR, ClosedL = hatchL.CFrame, ClosedR = hatchR.CFrame, Center = Vector3.new(0, yFloor, -50) }

	-- Crusher piston + target pad (Rod spans Y=18.5..26.1 inside ceiling)
	PartUtil.MakePart({ Name = "CrusherPad", Size = Vector3.new(10, padH, 10), CFrame = CFrame.new(-13, yFloor + padH * 0.5, -50), Color = Color3.fromRGB(164, 98, 42), Material = Enum.Material.DiamondPlate, Parent = root })
	local head = PartUtil.MakePart({ Name = "CrusherHead", Size = Vector3.new(9.5, 3, 9.5), CFrame = CFrame.new(-13, 17, -50), Color = Color3.fromRGB(54, 58, 64), Material = Enum.Material.Metal, Parent = root })
	local rod = PartUtil.MakePart({ Name = "CrusherRod", Size = Vector3.new(2.4, 7.6, 2.4), CFrame = CFrame.new(-13, 22.3, -50), Color = Color3.fromRGB(126, 132, 140), Material = Enum.Material.Metal, Parent = root })
	hazardNodes.Crusher = { Head = head, Rod = rod, RestHeadCF = head.CFrame, RestRodCF = rod.CFrame, Center = Vector3.new(-13, WorldAnchors.Y.HazardPadTop, -50) }

	-- WindTunnel fan on East wall blowing West (-X)
	local fanHousing = PartUtil.MakePart({ Name = "WindFanHousing", Size = Vector3.new(2, 11, 11), CFrame = CFrame.new(29.8, 6.6, -50), Color = Color3.fromRGB(50, 66, 80), Material = Enum.Material.Metal, Parent = root })
	local fanBlade = PartUtil.MakePart({ Name = "WindFanBlade", Size = Vector3.new(0.8, 8.5, 1.6), CFrame = CFrame.new(28.5, 6.6, -50), Color = Color3.fromRGB(148, 156, 164), Material = Enum.Material.Metal, Parent = root })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled, emitter.EmissionDirection, emitter.Rate = false, Enum.NormalId.Left, 45
	emitter.Speed, emitter.Lifetime, emitter.Size = NumberRange.new(38, 52), NumberRange.new(0.8, 1.2), NumberSequence.new(1.5, 0.3)
	emitter.Color, emitter.Parent = ColorSequence.new(Color3.fromRGB(210, 232, 242)), fanHousing
	hazardNodes.WindTunnel = { Housing = fanHousing, Blade = fanBlade, Emitter = emitter, Direction = Vector3.new(-1, 0.12, 0), Origin = fanHousing.Position }

	-- FireHazard burner grate pad
	local grate = PartUtil.MakePart({ Name = "FireGrate", Size = Vector3.new(10, padH, 10), CFrame = CFrame.new(13, yFloor + padH * 0.5, -50), Color = Color3.fromRGB(54, 42, 38), Material = Enum.Material.CorrodedMetal, Parent = root })
	local fireVfx = Instance.new("Fire")
	fireVfx.Enabled, fireVfx.Size, fireVfx.Heat, fireVfx.Parent = false, 11, 18, grate
	local fireLight = Instance.new("PointLight")
	fireLight.Enabled, fireLight.Color, fireLight.Brightness, fireLight.Range, fireLight.Parent = false, Color3.fromRGB(255, 128, 42), 2.8, 28, grate
	hazardNodes.FireHazard = { Grate = grate, Fire = fireVfx, Light = fireLight, Center = Vector3.new(13, WorldAnchors.Y.HazardPadTop, -50) }
end

local function buildLeversAndBayDoor(root: Folder)
	local deckY = WorldAnchors.Y.ControlDeckTop
	local specs = {
		{ id = "ZeroG", label = "ZERO-G", action = "Toggle Zero-G", color = Color3.fromRGB(88, 188, 214) },
		{ id = "DropPit", label = "DROP PIT", action = "Open Drop Pit", color = Color3.fromRGB(204, 168, 56) },
		{ id = "Crusher", label = "CRUSHER", action = "Drop Crusher", color = Color3.fromRGB(206, 118, 52) },
		{ id = "WindTunnel", label = "WIND FAN", action = "Blast Wind", color = Color3.fromRGB(108, 166, 216) },
		{ id = "FireHazard", label = "FIRE GRATE", action = "Ignite Burners", color = Color3.fromRGB(206, 78, 54) },
	}
	for _, s in specs do
		local pos = (WorldAnchors.Lab.Levers :: { [string]: Vector3 })[s.id]
		local ped = PartUtil.MakePart({ Name = "Pedestal_" .. s.id, Size = Vector3.new(2.2, 2.2, 1.8), CFrame = CFrame.new(pos.X, deckY + 1.1, pos.Z), Color = Color3.fromRGB(44, 49, 56), Material = Enum.Material.Metal, Parent = root })
		PartUtil.AddSign(ped, s.label, Enum.NormalId.Front, Color3.fromRGB(26, 30, 36), s.color, 0.25, 4)
		local handle = PartUtil.MakePart({ Name = "Lever_" .. s.id, Size = Vector3.new(0.4, 1.6, 0.4), CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(-25), 0, 0), Color = s.color, Material = Enum.Material.Metal, Parent = root })
		local lamp = PartUtil.MakePart({ Name = "Lamp_" .. s.id, Size = Vector3.new(0.7, 0.4, 0.7), CFrame = CFrame.new(pos.X, deckY + 2.35, pos.Z + 0.55), Color = Color3.fromRGB(90, 36, 36), Material = Enum.Material.Neon, Parent = root })
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = s.action
		prompt.ObjectText = s.label
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = handle
		hazardNodes[s.id].Prompt, hazardNodes[s.id].Lamp, hazardNodes[s.id].Handle, hazardNodes[s.id].RestHandleCF = prompt, lamp, handle, handle.CFrame
	end

	-- Industrial Containment Bay Door + Pedestal Button
	local bay, bsz = WorldAnchors.Lab.BayDoorCenter, WorldAnchors.Lab.BayDoorSize
	local door = PartUtil.MakePart({ Name = "ReleaseBayDoor", Size = Vector3.new(bsz.X, bsz.Y, 1.8), CFrame = CFrame.new(bay), Color = Color3.fromHex("A63032"), Material = Enum.Material.DiamondPlate, Parent = root })
	PartUtil.AddSign(door, "CONTAINMENT BAY DOOR", Enum.NormalId.Back, Color3.fromRGB(112, 32, 32), Color3.fromRGB(224, 198, 96), 0.28, 12)
	local bayLamp = PartUtil.MakePart({ Name = "BayStatusLamp", Size = Vector3.new(4, 0.9, 0.8), CFrame = CFrame.new(bay.X, bay.Y + bsz.Y * 0.5 + 1.2, bay.Z + 1.3), Color = Color3.fromRGB(218, 52, 46), Material = Enum.Material.Neon, Parent = root })

	local rPos = WorldAnchors.Lab.Levers.ReleaseBayDoor
	local rPed = PartUtil.MakePart({ Name = "Pedestal_ReleaseBayDoor", Size = Vector3.new(3.0, 2.2, 2.4), CFrame = CFrame.new(rPos.X, deckY + 1.1, rPos.Z), Color = Color3.fromRGB(168, 134, 46), Material = Enum.Material.Metal, Parent = root })
	PartUtil.AddSign(rPed, "RELEASE TO STREET", Enum.NormalId.Front, Color3.fromRGB(128, 30, 30), Color3.fromRGB(238, 232, 224), 0.25, 4)
	local bigBtn = PartUtil.MakePart({ Name = "BigRedButton", Size = Vector3.new(0.9, 1.8, 1.8), CFrame = CFrame.new(rPos) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(214, 44, 44), Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, Parent = root })
	local rPrompt = Instance.new("ProximityPrompt")
	rPrompt.ActionText = "RELEASE TO STREET"
	rPrompt.ObjectText = "Big Red Bay Door"
	rPrompt.MaxActivationDistance = 11
	rPrompt.RequiresLineOfSight = false
	rPrompt.Parent = bigBtn
	hazardNodes.ReleaseBayDoor = { Prompt = rPrompt, Button = bigBtn, Door = door, StatusLamp = bayLamp }
end

function WorkshopLabBuilder.Init(_deps: { [string]: any }?) end

function WorkshopLabBuilder.Build(): Folder
	local existing = workspace:FindFirstChild("WorkshopLab")
	if existing then
		existing:Destroy()
	end
	table.clear(hazardNodes)
	bayDoorOpen = false
	local root = Instance.new("Folder")
	root.Name = "WorkshopLab"
	root.Parent = workspace
	labFolder = root
	buildShellAndDeck(root)
	buildHazards(root)
	buildLeversAndBayDoor(root)
	LabDetailBuilder.Build(root)
	return root
end

function WorkshopLabBuilder.ToggleBayDoor(open: boolean?): boolean
	local node = hazardNodes.ReleaseBayDoor
	if not node or not node.Door then
		return false
	end
	bayDoorOpen = if open ~= nil then open else not bayDoorOpen
	local bay, bsz, door: Part = WorldAnchors.Lab.BayDoorCenter, WorldAnchors.Lab.BayDoorSize, node.Door
	if bayDoorTween then
		bayDoorTween:Cancel()
	end
	door.CanCollide = not bayDoorOpen
	node.StatusLamp.Color = if bayDoorOpen then Color3.fromRGB(58, 212, 98) else Color3.fromRGB(218, 52, 46)
	local targetSize = if bayDoorOpen then Vector3.new(bsz.X, 1.4, 1.8) else Vector3.new(bsz.X, bsz.Y, 1.8)
	local targetCF = if bayDoorOpen then CFrame.new(bay.X, bay.Y + bsz.Y * 0.5 - 0.7, bay.Z) else CFrame.new(bay)
	local tween = TweenService:Create(door, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = targetSize, CFrame = targetCF })
	bayDoorTween = tween
	tween:Play()
	return bayDoorOpen
end

function WorkshopLabBuilder.IsBayDoorOpen(): boolean
	return bayDoorOpen
end

function WorkshopLabBuilder.GetHazardNodes(): { [string]: any }
	return hazardNodes
end

function WorkshopLabBuilder.GetLabFolder(): Folder
	if not labFolder or not labFolder.Parent then
		return WorkshopLabBuilder.Build()
	end
	return labFolder
end

return WorkshopLabBuilder
