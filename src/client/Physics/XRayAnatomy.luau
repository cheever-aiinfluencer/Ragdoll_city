--!strict
-- XRayAnatomy: Fresnel ForceField clear body shell, anatomical 3D WeldConstraint skeleton,
-- beating heart & shatterable organs, visibly snapped fractured bones, localized internal
-- impact bloom, and ballistic gunshot/explosion internal shatter shards.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local XRayAnatomy = {}

local SHELL_BODY_COLOR = Color3.fromRGB(34, 178, 255)
local SHELL_GEAR_COLOR = Color3.fromRGB(62, 198, 255)
local SHELL_INJURED_COLOR = Color3.fromRGB(52, 188, 255)
local SHELL_BODY_TRANS = 0.22
local SHELL_HEAD_TRANS = 0.38
local SHELL_GEAR_TRANS = 0.56
local SHELL_INJURED_TRANS = 0.30

local BONE_WHITE = Color3.fromRGB(168, 212, 232)
local BONE_JOINT = Color3.fromRGB(112, 182, 216)
local SKULL_SOCKET = Color3.fromRGB(6, 16, 34)
local HEART_COLOR = Color3.fromRGB(235, 46, 82)
local HEART_AORTA = Color3.fromRGB(215, 92, 115)
local LUNG_COLOR = Color3.fromRGB(58, 186, 232)
local FRACTURE_HOT = Color3.fromRGB(255, 86, 32)
local FRACTURE_CORE = Color3.fromRGB(255, 238, 156)
local GUN_CORE = Color3.fromRGB(255, 252, 224)
local GUN_HALO = Color3.fromRGB(82, 242, 255)
local IMPACT_CORE = Color3.fromRGB(215, 250, 255)
local IMPACT_HALO = Color3.fromRGB(48, 218, 255)

local ANATOMY_FOLDER = "XRaySkeletonFolder"
local BACKUP_FOLDER = "_XRaySurfaceBackup"
local MAX_LIVE_SHARDS = 96

local LIMB_PARTS: { [string]: string } = {
	Head = "Head",
	UpperTorso = "Torso", LowerTorso = "Torso", Torso = "Torso",
	LeftUpperArm = "LeftArm", LeftLowerArm = "LeftArm", LeftHand = "LeftArm", ["Left Arm"] = "LeftArm", LeftArm = "LeftArm",
	RightUpperArm = "RightArm", RightLowerArm = "RightArm", RightHand = "RightArm", ["Right Arm"] = "RightArm", RightArm = "RightArm",
	LeftUpperLeg = "LeftLeg", LeftLowerLeg = "LeftLeg", LeftFoot = "LeftLeg", ["Left Leg"] = "LeftLeg", LeftLeg = "LeftLeg",
	RightUpperLeg = "RightLeg", RightLowerLeg = "RightLeg", RightFoot = "RightLeg", ["Right Leg"] = "RightLeg", RightLeg = "RightLeg",
}

local ALL_LIMB_IDS: { string } = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

type SavedPart = {
	Material: Enum.Material,
	Color: Color3,
	Transparency: number,
	Reflectance: number,
	CastShadow: boolean,
	TextureID: string?,
}

type SavedDecal = {
	Transparency: number,
	Color3: Color3,
}

type ShatterEntry = {
	Key: string,
	Part: Part,
	Kind: "Bone" | "Organ" | "Rib",
	LimbId: string,
	OrigTrans: number,
	Shattered: boolean,
}

type DummyState = {
	Model: Model,
	Mode: "None" | "Full" | "InjuredOnly",
	Folder: Folder?,
	BackupFolder: Folder?,
	SavedParts: { [BasePart]: SavedPart },
	SavedDecals: { [Decal | Texture]: SavedDecal },
	SavedShirts: { [Shirt]: string },
	SavedPants: { [Pants]: string },
	SavedTShirts: { [ShirtGraphic]: string },
	SavedSurfaces: { [SurfaceAppearance]: Instance },
	LimbBuiltBroken: { [string]: boolean },
	Shatterables: { ShatterEntry },
	ShatteredKeys: { [string]: boolean },
	KeyCounts: { [string]: number },
	HeartPart: Part?,
	HeartBaseSize: Vector3,
	HeartLight: PointLight?,
	ExcitedUntil: number,
	Held: boolean,
	RevealUntil: number,
	LastRagdollAt: number,
	LastBloomAt: number,
	Conns: { RBXScriptConnection },
}

type FlyingShard = {
	Part: Part,
	Vel: Vector3,
	RotAxis: Vector3,
	RotSpeed: number,
	Age: number,
	Life: number,
	StartSize: Vector3,
}

local states: { [Model]: DummyState } = {}
local shards: { FlyingShard } = {}
local vfxContainer: Folder? = nil
local heartbeatConn: RBXScriptConnection? = nil
local systemActive = false

local function getVfxContainer(): Folder
	if vfxContainer and vfxContainer.Parent then return vfxContainer end
	local existing = workspace:FindFirstChild("XRayTransientVfx")
	if existing and existing:IsA("Folder") then
		vfxContainer = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "XRayTransientVfx"
	f.Parent = workspace
	vfxContainer = f
	return f
end

