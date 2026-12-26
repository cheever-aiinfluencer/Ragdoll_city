--!strict
-- Centralized gameplay tunables & performance caps (Slices 1–3 Contract).

local GameConfig = {}

GameConfig.BurgerRegisterCash = 120

GameConfig.Limits = table.freeze({
	MaxActiveDummies = 24,
	MaxStreetDummies = 18,
	MaxLabDummies = 6,
	MaxDebrisParts = 40,
	MaxBloodDecals = 30,
	DebrisLifetimeSec = 8,
	MaxActiveVehicles = 12,
	MaxAttachedGadgets = 28,
	MaxSupplyCrates = 2,
	MaxContraptionParts = 24,
	MaxPresetSlots = 5,
})

GameConfig.Ragdoll = table.freeze({
	BaseLimbHP = 100,
	FractureThresholdHP = 45,
	ImpactForceToRagdoll = 32,
	ImpactForceToFracture = 58,
	RecoveryDelaySec = 2.6,
	MaxRagdollDurationSec = 7.0,
})

GameConfig.Grab = table.freeze({
	MaxReachStuds = 36,
	HoldDistanceStuds = 14,
	MaxThrowSpeed = 125,
	RateLimitSec = 0.15,
})

GameConfig.Melee = table.freeze({
	PunchRangeStuds = 7.5,
	PunchDamage = 28,
	PunchImpulse = 48,
	PunchCooldownSec = 0.42,
	ShoveRangeStuds = 8.0,
	ShoveImpulse = 62,
	ShoveCooldownSec = 0.75,
})

GameConfig.Provocation = table.freeze({
	TauntRangeStuds = 18,
	TauntCooldownSec = 1.2,
	BumpRadiusStuds = 3.8,
	HotheadStrikesToFight = 1,
	CowardStrikesToFlee = 1,
	BystanderNoticeRadius = 32,
	CopWitnessRadius = 42,
})

GameConfig.Voice = table.freeze({
	DynamicTTSMinIntervalSec = 1.0,
	BarkCooldownPerDummySec = 2.0,
	VoiceRollOffMin = 24,
	VoiceRollOffMax = 110,
})

GameConfig.SlowMo = table.freeze({
	TimeScale = 0.28,
	GravityScale = 0.25,
	CooldownSec = 0.6,
})

GameConfig.LabHazards = table.freeze({
	ZeroGDurationSec = 10,
	DropPitOpenSec = 4.5,
	CrusherCycleSec = 4.0,
	WindDurationSec = 8.0,
	WindForce = 95,
	FireDurationSec = 8.0,
})

GameConfig.Maturity = table.freeze({
	DefaultVfxMode = "MildBlood",
})

GameConfig.Vehicles = table.freeze({
	TrafficTargetCount = 3,
	TrafficSpeed = 24,
	RoadRageBlockSec = 2.2,
	SpawnCooldownSec = 3.0,
	MaxSpeedByType = table.freeze({
		MuscleCar = 46,
		PoliceCruiser = 42,
		SwatVan = 33,
		CitySedan = 38,
		Lowrider = 40,
		SuperCar = 54,
		ArmoredSUV = 39,
	}),
})

GameConfig.Wanted = table.freeze({
	StarThresholds = table.freeze({ 0, 40, 115, 220, 350, 500 }),
	HeatDecayPerSec = 5.5,
	HeatDecayDelaySec = 9,
	ThreatLabels = table.freeze({
		[0] = "CLEAR",
		[1] = "PATROL COPS",
		[2] = "POLICE CRUISER",
		[3] = "SWAT RESPONSE",
		[4] = "POLICE CHOPPER",
		[5] = "HEAVY JUGGERNAUT",
	}),
})

