--!strict
-- Builds all 9 stylized physical contraption assemblies under workspace.Contraptions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[TrapPartFactory] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10) :: ModuleScript)

local STEEL = Color3.fromRGB(72, 78, 88)
local DARK_METAL = Color3.fromRGB(36, 40, 48)
local HAZARD_YELLOW = Color3.fromRGB(255, 210, 40)
local NEON_CYAN = Color3.fromRGB(80, 225, 255)
local NEON_RED = Color3.fromRGB(245, 55, 75)

local TrapPartFactory = {}

local function getContainer(): Folder
	local existing = workspace:FindFirstChild("Contraptions")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Contraptions"
	folder.Parent = workspace
	return folder
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	collide: boolean,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = collide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildSpringLauncher(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local base = makePart(model, "Base", Vector3.new(6, 0.45, 6), baseCF * CFrame.new(0, 0.225, 0), STEEL, Enum.Material.DiamondPlate, true)
	local pad = makePart(model, "Pad", Vector3.new(5.4, 0.4, 5.4), baseCF * CFrame.new(0, 1.2, 0), accent, Enum.Material.Neon, true)
	makePart(model, "Trim", Vector3.new(3.2, 0.14, 3.2), pad.CFrame * CFrame.new(0, 0.27, 0), DARK_METAL, Enum.Material.Metal, false)
	for _, offset in { Vector3.new(-2, 0.72, -2), Vector3.new(2, 0.72, -2), Vector3.new(-2, 0.72, 2), Vector3.new(2, 0.72, 2) } do
		makePart(model, "Coil", Vector3.new(0.65, 0.65, 0.65), baseCF * CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_YELLOW, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	end
	return base
end

local function buildConveyorBelt(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local belt = makePart(model, "Belt", Vector3.new(5.4, 0.75, 12), baseCF * CFrame.new(0, 0.375, 0), DARK_METAL, Enum.Material.Metal, true)
	makePart(model, "RailL", Vector3.new(0.4, 0.95, 12.1), baseCF * CFrame.new(-2.9, 0.475, 0), STEEL, Enum.Material.DiamondPlate, true)
	makePart(model, "RailR", Vector3.new(0.4, 0.95, 12.1), baseCF * CFrame.new(2.9, 0.475, 0), STEEL, Enum.Material.DiamondPlate, true)
	local arrow = makePart(model, "Arrow", Vector3.new(3.8, 0.12, 0.7), baseCF * CFrame.new(0, 0.82, -3.5), accent, Enum.Material.Neon, false)
	makePart(model, "ChevronMid", Vector3.new(3.8, 0.12, 0.7), baseCF * CFrame.new(0, 0.82, 0), accent, Enum.Material.Neon, false)
	makePart(model, "ChevronBack", Vector3.new(3.8, 0.12, 0.7), baseCF * CFrame.new(0, 0.82, 3.5), accent, Enum.Material.Neon, false)
	makePart(model, "Tip", Vector3.new(1.8, 0.12, 1.2), arrow.CFrame * CFrame.new(0, 0, -1.1), NEON_CYAN, Enum.Material.Neon, false)
	return belt
end

local function buildIndustrialFan(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local housing = makePart(model, "Housing", Vector3.new(6.2, 0.6, 3.2), baseCF * CFrame.new(0, 0.3, 0), DARK_METAL, Enum.Material.Metal, true)
	makePart(model, "ShroudL", Vector3.new(0.55, 5.4, 2.8), baseCF * CFrame.new(-2.85, 3.3, 0), STEEL, Enum.Material.DiamondPlate, true)
	makePart(model, "ShroudR", Vector3.new(0.55, 5.4, 2.8), baseCF * CFrame.new(2.85, 3.3, 0), STEEL, Enum.Material.DiamondPlate, true)
	makePart(model, "ShroudTop", Vector3.new(6.2, 0.55, 2.8), baseCF * CFrame.new(0, 5.75, 0), STEEL, Enum.Material.DiamondPlate, true)
	makePart(model, "Hub", Vector3.new(1.5, 1.2, 1.2), baseCF * CFrame.new(0, 3.2, 0.2) * CFrame.Angles(0, math.rad(90), 0), DARK_METAL, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	makePart(model, "Blades", Vector3.new(4.8, 0.75, 0.25), baseCF * CFrame.new(0, 3.2, -0.4), accent, Enum.Material.Neon, false)
	makePart(model, "BladesCross", Vector3.new(0.75, 4.8, 0.25), baseCF * CFrame.new(0, 3.2, -0.4), accent, Enum.Material.Neon, false)
	return housing
end

local function buildPistonCrusher(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local base = makePart(model, "Base", Vector3.new(6, 0.45, 6), baseCF * CFrame.new(0, 0.225, 0), DARK_METAL, Enum.Material.DiamondPlate, true)
	makePart(model, "PillarL", Vector3.new(0.75, 8.6, 0.9), baseCF * CFrame.new(-2.6, 4.55, 0), STEEL, Enum.Material.Metal, true)
	makePart(model, "PillarR", Vector3.new(0.75, 8.6, 0.9), baseCF * CFrame.new(2.6, 4.55, 0), STEEL, Enum.Material.Metal, true)
	makePart(model, "TopBeam", Vector3.new(6.2, 0.85, 1.4), baseCF * CFrame.new(0, 8.8, 0), STEEL, Enum.Material.Metal, true)
	makePart(model, "Rod", Vector3.new(1.6, 0.85, 0.85), baseCF * CFrame.new(0, 7.2, 0) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_YELLOW, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	makePart(model, "Head", Vector3.new(4.4, 1.35, 4.6), baseCF * CFrame.new(0, 5.8, 0), accent, Enum.Material.Neon, true)
	return base
end

local function buildWreckingBall(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local frame = makePart(model, "Frame", Vector3.new(6.8, 0.5, 4.2), baseCF * CFrame.new(0, 0.25, 0), DARK_METAL, Enum.Material.DiamondPlate, true)
	makePart(model, "PostL", Vector3.new(0.8, 13.4, 0.8), baseCF * CFrame.new(-3.0, 6.95, 0), STEEL, Enum.Material.Metal, true)
	makePart(model, "PostR", Vector3.new(0.8, 13.4, 0.8), baseCF * CFrame.new(3.0, 6.95, 0), STEEL, Enum.Material.Metal, true)
	makePart(model, "Crossbeam", Vector3.new(7.2, 0.9, 1.2), baseCF * CFrame.new(0, 13.6, 0), HAZARD_YELLOW, Enum.Material.Metal, true)
	makePart(model, "Chain", Vector3.new(8.2, 0.36, 0.36), baseCF * CFrame.new(0, 9.2, 0) * CFrame.Angles(0, 0, math.rad(90)), STEEL, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	makePart(model, "Ball", Vector3.new(4.2, 4.2, 4.2), baseCF * CFrame.new(0, 4.6, 0), accent, Enum.Material.Metal, true, Enum.PartType.Ball)
	return frame
end

local function buildSpinningHammer(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local base = makePart(model, "Base", Vector3.new(3.0, 3.0, 3.0), baseCF * CFrame.new(0, 1.5, 0), DARK_METAL, Enum.Material.Metal, true)
	makePart(model, "Collar", Vector3.new(0.5, 3.4, 3.4), baseCF * CFrame.new(0, 3.0, 0) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_YELLOW, Enum.Material.Neon, false, Enum.PartType.Cylinder)
	makePart(model, "Arm", Vector3.new(0.75, 0.75, 8.2), baseCF * CFrame.new(0, 3.1, -4.1), NEON_RED, Enum.Material.Neon, false)
	makePart(model, "HammerHead", Vector3.new(3.2, 2.2, 2.0), baseCF * CFrame.new(0, 3.1, -8.4), accent, Enum.Material.Neon, true)
	return base
end

local function buildLaunchRamp(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local ramp = Instance.new("WedgePart")
	ramp.Name = "Ramp"
	ramp.Size = Vector3.new(10, 4.5, 12)
	-- Rotate 180 deg around Y so the slope rises along LookVector (-Z) for clean forward launches.
	ramp.CFrame = baseCF * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, math.pi, 0)
	ramp.Color = accent
	ramp.Material = Enum.Material.DiamondPlate
	ramp.Anchored = true
	ramp.CanCollide = true
	ramp.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.12, 0.05)
	ramp.Parent = model

	local stripe = makePart(model, "SideStripe", Vector3.new(0.28, 0.6, 11.6), baseCF * CFrame.new(-5.15, 2.2, 0) * CFrame.Angles(math.rad(20.5), 0, 0), HAZARD_YELLOW, Enum.Material.Neon, false)
	makePart(model, "SideStripeR", Vector3.new(0.28, 0.6, 11.6), baseCF * CFrame.new(5.15, 2.2, 0) * CFrame.Angles(math.rad(20.5), 0, 0), stripe.Color, Enum.Material.Neon, false)
	return ramp
end

local function buildExplosiveBarrel(model: Model, baseCF: CFrame, accent: Color3): BasePart
	local barrelCF = baseCF * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.rad(90))
	local barrel = makePart(model, "Barrel", Vector3.new(4.4, 3.1, 3.1), barrelCF, accent, Enum.Material.Metal, true, Enum.PartType.Cylinder)
	makePart(model, "BandTop", Vector3.new(0.45, 3.24, 3.24), baseCF * CFrame.new(0, 3.35, 0) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_YELLOW, Enum.Material.Neon, false, Enum.PartType.Cylinder)
	makePart(model, "BandBot", Vector3.new(0.45, 3.24, 3.24), baseCF * CFrame.new(0, 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_YELLOW, Enum.Material.Neon, false, Enum.PartType.Cylinder)
	model:SetAttribute("Exploded", false)
	return barrel
end

local function buildPressurePlate(model: Model, baseCF: CFrame, accent: Color3): BasePart
	-- Bottom sits >= 0.2 studs above floor (Y + 0.20) to guarantee zero Z-fighting.
	local plate = makePart(model, "Plate", Vector3.new(4.8, 0.26, 4.8), baseCF * CFrame.new(0, 0.48, 0), accent, Enum.Material.Neon, false)
	makePart(model, "Rim", Vector3.new(5.4, 0.16, 5.4), baseCF * CFrame.new(0, 0.28, 0), DARK_METAL, Enum.Material.Metal, false)
	return plate
end

local BUILDERS: { [Types.TrapPartId]: (Model, CFrame, Color3) -> BasePart } = {
	SpringLauncher = buildSpringLauncher,
	ConveyorBelt = buildConveyorBelt,
	IndustrialFan = buildIndustrialFan,
	PistonCrusher = buildPistonCrusher,
	WreckingBall = buildWreckingBall,
	SpinningHammer = buildSpinningHammer,
	LaunchRamp = buildLaunchRamp,
	ExplosiveBarrel = buildExplosiveBarrel,
	PressurePlate = buildPressurePlate,
}

function TrapPartFactory.GetContainer(): Folder
	return getContainer()
end

function TrapPartFactory.BuildTrap(
	partId: Types.TrapPartId,
	worldPos: Vector3,
	yawDeg: number,
	ownerUserId: number,
	trapId: string
): Model
	local catalogEntry = (GameConfig.Contraptions.Catalog :: any)[partId]
	local builder = BUILDERS[partId]
	assert(catalogEntry and builder, "[TrapPartFactory] Unknown TrapPartId: " .. tostring(partId))

	local model = Instance.new("Model")
	model.Name = string.format("%s_%s", partId, trapId)

	local baseCF = CFrame.new(worldPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local primary = builder(model, baseCF, catalogEntry.Color)
	model.PrimaryPart = primary

	local zone: "Lab" | "Street" = if WorldAnchors.isInsideLab(worldPos) then "Lab" else "Street"
	model:SetAttribute("IsContraption", true)
	model:SetAttribute("TrapId", trapId)
	model:SetAttribute("TrapPartId", partId)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("TrapZone", zone)
	model:SetAttribute("YawDeg", yawDeg)
	model:SetAttribute("AnchorPos", worldPos)

	model.Parent = getContainer()
	return model
end

return TrapPartFactory
