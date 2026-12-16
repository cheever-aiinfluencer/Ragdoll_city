--!strict
-- Applies sleek minimal gear, Lab crash-test markings, and big mood-reactive cartoon faces to Man R15 ragdolls.
-- All cosmetic parts are massless, non-collidable, non-queryable, non-touchable, and tagged IsDecorative = true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local NpcRigBuilder = require((script.Parent :: Instance):WaitForChild("NpcRigBuilder") :: ModuleScript)
local NpcStreetGear = require((script.Parent :: Instance):WaitForChild("NpcStreetGear") :: ModuleScript)
local NpcFaceBuilder = require((script.Parent :: Instance):WaitForChild("NpcFaceBuilder") :: ModuleScript)

local CRASH_YELLOW = Color3.fromRGB(224, 184, 34)
local CRASH_BLACK = Color3.fromRGB(22, 24, 28)

export type NpcLookSpec = {
	NpcBody: string?,
	NpcFace: string?,
	OutfitAccent: string?,
	BloodColor: string?,
}

local ACCENT_COLORS: { [string]: Color3 } = {
	Crimson = Color3.fromRGB(196, 46, 58), Cobalt = Color3.fromRGB(48, 108, 212), Emerald = Color3.fromRGB(44, 168, 102),
	Amber = Color3.fromRGB(224, 154, 42), Violet = Color3.fromRGB(142, 82, 216), Slate = Color3.fromRGB(68, 78, 96),
}
local BODY_SCALES: { [string]: { torso: Vector3, lower: Vector3, arm: Vector3 } } = {
	Man = { torso = Vector3.new(1.07, 1, 1.04), lower = Vector3.new(1, 1, 1), arm = Vector3.new(1.05, 1, 1.05) },
	Blocky = { torso = Vector3.new(1.03, 1, 1.08), lower = Vector3.new(1.05, 1, 1.08), arm = Vector3.new(1.08, 1, 1.08) },
	Woman = { torso = Vector3.new(0.86, 0.98, 0.90), lower = Vector3.new(0.92, 0.98, 0.94), arm = Vector3.new(0.84, 0.98, 0.84) },
}
local ARM_PARTS = { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }
local currentLook: NpcLookSpec = { NpcBody = "Mixed", NpcFace = "Mixed", OutfitAccent = "Default", BloodColor = "Red" }

local NpcAppearanceBuilder = {}
NpcAppearanceBuilder.SetFaceMood = NpcFaceBuilder.SetFaceMood

