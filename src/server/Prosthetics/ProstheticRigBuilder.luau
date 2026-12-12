--!strict
-- Builds and welds stylized cybernetic prosthetics onto R6/R15 dummies with strict slot tagging.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local ProstheticRigBuilder = {}

local LIMB_ALIASES: { [string]: { string } } = {
	Head = { "Head" },
	Torso = { "Torso", "UpperTorso", "HumanoidRootPart" },
	RightArm = { "RightArm", "Right Arm", "RightLowerArm", "RightUpperArm" },
	LeftLeg = { "LeftLeg", "Left Leg", "LeftLowerLeg", "LeftUpperLeg" },
	RightLeg = { "RightLeg", "Right Leg", "RightLowerLeg", "RightUpperLeg" },
}

local METAL_DARK = Color3.fromRGB(52, 58, 68)
local METAL_IRON = Color3.fromRGB(132, 142, 158)
local SPRING_YELLOW = Color3.fromRGB(255, 210, 40)
local THRUST_ORANGE = Color3.fromRGB(255, 95, 45)
local MAGNET_BLUE = Color3.fromRGB(85, 170, 255)
local MAGNET_RED = Color3.fromRGB(235, 65, 75)
local PACK_CYAN = Color3.fromRGB(65, 235, 190)

function ProstheticRigBuilder.FindLimb(dummy: Model, key: string): BasePart?
	local names = LIMB_ALIASES[key]
	if not names then return nil end
	for _, name in names do
		local found = dummy:FindFirstChild(name)
		if found and found:IsA("BasePart") then
			return found
		end
	end
	return nil
end

function ProstheticRigBuilder.GetSlotTag(slot: Types.ProstheticSlot): string
	return "ProstheticSlot_" .. slot
end

function ProstheticRigBuilder.ClearSlot(dummy: Model, slot: Types.ProstheticSlot)
	local tag = ProstheticRigBuilder.GetSlotTag(slot)
	local folder = dummy:FindFirstChild(tag)
	if folder then
		folder:Destroy()
	end
	for _, desc in dummy:GetDescendants() do
		if CollectionService:HasTag(desc, tag) or desc:GetAttribute("ProstheticSlot") == slot then
			desc:Destroy()
		end
	end
	dummy:SetAttribute("Prosthetic_" .. slot, nil)
end

local function makeSlotFolder(dummy: Model, slot: Types.ProstheticSlot): Folder
	local tag = ProstheticRigBuilder.GetSlotTag(slot)
	local folder = Instance.new("Folder")
	folder.Name = tag
	folder:SetAttribute("ProstheticSlot", slot)
	CollectionService:AddTag(folder, tag)
	folder.Parent = dummy
	return folder
end

local function weldPiece(
	folder: Folder,
	anchor: BasePart,
	slot: Types.ProstheticSlot,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	color: Color3,
	mat: Enum.Material,
	relCF: CFrame
): Part
	local tag = ProstheticRigBuilder.GetSlotTag(slot)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = anchor.CFrame * relCF
	p:SetAttribute("ProstheticSlot", slot)
	CollectionService:AddTag(p, tag)
	p.Parent = folder

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchor
	weld.Part1 = p
	weld.Parent = p

	local noCol = Instance.new("NoCollisionConstraint")
	noCol.Part0 = anchor
	noCol.Part1 = p
	noCol.Parent = p
	return p
end

local function attachLight(parent: BasePart, color: Color3, brightness: number, range: number)
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Brightness = brightness
	pl.Range = range
	pl.Parent = parent
end

local function buildSpringLegs(dummy: Model, slot: Types.ProstheticSlot): boolean
	local lLeg = ProstheticRigBuilder.FindLimb(dummy, "LeftLeg")
	local rLeg = ProstheticRigBuilder.FindLimb(dummy, "RightLeg")
	if not lLeg and not rLeg then return false end

	local folder = makeSlotFolder(dummy, slot)
	for _, leg in { lLeg, rLeg } do
		if not leg then continue end
		for i, yOff in { -0.52, -0.78, -1.04 } do
			weldPiece(folder, leg, slot, "SpringCoil_" .. i, Enum.PartType.Cylinder, Vector3.new(0.18, 1.24, 1.24), SPRING_YELLOW, Enum.Material.Neon, CFrame.new(0, yOff, 0) * CFrame.Angles(0, 0, math.rad(90)))
		end
		weldPiece(folder, leg, slot, "SpringBoot", Enum.PartType.Block, Vector3.new(1.18, 0.24, 1.32), METAL_DARK, Enum.Material.Metal, CFrame.new(0, -1.24, -0.06))
	end
	return true
end