local function weldPart(host: BasePart, parent: Instance, name: string, shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3, trans: number, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.Neon
	p.Transparency = trans
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Massless, p.CastShadow, p.Anchored = true, false, false
	p.CFrame = host.CFrame * offset
	p.Parent = parent
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = host, p, p
	return p
end

local function registerShatterable(st: DummyState, part: Part, kind: "Bone" | "Organ" | "Rib", limbId: string)
	local hostName = if part.Parent then part.Parent.Name else limbId
	local prefix = hostName .. ":" .. part.Name
	local n = (st.KeyCounts[prefix] or 0) + 1
	st.KeyCounts[prefix] = n
	local key = prefix .. "#" .. tostring(n)
	local origTrans = part.Transparency
	local alreadyShattered = st.ShatteredKeys[key] == true
	if alreadyShattered then
		part.Transparency = 1
	end
	table.insert(st.Shatterables, {
		Key = key,
		Part = part,
		Kind = kind,
		LimbId = limbId,
		OrigTrans = origTrans,
		Shattered = alreadyShattered,
	})
end

local function captureOriginalAppearance(st: DummyState)
	local model = st.Model
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			local inAnatomy = st.Folder ~= nil and desc:IsDescendantOf(st.Folder)
			if desc.Name ~= "HumanoidRootPart" and not inAnatomy and st.SavedParts[desc] == nil then
				local origColAttr = desc:GetAttribute("_OrigColor")
				local trueCol = if typeof(origColAttr) == "Color3" then origColAttr else desc.Color
				local texId: string? = nil
				if desc:IsA("MeshPart") then
					texId = desc.TextureID
				end
				st.SavedParts[desc] = {
					Material = desc.Material,
					Color = trueCol,
					Transparency = desc.Transparency,
					Reflectance = desc.Reflectance,
					CastShadow = desc.CastShadow,
					TextureID = texId,
				}
			end
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			if st.SavedDecals[desc] == nil then
				st.SavedDecals[desc] = {
					Transparency = desc.Transparency,
					Color3 = desc.Color3,
				}
			end
		elseif desc:IsA("Shirt") then
			if st.SavedShirts[desc] == nil then st.SavedShirts[desc] = desc.ShirtTemplate end
		elseif desc:IsA("Pants") then
			if st.SavedPants[desc] == nil then st.SavedPants[desc] = desc.PantsTemplate end
		elseif desc:IsA("ShirtGraphic") then
			if st.SavedTShirts[desc] == nil then st.SavedTShirts[desc] = desc.Graphic end
		elseif desc:IsA("SurfaceAppearance") then
			if st.SavedSurfaces[desc] == nil and desc.Parent and desc.Parent ~= st.BackupFolder then
				st.SavedSurfaces[desc] = desc.Parent
			end
		end
	end
end

local function applyShellToPart(part: BasePart, saved: SavedPart, isClear: boolean, injuredMode: boolean)
	if saved.Transparency >= 0.95 then return end
	if isClear then
		local isDeco = part:GetAttribute("IsDecorative") == true or part:FindFirstAncestorOfClass("Accessory") ~= nil
		local isHead = part.Name == "Head"
		part.Material = Enum.Material.ForceField
		part.Color = if isDeco then SHELL_GEAR_COLOR elseif injuredMode then SHELL_INJURED_COLOR else SHELL_BODY_COLOR
		part.Transparency = if isDeco then SHELL_GEAR_TRANS elseif isHead then SHELL_HEAD_TRANS elseif injuredMode then SHELL_INJURED_TRANS else SHELL_BODY_TRANS
		part.CastShadow = false
		if part:IsA("MeshPart") and saved.TextureID and saved.TextureID ~= "" then
			part.TextureID = ""
		end
	else
		part.Material = saved.Material
		part.Color = saved.Color
		part.Transparency = saved.Transparency
		part.Reflectance = saved.Reflectance
		part.CastShadow = saved.CastShadow
		if part:IsA("MeshPart") and saved.TextureID ~= nil then
			part.TextureID = saved.TextureID
		end
	end
end

local function applyShellMode(st: DummyState, mode: "None" | "Full" | "InjuredOnly", fracturedMap: { [string]: boolean }?)
	if mode == "None" then
		for part, saved in st.SavedParts do
			if part.Parent then applyShellToPart(part, saved, false, false) end
		end
		for dec, saved in st.SavedDecals do
			if dec.Parent then dec.Transparency, dec.Color3 = saved.Transparency, saved.Color3 end
		end
		for sh, tmpl in st.SavedShirts do
			if sh.Parent then sh.ShirtTemplate = tmpl end
		end
		for pa, tmpl in st.SavedPants do
			if pa.Parent then pa.PantsTemplate = tmpl end
		end
		for sg, gr in st.SavedTShirts do
			if sg.Parent then sg.Graphic = gr end
		end
		for sa, origParent in st.SavedSurfaces do
			if origParent.Parent then sa.Parent = origParent end
		end
		if st.BackupFolder and st.BackupFolder.Parent then
			st.BackupFolder:Destroy()
			st.BackupFolder = nil
		end
		st.Mode = "None"
		return
	end

	captureOriginalAppearance(st)
	if not st.BackupFolder or not st.BackupFolder.Parent then
		local bf = Instance.new("Folder")
		bf.Name = BACKUP_FOLDER
		bf.Parent = st.Model
		st.BackupFolder = bf
	end

	local isFull = (mode == "Full")
	for part, saved in st.SavedParts do
		if part.Parent then
			local limbId = (part:GetAttribute("LimbId") :: string?) or LIMB_PARTS[part.Name]
			local shouldClear = isFull or (limbId ~= nil and fracturedMap ~= nil and fracturedMap[limbId] == true)
			applyShellToPart(part, saved, shouldClear, not isFull)
		end
	end

	for dec, saved in st.SavedDecals do
		if dec.Parent then
			local parentPart = if dec.Parent and dec.Parent:IsA("BasePart") then dec.Parent else nil
			local limbId = if parentPart then ((parentPart:GetAttribute("LimbId") :: string?) or LIMB_PARTS[parentPart.Name]) else nil
			local shouldClear = isFull or (limbId ~= nil and fracturedMap ~= nil and fracturedMap[limbId] == true)
			if shouldClear then
				local isFace = string.lower(dec.Name) == "face"
				dec.Transparency = if isFace then math.max(saved.Transparency, 0.52) else math.max(saved.Transparency, 0.86)
				dec.Color3 = Color3.fromRGB(165, 238, 255)
			else
				dec.Transparency, dec.Color3 = saved.Transparency, saved.Color3
			end
		end
	end

	if isFull then
		for sh in st.SavedShirts do
			if sh.Parent then sh.ShirtTemplate = "" end
		end
		for pa in st.SavedPants do
			if pa.Parent then pa.PantsTemplate = "" end
		end
		for sg in st.SavedTShirts do
			if sg.Parent then sg.Graphic = "" end
		end
		for sa in st.SavedSurfaces do
			if st.BackupFolder then sa.Parent = st.BackupFolder end
		end
	else
		for sh, tmpl in st.SavedShirts do
			if sh.Parent then sh.ShirtTemplate = tmpl end
		end
		for pa, tmpl in st.SavedPants do
			if pa.Parent then pa.PantsTemplate = tmpl end
		end
		for sg, gr in st.SavedTShirts do
			if sg.Parent then sg.Graphic = gr end
		end
		for sa, origParent in st.SavedSurfaces do
			if origParent.Parent then sa.Parent = origParent end
		end
	end

	st.Mode = mode
end

local function buildHeadAnatomy(st: DummyState, part: BasePart, parent: Instance, broken: boolean)
	local sz = part.Size
	local d = math.min(sz.X, sz.Y, sz.Z) * 0.68
	local col = if broken then FRACTURE_HOT else BONE_WHITE
	local cranium = weldPart(part, parent, "SkullCranium", Enum.PartType.Ball, Vector3.new(d, d * 1.02, d * 1.04), CFrame.new(0, sz.Y * 0.10, 0.02), col, 0.05)
	registerShatterable(st, cranium, "Bone", "Head")

	-- Eye sockets & nasal cavity for instant 3D skull read
	local eyeD = d * 0.27
	weldPart(part, parent, "SkullEyeL", Enum.PartType.Ball, Vector3.new(eyeD, eyeD * 0.90, eyeD * 0.62), CFrame.new(-d * 0.21, sz.Y * 0.05, -d * 0.45), SKULL_SOCKET, 0, Enum.Material.SmoothPlastic)
	weldPart(part, parent, "SkullEyeR", Enum.PartType.Ball, Vector3.new(eyeD, eyeD * 0.90, eyeD * 0.62), CFrame.new(d * 0.21, sz.Y * 0.05, -d * 0.45), SKULL_SOCKET, 0, Enum.Material.SmoothPlastic)
	weldPart(part, parent, "SkullNose", Enum.PartType.Wedge, Vector3.new(eyeD * 0.52, eyeD * 0.60, eyeD * 0.48), CFrame.new(0, -sz.Y * 0.05, -d * 0.48), SKULL_SOCKET, 0, Enum.Material.SmoothPlastic)

	local jawTilt = if broken then CFrame.Angles(math.rad(12), math.rad(-9), math.rad(14)) else CFrame.identity
	local jaw = weldPart(part, parent, "SkullJaw", Enum.PartType.Block, Vector3.new(d * 0.58, sz.Y * 0.18, d * 0.54), CFrame.new(if broken then 0.05 else 0, -sz.Y * 0.24, -d * 0.08) * jawTilt, col, 0.06)
	registerShatterable(st, jaw, "Bone", "Head")
	weldPart(part, parent, "CervicalSpine", Enum.PartType.Cylinder, Vector3.new(sz.Y * 0.22, d * 0.24, d * 0.24), CFrame.new(0, -sz.Y * 0.36, d * 0.08) * CFrame.Angles(0, 0, math.rad(90)), BONE_JOINT, 0.08)

	if broken then
		-- Glowing jagged cranial fracture line + floating skull chips
		weldPart(part, parent, "SkullCrack1", Enum.PartType.Block, Vector3.new(0.045, d * 0.52, 0.05), CFrame.new(0.04, sz.Y * 0.16, -d * 0.49) * CFrame.Angles(0, 0, math.rad(28)), FRACTURE_CORE, 0)
		weldPart(part, parent, "SkullCrack2", Enum.PartType.Block, Vector3.new(0.04, d * 0.36, 0.05), CFrame.new(-0.08, sz.Y * 0.04, -d * 0.49) * CFrame.Angles(0, 0, math.rad(-34)), FRACTURE_CORE, 0)
	end
end

local function buildUpperTorsoAnatomy(st: DummyState, part: BasePart, parent: Instance, broken: boolean, isR6Torso: boolean)
	local sz = part.Size
	local mainCol = if broken then FRACTURE_HOT else BONE_WHITE
	local spineZ = sz.Z * 0.20
	local chestTop = sz.Y * 0.38
	local chestBot = if isR6Torso then -sz.Y * 0.05 else -sz.Y * 0.36

	-- Segmented Thoracic Spine
	local spineCount = 5
	for i = 1, spineCount do
		local t = (i - 1) / (spineCount - 1)
		local y = chestTop + (chestBot - chestTop) * t
		local kinkX = if broken and (i == 3 or i == 4) then (if i == 3 then 0.07 else -0.05) else 0
		local disc = weldPart(
			part, parent, "SpineVert", Enum.PartType.Cylinder,
			Vector3.new(0.13, 0.23, 0.23),
			CFrame.new(kinkX, y, spineZ) * CFrame.Angles(0, 0, math.rad(90)),
			if broken and i == 3 then FRACTURE_CORE else mainCol, 0.05
		)
		registerShatterable(st, disc, "Bone", "Torso")
	end

	-- Clavicles (Collarbones) & Sternum
	for _, side in { -1, 1 } do
		local clav = weldPart(
			part, parent, "Clavicle", Enum.PartType.Cylinder,
			Vector3.new(sz.X * 0.34, 0.10, 0.10),
			CFrame.new(side * sz.X * 0.19, chestTop + 0.03, -sz.Z * 0.12) * CFrame.Angles(0, side * math.rad(-14), side * math.rad(11)),
			mainCol, 0.05
		)
		registerShatterable(st, clav, "Rib", "Torso")
	end

	local sternumH = math.abs(chestTop - chestBot) * 0.76
	local sternumY = (chestTop + chestBot) * 0.5 + 0.06
	local sternum = weldPart(
		part, parent, "Sternum", Enum.PartType.Block,
		Vector3.new(0.13, sternumH, 0.08),
		CFrame.new(0, sternumY, -sz.Z * 0.25),
		if broken then FRACTURE_CORE else BONE_JOINT, 0.08
	)
	registerShatterable(st, sternum, "Rib", "Torso")

	-- 4 Curved 3D Rib Pairs (Front + Side Wrapping Arches)
	local ribHeights = { 0.82, 0.56, 0.30, 0.05 }
	local ribWidths = { 0.70, 0.78, 0.76, 0.64 }
	for idx, hAlpha in ribHeights do
		local y = chestBot + (chestTop - chestBot) * hAlpha
		local w = sz.X * ribWidths[idx] * 0.5
		local ribBroken = broken and (idx == 2 or idx == 3)
		local rCol = if ribBroken then FRACTURE_HOT else BONE_WHITE
		for _, side in { -1, 1 } do
			local crackTilt = if ribBroken then side * math.rad(18) else 0
			local crackDrop = if ribBroken then -0.06 else 0
			-- Front rib arch
			local frontRib = weldPart(
				part, parent, "RibSegment", Enum.PartType.Block,
				Vector3.new(w * 0.78, 0.085, 0.085),
				CFrame.new(side * w * 0.50, y + crackDrop, -sz.Z * 0.21) * CFrame.Angles(0, side * math.rad(-22), side * math.rad(-6) + crackTilt),
				if ribBroken and side == 1 then FRACTURE_CORE else rCol, 0.05
			)
			registerShatterable(st, frontRib, "Rib", "Torso")

			-- Lateral rib wrap back to spine
			local sideRib = weldPart(
				part, parent, "RibSegment", Enum.PartType.Block,
				Vector3.new(0.085, 0.085, sz.Z * 0.44),
				CFrame.new(side * w * 0.88, y + 0.02, -sz.Z * 0.01) * CFrame.Angles(math.rad(7), side * math.rad(10), crackTilt * 0.5),
				rCol, 0.06
			)
			registerShatterable(st, sideRib, "Rib", "Torso")
		end
	end

	-- Beating 3D Heart + Aorta + Subtle Internal Glow
	local heartSize = Vector3.new(sz.X * 0.21, sz.Y * 0.22, sz.Z * 0.26)
	local heart = weldPart(
		part, parent, "XRayHeart", Enum.PartType.Ball,
		heartSize,
		CFrame.new(sz.X * 0.08, sternumY + 0.02, -sz.Z * 0.05) * CFrame.Angles(0, 0, math.rad(-16)),
		HEART_COLOR, 0.04
	)
	local aorta = weldPart(
		part, parent, "HeartAorta", Enum.PartType.Cylinder,
		Vector3.new(heartSize.Y * 0.55, heartSize.X * 0.38, heartSize.X * 0.38),
		CFrame.new(sz.X * 0.06, sternumY + heartSize.Y * 0.52, -sz.Z * 0.04) * CFrame.Angles(0, 0, math.rad(78)),
		HEART_AORTA, 0.08
	)
	registerShatterable(st, aorta, "Organ", "Torso")

	local hl = Instance.new("PointLight")
	hl.Name = "HeartGlow"
	hl.Color = HEART_COLOR
	hl.Range = 3.6
	hl.Brightness = 0.85
	hl.Shadows = false
	hl.Parent = heart
	st.HeartPart = heart
	st.HeartBaseSize = heartSize
	st.HeartLight = hl

	-- Translucent Shatterable Lung Lobes & Lower Core Organ Nodes
	for _, side in { -1, 1 } do
		local lung = weldPart(
			part, parent, "InternalOrgan", Enum.PartType.Ball,
			Vector3.new(sz.X * 0.24, sternumH * 0.82, sz.Z * 0.34),
			CFrame.new(side * sz.X * 0.22, sternumY + 0.02, -sz.Z * 0.02),
			LUNG_COLOR, 0.62
		)
		registerShatterable(st, lung, "Organ", "Torso")
	end

	if isR6Torso then
		-- Add pelvis inside lower half of R6 single Torso
		local pelCol = if broken then FRACTURE_HOT else BONE_WHITE
		for _, side in { -1, 1 } do
			local wing = weldPart(
				part, parent, "PelvisWing", Enum.PartType.Block,
				Vector3.new(sz.X * 0.30, 0.22, sz.Z * 0.36),
				CFrame.new(side * sz.X * 0.20, -sz.Y * 0.34, 0) * CFrame.Angles(0, 0, side * math.rad(-20)),
				pelCol, 0.06
			)
			registerShatterable(st, wing, "Bone", "Torso")
		end
	end
end

local function buildLowerTorsoAnatomy(st: DummyState, part: BasePart, parent: Instance, broken: boolean)
	local sz = part.Size
	local col = if broken then FRACTURE_HOT else BONE_WHITE
	-- Lumbar spine & sacrum
	local sacrum = weldPart(
		part, parent, "PelvisSacrum", Enum.PartType.Block,
		Vector3.new(0.22, sz.Y * 0.82, 0.18),
		CFrame.new(0, 0.04, sz.Z * 0.16),
		col, 0.05
	)
	registerShatterable(st, sacrum, "Bone", "Torso")

	-- Sculpted Iliac Pelvis Wings + Hip Sockets
	for _, side in { -1, 1 } do
		local tilt = if broken then side * math.rad(-32) else side * math.rad(-22)
		local wing = weldPart(
			part, parent, "PelvisWing", Enum.PartType.Block,
			Vector3.new(sz.X * 0.32, math.max(0.20, sz.Y * 0.56), sz.Z * 0.42),
			CFrame.new(side * sz.X * 0.21, 0, -0.02) * CFrame.Angles(0, side * math.rad(12), tilt),
			col, 0.05
		)
		registerShatterable(st, wing, "Bone", "Torso")
		weldPart(
			part, parent, "HipSocket", Enum.PartType.Ball,
			Vector3.new(0.22, 0.22, 0.22),
			CFrame.new(side * sz.X * 0.27, -sz.Y * 0.24, -0.02),
			BONE_JOINT, 0.08
		)
	end
end

local function buildLongBoneAnatomy(st: DummyState, part: BasePart, parent: Instance, limbId: string, broken: boolean)
	local sz, name = part.Size, part.Name
	local isHandOrFoot = string.find(name, "Hand") ~= nil or string.find(name, "Foot") ~= nil
	if isHandOrFoot then
		local col = if broken then FRACTURE_HOT else BONE_WHITE
		local isFoot = string.find(name, "Foot") ~= nil
		for _, offX in { -0.14, 0, 0.14 } do
			local rodSz = if isFoot
				then Vector3.new(0.08, 0.08, sz.Z * 0.68)
				else Vector3.new(0.075, sz.Y * 0.66, 0.075)
			local meta = weldPart(part, parent, "Metacarpal", Enum.PartType.Block, rodSz, CFrame.new(offX * sz.X * 1.4, 0, 0), col, 0.06)
			registerShatterable(st, meta, "Bone", limbId)
		end
		return
	end

	local isDual = string.find(name, "LowerArm") ~= nil or string.find(name, "LowerLeg") ~= nil
	local boneLen = math.max(0.32, sz.Y * 0.78)
	local radius = math.clamp(math.min(sz.X, sz.Z) * (if isDual then 0.13 else 0.19), 0.07, 0.22)
	local jointD = radius * (if isDual then 2.3 else 1.85)

	-- Proximal & Distal Epiphysis Joint Caps
	weldPart(part, parent, "JointCapTop", Enum.PartType.Ball, Vector3.new(jointD, jointD * 0.85, jointD), CFrame.new(0, boneLen * 0.48, 0), if broken then FRACTURE_HOT else BONE_JOINT, 0.08)
	weldPart(part, parent, "JointCapBot", Enum.PartType.Ball, Vector3.new(jointD, jointD * 0.85, jointD), CFrame.new(0, -boneLen * 0.48, 0), if broken then FRACTURE_HOT else BONE_JOINT, 0.08)

	if not broken then
		if isDual then
			for _, side in { -1, 1 } do
				local r = radius * (if side == -1 then 1.05 else 0.82)
				local shaft = weldPart(
					part, parent, "LongBone", Enum.PartType.Cylinder,
					Vector3.new(boneLen, r * 2, r * 2),
					CFrame.new(side * radius * 0.95, 0, 0) * CFrame.Angles(0, 0, math.rad(90)),
					BONE_WHITE, 0.04
				)
				registerShatterable(st, shaft, "Bone", limbId)
			end
		else
			local shaft = weldPart(
				part, parent, "LongBone", Enum.PartType.Cylinder,
				Vector3.new(boneLen, radius * 2, radius * 2),
				CFrame.Angles(0, 0, math.rad(90)),
				BONE_WHITE, 0.04
			)
			registerShatterable(st, shaft, "Bone", limbId)
		end
	else
		-- VISIBLY SNAPPED BONE: Two crooked displaced bone halves + glowing hot fracture gap + floating bone chips!
		local halfLen = boneLen * 0.41
		local sideSign = if string.find(limbId, "Left") then -1 else 1
		local topHalf = weldPart(
			part, parent, "SnappedBoneTop", Enum.PartType.Cylinder,
			Vector3.new(halfLen, radius * 2.05, radius * 2.05),
			CFrame.new(sideSign * 0.085, boneLen * 0.26, 0.04) * CFrame.Angles(math.rad(11), 0, math.rad(90) + sideSign * math.rad(25)),
			FRACTURE_HOT, 0.02
		)
		local botHalf = weldPart(
			part, parent, "SnappedBoneBot", Enum.PartType.Cylinder,
			Vector3.new(halfLen, radius * 2.05, radius * 2.05),
			CFrame.new(-sideSign * 0.095, -boneLen * 0.26, -0.04) * CFrame.Angles(math.rad(-12), 0, math.rad(90) - sideSign * math.rad(27)),
			FRACTURE_HOT, 0.02
		)
		registerShatterable(st, topHalf, "Bone", limbId)
		registerShatterable(st, botHalf, "Bone", limbId)

		-- Glowing jagged fracture tips at the snap gap
		local tipTop = weldPart(
			part, parent, "FractureTipTop", Enum.PartType.Wedge,
			Vector3.new(radius * 2.0, radius * 2.2, radius * 2.0),
			CFrame.new(sideSign * 0.11, 0.07, 0.04) * CFrame.Angles(math.rad(24), math.rad(35), sideSign * math.rad(25)),
			FRACTURE_CORE, 0
		)
		local tipBot = weldPart(
			part, parent, "FractureTipBot", Enum.PartType.Wedge,
			Vector3.new(radius * 2.0, radius * 2.2, radius * 2.0),
			CFrame.new(-sideSign * 0.11, -0.07, -0.04) * CFrame.Angles(math.rad(165), math.rad(-25), -sideSign * math.rad(27)),
			FRACTURE_CORE, 0
		)
		TweenService:Create(tipTop, TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Color = FRACTURE_HOT }):Play()
		TweenService:Create(tipBot, TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Color = FRACTURE_HOT }):Play()

		-- Suspended micro-bone splinters inside the clear limb
		local chipOffsets = {
			CFrame.new(0.11, 0.02, 0.08) * CFrame.Angles(0.5, 0.8, -0.4),
			CFrame.new(-0.12, -0.01, 0.07) * CFrame.Angles(-0.7, 0.3, 0.9),
			CFrame.new(0.03, 0.08, -0.10) * CFrame.Angles(1.1, -0.5, 0.3),
			CFrame.new(-0.04, -0.08, -0.08) * CFrame.Angles(-0.4, 1.0, -0.8),
		}
		for _, cf in chipOffsets do
			weldPart(part, parent, "BoneSplinter", Enum.PartType.Wedge, Vector3.new(0.055, 0.11, 0.065), cf, FRACTURE_CORE, 0.02)
		end
	end
