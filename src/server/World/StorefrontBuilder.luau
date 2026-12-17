--!strict
-- Builds realistic multi-story GTA storefronts with grounded materials, reflective glass, mullions, understated signage, and rooftop props.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local StoreInteriorBuilder = require(script.Parent:WaitForChild("StoreInteriorBuilder"))

local StorefrontBuilder = {}

type StoreSpec = {
	name: string,
	sign: string,
	x: number,
	z: number,
	w: number,
	h: number,
	depth: number?,
	facing: number,
	wallC: Color3,
	baseC: Color3,
	awnC: Color3,
	textC: Color3,
	signBg: Color3,
	material: Enum.Material,
	billboard: string?,
	special: string?,
	enterable: string?,
}

local STORE_SPECS: { StoreSpec } = {
	-- North row flanking the Workshop Bio-Lab (strictly clear of X[-34, 34]); enterable stores are double-depth (30 studs, front flush at Z=-31, back at Z=-61)
	{ name = "MetroBank", sign = "METRO BANK", x = -116, z = -39, w = 28, h = 32, facing = 1, wallC = Color3.fromRGB(142, 146, 152), baseC = Color3.fromRGB(48, 54, 62), awnC = Color3.fromRGB(42, 62, 84), textC = Color3.fromRGB(224, 212, 168), signBg = Color3.fromRGB(24, 30, 38), material = Enum.Material.Limestone },
	{ name = "CityBank", sign = "CITY BANK", x = -82, z = -46, w = 28, h = 30, depth = 30, facing = 1, wallC = Color3.fromRGB(147, 170, 196), baseC = Color3.fromRGB(42, 67, 107), awnC = Color3.fromRGB(40, 89, 158), textC = Color3.fromRGB(255, 220, 116), signBg = Color3.fromRGB(18, 45, 95), material = Enum.Material.Limestone, billboard = "FIRST METRO RESERVE", enterable = "CityBank" },
	{ name = "BurgerBlitz", sign = "BURGER BLITZ", x = -50, z = -46, w = 26, h = 24, depth = 30, facing = 1, wallC = Color3.fromHex("DBCDB8"), baseC = Color3.fromRGB(191, 47, 36), awnC = Color3.fromRGB(249, 61, 42), textC = Color3.fromRGB(255, 231, 124), signBg = Color3.fromRGB(114, 25, 27), material = Enum.Material.Concrete, billboard = "CHARBROILED BURGERS 24H", enterable = "BurgerBlitz" },
	{ name = "Donuts", sign = "DONUTS", x = 50, z = -46, w = 26, h = 24, depth = 30, facing = 1, wallC = Color3.fromRGB(201, 144, 176), baseC = Color3.fromRGB(148, 58, 116), awnC = Color3.fromRGB(229, 61, 149), textC = Color3.fromRGB(255, 226, 240), signBg = Color3.fromRGB(102, 35, 88), material = Enum.Material.Concrete, special = "Donut", enterable = "Donuts" },
	{ name = "AutoShop", sign = "AUTO SHOP", x = 82, z = -46, w = 28, h = 27, depth = 30, facing = 1, wallC = Color3.fromRGB(102, 139, 163), baseC = Color3.fromRGB(32, 65, 89), awnC = Color3.fromRGB(14, 151, 189), textC = Color3.fromRGB(165, 244, 255), signBg = Color3.fromRGB(17, 52, 80), material = Enum.Material.Brick, billboard = "CUSTOMS & BODYWORK", special = "Garage", enterable = "AutoShop" },
	{ name = "HardwareHub", sign = "HARDWARE HUB", x = 116, z = -39, w = 28, h = 26, facing = 1, wallC = Color3.fromRGB(148, 124, 102), baseC = Color3.fromRGB(64, 58, 52), awnC = Color3.fromRGB(138, 78, 38), textC = Color3.fromRGB(234, 212, 162), signBg = Color3.fromRGB(34, 28, 24), material = Enum.Material.Brick },
	-- South row cleanly split around the South Avenue T-intersection (strictly clear of X[-26, 26]!)
	{ name = "Mart247", sign = "24/7 MART", x = -116, z = 39, w = 28, h = 26, facing = -1, wallC = Color3.fromRGB(162, 158, 148), baseC = Color3.fromRGB(46, 82, 62), awnC = Color3.fromRGB(44, 86, 64), textC = Color3.fromRGB(218, 224, 214), signBg = Color3.fromRGB(24, 38, 30), material = Enum.Material.Concrete },
	{ name = "SunsetCafe", sign = "SUNSET CAFE", x = -80, z = 39, w = 28, h = 24, facing = -1, wallC = Color3.fromRGB(154, 118, 94), baseC = Color3.fromRGB(76, 56, 46), awnC = Color3.fromRGB(54, 84, 80), textC = Color3.fromRGB(224, 206, 170), signBg = Color3.fromRGB(36, 28, 24), material = Enum.Material.Plaster },
	{ name = "NeonArcade", sign = "NEON ARCADE", x = -42, z = 39, w = 30, h = 32, facing = -1, wallC = Color3.fromRGB(110, 97, 147), baseC = Color3.fromRGB(57, 46, 98), awnC = Color3.fromRGB(126, 60, 190), textC = Color3.fromRGB(109, 241, 255), signBg = Color3.fromRGB(50, 26, 82), material = Enum.Material.Concrete, billboard = "ARCADE & PINBALL" },
	{ name = "PawnLoans", sign = "PAWN & LOANS", x = 42, z = 44, w = 30, h = 25, depth = 26, facing = -1, wallC = Color3.fromRGB(176, 104, 87), baseC = Color3.fromRGB(125, 43, 42), awnC = Color3.fromRGB(198, 51, 36), textC = Color3.fromRGB(255, 214, 96), signBg = Color3.fromRGB(86, 36, 30), material = Enum.Material.Brick, enterable = "PawnLoans" },
	{ name = "MetroGym", sign = "METRO GYM", x = 80, z = 44, w = 28, h = 30, depth = 26, facing = -1, wallC = Color3.fromRGB(108, 116, 126), baseC = Color3.fromRGB(44, 48, 56), awnC = Color3.fromRGB(142, 82, 44), textC = Color3.fromRGB(224, 180, 128), signBg = Color3.fromRGB(26, 30, 38), material = Enum.Material.Concrete, billboard = "ATHLETIC CLUB", enterable = "MetroGym" },
	{ name = "PalmHotel", sign = "PALM HOTEL", x = 116, z = 39, w = 28, h = 30, facing = -1, wallC = Color3.fromRGB(170, 158, 146), baseC = Color3.fromRGB(58, 86, 86), awnC = Color3.fromRGB(52, 82, 80), textC = Color3.fromRGB(224, 206, 178), signBg = Color3.fromRGB(28, 38, 42), material = Enum.Material.Plaster },
}

