--!strict
-- Modular 3D Bio-Lab asset placement helper for ReplicatedStorage/CustomAssets/BioLab.
-- Aligns cloned Blender glTF models cleanly on floor/wall anchors and assembles the 8-lock Octagonal Vault Door.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BioLabAssetPlacer = {}

export type PlaceOpts = {
	Name: string?,
	Scale: number?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	AlignMode: ("Bottom" | "Top" | "Center")?,
	BackAlign: boolean?,
	GlowColor: Color3?,
}

export type VaultAssembly = {
	Root: Model,
	Frame: Model,
	Door: Model?,
	Hub: Model?,
	Pistons: { Model },
}

local localBoundsCache: { [Instance]: { MinY: number, MaxY: number, MinZ: number, MaxZ: number } } = {}

local function getBioLabFolder(): Instance?
	local root = ReplicatedStorage:FindFirstChild("CustomAssets")
	if not root then
		return nil
	end
	return root:FindFirstChild("BioLab")
end

function BioLabAssetPlacer.HasAssets(): boolean
	local folder = getBioLabFolder()
	return folder ~= nil and folder:FindFirstChild("SM_Vault_Frame") ~= nil
end

local function computeLocalBounds(model: Model): { MinY: number, MaxY: number, MinZ: number, MaxZ: number }
	local cached = localBoundsCache[model]
	if cached then
		return cached
	end
	local pivot = model:GetPivot()
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			local relCF = pivot:ToObjectSpace(desc.CFrame)
			local hs = desc.Size * 0.5
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = relCF:PointToWorldSpace(Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z))
						if p.Y < minY then minY = p.Y end
						if p.Y > maxY then maxY = p.Y end
						if p.Z < minZ then minZ = p.Z end
						if p.Z > maxZ then maxZ = p.Z end
					end
				end
			end
		end
	end
	if minY == math.huge then
		minY, maxY, minZ, maxZ = 0, 0, 0, 0
	end
	local res = { MinY = minY, MaxY = maxY, MinZ = minZ, MaxZ = maxZ }
	localBoundsCache[model] = res
	return res
end

local function isDetailSubmesh(name: string): boolean
	return string.sub(name, -5) == "_Glow"
		or string.sub(name, -10) == "_GlowWhite"
		or string.sub(name, -5) == "_Holo"
		or string.sub(name, -6) == "_Fluid"
end

-- Places a cloned Bio-Lab model at worldCF (front face points along worldCF.LookVector).
-- AlignMode = "Bottom" (default) sets the lowest vertex flush with worldCF.Position.Y.
-- BackAlign = true seats the model's back face (+Z in local space) flush with worldCF.Position.
function BioLabAssetPlacer.Place(assetName: string, worldCF: CFrame, parent: Instance, opts: PlaceOpts?): Model?
	local folder = getBioLabFolder()
	if not folder then
		return nil
	end
	local template = folder:FindFirstChild(assetName)
	if not template or not template:IsA("Model") then
		return nil
	end

	local bounds = computeLocalBounds(template)
	local clone = template:Clone()
	clone.Name = if opts and opts.Name then opts.Name else assetName

	local scale = if opts and opts.Scale then opts.Scale else 1
	if math.abs(scale - 1) > 0.005 then
		pcall(function()
			clone:ScaleTo(clone:GetScale() * scale)
		end)
	end

	local align = if opts and opts.AlignMode then opts.AlignMode else "Bottom"
	local offsetY = 0
	if align == "Bottom" then
		offsetY = -bounds.MinY * scale
	elseif align == "Top" then
		offsetY = -bounds.MaxY * scale
	end
	local offsetZ = if opts and opts.BackAlign then -bounds.MaxZ * scale else 0

	clone:PivotTo(worldCF * CFrame.new(0, offsetY, offsetZ))

	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			if isDetailSubmesh(desc.Name) then
				desc.CanCollide = false
				desc.CastShadow = false
				if opts and opts.GlowColor and string.sub(desc.Name, -5) == "_Glow" then
					desc.Color = opts.GlowColor
				end
			else
				if opts and opts.CanCollide ~= nil then
					desc.CanCollide = opts.CanCollide
				end
				if opts and opts.CastShadow ~= nil then
					desc.CastShadow = opts.CastShadow
				elseif string.sub(desc.Name, -6) == "_Glass" then
					desc.CastShadow = false
				end
			end
		end
	end

	clone.Parent = parent
	return clone