end

local function populatePartAnatomy(st: DummyState, part: BasePart, container: Instance, broken: boolean)
	local name = part.Name
	local limbId = (part:GetAttribute("LimbId") :: string?) or LIMB_PARTS[name] or "Torso"
	if name == "Head" then
		buildHeadAnatomy(st, part, container, broken)
	elseif name == "UpperTorso" then
		buildUpperTorsoAnatomy(st, part, container, broken, false)
	elseif name == "Torso" then
		buildUpperTorsoAnatomy(st, part, container, broken, true)
	elseif name == "LowerTorso" then
		buildLowerTorsoAnatomy(st, part, container, broken)
	else
		buildLongBoneAnatomy(st, part, container, limbId, broken)
	end
end

local function getFracturedMap(model: Model): ({ [string]: boolean }, boolean)
	local map: { [string]: boolean }, anyFrac = {}, false
	for _, id in ALL_LIMB_IDS do
		local f = model:GetAttribute("LimbFractured_" .. id) == true
		map[id] = f
		if f then anyFrac = true end
	end
	return map, anyFrac
end

local function rebuildAnatomy(st: DummyState, mode: "Full" | "InjuredOnly", fracturedMap: { [string]: boolean })
	if st.Folder and st.Folder.Parent then
		st.Folder:Destroy()
	end
	local legacyRest = st.Model:FindFirstChild("XRayFractureOverlay")
	if legacyRest then legacyRest:Destroy() end

	st.HeartPart, st.HeartLight = nil, nil
	table.clear(st.Shatterables)
	table.clear(st.KeyCounts)
	table.clear(st.LimbBuiltBroken)

	local folder = Instance.new("Folder")
	folder.Name = ANATOMY_FOLDER
	folder.Parent = st.Model
	st.Folder = folder

	for _, id in ALL_LIMB_IDS do
		st.LimbBuiltBroken[id] = fracturedMap[id] == true
	end

	for _, ch in st.Model:GetChildren() do
		if ch:IsA("BasePart") and ch.Name ~= "HumanoidRootPart" and LIMB_PARTS[ch.Name] then
			local limbId = (ch:GetAttribute("LimbId") :: string?) or LIMB_PARTS[ch.Name]
			if limbId then
				local isBroken = fracturedMap[limbId] == true
				if mode == "Full" or isBroken then
					local sub = Instance.new("Folder")
					sub.Name = "Limb_" .. ch.Name
					sub.Parent = folder
					populatePartAnatomy(st, ch, sub, isBroken)
				end
			end
		end
	end
