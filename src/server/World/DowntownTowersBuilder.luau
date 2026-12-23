--!strict
-- Builds the playable North-West and North-East Downtown High-Rise Districts with drivable cross-streets
-- (Skyline Blvd Z=-130, West/East Downtown Aves X=±282), 14 tall skyscrapers, Apex Tower Lobby & Espresso Bar,
-- and the drivable 2-story Downtown Multi-Level Parking Garage with Rooftop Expressway Stunt Jump.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))
local StuntRampsAndTrees = require(script.Parent:WaitForChild("StuntRampsAndTrees"))

local DowntownTowersBuilder = {}

type SlidingPiece = { Part: Part, Closed: CFrame, Open: CFrame }
type TowerSpec = {
	Name: string,
	X: number,
	Z: number,
	W: number,
	H: number,
	D: number,
	StyleIdx: number,
	CanopyDir: "N" | "S" | "E" | "W",
	HasSpire: boolean?,
}
type FacadeStyle = {
	Wall: Color3,
	Mat: Enum.Material,
	Refl: number,
	Spandrel: Color3,
	Mullion: Color3,
	Accent: Color3,
}

local ROAD_Y = WorldAnchors.Y.RoadTop -- 0.2
local SW_Y = WorldAnchors.Y.SidewalkTop -- 0.6
local MARK_Y = ROAD_Y + 0.1 -- 0.3 (top = 0.4, +0.20 above RoadTop)
local DECK2_Y = WorldAnchors.Districts.HighwayOverpass.DeckY -- 14.2
local DOOR_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local ASPHALT_C = Color3.fromRGB(46, 48, 52)
local SIDEWALK_C = Color3.fromRGB(150, 148, 142)
local PLAZA_C = Color3.fromRGB(160, 158, 152)
local YELLOW_C = Color3.fromRGB(204, 168, 56)
local WHITE_C = Color3.fromRGB(214, 214, 210)
local STEEL_C = Color3.fromRGB(38, 42, 48)
local GARAGE_CONC_C = Color3.fromRGB(122, 124, 128)
local GARAGE_DARK_C = Color3.fromRGB(78, 82, 88)
local LAMP_GLOW_C = Color3.fromRGB(255, 228, 174)

local STYLES: { FacadeStyle } = {
	{ Wall = Color3.fromRGB(48, 72, 92), Mat = Enum.Material.Glass, Refl = 0.38, Spandrel = Color3.fromRGB(142, 144, 148), Mullion = Color3.fromRGB(30, 34, 40), Accent = Color3.fromRGB(96, 198, 255) },
	{ Wall = Color3.fromRGB(164, 156, 144), Mat = Enum.Material.Limestone, Refl = 0.0, Spandrel = Color3.fromRGB(72, 76, 84), Mullion = Color3.fromRGB(46, 50, 56), Accent = Color3.fromRGB(246, 206, 128) },
	{ Wall = Color3.fromRGB(38, 46, 56), Mat = Enum.Material.Glass, Refl = 0.34, Spandrel = Color3.fromRGB(58, 64, 72), Mullion = Color3.fromRGB(24, 28, 34), Accent = Color3.fromRGB(82, 224, 204) },
	{ Wall = Color3.fromRGB(92, 108, 122), Mat = Enum.Material.Metal, Refl = 0.20, Spandrel = Color3.fromRGB(48, 54, 62), Mullion = Color3.fromRGB(32, 36, 42), Accent = Color3.fromRGB(255, 196, 98) },
	{ Wall = Color3.fromRGB(62, 86, 98), Mat = Enum.Material.Glass, Refl = 0.36, Spandrel = Color3.fromRGB(162, 160, 154), Mullion = Color3.fromRGB(36, 42, 48), Accent = Color3.fromRGB(124, 214, 255) },
}

local function mk(parent: Instance, name: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, nocoll: boolean?, noShadow: boolean?, refl: number?, transp: number?): Part
	return PartUtil.MakePart({
		Name = name,
		Size = sz,
		CFrame = cf,
		Color = col,
		Material = mat or Enum.Material.SmoothPlastic,
		CanCollide = if nocoll then false else true,
		CastShadow = if noShadow then false else nil,
		Reflectance = refl,
		Transparency = transp,
		Parent = parent,
	})
end

local function makeSlab(parent: Instance, name: string, x0: number, x1: number, z0: number, z1: number, topY: number, col: Color3, mat: Enum.Material)
	local sx, sz = math.abs(x1 - x0), math.abs(z1 - z0)
	if sx < 0.1 or sz < 0.1 then return end
	PartUtil.MakePart({
		Name = name,
		Size = Vector3.new(sx, topY, sz),
		CFrame = CFrame.new((x0 + x1) * 0.5, topY * 0.5, (z0 + z1) * 0.5),
		Color = col,
		Material = mat,
		CastShadow = false,
		Parent = parent,
	})
end

