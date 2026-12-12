--!strict
-- Builds the full-perimeter raised Elevated Expressway Ring (DeckY = 14.2), East Flyover Viaduct
-- connecting seamlessly from HighwayOverpass (X=256), and 4 wide drive-up On/Off-Ramps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))

local ElevatedExpresswayBuilder = {}

local ROAD_Y = WorldAnchors.Y.RoadTop -- 0.2
local DECK_Y = WorldAnchors.Districts.HighwayOverpass.DeckY -- 14.2
local DECK_W = 26 -- half-width = 13
local HALF_W = DECK_W * 0.5 -- 13
local RAMP_W = 18 -- half-width = 9

-- Ring centerlines matching OuterBoulevards: North Z=-220, South Z=310, West X=-420, East X=420
local NORTH_Z = -220
local SOUTH_Z = 310
local WEST_X = -420
local EAST_X = 420

-- Non-overlapping corner boundaries: North/South span X[-433, 433], East/West span Z[-207, 297]
local RING_X_MIN = WEST_X - HALF_W -- -433
local RING_X_MAX = EAST_X + HALF_W -- 433
local RING_Z_MIN = NORTH_Z + HALF_W -- -207
local RING_Z_MAX = SOUTH_Z - HALF_W -- 297

local ASPHALT_C = Color3.fromRGB(46, 48, 52)
local GIRDER_C = Color3.fromRGB(98, 102, 108)
local CONCRETE_C = Color3.fromRGB(142, 140, 134)
local BARRIER_TOP_C = Color3.fromRGB(168, 166, 160)
local DARK_CONCRETE_C = Color3.fromRGB(84, 88, 94)
local YELLOW_C = Color3.fromRGB(204, 168, 56)
local WHITE_C = Color3.fromRGB(214, 214, 210)
local STEEL_C = Color3.fromRGB(108, 114, 120)
local SIGN_GREEN_C = Color3.fromRGB(22, 92, 56)
local SIGN_TEXT_C = Color3.fromRGB(242, 244, 240)
local LAMP_GLOW_C = Color3.fromRGB(255, 232, 184)

local function mk(parent: Instance, name: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, nocoll: boolean?, noShadow: boolean?): Part
	return PartUtil.MakePart({
		Name = name,
		Size = sz,
		CFrame = cf,
		Color = col,
		Material = mat or Enum.Material.Concrete,
		CanCollide = if nocoll then false else true,
		CastShadow = if noShadow then false else nil,
		Parent = parent,
	})
end

-- Builds a non-overlapping elevated box-girder deck segment:
-- DeckSurface top = 14.2 (13.8..14.2), DeckGirder underside = 12.6..13.8 (12.4 studs clear above RoadTop = 0.2).
local function buildDeckSegment(parent: Instance, name: string, x0: number, x1: number, z0: number, z1: number, gX0: number, gX1: number, gZ0: number, gZ1: number)
	local sx, sz = x1 - x0, z1 - z0
	local cx, cz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
	mk(parent, name .. "_DeckSurface", Vector3.new(sx, 0.4, sz), CFrame.new(cx, DECK_Y - 0.2, cz), ASPHALT_C, Enum.Material.Asphalt)
	local gsx, gsz = gX1 - gX0, gZ1 - gZ0
	local gcx, gcz = (gX0 + gX1) * 0.5, (gZ0 + gZ1) * 0.5
	mk(parent, name .. "_DeckGirder", Vector3.new(gsx, 1.2, gsz), CFrame.new(gcx, DECK_Y - 1.0, gcz), GIRDER_C, Enum.Material.Concrete)
end

