--!strict
-- 12-State Official Classic Roblox Face Catalog + optional CustomImageId override slots.
-- NpcFaceBuilder resolves & caches authentic classic Face Decal textures at startup.

export type FaceEntry = {
	Key: string,
	Label: string,
	CatalogId: number,
	DirectTexture: string?,
	FallbackIds: { number }?,
	CustomOverrideKey: string?,
}

local FaceCatalog = {}

FaceCatalog.DEFAULT_SMILE = "rbxasset://textures/face.png"

-- Paste uploaded rbxassetid://<id> strings here to automatically swap in custom PNG faces:
--   SwatHeadset  -> swat_headset.png
--   CowardCrying -> coward_crying.png
--   MutantHorror -> mutant_horror.png
FaceCatalog.CustomImageOverrides = {
	SwatHeadset = "",  -- optional rbxassetid:// for swat_headset.png
	CowardCrying = "", -- optional rbxassetid:// for coward_crying.png
	MutantHorror = "", -- optional rbxassetid:// for mutant_horror.png
}

-- All 12+ authentic classic Roblox catalog face states
FaceCatalog.Entries = table.freeze({
	-- Default Archetype / Role Faces
	ManFace = table.freeze({
		Key = "ManFace",
		Label = "Man Face (Civilian)",
		CatalogId = 86487700,
	}),
	WomanFace = table.freeze({
		Key = "WomanFace",
		Label = "Woman Face (Civilian)",
		CatalogId = 86487766,
	}),
	SeriousScar = table.freeze({
		Key = "SeriousScar",
		Label = "Serious Scar (Hothead Default)",
		CatalogId = 255827175,
	}),
	Chill = table.freeze({
		Key = "Chill",
		Label = "Chill (Medic Default)",
		CatalogId = 7074764,
	}),
	CheckIt = table.freeze({
		Key = "CheckIt",
		Label = "Check It (Cop Default)",
		CatalogId = 7074786,
	}),
	Skeptic = table.freeze({
		Key = "Skeptic",
		Label = "Skeptic (SWAT Default)",
		CatalogId = 31117267,
		CustomOverrideKey = "SwatHeadset",
	}),
	ClassicSmile = table.freeze({
		Key = "ClassicSmile",
		Label = "Classic Smile (Lab Dummy Default)",
		CatalogId = 332842,
		DirectTexture = "rbxasset://textures/face.png",
	}),

	-- Live Mood Swap Faces
	Grr = table.freeze({
		Key = "Grr",
		Label = "Grr! (Fighting / Provoked)",
		CatalogId = 19398554,
	}),
	Clenched = table.freeze({
		Key = "Clenched",
		Label = ">_< Clenched (Hit / Bone Fracture)",
		CatalogId = 15324577,
	}),
	Shocked = table.freeze({
		Key = "Shocked",
		Label = "Shocked (Grabbed / Mid-Air)",
		CatalogId = 147144644,
		FallbackIds = table.freeze({ 15013192 }), -- :-O fallback
	}),
	Aghast = table.freeze({
		Key = "Aghast",
		Label = "Aghast (Coward Panic)",
		CatalogId = 9250633,
		CustomOverrideKey = "CowardCrying",
	}),
	Dizzy = table.freeze({
		Key = "Dizzy",
		Label = "Dizzy (Downed / KO)",
		CatalogId = 10907551,
		FallbackIds = table.freeze({ 10907549 }),
	}),
	Drool = table.freeze({
		Key = "Drool",
		Label = "Drool (Serum-Dazed)",
		CatalogId = 7074893,
	}),
	GiantBoss = table.freeze({
		Key = "GiantBoss",
		Label = "Grr! (Giant Mutant Boss)",
		CatalogId = 19398554,
		CustomOverrideKey = "MutantHorror",
	}),
})

FaceCatalog.AllKeys = table.freeze({
	"ManFace",
	"WomanFace",
	"SeriousScar",
	"Chill",
	"CheckIt",
	"Skeptic",
	"ClassicSmile",
	"Grr",
	"Clenched",
	"Shocked",
	"Aghast",
	"Dizzy",
	"Drool",
	"GiantBoss",
})

function FaceCatalog.GetCustomOverride(overrideKey: string?): string?
	if not overrideKey or overrideKey == "" then
		return nil
	end
	local val = (FaceCatalog.CustomImageOverrides :: { [string]: string })[overrideKey]
	if typeof(val) == "string" and val ~= "" and string.find(val, "rbxassetid://", 1, true) == 1 then
		return val
	end
	return nil
end

function FaceCatalog.GetDefaultKeyForNpc(
	archetype: string?,
	zone: string?,
	isSwat: boolean?,
	isGiantBoss: boolean?,
	civilianRoll: number?
): string
	if isGiantBoss then
		return "GiantBoss"
	end
	if isSwat then
		return "Skeptic"
	end
	if zone == "Lab" then
		return "ClassicSmile"
	end
	if archetype == "Hothead" then
		return "SeriousScar"
	elseif archetype == "Medic" then
		return "Chill"
	elseif archetype == "Cop" then
		return "CheckIt"
	end
	-- Civilians (Coward / street pedestrians): 50/50 random Man Face & Woman Face
	local pick = if typeof(civilianRoll) == "number" then civilianRoll else math.random()
	return if pick < 0.5 then "ManFace" else "WomanFace"
end

return FaceCatalog