end

local function spawnShard(worldCF: CFrame, size: Vector3, color: Color3, vel: Vector3, shape: Enum.PartType?, life: number?)
	local container = getVfxContainer()
	while #shards >= MAX_LIVE_SHARDS do
		local oldest = table.remove(shards, 1)
		if oldest and oldest.Part.Parent then oldest.Part:Destroy() end
	end
	local p = Instance.new("Part")
	p.Name = "XRayInternalShard"
	p.Shape = shape or Enum.PartType.Wedge
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = 0.04
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame = worldCF
	p.Parent = container

	local ax = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	table.insert(shards, {
		Part = p,
		Vel = vel,
		RotAxis = if ax.Magnitude > 0.05 then ax.Unit else Vector3.xAxis,
		RotSpeed = math.random(7, 16) * (if math.random() < 0.5 then -1 else 1),
		Age = 0,
		Life = life or (0.48 + math.random() * 0.26),
		StartSize = size,
	})
end

local function findClosestBodyPart(model: Model, worldPos: Vector3, preferLimb: string?): BasePart?
	local best: BasePart?, bestScore = nil, math.huge
	for _, ch in model:GetChildren() do
		if ch:IsA("BasePart") and ch.Name ~= "HumanoidRootPart" and LIMB_PARTS[ch.Name] then
			local limbId = (ch:GetAttribute("LimbId") :: string?) or LIMB_PARTS[ch.Name]
			local dist = (ch.Position - worldPos).Magnitude
			local score = if preferLimb and limbId == preferLimb then dist * 0.55 else dist
			if score < bestScore then
				best, bestScore = ch, score
			end
		end
	end
	return best