-- Concrete Jersey barrier along X or Z sitting directly on DeckY = 14.2 (base 14.2..15.3, stem 15.3..17.1)
local function buildBarrierX(parent: Instance, name: string, x0: number, x1: number, zPos: number)
	local len = x1 - x0
	if len < 0.5 then return end
	local cx = (x0 + x1) * 0.5
	mk(parent, name .. "_Base", Vector3.new(len, 1.1, 1.8), CFrame.new(cx, DECK_Y + 0.55, zPos), CONCRETE_C, Enum.Material.Concrete)
	mk(parent, name .. "_Stem", Vector3.new(len, 1.8, 0.9), CFrame.new(cx, DECK_Y + 2.0, zPos), BARRIER_TOP_C, Enum.Material.Concrete)
end

local function buildBarrierZ(parent: Instance, name: string, z0: number, z1: number, xPos: number)
	local len = z1 - z0
	if len < 0.5 then return end
	local cz = (z0 + z1) * 0.5
	mk(parent, name .. "_Base", Vector3.new(1.8, 1.1, len), CFrame.new(xPos, DECK_Y + 0.55, cz), CONCRETE_C, Enum.Material.Concrete)
	mk(parent, name .. "_Stem", Vector3.new(0.9, 1.8, len), CFrame.new(xPos, DECK_Y + 2.0, cz), BARRIER_TOP_C, Enum.Material.Concrete)
end

-- Dashed yellow centerlines at Y = 14.3 (top = 14.4, +0.20 above DeckSurface 14.2, CanCollide = false)
local function addDeckMarkingsX(parent: Instance, x0: number, x1: number, zCenter: number)
	local dashY = DECK_Y + 0.1 -- 14.3
	local len, cx = x1 - x0, (x0 + x1) * 0.5
	for _, side in { -1, 1 } do
		mk(parent, "DeckEdgeLineX", Vector3.new(len, 0.2, 0.35), CFrame.new(cx, dashY, zCenter + side * 10.6), WHITE_C, Enum.Material.Concrete, true, true)
	end
	for x = x0 + 8, x1 - 8, 18 do
		mk(parent, "DeckCenterDashX", Vector3.new(8.0, 0.2, 0.45), CFrame.new(x, dashY, zCenter), YELLOW_C, Enum.Material.Concrete, true, true)
	end
end

local function addDeckMarkingsZ(parent: Instance, z0: number, z1: number, xCenter: number)
	local dashY = DECK_Y + 0.1 -- 14.3
	local len, cz = z1 - z0, (z0 + z1) * 0.5
	for _, side in { -1, 1 } do
		mk(parent, "DeckEdgeLineZ", Vector3.new(0.35, 0.2, len), CFrame.new(xCenter + side * 10.6, dashY, cz), WHITE_C, Enum.Material.Concrete, true, true)
	end
	for z = z0 + 8, z1 - 8, 18 do
		mk(parent, "DeckCenterDashZ", Vector3.new(0.45, 0.2, 8.0), CFrame.new(xCenter, dashY, z), YELLOW_C, Enum.Material.Concrete, true, true)
	end
end

-- Sturdy concrete portal pier bent straddling the ground road at ±offset (15.5 from boulevard center).
-- CapBeam sits at Y = 12.3..13.5 (12.1 studs clear headroom above RoadTop = 0.2, 0.3 stud separation from girder 12.6 & 13.8).
local function buildPierBentX(parent: Instance, name: string, xPos: number, zA: number, zB: number)
	local zMin, zMax = math.min(zA, zB), math.max(zA, zB)
	local span = (zMax - zMin) + 2.6
	local zMid = (zMin + zMax) * 0.5
	mk(parent, name .. "_Cap", Vector3.new(2.6, 1.2, span), CFrame.new(xPos, 12.9, zMid), CONCRETE_C, Enum.Material.Concrete)
	for idx, zp in { zA, zB } do
		mk(parent, name .. "_Foot_" .. idx, Vector3.new(3.0, 0.8, 3.0), CFrame.new(xPos, 0.4, zp), DARK_CONCRETE_C, Enum.Material.Concrete)
		mk(parent, name .. "_Col_" .. idx, Vector3.new(2.2, 11.5, 2.2), CFrame.new(xPos, 6.55, zp), CONCRETE_C, Enum.Material.Concrete)
	end
end