GameConfig.Toys = table.freeze({
	CrateIntervalSec = 50,
	CrateTrialSec = 45,
	Categories = table.freeze({ "Melee", "Guns", "Throwables", "Experimental", "Gadgets" }),
	Catalog = table.freeze({
		-- Free Starters (0s)
		TetherRope = table.freeze({ Name = "Lanyard Rope", Category = "Gadgets", Kind = "Gadget", Cost = 0, Tier = 1, Cooldown = 0.25, Range = 62, Damage = 10, Impulse = 78, Color = Color3.fromRGB(255, 208, 48), Desc = "Hold [R] to drag, [LMB] to throw, [E] to tie" }),
		BaseballBat = table.freeze({ Name = "Slugger Bat", Category = "Melee", Kind = "Weapon", Cost = 0, Tier = 1, Cooldown = 0.45, Range = 9, Damage = 34, Impulse = 68, Color = Color3.fromRGB(198, 146, 86), Desc = "Heavy aluminum street bat with home-run knockback" }),
		Pistol9mm = table.freeze({ Name = "9mm Pistol", Category = "Guns", Kind = "Weapon", Cost = 0, Tier = 1, Cooldown = 0.28, Range = 95, Damage = 26, Impulse = 36, Color = Color3.fromRGB(72, 78, 88), Desc = "Crisp starter sidearm with fast reload" }),
		Balloon = table.freeze({ Name = "Lift Balloon", Category = "Gadgets", Kind = "Gadget", Cost = 0, Tier = 1, Cooldown = 0.5, Range = 48, Damage = 0, Impulse = 20, Color = Color3.fromRGB(72, 224, 255), Desc = "Float ragdolls & props straight into the sky" }),

		-- Fast Early Escalation (30s - 2m)
		Crowbar = table.freeze({ Name = "Steel Crowbar", Category = "Melee", Kind = "Weapon", Cost = 60, Tier = 2, Cooldown = 0.42, Range = 9.5, Damage = 42, Impulse = 74, Color = Color3.fromRGB(210, 56, 56), Desc = "High bone-crack chance on every swing" }),
		MiniRocket = table.freeze({ Name = "Mini Rocket", Category = "Gadgets", Kind = "Gadget", Cost = 75, Tier = 2, Cooldown = 0.8, Range = 52, Damage = 20, Impulse = 95, Color = Color3.fromRGB(255, 118, 42), Desc = "Stick-on thruster that blasts targets airborne" }),
		HeavyPistol45 = table.freeze({ Name = ".45 Hand Cannon", Category = "Guns", Kind = "Weapon", Cost = 95, Tier = 2, Cooldown = 0.45, Range = 105, Damage = 48, Impulse = 64, Color = Color3.fromRGB(186, 192, 202), Desc = "Chrome heavy pistol that sends ragdolls flying" }),
		Magnet = table.freeze({ Name = "Chaos Magnet", Category = "Gadgets", Kind = "Gadget", Cost = 110, Tier = 2, Cooldown = 1.0, Range = 55, Damage = 10, Impulse = 50, Color = Color3.fromRGB(88, 154, 255), Desc = "Pulls every nearby ragdoll & prop into a pile" }),
		FragGrenade = table.freeze({ Name = "Frag Grenade", Category = "Throwables", Kind = "Weapon", Cost = 125, Tier = 2, Cooldown = 1.1, Range = 68, Damage = 65, Impulse = 108, Color = Color3.fromRGB(86, 134, 78), Desc = "Bouncing explosive grenade with radial blast" }),
		OilThrower = table.freeze({ Name = "Oil Slicker", Category = "Experimental", Kind = "Weapon", Cost = 140, Tier = 2, Cooldown = 0.85, Range = 45, Damage = 8, Impulse = 22, Color = Color3.fromRGB(48, 42, 56), Desc = "Coats targets in slippery fuel (combo w/ Fire!)" }),

		-- Mid Escalation (3m - 8m)
		Sledgehammer = table.freeze({ Name = "Sledgehammer", Category = "Melee", Kind = "Weapon", Cost = 165, Tier = 3, Cooldown = 0.72, Range = 10.5, Damage = 62, Impulse = 112, Color = Color3.fromRGB(122, 130, 142), Desc = "Crushing two-hand slam that guarantees fractures" }),
		Shotgun = table.freeze({ Name = "Pump Shotgun", Category = "Guns", Kind = "Weapon", Cost = 190, Tier = 3, Cooldown = 0.78, Range = 65, Damage = 58, Impulse = 104, Color = Color3.fromRGB(64, 56, 52), Desc = "Multi-pellet close-range ragdoll cannon" }),
		Flamethrower = table.freeze({ Name = "Flamethrower", Category = "Experimental", Kind = "Weapon", Cost = 210, Tier = 3, Cooldown = 0.55, Range = 36, Damage = 32, Impulse = 30, Color = Color3.fromRGB(255, 102, 34), Desc = "Ignites streets, oil slicks & panicking crowds" }),
		StickyBomb = table.freeze({ Name = "Sticky C4", Category = "Throwables", Kind = "Weapon", Cost = 230, Tier = 3, Cooldown = 1.0, Range = 58, Damage = 72, Impulse = 118, Color = Color3.fromRGB(240, 62, 62), Desc = "Sticks to cars or ragdolls & blasts after 1.5s" }),
		FreezeRay = table.freeze({ Name = "Freeze Ray", Category = "Experimental", Kind = "Weapon", Cost = 250, Tier = 3, Cooldown = 0.9, Range = 58, Damage = 24, Impulse = 25, Color = Color3.fromRGB(92, 224, 255), Desc = "Encases dummies in sliding shatterable ice" }),
		SubmachineGun = table.freeze({ Name = "Street SMG", Category = "Guns", Kind = "Weapon", Cost = 275, Tier = 3, Cooldown = 0.14, Range = 85, Damage = 20, Impulse = 32, Color = Color3.fromRGB(54, 58, 66), Desc = "Rapid-fire street sprayer for crowd chaos" }),

		-- Late Power Toys (10m - 20m)
		SizeRay = table.freeze({ Name = "Shrink/Grow", Category = "Experimental", Kind = "Weapon", Cost = 310, Tier = 4, Cooldown = 1.1, Range = 58, Damage = 10, Impulse = 18, Color = Color3.fromRGB(186, 98, 255), Desc = "Shrinks dummies tiny or blows them up giant" }),
		GravityGun = table.freeze({ Name = "Gravity Gun", Category = "Experimental", Kind = "Weapon", Cost = 350, Tier = 4, Cooldown = 0.65, Range = 68, Damage = 28, Impulse = 122, Color = Color3.fromRGB(255, 168, 44), Desc = "Launches cars, barrels & ragdolls across blocks" }),
		VacuumCannon = table.freeze({ Name = "Vacuum Cannon", Category = "Experimental", Kind = "Weapon", Cost = 390, Tier = 4, Cooldown = 1.0, Range = 56, Damage = 26, Impulse = 115, Color = Color3.fromRGB(68, 232, 188), Desc = "Sucks crowds together then blasts them outward" }),
		RpgLauncher = table.freeze({ Name = "Street RPG", Category = "Guns", Kind = "Weapon", Cost = 440, Tier = 4, Cooldown = 1.35, Range = 125, Damage = 90, Impulse = 145, Color = Color3.fromRGB(92, 114, 72), Desc = "High-velocity rocket launcher with massive blast" }),
		BlackHoleCannon = table.freeze({ Name = "Black Hole", Category = "Experimental", Kind = "Weapon", Cost = 520, Tier = 4, Cooldown = 2.0, Range = 72, Damage = 55, Impulse = 140, Color = Color3.fromRGB(128, 52, 255), Desc = "Vortex singularity pulling cars & NPCs skyward" }),
	}),
	Order = table.freeze({
		"TetherRope", "BaseballBat", "Pistol9mm", "Balloon",
		"Crowbar", "MiniRocket", "HeavyPistol45", "Magnet", "FragGrenade", "OilThrower",
		"Sledgehammer", "Shotgun", "Flamethrower", "StickyBomb", "FreezeRay", "SubmachineGun",
		"SizeRay", "GravityGun", "VacuumCannon", "RpgLauncher", "BlackHoleCannon",
	}),
})