end

local function clampLocalHitOffset(host: BasePart, worldPos: Vector3): Vector3
	local rel = host.CFrame:PointToObjectSpace(worldPos)
	local half = host.Size * 0.46
	return Vector3.new(
		math.clamp(rel.X, -half.X, half.X),
		math.clamp(rel.Y, -half.Y, half.Y),
		math.clamp(rel.Z, -half.Z, half.Z)
	)
end

local function spawnInternalBloom(host: BasePart, localPos: Vector3, normalWorld: Vector3, isGunOrBlast: boolean, boneBroken: boolean, intensity: number)
	local container = getVfxContainer()
	local coreCol = if isGunOrBlast then GUN_CORE elseif boneBroken then FRACTURE_CORE else IMPACT_CORE
	local haloCol = if isGunOrBlast then GUN_HALO elseif boneBroken then FRACTURE_HOT else IMPACT_HALO
	local scale = math.clamp(0.75 + intensity * 0.65, 0.75, 1.45) * (if isGunOrBlast then 1.28 else 1.0)

	-- Welded internal anchor right inside the translucent limb so bloom rides with the flopping ragdoll!
	local anchor = weldPart(host, container, "XRayInternalBloom", Enum.PartType.Ball, Vector3.new(0.24, 0.24, 0.24), CFrame.new(localPos), coreCol, 0.02)
	Debris:AddItem(anchor, 0.62)

	local pl = Instance.new("PointLight")
	pl.Color = haloCol
	pl.Brightness = (if isGunOrBlast then 7.5 elseif boneBroken then 6.0 else 4.6) * scale
	pl.Range = (if isGunOrBlast then 9.5 elseif boneBroken then 7.5 else 6.0) * scale
	pl.Shadows = false
	pl.Parent = anchor
	TweenService:Create(pl, TweenInfo.new(if isGunOrBlast then 0.38 else 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0, Range = 1.5 }):Play()

	local endCore = (if isGunOrBlast then 1.45 elseif boneBroken then 1.15 else 0.92) * scale
	TweenService:Create(anchor, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endCore, endCore, endCore),
		Transparency = 1,
	}):Play()

	-- Outer glowing internal plasma halo
	local halo = weldPart(host, container, "XRayBloomHalo", Enum.PartType.Ball, Vector3.new(0.42, 0.42, 0.42), CFrame.new(localPos), haloCol, 0.26)
	Debris:AddItem(halo, 0.55)
	local endHalo = endCore * 1.85
	TweenService:Create(halo, TweenInfo.new(0.34, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(endHalo, endHalo, endHalo),
		Transparency = 1,
	}):Play()

	-- 3D Internal Shockwave Ring oriented along impact/bullet normal
	local worldHit = (host.CFrame * CFrame.new(localPos)).Position
	local safeN = if normalWorld.Magnitude > 0.01 then normalWorld.Unit else Vector3.yAxis
	local ringWorldCF = CFrame.lookAt(worldHit, worldHit + safeN) * CFrame.Angles(0, math.rad(90), 0)
	local ringLocal = host.CFrame:ToObjectSpace(ringWorldCF)
	local ring = weldPart(host, container, "XRayShockRing", Enum.PartType.Cylinder, Vector3.new(0.06, 0.35, 0.35), ringLocal, haloCol, 0.14)
	Debris:AddItem(ring, 0.45)
	local ringEnd = (if isGunOrBlast then 2.85 elseif boneBroken then 2.25 else 1.75) * scale
	TweenService:Create(ring, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.03, ringEnd, ringEnd),
		Transparency = 1,
	}):Play()

	if isGunOrBlast then
		-- Cross-axis shockwave ring + internal ballistic tracer streak piercing through the clear limb
		local crossRing = weldPart(host, container, "XRayCrossRing", Enum.PartType.Cylinder, Vector3.new(0.06, 0.32, 0.32), ringLocal * CFrame.Angles(math.rad(90), 0, 0), coreCol, 0.12)
		Debris:AddItem(crossRing, 0.42)
		TweenService:Create(crossRing, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.025, ringEnd * 0.88, ringEnd * 0.88),
			Transparency = 1,
		}):Play()

		local bulletDir = -safeN
		local streakLen = math.clamp(math.max(host.Size.X, host.Size.Z) * 1.35, 1.1, 2.6)
		local streakWorld = CFrame.lookAt(worldHit + bulletDir * (streakLen * 0.28), worldHit + bulletDir * streakLen) * CFrame.Angles(0, math.rad(90), 0)
		local streak = weldPart(host, container, "XRayBallisticStreak", Enum.PartType.Cylinder, Vector3.new(streakLen, 0.22, 0.22), host.CFrame:ToObjectSpace(streakWorld), coreCol, 0.05)
		Debris:AddItem(streak, 0.36)
		TweenService:Create(streak, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(streakLen * 1.15, 0.03, 0.03),
			Transparency = 1,
		}):Play()
	end
