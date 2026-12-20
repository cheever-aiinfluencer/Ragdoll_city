--!strict
-- Builds pure-white SmoothPlastic R15 ragdoll rigs from ReplicatedStorage.WhiteMannequinTemplate,
-- falling back to Roblox Man R15 HumanoidDescription or an articulated block R15 rig if unavailable.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MannequinRigSetup = require((script.Parent :: Instance):WaitForChild("MannequinRigSetup") :: ModuleScript)

local MATTE_WHITE = MannequinRigSetup.MANNEQUIN_WHITE
local MAN_BUNDLE = {
	Head = 0,
	Torso = 86500008,
	LeftArm = 86500054,
	RightArm = 86500036,
	LeftLeg = 86500064,
	RightLeg = 86500078,
}

local PART_TO_LIMB: { [string]: string } = {
	Head = "Head", UpperTorso = "Torso", LowerTorso = "Torso", Torso = "Torso",
	LeftUpperArm = "LeftArm", LeftLowerArm = "LeftArm", LeftHand = "LeftArm",
	RightUpperArm = "RightArm", RightLowerArm = "RightArm", RightHand = "RightArm",
	LeftUpperLeg = "LeftLeg", LeftLowerLeg = "LeftLeg", LeftFoot = "LeftLeg",
	RightUpperLeg = "RightLeg", RightLowerLeg = "RightLeg", RightFoot = "RightLeg",
}

type FallbackPartSpec = { Name: string, Size: Vector3, ParentPart: string, Motor: string, C0: CFrame, C1: CFrame, Collide: boolean }

local FALLBACK_SPECS: { FallbackPartSpec } = {
	{ Name = "LowerTorso", Size = Vector3.new(1.88, 0.48, 0.96), ParentPart = "HumanoidRootPart", Motor = "Root", C0 = CFrame.new(0, -0.76, 0), C1 = CFrame.new(0, 0, 0), Collide = true },
	{ Name = "UpperTorso", Size = Vector3.new(1.92, 1.48, 0.96), ParentPart = "LowerTorso", Motor = "Waist", C0 = CFrame.new(0, 0.24, 0), C1 = CFrame.new(0, -0.74, 0), Collide = true },
	{ Name = "Head", Size = Vector3.new(1.18, 1.18, 1.18), ParentPart = "UpperTorso", Motor = "Neck", C0 = CFrame.new(0, 0.74, 0), C1 = CFrame.new(0, -0.59, 0), Collide = true },
	{ Name = "LeftUpperArm", Size = Vector3.new(0.92, 1.08, 0.92), ParentPart = "UpperTorso", Motor = "LeftShoulder", C0 = CFrame.new(-1.42, 0.44, 0), C1 = CFrame.new(0, 0.34, 0), Collide = false },
	{ Name = "LeftLowerArm", Size = Vector3.new(0.88, 0.96, 0.88), ParentPart = "LeftUpperArm", Motor = "LeftElbow", C0 = CFrame.new(0, -0.54, 0), C1 = CFrame.new(0, 0.48, 0), Collide = false },
	{ Name = "LeftHand", Size = Vector3.new(0.84, 0.32, 0.84), ParentPart = "LeftLowerArm", Motor = "LeftWrist", C0 = CFrame.new(0, -0.48, 0), C1 = CFrame.new(0, 0.16, 0), Collide = false },
	{ Name = "RightUpperArm", Size = Vector3.new(0.92, 1.08, 0.92), ParentPart = "UpperTorso", Motor = "RightShoulder", C0 = CFrame.new(1.42, 0.44, 0), C1 = CFrame.new(0, 0.34, 0), Collide = false },
	{ Name = "RightLowerArm", Size = Vector3.new(0.88, 0.96, 0.88), ParentPart = "RightUpperArm", Motor = "RightElbow", C0 = CFrame.new(0, -0.54, 0), C1 = CFrame.new(0, 0.48, 0), Collide = false },
	{ Name = "RightHand", Size = Vector3.new(0.84, 0.32, 0.84), ParentPart = "RightLowerArm", Motor = "RightWrist", C0 = CFrame.new(0, -0.48, 0), C1 = CFrame.new(0, 0.16, 0), Collide = false },
	{ Name = "LeftUpperLeg", Size = Vector3.new(0.94, 1.12, 0.94), ParentPart = "LowerTorso", Motor = "LeftHip", C0 = CFrame.new(-0.48, -0.24, 0), C1 = CFrame.new(0, 0.56, 0), Collide = false },
	{ Name = "LeftLowerLeg", Size = Vector3.new(0.90, 1.02, 0.90), ParentPart = "LeftUpperLeg", Motor = "LeftKnee", C0 = CFrame.new(0, -0.56, 0), C1 = CFrame.new(0, 0.51, 0), Collide = false },
	{ Name = "LeftFoot", Size = Vector3.new(0.90, 0.32, 1.02), ParentPart = "LeftLowerLeg", Motor = "LeftAnkle", C0 = CFrame.new(0, -0.51, 0), C1 = CFrame.new(0, 0.16, 0), Collide = false },
	{ Name = "RightUpperLeg", Size = Vector3.new(0.94, 1.12, 0.94), ParentPart = "LowerTorso", Motor = "RightHip", C0 = CFrame.new(0.48, -0.24, 0), C1 = CFrame.new(0, 0.56, 0), Collide = false },
	{ Name = "RightLowerLeg", Size = Vector3.new(0.90, 1.02, 0.90), ParentPart = "RightUpperLeg", Motor = "RightKnee", C0 = CFrame.new(0, -0.56, 0), C1 = CFrame.new(0, 0.51, 0), Collide = false },
	{ Name = "RightFoot", Size = Vector3.new(0.90, 0.32, 1.02), ParentPart = "RightLowerLeg", Motor = "RightAnkle", C0 = CFrame.new(0, -0.51, 0), C1 = CFrame.new(0, 0.16, 0), Collide = false },
}

