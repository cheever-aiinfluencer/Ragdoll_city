--!strict
-- Drop-In Custom 3D Asset Loader (Nano Banana 3 -> 3D -> Blender -> Roblox Studio).
-- Drop custom Models or MeshParts into:
--   ReplicatedStorage/CustomAssets/Weapons/<ToyId>
--   ReplicatedStorage/CustomAssets/Vehicles/<VehicleId>
--   ReplicatedStorage/CustomAssets/Props/<PropId>
--   ReplicatedStorage/CustomAssets/BioLab/<AssetName>
-- Existing procedural builders act as automatic zero-config fallbacks when no custom asset is present.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type CustomAssetCategory = "Weapons" | "Vehicles" | "Props" | "BioLab"

local ROOT_FOLDER_NAME = "CustomAssets"
local CATEGORIES: { CustomAssetCategory } = { "Weapons", "Vehicles", "Props", "BioLab" }

local CustomAssetLoader = {}

local function getOrCreateFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- Creates ReplicatedStorage/CustomAssets/{Weapons,Vehicles,Props} only if missing.
-- NEVER destroys or clears user-uploaded models already placed in Studio.
function CustomAssetLoader.EnsureFolders(): Folder
	local root = getOrCreateFolder(ReplicatedStorage, ROOT_FOLDER_NAME)
	for _, cat in CATEGORIES do
		getOrCreateFolder(root, cat)
	end
	return root
end

-- Looks up a custom Model or BasePart/MeshPart at ReplicatedStorage/CustomAssets/<category>/<id>.
function CustomAssetLoader.FindCustomAsset(category: CustomAssetCategory, id: string): Instance?
	local root = ReplicatedStorage:FindFirstChild(ROOT_FOLDER_NAME)
	if not root then
		return nil
	end
	local bucket = root:FindFirstChild(category)
	if not bucket then
		return nil
	end
	local found = bucket:FindFirstChild(id)
	if found and (found:IsA("Model") or found:IsA("BasePart")) then
		return found
	end
	return nil
end