local function makePrompt(parent: BasePart, name: string, actionText: string, objectText: string, dist: number, holdSec: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = dist
	prompt.HoldDuration = holdSec or 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function wireSlidingDoor(trigger: BasePart, pieces: { SlidingPiece }, title: string)
	local prompt = makePrompt(trigger, "DoorPrompt", "Open Door", title, 11, 0)
	local isOpen, token = false, 0
	local function setOpen(open: boolean)
		if isOpen == open then return end
		isOpen = open
		token += 1
		local myToken = token
		prompt.ActionText = if open then "Close Door" else "Open Door"
		for _, item in pieces do
			if open then item.Part.CanCollide = false end
			local tw = TweenService:Create(item.Part, DOOR_TWEEN, { CFrame = if open then item.Open else item.Closed })
			tw:Play()
			if not open then
				tw.Completed:Once(function()
					if not isOpen and token == myToken and item.Part.Parent then item.Part.CanCollide = true end
				end)
			end
		end
		if open then
			task.delay(6.0, function()
				if isOpen and token == myToken and trigger.Parent then setOpen(false) end
			end)
		end
	end
	prompt.Triggered:Connect(function() setOpen(not isOpen) end)
end

local function addSlidingDoubleDoor(parent: Model, centerPos: Vector3, yawDeg: number, doorW: number, doorH: number, title: string)
	local cf = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local glassC, darkC, handleC = Color3.fromRGB(162, 206, 228), Color3.fromRGB(34, 38, 44), Color3.fromRGB(204, 198, 182)
	local leafW = doorW * 0.48
	mk(parent, "DoorFrameL", Vector3.new(0.24, doorH, 1.2), cf * CFrame.new(-doorW * 0.5, doorH * 0.5, 0), darkC, Enum.Material.Metal)
	mk(parent, "DoorFrameR", Vector3.new(0.24, doorH, 1.2), cf * CFrame.new(doorW * 0.5, doorH * 0.5, 0), darkC, Enum.Material.Metal)
	mk(parent, "DoorFrameTop", Vector3.new(doorW + 0.3, 0.28, 1.2), cf * CFrame.new(0, doorH, 0), darkC, Enum.Material.Metal)
	local pieces: { SlidingPiece } = {}
	for _, side in { -1, 1 } do
		local cX, oX = side * (leafW * 0.5 + 0.04), side * (leafW * 1.48)
		local closedCF = cf * CFrame.new(cX, doorH * 0.5, 0)
		local openCF = cf * CFrame.new(oX, doorH * 0.5, 0)
		local leaf = mk(parent, if side < 0 then "DoorLeafL" else "DoorLeafR", Vector3.new(leafW, doorH - 0.16, 0.16), closedCF, glassC, Enum.Material.Glass, false, nil, 0.25, 0.45)
		local hClosed = cf * CFrame.new(side * 0.45, 3.8, 0.16)
		local hOpen = cf * CFrame.new(side * (0.45 + leafW * 0.96), 3.8, 0.16)
		local handle = mk(parent, "DoorHandle", Vector3.new(0.14, 1.4, 0.22), hClosed, handleC, Enum.Material.Metal, true)
		table.insert(pieces, { Part = leaf, Closed = closedCF, Open = openCF })
		table.insert(pieces, { Part = handle, Closed = hClosed, Open = hOpen })
	end
	local trigger = mk(parent, "DoorTrigger", Vector3.new(doorW * 0.75, 4.2, 2.2), cf * CFrame.new(0, 3.6, 0), darkC, Enum.Material.SmoothPlastic, true, true, nil, 1)
	wireSlidingDoor(trigger, pieces, title)
end

local function addDowntownLamp(parent: Instance, name: string, pos: Vector3, armDir: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	local dir = Vector3.new(armDir.X, 0, armDir.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, 1) else dir = dir.Unit end
	local yaw = math.atan2(-dir.Z, dir.X)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	mk(m, "Base", Vector3.new(1.2, 0.7, 1.2), cf * CFrame.new(0, 0.35, 0), Color3.fromRGB(64, 68, 74), Enum.Material.Concrete)
	mk(m, "Pole", Vector3.new(0.48, 13.5, 0.48), cf * CFrame.new(0, 7.1, 0), STEEL_C, Enum.Material.Metal)
	mk(m, "Arm", Vector3.new(4.2, 0.34, 0.34), cf * CFrame.new(2.1, 13.7, 0), STEEL_C, Enum.Material.Metal)
	local head = mk(m, "LampHead", Vector3.new(1.6, 0.28, 0.9), cf * CFrame.new(3.8, 13.38, 0), LAMP_GLOW_C, Enum.Material.Neon, true, true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = LAMP_GLOW_C, 0.6, 26, false, head
	m.Parent = parent
end

local function addPlazaPlanter(parent: Instance, name: string, pos: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	mk(m, "PlanterBox", Vector3.new(5.4, 1.4, 5.4), CFrame.new(pos + Vector3.new(0, 0.7, 0)), Color3.fromRGB(124, 122, 116), Enum.Material.Concrete)
	mk(m, "Soil", Vector3.new(4.6, 0.2, 4.6), CFrame.new(pos + Vector3.new(0, 1.45, 0)), Color3.fromRGB(76, 62, 48), Enum.Material.Ground, true)
	PartUtil.MakePart({ Name = "Trunk", Size = Vector3.new(6.8, 0.9, 0.9), CFrame = CFrame.new(pos + Vector3.new(0, 4.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(74, 56, 42), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	PartUtil.MakePart({ Name = "Canopy", Size = Vector3.new(6.2, 4.2, 6.2), CFrame = CFrame.new(pos + Vector3.new(0, 9.0, 0)), Color = Color3.fromRGB(58, 86, 50), Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	m.Parent = parent
end

local function addDashedLineX(parent: Instance, x0: number, x1: number, zCenter: number)
	for x = x0 + 6, x1 - 6, 14 do
		mk(parent, "DashX", Vector3.new(7.0, 0.2, 0.45), CFrame.new(x, MARK_Y, zCenter), YELLOW_C, Enum.Material.Concrete, true, true)
	end
end

local function addDashedLineZ(parent: Instance, z0: number, z1: number, xCenter: number)
	for z = z0 + 6, z1 - 6, 14 do
		mk(parent, "DashZ", Vector3.new(0.45, 0.2, 7.0), CFrame.new(xCenter, MARK_Y, z), YELLOW_C, Enum.Material.Concrete, true, true)
	end
end

local function addCrosswalkX(parent: Instance, xPos: number, zCenter: number, halfRoadW: number)
	for oz = -(halfRoadW - 2.6), (halfRoadW - 2.6), 3.6 do
		mk(parent, "CrosswalkX", Vector3.new(5.4, 0.2, 1.7), CFrame.new(xPos, MARK_Y, zCenter + oz), WHITE_C, Enum.Material.Concrete, true, true)
	end
end

local function addCrosswalkZ(parent: Instance, zPos: number, xCenter: number, halfRoadW: number)
	for ox = -(halfRoadW - 2.6), (halfRoadW - 2.6), 3.6 do
		mk(parent, "CrosswalkZ", Vector3.new(1.7, 0.2, 5.4), CFrame.new(xCenter + ox, MARK_Y, zPos), WHITE_C, Enum.Material.Concrete, true, true)
	end
end

local function buildStreetsAndPlazas(parent: Folder)
	local streets = Instance.new("Folder")
	streets.Name = "DowntownStreetsAndPlazas"
	streets.Parent = parent

	-- 1. Skyline Blvd (Z = -130, width 28 -> Z[-144, -116], RoadTop = 0.2)
	-- Connects West Industrial Ave (-403) -> Twin North Conn West (-158), and Twin North Conn East (158) -> East Expressway Ave (403)
	makeSlab(streets, "WestSkylineBlvd", -403, -158, -144, -116, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(streets, "EastSkylineBlvd", 158, 403, -144, -116, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)

	-- 2. West Downtown Ave (X = -282, width 26 -> X[-295, -269]) & East Downtown Ave (X = 282 -> X[269, 295])
	-- Split cleanly at Z=-144 and Z=-116 so ZERO asphalt overlaps Skyline Blvd!
	makeSlab(streets, "WestDowntownAve_N", -295, -269, -203, -144, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(streets, "WestDowntownAve_S", -295, -269, -116, -60, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(streets, "EastDowntownAve_N", 269, 295, -203, -144, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	makeSlab(streets, "EastDowntownAve_S", 269, 295, -116, -60, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)

	-- South avenue end curbs & street signs cleanly terminating at Z=-60 (before Construction/Overpass fence at Z=-56)
	for _, ax in { -282, 282 } do
		makeSlab(streets, "AveEndApron_" .. ax, ax - 13, ax + 13, -60, -58, SW_Y, SIDEWALK_C, Enum.Material.Concrete)
		mk(streets, "AveEndBarrier_" .. ax, Vector3.new(24, 2.2, 1.0), CFrame.new(ax, SW_Y + 1.1, -59.0), Color3.fromRGB(196, 152, 40), Enum.Material.Concrete)
		local signPost = mk(streets, "SkylineSignPost_" .. ax, Vector3.new(0.45, 9.5, 0.45), CFrame.new(ax + (if ax < 0 then -14.5 else 14.5), SW_Y + 4.75, -146.5), STEEL_C, Enum.Material.Metal)
		local signBlade = mk(streets, "SkylineSignBlade_" .. ax, Vector3.new(8.2, 1.4, 0.35), signPost.CFrame * CFrame.new(0, 4.2, 0), Color3.fromRGB(22, 96, 58), Enum.Material.Metal, true)
		PartUtil.AddSign(signBlade, "SKYLINE BLVD", Enum.NormalId.Front, Color3.fromRGB(22, 96, 58), WHITE_C, 0.1, 4)
		PartUtil.AddSign(signBlade, "SKYLINE BLVD", Enum.NormalId.Back, Color3.fromRGB(22, 96, 58), WHITE_C, 0.1, 4)
	end

	-- Yellow dashed centerlines & crosswalks (Y = 0.3, CanCollide = false)
	addDashedLineX(streets, -390, -304, -130)
	addDashedLineX(streets, -260, -170, -130)
	addDashedLineX(streets, 170, 260, -130)
	addDashedLineX(streets, 304, 390, -130)
	addDashedLineZ(streets, -194, -152, -282)
	addDashedLineZ(streets, -108, -64, -282)
	addDashedLineZ(streets, -194, -152, 282)
	addDashedLineZ(streets, -108, -64, 282)

	for _, cwx in { -394, -300, -264, -166, 166, 264, 300, 394 } do
		addCrosswalkX(streets, cwx, -130, 14)
	end
	for _, ax in { -282, 282 } do
		addCrosswalkZ(streets, -198, ax, 13)
		addCrosswalkZ(streets, -149, ax, 13)
		addCrosswalkZ(streets, -111, ax, 13)
	end

	-- 3. Watertight Non-Overlapping Concrete Sidewalk Plazas (SidewalkTop = 0.6)
	-- Strictly clear of On-Ramps (Z[-207,-189]), Apex Tower Marble Floor (X[204,240],Z[-182,-154]), and Garage Driveway (X[-231,-213],Z[-151,-144])
	local plazaSlabs = {
		-- West Downtown North Blocks
		{ "Plaza_W_NW", -395, -295, -189, -144 },
		{ "Plaza_W_NW_Corner", -395, -374, -195, -189 },
		{ "Plaza_W_NE_W", -269, -231, -189, -144 },
		{ "Plaza_W_NE_Mid", -231, -213, -189, -151 },
		{ "Plaza_W_NE_E", -213, -163, -189, -144 },
		{ "Plaza_W_NE_North", -255, -163, -195, -189 },
		-- West Downtown South Blocks
		{ "Plaza_W_SW", -395, -295, -116, -58 },
		{ "Plaza_W_SE", -269, -163, -116, -58 },
		-- East Downtown North Blocks (split cleanly around Apex Tower marble floor X[204,240], Z[-182,-154])
		{ "Plaza_E_NW_W", 163, 204, -189, -144 },
		{ "Plaza_E_NW_E", 240, 269, -189, -144 },
		{ "Plaza_E_NW_Front", 204, 240, -154, -144 },
		{ "Plaza_E_NW_Back", 204, 240, -189, -182 },
		{ "Plaza_E_NW_North", 163, 255, -195, -189 },
		{ "Plaza_E_NE", 295, 395, -189, -144 },
		{ "Plaza_E_NE_Corner", 374, 395, -195, -189 },
		-- East Downtown South Blocks
		{ "Plaza_E_SW", 163, 269, -116, -58 },
		{ "Plaza_E_SE", 295, 395, -116, -58 },
	}
	for _, ps in plazaSlabs do
		makeSlab(streets, ps[1], ps[2], ps[3], ps[4], ps[5], SW_Y, PLAZA_C, Enum.Material.Concrete)
	end

	-- 4. Downtown Streetlights & Plaza Planter Trees flanking Skyline Blvd & West/East Downtown Aves
	for _, lx in { -368, -320, -244, -184, 184, 244, 320, 368 } do
		addDowntownLamp(streets, "SkylineLampN_" .. lx, Vector3.new(lx, SW_Y, -146.2), Vector3.new(0, 0, 1))
		addDowntownLamp(streets, "SkylineLampS_" .. lx, Vector3.new(lx, SW_Y, -113.8), Vector3.new(0, 0, -1))
	end
	for _, lz in { -172, -88 } do
		addDowntownLamp(streets, "WestAveLampW_" .. lz, Vector3.new(-297.2, SW_Y, lz), Vector3.new(1, 0, 0))
		addDowntownLamp(streets, "WestAveLampE_" .. lz, Vector3.new(-266.8, SW_Y, lz), Vector3.new(-1, 0, 0))
		addDowntownLamp(streets, "EastAveLampW_" .. lz, Vector3.new(266.8, SW_Y, lz), Vector3.new(1, 0, 0))
		addDowntownLamp(streets, "EastAveLampE_" .. lz, Vector3.new(297.2, SW_Y, lz), Vector3.new(-1, 0, 0))
	end

	local planters = {
		Vector3.new(-344, SW_Y, -147.5), Vector3.new(-256, SW_Y, -147.5), Vector3.new(-168, SW_Y, -147.5),
		Vector3.new(-344, SW_Y, -112.5), Vector3.new(-216, SW_Y, -112.5),
		Vector3.new(200, SW_Y, -147.5), Vector3.new(252, SW_Y, -147.5), Vector3.new(346, SW_Y, -147.5),
		Vector3.new(216, SW_Y, -112.5), Vector3.new(346, SW_Y, -112.5),
	}
	for pIdx, pt in planters do
		addPlazaPlanter(streets, "DowntownPlanter_" .. pIdx, pt)
	end
end

-- Builds a tall playable skyscraper on top of the 0.6 sidewalk plaza with reflective curtain wall,
-- concrete spandrel bands, metal corner mullions, lit ground-floor lobby band, and street canopy.
local function buildSkyscraper(parent: Folder, spec: TowerSpec)
	local m = Instance.new("Model")
	m.Name = spec.Name
	local st = STYLES[((spec.StyleIdx - 1) % #STYLES) + 1]
	local lobbyH = 11.0
	local upperH = spec.H - lobbyH

	-- Lit ground-floor lobby podium (glowing glass band framed by dark architectural piers)
	mk(m, "LobbyCore", Vector3.new(spec.W - 1.2, lobbyH, spec.D - 1.2), CFrame.new(spec.X, SW_Y + lobbyH * 0.5, spec.Z), Color3.fromRGB(246, 224, 172), Enum.Material.Neon, false, true)
	mk(m, "LobbyGlassShell", Vector3.new(spec.W - 0.3, lobbyH - 1.4, spec.D - 0.3), CFrame.new(spec.X, SW_Y + lobbyH * 0.5, spec.Z), Color3.fromRGB(82, 118, 138), Enum.Material.Glass, false, nil, 0.32, 0.45)
	mk(m, "LobbyBelt", Vector3.new(spec.W + 0.8, 1.8, spec.D + 0.8), CFrame.new(spec.X, SW_Y + lobbyH + 0.4, spec.Z), st.Spandrel, Enum.Material.Concrete)

	-- Street-level cantilevered entrance canopy facing the adjacent Downtown street
	local cOffX, cOffZ = 0, 0
	local cSz = Vector3.new(14, 0.7, 4.6)
	if spec.CanopyDir == "S" then
		cOffZ = spec.D * 0.5 + 2.2
	elseif spec.CanopyDir == "N" then
		cOffZ = -(spec.D * 0.5 + 2.2)
	elseif spec.CanopyDir == "E" then
		cOffX = spec.W * 0.5 + 2.2
		cSz = Vector3.new(4.6, 0.7, 14)
	else
		cOffX = -(spec.W * 0.5 + 2.2)
		cSz = Vector3.new(4.6, 0.7, 14)
	end
	mk(m, "EntryCanopy", cSz, CFrame.new(spec.X + cOffX, SW_Y + 9.2, spec.Z + cOffZ), st.Mullion, Enum.Material.Metal)
	mk(m, "CanopyTrim", Vector3.new(cSz.X + 0.2, 0.25, cSz.Z + 0.2), CFrame.new(spec.X + cOffX, SW_Y + 9.65, spec.Z + cOffZ), st.Accent, Enum.Material.Neon, true, true)

	-- Tall main glass/limestone shaft
	local shaftBaseY = SW_Y + lobbyH
	mk(m, "TowerShaft", Vector3.new(spec.W, upperH, spec.D), CFrame.new(spec.X, shaftBaseY + upperH * 0.5, spec.Z), st.Wall, st.Mat, false, nil, st.Refl)

	-- Horizontal concrete spandrel floor bands
	local stepY = if spec.H >= 115 then 18 else 15
	for bandY = shaftBaseY + 14, SW_Y + spec.H - 8, stepY do
		mk(m, "SpandrelBand", Vector3.new(spec.W + 0.9, 1.8, spec.D + 0.9), CFrame.new(spec.X, bandY, spec.Z), st.Spandrel, Enum.Material.Concrete)
	end

	-- 4 vertical metal corner mullions
	local hx, hz = spec.W * 0.5 + 0.15, spec.D * 0.5 + 0.15
	for _, sx in { -hx, hx } do
		for _, sz in { -hz, hz } do
			mk(m, "CornerMullion", Vector3.new(1.1, spec.H, 1.1), CFrame.new(spec.X + sx, SW_Y + spec.H * 0.5, spec.Z + sz), st.Mullion, Enum.Material.Metal)
		end
	end

	-- Rooftop parapet, crown neon trim, mechanical penthouse & optional aviation spire
	local roofY = SW_Y + spec.H
	mk(m, "RoofParapet", Vector3.new(spec.W + 1.2, 2.2, spec.D + 1.2), CFrame.new(spec.X, roofY + 1.1, spec.Z), st.Spandrel, Enum.Material.Concrete)
	mk(m, "CrownAccent", Vector3.new(spec.W + 1.4, 0.45, spec.D + 1.4), CFrame.new(spec.X, roofY + 2.4, spec.Z), st.Accent, Enum.Material.Neon, true, true)
	local phH = 6.0 + (spec.StyleIdx % 3) * 2.5
	mk(m, "MechPenthouse", Vector3.new(spec.W * 0.54, phH, spec.D * 0.54), CFrame.new(spec.X, roofY + 2.2 + phH * 0.5, spec.Z), Color3.fromRGB(64, 68, 74), Enum.Material.Metal)
	if spec.HasSpire then
		local spireH = 22
		local spireBase = roofY + 2.2 + phH
		mk(m, "TowerSpire", Vector3.new(1.0, spireH, 1.0), CFrame.new(spec.X, spireBase + spireH * 0.5, spec.Z), Color3.fromRGB(108, 114, 122), Enum.Material.Metal, true)
		PartUtil.MakePart({ Name = "AviationBeacon", Size = Vector3.new(1.6, 1.6, 1.6), CFrame = CFrame.new(spec.X, spireBase + spireH + 0.8, spec.Z), Color = Color3.fromRGB(220, 42, 42), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	end
	m.Parent = parent
end

-- EXPLORABLE #1: Apex Tower Lobby & Espresso Bar (East Downtown at X=222, Z=-168, facing South onto Skyline Blvd)
local function buildApexTowerLobby(parent: Folder)
	local m = Instance.new("Model")
	m.Name = "ApexTowerLobbyAndCafe"
	local cx, cz = 222, -168
	local w, d, lobbyH = 36, 28, 13
	local frontZ, backZ = cz + d * 0.5, cz - d * 0.5 -- frontZ = -154, backZ = -182
	local floorTop = SW_Y -- 0.6
	local marbleC = Color3.fromRGB(236, 234, 228)
	local trimC = Color3.fromRGB(36, 42, 52)
	local goldC = Color3.fromRGB(218, 182, 94)
	local walnutC = Color3.fromRGB(88, 58, 38)
	local glassC = Color3.fromRGB(142, 194, 224)

	-- Polished marble ground lobby floor (top = 0.6, sits cleanly in cutout of Plaza_E_NW with ZERO Z-fighting!)
	makeSlab(m, "LobbyMarbleFloor", cx - w * 0.5, cx + w * 0.5, backZ, frontZ, floorTop, marbleC, Enum.Material.Marble)
	-- Inset dark slate center medallion rug (top = 0.82, +0.22 above floorTop -> zero Z-fighting!)
	mk(m, "LobbyCenterRug", Vector3.new(12, 0.22, 10), CFrame.new(cx, floorTop + 0.11, cz + 2), Color3.fromRGB(48, 56, 68), Enum.Material.Fabric, true, true)

	-- Outer lobby walls & ceiling (South glass storefront with working 8-stud sliding double door)
	local midY = floorTop + lobbyH * 0.5
	mk(m, "BackWall", Vector3.new(w, lobbyH, 1.2), CFrame.new(cx, midY, backZ + 0.6), Color3.fromRGB(224, 220, 212), Enum.Material.Marble)
	mk(m, "WestWall", Vector3.new(1.2, lobbyH, d - 1.2), CFrame.new(cx - w * 0.5 + 0.6, midY, cz), Color3.fromRGB(224, 220, 212), Enum.Material.Marble)
	mk(m, "EastWall", Vector3.new(1.2, lobbyH, d - 1.2), CFrame.new(cx + w * 0.5 - 0.6, midY, cz), Color3.fromRGB(224, 220, 212), Enum.Material.Marble)
	mk(m, "LobbyCeiling", Vector3.new(w, 1.0, d), CFrame.new(cx, floorTop + lobbyH + 0.5, cz), Color3.fromRGB(242, 240, 236), Enum.Material.Concrete)

	local sideW = (w - 8.0) * 0.5 -- 14
	for _, side in { -1, 1 } do
		local sx = cx + side * (4.0 + sideW * 0.5)
		mk(m, "FrontBase", Vector3.new(sideW, 2.0, 1.0), CFrame.new(sx, floorTop + 1.0, frontZ - 0.5), trimC, Enum.Material.Concrete)
		mk(m, "FrontHeader", Vector3.new(sideW, 2.8, 1.0), CFrame.new(sx, floorTop + lobbyH - 1.4, frontZ - 0.5), trimC, Enum.Material.Metal)
		mk(m, "FrontGlass", Vector3.new(sideW - 1.4, lobbyH - 4.8, 0.18), CFrame.new(sx, floorTop + 6.1, frontZ - 0.5), glassC, Enum.Material.Glass, false, nil, 0.30, 0.52)
	end
	mk(m, "DoorHeader", Vector3.new(8.0, 3.8, 1.0), CFrame.new(cx, floorTop + lobbyH - 1.9, frontZ - 0.5), trimC, Enum.Material.Metal)
	addSlidingDoubleDoor(m, Vector3.new(cx, floorTop, frontZ - 0.5), 0, 8.0, 9.0, "Apex Tower Lobby")

	-- Grand South entry canopy & glowing "APEX TOWER — ESPRESSO BAR" marquee sign
	mk(m, "EntryCanopy", Vector3.new(18, 0.8, 5.4), CFrame.new(cx, floorTop + 10.6, frontZ + 2.6), trimC, Enum.Material.Metal)
	mk(m, "CanopyGoldTrim", Vector3.new(18.4, 0.28, 5.6), CFrame.new(cx, floorTop + 11.1, frontZ + 2.6), goldC, Enum.Material.Neon, true, true)
	local signBoard = mk(m, "ApexMarqueeSign", Vector3.new(20, 2.8, 0.55), CFrame.new(cx, floorTop + 12.6, frontZ + 5.1), Color3.fromRGB(20, 26, 36), Enum.Material.Metal)
	PartUtil.AddSign(signBoard, "APEX TOWER — ESPRESSO BAR", Enum.NormalId.Back, Color3.fromRGB(18, 26, 38), goldC, 0.06, 6)

	-- Tall 118-stud Reflective Glass Skyscraper Shaft rising cleanly above the Lobby (Y = 14.6 to 118.6)
	local shaftBaseY = floorTop + lobbyH + 1.0 -- 14.6
	local shaftH = 104.0 -- top at 118.6 (~118 studs tall!)
	mk(m, "ApexTowerShaft", Vector3.new(w - 1.2, shaftH, d - 1.2), CFrame.new(cx, shaftBaseY + shaftH * 0.5, cz), Color3.fromRGB(46, 76, 102), Enum.Material.Glass, false, nil, 0.40)
	for bandY = shaftBaseY + 14, shaftBaseY + shaftH - 8, 16 do
		mk(m, "ApexSpandrel", Vector3.new(w + 0.4, 1.8, d + 0.4), CFrame.new(cx, bandY, cz), Color3.fromRGB(152, 156, 162), Enum.Material.Concrete)
	end
	for _, mx in { -(w * 0.5 - 0.4), (w * 0.5 - 0.4) } do
		for _, mz in { -(d * 0.5 - 0.4), (d * 0.5 - 0.4) } do
			mk(m, "ApexMullion", Vector3.new(1.1, shaftH, 1.1), CFrame.new(cx + mx, shaftBaseY + shaftH * 0.5, cz + mz), trimC, Enum.Material.Metal)
		end
	end
	local topY = shaftBaseY + shaftH
	mk(m, "ApexCrown", Vector3.new(w + 0.6, 3.0, d + 0.6), CFrame.new(cx, topY + 1.5, cz), trimC, Enum.Material.Metal)
	mk(m, "ApexCrownNeon", Vector3.new(w + 1.0, 0.65, d + 1.0), CFrame.new(cx, topY + 3.3, cz), Color3.fromRGB(96, 206, 255), Enum.Material.Neon, true, true)
	mk(m, "ApexPenthouse", Vector3.new(18, 8, 14), CFrame.new(cx, topY + 7.0, cz), Color3.fromRGB(58, 64, 74), Enum.Material.Metal)
	mk(m, "ApexSpire", Vector3.new(1.1, 24, 1.1), CFrame.new(cx, topY + 23.0, cz), Color3.fromRGB(122, 128, 136), Enum.Material.Metal, true)
	PartUtil.MakePart({ Name = "ApexBeacon", Size = Vector3.new(1.8, 1.8, 1.8), CFrame = CFrame.new(cx, topY + 35.8, cz), Color = Color3.fromRGB(224, 42, 42), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })

	-- Warm recessed lobby ceiling lights
	for _, ldx in { -9, 0, 9 } do
		for _, ldz in { -5.5, 5.5 } do
			local lamp = mk(m, "LobbyLight", Vector3.new(3.6, 0.22, 2.4), CFrame.new(cx + ldx, floorTop + lobbyH - 0.14, cz + ldz), Color3.fromRGB(255, 240, 210), Enum.Material.Neon, true, true)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = Color3.fromRGB(255, 236, 204), 30, 1.35, false, lamp
		end
	end

	-- North-wall Elevator Bank (3 brushed-steel elevators with lit floor indicator bars)
	for eIdx, edx in { -6.5, 0, 6.5 } do
		local ex = cx + edx
		mk(m, "ElevatorFrame_" .. eIdx, Vector3.new(5.0, 9.2, 0.6), CFrame.new(ex, floorTop + 4.6, backZ + 1.4), trimC, Enum.Material.Metal)
		mk(m, "ElevatorDoorL_" .. eIdx, Vector3.new(2.0, 8.6, 0.25), CFrame.new(ex - 1.05, floorTop + 4.3, backZ + 1.75), Color3.fromRGB(168, 174, 182), Enum.Material.Metal)
		mk(m, "ElevatorDoorR_" .. eIdx, Vector3.new(2.0, 8.6, 0.25), CFrame.new(ex + 1.05, floorTop + 4.3, backZ + 1.75), Color3.fromRGB(168, 174, 182), Enum.Material.Metal)
		mk(m, "ElevatorIndicator_" .. eIdx, Vector3.new(2.2, 0.45, 0.2), CFrame.new(ex, floorTop + 9.8, backZ + 1.65), goldC, Enum.Material.Neon, true, true)
	end

	-- West wing Seating Lounge (modern leather sofas, glass coffee table, indoor ficus planter)
	local lx = cx - 12.2
	mk(m, "LoungeSofaN", Vector3.new(2.8, 1.8, 9.0), CFrame.new(lx - 2.2, floorTop + 0.9, cz + 1.0), Color3.fromRGB(58, 66, 78), Enum.Material.Fabric)
	mk(m, "LoungeSofaBack", Vector3.new(0.8, 2.0, 9.0), CFrame.new(lx - 3.3, floorTop + 2.2, cz + 1.0), Color3.fromRGB(48, 54, 66), Enum.Material.Fabric)
	mk(m, "LoungeTable", Vector3.new(2.6, 1.4, 5.4), CFrame.new(lx + 1.4, floorTop + 0.7, cz + 1.0), Color3.fromRGB(158, 200, 224), Enum.Material.Glass, false, nil, 0.3, 0.4)
	mk(m, "LoungeChair", Vector3.new(2.8, 1.8, 3.0), CFrame.new(lx + 1.4, floorTop + 0.9, cz - 5.2), Color3.fromRGB(148, 96, 56), Enum.Material.Fabric)
	mk(m, "LobbyPlanter", Vector3.new(2.6, 2.4, 2.6), CFrame.new(cx - 14.5, floorTop + 1.2, frontZ - 3.2), trimC, Enum.Material.Concrete)
	PartUtil.MakePart({ Name = "LobbyFicus", Size = Vector3.new(3.4, 3.8, 3.4), CFrame = CFrame.new(cx - 14.5, floorTop + 4.4, frontZ - 3.2), Color = Color3.fromRGB(54, 96, 56), Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })

	-- East wing Espresso Bar & Cafe Counter + Robbable Cash Register + AlarmBeacon
	local barX, barZ = cx + 10.6, cz + 1.5
	mk(m, "EspressoCounter", Vector3.new(3.0, 3.2, 13.5), CFrame.new(barX, floorTop + 1.6, barZ), walnutC, Enum.Material.Wood)
	mk(m, "EspressoMarbleTop", Vector3.new(3.4, 0.3, 14.0), CFrame.new(barX, floorTop + 3.35, barZ), marbleC, Enum.Material.Marble)
	mk(m, "BackBarCabinet", Vector3.new(2.4, 3.2, 13.5), CFrame.new(cx + w * 0.5 - 2.6, floorTop + 1.6, barZ), trimC, Enum.Material.Wood)
	mk(m, "EspressoMachine", Vector3.new(1.8, 2.0, 3.2), CFrame.new(cx + w * 0.5 - 2.6, floorTop + 4.2, barZ - 2.2), Color3.fromRGB(184, 190, 198), Enum.Material.Metal)
	mk(m, "PastryCase", Vector3.new(2.2, 1.8, 3.8), CFrame.new(barX, floorTop + 4.4, barZ - 4.0), glassC, Enum.Material.Glass, false, nil, 0.25, 0.5)
	local menuSign = mk(m, "CafeMenuBoard", Vector3.new(0.35, 3.0, 9.0), CFrame.new(cx + w * 0.5 - 1.5, floorTop + 8.6, barZ), Color3.fromRGB(28, 24, 22), Enum.Material.Metal)
	PartUtil.AddSign(menuSign, "APEX ESPRESSO • LATTE • PASTRIES", Enum.NormalId.Left, Color3.fromRGB(28, 24, 22), goldC, 0.08, 6)

	-- Robbable Cash Register (auto-wired by StoreRobberyService!)
	local regPos = Vector3.new(barX - 0.2, floorTop + 4.0, barZ + 2.8)
	local reg = mk(m, "CashRegister", Vector3.new(1.4, 1.0, 1.8), CFrame.new(regPos), Color3.fromRGB(44, 50, 60), Enum.Material.Metal)
	mk(m, "RegScreen", Vector3.new(0.2, 0.55, 1.3), CFrame.new(regPos + Vector3.new(0.35, 0.78, 0)), Color3.fromRGB(72, 228, 134), Enum.Material.Neon, true, true)
	mk(m, "RegDrawer", Vector3.new(0.18, 0.24, 1.4), CFrame.new(regPos + Vector3.new(-0.72, -0.22, 0)), goldC, Enum.Material.Metal, true)
	reg:SetAttribute("RobbableRegister", true)
	reg:SetAttribute("StoreName", "Apex Tower Cafe")
	reg:SetAttribute("Payout", 165)
	reg:SetAttribute("CooldownSec", 45)
	reg:SetAttribute("IsVault", false)
	makePrompt(reg, "RobPrompt", "Rob Register", "Apex Tower Cafe ($165)", 12, 1.4)

	-- Sibling AlarmBeacon in the same Model parent so StoreRobberyService flashes & sounds it!
	local beacon = mk(m, "AlarmBeacon", Vector3.new(0.9, 0.7, 0.9), CFrame.new(cx + 12.0, floorTop + 11.4, frontZ - 2.0), Color3.fromRGB(110, 22, 22), Enum.Material.Neon, true, true)
	beacon:SetAttribute("AlarmBeacon", true)
	beacon:SetAttribute("StoreName", "Apex Tower Cafe")
	local alarmLight = Instance.new("PointLight")
	alarmLight.Name, alarmLight.Color, alarmLight.Range, alarmLight.Brightness, alarmLight.Enabled, alarmLight.Parent = "AlarmLight", Color3.fromRGB(255, 32, 32), 34, 0, false, beacon

	m.Parent = parent
end

-- Builds a neon-chevron vehicle Stunt Launch Ramp wired to StuntRampsAndTrees cash rewards
local function buildRooftopStuntRamp(parent: Instance, name: string, pos: Vector3, yawDeg: number, rampW: number, rampH: number, rampL: number, rewardCash: number, rewardLabel: string)
	local m = Instance.new("Model")
	m.Name = name
	local baseCF = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local launchDir = baseCF:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local theta = math.atan2(rampH, rampL)
	local hyp = math.sqrt(rampL * rampL + rampH * rampH)
	local normalL = Vector3.new(0, math.cos(theta), -math.sin(theta))
	local function slopeCF(lx: number, lz: number, nOff: number): CFrame
		return baseCF * CFrame.new(Vector3.new(lx, rampH * (lz + rampL * 0.5) / rampL, lz) + normalL * nOff) * CFrame.Angles(-theta, 0, 0)
	end

	local deck = Instance.new("WedgePart")
	deck.Name, deck.Size = "RampDeck", Vector3.new(rampW, rampH, rampL)
	deck.CFrame, deck.Color, deck.Material = baseCF * CFrame.new(0, rampH * 0.5, 0), Color3.fromRGB(46, 50, 58), Enum.Material.DiamondPlate
	deck.Anchored, deck.CanCollide, deck.TopSurface, deck.BottomSurface, deck.Parent = true, true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, m

	local yellowGlow = Color3.fromRGB(246, 196, 36)
	for i = 0, 4 do
		local lz = -rampL * 0.34 + i * (rampL * 0.16)
		local lit = i % 2 == 0
		for _, side in { -1, 1 } do
			mk(m, if lit then "ChevronYellow" else "ChevronDark", Vector3.new(rampW * 0.34, 0.22, 0.7), slopeCF(side * rampW * 0.17, lz, 0.09) * CFrame.Angles(0, math.rad(side * 24), 0), if lit then yellowGlow else Color3.fromRGB(22, 24, 28), if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic, true, true)
		end
	end
	for _, side in { -1, 1 } do
		local sx = side * (rampW * 0.5 + 0.24)
		mk(m, "SideRail", Vector3.new(0.45, 0.55, hyp), slopeCF(sx, 0, 0.24), STEEL_C, Enum.Material.Metal)
		mk(m, "SideNeon", Vector3.new(0.26, 0.22, hyp - 0.5), slopeCF(sx, 0, 0.62), Color3.fromRGB(56, 214, 255), Enum.Material.Neon, true, true)
	end

	local trigger = mk(m, "LaunchTrigger", Vector3.new(rampW - 0.6, 3.0, 3.6), baseCF * CFrame.new(0, rampH + 1.3, rampL * 0.5 - 1.2), yellowGlow, Enum.Material.SmoothPlastic, true, true, nil, 1)
	trigger.CanQuery = false
	local lastLaunch: { [Model]: number } = {}
	trigger.Touched:Connect(function(hit: BasePart)
		if hit.Anchored then return end
		local veh, root, driver = StuntRampsAndTrees.ResolveVehicle(hit)
		if not veh or not root then return end
		local now = os.clock()
		if lastLaunch[veh] and now - lastLaunch[veh] < 0.85 then return end
		local vel = root.AssemblyLinearVelocity
		local speed = vel.Magnitude
		if speed < 30 or vel:Dot(launchDir) < 12 then return end
		if lastLaunch[veh] == nil then
			veh.Destroying:Once(function() lastLaunch[veh] = nil end)
		end
		lastLaunch[veh] = now
		local mass = math.max(root.AssemblyMass, 12)
		root:ApplyImpulse((launchDir * math.clamp(speed * 0.55, 28, 52) + Vector3.new(0, math.clamp(speed * 0.62, 26, 44), 0)) * mass)
		local approachPos = Vector3.new(pos.X, pos.Y + 2.2, pos.Z) - launchDir * (rampL * 0.5 + 22)
		StuntRampsAndTrees.AwardDriverCash(driver, trigger.Position + Vector3.new(0, 3, 0), rewardCash, rewardLabel, false, CFrame.lookAt(approachPos, approachPos + launchDir))
	end)
	m.PrimaryPart = deck
	m:SetAttribute("StuntRamp", true)
	m:SetAttribute("RampName", name)
	m.Parent = parent
end

-- EXPLORABLE #2: Downtown Multi-Level Parking Garage (West Downtown at X=-222, Z=-168, facing South onto Skyline Blvd)
-- Open 2-story drivable concrete deck with smooth ramp to Level 2 (Y=14.2) and Rooftop Expressway Stunt Launch Ramp!
local function buildDowntownParkingGarage(parent: Folder)
	local m = Instance.new("Model")
	m.Name = "DowntownParkingGarage"
	local xMin, xMax = -244, -174 -- main 44-stud garage (-244..-200) + 26-stud East Turnaround & Stunt Launch wing (-200..-174)
	local zMin, zMax = -185, -151 -- 34 studs deep, facing South onto Skyline Blvd (Z=-144)
	local floorTop = SW_Y -- 0.6
	local deck2Bottom = DECK2_Y - 1.0 -- 13.2 (12.6 studs clear headroom over Ground Level!)

	-- 1. Flush Drive-In Apron & Smooth Approach Wedge from Skyline Blvd (Z=-144, top=0.2) up to Garage Ground (Z=-151, top=0.6)
	makeSlab(m, "GarageDriveApron", -231, -213, -147.8, -144, ROAD_Y, ASPHALT_C, Enum.Material.Asphalt)
	local wedge = Instance.new("WedgePart")
	wedge.Name, wedge.Size = "GarageDriveRamp", Vector3.new(18, 0.4, 3.2)
	wedge.CFrame = CFrame.new(-222, 0.4, -149.4) * CFrame.Angles(0, math.rad(180), 0)
	wedge.Color, wedge.Material, wedge.Anchored, wedge.CanCollide, wedge.Parent = GARAGE_CONC_C, Enum.Material.Concrete, true, true, m

	-- Ground-level parking stall paint lines on the East bay (top = 0.8, +0.20 above floorTop 0.6)
	for _, sx in { -204, -196, -188, -180 } do
		mk(m, "GroundStallLine", Vector3.new(0.32, 0.2, 9.0), CFrame.new(sx, floorTop + 0.1, -157.5), WHITE_C, Enum.Material.Concrete, true, true)
	end
	-- Yellow entry safety bollards framing the 18-stud open drive-in bay
	for _, bx in { -231.5, -212.5 } do
		mk(m, "EntryBollard", Vector3.new(0.9, 3.4, 0.9), CFrame.new(bx, floorTop + 1.7, zMax + 0.6), YELLOW_C, Enum.Material.Metal)
	end

	-- 2. Structural Ground-Floor Concrete Columns & Open-Air Low Perimeter Walls (12.6 studs headroom, zero interior obstructions!)
	local colH = deck2Bottom - floorTop -- 12.6
	local colMidY = floorTop + colH * 0.5
	local cols = {
		{ -200, -184 }, { -175, -184 },
		{ -243, -168.5 }, { -200, -168.5 }, { -175, -168.5 },
		{ -243, -152 }, { -231.5, -152 }, { -212.5, -152 }, { -200, -152 }, { -175, -152 },
	}
	for cIdx, c in cols do
		mk(m, "GarageCol_" .. cIdx, Vector3.new(1.8, colH, 1.8), CFrame.new(c[1], colMidY, c[2]), GARAGE_DARK_C, Enum.Material.Concrete)
	end
	-- Low half-walls framing ground level while keeping open-air GTA parking garage sightlines
	mk(m, "GroundWallWest", Vector3.new(1.0, 3.6, zMax - zMin), CFrame.new(xMin + 0.5, floorTop + 1.8, (zMin + zMax) * 0.5), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "GroundWallEast", Vector3.new(1.0, 3.6, zMax - zMin), CFrame.new(xMax - 0.5, floorTop + 1.8, (zMin + zMax) * 0.5), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "GroundWallNorth", Vector3.new(xMax - xMin, 3.6, 1.0), CFrame.new((xMin + xMax) * 0.5, floorTop + 1.8, zMin + 0.5), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "GroundWallSouthW", Vector3.new(12, 3.6, 1.0), CFrame.new(-238, floorTop + 1.8, zMax - 0.5), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "GroundWallSouthE", Vector3.new(38, 3.6, 1.0), CFrame.new(-193, floorTop + 1.8, zMax - 0.5), GARAGE_CONC_C, Enum.Material.Concrete)

	-- Glowing overhead "DOWNTOWN PARKING GARAGE" fascia sign above South entrance
	local signBoard = mk(m, "GarageSign", Vector3.new(28, 3.2, 0.6), CFrame.new(-222, DECK2_Y + 0.4, zMax + 0.4), Color3.fromRGB(22, 32, 46), Enum.Material.Metal)
	PartUtil.AddSign(signBoard, "DOWNTOWN PARKING GARAGE — LEVEL 2 JUMP", Enum.NormalId.Back, Color3.fromRGB(18, 30, 46), Color3.fromRGB(82, 220, 255), 0.06, 6)
	mk(m, "GarageNeonBar", Vector3.new(xMax - xMin, 0.3, 0.3), CFrame.new((xMin + xMax) * 0.5, DECK2_Y - 0.7, zMax + 0.35), Color3.fromRGB(82, 220, 255), Enum.Material.Neon, true, true)

	-- Ground-level ceiling fluorescent fixtures
	for _, gx in { -228, -204, -184 } do
		local lamp = mk(m, "GarageCeilLight_" .. gx, Vector3.new(5.0, 0.24, 1.2), CFrame.new(gx, deck2Bottom - 0.15, -160), Color3.fromRGB(240, 248, 255), Enum.Material.Neon, true, true)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = Color3.fromRGB(236, 246, 255), 34, 1.35, false, lamp
	end

	-- 3. Wide Smooth Concrete Internal Ramp from Ground Level (X=-240, Y=0.6) EAST up to Level 2 (X=-200, Y=14.2)
	-- Occupies North bay Z[-183, -169] (width 14, center Z=-176), sky open directly above so vehicles never clip a ceiling!
	local rX0, rX1 = -240, -200
	local rdx, rdy = rX1 - rX0, DECK2_Y - floorTop -- 40, 13.6
	local rLen = math.sqrt(rdx * rdx + rdy * rdy)
	local rTheta = math.atan2(rdy, rdx)
	local rmx, rmy = (rX0 + rX1) * 0.5, (floorTop + DECK2_Y) * 0.5
	local rThick = 1.2
	local rCenter = Vector3.new(rmx + math.sin(rTheta) * rThick * 0.5, rmy - math.cos(rTheta) * rThick * 0.5, -176)
	mk(m, "GarageUpRamp", Vector3.new(rLen, rThick, 14.0), CFrame.new(rCenter) * CFrame.Angles(0, 0, rTheta), Color3.fromRGB(108, 112, 118), Enum.Material.Concrete)
	-- Low safety curbs flanking the ramp
	for _, rSide in { -1, 1 } do
		local curbPos = Vector3.new(rmx - math.sin(rTheta) * 0.85, rmy + math.cos(rTheta) * 0.85, -176 + rSide * 6.65)
		mk(m, "RampCurb", Vector3.new(rLen, 1.4, 0.65), CFrame.new(curbPos) * CFrame.Angles(0, 0, rTheta), YELLOW_C, Enum.Material.Concrete)
	end
	-- Mid-ramp concrete support pier grounded to floorTop
	local midUnderY = rmy - rThick / math.cos(rTheta) - floorTop
	mk(m, "RampMidPier", Vector3.new(2.0, midUnderY, 12.6), CFrame.new(-220, floorTop + midUnderY * 0.5, -176), GARAGE_DARK_C, Enum.Material.Concrete)

	-- 4. Non-Overlapping Level 2 Open-Air Rooftop Deck (top = 14.2, underside = 13.2)
	-- South Deck spans full width X[-244, -174], Z[-169, -151]; East Landing spans X[-200, -174], Z[-185, -169] flush at Z=-169!
	mk(m, "Level2_SouthDeck", Vector3.new(xMax - xMin, 1.0, 18.0), CFrame.new((xMin + xMax) * 0.5, DECK2_Y - 0.5, -160), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "Level2_EastLanding", Vector3.new(xMax - rX1, 1.0, 16.0), CFrame.new((rX1 + xMax) * 0.5, DECK2_Y - 0.5, -177), GARAGE_CONC_C, Enum.Material.Concrete)

	-- Level 2 concrete rooftop safety parapets (leaving North edge X[-190, -175] WIDE OPEN for the Expressway Stunt Jump!)
	local paraH = 2.8
	mk(m, "Level2_WallS", Vector3.new(xMax - xMin, paraH, 1.0), CFrame.new((xMin + xMax) * 0.5, DECK2_Y + paraH * 0.5, zMax - 0.5), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "Level2_WallW", Vector3.new(1.0, paraH, 18.0), CFrame.new(xMin + 0.5, DECK2_Y + paraH * 0.5, -160), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "Level2_WallE", Vector3.new(1.0, paraH, zMax - zMin), CFrame.new(xMax - 0.5, DECK2_Y + paraH * 0.5, (zMin + zMax) * 0.5), GARAGE_CONC_C, Enum.Material.Concrete)
	mk(m, "Level2_RampGuard", Vector3.new(rX1 - xMin, paraH, 0.8), CFrame.new((xMin + rX1) * 0.5, DECK2_Y + paraH * 0.5, -168.6), YELLOW_C, Enum.Material.Concrete)
	mk(m, "Level2_NorthGuardW", Vector3.new(10.0, paraH, 1.0), CFrame.new(-195, DECK2_Y + paraH * 0.5, zMin + 0.5), GARAGE_CONC_C, Enum.Material.Concrete)

	-- Level 2 rooftop parking lines & corner light poles
	for _, rx in { -236, -228, -220, -212, -204 } do
		mk(m, "RoofStallLine", Vector3.new(0.32, 0.2, 7.5), CFrame.new(rx, DECK2_Y + 0.1, -155.5), WHITE_C, Enum.Material.Concrete, true, true)
	end
	addDowntownLamp(m, "GarageRoofLampW", Vector3.new(-241, DECK2_Y, -153), Vector3.new(1, 0, -1))
	addDowntownLamp(m, "GarageRoofLampE", Vector3.new(-177, DECK2_Y, -153), Vector3.new(-1, 0, -1))

	-- 5. Rooftop Stunt Launch Ramp on East Landing at (-182, 14.2, -176.5) aimed NORTH straight onto the North Ring Elevated Expressway!
	buildRooftopStuntRamp(m, "GarageRoofExpresswayJump", Vector3.new(-182, DECK2_Y, -176.5), 180, 11.0, 4.0, 14.0, 50, "+$50 GARAGE ROOF JUMP!")

	m.Parent = parent
end

function DowntownTowersBuilder.Build(root: Folder): Folder
	local existing = root:FindFirstChild("DowntownHighRiseDistrict")
	if existing then existing:Destroy() end
	local downtown = Instance.new("Folder")
	downtown.Name = "DowntownHighRiseDistrict"
	downtown.Parent = root

	buildStreetsAndPlazas(downtown)

	local towersFolder = Instance.new("Folder")
	towersFolder.Name = "DowntownSkyscrapers"
	towersFolder.Parent = downtown

	-- 13 Towering Playable Skyscrapers (68 to 138 studs tall) flanking Skyline Blvd & West/East Downtown Avenues
	-- (Plus the 118-stud enterable Apex Tower = 14 skyscrapers total!)
	local towerSpecs: { TowerSpec } = {
		-- West Downtown North-West Block (X[-395,-295], Z[-189,-144])
		{ Name = "MeridianGlassTower", X = -366, Z = -167, W = 34, H = 112, D = 32, StyleIdx = 1, CanopyDir = "S", HasSpire = true },
		{ Name = "VanguardFinancialPlaza", X = -322, Z = -167, W = 34, H = 88, D = 32, StyleIdx = 2, CanopyDir = "S", HasSpire = false },
		-- West Downtown South-West Block (X[-395,-295], Z[-116,-58], south edges <= -75 clear of site trees)
		{ Name = "TitanSpireTower", X = -364, Z = -92, W = 36, H = 136, D = 34, StyleIdx = 3, CanopyDir = "N", HasSpire = true },
		{ Name = "ObsidianExchangeTower", X = -320, Z = -92, W = 34, H = 96, D = 34, StyleIdx = 4, CanopyDir = "N", HasSpire = false },
		-- West Downtown South-East Block (X[-269,-163], Z[-116,-58])
		{ Name = "HarborviewCenter", X = -240, Z = -92, W = 36, H = 104, D = 34, StyleIdx = 5, CanopyDir = "N", HasSpire = false },
		{ Name = "SkylineCommerceTower", X = -192, Z = -92, W = 36, H = 76, D = 34, StyleIdx = 2, CanopyDir = "N", HasSpire = false },
		-- East Downtown North-West Block (flanking Apex Tower X[204,240])
		{ Name = "EastgatePlazaTower", X = 182, Z = -168, W = 28, H = 78, D = 28, StyleIdx = 2, CanopyDir = "S", HasSpire = false },
		-- East Downtown North-East Block (X[295,395], Z[-189,-144])
		{ Name = "CitadelCrownTower", X = 324, Z = -167, W = 34, H = 138, D = 32, StyleIdx = 1, CanopyDir = "S", HasSpire = true },
		{ Name = "EastsideMediaHQ", X = 368, Z = -167, W = 34, H = 86, D = 32, StyleIdx = 4, CanopyDir = "S", HasSpire = false },
		-- East Downtown South-West Block (X[163,269], Z[-116,-58])
		{ Name = "PinnacleBankTower", X = 192, Z = -92, W = 36, H = 124, D = 34, StyleIdx = 5, CanopyDir = "N", HasSpire = true },
		{ Name = "LibertySuitesTower", X = 240, Z = -92, W = 36, H = 72, D = 34, StyleIdx = 2, CanopyDir = "N", HasSpire = false },
		-- East Downtown South-East Block (X[295,395], Z[-116,-58])
		{ Name = "AegisCorporateTower", X = 322, Z = -92, W = 36, H = 108, D = 34, StyleIdx = 3, CanopyDir = "N", HasSpire = true },
		{ Name = "OverpassVistaTower", X = 368, Z = -92, W = 34, H = 68, D = 34, StyleIdx = 4, CanopyDir = "N", HasSpire = false },
	}
	for _, spec in towerSpecs do
		buildSkyscraper(towersFolder, spec)
	end

	-- 2 Spacious Explorable Downtown Buildings
	buildApexTowerLobby(downtown)
	buildDowntownParkingGarage(downtown)

	return downtown
end

return DowntownTowersBuilder