local NpcRigBuilder = {}
NpcRigBuilder.MATTE_WHITE = MATTE_WHITE
NpcRigBuilder.PURE_WHITE = MATTE_WHITE
NpcRigBuilder.PART_TO_LIMB = PART_TO_LIMB

local cachedTemplate: Model? = nil

local function stripDefaults(model: Model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("BodyColors")
			or desc:IsA("Shirt") or desc:IsA("Pants") or desc:IsA("ShirtGraphic")
			or desc:IsA("Accessory") or desc:IsA("CharacterMesh") or desc:IsA("SurfaceAppearance")
			or desc:IsA("DragDetector")
		then
			desc:Destroy()
		elseif desc:IsA("MeshPart") and desc.TextureID ~= "" then
			desc.TextureID = ""
		end
	end
end

local function countSculptedMeshParts(model: Model): number
	local count = 0
	for _, desc in model:GetDescendants() do
		if desc:IsA("MeshPart") and desc.Name ~= "HumanoidRootPart" and desc.MeshId ~= "" then
			count += 1
		end
	end
	return count
end

local function ensureNeckMotor(model: Model)
	local head = model:FindFirstChild("Head")
	local upperTorso = model:FindFirstChild("UpperTorso")
	if not head or not head:IsA("BasePart") or not upperTorso or not upperTorso:IsA("BasePart") then return end

	for _, desc in model:GetDescendants() do
		if desc:IsA("AnimationConstraint") or desc:IsA("Weld") or desc:IsA("WeldConstraint") or desc:IsA("RigidConstraint") then
			local touchesHead = false
			if desc:IsA("JointInstance") or desc:IsA("WeldConstraint") then
				touchesHead = (desc.Part0 == head or desc.Part1 == head)
			elseif desc:IsA("Constraint") then
				local a0, a1 = desc.Attachment0, desc.Attachment1
				touchesHead = (a0 ~= nil and a0:IsDescendantOf(head)) or (a1 ~= nil and a1:IsDescendantOf(head))
					or (desc.Name == "Neck")
			end
			if touchesHead then desc:Destroy() end
		elseif desc:IsA("Motor6D") and (desc.Name == "Neck" or desc.Part1 == head or desc.Part0 == head) then
			if desc.Name == "Neck" and desc.Part0 == upperTorso and desc.Part1 == head and desc.Parent == head then
				return
			end
			desc:Destroy()
		end
	end

	local torsoAtt = upperTorso:FindFirstChild("NeckRigAttachment")
	local headAtt = head:FindFirstChild("NeckRigAttachment")
	local c0 = if torsoAtt and torsoAtt:IsA("Attachment") then torsoAtt.CFrame else CFrame.new(0, upperTorso.Size.Y * 0.5, 0)
	local c1 = if headAtt and headAtt:IsA("Attachment") then headAtt.CFrame else CFrame.new(0, -head.Size.Y * 0.5, 0)
	head.CFrame = upperTorso.CFrame * c0 * c1:Inverse()

	local neck = Instance.new("Motor6D")
	neck.Name = "Neck"
	neck.Part0 = upperTorso
	neck.Part1 = head
	neck.C0 = c0
	neck.C1 = c1
	neck.Parent = head
end

local function replaceDynamicHeadWithClassic(model: Model)
	local oldHead = model:FindFirstChild("Head")
	local upperTorso = model:FindFirstChild("UpperTorso")
	if not oldHead or not oldHead:IsA("MeshPart") then return end

	local newHead = Instance.new("Part")
	newHead.Name, newHead.Size, newHead.CFrame = "Head", Vector3.new(1.2, 1.2, 1.2), oldHead.CFrame
	newHead.Color, newHead.Material = MATTE_WHITE, Enum.Material.SmoothPlastic
	newHead.CanCollide, newHead.CastShadow = oldHead.CanCollide, false
	newHead.TopSurface, newHead.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, Vector3.new(1.04, 1.04, 1.04), newHead

	for _, child in oldHead:GetChildren() do
		if child:IsA("Attachment") or child:IsA("Decal") or child:IsA("Vector3Value") then
			child.Parent = newHead
		end
	end
	for _, desc in model:GetDescendants() do
		if desc:IsA("AnimationConstraint") or desc:IsA("Weld") or desc:IsA("WeldConstraint")
			or desc:IsA("RigidConstraint") or desc:IsA("Motor6D")
		then
			local refsOld = false
			if desc:IsA("JointInstance") or desc:IsA("WeldConstraint") then
				refsOld = (desc.Part0 == oldHead or desc.Part1 == oldHead or desc.Name == "Neck")
			elseif desc:IsA("Constraint") then
				local a0, a1 = desc.Attachment0, desc.Attachment1
				refsOld = (a0 ~= nil and (a0:IsDescendantOf(oldHead) or a0:IsDescendantOf(newHead)))
					or (a1 ~= nil and (a1:IsDescendantOf(oldHead) or a1:IsDescendantOf(newHead)))
					or (desc.Name == "Neck")
			end
			if refsOld then desc:Destroy() end
		end
	end

	newHead.Parent = model
	if upperTorso and upperTorso:IsA("BasePart") then
		local torsoAtt = upperTorso:FindFirstChild("NeckRigAttachment")
		local headAtt = newHead:FindFirstChild("NeckRigAttachment")
		local c0 = if torsoAtt and torsoAtt:IsA("Attachment") then torsoAtt.CFrame else CFrame.new(0, upperTorso.Size.Y * 0.5, 0)
		local c1 = if headAtt and headAtt:IsA("Attachment") then headAtt.CFrame else CFrame.new(0, -newHead.Size.Y * 0.5, 0)
		newHead.CFrame = upperTorso.CFrame * c0 * c1:Inverse()
		local neck = Instance.new("Motor6D")
		neck.Name, neck.Part0, neck.Part1, neck.C0, neck.C1, neck.Parent = "Neck", upperTorso, newHead, c0, c1, newHead
	end
	oldHead:Destroy()
end

local function createFromDescription(): Model?
	local ok, result = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.Head, desc.Torso = MAN_BUNDLE.Head, MAN_BUNDLE.Torso
		desc.LeftArm, desc.RightArm = MAN_BUNDLE.LeftArm, MAN_BUNDLE.RightArm
		desc.LeftLeg, desc.RightLeg = MAN_BUNDLE.LeftLeg, MAN_BUNDLE.RightLeg
		desc.HeadColor, desc.TorsoColor = MATTE_WHITE, MATTE_WHITE
		desc.LeftArmColor, desc.RightArmColor = MATTE_WHITE, MATTE_WHITE
		desc.LeftLegColor, desc.RightLegColor = MATTE_WHITE, MATTE_WHITE
		desc.WidthScale, desc.DepthScale, desc.HeightScale = 0.98, 0.98, 1.0
		desc.HeadScale, desc.ProportionScale, desc.BodyTypeScale = 1.0, 0.0, 0.0
		desc.Face, desc.Shirt, desc.Pants, desc.GraphicTShirt = 0, 0, 0, 0
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		stripDefaults(result)
		replaceDynamicHeadWithClassic(result)
		local meshCount = countSculptedMeshParts(result)
		if meshCount < 10 then
			warn(string.format("[NpcRigBuilder] Man R15 bundle returned only %d sculpted MeshParts; expected >= 10", meshCount))
		end
		result:SetAttribute("RigSource", if meshCount >= 10 then "ManR15Bundle" else "PartialR15")
		result:SetAttribute("SculptedMeshCount", meshCount)
		return result
	end
	warn("[NpcRigBuilder] CreateHumanoidModelFromDescription(Man R15) failed; falling back to block R15:", result)
	return nil
end

local function buildFallbackR15(): Model
	local model = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name, hrp.Size, hrp.Transparency = "HumanoidRootPart", Vector3.new(2, 2, 1), 1
	hrp.CanCollide, hrp.CastShadow, hrp.CFrame, hrp.Parent = false, false, CFrame.new(0, 3, 0), model

	local parts: { [string]: BasePart } = { HumanoidRootPart = hrp }
	for _, spec in FALLBACK_SPECS do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = spec.Name, spec.Size, MATTE_WHITE, Enum.Material.SmoothPlastic
		p.CanCollide, p.CastShadow = spec.Collide, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if spec.Name == "Head" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, Vector3.new(1.04, 1.04, 1.04), p
		end
		local p0 = parts[spec.ParentPart]
		p.CFrame, p.Parent = p0.CFrame * spec.C0 * spec.C1:Inverse(), model
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1, m.C0, m.C1, m.Parent = spec.Motor, p0, p, spec.C0, spec.C1, p
		parts[spec.Name] = p
	end

	local hum = Instance.new("Humanoid")
	hum.RigType, hum.HipHeight, hum.Parent = Enum.HumanoidRigType.R15, 2.0, model
	model.PrimaryPart = hrp
	model:SetAttribute("RigSource", "FallbackR15")
	model:SetAttribute("SculptedMeshCount", 0)
	return model
end

function NpcRigBuilder.InitTemplate(): Model?
	if cachedTemplate and (cachedTemplate.Parent ~= nil or cachedTemplate:GetAttribute("RigSource") ~= "WhiteMannequinTemplate") then
		return cachedTemplate
	end
	local mannequin = MannequinRigSetup.EnsureTemplate(ReplicatedStorage)
	if mannequin then
		cachedTemplate = mannequin
		return mannequin
	end
	cachedTemplate = createFromDescription()
	return cachedTemplate
end

local function cloneBaseRig(): Model
	local tmpl = NpcRigBuilder.InitTemplate()
	if tmpl then
		return tmpl:Clone()
	end
	warn("[NpcRigBuilder] Using FallbackR15 rig (WhiteMannequinTemplate and Man R15 unavailable)")
	return buildFallbackR15()
end

function NpcRigBuilder.BuildR15Rig(dummyId: string, displayName: string, walkSpeed: number, cf: CFrame): Model
	local model = cloneBaseRig()
	model.Name = dummyId
	stripDefaults(model)

	local hrp = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hrp or not hrp:IsA("BasePart") or not hum then
		warn("[NpcRigBuilder] Cloned rig missing HumanoidRootPart or Humanoid; falling back to FallbackR15")
		model:Destroy()
		model = buildFallbackR15()
		model.Name = dummyId
		hrp = model:FindFirstChild("HumanoidRootPart")
		hum = model:FindFirstChildOfClass("Humanoid")
	end

	local rootPart = hrp :: BasePart
	local humanoid = hum :: Humanoid

	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc == rootPart then
				desc.Transparency = 1
				desc.CastShadow = false
				desc.CanCollide = false
				desc.Anchored = false
			else
				desc.Material = Enum.Material.SmoothPlastic
				desc.Color = MATTE_WHITE
				desc.CastShadow = false
				desc.Anchored = false
				desc.TopSurface = Enum.SurfaceType.Smooth
				desc.BottomSurface = Enum.SurfaceType.Smooth
				local limbId = PART_TO_LIMB[desc.Name]
				if limbId then
					desc:SetAttribute("LimbId", limbId)
				end
			end
		end
	end

	model.PrimaryPart = rootPart
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.BreakJointsOnDeath = false
	humanoid.AutomaticScalingEnabled = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Flying, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.StrafingNoPhysics, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.NameDisplayDistance = 28
	humanoid.HealthDisplayDistance = 24
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.WalkSpeed = walkSpeed
	humanoid.DisplayName = displayName

	ensureNeckMotor(model)
	model:PivotTo(cf)
	return model
end

return NpcRigBuilder