end

local function shatterInternalsNear(st: DummyState, hitWorldPos: Vector3, bulletDir: Vector3, radius: number, isExplosion: boolean)
	local shatteredCount = 0
	local fwd = if bulletDir.Magnitude > 0.01 then bulletDir.Unit else Vector3.new(0, 0.3, -1).Unit

	for _, entry in st.Shatterables do
		if not entry.Shattered and entry.Part.Parent then
			local pPos = entry.Part.Position
			local dist = (pPos - hitWorldPos).Magnitude
			if dist <= radius then
				entry.Shattered = true
				st.ShatteredKeys[entry.Key] = true
				entry.Part.Transparency = 1
				shatteredCount += 1

				local shardCol = if entry.Kind == "Organ" then LUNG_COLOR
					elseif entry.Kind == "Rib" then BONE_WHITE
					else GUN_CORE
				local pieces = if entry.Kind == "Organ" then 4 elseif isExplosion then 3 else 2
				for _ = 1, pieces do
					local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.35, math.random() - 0.5)
					local radial = if (pPos - hitWorldPos).Magnitude > 0.08 then (pPos - hitWorldPos).Unit else jitter
					local dir = (fwd * (if isExplosion then 0.35 else 0.75) + radial * 0.65 + jitter * 0.55)
					local unitDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.yAxis
					local spd = (if isExplosion then 15 else 11) + math.random() * 11
					local sz = if entry.Kind == "Organ"
						then Vector3.new(0.11 + math.random() * 0.10, 0.11 + math.random() * 0.10, 0.14 + math.random() * 0.10)
						else Vector3.new(0.065 + math.random() * 0.05, 0.16 + math.random() * 0.14, 0.075 + math.random() * 0.05)
					spawnShard(
						CFrame.new(pPos + jitter * 0.18),
						sz,
						if math.random() < 0.35 then GUN_CORE else shardCol,
						unitDir * spd,
						if entry.Kind == "Organ" then Enum.PartType.Ball else Enum.PartType.Wedge
					)
				end
			end
		end
	end

	-- Always emit guaranteed localized internal bone/organ shards right from the bullet impact core
	local extraShards = math.clamp((if isExplosion then 14 else 10) - shatteredCount * 2, 4, 14)
	for i = 1, extraShards do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5)
		local dir = fwd * 0.7 + jitter * 0.85
		local unitDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.yAxis
		local isOrganChip = (i % 3 == 0)
		local col = if isOrganChip then HEART_AORTA elseif (i % 2 == 0) then GUN_HALO else BONE_WHITE
		local sz = if isOrganChip
			then Vector3.new(0.10, 0.10, 0.12)
			else Vector3.new(0.06, 0.15 + math.random() * 0.12, 0.07)
		spawnShard(
			CFrame.new(hitWorldPos + jitter * 0.15),
			sz,
			col,
			unitDir * (10 + math.random() * 13),
			if isOrganChip then Enum.PartType.Ball else Enum.PartType.Wedge
		)
	end
