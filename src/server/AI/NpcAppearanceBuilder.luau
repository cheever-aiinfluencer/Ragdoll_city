--!strict
-- Keeps NPCs as bare pure-white (245, 245, 245) smooth rounded R15 mannequins with 0–2 lightweight role accessories
-- (Cop: cap + badge; SWAT/Juggernaut: helm + visor; citizens & Lab: bare mannequin).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local NpcRigBuilder = require((script.Parent :: Instance):WaitForChild("NpcRigBuilder") :: ModuleScript)
local NpcFaceBuilder = require((script.Parent :: Instance):WaitForChild("NpcFaceBuilder") :: ModuleScript)

export type NpcLookSpec = {
	NpcBody: string?,
	NpcFace: string?,
	OutfitAccent: string?,
	BloodColor: string?,
}

local ACCENT_COLORS: { [string]: Color3 } = {
	Crimson = Color3.fromRGB(196, 46, 58),
	Cobalt = Color3.fromRGB(48, 108, 212),
	Emerald = Color3.fromRGB(44, 168, 102),
	Amber = Color3.fromRGB(224, 154, 42),
	Violet = Color3.fromRGB(142, 82, 216),
	Slate = Color3.fromRGB(68, 78, 96),
}
local currentLook: NpcLookSpec = { NpcBody = "Man", NpcFace = "Mixed", OutfitAccent = "Default", BloodColor = "Red" }

local NpcAppearanceBuilder = {}
NpcAppearanceBuilder.SetFaceMood = NpcFaceBuilder.SetFaceMood

