--!strict
-- Single source of truth for expanded interconnected city map coordinates.
-- All stacked layers maintain >= 0.2 stud Y separation to eliminate Z-fighting.

local WorldAnchors = {}

WorldAnchors.Y = table.freeze({
	BaseplateTop = 0.0,
	RoadTop = 0.2,
	SidewalkTop = 0.6,
	LabFloorTop = 0.6,
	ControlDeckTop = 10.6,
	HazardPadTop = 0.85,
})

-- Player spawn (clear South-West Sidewalk overlooking the Main Street T-intersection & Workshop Bio-Lab)
WorldAnchors.PlayerSpawn = CFrame.new(-24, 4, 22) * CFrame.Angles(0, math.rad(15), 0)

WorldAnchors.Street = table.freeze({
	Center = Vector3.new(0, 0.2, 0),
	LengthX = 280,
	RoadWidthZ = 34,
	NorthSidewalkZ = -23,
	SouthSidewalkZ = 23,
	SidewalkWidthZ = 12,
	SouthAvenueHalfW = 14,
	PatrolWaypoints = table.freeze({
		Vector3.new(-118, 2, -22),
		Vector3.new(-62, 2, -22),
		Vector3.new(0, 2, -22),
		Vector3.new(62, 2, -22),
		Vector3.new(118, 2, -22),
		Vector3.new(118, 2, 22),
		Vector3.new(58, 2, 22),
		Vector3.new(-58, 2, 22),
		Vector3.new(-118, 2, 22),
	}),
})

WorldAnchors.Lab = table.freeze({
	Center = Vector3.new(0, 0.6, -58),
	Size = Vector3.new(64, 26, 54),
	TestChamberCenter = Vector3.new(0, 0.6, -54),
	ControlDeckCenter = Vector3.new(0, 10.6, -77),
	BayDoorCenter = Vector3.new(0, 8.6, -31),
	BayDoorSize = Vector3.new(20, 16, 2),
	ReleaseExitTarget = Vector3.new(0, 2, -16),
	Levers = table.freeze({
		ZeroG = Vector3.new(-16, 13.0, -72.5),
		DropPit = Vector3.new(-9.5, 13.0, -72.5),
		Crusher = Vector3.new(-3, 13.0, -72.5),
		WindTunnel = Vector3.new(3.5, 13.0, -72.5),
		FireHazard = Vector3.new(10, 13.0, -72.5),
		ReleaseBayDoor = Vector3.new(17.5, 13.0, -72.5),
	}),
})

WorldAnchors.DummySpawns = table.freeze({
	-- Spread organically across the 3x open-world city: Main Street, Suburbs, Construction, Overpass & all Outer Boulevards/Landmarks
	Street = table.freeze({
		-- Core Main Street (spread evenly, clear of Burger Blitz clumping)
		Vector3.new(-112, 3, -22),
		Vector3.new(-74, 3, 22),
		Vector3.new(-42, 3, -22),
		Vector3.new(42, 3, -22),
		Vector3.new(76, 3, 22),
		Vector3.new(112, 3, -22),
		-- South Avenue & Suburban Cul-de-Sac
		Vector3.new(-17, 3, 66),
		Vector3.new(17, 3, 94),
		Vector3.new(-34, 3, 152),
		Vector3.new(34, 3, 174),
		Vector3.new(-10, 3, 198),
		-- West Construction Site
		Vector3.new(-162, 3, 22),
		Vector3.new(-202, 3, 16),
		Vector3.new(-234, 3, -24),
		-- East Highway Overpass
		Vector3.new(162, 3, -22),
		Vector3.new(196, 16.5, -5),
		Vector3.new(238, 16.5, 5),
		-- North Uptown Blvd, Uptown 24/7 Mart & Pay-n-Spray
		Vector3.new(-240, 3, -241),
		Vector3.new(-168, 3, -241),
		Vector3.new(-20, 3, -200),
		Vector3.new(100, 3, -241),
		Vector3.new(252, 3, -241),
		-- South Coastal Blvd & Skyline Safehouse
		Vector3.new(-252, 3, 331),
		Vector3.new(-68, 3, 289),
		Vector3.new(148, 3, 331),
		-- West Industrial Ave & Police Precinct
		Vector3.new(-442, 3, -70),
		Vector3.new(-399, 3, 118),
		-- East Expressway Ave & East Docks Stunt Yard
		Vector3.new(442, 3, 80),
		Vector3.new(399, 3, -96),
		-- Downtown High-Rise District (Skyline Blvd, Apex Tower Cafe & Parking Garage)
		Vector3.new(-224, 3, -147),
		Vector3.new(-328, 3, -112),
		Vector3.new(222, 3, -147),
		Vector3.new(330, 3, -112),
		-- 5-Block Suburban Neighborhood (Maple Lane, Cedar St, Birch St, Oakwood Dr)
		Vector3.new(-188, 3, 97),
		Vector3.new(-310, 3, 127),
		Vector3.new(188, 3, 127),
		Vector3.new(310, 3, 234),
	}),
	Lab = table.freeze({
		Vector3.new(-10, 3, -52),
		Vector3.new(0, 3, -52),
		Vector3.new(10, 3, -52),
		Vector3.new(-6, 3, -44),
		Vector3.new(6, 3, -44),
	}),
})

