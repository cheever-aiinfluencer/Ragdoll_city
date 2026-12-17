--!strict
-- Builds vibrant GTA / Harbor Heights Main Street storefronts with SmoothPlastic saturated facades,
-- stepped skyline heights, varied parapet trims & canopy overhangs, sky-tinted glass, and bold GothamBlack marquees.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local StoreInteriorBuilder = require(script.Parent:WaitForChild("StoreInteriorBuilder"))

local StorefrontBuilder = {}

local hex = Color3.fromHex
local INK = hex("22304E")
local CREAM = hex("FFF6E3")
local WHITE = hex("F9FBFF")
local SKY_GLASS = hex("8FDDFF")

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
	trimC: Color3,
	textC: Color3,
	signBg: Color3,
	material: Enum.Material,
	awningDepth: number,
	awningKind: "Canopy" | "Striped",
	fins: boolean?,
	billboard: string?,
	special: string?,
	enterable: string?,
}

local STORE_SPECS: { StoreSpec } = {
	-- North row flanking the Workshop Bio-Lab (stepped heights: 35 -> 29 -> 23 | Lab | 21 -> 28 -> 25)
	{
		name = "MetroBank", sign = "METRO   BANK", x = -116, z = -39, w = 28, h = 35, facing = 1,
		wallC = hex("5B8EE6"), baseC = hex("1F325C"), awnC = hex("263B6A"), trimC = hex("FFCB30"),
		textC = hex("FFDF6B"), signBg = hex("192749"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.4, awningKind = "Canopy",
	},
	{
		name = "CityBank", sign = "CITY   BANK", x = -82, z = -46, w = 28, h = 29, depth = 30, facing = 1,
		wallC = hex("F3F7FF"), baseC = hex("1E4DA8"), awnC = hex("29DBBA"), trimC = hex("1E4DA8"),
		textC = hex("FFCB30"), signBg = hex("1B2C52"), material = Enum.Material.SmoothPlastic,
		awningDepth = 5.0, awningKind = "Canopy", billboard = "FIRST  METRO  RESERVE", enterable = "CityBank",
	},
	{
		name = "BurgerBlitz", sign = "BURGER   BLITZ", x = -50, z = -46, w = 26, h = 23, depth = 30, facing = 1,
		wallC = hex("FFD966"), baseC = hex("E5342B"), awnC = hex("FA3E32"), trimC = hex("E5342B"),
		textC = hex("FFE14D"), signBg = hex("241E38"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.6, awningKind = "Striped", billboard = "CHARBROILED  BURGERS  24H", enterable = "BurgerBlitz",
	},
	{
		name = "Donuts", sign = "DONUTS", x = 50, z = -46, w = 26, h = 21, depth = 30, facing = 1,
		wallC = hex("FF86B6"), baseC = hex("C92A76"), awnC = hex("FF3E8A"), trimC = hex("29DBBA"),
		textC = hex("FFF5FA"), signBg = hex("3B1C58"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.3, awningKind = "Striped", special = "Donut", enterable = "Donuts",
	},
	{
		name = "AutoShop", sign = "AUTO   SHOP", x = 82, z = -46, w = 28, h = 28, depth = 30, facing = 1,
		wallC = hex("24B3D1"), baseC = hex("1E3352"), awnC = hex("FFCB30"), trimC = hex("FFCB30"),
		textC = hex("5BF3FF"), signBg = hex("192A46"), material = Enum.Material.SmoothPlastic,
		awningDepth = 5.2, awningKind = "Canopy", billboard = "CUSTOMS  &  BODYWORK", special = "Garage", enterable = "AutoShop",
	},
	{
		name = "HardwareHub", sign = "HARDWARE   HUB", x = 116, z = -39, w = 28, h = 25, facing = 1,
		wallC = hex("F68842"), baseC = hex("28334A"), awnC = hex("E85D26"), trimC = CREAM,
		textC = hex("FFD45A"), signBg = hex("212B40"), material = Enum.Material.SmoothPlastic,
		awningDepth = 3.7, awningKind = "Striped",
	},

	-- South row cleanly split around South Avenue (stepped heights: 24 -> 21 -> 36 | South Ave | 25 -> 31 -> 38)
	{
		name = "Mart247", sign = "24/7   MART", x = -116, z = 39, w = 28, h = 24, facing = -1,
		wallC = hex("32C897"), baseC = hex("1A4654"), awnC = hex("FC3D60"), trimC = WHITE,
		textC = hex("69FFE0"), signBg = hex("1A2D46"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.5, awningKind = "Canopy",
	},
	{
		name = "SunsetCafe", sign = "SUNSET   CAFE", x = -80, z = 39, w = 28, h = 21, facing = -1,
		wallC = hex("FF9A5C"), baseC = hex("2E294E"), awnC = hex("FF5C4D"), trimC = CREAM,
		textC = hex("FFE7A8"), signBg = hex("262142"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.1, awningKind = "Striped",
	},
	{
		name = "NeonArcade", sign = "NEON   ARCADE", x = -42, z = 39, w = 30, h = 36, facing = -1,
		wallC = hex("6840CB"), baseC = hex("231B4C"), awnC = hex("29DBBA"), trimC = hex("FFCB30"),
		textC = hex("5BF3FF"), signBg = hex("1B153E"), material = Enum.Material.SmoothPlastic,
		awningDepth = 5.2, awningKind = "Canopy", fins = true, billboard = "ARCADE  &  PINBALL",
	},
	{
		name = "PawnLoans", sign = "PAWN  &  LOANS", x = 42, z = 44, w = 30, h = 25, depth = 26, facing = -1,
		wallC = hex("EB5B5A"), baseC = hex("2A2344"), awnC = hex("FFCB30"), trimC = hex("FFCB30"),
		textC = hex("FFD84D"), signBg = hex("221D3A"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.4, awningKind = "Canopy", enterable = "PawnLoans",
	},
	{
		name = "MetroGym", sign = "METRO   GYM", x = 80, z = 44, w = 28, h = 31, depth = 26, facing = -1,
		wallC = hex("DCEBFF"), baseC = hex("203256"), awnC = hex("FF742E"), trimC = hex("FF742E"),
		textC = hex("FFB84D"), signBg = hex("1B2A4A"), material = Enum.Material.SmoothPlastic,
		awningDepth = 4.9, awningKind = "Canopy", billboard = "ATHLETIC   CLUB", enterable = "MetroGym",
	},
	{
		name = "PalmHotel", sign = "PALM   HOTEL", x = 116, z = 39, w = 28, h = 38, facing = -1,
		wallC = hex("49C6C5"), baseC = hex("1F3B58"), awnC = CREAM, trimC = hex("FC5484"),
		textC = hex("FFF4D8"), signBg = hex("1E2F4F"), material = Enum.Material.SmoothPlastic,
		awningDepth = 5.4, awningKind = "Canopy", fins = true,
	},
}

local function addBoldType(part: BasePart, text: string, face: Enum.NormalId, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Lettering"
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 18
	gui.MaxDistance = 280
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.78)
	label.Position = UDim2.fromScale(0.04, 0.11)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function addAwning(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local lift = if s.enterable then 0.55 else 0.15
	local d = s.awningDepth
	if s.awningKind == "Canopy" then
		local canopyW = s.w + 1.2
		local y = baseY + 9.45 + lift
		PartUtil.MakePart({
			Name = "Canopy", Size = Vector3.new(canopyW, 0.95, d),
			CFrame = CFrame.new(s.x, y, frontZ + s.facing * (d * 0.5)),
			Color = s.awnC, Material = Enum.Material.SmoothPlastic, Parent = m,
		})
		PartUtil.MakePart({
			Name = "CanopyEdge", Size = Vector3.new(canopyW + 0.2, 0.32, 0.35),
			CFrame = CFrame.new(s.x, y + 0.42, frontZ + s.facing * (d - 0.1)),
			Color = s.trimC, Material = Enum.Material.SmoothPlastic, Parent = m,
		})
	else
		local stripes = 7
		local totalW = s.w - 1.6
		local segW = totalW / stripes
		local tilt = CFrame.Angles(math.rad(s.facing * 13), 0, 0)
		for i = 0, stripes - 1 do
			local sx = s.x - totalW * 0.5 + segW * (i + 0.5)
			local col = if i % 2 == 0 then s.awnC else CREAM
			PartUtil.MakePart({
				Name = "AwningStripe", Size = Vector3.new(segW + 0.04, 0.42, d),
				CFrame = CFrame.new(sx, baseY + 9.05 + lift, frontZ + s.facing * (d * 0.48)) * tilt,
				Color = col, Material = Enum.Material.SmoothPlastic, Parent = m,
			})
		end
		PartUtil.MakePart({
			Name = "AwningValance", Size = Vector3.new(totalW, 0.72, 0.26),
			CFrame = CFrame.new(s.x, baseY + 8.32 + lift, frontZ + s.facing * (d * 0.96)),
			Color = s.awnC, Material = Enum.Material.SmoothPlastic, Parent = m,
		})
	end
end

local function addArchitecturalSign(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local signFace = if s.facing > 0 then Enum.NormalId.Back else Enum.NormalId.Front
	local signW = s.w - 2.4
	local signH = 4.5
	local signY = baseY + 13.35

	-- Bold Harbor-Heights-style full-width GTA marquee with crisp accent trim bars
	PartUtil.MakePart({
		Name = "SignBacking", Size = Vector3.new(signW + 1.0, signH + 0.7, 0.55),
		CFrame = CFrame.new(s.x, signY, frontZ + s.facing * 0.35),
		Color = s.trimC, Material = Enum.Material.SmoothPlastic, Parent = m,
	})
	local board = PartUtil.MakePart({
		Name = "Marquee", Size = Vector3.new(signW, signH, 0.55),
		CFrame = CFrame.new(s.x, signY, frontZ + s.facing * 0.68),
		Color = s.signBg, Material = Enum.Material.SmoothPlastic, Parent = m,
	})
	addBoldType(board, s.sign, signFace, s.textC)

	if s.fins then
		local finH = math.max(12, s.h - 10)
		for _, side in { -1, 1 } do
			PartUtil.MakePart({
				Name = "FacadeFin", Size = Vector3.new(1.5, finH, 1.8),
				CFrame = CFrame.new(s.x + side * (s.w * 0.5 - 0.9), baseY + 8 + finH * 0.5, frontZ + s.facing * 0.75),
				Color = s.trimC, Material = Enum.Material.SmoothPlastic, Parent = m,
			})
		end
	end
end

local function addGroundFacade(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	PartUtil.MakePart({ Name = "BaseWainscot", Size = Vector3.new(s.w + 0.2, 8.8, 0.26), CFrame = CFrame.new(s.x, baseY + 4.4, frontZ + s.facing * 0.12), Color = s.baseC, Material = Enum.Material.SmoothPlastic, Parent = m })
	local doorX = if s.special == "Garage" then s.x - s.w * 0.28 else s.x

	PartUtil.MakePart({ Name = "DoorFrameL", Size = Vector3.new(0.5, 7.8, 0.68), CFrame = CFrame.new(doorX - 2.35, baseY + 3.9, frontZ + s.facing * 0.44), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "DoorFrameR", Size = Vector3.new(0.5, 7.8, 0.68), CFrame = CFrame.new(doorX + 2.35, baseY + 3.9, frontZ + s.facing * 0.44), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "DoorLintel", Size = Vector3.new(5.2, 0.6, 0.72), CFrame = CFrame.new(doorX, baseY + 7.8, frontZ + s.facing * 0.46), Color = s.trimC, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "DoorBack", Size = Vector3.new(4.2, 7.3, 0.14), CFrame = CFrame.new(doorX, baseY + 3.65, frontZ + s.facing * 0.30), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "DoorPanel", Size = Vector3.new(4.2, 7.3, 0.14), CFrame = CFrame.new(doorX, baseY + 3.65, frontZ + s.facing * 0.46), Color = SKY_GLASS, Material = Enum.Material.Glass, Transparency = 0.42, Reflectance = 0.25, Parent = m })
	PartUtil.MakePart({ Name = "DoorHandle", Size = Vector3.new(0.22, 1.4, 0.26), CFrame = CFrame.new(doorX + 1.35, baseY + 3.6, frontZ + s.facing * 0.62), Color = WHITE, Material = Enum.Material.SmoothPlastic, Parent = m })

	if s.special == "Garage" then
		local bayX = s.x + s.w * 0.16
		PartUtil.MakePart({ Name = "GarageFrame", Size = Vector3.new(11.6, 8.0, 0.26), CFrame = CFrame.new(bayX, baseY + 4.0, frontZ + s.facing * 0.34), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
		PartUtil.MakePart({ Name = "GarageRollup", Size = Vector3.new(10.4, 7.4, 0.20), CFrame = CFrame.new(bayX, baseY + 3.7, frontZ + s.facing * 0.48), Color = WHITE, Material = Enum.Material.SmoothPlastic, Parent = m })
		for slat = 1, 4 do
			PartUtil.MakePart({ Name = "GarageSlat", Size = Vector3.new(10.2, 0.20, 0.16), CFrame = CFrame.new(bayX, baseY + slat * 1.45, frontZ + s.facing * 0.60), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
		end
	else
		for _, side in { -1, 1 } do
			local wx = s.x + side * (s.w * 0.30)
			local ww = s.w * 0.26
			PartUtil.MakePart({ Name = "ShopWinFrame", Size = Vector3.new(ww + 0.65, 5.4, 0.18), CFrame = CFrame.new(wx, baseY + 4.7, frontZ + s.facing * 0.30), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinBack", Size = Vector3.new(ww, 4.7, 0.10), CFrame = CFrame.new(wx, baseY + 4.7, frontZ + s.facing * 0.41), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinGlass", Size = Vector3.new(ww, 4.7, 0.12), CFrame = CFrame.new(wx, baseY + 4.7, frontZ + s.facing * 0.53), Color = SKY_GLASS, Material = Enum.Material.Glass, Transparency = 0.44, Reflectance = 0.24, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinMullion", Size = Vector3.new(0.24, 4.8, 0.14), CFrame = CFrame.new(wx, baseY + 4.7, frontZ + s.facing * 0.63), Color = WHITE, Material = Enum.Material.SmoothPlastic, Parent = m })
			PartUtil.MakePart({ Name = "ShopWinSill", Size = Vector3.new(ww + 1.0, 0.5, 0.72), CFrame = CFrame.new(wx, baseY + 1.9, frontZ + s.facing * 0.54), Color = CREAM, Material = Enum.Material.SmoothPlastic, Parent = m })
		end
	end
end

local function addUpperWindows(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local firstY = baseY + 19.0
	for row = 0, 2 do
		local wy = firstY + row * 6.0
		if wy + 2.6 < baseY + s.h then
			for col = -1, 1 do
				local wx = s.x + col * (s.w * 0.28)
				PartUtil.MakePart({ Name = "WinFrame", Size = Vector3.new(4.8, 3.9, 0.18), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.14), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
				PartUtil.MakePart({ Name = "WinBack", Size = Vector3.new(4.1, 3.2, 0.10), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.25), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
				PartUtil.MakePart({ Name = "WinGlass", Size = Vector3.new(4.1, 3.2, 0.12), CFrame = CFrame.new(wx, wy, frontZ + s.facing * 0.37), Color = SKY_GLASS, Material = Enum.Material.Glass, Transparency = 0.40, Reflectance = 0.26, Parent = m })
				PartUtil.MakePart({ Name = "WinSill", Size = Vector3.new(5.2, 0.45, 0.75), CFrame = CFrame.new(wx, wy - 2.05, frontZ + s.facing * 0.42), Color = WHITE, Material = Enum.Material.SmoothPlastic, Parent = m })
			end
		end
	end
end

local function addRooftopDetails(m: Model, s: StoreSpec, baseY: number, frontZ: number)
	local depth = s.depth or 16
	local roofY = baseY + s.h + 1.3
	-- Bold DistrictKit-style colored parapet cap + stepped crown accent
	PartUtil.MakePart({ Name = "RoofCap", Size = Vector3.new(s.w + 1.5, 1.3, depth + 1.5), CFrame = CFrame.new(s.x, baseY + s.h + 0.65, s.z), Color = s.trimC, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "FrontParapetStep", Size = Vector3.new(s.w * 0.58, 1.4, 1.4), CFrame = CFrame.new(s.x, roofY + 0.65, frontZ - s.facing * 0.2), Color = s.baseC, Material = Enum.Material.SmoothPlastic, Parent = m })

	local acX = s.x - s.w * 0.26
	PartUtil.MakePart({ Name = "RoofAC", Size = Vector3.new(4.4, 2.4, 3.4), CFrame = CFrame.new(acX, roofY + 1.2, s.z - s.facing * 2.4), Color = WHITE, Material = Enum.Material.SmoothPlastic, Parent = m })
	PartUtil.MakePart({ Name = "RoofACFan", Size = Vector3.new(2.4, 0.26, 2.4), CFrame = CFrame.new(acX, roofY + 2.52, s.z - s.facing * 2.4), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })

	if s.billboard then
		local signFace = if s.facing > 0 then Enum.NormalId.Back else Enum.NormalId.Front
		local bz = frontZ - s.facing * 3.4
		for _, dx in { -6.2, 6.2 } do
			PartUtil.MakePart({ Name = "BillboardLeg", Size = Vector3.new(0.75, 5.4, 0.75), CFrame = CFrame.new(s.x + dx, roofY + 2.7, bz), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
		end
		PartUtil.MakePart({ Name = "BillboardFrame", Size = Vector3.new(20.4, 5.8, 0.55), CFrame = CFrame.new(s.x, roofY + 6.0, bz + s.facing * 0.2), Color = s.trimC, Material = Enum.Material.SmoothPlastic, Parent = m })
		local bb = PartUtil.MakePart({ Name = "BillboardPanel", Size = Vector3.new(19.4, 4.9, 0.55), CFrame = CFrame.new(s.x, roofY + 6.0, bz + s.facing * 0.5), Color = s.signBg, Material = Enum.Material.SmoothPlastic, Parent = m })
		addBoldType(bb, s.billboard, signFace, s.textC)
	elseif s.special == "Donut" then
		local dz = frontZ - s.facing * 4.2
		PartUtil.MakePart({ Name = "DonutStand", Size = Vector3.new(1.4, 3.0, 1.4), CFrame = CFrame.new(s.x, roofY + 1.5, dz), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
		PartUtil.MakePart({ Name = "GiantDonut", Size = Vector3.new(2.2, 8.2, 8.2), CFrame = CFrame.new(s.x, roofY + 6.1, dz) * CFrame.Angles(0, math.rad(90), 0), Color = hex("F7B955"), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Parent = m })
		PartUtil.MakePart({ Name = "DonutFrosting", Size = Vector3.new(2.5, 7.0, 7.0), CFrame = CFrame.new(s.x, roofY + 6.25, dz) * CFrame.Angles(0, math.rad(90), 0), Color = hex("FF3B8D"), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Parent = m })
		PartUtil.MakePart({ Name = "DonutHole", Size = Vector3.new(2.8, 2.5, 2.5), CFrame = CFrame.new(s.x, roofY + 6.1, dz) * CFrame.Angles(0, math.rad(90), 0), Color = INK, Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Parent = m })
	elseif s.h >= 34 then
		-- Rooftop penthouse volume (echoing Harbor Heights PromenadeFlats skyline silhouette)
		PartUtil.MakePart({ Name = "RoofPenthouse", Size = Vector3.new(s.w * 0.52, 4.6, depth * 0.48), CFrame = CFrame.new(s.x + 2.2, roofY + 2.3, s.z - s.facing * 1.2), Color = INK, Material = Enum.Material.SmoothPlastic, Parent = m })
		PartUtil.MakePart({ Name = "PenthouseCap", Size = Vector3.new(s.w * 0.56, 0.7, depth * 0.52), CFrame = CFrame.new(s.x + 2.2, roofY + 4.95, s.z - s.facing * 1.2), Color = CREAM, Material = Enum.Material.SmoothPlastic, Parent = m })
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