local function addAwning(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local stripes = 7
	local totalW = s.w - 2.4
	local segW = totalW / stripes
	local lift = if s.enterable then 0.55 else 0
	local tilt = CFrame.Angles(math.rad(s.facing * 14), 0, 0)
	local weatheredCanvas = Color3.fromRGB(196, 190, 178)
	for i = 0, stripes - 1 do
		local sx = s.x - totalW * 0.5 + segW * (i + 0.5)
		local col = if i % 2 == 0 then s.awnC else weatheredCanvas
		PartUtil.MakePart({ Name = "AwningStripe", Size = Vector3.new(segW, 0.35, 3.0), CFrame = CFrame.new(sx, baseY + 8.7 + lift, frontZ + s.facing * 1.6) * tilt, Color = col, Material = Enum.Material.Fabric, Parent = m })
	end
	PartUtil.MakePart({ Name = "AwningValance", Size = Vector3.new(totalW, 0.6, 0.2), CFrame = CFrame.new(s.x, baseY + 8.1 + lift, frontZ + s.facing * 3.05), Color = s.awnC, Material = Enum.Material.Fabric, Parent = m })
end

local function addArchitecturalSign(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local signFace = if s.facing > 0 then Enum.NormalId.Back else Enum.NormalId.Front
	local signW = math.min(s.w - 4.0, 17.8)
	local signY = baseY + 11.4
	local frameC = Color3.fromRGB(36, 40, 46)
	-- Dark anodized metal fascia frame with recessed signboard
	PartUtil.MakePart({ Name = "SignFrame", Size = Vector3.new(signW + 0.8, 3.3, 0.55), CFrame = CFrame.new(s.x, signY, frontZ + s.facing * 0.30), Color = frameC, Material = Enum.Material.Metal, Parent = m })
	local board = PartUtil.MakePart({ Name = "SignBoard", Size = Vector3.new(signW, 2.6, 0.24), CFrame = CFrame.new(s.x, signY, frontZ + s.facing * 0.62), Color = s.signBg, Material = Enum.Material.Metal, Parent = m })
	PartUtil.AddSign(board, s.sign, signFace, s.signBg, s.textC, 0.38, 6)
	-- Subtle metallic lip trim instead of blazing toy neon blocks
	for _, dy in { -1.55, 1.55 } do
		PartUtil.MakePart({ Name = "SignTrim", Size = Vector3.new(signW + 0.9, 0.16, 0.22), CFrame = CFrame.new(s.x, signY + dy, frontZ + s.facing * 0.68), Color = Color3.fromRGB(72, 76, 84), Material = Enum.Material.Metal, Parent = m })
	end
end

local function addGroundFacade(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local darkMetal = Color3.fromRGB(34, 38, 44)
	local interiorC = Color3.fromRGB(20, 23, 28)
	local glassC = Color3.fromRGB(38, 52, 64)
	PartUtil.MakePart({ Name = "BaseWainscot", Size = Vector3.new(s.w + 0.2, 8.6, 0.24), CFrame = CFrame.new(s.x, baseY + 4.3, frontZ + s.facing * 0.12), Color = s.baseC, Material = Enum.Material.Concrete, Parent = m })
	local doorX = if s.special == "Garage" then s.x - s.w * 0.28 else s.x
	-- Recessed steel door frame, interior backing, reflective glass door, and brushed metal handle
	PartUtil.MakePart({ Name = "DoorFrameL", Size = Vector3.new(0.45, 7.6, 0.68), CFrame = CFrame.new(doorX - 2.35, baseY + 3.8, frontZ + s.facing * 0.44), Color = darkMetal, Material = Enum.Material.Metal, Parent = m })
	PartUtil.MakePart({ Name = "DoorFrameR", Size = Vector3.new(0.45, 7.6, 0.68), CFrame = CFrame.new(doorX + 2.35, baseY + 3.8, frontZ + s.facing * 0.44), Color = darkMetal, Material = Enum.Material.Metal, Parent = m })
	PartUtil.MakePart({ Name = "DoorLintel", Size = Vector3.new(5.15, 0.55, 0.72), CFrame = CFrame.new(doorX, baseY + 7.7, frontZ + s.facing * 0.46), Color = darkMetal, Material = Enum.Material.Metal, Parent = m })
	PartUtil.MakePart({ Name = "DoorBack", Size = Vector3.new(4.2, 7.2, 0.14), CFrame = CFrame.new(doorX, baseY + 3.65, frontZ + s.facing * 0.30), Color = interiorC, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "DoorPanel", Size = Vector3.new(4.2, 7.2, 0.12), CFrame = CFrame.new(doorX, baseY + 3.65, frontZ + s.facing * 0.46), Color = glassC, Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.30, Parent = m })
	PartUtil.MakePart({ Name = "DoorHandle", Size = Vector3.new(0.2, 1.3, 0.26), CFrame = CFrame.new(doorX + 1.35, baseY + 3.6, frontZ + s.facing * 0.62), Color = Color3.fromRGB(168, 162, 146), Material = Enum.Material.Metal, Parent = m })

	if s.special == "Garage" then
		local bayX = s.x + s.w * 0.16
		PartUtil.MakePart({ Name = "GarageFrame", Size = Vector3.new(11.6, 8.0, 0.22), CFrame = CFrame.new(bayX, baseY + 4.0, frontZ + s.facing * 0.34), Color = darkMetal, Material = Enum.Material.Metal, Parent = m })
		PartUtil.MakePart({ Name = "GarageRollup", Size = Vector3.new(10.4, 7.4, 0.18), CFrame = CFrame.new(bayX, baseY + 3.7, frontZ + s.facing * 0.48), Color = Color3.fromRGB(108, 114, 120), Material = Enum.Material.DiamondPlate, Parent = m })
		for slat = 1, 4 do
			PartUtil.MakePart({ Name = "GarageSlat", Size = Vector3.new(10.2, 0.16, 0.14), CFrame = CFrame.new(bayX, baseY + slat * 1.45, frontZ + s.facing * 0.60), Color = Color3.fromRGB(76, 82, 88), Material = Enum.Material.Metal, Parent = m })
		end
	else
		for _, side in { -1, 1 } do
			local wx = s.x + side * (s.w * 0.30)
			local ww = s.w * 0.26
			PartUtil.MakePart({ Name = "ShopWinFrame", Size = Vector3.new(ww + 0.55, 5.2, 0.16), CFrame = CFrame.new(wx, baseY + 4.6, frontZ + s.facing * 0.30), Color = darkMetal, Material = Enum.Material.Metal, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinBack", Size = Vector3.new(ww, 4.6, 0.10), CFrame = CFrame.new(wx, baseY + 4.6, frontZ + s.facing * 0.41), Color = interiorC, Material = Enum.Material.SmoothPlastic, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinGlass", Size = Vector3.new(ww, 4.6, 0.10), CFrame = CFrame.new(wx, baseY + 4.6, frontZ + s.facing * 0.52), Color = glassC, Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.30, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinMullion", Size = Vector3.new(0.18, 4.7, 0.12), CFrame = CFrame.new(wx, baseY + 4.6, frontZ + s.facing * 0.62), Color = darkMetal, Material = Enum.Material.Metal, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinSill", Size = Vector3.new(ww + 0.9, 0.45, 0.68), CFrame = CFrame.new(wx, baseY + 1.9, frontZ + s.facing * 0.54), Color = Color3.fromRGB(132, 130, 126), Material = Enum.Material.Concrete, Parent = m })
		end
	end
end

local function addUpperWindows(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local rows = math.max(1, math.min(3, math.floor((s.h - 12.5) / 6.2)))
	local frameC, sillC = Color3.fromRGB(36, 40, 46), Color3.fromRGB(134, 132, 128)
	local interiorC, glassC = Color3.fromRGB(22, 26, 32), Color3.fromRGB(42, 56, 68)
	for row = 1, rows do
		local wy = baseY + 10.6 + row * 6.0
		if wy + 2.4 < baseY + s.h then
			for col = -1, 1 do
				local wx = s.x + col * (s.w * 0.29)
				PartUtil.MakePart({ Name = "WinFrame", Size = Vector3.new(4.6, 3.8, 0.18), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.12), Color = frameC, Material = Enum.Material.Metal, Parent = m })
				PartUtil.MakePart({ Name = "WinBack", Size = Vector3.new(4.0, 3.2, 0.10), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.24), Color = interiorC, Material = Enum.Material.SmoothPlastic, Parent = m })
				PartUtil.MakePart({ Name = "WinGlass", Size = Vector3.new(4.0, 3.2, 0.10), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.35), Color = glassC, Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.30, Parent = m })
				PartUtil.MakePart({ Name = "WinMullionV", Size = Vector3.new(0.18, 3.3, 0.12), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.46), Color = frameC, Material = Enum.Material.Metal, Parent = m })
				PartUtil.MakePart({ Name = "WinMullionH", Size = Vector3.new(4.1, 0.18, 0.10), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.43), Color = frameC, Material = Enum.Material.Metal, Parent = m })
				PartUtil.MakePart({ Name = "WinSill", Size = Vector3.new(5.1, 0.4, 0.72), CFrame = CFrame.new(wx, wy - 2.05, frontZ + s.facing * 0.40), Color = sillC, Material = Enum.Material.Concrete, Parent = m })
			end
		end
	end