local function buildJetpackArm(dummy: Model, slot: Types.ProstheticSlot): boolean
	local arm = ProstheticRigBuilder.FindLimb(dummy, "RightArm")
	if not arm then return false end

	local folder = makeSlotFolder(dummy, slot)
	weldPiece(folder, arm, slot, "JetSleeve", Enum.PartType.Block, Vector3.new(1.24, 1.32, 1.24), METAL_DARK, Enum.Material.Metal, CFrame.new(0, -0.28, 0))
	local nozzle = weldPiece(folder, arm, slot, "JetNozzle", Enum.PartType.Cylinder, Vector3.new(1.15, 0.56, 0.56), THRUST_ORANGE, Enum.Material.Neon, CFrame.new(0.54, -0.52, 0.14) * CFrame.Angles(0, 0, math.rad(90)))
	attachLight(nozzle, THRUST_ORANGE, 1.6, 10)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "JetArmSparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 225, 95), THRUST_ORANGE)
	sparks.LightEmission = 0.9
	sparks.Speed = NumberRange.new(8, 22)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.Size = NumberSequence.new(0.45, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Rate = 0
	sparks.Parent = nozzle
	return true
end

local function buildMagnetHead(dummy: Model, slot: Types.ProstheticSlot): boolean
	local head = ProstheticRigBuilder.FindLimb(dummy, "Head")
	if not head then return false end

	local folder = makeSlotFolder(dummy, slot)
	local base = weldPiece(folder, head, slot, "MagnetBridge", Enum.PartType.Block, Vector3.new(1.52, 0.34, 0.42), MAGNET_BLUE, Enum.Material.Neon, CFrame.new(0, 0.78, 0))
	attachLight(base, MAGNET_BLUE, 1.8, 12)
	weldPiece(folder, head, slot, "MagnetProngL", Enum.PartType.Block, Vector3.new(0.34, 0.86, 0.42), MAGNET_BLUE, Enum.Material.Metal, CFrame.new(-0.59, 1.22, 0))
	weldPiece(folder, head, slot, "MagnetProngR", Enum.PartType.Block, Vector3.new(0.34, 0.86, 0.42), MAGNET_BLUE, Enum.Material.Metal, CFrame.new(0.59, 1.22, 0))
	weldPiece(folder, head, slot, "MagnetTipL", Enum.PartType.Block, Vector3.new(0.38, 0.28, 0.46), MAGNET_RED, Enum.Material.Neon, CFrame.new(-0.59, 1.72, 0))
	weldPiece(folder, head, slot, "MagnetTipR", Enum.PartType.Block, Vector3.new(0.38, 0.28, 0.46), Color3.fromRGB(165, 235, 255), Enum.Material.Neon, CFrame.new(0.59, 1.72, 0))
	return true
end

local function buildWreckingArm(dummy: Model, slot: Types.ProstheticSlot): boolean
	local arm = ProstheticRigBuilder.FindLimb(dummy, "RightArm")
	if not arm then return false end

	local folder = makeSlotFolder(dummy, slot)
	weldPiece(folder, arm, slot, "WreckCollar", Enum.PartType.Block, Vector3.new(1.34, 0.48, 1.34), METAL_DARK, Enum.Material.Metal, CFrame.new(0, -0.1, 0))
	weldPiece(folder, arm, slot, "WreckFist", Enum.PartType.Block, Vector3.new(2.15, 2.15, 2.15), METAL_IRON, Enum.Material.Metal, CFrame.new(0, -1.12, 0))
	local glow = weldPiece(folder, arm, slot, "WreckKnuckles", Enum.PartType.Block, Vector3.new(2.24, 0.48, 0.48), THRUST_ORANGE, Enum.Material.Neon, CFrame.new(0, -1.32, -0.96))
	attachLight(glow, THRUST_ORANGE, 1.4, 9)
	return true
end

local function buildThrusterPack(dummy: Model, slot: Types.ProstheticSlot): boolean
	local torso = ProstheticRigBuilder.FindLimb(dummy, "Torso")
	if not torso then return false end

	local folder = makeSlotFolder(dummy, slot)
	weldPiece(folder, torso, slot, "PackPlate", Enum.PartType.Block, Vector3.new(1.62, 1.48, 0.42), METAL_DARK, Enum.Material.Metal, CFrame.new(0, 0.1, 0.64))
	for i, xOff in { -0.54, 0.54 } do
		local cyl = weldPiece(folder, torso, slot, "ThrusterCyl_" .. i, Enum.PartType.Cylinder, Vector3.new(1.75, 0.64, 0.64), PACK_CYAN, Enum.Material.Neon, CFrame.new(xOff, 0.08, 1.04) * CFrame.Angles(0, 0, math.rad(90)))
		weldPiece(folder, torso, slot, "ThrusterCap_" .. i, Enum.PartType.Cylinder, Vector3.new(0.28, 0.74, 0.74), METAL_DARK, Enum.Material.Metal, CFrame.new(xOff, -0.86, 1.04) * CFrame.Angles(0, 0, math.rad(90)))
		if i == 1 then
			attachLight(cyl, PACK_CYAN, 1.8, 12)
		end
	end
	return true
end

function ProstheticRigBuilder.Build(dummy: Model, prostheticId: Types.ProstheticId, slot: Types.ProstheticSlot): boolean
	ProstheticRigBuilder.ClearSlot(dummy, slot)
	local ok = false
	if prostheticId == "SpringLegs" then
		ok = buildSpringLegs(dummy, slot)
	elseif prostheticId == "JetpackArm" then
		ok = buildJetpackArm(dummy, slot)
	elseif prostheticId == "MagnetHead" then
		ok = buildMagnetHead(dummy, slot)
	elseif prostheticId == "WreckingArm" then
		ok = buildWreckingArm(dummy, slot)
	elseif prostheticId == "ThrusterPack" then
		ok = buildThrusterPack(dummy, slot)
	end
	if ok then
		dummy:SetAttribute("Prosthetic_" .. slot, prostheticId)
	end
	return ok
end

return ProstheticRigBuilder