end

local function spawnFractureSplinters(worldPos: Vector3, normalWorld: Vector3)
	local outDir = if normalWorld.Magnitude > 0.01 then normalWorld.Unit else Vector3.yAxis
	for i = 1, 8 do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.25, math.random() - 0.5)
		local dir = (outDir * 0.45 + jitter * 0.9)
		local unitDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.yAxis
		local col = if i <= 3 then FRACTURE_CORE elseif i <= 6 then FRACTURE_HOT else BONE_WHITE
		spawnShard(
			CFrame.new(worldPos + jitter * 0.16),
			Vector3.new(0.055, 0.14 + math.random() * 0.10, 0.065),
			col,
			unitDir * (6.5 + math.random() * 8.5),
			Enum.PartType.Wedge,
			0.45 + math.random() * 0.20
		)
	end
end

local function stepHeartbeat(dt: number)
	local now = os.clock()

	-- 1. Step tumbling 3D internal bone & organ shards
	for i = #shards, 1, -1 do
		local sh = shards[i]
		sh.Age += dt
		if sh.Age >= sh.Life or not sh.Part.Parent then
			if sh.Part.Parent then sh.Part:Destroy() end
			table.remove(shards, i)
		else
			local alpha = sh.Age / sh.Life
			sh.Vel = (sh.Vel + Vector3.new(0, -22 * dt, 0)) * math.max(0, 1 - 2.4 * dt)
			local nextPos = sh.Part.Position + sh.Vel * dt
			local rot = CFrame.fromAxisAngle(sh.RotAxis, sh.RotSpeed * dt)
			sh.Part.CFrame = CFrame.new(nextPos) * sh.Part.CFrame.Rotation * rot
			sh.Part.Transparency = 0.04 + alpha * alpha * 0.96
			sh.Part.Size = sh.StartSize * (1 - alpha * 0.45)
		end
	end

	-- 2. Step active X-Ray dummies (lub-dub heart pulse + hold/ragdoll state transitions)
	for model, st in states do
		if not model.Parent or not systemActive then
			XRayAnatomy.ClearDummy(model)
			continue
		end

		local isRag = model:GetAttribute("IsRagdolled") == true
		local isGrab = model:GetAttribute("IsGrabbed") == true or model:GetAttribute("IsTethered") == true
		if isRag then st.LastRagdollAt = now end

		local keepFull = st.Held or isGrab or (now < st.RevealUntil) or (isRag and st.Mode == "Full") or (st.Mode == "Full" and (now - st.LastRagdollAt) < 0.45)

		if keepFull then
			if st.Mode ~= "Full" then
				local fracMap = getFracturedMap(model)
				rebuildAnatomy(st, "Full", fracMap)
				applyShellMode(st, "Full", fracMap)
			end
			-- Lub-dub beating 3D heart animation
			local hp = st.HeartPart
			if hp and hp.Parent then
				local bpm = if st.Held or isGrab or now < st.ExcitedUntil then 2.25 else 1.42
				local phase = (now * bpm) % 1
				local pulse = 0
				if phase < 0.14 then
					pulse = math.sin((phase / 0.14) * math.pi) * 0.24
				elseif phase >= 0.20 and phase < 0.34 then
					pulse = math.sin(((phase - 0.20) / 0.14) * math.pi) * 0.15
				end
				hp.Size = st.HeartBaseSize * (1 + pulse)
				if st.HeartLight then
					st.HeartLight.Brightness = 0.75 + pulse * 3.2
				end
			end
		elseif st.Mode == "Full" then
			local fracMap, anyFrac = getFracturedMap(model)
			if anyFrac then
				rebuildAnatomy(st, "InjuredOnly", fracMap)
				applyShellMode(st, "InjuredOnly", fracMap)
			else
				XRayAnatomy.ClearDummy(model)
			end
		end
	end
end

local function ensureHeartbeat()
	if heartbeatConn then return end
	heartbeatConn = RunService.Heartbeat:Connect(stepHeartbeat)
end