-- Slice 3: Modular Snap-Together Contraptions
GameConfig.Contraptions = table.freeze({
	GridSnapStuds = 2,
	PlaceRangeStuds = 72,
	PlaceCooldownSec = 0.25,
	Catalog = table.freeze({
		SpringLauncher = table.freeze({ Name = "Spring Pad", Size = Vector3.new(6, 1.4, 6), Color = Color3.fromRGB(255, 200, 35) }),
		ConveyorBelt = table.freeze({ Name = "Conveyor", Size = Vector3.new(6, 1.0, 12), Color = Color3.fromRGB(65, 195, 255) }),
		IndustrialFan = table.freeze({ Name = "Turbo Fan", Size = Vector3.new(6, 6, 3), Color = Color3.fromRGB(115, 225, 255) }),
		PistonCrusher = table.freeze({ Name = "Piston Press", Size = Vector3.new(6, 9, 6), Color = Color3.fromRGB(255, 115, 45) }),
		WreckingBall = table.freeze({ Name = "Wrecking Ball", Size = Vector3.new(6, 14, 6), Color = Color3.fromRGB(120, 130, 145) }),
		SpinningHammer = table.freeze({ Name = "Spin Hammer", Size = Vector3.new(10, 6, 10), Color = Color3.fromRGB(235, 65, 95) }),
		LaunchRamp = table.freeze({ Name = "Stunt Ramp", Size = Vector3.new(10, 4.5, 12), Color = Color3.fromRGB(255, 165, 30) }),
		ExplosiveBarrel = table.freeze({ Name = "Boom Barrel", Size = Vector3.new(3.2, 4.4, 3.2), Color = Color3.fromRGB(220, 40, 40) }),
		PressurePlate = table.freeze({ Name = "Trigger Plate", Size = Vector3.new(5, 0.5, 5), Color = Color3.fromRGB(80, 240, 115) }),
	}),
	Order = table.freeze({
		"SpringLauncher", "ConveyorBelt", "IndustrialFan",
		"PistonCrusher", "WreckingBall", "SpinningHammer",
		"LaunchRamp", "ExplosiveBarrel", "PressurePlate",
	}),
})

