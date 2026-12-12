--!strict
-- Builds realistic GTA-grade multi-part vehicle shells, tinted glass cabins, alloy wheels, lighting, and trim.
-- All visual parts are non-collidable, massless, unanchored, and welded cleanly to Chassis.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local VehicleArchetypeTrim = require((script.Parent :: Instance):WaitForChild("VehicleArchetypeTrim") :: ModuleScript)

export type VehicleVisualSpec = {
	Size: Vector3,
	Accent: Color3,
	CabSize: Vector3,
	CabOff: Vector3,
	Siren: boolean,
	Spoiler: boolean,
	BodyMaterial: Enum.Material?,
	BodyReflectance: number?,
}

export type VehicleBuildResult = {
	SirenL: Part?,
	SirenR: Part?,
	StrobeColorA: Color3?,
	StrobeColorB: Color3?,
}

local GLASS_COLOR = Color3.fromRGB(24, 30, 38)
local GLASS_TRANS = 0.52
local GLASS_REFL = 0.32
local CHROME_COLOR = Color3.fromRGB(196, 202, 210)
local TIRE_COLOR = Color3.fromRGB(24, 26, 28)
local ALLOY_COLOR = Color3.fromRGB(178, 184, 192)
local HEADLIGHT_COLOR = Color3.fromRGB(255, 244, 214)
local TAILLIGHT_COLOR = Color3.fromRGB(215, 28, 28)

local VehicleDetailBuilder = {}