local function partOf(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function weld(
	parent: Model, anchor: BasePart, name: string, size: Vector3, color: Color3,
	relCF: CFrame, mat: Enum.Material?, shape: Enum.PartType?, trans: number?, refl: number?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Material, p.Shape = mat or Enum.Material.SmoothPlastic, shape or Enum.PartType.Block
	p.Transparency = trans or 0
	if refl then p.Reflectance = refl end
	p.Anchored, p.CanCollide, p.Massless, p.CanQuery, p.CanTouch = false, false, true, false, false
	p.CastShadow = (trans or 0) < 0.8 and math.max(size.X, size.Y, size.Z) >= 3 and size.X * size.Y * size.Z >= 6
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p:SetAttribute("IsDecorative", true)
	p:SetAttribute("NpcGear", true)
	p.CFrame, p.Parent = anchor.CFrame * relCF, parent
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = anchor, p, p
	return p
end

local function attachQuadrantMarker(model: Model, anchor: BasePart, name: string, size: Vector3, relCF: CFrame, face: Enum.NormalId)
	local plate = weld(model, anchor, name, size, Color3.new(1, 1, 1), relCF, nil, nil, 1)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.CanvasSize, gui.LightInfluence, gui.ClipsDescendants = face, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(64, 64), 0.25, true
	gui.Parent = plate
	local disc = Instance.new("Frame")
	disc.AnchorPoint, disc.Position, disc.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(58, 58)
	disc.BackgroundColor3, disc.ClipsDescendants, disc.BorderSizePixel, disc.Parent = CRASH_YELLOW, true, 0, gui
	local cr = Instance.new("UICorner"); cr.CornerRadius, cr.Parent = UDim.new(1, 0), disc
	local st = Instance.new("UIStroke"); st.Color, st.Thickness, st.Parent = CRASH_BLACK, 3, disc
	for _, pos in { { 0, 0 }, { 0.5, 0.5 } } do
		local q = Instance.new("Frame")
		q.Size, q.Position, q.BackgroundColor3, q.BorderSizePixel, q.Parent = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(pos[1], pos[2]), CRASH_BLACK, 0, disc
	end
end

local function attachSubjectBadge(model: Model, upper: BasePart, numStr: string, face: Enum.NormalId, zSign: number)
	local s = upper.Size
	local plate = weld(model, upper, "SubjectBadge_" .. face.Name, Vector3.new(s.X * 0.54, s.Y * 0.30, 0.02), Color3.new(1, 1, 1), CFrame.new(0, -s.Y * 0.16, zSign * (s.Z * 0.508)), nil, nil, 1)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.CanvasSize, gui.LightInfluence, gui.Parent = face, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(140, 56), 0.25, plate
	local bg = Instance.new("Frame")
	bg.AnchorPoint, bg.Position, bg.Size, bg.BackgroundColor3, bg.BorderSizePixel, bg.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(134, 50), CRASH_BLACK, 0, gui
	local cr = Instance.new("UICorner"); cr.CornerRadius, cr.Parent = UDim.new(0, 8), bg
	local st = Instance.new("UIStroke"); st.Color, st.Thickness, st.Parent = CRASH_YELLOW, 3, bg
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency, lbl.Text = UDim2.fromScale(1, 1), 1, numStr
	lbl.TextColor3, lbl.Font, lbl.TextScaled, lbl.Parent = CRASH_YELLOW, Enum.Font.RobotoMono, true, bg
end

local function buildLabCrashDummy(model: Model, subjectNumber: number)
	local numStr = string.format("#%02d", ((math.max(1, subjectNumber) - 1) % 99) + 1)
	local head, upper = partOf(model, "Head"), partOf(model, "UpperTorso")
	if head then
		local hs = head.Size
		attachQuadrantMarker(model, head, "CrownMarker", Vector3.new(0.32, 0.02, 0.32), CFrame.new(0, hs.Y * 0.51, 0), Enum.NormalId.Top)
		attachQuadrantMarker(model, head, "TempleMarkerL", Vector3.new(0.02, 0.28, 0.28), CFrame.new(-hs.X * 0.51, hs.Y * 0.06, 0), Enum.NormalId.Left)
		attachQuadrantMarker(model, head, "TempleMarkerR", Vector3.new(0.02, 0.28, 0.28), CFrame.new(hs.X * 0.51, hs.Y * 0.06, 0), Enum.NormalId.Right)
	end
	if upper then
		local s = upper.Size
		attachQuadrantMarker(model, upper, "ChestMedallion", Vector3.new(0.42, 0.42, 0.02), CFrame.new(0, s.Y * 0.20, -s.Z * 0.512), Enum.NormalId.Front)
		attachSubjectBadge(model, upper, numStr, Enum.NormalId.Front, -1)
		attachSubjectBadge(model, upper, numStr, Enum.NormalId.Back, 1)
	end
	for _, side in { "Left", "Right" } do
		local ll = partOf(model, side .. "LowerLeg")
		if ll then
			local s = ll.Size
			attachQuadrantMarker(model, ll, side .. "KneeMarker", Vector3.new(0.30, 0.30, 0.02), CFrame.new(0, s.Y * 0.30, -s.Z * 0.51), Enum.NormalId.Front)
		end
	end
end

function NpcAppearanceBuilder.ClearGear(model: Model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("NpcGear") == true then
				desc:Destroy()
			elseif desc.Name ~= "HumanoidRootPart" then
				desc.Color = NpcRigBuilder.MATTE_WHITE
				desc.Material = Enum.Material.SmoothPlastic
				desc:SetAttribute("OrigColor", nil)
			end
		end
	end
end

local function scaleBodyPart(p: BasePart?, factor: Vector3)
	if not p then return end
	local orig = p:GetAttribute("OrigSize")
	local base = if typeof(orig) == "Vector3" then orig else p.Size
	if typeof(orig) ~= "Vector3" then p:SetAttribute("OrigSize", base) end
	p.Size = Vector3.new(base.X * factor.X, base.Y * factor.Y, base.Z * factor.Z)
end

function NpcAppearanceBuilder.SetLookPreferences(spec: NpcLookSpec)
	if spec.NpcBody then currentLook.NpcBody = spec.NpcBody end
	if spec.NpcFace then currentLook.NpcFace = spec.NpcFace end
	if spec.OutfitAccent then currentLook.OutfitAccent = spec.OutfitAccent end
	if spec.BloodColor then currentLook.BloodColor = spec.BloodColor end
end

function NpcAppearanceBuilder.ApplyLookToDummy(model: Model, spec: NpcLookSpec?)
	local look = spec or currentLook
	local bodyPref = look.NpcBody or currentLook.NpcBody or "Mixed"
	local facePref = look.NpcFace or currentLook.NpcFace or "Mixed"
	local accentName = look.OutfitAccent or currentLook.OutfitAccent or "Default"
	local bloodName = look.BloodColor or currentLook.BloodColor or "Red"
	model:SetAttribute("BloodColor", bloodName)
	model:SetAttribute("OutfitAccent", accentName)
	if model:GetAttribute("Zone") == "Lab" then return end

	local rollAttr = model:GetAttribute("LookVariantRoll")
	local roll = if typeof(rollAttr) == "number" then rollAttr else math.random()
	if typeof(rollAttr) ~= "number" then model:SetAttribute("LookVariantRoll", roll) end

	local resolvedBody = if bodyPref == "Mixed"
		then (if roll < 0.34 then "Man" elseif roll < 0.67 then "Blocky" else "Woman")
		else bodyPref
	model:SetAttribute("NpcBodyStyle", resolvedBody)
	local bSpec = BODY_SCALES[resolvedBody] or BODY_SCALES.Man
	scaleBodyPart(partOf(model, "UpperTorso"), bSpec.torso)
	scaleBodyPart(partOf(model, "LowerTorso"), bSpec.lower)
	for _, armName in ARM_PARTS do scaleBodyPart(partOf(model, armName), bSpec.arm) end

	model:SetAttribute("NpcFaceStyle", facePref)
	if model:GetAttribute("IsSwat") ~= true and model:GetAttribute("IsGiantBoss") ~= true then
		local fk: string? = if facePref == "Man" then "ManFace"
			elseif facePref == "Woman" then "WomanFace"
			elseif facePref == "Classic" then "ClassicSmile"
			else nil
		model:SetAttribute("DefaultFaceKey", fk)
		NpcFaceBuilder.SetFaceMood(model, model:GetAttribute("Mood") :: string?)
	end

	if model:GetAttribute("IsSwat") ~= true and model:GetAttribute("Archetype") ~= "Cop" then
		local col = ACCENT_COLORS[accentName]
		local armCol = if col then col:Lerp(Color3.fromRGB(28, 32, 42), 0.22) else nil
		for _, name in { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" } do
			local p = partOf(model, name)
			if p then
				local saved = p:GetAttribute("OrigColor")
				if typeof(saved) ~= "Color3" then p:SetAttribute("OrigColor", p.Color); saved = p.Color end
				p.Color = if not col then (saved :: Color3) elseif string.find(name, "Arm") then (armCol :: Color3) else col
			end
		end
	end
end

function NpcAppearanceBuilder.ApplySwatGear(model: Model, isJuggernaut: boolean?)
	NpcAppearanceBuilder.ClearGear(model); model:SetAttribute("IsSwat", true)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.DisplayName = if isJuggernaut == true then "JUGGERNAUT" else "SWAT"
	end
	local head = partOf(model, "Head")
	if head then NpcFaceBuilder.AttachFace(model, head, "Calm", model:GetAttribute("Archetype") :: string?, model:GetAttribute("Zone") :: string?, true) end
	NpcStreetGear.BuildSwat(model, weld, isJuggernaut == true)
	model:SetAttribute("BloodColor", currentLook.BloodColor or "Red")
end

function NpcAppearanceBuilder.Apply(model: Model, archetype: Types.NpcArchetype, zone: string?, subjectNumber: number?)
	NpcAppearanceBuilder.ClearGear(model); model:SetAttribute("IsSwat", false)
	local head = partOf(model, "Head")
	if zone == "Lab" then
		if head then NpcFaceBuilder.AttachFace(model, head, "Calm", archetype, "Lab", false) end
		buildLabCrashDummy(model, subjectNumber or 1); model:SetAttribute("BloodColor", currentLook.BloodColor or "Red"); return
	end
	if head then NpcFaceBuilder.AttachFace(model, head, "Calm", archetype, zone or "Street", false) end
	if archetype == "Cop" then
		NpcStreetGear.BuildCop(model, weld)
	else
		NpcStreetGear.BuildCitizen(model, weld, subjectNumber or 1)
	end
	NpcAppearanceBuilder.ApplyLookToDummy(model, currentLook)
end

return NpcAppearanceBuilder