local function ensureState(model: Model): DummyState
	local existing = states[model]
	if existing then return existing end

	local st: DummyState = {
		Model = model,
		Mode = "None",
		Folder = nil,
		BackupFolder = nil,
		SavedParts = {},
		SavedDecals = {},
		SavedShirts = {},
		SavedPants = {},
		SavedTShirts = {},
		SavedSurfaces = {},
		LimbBuiltBroken = {},
		Shatterables = {},
		ShatteredKeys = {},
		KeyCounts = {},
		HeartPart = nil,
		HeartBaseSize = Vector3.new(0.35, 0.38, 0.35),
		HeartLight = nil,
		ExcitedUntil = 0,
		Held = false,
		RevealUntil = 0,
		LastRagdollAt = 0,
		LastBloomAt = 0,
		Conns = {},
	}
	states[model] = st

	table.insert(st.Conns, model.Destroying:Once(function()
		XRayAnatomy.ClearDummy(model)
	end))
	table.insert(st.Conns, model:GetAttributeChangedSignal("FracturedCount"):Connect(function()
		if not systemActive or not model.Parent then return end
		local fracMap, anyFrac = getFracturedMap(model)
		if not anyFrac then
			table.clear(st.ShatteredKeys)
		end
		if st.Mode == "Full" then
			local changed = false
			for _, id in ALL_LIMB_IDS do
				if (st.LimbBuiltBroken[id] == true) ~= (fracMap[id] == true) then
					changed = true
					break
				end
			end
			if changed then
				rebuildAnatomy(st, "Full", fracMap)
			end
		elseif anyFrac then
			rebuildAnatomy(st, "InjuredOnly", fracMap)
			applyShellMode(st, "InjuredOnly", fracMap)
		elseif st.Mode == "InjuredOnly" then
			XRayAnatomy.ClearDummy(model)
		end
	end))

	table.insert(st.Conns, model:GetAttributeChangedSignal("LimbHP_Torso"):Connect(function()
		local hp = model:GetAttribute("LimbHP_Torso")
		if typeof(hp) == "number" and hp >= 99 and (model:GetAttribute("FracturedCount") or 0) == 0 then
			table.clear(st.ShatteredKeys)
			if systemActive and st.Mode == "Full" then
				local fracMap = getFracturedMap(model)
				rebuildAnatomy(st, "Full", fracMap)
			end
		end
	end))

	ensureHeartbeat()
	return st
end

function XRayAnatomy.SetSystemActive(active: boolean)
	systemActive = active
	if not active then
		local toClear: { Model } = {}
		for m in states do table.insert(toClear, m) end
		for _, m in toClear do XRayAnatomy.ClearDummy(m) end
		for _, sh in shards do
			if sh.Part.Parent then sh.Part:Destroy() end
		end
		table.clear(shards)
		return
	end
	ensureHeartbeat()
	local dummies = workspace:FindFirstChild("Dummies")
	if not dummies then return end
	for _, d in dummies:GetChildren() do
		if d:IsA("Model") then
			local isHeld = d:GetAttribute("IsGrabbed") == true or d:GetAttribute("IsTethered") == true
			if isHeld then
				XRayAnatomy.SetHeld(d, true)
			else
				local fracMap, anyFrac = getFracturedMap(d)
				if anyFrac then
					local st = ensureState(d)
					rebuildAnatomy(st, "InjuredOnly", fracMap)
					applyShellMode(st, "InjuredOnly", fracMap)
				end
			end
		end
	end
end

function XRayAnatomy.SetHeld(model: Model, held: boolean, lingeringSec: number?)
	if not model or not model.Parent then return end
	if not systemActive and not states[model] then return end
	local st = ensureState(model)
	st.Held = held
	st.ExcitedUntil = math.max(st.ExcitedUntil, os.clock() + 2.4)
	if held then
		st.RevealUntil = math.max(st.RevealUntil, os.clock() + 1.8)
		local fracMap = getFracturedMap(model)
		if st.Mode ~= "Full" then
			rebuildAnatomy(st, "Full", fracMap)
			applyShellMode(st, "Full", fracMap)
		end
	else
		st.RevealUntil = math.max(st.RevealUntil, os.clock() + (lingeringSec or 2.0))
	end
end

function XRayAnatomy.TriggerHit(
	model: Model,
	hitWorldPos: Vector3,
	normalWorld: Vector3,
	limbId: string?,
	boneBroken: boolean,
	hitKind: string,
	intensity: number
)
	if not systemActive or not model or not model.Parent then return end
	local st = ensureState(model)
	local now = os.clock()
	local isGunOrBlast = (hitKind == "Gun" or hitKind == "Explosion")
	local isExplosion = (hitKind == "Explosion")

	st.ExcitedUntil = now + 2.8
	st.RevealUntil = math.max(st.RevealUntil, now + (if isGunOrBlast or boneBroken then 2.5 else 1.9))

	local fracMap = getFracturedMap(model)
	if boneBroken and limbId then
		fracMap[limbId] = true
	end

	local needRebuild = (st.Mode ~= "Full")
	if not needRebuild then
		for _, id in ALL_LIMB_IDS do
			if (st.LimbBuiltBroken[id] == true) ~= (fracMap[id] == true) then
				needRebuild = true
				break
			end
		end
	end
	if needRebuild then
		rebuildAnatomy(st, "Full", fracMap)
		applyShellMode(st, "Full", fracMap)
	end

	local host = findClosestBodyPart(model, hitWorldPos, limbId)
	if host then
		local localHit = clampLocalHitOffset(host, hitWorldPos)
		local exactWorld = (host.CFrame * CFrame.new(localHit)).Position
		if (now - st.LastBloomAt) >= 0.045 or boneBroken or isExplosion then
			st.LastBloomAt = now
			spawnInternalBloom(host, localHit, normalWorld, isGunOrBlast, boneBroken, intensity)
		end

		if isGunOrBlast then
			local radius = if isExplosion then 3.8 elseif intensity >= 0.7 then 2.15 else 1.6
			shatterInternalsNear(st, exactWorld, -normalWorld, radius, isExplosion)
		end
		if boneBroken then
			spawnFractureSplinters(exactWorld, normalWorld)
		end
	end
end

function XRayAnatomy.ClearDummy(model: Model)
	local st = states[model]
	if not st then return end
	states[model] = nil
	for _, c in st.Conns do c:Disconnect() end
	table.clear(st.Conns)
	if st.Folder and st.Folder.Parent then st.Folder:Destroy() end
	local legacyRest = model:FindFirstChild("XRayFractureOverlay")
	if legacyRest then legacyRest:Destroy() end
	applyShellMode(st, "None", nil)
end

return XRayAnatomy