local function weld(
	model: Model, chassis: Part, name: string, size: Vector3, col: Color3,
	rel: CFrame, mat: Enum.Material?, shape: Enum.PartType?, refl: number?, trans: number?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, col
	p.Material, p.Shape = mat or Enum.Material.SmoothPlastic, shape or Enum.PartType.Block
	p.Anchored, p.CanCollide, p.Massless, p.CanQuery, p.CanTouch = false, false, true, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if refl then p.Reflectance = refl end
	if trans then p.Transparency = trans end
	p.CFrame, p.Parent = chassis.CFrame * rel, model
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = chassis, p, p
	return p
end

local function buildWheels(model: Model, chassis: Part, s: Vector3, isSwat: boolean)
	local hW, hH, hL = s.X * 0.5, s.Y * 0.5, s.Z * 0.5
	local wR = if isSwat then 1.16 else 0.96
	local wW = if isSwat then 1.14 else 0.88
	local axleZ = if isSwat then hL - 3.0 else hL - 2.55
	local rimCol = if isSwat then Color3.fromRGB(68, 74, 84) else ALLOY_COLOR
	local rimRefl = if isSwat then 0.14 else 0.32
	local archCol = Color3.fromRGB(26, 28, 32)
	local idx = 0
	for _, sz in { -1, 1 } do
		for _, sx in { -1, 1 } do
			idx += 1
			local off = Vector3.new(sx * (hW - 0.02), -hH + wR, sz * axleZ)
			-- Matte dark-rubber tire
			weld(model, chassis, "Wheel" .. idx, Vector3.new(wW, wR * 2, wR * 2), TIRE_COLOR, CFrame.new(off), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 0)
			-- Recessed dark wheel barrel & brushed-alloy rim face
			weld(model, chassis, "RimWell" .. idx, Vector3.new(wW + 0.02, wR * 1.32, wR * 1.32), Color3.fromRGB(20, 22, 26), CFrame.new(off), Enum.Material.Metal, Enum.PartType.Cylinder, 0.08)
			weld(model, chassis, "Rim" .. idx, Vector3.new(wW + 0.04, wR * 1.18, wR * 1.18), rimCol, CFrame.new(off), Enum.Material.Metal, Enum.PartType.Cylinder, rimRefl)
			weld(model, chassis, "Hub" .. idx, Vector3.new(wW + 0.07, wR * 0.38, wR * 0.38), Color3.fromRGB(36, 40, 46), CFrame.new(off), Enum.Material.Metal, Enum.PartType.Cylinder, 0.25)
			-- Dark wheel arch fender flare
			weld(model, chassis, "ArchTop" .. idx, Vector3.new(0.24, 0.20, wR * 2.28), archCol, CFrame.new(sx * (hW + 0.06), -hH + wR * 1.98, sz * axleZ), Enum.Material.SmoothPlastic, nil, 0.04)
			for _, fz in { -1, 1 } do
				weld(model, chassis, "ArchLip" .. idx .. "_" .. fz, Vector3.new(0.22, 0.56, 0.20), archCol, CFrame.new(sx * (hW + 0.05), -hH + wR * 1.66, sz * axleZ + fz * wR * 1.12), Enum.Material.SmoothPlastic, nil, 0.04)
			end
		end
	end
end

local function buildFascia(model: Model, chassis: Part, id: Types.VehicleId, s: Vector3)
	local hW, hL = s.X * 0.5, s.Z * 0.5
	local isSwat, isMuscle = id == "SwatVan", id == "MuscleCar"
	local bumperCol = if isMuscle then CHROME_COLOR elseif isSwat then Color3.fromRGB(28, 32, 38) else Color3.fromRGB(36, 40, 48)
	local bumperRefl = if isMuscle then 0.42 elseif isSwat then 0.08 else 0.16
	local trimCol = Color3.fromRGB(28, 30, 36)

	weld(model, chassis, "FrontBumper", Vector3.new(s.X + 0.20, 0.52, 0.62), bumperCol, CFrame.new(0, -0.20, -hL - 0.10), Enum.Material.Metal, nil, bumperRefl)
	weld(model, chassis, "RearBumper", Vector3.new(s.X + 0.20, 0.52, 0.58), bumperCol, CFrame.new(0, -0.20, hL + 0.08), Enum.Material.Metal, nil, bumperRefl)
	weld(model, chassis, "FrontGrille", Vector3.new(s.X * 0.48, 0.54, 0.20), Color3.fromRGB(16, 18, 22), CFrame.new(0, 0.44, -hL + 0.16), Enum.Material.Metal, nil, 0.06)
	-- Chrome grille slats
	local barCol, barRefl = if isSwat then Color3.fromRGB(48, 52, 60) else CHROME_COLOR, if isSwat then 0.10 else 0.45
	for _, gy in { 0.30, 0.44, 0.58 } do
		weld(model, chassis, "GrilleBar_" .. tostring(gy), Vector3.new(s.X * 0.45, 0.06, 0.24), barCol, CFrame.new(0, gy, -hL + 0.13), Enum.Material.Metal, nil, barRefl)
	end
	weld(model, chassis, "RearPlate", Vector3.new(1.48, 0.44, 0.08), Color3.fromRGB(234, 232, 218), CFrame.new(0, 0.28, hL - 0.15))
	weld(model, chassis, "FrontPlate", Vector3.new(1.38, 0.38, 0.08), Color3.fromRGB(234, 232, 218), CFrame.new(0, -0.20, -hL - 0.40))

	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		local hl = weld(model, chassis, "Headlight" .. side, Vector3.new(1.18, 0.40, 0.20), HEADLIGHT_COLOR, CFrame.new(sx * (hW - 1.06), 0.46, -hL + 0.15), Enum.Material.Neon)
		-- Subtle forward headlight illumination
		local spot = Instance.new("SpotLight")
		spot.Color, spot.Brightness, spot.Range, spot.Angle = Color3.fromRGB(255, 246, 224), 1.15, 26, 50
		spot.Face, spot.Shadows, spot.Parent = Enum.NormalId.Front, false, hl
		weld(model, chassis, "Taillight" .. side, Vector3.new(1.34, 0.38, 0.20), TAILLIGHT_COLOR, CFrame.new(sx * (hW - 1.04), 0.48, hL - 0.15), Enum.Material.Neon)
		weld(model, chassis, "RockerSkirt" .. side, Vector3.new(0.16, 0.32, s.Z - 5.6), trimCol, CFrame.new(sx * (hW + 0.02), -0.36, 0), Enum.Material.SmoothPlastic, nil, 0.06)
		-- Chrome door handles
		local handleCol, handleRefl = if isSwat then Color3.fromRGB(38, 42, 48) else CHROME_COLOR, if isSwat then 0.12 else 0.45
		weld(model, chassis, "DoorHandleF" .. side, Vector3.new(0.12, 0.10, 0.44), handleCol, CFrame.new(sx * (hW + 0.06), 0.68, -0.55), Enum.Material.Metal, nil, handleRefl)
		if id ~= "MuscleCar" then
			weld(model, chassis, "DoorHandleR" .. side, Vector3.new(0.12, 0.10, 0.44), handleCol, CFrame.new(sx * (hW + 0.06), 0.68, 1.85), Enum.Material.Metal, nil, handleRefl)
		end
	end
end

local function buildCabin(model: Model, chassis: Part, s: Vector3, spec: VehicleVisualSpec, bodyCol: Color3, cabCol: Color3, isSwat: boolean)
	local hW, hL = s.X * 0.5, s.Z * 0.5
	local cab, cOff = spec.CabSize, spec.CabOff
	local cabFront, cabRear = cOff.Z - cab.Z * 0.5, cOff.Z + cab.Z * 0.5
	local roofY = cOff.Y + cab.Y * 0.5
	local bMat = spec.BodyMaterial or Enum.Material.Metal
	local bRefl = spec.BodyReflectance or 0.20

	local hoodLen = math.max(2.2, cabFront - (-hL + 0.3))
	local hoodZ = (-hL + 0.3) + hoodLen * 0.5
	weld(model, chassis, "Hood", Vector3.new(s.X - 0.34, 0.36, hoodLen), bodyCol, CFrame.new(0, 1.12, hoodZ), bMat, nil, bRefl)
	local trunkLen = (hL - 0.3) - cabRear
	if trunkLen > 0.9 and not isSwat then
		weld(model, chassis, "TrunkDeck", Vector3.new(s.X - 0.34, 0.34, trunkLen), bodyCol, CFrame.new(0, 1.09, cabRear + trunkLen * 0.5), bMat, nil, bRefl)
	end

	if isSwat then
		weld(model, chassis, "ArmorCabin", cab, cabCol, CFrame.new(cOff), Enum.Material.SmoothPlastic, nil, 0.06)
		weld(model, chassis, "Windshield", Vector3.new(cab.X - 1.5, 0.90, 0.22), GLASS_COLOR, CFrame.new(0, cOff.Y + 0.40, cabFront - 0.08) * CFrame.Angles(math.rad(14), 0, 0), Enum.Material.Glass, nil, GLASS_REFL, GLASS_TRANS)
		weld(model, chassis, "WindshieldMullion", Vector3.new(0.24, 0.98, 0.26), Color3.fromRGB(28, 32, 38), CFrame.new(0, cOff.Y + 0.40, cabFront - 0.10) * CFrame.Angles(math.rad(14), 0, 0), Enum.Material.Metal, nil, 0.08)
		for _, sx in { -1, 1 } do
			for i, zOff in { -3.4, 0.2, 3.6 } do
				weld(model, chassis, "ArmorSlit" .. sx .. "_" .. i, Vector3.new(0.16, 0.54, 1.75), GLASS_COLOR, CFrame.new(sx * (cab.X * 0.5 + 0.02), cOff.Y + 0.55, cOff.Z + zOff), Enum.Material.Glass, nil, GLASS_REFL, GLASS_TRANS)
			end
		end
		return
	end

	-- Low front dashboard (leaves open cabin space so seated drivers sit cleanly inside without clipping)
	weld(model, chassis, "InteriorDash", Vector3.new(cab.X - 0.9, 0.72, 1.15), Color3.fromRGB(20, 22, 26), CFrame.new(0, 1.38, cabFront + 0.75), Enum.Material.SmoothPlastic, nil, 0)
	-- Dark tinted glass side windows, windshield, and rear window
	weld(model, chassis, "CabinGlass", Vector3.new(cab.X - 0.18, cab.Y - 0.14, cab.Z - 0.95), GLASS_COLOR, CFrame.new(cOff), Enum.Material.Glass, nil, GLASS_REFL, GLASS_TRANS)
	weld(model, chassis, "RoofCap", Vector3.new(cab.X - 0.10, 0.22, cab.Z - 0.62), cabCol, CFrame.new(0, roofY + 0.04, cOff.Z), bMat, nil, bRefl)
	weld(model, chassis, "Windshield", Vector3.new(cab.X - 0.46, cab.Y + 0.18, 0.16), GLASS_COLOR, CFrame.new(0, cOff.Y + 0.04, cabFront - 0.04) * CFrame.Angles(math.rad(25), 0, 0), Enum.Material.Glass, nil, GLASS_REFL, GLASS_TRANS)
	weld(model, chassis, "RearWindow", Vector3.new(cab.X - 0.50, cab.Y + 0.14, 0.16), GLASS_COLOR, CFrame.new(0, cOff.Y + 0.04, cabRear + 0.04) * CFrame.Angles(math.rad(-25), 0, 0), Enum.Material.Glass, nil, GLASS_REFL, GLASS_TRANS)

	for _, sx in { -1, 1 } do
		local px = sx * (cab.X * 0.5 - 0.16)
		weld(model, chassis, "PillarA" .. sx, Vector3.new(0.24, cab.Y + 0.18, 0.24), cabCol, CFrame.new(px, cOff.Y + 0.04, cabFront - 0.02) * CFrame.Angles(math.rad(25), 0, 0), bMat, nil, bRefl)
		weld(model, chassis, "PillarB" .. sx, Vector3.new(0.22, cab.Y - 0.12, 0.30), Color3.fromRGB(22, 24, 28), CFrame.new(px, cOff.Y, cOff.Z), Enum.Material.SmoothPlastic, nil, 0.08)
		weld(model, chassis, "PillarC" .. sx, Vector3.new(0.26, cab.Y + 0.14, 0.32), cabCol, CFrame.new(px, cOff.Y + 0.04, cabRear + 0.02) * CFrame.Angles(math.rad(-25), 0, 0), bMat, nil, bRefl)
		-- Side mirror arm + chrome/body cap
		weld(model, chassis, "MirrorArm" .. sx, Vector3.new(0.38, 0.12, 0.14), Color3.fromRGB(26, 28, 34), CFrame.new(sx * (hW + 0.12), 1.34, cabFront - 0.16), Enum.Material.SmoothPlastic, nil, 0.05)
		weld(model, chassis, "MirrorCap" .. sx, Vector3.new(0.42, 0.28, 0.30), CHROME_COLOR, CFrame.new(sx * (hW + 0.34), 1.42, cabFront - 0.18), Enum.Material.Metal, nil, 0.45)
	end
end

function VehicleDetailBuilder.BuildVisuals(
	model: Model, chassis: Part, id: Types.VehicleId, spec: VehicleVisualSpec, bodyCol: Color3, cabCol: Color3
): VehicleBuildResult
	local s = spec.Size
	local isSwat = id == "SwatVan"
	local bMat = spec.BodyMaterial or Enum.Material.Metal
	local bRefl = spec.BodyReflectance or 0.20
	local res: VehicleBuildResult = { SirenL = nil, SirenR = nil, StrobeColorA = nil, StrobeColorB = nil }

	weld(model, chassis, "BodyShell", Vector3.new(s.X, 1.42, s.Z - 0.54), bodyCol, CFrame.new(0, 0.32, 0), bMat, nil, bRefl)
	buildCabin(model, chassis, s, spec, bodyCol, cabCol, isSwat)
	buildFascia(model, chassis, id, s)
	buildWheels(model, chassis, s, isSwat)
	VehicleArchetypeTrim.Apply(model, chassis, id, {
		Size = spec.Size, Accent = spec.Accent, CabSize = spec.CabSize, CabOff = spec.CabOff,
	}, weld, res)

	return res
end

return VehicleDetailBuilder