GameConfig.DataStore = table.freeze({
	StoreName = "RagdollCity_Profiles_v1",
	SchemaVersion = 1,
	AutosaveIntervalSec = 90,
})

-- Slice 5: Expanded City Districts, City Chaos Breaches & Co-op Party Modes
GameConfig.Districts = table.freeze({
	ResetCooldownSec = 2.5,
	TeleportCooldownSec = 1.0,
	Order = table.freeze({ "HighwayOverpass", "ConstructionSite", "SuburbanCulDeSac" }),
	Catalog = table.freeze({
		HighwayOverpass = table.freeze({
			Name = "Highway Overpass",
			Subtitle = "Elevated pileup, stunt gap & fuel barrels",
			ActionLabel = "Pileup Blast",
			Color = Color3.fromRGB(255, 162, 46),
		}),
		ConstructionSite = table.freeze({
			Name = "Skyscraper Site",
			Subtitle = "Collapsible steel tower & wrecking crane",
			ActionLabel = "Detonate Tower",
			Color = Color3.fromRGB(245, 206, 48),
		}),
		SuburbanCulDeSac = table.freeze({
			Name = "Suburban Cul-de-Sac",
			Subtitle = "Smashable homes, fences, pool & BBQ",
			ActionLabel = "Yard Havoc",
			Color = Color3.fromRGB(82, 214, 134),
		}),
	}),
})

GameConfig.Breaches = table.freeze({
	ChaosThreshold = 100,
	DurationSec = 28,
	CooldownSec = 14,
	RareCrateCash = 350,
	MaxActiveMeteors = 10,
	Order = table.freeze({ "ZeroGOutage", "GiantMutantBreach", "SwarmOutbreak", "MeteorStrike" }),
	Catalog = table.freeze({
		ZeroGOutage = table.freeze({
			Name = "ZERO-G OUTAGE",
			Subtitle = "City-wide gravity failure! Everything floats!",
			Color = Color3.fromRGB(72, 228, 255),
		}),
		GiantMutantBreach = table.freeze({
			Name = "GIANT MUTANT BREACH",
			Subtitle = "Colossal Lab Titan escaped onto Main Street!",
			Color = Color3.fromRGB(162, 92, 255),
		}),
		SwarmOutbreak = table.freeze({
			Name = "SWARM OUTBREAK",
			Subtitle = "Hyper-charged ragdoll mob flooding the city!",
			Color = Color3.fromRGB(255, 178, 42),
		}),
		MeteorStrike = table.freeze({
			Name = "METEOR STRIKE",
			Subtitle = "Watch the red rings — incoming fiery boulders!",
			Color = Color3.fromRGB(255, 72, 62),
		}),
	}),
})