WorldAnchors.Vehicles = table.freeze({
	EastboundZ = 4.4,
	WestboundZ = -4.4,
	LaneMinX = -132,
	LaneMaxX = 110,
	PlayerVehicleSpawn = CFrame.new(32, 1.5, 12.4) * CFrame.Angles(0, math.rad(-90), 0),
	PoliceSpawn = CFrame.new(-120, 1.5, 4.4) * CFrame.Angles(0, math.rad(-90), 0),
	SwatSpawn = CFrame.new(110, 1.7, -4.4) * CFrame.Angles(0, math.rad(90), 0),
	HeliPatrolY = 46,
	CrateDropPoints = table.freeze({
		Vector3.new(-52, 1.4, 0),
		Vector3.new(52, 1.4, 0),
		Vector3.new(0, 1.4, 72),
		Vector3.new(-102, 1.4, -14),
		Vector3.new(102, 1.4, 14),
		Vector3.new(0, 1.4, -220),
		Vector3.new(-220, 1.4, 310),
		Vector3.new(220, 1.4, -220),
		Vector3.new(-420, 1.4, -70),
		Vector3.new(420, 1.4, 80),
	}),
})

WorldAnchors.Contraptions = table.freeze({
	LabOrigin = Vector3.new(0, 0.6, -54),
	StreetOrigin = Vector3.new(0, 0.2, 0),
	BoundsMin = Vector3.new(-540, 0.2, -360),
	BoundsMax = Vector3.new(540, 80, 440),
})

-- Outer-Loop Landmarks (Pay-n-Spray, Safehouse Penthouse, Uptown 24/7 Mart, West Precinct, East Docks)
WorldAnchors.Landmarks = table.freeze({
	PayNSpray = Vector3.new(220, 2, -262),
	Safehouse = Vector3.new(-220, 2, 354),
	SafehouseDriveway = CFrame.new(-220, 3.2, 330),
	UptownMart = Vector3.new(-180, 2, -262),
	PolicePrecinct = Vector3.new(-445, 2, -70),
	EastDocks = Vector3.new(445, 2, 80),
})

-- Slice 4: Lab Alchemy Serum Mixer & Cybernetic Prosthetics Workbench
WorldAnchors.Alchemy = table.freeze({
	MixerStationPos = Vector3.new(-22, 0.6, -42),
	ProstheticsBenchPos = Vector3.new(22, 0.6, -42),
	StreetUnleashPos = Vector3.new(0, 3.0, -14),
})

