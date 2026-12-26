--!strict
-- Drop-In Custom GUI Icon & Image Registry (Nano Banana 3 -> Studio Asset IDs).
-- Upload PNGs from custom-assets/ui-icons/ via Roblox Studio Asset Manager, then
-- paste "rbxassetid://1234567890" (or just the numeric asset ID) into any slot below.
-- Empty strings ("") cleanly fall back to built-in procedural icons/labels.

export type IconCategory = "Weapons" | "Vehicles" | "HudIcons" | "UiFrames"

local CustomAssetIds = {}

-- All 21 catalog weapons & gadgets (keys match GameConfig.Toys.Order) + extra icon slots
CustomAssetIds.Weapons = {
	-- Tier 1 Starters
	TetherRope = "rbxassetid://120105722728528", -- custom-assets/ui-icons/TetherRope_icon.png
	BaseballBat = "rbxassetid://75782566468735", -- custom-assets/ui-icons/BaseballBat_icon.png
	Pistol9mm = "rbxassetid://107329682574096", -- custom-assets/ui-icons/Pistol9mm_icon.png
	Balloon = "rbxassetid://81927553681389", -- custom-assets/ui-icons/Balloon_icon.png

	-- Tier 2 Early Escalation
	Crowbar = "rbxassetid://118569037884695", -- custom-assets/ui-icons/SteelCrowbar_icon.png
	MiniRocket = "rbxassetid://114177437580196", -- custom-assets/ui-icons/MiniRocket_icon.png
	HeavyPistol45 = "", -- optional custom icon
	Magnet = "", -- optional custom icon
	FragGrenade = "", -- optional custom icon
	OilThrower = "rbxassetid://75027928009565", -- custom-assets/ui-icons/OilSlickCan_icon.png

	-- Tier 3 Mid Escalation
	Sledgehammer = "", -- optional custom icon
	Shotgun = "rbxassetid://75531576303782", -- custom-assets/ui-icons/Shotgun_icon.png
	Flamethrower = "rbxassetid://117732799933758", -- custom-assets/ui-icons/FlameThrower_icon.png
	StickyBomb = "", -- optional custom icon
	FreezeRay = "rbxassetid://94115683016453", -- custom-assets/ui-icons/FreezeRay_icon.png
	SubmachineGun = "rbxassetid://131891929656053", -- custom-assets/ui-icons/SMG_icon.png

	-- Tier 4 Late Power Toys
	SizeRay = "", -- optional custom icon
	GravityGun = "rbxassetid://110450770302008", -- custom-assets/ui-icons/GravityGun_icon.png
	VacuumCannon = "", -- optional custom icon
	RpgLauncher = "rbxassetid://103746352823720", -- custom-assets/ui-icons/RocketLauncher_icon.png
	BlackHoleCannon = "", -- optional custom icon

	-- Bonus Pre-Generated Weapon/Gadget Icons (ready for upcoming catalog additions)
	AssaultRifle = "rbxassetid://132019902421173", -- custom-assets/ui-icons/AssaultRifle_icon.png
	SniperRifle = "rbxassetid://126516652721215", -- custom-assets/ui-icons/SniperRifle_icon.png
	SpringPunch = "rbxassetid://140143765519380", -- custom-assets/ui-icons/SpringPunch_icon.png
} :: { [string]: string }

-- All 7 drivable vehicle archetypes
CustomAssetIds.Vehicles = {
	CitySedan = "rbxassetid://88039243236653", -- custom-assets/ui-icons/CitySedan_icon.png
	MuscleCar = "rbxassetid://86172812476262", -- custom-assets/ui-icons/MuscleCar_icon.png
	Lowrider = "rbxassetid://118092707683863", -- custom-assets/ui-icons/Lowrider_icon.png
	SuperCar = "rbxassetid://101321998256610", -- custom-assets/ui-icons/SuperCar_icon.png
	ArmoredSUV = "rbxassetid://82525943593097", -- custom-assets/ui-icons/ArmoredSUV_icon.png
	PoliceCruiser = "rbxassetid://101136012054606", -- custom-assets/ui-icons/PoliceCruiser_icon.png
	SwatVan = "rbxassetid://102374660638809", -- custom-assets/ui-icons/SwatVan_icon.png
} :: { [string]: string }