GameConfig.Coop = table.freeze({
	MaxPartySize = 4,
	ScoreAttackDurationSec = 60,
	FactionWarsDurationSec = 75,
	FactionTargetPerSide = 4,
	ScoreAttackCashPerPoint = 4,
})

-- Phase 2: GTA Mission Chain, Permanent Unlocks, Personal Garage & Body Armor
GameConfig.Perks = table.freeze({
	ArmorTierMax = table.freeze({ [0] = 0, [1] = 100, [2] = 150 }),
	ClearStarsCooldownSec = 60,
	GarageCooldownSec = 10,
	SafehouseCooldownSec = 15,
})

GameConfig.GarageVehicles = table.freeze({
	Order = table.freeze({ "CitySedan", "MuscleCar", "Lowrider", "SuperCar", "ArmoredSUV" }),
	Catalog = table.freeze({
		CitySedan = table.freeze({ Name = "City Sedan", Tag = "STARTER", Speed = "38", UnlockHint = "Starter Ride" }),
		MuscleCar = table.freeze({ Name = "Muscle Car", Tag = "MISSION 1", Speed = "46", UnlockHint = "Complete Mission 1: Boost a Ride" }),
		Lowrider = table.freeze({ Name = "Custom Lowrider", Tag = "MISSION 3", Speed = "40", UnlockHint = "Complete Mission 3: Skyline Airtime" }),
		SuperCar = table.freeze({ Name = "Apex SuperCar", Tag = "MISSION 6", Speed = "54", UnlockHint = "Complete Mission 6: Downtown Boss" }),
		ArmoredSUV = table.freeze({ Name = "Armored SUV", Tag = "MISSION 6", Speed = "39", UnlockHint = "Complete Mission 6: Downtown Boss" }),
	}),
})

GameConfig.Missions = table.freeze({
	Order = table.freeze({
		"M1_GetawayWheels",
		"M2_CornerStickup",
		"M3_SkyscraperStunt",
		"M4_TurfSweep",
		"M5_ExpresswayEscape",
		"M6_BigScore",
	}),
	Catalog = table.freeze({
		M1_GetawayWheels = table.freeze({
			Id = "M1_GetawayWheels",
			Title = "Boost a Ride",
			Objective = "Steal & drive any car in the city",
			EventType = "DriveVehicle",
			Goal = 1,
			RewardCash = 350,
			RewardText = "+$350 · Personal Garage & Muscle Car",
			UnlockPerks = table.freeze({ "GarageSpawner" }),
			UnlockVehicles = table.freeze({ "CitySedan", "MuscleCar" }),
			ArmorLevel = 0,
		}),
		M2_CornerStickup = table.freeze({
			Id = "M2_CornerStickup",
			Title = "First Score",
			Objective = "Rob any store, cafe, or bank register",
			EventType = "RobStore",
			Goal = 1,
			RewardCash = 500,
			RewardText = "+$500 · Kevlar Body Armor (+100 Shield)",
			UnlockPerks = table.freeze({ "BodyArmor" }),
			UnlockVehicles = table.freeze({}),
			ArmorLevel = 1,
		}),
		M3_SkyscraperStunt = table.freeze({
			Id = "M3_SkyscraperStunt",
			Title = "Skyline Airtime",
			Objective = "Launch off any Stunt Ramp or Garage Roof",
			EventType = "StuntRamp",
			Goal = 1,
			RewardCash = 650,
			RewardText = "+$650 · Custom Lowrider in Garage",
			UnlockPerks = table.freeze({}),
			UnlockVehicles = table.freeze({ "Lowrider" }),
			ArmorLevel = 0,
		}),
		M4_TurfSweep = table.freeze({
			Id = "M4_TurfSweep",
			Title = "Street Heat",
			Objective = "Take down 4 gangsters or hostile targets",
			EventType = "TargetKO",
			Goal = 4,
			RewardCash = 900,
			RewardText = "+$900 · Skyline Safehouse Fast-Travel [O]",
			UnlockPerks = table.freeze({ "SafehouseKey" }),
			UnlockVehicles = table.freeze({}),
			ArmorLevel = 0,
		}),
		M5_ExpresswayEscape = table.freeze({
			Id = "M5_ExpresswayEscape",
			Title = "Ghost the Heat",
			Objective = "Escape or wipe a ★2+ Wanted level",
			EventType = "EscapeWanted2",
			Goal = 1,
			RewardCash = 1200,
			RewardText = "+$1,200 · Burner Phone Clear-Stars [K]",
			UnlockPerks = table.freeze({ "ClearStars" }),
			UnlockVehicles = table.freeze({}),
			ArmorLevel = 0,
		}),
		M6_BigScore = table.freeze({
			Id = "M6_BigScore",
			Title = "Downtown Boss",
			Objective = "Pull off 2 more store or bank robberies",
			EventType = "RobStore",
			Goal = 2,
			RewardCash = 2500,
			RewardText = "+$2,500 · SuperCar, Armored SUV & Heavy Armor",
			UnlockPerks = table.freeze({ "BodyArmor" }),
			UnlockVehicles = table.freeze({ "SuperCar", "ArmoredSUV" }),
			ArmorLevel = 2,
		}),
	}),
})