local function buildPierBentZ(parent: Instance, name: string, zPos: number, xA: number, xB: number)
	local xMin, xMax = math.min(xA, xB), math.max(xA, xB)
	local span = (xMax - xMin) + 2.6
	local xMid = (xMin + xMax) * 0.5
	mk(parent, name .. "_Cap", Vector3.new(span, 1.2, 2.6), CFrame.new(xMid, 12.9, zPos), CONCRETE_C, Enum.Material.Concrete)
	for idx, xp in { xA, xB } do
		mk(parent, name .. "_Foot_" .. idx, Vector3.new(3.0, 0.8, 3.0), CFrame.new(xp, 0.4, zPos), DARK_CONCRETE_C, Enum.Material.Concrete)
		mk(parent, name .. "_Col_" .. idx, Vector3.new(2.2, 11.5, 2.2), CFrame.new(xp, 6.55, zPos), CONCRETE_C, Enum.Material.Concrete)
	end
end

-- Overhead highway cobra-head streetlamp mounted atop the outer Jersey barrier edge
local function addDeckLamp(parent: Instance, name: string, pos: Vector3, armDir: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	local dir = Vector3.new(armDir.X, 0, armDir.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, 1) else dir = dir.Unit end
	local yaw = math.atan2(-dir.Z, dir.X)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	mk(m, "Base", Vector3.new(1.1, 0.7, 1.1), cf * CFrame.new(0, 0.35, 0), DARK_CONCRETE_C, Enum.Material.Concrete, true)
	mk(m, "Pole", Vector3.new(0.45, 13.5, 0.45), cf * CFrame.new(0, 7.1, 0), STEEL_C, Enum.Material.Metal, true)
	mk(m, "Arm", Vector3.new(5.4, 0.34, 0.34), cf * CFrame.new(2.7, 13.7, 0), STEEL_C, Enum.Material.Metal, true)
	local head = mk(m, "LampHead", Vector3.new(2.0, 0.32, 0.9), cf * CFrame.new(5.0, 13.38, 0), LAMP_GLOW_C, Enum.Material.Neon, true, true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = LAMP_GLOW_C, 0.75, 34, false, head
	m.Parent = parent
end

-- Green overhead highway gantry sign readable from both directions
local function addGantrySign(parent: Instance, name: string, center: Vector3, axis: "X" | "Z", labelText: string)
	local m = Instance.new("Model")
	m.Name = name
	local span = DECK_W + 2.4 -- 28.4
	local halfSpan = span * 0.5 -- 14.2
	local pillarH = 14.2
	local trussY1 = DECK_Y + 11.4
	local trussY2 = DECK_Y + 13.2
	local signY = DECK_Y + 10.6

	if axis == "X" then
		-- Road travels along X; gantry spans Z
		for _, side in { -1, 1 } do
			mk(m, "GantryPillar", Vector3.new(1.1, pillarH, 1.1), CFrame.new(center.X, DECK_Y + pillarH * 0.5, center.Z + side * halfSpan), STEEL_C, Enum.Material.Metal)
		end
		mk(m, "TrussLow", Vector3.new(0.8, 0.65, span + 1.0), CFrame.new(center.X, trussY1, center.Z), STEEL_C, Enum.Material.Metal, true)
		mk(m, "TrussHigh", Vector3.new(0.8, 0.65, span + 1.0), CFrame.new(center.X, trussY2, center.Z), STEEL_C, Enum.Material.Metal, true)
		local board = mk(m, "GantryBoard", Vector3.new(0.7, 4.4, 22.0), CFrame.new(center.X, signY, center.Z), SIGN_GREEN_C, Enum.Material.Metal, true)
		PartUtil.AddSign(board, labelText, Enum.NormalId.Left, SIGN_GREEN_C, SIGN_TEXT_C, 0.05, 8)
		PartUtil.AddSign(board, labelText, Enum.NormalId.Right, SIGN_GREEN_C, SIGN_TEXT_C, 0.05, 8)
	else
		-- Road travels along Z; gantry spans X
		for _, side in { -1, 1 } do
			mk(m, "GantryPillar", Vector3.new(1.1, pillarH, 1.1), CFrame.new(center.X + side * halfSpan, DECK_Y + pillarH * 0.5, center.Z), STEEL_C, Enum.Material.Metal)
		end
		mk(m, "TrussLow", Vector3.new(span + 1.0, 0.65, 0.8), CFrame.new(center.X, trussY1, center.Z), STEEL_C, Enum.Material.Metal, true)
		mk(m, "TrussHigh", Vector3.new(span + 1.0, 0.65, 0.8), CFrame.new(center.X, trussY2, center.Z), STEEL_C, Enum.Material.Metal, true)
		local board = mk(m, "GantryBoard", Vector3.new(22.0, 4.4, 0.7), CFrame.new(center.X, signY, center.Z), SIGN_GREEN_C, Enum.Material.Metal, true)
		PartUtil.AddSign(board, labelText, Enum.NormalId.Front, SIGN_GREEN_C, SIGN_TEXT_C, 0.05, 8)
		PartUtil.AddSign(board, labelText, Enum.NormalId.Back, SIGN_GREEN_C, SIGN_TEXT_C, 0.05, 8)
	end
	m.Parent = parent
end

-- Builds one smooth wide drive-up On/Off-Ramp (~14.04 deg slope, width 18) with guardrails,
-- ground entry apron, support piers, and flat elevated merge deck flush with North or South Ring.
local function buildOnRamp(
	parent: Folder,
	name: string,
	xGroundEnd: number,
	xSlopeStart: number,
	xSlopeTop: number,
	xMergeEnd: number,
	zEdgeRing: number,
	zEdgeInner: number,
	isNorth: boolean
)
	local m = Instance.new("Model")
	m.Name = name

	local zMin = math.min(zEdgeRing, zEdgeInner)
	local zMax = math.max(zEdgeRing, zEdgeInner)
	local zMid = (zMin + zMax) * 0.5

	-- 1. Flush ground asphalt entry apron connecting North Uptown Blvd / South Coastal Blvd to ramp foot
	local apronX0, apronX1 = math.min(xGroundEnd, xSlopeStart), math.max(xGroundEnd, xSlopeStart)
	local apronZ0 = if isNorth then -203 else zMin
	local apronZ1 = if isNorth then zMax else 293
	mk(m, "RampGroundApron", Vector3.new(apronX1 - apronX0, ROAD_Y, apronZ1 - apronZ0), CFrame.new((apronX0 + apronX1) * 0.5, ROAD_Y * 0.5, (apronZ0 + apronZ1) * 0.5), ASPHALT_C, Enum.Material.Asphalt, false, true)

	-- 2. Sloped ramp slab (exact tangent top surface from ROAD_Y=0.2 to DECK_Y=14.2, run=56, slope=14.04 deg)
	local xLo, xHi = math.min(xSlopeStart, xSlopeTop), math.max(xSlopeStart, xSlopeTop)
	local yAtLo = if xSlopeStart < xSlopeTop then ROAD_Y else DECK_Y
	local yAtHi = if xSlopeStart < xSlopeTop then DECK_Y else ROAD_Y
	local dx = xHi - xLo
	local dy = yAtHi - yAtLo
	local slopeLen = math.sqrt(dx * dx + dy * dy)
	local theta = math.atan2(dy, dx)
	local mx = (xLo + xHi) * 0.5
	local my = (yAtLo + yAtHi) * 0.5
	local thick = 1.6

	local slabCenter = Vector3.new(mx + math.sin(theta) * thick * 0.5, my - math.cos(theta) * thick * 0.5, zMid)
	mk(m, "RampSlopeDeck", Vector3.new(slopeLen, thick, RAMP_W), CFrame.new(slabCenter) * CFrame.Angles(0, 0, theta), ASPHALT_C, Enum.Material.Asphalt)

	-- Concrete guardrails along both sides of the sloped ramp
	for _, side in { -1, 1 } do
		local gz = zMid + side * (RAMP_W * 0.5 - 0.55)
		local railCenter = Vector3.new(mx - math.sin(theta) * 1.15, my + math.cos(theta) * 1.15, gz)
		mk(m, "RampGuardrail", Vector3.new(slopeLen, 2.3, 0.9), CFrame.new(railCenter) * CFrame.Angles(0, 0, theta), BARRIER_TOP_C, Enum.Material.Concrete)
	end

	-- Mid-slope concrete support bents (grounded cleanly under the sloped deck)
	for idx, tFrac in { 0.35, 0.70 } do
		local px = xSlopeStart + (xSlopeTop - xSlopeStart) * tFrac
		local topSurfaceY = ROAD_Y + (DECK_Y - ROAD_Y) * tFrac
		local underY = topSurfaceY - thick / math.cos(theta)
		if underY > 1.2 then
			for _, pSide in { -1, 1 } do
				local pz = zMid + pSide * (RAMP_W * 0.5 - 1.4)
				mk(m, "SlopePier_" .. idx, Vector3.new(2.0, underY, 2.0), CFrame.new(px, underY * 0.5, pz), CONCRETE_C, Enum.Material.Concrete)
			end
			mk(m, "SlopeCap_" .. idx, Vector3.new(2.2, 1.0, RAMP_W - 1.2), CFrame.new(px, underY - 0.5, zMid), DARK_CONCRETE_C, Enum.Material.Concrete)
		end
	end

	-- 3. Flat elevated Merge Deck at DeckY = 14.2 spanning cleanly over West/East Downtown Ave with 12.4+ headroom
	local mX0, mX1 = math.min(xSlopeTop, xMergeEnd), math.max(xSlopeTop, xMergeEnd)
	local gZ0 = if isNorth then zMin - 0.5 else zMin + 0.5
	local gZ1 = if isNorth then zMax - 0.5 else zMax + 0.5
	buildDeckSegment(m, "MergeDeck", mX0, mX1, zMin, zMax, mX0, mX1, gZ0, gZ1)

	-- Merge deck inner-side barrier + far-end safety bumper guiding cars smoothly onto the Ring
	local innerBarrierZ = if isNorth then zMax - 0.95 else zMin + 0.95
	buildBarrierX(m, "MergeInnerBarrier", mX0, mX1, innerBarrierZ)
	local endBarrierX = if xMergeEnd > xSlopeTop then mX1 - 0.9 else mX0 + 0.9
	buildBarrierZ(m, "MergeEndCap", zMin + 0.5, zMax - 0.5, endBarrierX)

	-- Dashed white merge-zone markings on the flat merge apron
	for lx = mX0 + 6, mX1 - 6, 12 do
		mk(m, "MergeDash", Vector3.new(6.0, 0.2, 0.4), CFrame.new(lx, DECK_Y + 0.1, zEdgeRing + (if isNorth then 0.6 else -0.6)), WHITE_C, Enum.Material.Concrete, true, true)
	end

	-- Dedicated piers at the two ends of the merge span (clear of West/East Downtown Ave X[±269, ±295])
	local farPierX = if xMergeEnd > xSlopeTop then mX1 - 1.5 else mX0 + 1.5
	local outerRingZ = if isNorth then NORTH_Z - 15.5 else SOUTH_Z + 15.5
	local innerRampPierZ = if isNorth then zMax + 1.1 else zMin - 1.1
	-- Shared portal bent at xSlopeTop supporting BOTH Ring and Ramp top cleanly without blocking avenues
	local topPierX = if xSlopeTop < xMergeEnd then xSlopeTop - 1.5 else xSlopeTop + 1.5
	buildPierBentX(m, "RampTopPortal", topPierX, outerRingZ, innerRampPierZ)
	-- Inner-edge pier at far end of merge deck (partners with Ring pier at ±248)
	mk(m, "MergeEndFoot", Vector3.new(2.8, 0.8, 2.8), CFrame.new(farPierX, 0.4, innerRampPierZ), DARK_CONCRETE_C, Enum.Material.Concrete)
	mk(m, "MergeEndCol", Vector3.new(2.0, 11.5, 2.0), CFrame.new(farPierX, 6.55, innerRampPierZ), CONCRETE_C, Enum.Material.Concrete)
	mk(m, "MergeEndCapBeam", Vector3.new(2.4, 1.2, RAMP_W + 2.2), CFrame.new(farPierX, 12.9, zMid + (if isNorth then 0.5 else -0.5)), CONCRETE_C, Enum.Material.Concrete)

	m.Parent = parent
end

function ElevatedExpresswayBuilder.Build(root: Folder): Folder
	local existing = root:FindFirstChild("ElevatedExpresswayRing")
	if existing then existing:Destroy() end
	local expwy = Instance.new("Folder")
	expwy.Name = "ElevatedExpresswayRing"
	expwy.Parent = root

	-- 1. Four non-overlapping Elevated Expressway Ring Decks (DeckY = 14.2, width = 26)
	-- North & South spans cover full corners X[-433, 433]; West & East sit flush between them Z[-207, 297].
	buildDeckSegment(expwy, "NorthRing", RING_X_MIN, RING_X_MAX, NORTH_Z - HALF_W, NORTH_Z + HALF_W, RING_X_MIN + 0.5, RING_X_MAX - 0.5, NORTH_Z - HALF_W + 0.5, NORTH_Z + HALF_W - 0.5)
	buildDeckSegment(expwy, "SouthRing", RING_X_MIN, RING_X_MAX, SOUTH_Z - HALF_W, SOUTH_Z + HALF_W, RING_X_MIN + 0.5, RING_X_MAX - 0.5, SOUTH_Z - HALF_W + 0.5, SOUTH_Z + HALF_W - 0.5)
	buildDeckSegment(expwy, "WestRing", WEST_X - HALF_W, WEST_X + HALF_W, RING_Z_MIN, RING_Z_MAX, WEST_X - HALF_W + 0.5, WEST_X + HALF_W - 0.5, RING_Z_MIN - 0.5, RING_Z_MAX + 0.5)
	buildDeckSegment(expwy, "EastRing", EAST_X - HALF_W, EAST_X + HALF_W, RING_Z_MIN, RING_Z_MAX, EAST_X - HALF_W + 0.5, EAST_X + HALF_W - 0.5, RING_Z_MIN - 0.5, RING_Z_MAX + 0.5)

	-- 2. Seamless East Flyover Viaduct connecting existing HighwayOverpass (X=256, Z=0, DeckY=14.2) straight to East Ring (X=407)
	buildDeckSegment(expwy, "EastFlyoverViaduct", 256, EAST_X - HALF_W, -HALF_W, HALF_W, 256, EAST_X - HALF_W + 0.5, -HALF_W + 0.5, HALF_W - 0.5)

	-- 3. Concrete Jersey Barriers along all outer & inner edges (with clean openings at all 4 On-Ramps & East Flyover merge)
	-- North Ring outer & inner (gaps at NW ramp X[-300,-255] & NE ramp X[255,300])
	buildBarrierX(expwy, "NorthOuterBarrier", RING_X_MIN, RING_X_MAX, NORTH_Z - HALF_W + 0.95)
	buildBarrierX(expwy, "NorthInnerBarrier_W", WEST_X + HALF_W, -300, NORTH_Z + HALF_W - 0.95)
	buildBarrierX(expwy, "NorthInnerBarrier_M", -255, 255, NORTH_Z + HALF_W - 0.95)
	buildBarrierX(expwy, "NorthInnerBarrier_E", 300, EAST_X - HALF_W, NORTH_Z + HALF_W - 0.95)

	-- South Ring outer & inner (gaps at SW ramp X[-300,-255] & SE ramp X[255,300])
	buildBarrierX(expwy, "SouthOuterBarrier", RING_X_MIN, RING_X_MAX, SOUTH_Z + HALF_W - 0.95)
	buildBarrierX(expwy, "SouthInnerBarrier_W", WEST_X + HALF_W, -300, SOUTH_Z - HALF_W + 0.95)
	buildBarrierX(expwy, "SouthInnerBarrier_M", -255, 255, SOUTH_Z - HALF_W + 0.95)
	buildBarrierX(expwy, "SouthInnerBarrier_E", 300, EAST_X - HALF_W, SOUTH_Z - HALF_W + 0.95)

	-- West Ring outer & inner
	buildBarrierZ(expwy, "WestOuterBarrier", NORTH_Z - HALF_W + 1.85, SOUTH_Z + HALF_W - 1.85, WEST_X - HALF_W + 0.95)
	buildBarrierZ(expwy, "WestInnerBarrier", RING_Z_MIN, RING_Z_MAX, WEST_X + HALF_W - 0.95)

	-- East Ring outer & inner (clean 26-stud gap at Z[-13, 13] for East Flyover Viaduct merge!)
	buildBarrierZ(expwy, "EastOuterBarrier", NORTH_Z - HALF_W + 1.85, SOUTH_Z + HALF_W - 1.85, EAST_X + HALF_W - 0.95)
	buildBarrierZ(expwy, "EastInnerBarrier_N", RING_Z_MIN, -HALF_W, EAST_X - HALF_W + 0.95)
	buildBarrierZ(expwy, "EastInnerBarrier_S", HALF_W, RING_Z_MAX, EAST_X - HALF_W + 0.95)

	-- East Flyover Viaduct barriers along Z = ±12.05
	buildBarrierX(expwy, "FlyoverBarrier_N", 256, EAST_X - HALF_W, -HALF_W + 0.95)
	buildBarrierX(expwy, "FlyoverBarrier_S", 256, EAST_X - HALF_W, HALF_W - 0.95)

	-- 4. Dashed yellow centerlines & white edge stripes at Y = 14.3 (CanCollide = false)
	addDeckMarkingsX(expwy, WEST_X + HALF_W, EAST_X - HALF_W, NORTH_Z)
	addDeckMarkingsX(expwy, WEST_X + HALF_W, EAST_X - HALF_W, SOUTH_Z)
	addDeckMarkingsZ(expwy, RING_Z_MIN, RING_Z_MAX, WEST_X)
	addDeckMarkingsZ(expwy, RING_Z_MIN, -HALF_W - 2, EAST_X)
	addDeckMarkingsZ(expwy, HALF_W + 2, RING_Z_MAX, EAST_X)
	addDeckMarkingsX(expwy, 258, EAST_X - HALF_W - 2, 0)

	-- 5. Sturdy Concrete Pier Bents cleanly positioned along ±15.5 shoulders (zero blockage of ground lanes, driveways, or cross-streets)
	for _, px in { -384, -246, -124, -62, 0, 62, 124, 180, 246, 384 } do
		buildPierBentX(expwy, "NorthPier_" .. px, px, NORTH_Z - 15.5, NORTH_Z + 15.5)
	end
	for _, px in { -384, -246, -184, -108, -40, 40, 96, 166, 246, 384 } do
		buildPierBentX(expwy, "SouthPier_" .. px, px, SOUTH_Z - 15.5, SOUTH_Z + 15.5)
	end
	for _, pz in { -190, -156, -104, -34, 34, 96, 166, 232, 282 } do
		buildPierBentZ(expwy, "WestPier_" .. pz, pz, WEST_X - 15.5, WEST_X + 15.5)
	end
	for _, pz in { -190, -156, -88, -34, 34, 128, 190, 240, 282 } do
		buildPierBentZ(expwy, "EastPier_" .. pz, pz, EAST_X - 15.5, EAST_X + 15.5)
	end
	-- East Flyover Viaduct piers straddling the ground East Connector road on the ±18.0 sidewalks
	for _, fx in { 282, 318, 354, 390 } do
		buildPierBentX(expwy, "FlyoverPier_" .. fx, fx, -18.0, 18.0)
	end

	-- 6. Four Smooth Wide Drive-Up On/Off-Ramps (~14 deg slope, width 18) with clear headroom over Downtown Avenues
	-- North-West On-Ramp along North Uptown Blvd (Z[-207,-189], ground apron X[-374,-356], slope X[-356,-300], merge X[-300,-255])
	buildOnRamp(expwy, "OnRamp_NorthWest", -374, -356, -300, -255, NORTH_Z + HALF_W, NORTH_Z + HALF_W + RAMP_W, true)
	-- North-East On-Ramp along North Uptown Blvd (Z[-207,-189], ground apron X[356,374], slope X[356,300], merge X[255,300])
	buildOnRamp(expwy, "OnRamp_NorthEast", 374, 356, 300, 255, NORTH_Z + HALF_W, NORTH_Z + HALF_W + RAMP_W, true)
	-- South-West On-Ramp along South Coastal Blvd (Z[279,297], ground apron X[-374,-356], slope X[-356,-300], merge X[-300,-255])
	buildOnRamp(expwy, "OnRamp_SouthWest", -374, -356, -300, -255, SOUTH_Z - HALF_W, SOUTH_Z - HALF_W - RAMP_W, false)
	-- South-East On-Ramp along South Coastal Blvd (Z[279,297], ground apron X[356,374], slope X[356,300], merge X[255,300])
	buildOnRamp(expwy, "OnRamp_SouthEast", 374, 356, 300, 255, SOUTH_Z - HALF_W, SOUTH_Z - HALF_W - RAMP_W, false)

	-- 7. Overhead Highway Streetlamps around the full elevated loop & flyover viaduct
	for _, lx in { -360, -220, -90, 90, 220, 360 } do
		addDeckLamp(expwy, "NorthDeckLamp_" .. lx, Vector3.new(lx, DECK_Y + 2.9, NORTH_Z - HALF_W + 0.95), Vector3.new(0, 0, 1))
		addDeckLamp(expwy, "SouthDeckLamp_" .. lx, Vector3.new(lx, DECK_Y + 2.9, SOUTH_Z + HALF_W - 0.95), Vector3.new(0, 0, -1))
	end
	for _, lz in { -140, -20, 140, 240 } do
		addDeckLamp(expwy, "WestDeckLamp_" .. lz, Vector3.new(WEST_X - HALF_W + 0.95, DECK_Y + 2.9, lz), Vector3.new(1, 0, 0))
		addDeckLamp(expwy, "EastDeckLamp_" .. lz, Vector3.new(EAST_X + HALF_W - 0.95, DECK_Y + 2.9, lz), Vector3.new(-1, 0, 0))
	end
	for _, flx in { 296, 368 } do
		addDeckLamp(expwy, "FlyoverLamp_" .. flx, Vector3.new(flx, DECK_Y + 2.9, -HALF_W + 0.95), Vector3.new(0, 0, 1))
	end

	-- 8. Green Overhead Highway Gantry Signs on all 4 Ring legs + East Flyover Viaduct
	addGantrySign(expwy, "Gantry_North", Vector3.new(0, DECK_Y, NORTH_Z), "X", "I-95 RING EXPY — NORTH")
	addGantrySign(expwy, "Gantry_South", Vector3.new(0, DECK_Y, SOUTH_Z), "X", "I-95 RING EXPY — SOUTH")
	addGantrySign(expwy, "Gantry_West", Vector3.new(WEST_X, DECK_Y, 80), "Z", "I-95 RING EXPY — WEST")
	addGantrySign(expwy, "Gantry_East", Vector3.new(EAST_X, DECK_Y, 80), "Z", "I-95 RING EXPY — EAST")
	addGantrySign(expwy, "Gantry_Flyover", Vector3.new(336, DECK_Y, 0), "X", "I-95 RING EXPY — FLYOVER")

	return expwy
end

return ElevatedExpresswayBuilder
