--!strict
-- Industrial Aperture/Black-Mesa Bio-Lab detailing: steel roof trusses, linear lab lights, angled consoles, caged bay beacons, and safety bollards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil") :: ModuleScript)
local BioLabKitDressing = require(script.Parent:WaitForChild("BioLabKitDressing") :: ModuleScript)

local LabDetailBuilder = {}

local GUNMETAL, BRUSHED = Color3.fromRGB(42, 47, 54), Color3.fromRGB(92, 100, 110)
local DARK_SLATE, CHARCOAL = Color3.fromRGB(24, 28, 34), Color3.fromRGB(28, 31, 36)
local SAFETY_Y, COOL_WHITE = Color3.fromRGB(204, 162, 38), Color3.fromRGB(224, 240, 255)
local BEACON_RED, AMBER = Color3.fromRGB(255, 86, 36), Color3.fromRGB(255, 178, 56)

local function mk(parent: Folder, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, colOn: boolean?, shape: Enum.PartType?): Part
	return PartUtil.MakePart({ Name = name, Size = size, CFrame = cf, Color = col, Material = mat, CanCollide = colOn, Shape = shape, Parent = parent })
end

local function addStripeRun(parent: Folder, prefix: string, startPos: Vector3, stepVec: Vector3, count: number, segSize: Vector3)
	for i = 0, count - 1 do
		PartUtil.MakePart({ Name = prefix .. "_" .. i, Size = segSize, CFrame = CFrame.new(startPos + stepVec * i), Color = if i % 2 == 0 then SAFETY_Y else CHARCOAL, Material = Enum.Material.Concrete, CanCollide = false, CastShadow = false, Parent = parent })
	end
end

local function addSafetyBollard(parent: Folder, name: string, pos: Vector3)
	mk(parent, name .. "_Base", Vector3.new(0.86, 0.22, 0.86), CFrame.new(pos + Vector3.new(0, 0.11, 0)), GUNMETAL, Enum.Material.Metal)
	for i = 0, 3 do
		mk(parent, name .. "_Seg" .. i, Vector3.new(0.54, 0.48, 0.48), CFrame.new(pos + Vector3.new(0, 0.49 + i * 0.54, 0)) * CFrame.Angles(0, 0, math.rad(90)), if i % 2 == 0 then SAFETY_Y else CHARCOAL, Enum.Material.Metal, true, Enum.PartType.Cylinder)
	end
	mk(parent, name .. "_Cap", Vector3.new(0.46, 0.46, 0.46), CFrame.new(pos + Vector3.new(0, 2.42, 0)), SAFETY_Y, Enum.Material.Metal, false, Enum.PartType.Ball)
end

local function addLinearLight(parent: Folder, name: string, pos: Vector3, lenX: number, bright: number, range: number)
	mk(parent, name .. "_Chan", Vector3.new(lenX + 0.7, 0.44, 1.12), CFrame.new(pos + Vector3.new(0, 0.30, 0)), GUNMETAL, Enum.Material.Metal, false)
	local tube = PartUtil.MakePart({ Name = name, Size = Vector3.new(lenX, 0.24, 0.62), CFrame = CFrame.new(pos), Color = COOL_WHITE, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = parent })
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = COOL_WHITE, bright, range, false, tube
end