-- 7 Retention Pillars Configuration (Street Ranks, Public Street HQ, Co-Op Gates, Trophies, Tomorrow Board)
GameConfig.Retention = table.freeze({
	Ranks = table.freeze({
		table.freeze({ Level = 1, Title = "Rookie", MinXp = 0, Unlock = "Starter Street HQ Plot" }),
		table.freeze({ Level = 2, Title = "Street Scrapper", MinXp = 25, Unlock = "Neon Cuffs Aura & HQ Neon Arch" }),
		table.freeze({ Level = 3, Title = "Alley Brawler", MinXp = 90, Unlock = "HQ Boombox & Custom Paint" }),
		table.freeze({ Level = 4, Title = "Block Menace", MinXp = 200, Unlock = "HQ Stunt Cannon & Underglow" }),
		table.freeze({ Level = 5, Title = "Chaos Enforcer", MinXp = 380, Unlock = "Chrome Shoulder Aura" }),
		table.freeze({ Level = 6, Title = "District Boss", MinXp = 640, Unlock = "HQ Vault Display & Gold Trim" }),
		table.freeze({ Level = 7, Title = "Bio-Lab Syndicate", MinXp = 980, Unlock = "Hologram HQ Billboard" }),
		table.freeze({ Level = 8, Title = "City Kingpin", MinXp = 1450, Unlock = "Floating Kingpin Crown (10h Flex)" }),
		table.freeze({ Level = 9, Title = "Apex Director", MinXp = 2100, Unlock = "Apex Bio-Glow Trail" }),
		table.freeze({ Level = 10, Title = "Ragdoll Legend", MinXp = 3000, Unlock = "Golden Halo & Legend Tag" }),
	}),
	HqThemes = table.freeze({
		Order = table.freeze({ "NeonStreet", "GoldPenthouse", "CyberLab", "GarageIndustrial", "ToxicHazard" }),
		Catalog = table.freeze({
			NeonStreet = table.freeze({ Name = "Neon Street", BaseHex = "1C222D", AccentHex = "22E8D2", Cost = 0 }),
			GarageIndustrial = table.freeze({ Name = "Steel Garage", BaseHex = "262B32", AccentHex = "F88E3E", Cost = 0 }),
			CyberLab = table.freeze({ Name = "Bio-Lab Cyber", BaseHex = "14242A", AccentHex = "48AEFF", Cost = 350 }),
			ToxicHazard = table.freeze({ Name = "Toxic Hazard", BaseHex = "1D241C", AccentHex = "9EF83E", Cost = 500 }),
			GoldPenthouse = table.freeze({ Name = "Gold Penthouse", BaseHex = "2A2218", AccentHex = "F6C042", Cost = 900 }),
		}),
	}),
	HqItems = table.freeze({
		Order = table.freeze({ "CarTurntable", "TrophyCase", "PunchingBag", "NeonArch", "Boombox", "StuntCannon", "VaultDisplay", "HologramSign" }),
		Catalog = table.freeze({
			CarTurntable = table.freeze({ Name = "Car Turntable", Cost = 0, SlotHint = "Shows your styled Garage ride" }),
			TrophyCase = table.freeze({ Name = "Trophy Case", Cost = 0, SlotHint = "Displays unlocked city trophies" }),
			PunchingBag = table.freeze({ Name = "Heavy Bag", Cost = 120, SlotHint = "Punchable training dummy bag" }),
			NeonArch = table.freeze({ Name = "Neon Entry Arch", Cost = 180, SlotHint = "Glowing custom street entrance" }),
			Boombox = table.freeze({ Name = "Street Boombox", Cost = 240, SlotHint = "Pumps synth beats at your HQ" }),
			StuntCannon = table.freeze({ Name = "HQ Stunt Cannon", Cost = 420, SlotHint = "Launches visitors across the block" }),
			VaultDisplay = table.freeze({ Name = "Gold Vault Stack", Cost = 650, SlotHint = "Flexes your heist cash pile" }),
			HologramSign = table.freeze({ Name = "Holo Sky-Beam", Cost = 950, SlotHint = "Projects your HQ name in the sky" }),
		}),
	}),
	PaintSwatches = table.freeze({
		"22E8D2", "F6C042", "F05266", "48AEFF", "A87AFF", "3AE49A", "F88E3E", "F85C94", "E8EEF6", "1E242E",
	}),
	Trophies = table.freeze({
		Order = table.freeze({ "FirstHqClaim", "BankHeistKing", "CoopVaultCracker", "CoopTitanSlayer", "Streak7Survivor", "IncubatorHatched", "KingpinRank8" }),
		Catalog = table.freeze({
			FirstHqClaim = table.freeze({ Name = "Block Owner", Hint = "Claim & customize your public Street HQ", Rarity = "Common" }),
			BankHeistKing = table.freeze({ Name = "Jackpot Bandit", Hint = "Roll a Rare or Mythic robbery jackpot", Rarity = "Rare" }),
			CoopVaultCracker = table.freeze({ Name = "Dynamic Duo", Hint = "Crack the 2-Player Armored Mega-Vault with a partner", Rarity = "Rare" }),
			CoopTitanSlayer = table.freeze({ Name = "Titan Breakers", Hint = "Open a 2-Player Heavy Titan Crate or Co-Op Breach", Rarity = "Rare" }),
			Streak7Survivor = table.freeze({ Name = "7-Day Veteran", Hint = "Reach a 7-day login streak", Rarity = "Rare" }),
			IncubatorHatched = table.freeze({ Name = "Mad Alchemist", Hint = "Hatch a Rare Serum inside the 20h Lab Incubator", Rarity = "Mythic" }),
			KingpinRank8 = table.freeze({ Name = "City Kingpin", Hint = "Reach Street Rank 8 to unlock the Floating Crown", Rarity = "Mythic" }),
		}),
	}),
	Coop = table.freeze({
		MegaVaultCooldownSec = 90,
		MegaVaultPayout = 450,
		MegaVaultXp = 45,
		FriendBonusPerFriend = 0.15,
		MaxFriendBonus = 0.45,
	}),
	IncubatorDurationSec = 20 * 3600,
	DailyEvents = table.freeze({
		table.freeze({ Title = "DOUBLE ROBBERY DAY", Bonus = "+50% Cash on every Store & Bank Heist" }),
		table.freeze({ Title = "ZERO-G STUNT FEST", Bonus = "Bonus Air-Time XP & Low-Gravity Breaches" }),
		table.freeze({ Title = "BIO-LAB MUTANT RUSH", Bonus = "2x Alchemy Discovery Cash & Incubator Boost" }),
		table.freeze({ Title = "CO-OP CREW PAYDAY", Bonus = "Extra Mega-Vault & Friend Crew Multipliers" }),
		table.freeze({ Title = "TURBO CRATE FRENZY", Bonus = "Faster Supply Drops & Higher Mythic Odds" }),
		table.freeze({ Title = "SATURDAY CHAOS LIVE", Bonus = "Peak Weekend Breaches & Rare Blueprint Drops" }),
		table.freeze({ Title = "STREET KINGPIN SUNDAY", Bonus = "+35% Street Rank XP across every activity" }),
	}),
})

return table.freeze(GameConfig)