local function partOf(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function weldAcc(
	model: Model,
	anchor: BasePart,
	name: string,
	size: Vector3,
	color: Color3,
	relCF: CFrame,
	mat: Enum.Material?,
	trans: number?,
	refl: number?,
	meshScale: Vector3?
)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Material, p.Transparency = mat or Enum.Material.SmoothPlastic, trans or 0
	if refl then p.Reflectance = refl end
	p.Anchored, p.CanCollide, p.Massless, p.CanQuery, p.CanTouch, p.CastShadow = false, false, true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p:SetAttribute("IsDecorative", true)
	p:SetAttribute("NpcAccessory", true)
	if meshScale then
		local m = Instance.new("SpecialMesh")
		m.MeshType, m.Scale, m.Parent = Enum.MeshType.Head, meshScale, p
	end
	p.CFrame, p.Parent = anchor.CFrame * relCF, model
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = anchor, p, p
end

local function applyCleanWhiteBody(model: Model)
	for _, desc in model:GetDescendants() do
		if (desc:IsA("BasePart") and (desc:GetAttribute("NpcGear") == true or desc:GetAttribute("GangGear") == true or desc:GetAttribute("NpcAccessory") == true))
			or desc:IsA("Shirt") or desc:IsA("Pants") or desc:IsA("ShirtGraphic")
			or desc:IsA("Accessory") or desc:IsA("CharacterMesh") or desc:IsA("SurfaceAppearance")
		then
			desc:Destroy()
		end
	end

	local white = NpcRigBuilder.MATTE_WHITE
	for _, desc in model:GetChildren() do
		if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
			desc.Color = white
			desc.Material = Enum.Material.SmoothPlastic
			desc.CastShadow = false
			desc.TopSurface = Enum.SurfaceType.Smooth
			desc.BottomSurface = Enum.SurfaceType.Smooth
			desc:SetAttribute("OrigColor", nil)
		end
	end
end

function NpcAppearanceBuilder.ClearGear(model: Model)
	applyCleanWhiteBody(model)
end

function NpcAppearanceBuilder.SetLookPreferences(spec: NpcLookSpec)
	if spec.NpcBody then currentLook.NpcBody = spec.NpcBody end
	if spec.NpcFace then currentLook.NpcFace = spec.NpcFace end
	if spec.OutfitAccent then currentLook.OutfitAccent = spec.OutfitAccent end
	if spec.BloodColor then currentLook.BloodColor = spec.BloodColor end
end

function NpcAppearanceBuilder.ApplyLookToDummy(model: Model, spec: NpcLookSpec?)
	local look = spec or currentLook
	local facePref = look.NpcFace or currentLook.NpcFace or "Mixed"
	local accentName = look.OutfitAccent or currentLook.OutfitAccent or "Default"
	local bloodName = look.BloodColor or currentLook.BloodColor or "Red"

	model:SetAttribute("BloodColor", bloodName)
	model:SetAttribute("OutfitAccent", accentName)
	model:SetAttribute("NpcBodyStyle", look.NpcBody or currentLook.NpcBody or "Man")
	model:SetAttribute("NpcFaceStyle", facePref)

	if model:GetAttribute("IsSwat") ~= true and model:GetAttribute("IsGiantBoss") ~= true then
		local fk: string? = if facePref == "Man" then "ManFace"
			elseif facePref == "Woman" then "WomanFace"
			elseif facePref == "Classic" then "ClassicSmile"
			else nil
		model:SetAttribute("DefaultFaceKey", fk)
		NpcFaceBuilder.SetFaceMood(model, model:GetAttribute("Mood") :: string?)
	end

	local white = NpcRigBuilder.MATTE_WHITE
	local useAccent = accentName ~= "Default"
		and model:GetAttribute("Zone") ~= "Lab"
		and model:GetAttribute("IsSwat") ~= true
		and model:GetAttribute("Archetype") ~= "Cop"
	local torsoCol = if useAccent and ACCENT_COLORS[accentName] then ACCENT_COLORS[accentName] else white

	local torso = partOf(model, "UpperTorso") or partOf(model, "Torso")
	if torso then
		torso.Color = torsoCol
		torso.Material = Enum.Material.SmoothPlastic
		torso.CastShadow = false
	end
end

function NpcAppearanceBuilder.ApplySwatGear(model: Model, isJuggernaut: boolean?)
	NpcAppearanceBuilder.ClearGear(model)
	model:SetAttribute("IsSwat", true)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.DisplayName = if isJuggernaut == true then "JUGGERNAUT" else "SWAT"
	end
	local head = partOf(model, "Head")
	if head then
		local hs = head.Size
		NpcFaceBuilder.AttachFace(model, head, "Calm", model:GetAttribute("Archetype") :: string?, model:GetAttribute("Zone") :: string?, true)
		weldAcc(model, head, "SwatHelm", Vector3.new(hs.X * 1.08, hs.Y * 0.32, hs.Z * 1.08), Color3.fromRGB(24, 28, 36), CFrame.new(0, hs.Y * 0.35, 0.02), Enum.Material.SmoothPlastic, 0, 0.08, Vector3.new(1.04, 1.04, 1.04))
		local visorCol = if isJuggernaut == true then Color3.fromRGB(92, 24, 28) else Color3.fromRGB(22, 38, 60)
		weldAcc(model, head, "SwatVisor", Vector3.new(hs.X * 0.92, hs.Y * 0.20, 0.05), visorCol, CFrame.new(0, hs.Y * 0.08, -hs.Z * 0.505), Enum.Material.Glass, 0.25, 0.35, nil)
	end
	model:SetAttribute("BloodColor", currentLook.BloodColor or "Red")
end

function NpcAppearanceBuilder.Apply(model: Model, archetype: Types.NpcArchetype, zone: string?, _subjectNumber: number?)
	NpcAppearanceBuilder.ClearGear(model)
	model:SetAttribute("IsSwat", false)
	local head = partOf(model, "Head")
	local torso = partOf(model, "UpperTorso") or partOf(model, "Torso")
	if head then
		local hs = head.Size
		NpcFaceBuilder.AttachFace(model, head, "Calm", archetype, zone or "Street", false)
		if archetype == "Cop" and zone ~= "Lab" then
			weldAcc(model, head, "CopCap", Vector3.new(hs.X * 1.06, hs.Y * 0.34, hs.Z * 1.06), Color3.fromRGB(28, 42, 72), CFrame.new(0, hs.Y * 0.42, 0), Enum.Material.SmoothPlastic, 0, 0.05, Vector3.new(1.03, 1.04, 1.03))
		end
	end
	if archetype == "Cop" and zone ~= "Lab" and torso then
		local ts = torso.Size
		weldAcc(model, torso, "CopBadge", Vector3.new(0.22, 0.26, 0.05), Color3.fromRGB(210, 218, 228), CFrame.new(-ts.X * 0.22, ts.Y * 0.16, -ts.Z * 0.51), Enum.Material.Metal, 0, 0.45, nil)
	end
	NpcAppearanceBuilder.ApplyLookToDummy(model, currentLook)
end

return NpcAppearanceBuilder