end

-- Places a SM_Wall_TubeBay and populates its twin glowing SM_WallTube bio-containment cylinders + soft teal light.
function BioLabAssetPlacer.PlaceTubeBay(worldCF: CFrame, parent: Instance, namePrefix: string?, withLight: boolean?): Model?
	local bay = BioLabAssetPlacer.Place("SM_Wall_TubeBay", worldCF, parent, {
		Name = namePrefix or "WallTubeBay",
		BackAlign = true,
	})
	if not bay then
		return nil
	end
	-- Twin WallTubes seated on the bay's lower plinth (0.32 studs above floor, 2.15 studs in front of back plane)
	for i, ux in { -1.92, 1.92 } do
		BioLabAssetPlacer.Place("SM_WallTube", worldCF * CFrame.new(ux, 0.32, -2.15), bay, {
			Name = "WallTube_" .. i,
		})
	end
	if withLight ~= false then
		local lightPart = Instance.new("Part")
		lightPart.Name = "TubeBayLightHost"
		lightPart.Size = Vector3.new(0.4, 0.4, 0.4)
		lightPart.Transparency = 1
		lightPart.Anchored = true
		lightPart.CanCollide = false
		lightPart.CastShadow = false
		lightPart.CFrame = worldCF * CFrame.new(0, 5.2, -3.2)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromHex("#22E8D2")
		pl.Brightness = 0.85
		pl.Range = 18
		pl.Shadows = false
		pl.Parent = lightPart
		lightPart.Parent = bay
	end
	return bay
end

-- Assembles the hero 16x16 Octagonal 8-Lock Vault Door (Frame + Door + Hub + 4 radial Pistons).
-- baseCF sits at floor level, centered horizontally, with LookVector pointing OUT into the room.
function BioLabAssetPlacer.BuildOctagonalVaultDoor(parent: Instance, baseCF: CFrame, name: string?): VaultAssembly?
	if not BioLabAssetPlacer.HasAssets() then
		return nil
	end
	local group = Instance.new("Model")
	group.Name = name or "OctagonalVaultDoor"

	local frame = BioLabAssetPlacer.Place("SM_Vault_Frame", baseCF, group, {
		Name = "VaultFrame",
		BackAlign = true,
	})
	if not frame then
		group:Destroy()
		return nil
	end

	-- Octagon center sits at Y = 6.79 studs above floor (pieces.py CV = 1.90m / 0.28)
	local octCenter = baseCF * CFrame.new(0, 6.79, -1.15)
	local door = BioLabAssetPlacer.Place("SM_Vault_Door", octCenter, group, {
		Name = "VaultDoor",
		AlignMode = "Center",
	})
	local hub = BioLabAssetPlacer.Place("SM_Vault_Hub", baseCF * CFrame.new(0, 6.79, -2.05), group, {
		Name = "VaultHub",
		AlignMode = "Center",
		CanCollide = false,
	})
	local pistons: { Model } = {}
	for k = 0, 3 do
		local roll = k * (math.pi * 0.5)
		local pCF = baseCF * CFrame.new(0, 6.79, -1.95) * CFrame.Angles(0, 0, roll) * CFrame.new(3.55, 0, 0)
		local piston = BioLabAssetPlacer.Place("SM_Vault_Piston", pCF, group, {
			Name = "VaultPiston_" .. (k + 1),
			AlignMode = "Center",
			CanCollide = false,
		})
		if piston then
			table.insert(pistons, piston)
		end
	end

	group.PrimaryPart = frame.PrimaryPart
	group.Parent = parent
	return {
		Root = group,
		Frame = frame,
		Door = door,
		Hub = hub,
		Pistons = pistons,
	}
end

return BioLabAssetPlacer