local function addTelemetryScreen(part: BasePart, face: Enum.NormalId, title: string, status: string, accent: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.SizingMode, gui.PixelsPerStud, gui.Parent = face, 0.06, Enum.SurfaceGuiSizingMode.PixelsPerStud, 90, part
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel, bg.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(12, 18, 25), 0, gui
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = accent, 3, bg
	local hdr = Instance.new("TextLabel")
	hdr.Size, hdr.Position, hdr.BackgroundTransparency = UDim2.fromScale(0.92, 0.27), UDim2.fromScale(0.04, 0.06), 1
	hdr.Font, hdr.TextScaled, hdr.TextColor3, hdr.TextXAlignment, hdr.Text, hdr.Parent = Enum.Font.GothamBlack, true, accent, Enum.TextXAlignment.Left, title, bg
	local sub = Instance.new("TextLabel")
	sub.Size, sub.Position, sub.BackgroundTransparency = UDim2.fromScale(0.92, 0.20), UDim2.fromScale(0.04, 0.35), 1
	sub.Font, sub.TextScaled, sub.TextColor3, sub.TextXAlignment, sub.Text, sub.Parent = Enum.Font.Code, true, Color3.fromRGB(205, 226, 236), Enum.TextXAlignment.Left, status, bg
	for i, h in { 0.30, 0.20, 0.34, 0.25, 0.28 } do
		local bar = Instance.new("Frame")
		bar.Size, bar.Position = UDim2.fromScale(0.14, h), UDim2.fromScale(0.06 + (i - 1) * 0.18, 0.93 - h)
		bar.BackgroundColor3, bar.BorderSizePixel, bar.Parent = accent, 0, bg
	end
end

local function buildHazardPerimeter(parent: Folder, hasKit: boolean)
	local yFloor = WorldAnchors.Y.LabFloorTop
	local y = yFloor + 0.11 -- stripe top at LabFloorTop + 0.21 (zero Z-fighting)
	local segX, segZ = Vector3.new(1.8, 0.2, 1.0), Vector3.new(1.0, 0.2, 1.8)
	addStripeRun(parent, "BayStripeIn", Vector3.new(-8.1, y, -32.8), Vector3.new(1.8, 0, 0), 10, segX)
	addStripeRun(parent, "BayStripeOut", Vector3.new(-8.1, y, -29.2), Vector3.new(1.8, 0, 0), 10, segX)
	addStripeRun(parent, "PitStripeN", Vector3.new(-4.5, y, -57.1), Vector3.new(1.8, 0, 0), 6, Vector3.new(1.8, 0.2, 0.8))
	addStripeRun(parent, "PitStripeS", Vector3.new(-4.5, y, -42.9), Vector3.new(1.8, 0, 0), 6, Vector3.new(1.8, 0.2, 0.8))
	if not hasKit then
		addStripeRun(parent, "ChamberStripeN", Vector3.new(-15.3, y, -63.5), Vector3.new(1.8, 0, 0), 18, segX)
		addStripeRun(parent, "ChamberStripeS", Vector3.new(-13.5, y, -38.0), Vector3.new(1.8, 0, 0), 16, segX)
		addStripeRun(parent, "ChamberStripeW", Vector3.new(-19.5, y, -57.4), Vector3.new(0, 0, 1.8), 7, segZ)
		addStripeRun(parent, "ChamberStripeE", Vector3.new(19.5, y, -57.4), Vector3.new(0, 0, 1.8), 7, segZ)
	end

	-- Corner safety bollards & short low rails around Drop Pit (center N/S & E/W launch lanes remain 100% open)
	for i, c in { { -7.0, -57.4 }, { 7.0, -57.4 }, { -7.0, -42.6 }, { 7.0, -42.6 } } do
		addSafetyBollard(parent, "PitBollard_" .. i, Vector3.new(c[1], yFloor, c[2]))
		mk(parent, "PitCornerRail_" .. i, Vector3.new(2.2, 0.16, 0.16), CFrame.new(c[1] + (if c[1] < 0 then 1.25 else -1.25), yFloor + 1.45, c[2]), BRUSHED, Enum.Material.Metal)
	end
	for i, bp in { Vector3.new(-10.85, yFloor, -33.6), Vector3.new(10.85, yFloor, -33.6), Vector3.new(-20.5, yFloor, -33.2), Vector3.new(-28.5, yFloor, -33.2), Vector3.new(-26.2, yFloor, -55.2) } do
		addSafetyBollard(parent, "LabBollard_" .. i, bp)
	end
end

local function buildCatwalkAndWindows(parent: Folder)
	local yFloor, deckY = WorldAnchors.Y.LabFloorTop, WorldAnchors.Y.ControlDeckTop
	mk(parent, "DeckTopRail", Vector3.new(50.6, 0.28, 0.5), CFrame.new(0, deckY + 2.94, -71.2), GUNMETAL, Enum.Material.Metal)
	mk(parent, "DeckMidRail", Vector3.new(50.2, 0.18, 0.52), CFrame.new(0, deckY + 1.4, -71.2), GUNMETAL, Enum.Material.Metal)
	mk(parent, "DeckToeKick", Vector3.new(50.4, 0.32, 0.52), CFrame.new(0, deckY + 0.16, -71.2), SAFETY_Y, Enum.Material.Metal)
	for x = -25, 25, 6.25 do
		mk(parent, "DeckStanchion", Vector3.new(0.32, 3.0, 0.54), CFrame.new(x, deckY + 1.5, -71.2), GUNMETAL, Enum.Material.Metal)
	end
	for _, mx in { 16.0, 20.5, 25.0, -16.25 } do
		mk(parent, "ObsMullionV", Vector3.new(0.32, 12.0, 0.8), CFrame.new(mx, yFloor + 8.4, -31), GUNMETAL, Enum.Material.Metal)
	end
	mk(parent, "EastObsMullionH", Vector3.new(18.0, 0.28, 0.72), CFrame.new(20.5, yFloor + 8.4, -31), GUNMETAL, Enum.Material.Metal)
	mk(parent, "WestObsMullionH", Vector3.new(9.5, 0.28, 0.72), CFrame.new(-16.25, yFloor + 8.4, -31), GUNMETAL, Enum.Material.Metal)
	mk(parent, "EastTopRail", Vector3.new(0.28, 0.28, 12.6), CFrame.new(26.8, deckY + 2.94, -77.35), GUNMETAL, Enum.Material.Metal)
	mk(parent, "EastMidRail", Vector3.new(0.22, 0.22, 12.6), CFrame.new(26.8, deckY + 1.5, -77.35), GUNMETAL, Enum.Material.Metal)
	for _, rz in { -71.2, -75.3, -79.4, -83.5 } do
		mk(parent, "EastStanchion", Vector3.new(0.32, 3.0, 0.32), CFrame.new(26.8, deckY + 1.5, rz), GUNMETAL, Enum.Material.Metal)
	end
	local rise, run = deckY - yFloor, 15
	local railLen = math.sqrt(rise * rise + run * run)
	for _, dy in { 2.9, 1.5 } do
		local pA, pB = Vector3.new(-26.55, yFloor + dy, -56), Vector3.new(-26.55, deckY + dy, -71)
		mk(parent, "RampRail", Vector3.new(0.24, 0.24, railLen), CFrame.lookAt((pA + pB) * 0.5, pB), GUNMETAL, Enum.Material.Metal)
	end
	for i = 0, 4 do
		local t = i / 4
		mk(parent, "RampStanchion", Vector3.new(0.26, 2.95, 0.26), CFrame.new(-26.55, yFloor + t * rise + 1.475, -56 - t * run), GUNMETAL, Enum.Material.Metal)
	end
	mk(parent, "LandingNorthRail", Vector3.new(4.3, 0.26, 0.26), CFrame.new(-28.75, deckY + 2.94, -74.8), GUNMETAL, Enum.Material.Metal)
end

local function buildTrussesAndLights(parent: Folder, hasKit: boolean)
	local yFloor = WorldAnchors.Y.LabFloorTop
	if not hasKit then
		-- Overhead steel roof trusses (skips Z = -50 so CrusherRod column stays completely clear)
		for _, tz in { -38, -44, -58, -68, -78 } do
			mk(parent, "TrussTopChord", Vector3.new(61.6, 0.52, 0.72), CFrame.new(0, yFloor + 24.65, tz), GUNMETAL, Enum.Material.Metal, false)
			mk(parent, "TrussBotChord", Vector3.new(61.6, 0.42, 0.58), CFrame.new(0, yFloor + 23.15, tz), BRUSHED, Enum.Material.Metal, false)
			for x = -27, 18, 9 do
				local a, b, c = Vector3.new(x, yFloor + 23.25, tz), Vector3.new(x + 4.5, yFloor + 24.55, tz), Vector3.new(x + 9, yFloor + 23.25, tz)
				mk(parent, "TrussWebA", Vector3.new(0.22, 0.22, (b - a).Magnitude), CFrame.lookAt((a + b) * 0.5, b), GUNMETAL, Enum.Material.Metal, false)
				mk(parent, "TrussWebB", Vector3.new(0.22, 0.22, (c - b).Magnitude), CFrame.lookAt((b + c) * 0.5, c), GUNMETAL, Enum.Material.Metal, false)
			end
		end
		for _, dx in { -24.5, 24.5 } do
			mk(parent, "VentDuct", Vector3.new(2.6, 1.8, 49), CFrame.new(dx, yFloor + 22.0, -58), Color3.fromRGB(114, 122, 130), Enum.Material.Metal, false)
		end
		for _, px in { -30.3, 30.3 } do
			mk(parent, "BronzeConduit", Vector3.new(50, 0.76, 0.76), CFrame.new(px, yFloor + 20.0, -58) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(132, 88, 56), Enum.Material.Metal, false, Enum.PartType.Cylinder)
			mk(parent, "SteelConduit", Vector3.new(50, 0.64, 0.64), CFrame.new(px, yFloor + 21.4, -58) * CFrame.Angles(0, math.rad(90), 0), BRUSHED, Enum.Material.Metal, false, Enum.PartType.Cylinder)
		end
	end
	-- Cool-white linear lab light bars + balanced PointLight fill (positioned cleanly outside the octagonal ceiling ring when kit is active)
	if hasKit then
		for _, lx in { -22, 22 } do
			addLinearLight(parent, "LabLightBar", Vector3.new(lx, yFloor + 24.4, -44), 9.5, 0.45, 34)
			addLinearLight(parent, "LabLightBar", Vector3.new(lx, yFloor + 24.4, -62), 9.5, 0.45, 34)
		end
		addLinearLight(parent, "DeckLightBarW", Vector3.new(-17, yFloor + 24.4, -76.0), 9.5, 0.42, 28)
		addLinearLight(parent, "DeckLightBarE", Vector3.new(17, yFloor + 24.4, -76.0), 9.5, 0.42, 28)
	else
		for _, lx in { -15, 0, 15 } do
			addLinearLight(parent, "LabLightBar", Vector3.new(lx, yFloor + 22.85, -41), 11.5, 0.53, 32)
			addLinearLight(parent, "LabLightBar", Vector3.new(lx, yFloor + 22.85, -61), 11.5, 0.53, 32)
		end
		addLinearLight(parent, "DeckLightBarW", Vector3.new(-12, yFloor + 22.85, -75.5), 11.0, 0.58, 29)
		addLinearLight(parent, "DeckLightBarE", Vector3.new(12, yFloor + 22.85, -75.5), 11.0, 0.58, 29)
	end
	if not hasKit then
		for _, sx in { -30.5, 30.5 } do
			for _, sz in { -42, -62 } do
				local sconce = mk(parent, "LabWallSconce", Vector3.new(0.36, 2.8, 0.72), CFrame.new(sx, yFloor + 10.5, sz), Color3.fromRGB(190, 224, 245), Enum.Material.Neon, false)
				local pl = Instance.new("PointLight")
				pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = COOL_WHITE, 0.52, 24, false, sconce
			end
		end
	end
end

local function buildControlConsoles(parent: Folder, hasKit: boolean)
	local deckY = WorldAnchors.Y.ControlDeckTop
	for i, b in { { x = -12.75, w = 3.8 }, { x = -6.25, w = 3.8 }, { x = 0.25, w = 3.8 }, { x = 6.75, w = 3.8 }, { x = 13.55, w = 4.2 } } do
		mk(parent, "LeverBridge_" .. i, Vector3.new(b.w, 1.55, 1.35), CFrame.new(b.x, deckY + 0.78, -72.5), GUNMETAL, Enum.Material.Metal)
		local slopeCF = CFrame.new(b.x, deckY + 1.62, -72.6) * CFrame.Angles(math.rad(-16), 0, 0)
		mk(parent, "LeverSlope_" .. i, Vector3.new(b.w - 0.1, 0.22, 1.45), slopeCF, BRUSHED, Enum.Material.Metal)
		mk(parent, "LeverStatusLed_" .. i, Vector3.new(b.w - 0.9, 0.08, 0.16), slopeCF * CFrame.new(0, 0.13, -0.32), if i == 5 then AMBER else Color3.fromRGB(82, 212, 240), Enum.Material.Neon, false)
	end
	if not hasKit then
		local consoles = {
			{ x = -15, title = "BIO-CONTAINMENT", status = "CHAMBER: NOMINAL", accent = Color3.fromRGB(96, 214, 238) },
			{ x = -5, title = "HAZARD CONTROL DECK", status = "ZERO-G · CRUSHER · WIND · FIRE", accent = Color3.fromRGB(238, 188, 72) },
			{ x = 5, title = "RAGDOLL TELEMETRY", status = "DROP PIT · IMPACT SENSORS ON", accent = Color3.fromRGB(108, 224, 156) },
			{ x = 15, title = "CONTAINMENT BAY 01", status = "STREET RELEASE: ARMED", accent = Color3.fromRGB(238, 112, 82) },
		}
		for i, c in consoles do
			mk(parent, "ConsoleDesk_" .. i, Vector3.new(5.2, 2.4, 2.2), CFrame.new(c.x, deckY + 1.2, -82.2), GUNMETAL, Enum.Material.Metal)
			mk(parent, "ConsoleApron_" .. i, Vector3.new(5.0, 0.24, 1.5), CFrame.new(c.x, deckY + 2.42, -81.3) * CFrame.Angles(math.rad(18), 0, 0), BRUSHED, Enum.Material.Metal)
			local bezelCF = CFrame.new(c.x, deckY + 4.05, -82.25) * CFrame.Angles(math.rad(-12), 0, 0)
			mk(parent, "MonitorBezel_" .. i, Vector3.new(4.9, 2.75, 0.54), bezelCF, BRUSHED, Enum.Material.Metal)
			local mon = mk(parent, "ConsoleMonitor_" .. i, Vector3.new(4.45, 2.35, 0.16), bezelCF * CFrame.new(0, 0, 0.24), DARK_SLATE, Enum.Material.SmoothPlastic, false)
			addTelemetryScreen(mon, Enum.NormalId.Back, c.title, c.status, c.accent)
			if i == 2 or i == 3 then
				local ml = Instance.new("PointLight")
				ml.Color, ml.Brightness, ml.Range, ml.Shadows, ml.Parent = c.accent, 0.55, 16, false, mon
			end
		end
	end
	local wings = {
		{ x = -22.6, yaw = -26, title = "HAZARD CONTROL DECK", status = "ZERO-G · CRUSHER · WIND · FIRE", accent = Color3.fromRGB(96, 214, 238) },
		{ x = 22.8, yaw = 26, title = "CONTAINMENT BAY 01", status = "PRESS RELEASE TO UNLEASH", accent = Color3.fromRGB(238, 188, 72) },
	}
	for i, w in wings do
		local cf = CFrame.new(w.x, deckY, -73.0) * CFrame.Angles(0, math.rad(w.yaw), 0)
		mk(parent, "WingStand_" .. i, Vector3.new(2.0, 2.4, 1.5), cf * CFrame.new(0, 1.2, 0), GUNMETAL, Enum.Material.Metal)
		local wbCF = cf * CFrame.new(0, 3.35, 0) * CFrame.Angles(math.rad(14), 0, 0)
		mk(parent, "WingBezel_" .. i, Vector3.new(3.5, 2.15, 0.42), wbCF, BRUSHED, Enum.Material.Metal)
		local scr = mk(parent, "WingMonitor_" .. i, Vector3.new(3.15, 1.80, 0.16), wbCF * CFrame.new(0, 0, -0.20), DARK_SLATE, Enum.Material.SmoothPlastic, false)
		addTelemetryScreen(scr, Enum.NormalId.Front, w.title, w.status, w.accent)
	end
end

local function addCagedBeacon(parent: Folder, name: string, pos: Vector3, outZ: number)
	mk(parent, name .. "_Mount", Vector3.new(1.0, 1.4, 0.42), CFrame.new(pos + Vector3.new(0, 0, -outZ * 0.42)), GUNMETAL, Enum.Material.Metal, false)
	mk(parent, name .. "_CapT", Vector3.new(0.95, 0.18, 0.95), CFrame.new(pos + Vector3.new(0, 0.62, 0)), GUNMETAL, Enum.Material.Metal, false)
	mk(parent, name .. "_CapB", Vector3.new(0.95, 0.18, 0.95), CFrame.new(pos + Vector3.new(0, -0.62, 0)), GUNMETAL, Enum.Material.Metal, false)
	for j, off in { Vector3.new(0.38, 0, 0.38), Vector3.new(-0.38, 0, 0.38), Vector3.new(0.38, 0, -0.38), Vector3.new(-0.38, 0, -0.38) } do
		mk(parent, name .. "_Cage" .. j, Vector3.new(0.10, 1.2, 0.10), CFrame.new(pos + off), CHARCOAL, Enum.Material.Metal, false)
	end
	local strobe = mk(parent, name, Vector3.new(1.05, 0.68, 0.68), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), BEACON_RED, Enum.Material.Neon, false, Enum.PartType.Cylinder)
	strobe:SetAttribute("BayDoorBeacon", true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = Color3.fromRGB(255, 112, 46), 1.2, 18, false, strobe
end

local function buildBayDoorGantry(parent: Folder)
	local yFloor = WorldAnchors.Y.LabFloorTop
	for _, side in { { z = -29.55, out = 1, tag = "Ext" }, { z = -32.45, out = -1, tag = "Int" } } do
		for _, sx in { -10.85, 10.85 } do
			mk(parent, "GantryPost", Vector3.new(1.5, 15.8, 0.9), CFrame.new(sx, yFloor + 7.9, side.z), GUNMETAL, Enum.Material.Metal)
			mk(parent, "GantryRib", Vector3.new(0.24, 15.0, 0.24), CFrame.new(sx, yFloor + 7.9, side.z + side.out * 0.52), BRUSHED, Enum.Material.DiamondPlate)
			addCagedBeacon(parent, "BayDoorBeacon_" .. side.tag .. (if sx < 0 then "W" else "E"), Vector3.new(sx, yFloor + 12.6, side.z + side.out * 0.72), side.out)
		end
		mk(parent, "GantryLintel", Vector3.new(23.8, 0.8, 0.9), CFrame.new(0, yFloor + 16.25, side.z), GUNMETAL, Enum.Material.Metal)
		mk(parent, "GantryHazardTrim", Vector3.new(22.4, 0.24, 0.24), CFrame.new(0, yFloor + 16.25, side.z + side.out * 0.52), SAFETY_Y, Enum.Material.Metal)
	end
	mk(parent, "BayHeaderFrame", Vector3.new(21.8, 2.6, 0.42), CFrame.new(0, yFloor + 18.1, -32.28), GUNMETAL, Enum.Material.Metal)
	for _, ax in { -10.55, 10.55 } do
		mk(parent, "BayHeaderAccent", Vector3.new(0.24, 2.2, 0.22), CFrame.new(ax, yFloor + 18.1, -32.56), AMBER, Enum.Material.Neon, false)
	end
	local baySign = mk(parent, "ContainmentBayHeader", Vector3.new(20.6, 2.2, 0.24), CFrame.new(0, yFloor + 18.1, -32.60), DARK_SLATE, Enum.Material.Metal)
	PartUtil.AddSign(baySign, "CONTAINMENT BAY 01 · PRESS RELEASE TO UNLEASH", Enum.NormalId.Front, Color3.fromRGB(28, 16, 16), Color3.fromRGB(255, 194, 72), 0.1, 10)
end

function LabDetailBuilder.Build(root: Folder): Folder
	local details = Instance.new("Folder")
	details.Name, details.Parent = "LabDetails", root
	local hasKit = BioLabKitDressing.Build(details)
	buildHazardPerimeter(details, hasKit); buildCatwalkAndWindows(details); buildTrussesAndLights(details, hasKit)
	buildControlConsoles(details, hasKit); buildBayDoorGantry(details)
	return details
end

return LabDetailBuilder