-- Expanded Interconnected City Districts (flush at X=±140 and South T-intersection X[-14,14], Z=17)
WorldAnchors.Districts = table.freeze({
	MainStreetTeleport = CFrame.new(-24, 4, 22),
	HighwayOverpass = table.freeze({
		Center = Vector3.new(206, 0.2, 0),
		Teleport = CFrame.new(156, 4.2, 22) * CFrame.Angles(0, math.rad(-90), 0),
		DeckY = 14.2,
		SpawnPoints = table.freeze({
			Vector3.new(192, 16.5, -5),
			Vector3.new(234, 16.5, 5),
			Vector3.new(186, 3.2, 22),
		}),
	}),
	ConstructionSite = table.freeze({
		Center = Vector3.new(-206, 0.2, 0),
		Teleport = CFrame.new(-156, 4.2, 22) * CFrame.Angles(0, math.rad(90), 0),
		TowerCenter = Vector3.new(-208, 0.4, -6),
		SpawnPoints = table.freeze({
			Vector3.new(-188, 3.2, 14),
			Vector3.new(-208, 12.0, -6),
			Vector3.new(-228, 3.2, -16),
		}),
	}),
	SuburbanCulDeSac = table.freeze({
		Center = Vector3.new(0, 0.2, 166),
		Teleport = CFrame.new(0, 4.2, 118) * CFrame.Angles(0, math.rad(180), 0),
		SpawnPoints = table.freeze({
			Vector3.new(-30, 3.2, 158),
			Vector3.new(0, 3.2, 186),
			Vector3.new(30, 3.2, 158),
		}),
	}),
	BreachDropPoints = table.freeze({
		Vector3.new(0, 2.0, 0),
		Vector3.new(206, 16.0, 0),
		Vector3.new(-186, 2.2, 12),
		Vector3.new(0, 2.2, 166),
	}),
})

function WorldAnchors.isInsideLab(pos: Vector3): boolean
	local half = WorldAnchors.Lab.Size * 0.5
	local c = WorldAnchors.Lab.Center
	return math.abs(pos.X - c.X) <= half.X
		and math.abs(pos.Z - c.Z) <= half.Z
		and pos.Y >= c.Y - 2
		and pos.Y <= c.Y + WorldAnchors.Lab.Size.Y
end

WorldAnchors.CityLife = table.freeze({
	Burger = CFrame.new(-48,4,-47)*CFrame.Angles(0,math.pi,0),
	Donuts = CFrame.new(54,4,-48)*CFrame.Angles(0,math.pi,0),
	Pawn = CFrame.new(42,4,50),
	Bank = CFrame.new(-87,4,-40)*CFrame.Angles(0,math.pi,0),
	Medic = CFrame.new(59,4,407),
	Promenade = CFrame.new(16,4,363),
	AirPark = CFrame.new(-62,4,381)*CFrame.Angles(0,math.pi,0),
})

-- Retention Pillars: 6 Public Street HQ Lots (well-spaced clear of storefronts/ramps/Bio-Lab),
-- 2-Player Co-Op Mega-Vault (off South Avenue), Bio-Lab Rooftop Tomorrow Billboard & 20h Incubator.
WorldAnchors.HqPads = table.freeze({
	table.freeze({ Pos = Vector3.new(-98, 0.6, 38), YawDeg = 0 }),
	table.freeze({ Pos = Vector3.new(-58, 0.6, 38), YawDeg = 0 }),
	table.freeze({ Pos = Vector3.new(68, 0.6, 38), YawDeg = 0 }),
	table.freeze({ Pos = Vector3.new(108, 0.6, 38), YawDeg = 0 }),
	table.freeze({ Pos = Vector3.new(-116, 0.6, -38), YawDeg = 180 }),
	table.freeze({ Pos = Vector3.new(104, 0.6, -38), YawDeg = 180 }),
})

WorldAnchors.CoopMegaVault = Vector3.new(-28, 0.6, 56)
WorldAnchors.TomorrowBoard = Vector3.new(26, 26.5, -31)
WorldAnchors.TomorrowPodium = Vector3.new(-16, 0.6, -27.2)
WorldAnchors.LabIncubator = Vector3.new(15, 0.6, -37)

return table.freeze(WorldAnchors)
