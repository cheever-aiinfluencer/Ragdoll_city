--!strict
-- Auto-configures ReplicatedStorage.WhiteMannequinTemplate at server startup:
-- removes DragDetectors/leftover ragdoll constraints, configures HumanoidRootPart & PrimaryPart,
-- builds all 15 R15 Motor6D joints from RigAttachments, computes exact HipHeight, and enforces
-- pure white SmoothPlastic (245,245,245), CastShadow=false, and Box collision for Intel UHD 620.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Manifest = require((script.Parent :: Instance):WaitForChild("MannequinTemplateManifest") :: ModuleScript)

local MannequinRigSetup = {}
MannequinRigSetup.TEMPLATE_NAME = Manifest.TEMPLATE_NAME
MannequinRigSetup.MANNEQUIN_WHITE = Manifest.MANNEQUIN_WHITE

local function findPart(model: Model, name: string): BasePart?
	local inst = model:FindFirstChild(name)
	return if inst and inst:IsA("BasePart") then inst else nil
end

local function ensureAttachment(part: BasePart, name: string, cf: CFrame): Attachment
	local existing = part:FindFirstChild(name)
	if existing and existing:IsA("Attachment") then
		return existing
	end
	local att = Instance.new("Attachment")
	att.Name = name
	att.CFrame = cf
	att.Parent = part
	return att
end

local function stripTemplateClutter(template: Model)
	for _, desc in template:GetDescendants() do
		if desc:IsA("DragDetector") or desc:IsA("BodyColors") or desc:IsA("Shirt") or desc:IsA("Pants")
			or desc:IsA("ShirtGraphic") or desc:IsA("SurfaceAppearance") or desc:IsA("Script")
			or desc:IsA("LocalScript") or desc:IsA("Accessory") or desc:IsA("CharacterMesh")
			or desc:IsA("BallSocketConstraint") or desc:IsA("HingeConstraint") or desc:IsA("NoCollisionConstraint")
			or desc:IsA("AnimationConstraint") or desc:IsA("RigidConstraint") or desc:IsA("Weld")
			or desc:IsA("WeldConstraint") or desc:IsA("Motor6D")
		then
			desc:Destroy()
		end
	end
end

local function ensureHumanoidRootPart(template: Model): BasePart
	local hrp = findPart(template, "HumanoidRootPart")
	if not hrp then
		local p = Instance.new("Part")
		p.Name, p.Parent = "HumanoidRootPart", template
		hrp = p
	end
	local root = hrp :: BasePart
	root.Size, root.Transparency = Manifest.HRP_SIZE, 1
	root.CanCollide, root.Anchored, root.CastShadow = false, false, false
	root.TopSurface, root.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth

	local rootAtt = ensureAttachment(root, "RootRigAttachment", CFrame.new(0, -root.Size.Y * 0.5, 0))
	rootAtt.CFrame = CFrame.new(0, -root.Size.Y * 0.5, 0)

	local lowerTorso = findPart(template, "LowerTorso")
	if lowerTorso then
		local ltAtt = lowerTorso:FindFirstChild("RootRigAttachment")
		local hipAnchor = if ltAtt and ltAtt:IsA("Attachment")
			then (lowerTorso.CFrame * ltAtt.CFrame).Position
			else lowerTorso.CFrame.Position - Vector3.new(0, lowerTorso.Size.Y * 0.5, 0)
		root.CFrame = CFrame.new(hipAnchor + Vector3.new(0, root.Size.Y * 0.5, 0))
	else
		root.CFrame = CFrame.new(0, 3, 0)
	end

	pcall(function() root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end)
	template.PrimaryPart = root
	return root
end

local function buildR15MotorJoints(template: Model): number
	local built = 0
	for _, spec in Manifest.R15_JOINTS do
		local p0, p1 = findPart(template, spec.Part0), findPart(template, spec.Part1)
		if p0 and p1 then
			local att0, att1 = p0:FindFirstChild(spec.Attachment), p1:FindFirstChild(spec.Attachment)
			local c0 = if att0 and att0:IsA("Attachment") then att0.CFrame else CFrame.new()
			local c1 = if att1 and att1:IsA("Attachment") then att1.CFrame else CFrame.new()
			p1.CFrame = p0.CFrame * c0 * c1:Inverse()
			pcall(function() p1.AssemblyLinearVelocity, p1.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end)

			local motor = Instance.new("Motor6D")
			motor.Name, motor.Part0, motor.Part1, motor.C0, motor.C1 = spec.Name, p0, p1, c0, c1
			motor.Enabled, motor.Parent = true, p1
			built += 1
		end
	end
	return built
end