local function makeVisualOnlyPart(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.CanQuery = false
	part.CanTouch = false
end

local function weldParts(anchor: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = anchor
	w.Part1 = part
	w.Parent = part
end

local function collectBaseParts(root: Instance): { BasePart }
	local out: { BasePart } = {}
	if root:IsA("BasePart") then
		table.insert(out, root)
	end
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") then
			table.insert(out, desc)
		end
	end
	return out
end

local function wrapAsModel(source: Instance, modelName: string): (Model?, boolean)
	local clone = source:Clone()
	if clone:IsA("Model") then
		clone.Name = modelName
		return clone, true
	elseif clone:IsA("BasePart") then
		local wrapper = Instance.new("Model")
		wrapper.Name = modelName
		clone.Parent = wrapper
		wrapper.PrimaryPart = clone
		return wrapper, false
	end
	clone:Destroy()
	return nil, false
end

-- Clones a custom weapon from CustomAssets/Weapons/<toyId>, normalizes around a root Handle
-- (respecting an optional Grip Attachment, PrimaryPart, or bounding-box center), and welds all parts.
function CustomAssetLoader.CloneWeaponVisual(toyId: string): Model?
	local source = CustomAssetLoader.FindCustomAsset("Weapons", toyId)
	if not source then
		return nil
	end

	local model = wrapAsModel(source, "CustomWeapon_" .. toyId)
	if not model then
		return nil
	end

	local parts = collectBaseParts(model)
	if #parts == 0 then
		model:Destroy()
		return nil
	end

	local gripAttachment: Attachment? = nil
	local existingHandle: BasePart? = nil
	for _, desc in model:GetDescendants() do
		if desc:IsA("Attachment") and desc.Name == "Grip" and not gripAttachment then
			gripAttachment = desc
		elseif desc:IsA("BasePart") and desc.Name == "Handle" and not existingHandle then
			existingHandle = desc
		end
	end

	for _, part in parts do
		makeVisualOnlyPart(part)
	end

	local handle: BasePart
	if gripAttachment then
		if existingHandle then
			existingHandle.Name = "HandleVisual"
		end
		local rootHandle = Instance.new("Part")
		rootHandle.Name = "Handle"
		rootHandle.Size = Vector3.new(0.2, 0.2, 0.2)
		rootHandle.Transparency = 1
		makeVisualOnlyPart(rootHandle)
		rootHandle.CFrame = gripAttachment.WorldCFrame
		rootHandle.Parent = model
		handle = rootHandle
	elseif existingHandle then
		handle = existingHandle
	elseif model.PrimaryPart then
		local rootHandle = Instance.new("Part")
		rootHandle.Name = "Handle"
		rootHandle.Size = Vector3.new(0.2, 0.2, 0.2)
		rootHandle.Transparency = 1
		makeVisualOnlyPart(rootHandle)
		rootHandle.CFrame = model.PrimaryPart.CFrame
		rootHandle.Parent = model
		handle = rootHandle
	else
		local bbCF = model:GetBoundingBox()
		local rootHandle = Instance.new("Part")
		rootHandle.Name = "Handle"
		rootHandle.Size = Vector3.new(0.2, 0.2, 0.2)
		rootHandle.Transparency = 1
		makeVisualOnlyPart(rootHandle)
		rootHandle.CFrame = bbCF
		rootHandle.Parent = model
		handle = rootHandle
	end

	model.PrimaryPart = handle
	model.WorldPivot = handle.CFrame

	for _, part in parts do
		if part ~= handle then
			weldParts(handle, part)
		end
	end

	return model
end

local function scaleVehicleBody(bodyModel: Model, wasSourceModel: boolean, factor: number)
	if math.abs(factor - 1) < 0.01 then
		return
	end
	if wasSourceModel then
		local ok = pcall(function()
			local cur = bodyModel:GetScale()
			bodyModel:ScaleTo(cur * factor)
		end)
		if ok then
			return
		end
	end

	-- Fallback proportional Size + relative offset fit (for single MeshParts or models where ScaleTo fails)
	local bbCF = bodyModel:GetBoundingBox()
	local origin = bbCF.Position
	for _, part in collectBaseParts(bodyModel) do
		local rel = part.CFrame.Position - origin
		local rot = part.CFrame - part.CFrame.Position
		part.Size = part.Size * factor
		part.CFrame = CFrame.new(origin + rel * factor) * rot
	end
end

-- Mounts a custom vehicle body from CustomAssets/Vehicles/<vehicleId> onto chassis.
-- Auto-scales oversized/undersized imports to match targetSize, aligns bottom to wheel contact,
-- disables body collisions, and welds all parts to chassis. Returns true if mounted.
function CustomAssetLoader.MountCustomVehicleBody(
	vehicleModel: Model,
	chassis: Part,
	vehicleId: string,
	targetSize: Vector3
): boolean
	local source = CustomAssetLoader.FindCustomAsset("Vehicles", vehicleId)
	if not source then
		return false
	end

	local bodyModel, wasSourceModel = wrapAsModel(source, "CustomVehicleBody")
	if not bodyModel then
		return false
	end

	local parts = collectBaseParts(bodyModel)
	if #parts == 0 then
		bodyModel:Destroy()
		return false
	end

	local bbCF, bbSize = bodyModel:GetBoundingBox()
	local maxSpanX = math.max(bbSize.X, 0.05)
	local maxSpanZ = math.max(bbSize.Z, 0.05)

	-- Auto-scale smoothly if wildly oversized (>1.35x) or undersized (<0.45x) compared to targetSize
	local oversized = maxSpanX > targetSize.X * 1.35 or maxSpanZ > targetSize.Z * 1.35
	local undersized = maxSpanX < targetSize.X * 0.45 or maxSpanZ < targetSize.Z * 0.45
	if oversized or undersized then
		local fitScale = math.min(targetSize.X / maxSpanX, targetSize.Z / maxSpanZ)
		local clamped = math.clamp(fitScale, 0.05, 20)
		scaleVehicleBody(bodyModel, wasSourceModel, clamped)
		bbCF, bbSize = bodyModel:GetBoundingBox()
	end

	-- Align the bottom of the custom body bounding box with the wheel contact plane (-targetSize.Y * 0.5)
	-- Use bbCF delta directly so multi-part models with a raised PrimaryPart (e.g. body + separate wheels) stay flush on the road.
	local targetCenterCF = chassis.CFrame * CFrame.new(0, -targetSize.Y * 0.5 + bbSize.Y * 0.5, 0)
	bodyModel:PivotTo(targetCenterCF * bbCF:ToObjectSpace(bodyModel:GetPivot()))
	bodyModel.Parent = vehicleModel

	for _, part in parts do
		makeVisualOnlyPart(part)
		if string.sub(part.Name, 1, 6) == "Wheel_" then
			local w = Instance.new("Weld")
			w.Name = "WheelWeld_" .. part.Name
			w.Part0 = chassis
			w.Part1 = part
			local baseC0 = chassis.CFrame:ToObjectSpace(part.CFrame)
			w.C0 = baseC0
			w.C1 = CFrame.identity
			w:SetAttribute("BaseC0", baseC0)
			w.Parent = part
			part:SetAttribute("IsSpinWheel", true)
			part:SetAttribute("IsSteerWheel", part.Name == "Wheel_FL" or part.Name == "Wheel_FR")
			part:SetAttribute("WheelRadius", math.max(part.Size.Y * 0.5, 0.4))
		else
			weldParts(chassis, part)
		end
	end

	return true
end

return CustomAssetLoader