end

local function addRooftopDetails(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local depth = s.depth or 16
	local roofY = baseY + s.h + 1.1
	local trimC = Color3.fromRGB(64, 68, 74)
	PartUtil.MakePart({ Name = "Cornice", Size = Vector3.new(s.w + 1.2, 1.1, depth + 1.2), CFrame = CFrame.new(s.x, baseY + s.h + 0.55, s.z), Color = trimC, Material = Enum.Material.Concrete, Parent = m })
	-- Rooftop HVAC unit + sheet-metal duct + fan grate
	local acX = s.x - s.w * 0.26
	PartUtil.MakePart({ Name = "RoofAC", Size = Vector3.new(4.4, 2.4, 3.4), CFrame = CFrame.new(acX, roofY + 1.2, s.z - s.facing * 2.2), Color = Color3.fromRGB(118, 122, 128), Material = Enum.Material.Metal, Parent = m })
	PartUtil.MakePart({ Name = "RoofACFan", Size = Vector3.new(2.4, 0.24, 2.4), CFrame = CFrame.new(acX, roofY + 2.52, s.z - s.facing * 2.2), Color = Color3.fromRGB(40, 44, 50), Material = Enum.Material.DiamondPlate, Parent = m })
	PartUtil.MakePart({ Name = "RoofDuct", Size = Vector3.new(3.8, 1.0, 1.2), CFrame = CFrame.new(acX + 3.8, roofY + 0.5, s.z - s.facing * 2.2), Color = Color3.fromRGB(132, 136, 142), Material = Enum.Material.Metal, Parent = m })
	-- Exhaust vent stack
	local vx = s.x + s.w * 0.30
	PartUtil.MakePart({ Name = "ExhaustVent", Size = Vector3.new(2.8, 1.4, 1.4), CFrame = CFrame.new(vx, roofY + 1.4, s.z - s.facing * 3.0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(108, 112, 118), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	PartUtil.MakePart({ Name = "VentCap", Size = Vector3.new(2.0, 0.35, 2.0), CFrame = CFrame.new(vx, roofY + 2.95, s.z - s.facing * 3.0), Color = trimC, Material = Enum.Material.Metal, Parent = m })

	if s.h >= 28 and not s.billboard then
		-- Urban timber-and-steel rooftop water tower
		local wx, wz = s.x + s.w * 0.2, s.z - s.facing * 1.5
		for _, dx in { -1.6, 1.6 } do
			for _, dz in { -1.6, 1.6 } do
				PartUtil.MakePart({ Name = "TowerLeg", Size = Vector3.new(0.4, 3.8, 0.4), CFrame = CFrame.new(wx + dx, roofY + 1.9, wz + dz), Color = trimC, Material = Enum.Material.Metal, Parent = m })
			end
		end
		PartUtil.MakePart({ Name = "WaterTank", Size = Vector3.new(5.4, 4.8, 4.8), CFrame = CFrame.new(wx, roofY + 6.4, wz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(104, 84, 66), Material = Enum.Material.WoodPlanks, Shape = Enum.PartType.Cylinder, Parent = m })
		PartUtil.MakePart({ Name = "TankCap", Size = Vector3.new(0.6, 5.2, 5.2), CFrame = CFrame.new(wx, roofY + 9.4, wz) * CFrame.Angles(0, 0, math.rad(90)), Color = trimC, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	end

	if s.billboard then
		local signFace = if s.facing > 0 then Enum.NormalId.Back else Enum.NormalId.Front
		local bz = frontZ - s.facing * 3.5
		for _, dx in { -4.8, 4.8 } do
			PartUtil.MakePart({ Name = "BillboardLeg", Size = Vector3.new(0.55, 5.0, 0.55), CFrame = CFrame.new(s.x + dx, roofY + 2.5, bz), Color = trimC, Material = Enum.Material.Metal, Parent = m })
		end
		local bb = PartUtil.MakePart({ Name = "BillboardPanel", Size = Vector3.new(13.8, 4.6, 0.6), CFrame = CFrame.new(s.x, roofY + 5.3, bz + s.facing * 0.35), Color = s.signBg, Material = Enum.Material.Metal, Parent = m })
		PartUtil.AddSign(bb, s.billboard, signFace, s.signBg, s.textC, 0.42, 8)
	elseif s.special == "Donut" then
		local dz = frontZ - s.facing * 4.5
		PartUtil.MakePart({ Name = "DonutStand", Size = Vector3.new(1.2, 2.6, 1.2), CFrame = CFrame.new(s.x, roofY + 1.3, dz), Color = trimC, Material = Enum.Material.Metal, Parent = m })
		PartUtil.MakePart({ Name = "GiantDonut", Size = Vector3.new(2.0, 7.2, 7.2), CFrame = CFrame.new(s.x, roofY + 5.4, dz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(168, 128, 86), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Parent = m })
		PartUtil.MakePart({ Name = "DonutFrosting", Size = Vector3.new(2.3, 6.0, 6.0), CFrame = CFrame.new(s.x, roofY + 5.5, dz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(154, 82, 96), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Parent = m })
		PartUtil.MakePart({ Name = "DonutHole", Size = Vector3.new(2.6, 2.2, 2.2), CFrame = CFrame.new(s.x, roofY + 5.4, dz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(36, 30, 34), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Parent = m })
	end
end

function StorefrontBuilder.Build(root: Folder): Folder
	local facades = Instance.new("Folder")
	facades.Name = "Facades"
	facades.Parent = root
	local baseY = WorldAnchors.Y.SidewalkTop
	for _, s in STORE_SPECS do
		local m = Instance.new("Model")
		m.Name = s.name
		local depth = s.depth or 16
		local frontZ = s.z + s.facing * (depth * 0.5)
		if s.enterable then
			StoreInteriorBuilder.BuildEnterableShell(m, s, baseY, frontZ)
		else
			PartUtil.MakePart({ Name = "Body", Size = Vector3.new(s.w, s.h, depth), CFrame = CFrame.new(s.x, baseY + s.h * 0.5, s.z), Color = s.wallC, Material = s.material, Parent = m })
			addGroundFacade(m, s, baseY, frontZ)
		end
		addAwning(m, s, baseY, frontZ)
		addArchitecturalSign(m, s, baseY, frontZ)
		addUpperWindows(m, s, baseY, frontZ)
		addRooftopDetails(m, s, baseY, frontZ)
		m.Parent = facades
	end
	return facades
end

return StorefrontBuilder