local function styleLimbsAndCountMeshes(template: Model, hrp: BasePart): number
	local meshCount = 0
	for _, desc in template:GetDescendants() do
		if desc:IsA("BasePart") and desc ~= hrp then
			desc.Material, desc.Color, desc.Transparency = Enum.Material.SmoothPlastic, Manifest.MANNEQUIN_WHITE, 0
			desc.Anchored, desc.CastShadow = false, false
			desc.CanCollide = Manifest.COLLIDE_LIMBS[desc.Name] == true
			desc.TopSurface, desc.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			if desc:IsA("MeshPart") then
				if desc.TextureID ~= "" then desc.TextureID = "" end
				if desc.CollisionFidelity ~= Enum.CollisionFidelity.Box and desc.CollisionFidelity ~= Enum.CollisionFidelity.Hull then
					pcall(function() (desc :: any).CollisionFidelity = Enum.CollisionFidelity.Box end)
				end
				if desc.MeshId ~= "" then meshCount += 1 end
			end
		end
	end
	local head = findPart(template, "Head")
	if head then
		local face = head:FindFirstChild("face")
		if face and face:IsA("Decal") then
			face.Face = Enum.NormalId.Front
		else
			local decal = Instance.new("Decal")
			decal.Name, decal.Face, decal.Texture, decal.Parent = "face", Enum.NormalId.Front, Manifest.DEFAULT_FACE_TEXTURE, head
		end
	end
	return meshCount
end

local function computeHipHeight(template: Model, hrp: BasePart): number
	local lowestY = math.huge
	for _, footName in { "LeftFoot", "RightFoot" } do
		local foot = findPart(template, footName)
		if foot then lowestY = math.min(lowestY, foot.CFrame.Position.Y - foot.Size.Y * 0.5) end
	end
	if lowestY == math.huge then
		for _, desc in template:GetDescendants() do
			if desc:IsA("BasePart") and desc ~= hrp then
				lowestY = math.min(lowestY, desc.CFrame.Position.Y - desc.Size.Y * 0.5)
			end
		end
	end
	if lowestY == math.huge then return 2.0 end
	return math.clamp((hrp.CFrame.Position.Y - hrp.Size.Y * 0.5) - lowestY, 0.5, 4.0)
end

function MannequinRigSetup.ConfigureTemplate(template: Model): boolean
	if not findPart(template, "LowerTorso") or not findPart(template, "UpperTorso") then
		warn("[MannequinRigSetup] WhiteMannequinTemplate is missing LowerTorso or UpperTorso")
		return false
	end
	stripTemplateClutter(template)
	local hrp = ensureHumanoidRootPart(template)
	local jointCount = buildR15MotorJoints(template)
	local meshCount = styleLimbsAndCountMeshes(template, hrp)

	local hum = template:FindFirstChildOfClass("Humanoid") or Instance.new("Humanoid")
	hum.Parent = template
	hum.RigType, hum.AutomaticScalingEnabled, hum.BreakJointsOnDeath = Enum.HumanoidRigType.R15, false, false
	hum.HipHeight = computeHipHeight(template, hrp)

	pcall(function() template.WorldPivot = hrp.CFrame end)
	template:SetAttribute("RigSource", "WhiteMannequinTemplate")
	template:SetAttribute("SculptedMeshCount", meshCount)
	template:SetAttribute("ConfiguredJointCount", jointCount)
	template:SetAttribute("MannequinConfigured", true)
	return jointCount >= 15
end

	local function buildTemplateFromManifest(): Model?
		local model = Instance.new("Model")
		model.Name = Manifest.TEMPLATE_NAME
		local count = #Manifest.LIMBS
		local completed = 0
		local success = true
		local bindable = Instance.new("BindableEvent")
	
		for _, limb in Manifest.LIMBS do
			task.spawn(function()
				local ok, mp = pcall(function()
					return InsertService:CreateMeshPartAsync(limb.MeshId, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
				end)
				if not ok or typeof(mp) ~= "Instance" or not mp:IsA("MeshPart") then
					warn("[MannequinRigSetup] Failed to synthesize limb MeshPart " .. limb.Name .. ":", mp)
					success = false
				else
					mp.Name, mp.Size = limb.Name, limb.Size
					mp.Material, mp.Color = Enum.Material.SmoothPlastic, Manifest.MANNEQUIN_WHITE
					mp.CastShadow, mp.Anchored, mp.CanCollide = false, false, limb.Collide
					for _, attSpec in limb.Attachments do ensureAttachment(mp, attSpec.Name, CFrame.new(attSpec.Pos)) end
					mp.Parent = model
				end
				completed += 1
				if completed == count then bindable:Fire() end
			end)
		end
		if completed < count then bindable.Event:Wait() end
		bindable:Destroy()
	
		if not success then
			model:Destroy()
			return nil
		end
		local hum = Instance.new("Humanoid")
		hum.RigType, hum.Parent = Enum.HumanoidRigType.R15, model
		return model
	end

function MannequinRigSetup.EnsureTemplate(container: Instance?): Model?
	local root = container or ReplicatedStorage
	local existing = root:FindFirstChild(Manifest.TEMPLATE_NAME)
	if existing and existing:IsA("Model") then
		if MannequinRigSetup.ConfigureTemplate(existing) then return existing end
		warn("[MannequinRigSetup] Existing WhiteMannequinTemplate could not be configured cleanly")
		return nil
	end
	local built = buildTemplateFromManifest()
	if not built then return nil end
	if not MannequinRigSetup.ConfigureTemplate(built) then
		built:Destroy()
		return nil
	end
	built.Parent = root
	return built
end

return MannequinRigSetup
