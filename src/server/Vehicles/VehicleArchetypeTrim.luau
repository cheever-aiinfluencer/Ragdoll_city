--!strict
-- Archetype-specific realistic automotive trim, lightbars, push bars, louvers, and spoilers.
-- Every part is massless, non-collidable, non-queryable, non-touchable, and welded to Chassis.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

export type WeldPartFn = (
	model: Model,
	chassis: Part,
	name: string,
	size: Vector3,
	col: Color3,
	rel: CFrame,
	mat: Enum.Material?,
	shape: Enum.PartType?,
	refl: number?,
	trans: number?
) -> Part

export type TrimSpec = {
	Size: Vector3,
	Accent: Color3,
	CabSize: Vector3,
	CabOff: Vector3,
}

export type TrimResult = {
	SirenL: Part?,
	SirenR: Part?,
	StrobeColorA: Color3?,
	StrobeColorB: Color3?,
}

local CHROME = Color3.fromRGB(196, 202, 210)
local MATTE_BLACK = Color3.fromRGB(22, 24, 28)
local DARK_STEEL = Color3.fromRGB(32, 36, 42)

local VehicleArchetypeTrim = {}

local function addDoorLabel(part: Part, face: Enum.NormalId, text: string, textCol: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode = face, Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize, gui.LightInfluence = Vector2.new(256, 64), 0.35
	gui.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	lbl.Text, lbl.TextColor3, lbl.Font, lbl.TextScaled = text, textCol, Enum.Font.GothamBlack, true
	lbl.Parent = gui
end

local function buildMuscleTrim(model: Model, chassis: Part, spec: TrimSpec, weld: WeldPartFn)
	local s = spec.Size
	local hL = s.Z * 0.5
	local roofY = spec.CabOff.Y + spec.CabSize.Y * 0.5
	local cabFront = spec.CabOff.Z - spec.CabSize.Z * 0.5
	local cabRear = spec.CabOff.Z + spec.CabSize.Z * 0.5
	local hoodLen = math.max(2.2, cabFront - (-hL + 0.3))
	local trunkLen = math.max(1.2, (hL - 0.3) - cabRear)
	local stripeCol = spec.Accent

	-- Twin matte-charcoal hood/roof/trunk racing stripes
	for _, sx in { -1, 1 } do
		weld(model, chassis, "StripeHood" .. sx, Vector3.new(0.64, 0.05, hoodLen - 0.25), stripeCol, CFrame.new(sx * 0.68, 1.32, (-hL + 0.3) + hoodLen * 0.5), Enum.Material.SmoothPlastic, nil, 0)
		weld(model, chassis, "StripeRoof" .. sx, Vector3.new(0.64, 0.05, spec.CabSize.Z - 0.72), stripeCol, CFrame.new(sx * 0.68, roofY + 0.17, spec.CabOff.Z), Enum.Material.SmoothPlastic, nil, 0)
		weld(model, chassis, "StripeTrunk" .. sx, Vector3.new(0.64, 0.05, trunkLen - 0.2), stripeCol, CFrame.new(sx * 0.68, 1.29, cabRear + trunkLen * 0.5), Enum.Material.SmoothPlastic, nil, 0)
		-- Dual chrome exhaust tips
		weld(model, chassis, "Exhaust" .. sx, Vector3.new(0.66, 0.30, 0.30), CHROME, CFrame.new(sx * 1.92, -0.34, hL + 0.18) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.45)
		-- Compact GT spoiler pylons
		weld(model, chassis, "SpoilerPylon" .. sx, Vector3.new(0.18, 0.34, 0.48), MATTE_BLACK, CFrame.new(sx * 2.15, 1.40, hL - 0.78), Enum.Material.Metal, nil, 0.1)
	end

	-- Sculpted hood intake scoop with chrome lip & recessed vent
	weld(model, chassis, "HoodScoop", Vector3.new(2.15, 0.34, 2.65), stripeCol, CFrame.new(0, 1.44, -hL + 2.85), Enum.Material.SmoothPlastic, nil, 0.04)
	weld(model, chassis, "ScoopLip", Vector3.new(2.22, 0.36, 0.10), CHROME, CFrame.new(0, 1.44, -hL + 1.54), Enum.Material.Metal, nil, 0.42)
	weld(model, chassis, "ScoopIntake", Vector3.new(1.82, 0.22, 0.14), Color3.fromRGB(14, 16, 18), CFrame.new(0, 1.43, -hL + 1.51), Enum.Material.SmoothPlastic, nil, 0)
	-- Chrome grille surround & subtle ducktail/GT rear wing
	weld(model, chassis, "GrilleFrameTop", Vector3.new(s.X * 0.50, 0.08, 0.26), CHROME, CFrame.new(0, 0.72, -hL + 0.12), Enum.Material.Metal, nil, 0.44)
	weld(model, chassis, "GrilleFrameBot", Vector3.new(s.X * 0.50, 0.08, 0.26), CHROME, CFrame.new(0, 0.16, -hL + 0.12), Enum.Material.Metal, nil, 0.44)
	weld(model, chassis, "GtSpoiler", Vector3.new(s.X - 0.35, 0.14, 0.86), stripeCol, CFrame.new(0, 1.58, hL - 0.72) * CFrame.Angles(math.rad(-10), 0, 0), Enum.Material.SmoothPlastic, nil, 0.08)
end

local function buildPoliceTrim(model: Model, chassis: Part, spec: TrimSpec, weld: WeldPartFn, res: TrimResult)
	local s = spec.Size
	local hW, hL = s.X * 0.5, s.Z * 0.5
	local roofY = spec.CabOff.Y + spec.CabSize.Y * 0.5
	local whiteDoor = Color3.fromRGB(234, 237, 240)
	local barY = roofY + 0.24

	-- Sleek low-profile red/blue lightbar with chrome center housing
	weld(model, chassis, "LightbarMount", Vector3.new(4.3, 0.10, 0.88), MATTE_BLACK, CFrame.new(0, roofY + 0.14, spec.CabOff.Z - 0.25), Enum.Material.Metal, nil, 0.1)
	res.SirenL = weld(model, chassis, "SirenLeft", Vector3.new(1.65, 0.22, 0.72), Color3.fromRGB(36, 128, 255), CFrame.new(-1.26, barY, spec.CabOff.Z - 0.25), Enum.Material.Neon)
	res.SirenR = weld(model, chassis, "SirenRight", Vector3.new(1.65, 0.22, 0.72), Color3.fromRGB(232, 34, 34), CFrame.new(1.26, barY, spec.CabOff.Z - 0.25), Enum.Material.Neon)
	weld(model, chassis, "LightbarHousing", Vector3.new(0.86, 0.24, 0.76), CHROME, CFrame.new(0, barY, spec.CabOff.Z - 0.25), Enum.Material.Metal, nil, 0.45)
	res.StrobeColorA, res.StrobeColorB = Color3.fromRGB(36, 128, 255), Color3.fromRGB(232, 34, 34)

	-- Matte-black steel front push bar
	weld(model, chassis, "PushBarTop", Vector3.new(3.65, 0.18, 0.22), MATTE_BLACK, CFrame.new(0, 0.60, -hL - 0.54), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "PushBarMid", Vector3.new(3.65, 0.16, 0.22), MATTE_BLACK, CFrame.new(0, 0.16, -hL - 0.56), Enum.Material.Metal, nil, 0.08)
	for _, sx in { -1, 1 } do
		weld(model, chassis, "PushUpright" .. sx, Vector3.new(0.20, 1.12, 0.34), MATTE_BLACK, CFrame.new(sx * 1.56, 0.28, -hL - 0.50), Enum.Material.Metal, nil, 0.08)
		-- Crisp white doors + dark POLICE stencil
		local door = weld(model, chassis, "PoliceDoor" .. sx, Vector3.new(0.10, 1.24, 5.4), whiteDoor, CFrame.new(sx * (hW + 0.03), 0.34, spec.CabOff.Z), Enum.Material.SmoothPlastic, nil, 0.20)
		addDoorLabel(door, if sx < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "POLICE", Color3.fromRGB(20, 24, 32))
		weld(model, chassis, "DoorTrim" .. sx, Vector3.new(0.12, 0.09, 5.4), MATTE_BLACK, CFrame.new(sx * (hW + 0.04), -0.18, spec.CabOff.Z), Enum.Material.SmoothPlastic, nil, 0.05)
		weld(model, chassis, "Exhaust" .. sx, Vector3.new(0.58, 0.26, 0.26), CHROME, CFrame.new(sx * 1.85, -0.34, hL + 0.16) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.45)
	end
end

local function buildSwatTrim(model: Model, chassis: Part, spec: TrimSpec, weld: WeldPartFn, res: TrimResult)
	local s = spec.Size
	local hW, hL = s.X * 0.5, s.Z * 0.5
	local roofY = spec.CabOff.Y + spec.CabSize.Y * 0.5
	local barY = roofY + 0.20

	-- Roof hatch + muted tactical blue/red strobes
	weld(model, chassis, "RoofHatch", Vector3.new(2.5, 0.24, 2.5), DARK_STEEL, CFrame.new(0, roofY + 0.12, spec.CabOff.Z + 1.5), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "HatchRim", Vector3.new(2.85, 0.12, 2.85), MATTE_BLACK, CFrame.new(0, roofY + 0.05, spec.CabOff.Z + 1.5), Enum.Material.Metal, nil, 0.06)
	res.SirenL = weld(model, chassis, "SirenLeft", Vector3.new(1.55, 0.24, 0.68), Color3.fromRGB(48, 128, 230), CFrame.new(-1.30, barY, spec.CabOff.Z - 4.8), Enum.Material.Neon)
	res.SirenR = weld(model, chassis, "SirenRight", Vector3.new(1.55, 0.24, 0.68), Color3.fromRGB(218, 42, 42), CFrame.new(1.30, barY, spec.CabOff.Z - 4.8), Enum.Material.Neon)
	res.StrobeColorA, res.StrobeColorB = Color3.fromRGB(48, 128, 230), Color3.fromRGB(218, 42, 42)

	-- Reinforced wedge ram bumper
	weld(model, chassis, "WedgeRam", Vector3.new(s.X - 0.2, 0.96, 0.72), MATTE_BLACK, CFrame.new(0, 0.08, -hL - 0.52) * CFrame.Angles(math.rad(18), 0, 0), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "RamTopBar", Vector3.new(s.X - 0.5, 0.22, 0.28), DARK_STEEL, CFrame.new(0, 0.80, -hL - 0.42) * CFrame.Angles(math.rad(16), 0, 0), Enum.Material.Metal, nil, 0.08)
	for _, sx in { -1, 1 } do
		weld(model, chassis, "RamStrut" .. sx, Vector3.new(0.28, 1.24, 0.36), MATTE_BLACK, CFrame.new(sx * 1.95, 0.36, -hL - 0.48) * CFrame.Angles(math.rad(16), 0, 0), Enum.Material.Metal, nil, 0.08)
		-- Armored side louver plates + S.W.A.T. stencil
		for i, zOff in { -3.4, -1.8, -0.2, 1.4, 3.0 } do
			weld(model, chassis, "ArmorLouver" .. sx .. "_" .. i, Vector3.new(0.16, 0.95, 1.18), DARK_STEEL, CFrame.new(sx * (hW + 0.06), 0.26, spec.CabOff.Z + zOff), Enum.Material.Metal, nil, 0.08)
		end
		local panel = weld(model, chassis, "SwatPanel" .. sx, Vector3.new(0.12, 0.92, 5.8), Color3.fromRGB(30, 34, 40), CFrame.new(sx * (hW + 0.10), 1.40, spec.CabOff.Z + 0.6), Enum.Material.SmoothPlastic, nil, 0.04)
		addDoorLabel(panel, if sx < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "S.W.A.T.", Color3.fromRGB(220, 226, 234))
	end
	weld(model, chassis, "ExhaustSwat", Vector3.new(0.68, 0.36, 0.36), DARK_STEEL, CFrame.new(2.2, -0.34, hL + 0.16) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.15)
end

local function buildSedanTrim(model: Model, chassis: Part, spec: TrimSpec, weld: WeldPartFn)
	local s = spec.Size
	local hW, hL = s.X * 0.5, s.Z * 0.5
	for _, sx in { -1, 1 } do
		weld(model, chassis, "ChromeSideTrim" .. sx, Vector3.new(0.08, 0.11, s.Z - 5.0), CHROME, CFrame.new(sx * (hW + 0.03), 0.22, 0), Enum.Material.Metal, nil, 0.45)
	end
	weld(model, chassis, "ExhaustR", Vector3.new(0.58, 0.28, 0.28), CHROME, CFrame.new(1.75, -0.32, hL + 0.16) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.45)
end

local function buildSuperCarTrim(model: Model, chassis: Part, spec: TrimSpec, weld: WeldPartFn)
	local s = spec.Size
	local hW, hL = s.X * 0.5, s.Z * 0.5
	local carbon = Color3.fromRGB(20, 22, 26)
	local underglowCol = Color3.fromRGB(52, 224, 255)

	-- Low wedge carbon front splitter & aggressive rear diffuser
	weld(model, chassis, "FrontSplitter", Vector3.new(s.X + 0.34, 0.14, 1.05), carbon, CFrame.new(0, -0.44, -hL - 0.24), Enum.Material.Metal, nil, 0.16)
	weld(model, chassis, "RearDiffuser", Vector3.new(s.X - 0.40, 0.36, 0.72), carbon, CFrame.new(0, -0.36, hL + 0.06), Enum.Material.Metal, nil, 0.14)
	for _, fx in { -1.45, -0.5, 0.5, 1.45 } do
		weld(model, chassis, "DiffuserFin_" .. tostring(fx), Vector3.new(0.10, 0.38, 0.80), MATTE_BLACK, CFrame.new(fx, -0.36, hL + 0.12), Enum.Material.Metal, nil, 0.12)
	end

	-- Twin hood aero intakes, sculpted side intakes, carbon wing pylons & quad exhausts
	for _, sx in { -1, 1 } do
		weld(model, chassis, "HoodIntake" .. sx, Vector3.new(1.18, 0.16, 2.25), carbon, CFrame.new(sx * 1.42, 1.32, -hL + 2.95) * CFrame.Angles(math.rad(6), 0, 0), Enum.Material.Metal, nil, 0.12)
		weld(model, chassis, "HoodIntakeSlot" .. sx, Vector3.new(0.92, 0.10, 0.24), Color3.fromRGB(10, 12, 14), CFrame.new(sx * 1.42, 1.38, -hL + 1.92), Enum.Material.SmoothPlastic, nil, 0)
		weld(model, chassis, "SideIntake" .. sx, Vector3.new(0.28, 0.88, 2.45), carbon, CFrame.new(sx * (hW + 0.08), 0.38, 1.85), Enum.Material.Metal, nil, 0.12)
		weld(model, chassis, "SideIntakeBlade" .. sx, Vector3.new(0.32, 0.14, 2.20), CHROME, CFrame.new(sx * (hW + 0.12), 0.38, 1.85), Enum.Material.Metal, nil, 0.42)
		weld(model, chassis, "WingStrut" .. sx, Vector3.new(0.14, 0.66, 0.52), carbon, CFrame.new(sx * 2.10, 1.56, hL - 0.68) * CFrame.Angles(math.rad(-14), 0, 0), Enum.Material.Metal, nil, 0.14)
		weld(model, chassis, "WingEndplate" .. sx, Vector3.new(0.12, 0.56, 1.18), carbon, CFrame.new(sx * (hW + 0.02), 1.86, hL - 0.58), Enum.Material.Metal, nil, 0.16)
		-- Dual exhaust tips per side (quad exhaust)
		weld(model, chassis, "QuadExhaustOuter" .. sx, Vector3.new(0.62, 0.26, 0.26), CHROME, CFrame.new(sx * 2.22, -0.34, hL + 0.20) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.48)
		weld(model, chassis, "QuadExhaustInner" .. sx, Vector3.new(0.62, 0.26, 0.26), CHROME, CFrame.new(sx * 1.84, -0.34, hL + 0.20) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.48)
		-- Neon underglow side strips
		weld(model, chassis, "UnderglowSide" .. sx, Vector3.new(0.14, 0.08, s.Z - 4.4), underglowCol, CFrame.new(sx * (hW - 0.32), -0.52, 0), Enum.Material.Neon)
	end

	-- Carbon GT rear wing + front/rear underglow bars
	weld(model, chassis, "CarbonWing", Vector3.new(s.X + 0.16, 0.12, 1.06), carbon, CFrame.new(0, 1.88, hL - 0.58) * CFrame.Angles(math.rad(-8), 0, 0), Enum.Material.Metal, nil, 0.18)
	weld(model, chassis, "UnderglowFront", Vector3.new(s.X - 1.6, 0.08, 0.14), underglowCol, CFrame.new(0, -0.52, -hL + 0.55), Enum.Material.Neon)
	weld(model, chassis, "UnderglowRear", Vector3.new(s.X - 1.6, 0.08, 0.14), underglowCol, CFrame.new(0, -0.52, hL - 0.55), Enum.Material.Neon)
end

local function buildArmoredSuvTrim(model: Model, chassis: Part, spec: TrimSpec, weld: WeldPartFn)
	local s = spec.Size
	local hW, hL = s.X * 0.5, s.Z * 0.5
	local roofY = spec.CabOff.Y + spec.CabSize.Y * 0.5

	-- Heavy steel bull bar & armored skid plate
	weld(model, chassis, "BullBarTop", Vector3.new(4.45, 0.20, 0.24), MATTE_BLACK, CFrame.new(0, 0.86, -hL - 0.56), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "BullBarMid", Vector3.new(4.45, 0.18, 0.24), MATTE_BLACK, CFrame.new(0, 0.36, -hL - 0.60), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "BullBarBot", Vector3.new(4.20, 0.20, 0.28), DARK_STEEL, CFrame.new(0, -0.14, -hL - 0.52), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "FrontSkidPlate", Vector3.new(3.80, 0.14, 0.96), DARK_STEEL, CFrame.new(0, -0.46, -hL - 0.18) * CFrame.Angles(math.rad(28), 0, 0), Enum.Material.Metal, nil, 0.10)

	-- Full-length tactical roof rack + front LED off-road lightbar
	weld(model, chassis, "RoofLedHousing", Vector3.new(4.60, 0.24, 0.36), MATTE_BLACK, CFrame.new(0, roofY + 0.24, spec.CabOff.Z - spec.CabSize.Z * 0.5 + 0.45), Enum.Material.Metal, nil, 0.08)
	weld(model, chassis, "RoofLedStrip", Vector3.new(4.24, 0.12, 0.12), Color3.fromRGB(255, 246, 224), CFrame.new(0, roofY + 0.24, spec.CabOff.Z - spec.CabSize.Z * 0.5 + 0.25), Enum.Material.Neon)
	for i, zOff in { -2.8, 0.0, 2.8 } do
		weld(model, chassis, "RoofCross_" .. i, Vector3.new(spec.CabSize.X - 0.8, 0.12, 0.22), MATTE_BLACK, CFrame.new(0, roofY + 0.28, spec.CabOff.Z + zOff), Enum.Material.Metal, nil, 0.08)
	end

	for _, sx in { -1, 1 } do
		-- Bull bar uprights & headlight wrap guards
		weld(model, chassis, "BullUpright" .. sx, Vector3.new(0.24, 1.24, 0.36), MATTE_BLACK, CFrame.new(sx * 1.65, 0.36, -hL - 0.52), Enum.Material.Metal, nil, 0.08)
		weld(model, chassis, "BullWrap" .. sx, Vector3.new(1.25, 0.16, 0.20), MATTE_BLACK, CFrame.new(sx * 2.82, 0.68, -hL - 0.48), Enum.Material.Metal, nil, 0.08)
		-- Roof rack side rails
		weld(model, chassis, "RoofRail" .. sx, Vector3.new(0.18, 0.26, spec.CabSize.Z - 1.1), MATTE_BLACK, CFrame.new(sx * (spec.CabSize.X * 0.5 - 0.45), roofY + 0.26, spec.CabOff.Z), Enum.Material.Metal, nil, 0.08)
		-- Armored running boards & dark-tinted reinforced side body plates
		weld(model, chassis, "SideStep" .. sx, Vector3.new(0.46, 0.16, s.Z - 5.4), DARK_STEEL, CFrame.new(sx * (hW + 0.22), -0.46, 0), Enum.Material.Metal, nil, 0.08)
		weld(model, chassis, "SuvArmorBelt" .. sx, Vector3.new(0.14, 0.32, s.Z - 3.6), MATTE_BLACK, CFrame.new(sx * (hW + 0.04), 0.14, 0.2), Enum.Material.SmoothPlastic, nil, 0.04)
		weld(model, chassis, "SuvRearArmor" .. sx, Vector3.new(0.12, 1.38, 2.85), Color3.fromRGB(22, 26, 32), CFrame.new(sx * (spec.CabSize.X * 0.5 - 0.04), spec.CabOff.Y + 0.12, spec.CabOff.Z + 2.85), Enum.Material.Metal, nil, 0.06)
		-- Heavy dual dark-steel exhausts
		weld(model, chassis, "ExhaustSuv" .. sx, Vector3.new(0.66, 0.34, 0.34), DARK_STEEL, CFrame.new(sx * 2.05, -0.36, hL + 0.18) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0.14)
	end

	-- Rear armored tailgate plate
	weld(model, chassis, "RearArmorPlate", Vector3.new(3.2, 1.8, 0.34), DARK_STEEL, CFrame.new(0, 1.32, hL - 0.04), Enum.Material.Metal, nil, 0.08)
end

function VehicleArchetypeTrim.Apply(model: Model, chassis: Part, id: Types.VehicleId, spec: TrimSpec, weld: WeldPartFn, res: TrimResult)
	if id == "MuscleCar" then buildMuscleTrim(model, chassis, spec, weld)
	elseif id == "PoliceCruiser" then buildPoliceTrim(model, chassis, spec, weld, res)
	elseif id == "SwatVan" then buildSwatTrim(model, chassis, spec, weld, res)
	elseif id == "SuperCar" then buildSuperCarTrim(model, chassis, spec, weld)
	elseif id == "ArmoredSUV" then buildArmoredSuvTrim(model, chassis, spec, weld)
	else buildSedanTrim(model, chassis, spec, weld) end
end

return VehicleArchetypeTrim