-- All 19 Core HUD, Dock, Top-Bar & City World icons
CustomAssetIds.HudIcons = {
	Cash = "rbxassetid://122923682557431", -- custom-assets/ui-icons/CashStack_icon.png
	WantedStar = "rbxassetid://83040850893140", -- custom-assets/ui-icons/WantedStar_icon.png
	Armor = "rbxassetid://140043024423646", -- custom-assets/ui-icons/KevlarArmor_icon.png
	GarageKey = "rbxassetid://79256429374157", -- custom-assets/ui-icons/GarageKey_icon.png
	Safehouse = "rbxassetid://103014450085263", -- custom-assets/ui-icons/Safehouse_icon.png
	BurnerPhone = "rbxassetid://93124412349899", -- custom-assets/ui-icons/BurnerPhone_icon.png
	Mission = "rbxassetid://134802250889681", -- custom-assets/ui-icons/MissionTarget_icon.png
	PoliceBadge = "rbxassetid://85187033581369", -- custom-assets/ui-icons/PoliceBadge_icon.png
	SpawnRagdoll = "rbxassetid://122783677863996", -- custom-assets/ui-icons/SpawnRagdoll_icon.png
	SlowMoClock = "rbxassetid://136065122755904", -- custom-assets/ui-icons/SlowMoClock_icon.png
	ArsenalBag = "rbxassetid://73239847545947", -- custom-assets/ui-icons/ArsenalBag_icon.png
	DoctorMedkit = "rbxassetid://131294332589346", -- custom-assets/ui-icons/DoctorMedkit_icon.png
	-- Streamlined Top-Bar & Left-Dock icons
	LabFlask = "rbxassetid://123964617527034", -- custom-assets/ui-icons/LabFlask_icon.png
	CitySkyline = "rbxassetid://126385046091355", -- custom-assets/ui-icons/CitySkyline_icon.png
	SandboxSliders = "rbxassetid://104586781882703", -- custom-assets/ui-icons/SandboxSliders_icon.png
	BuildWrench = "rbxassetid://105284789508853", -- custom-assets/ui-icons/BuildWrench_icon.png
	ShopCart = "rbxassetid://70593430864486", -- custom-assets/ui-icons/ShopCart_icon.png
	DailyGift = "rbxassetid://114254406875556", -- custom-assets/ui-icons/DailyGift_icon.png
	Multiplayer = "rbxassetid://140170520784916", -- custom-assets/ui-icons/Multiplayer_icon.png
	-- Backward-compatible aliases / optional world icons
	Apartment = "", -- falls back to/from Safehouse if only one is filled
	PayNSpray = "", -- optional Pay-N-Spray marker icon
} :: { [string]: string }

-- Group-owned (Aiis_games / Group 106360012) bespoke brushed-steel + smoked-glass UI frames.
-- Empty strings cleanly fall back to built-in procedural glass & subtle shade-line frames.
CustomAssetIds.UiFrames = {
	SteelModal9Slice = "rbxassetid://135087411227395",
	SteelCard9Slice = "rbxassetid://99829043307967",
	SteelRimGlow9Slice = "rbxassetid://95504477234231",
	SteelPill9Slice = "rbxassetid://82015454613350",
	HudPlayerPlate = "rbxassetid://83537752789824",
	HudClockPlate = "rbxassetid://93776443615172",
	HudCombatDockPlate = "rbxassetid://95549631539054",
	HudRadarBezel = "rbxassetid://118719096075599",
	HudHexPip = "rbxassetid://82906562934362",
	DiamondTreadTile = "rbxassetid://126501640028413", -- seamless truck-bed star & diamond tread overlay
	WheelWedge = "rbxassetid://125212139531832", -- 60° brushed-steel radial wedge PNG (Group 106360012)
	WheelWedgeGlow = "rbxassetid://139280994902443", -- 60° tintable rim-glow wedge PNG (Group 106360012)
	WheelCenterHub = "rbxassetid://127908578236014", -- circular brushed-steel hub PNG (Group 106360012)
} :: { [string]: string }

-- Exact 9-slice center bounds { x0, y0, x1, y1 } matching custom-assets/ui-frames/manifest.json
CustomAssetIds.UiFrameSlices = table.freeze({
	SteelModal9Slice = table.freeze({ 56, 56, 200, 200 }),
	SteelCard9Slice = table.freeze({ 36, 36, 156, 156 }),
	SteelRimGlow9Slice = table.freeze({ 36, 36, 156, 156 }),
	SteelPill9Slice = table.freeze({ 28, 22, 132, 58 }),
})

local CATEGORY_TABLES: { [IconCategory]: { [string]: string } } = {
	Weapons = CustomAssetIds.Weapons,
	Vehicles = CustomAssetIds.Vehicles,
	HudIcons = CustomAssetIds.HudIcons,
	UiFrames = CustomAssetIds.UiFrames,
}

local HUD_ALIASES: { [string]: string } = {
	Safehouse = "Apartment",
	Apartment = "Safehouse",
}

local function normalizeAssetId(raw: any): string?
	if type(raw) ~= "string" then
		return nil
	end
	local trimmed = string.match(raw, "^%s*(.-)%s*$")
	if not trimmed or trimmed == "" then
		return nil
	end
	if string.match(trimmed, "^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	return trimmed
end

-- Returns a valid non-empty "rbxassetid://..." string if configured, or nil to use default UI.
function CustomAssetIds.GetIcon(category: IconCategory, id: string): string?
	local bucket = CATEGORY_TABLES[category]
	if not bucket then
		return nil
	end
	local resolved = normalizeAssetId(bucket[id])
	if resolved then
		return resolved
	end
	if category == "HudIcons" then
		local alias = HUD_ALIASES[id]
		if alias then
			return normalizeAssetId(bucket[alias])
		end
	end
	return nil
end

return CustomAssetIds
