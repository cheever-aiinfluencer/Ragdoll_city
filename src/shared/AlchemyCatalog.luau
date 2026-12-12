--!strict
-- Locked Slice 4 Contract: 8 Base Serums, 22 Compound Mutations & 5 Cybernetic Prosthetics.

local Types = require(script.Parent:WaitForChild("Types"))

local AlchemyCatalog = {}

AlchemyCatalog.SerumOrder = table.freeze({
	"Giant", "Tiny", "Bouncy", "Fire", "Cryo", "Aggressive", "Magnet", "Helium",
} :: { Types.SerumId })

AlchemyCatalog.Serums = table.freeze({
	Giant = table.freeze({ Name = "Giant", Color = Color3.fromRGB(60, 195, 95), VoicePitch = 0.62, Scale = 1.75 }),
	Tiny = table.freeze({ Name = "Tiny", Color = Color3.fromRGB(175, 110, 255), VoicePitch = 1.58, Scale = 0.55 }),
	Bouncy = table.freeze({ Name = "Bouncy", Color = Color3.fromRGB(255, 120, 210), VoicePitch = 1.15, Scale = 1.0 }),
	Fire = table.freeze({ Name = "Fire", Color = Color3.fromRGB(255, 95, 35), VoicePitch = 0.92, Scale = 1.05 }),
	Cryo = table.freeze({ Name = "Cryo", Color = Color3.fromRGB(95, 225, 255), VoicePitch = 1.08, Scale = 1.0 }),
	Aggressive = table.freeze({ Name = "Rage", Color = Color3.fromRGB(235, 45, 55), VoicePitch = 0.85, Scale = 1.12 }),
	Magnet = table.freeze({ Name = "Magnet", Color = Color3.fromRGB(90, 140, 255), VoicePitch = 0.95, Scale = 1.0 }),
	Helium = table.freeze({ Name = "Helium", Color = Color3.fromRGB(255, 235, 95), VoicePitch = 1.88, Scale = 1.0 }),
})

local function recipe(
	id: string, name: string, ing: { Types.SerumId }, hint: string,
	col: Color3, pitch: number, scale: number, reward: number, tag: string
): Types.MutationRecipe
	return table.freeze({
		Id = id, Name = name, Ingredients = table.freeze(ing), Hint = hint,
		Color = col, VoicePitch = pitch, Scale = scale, RewardCash = reward, EffectTag = tag,
	})
end

AlchemyCatalog.Recipes = table.freeze({
	recipe("MagmaTitan", "Magma Titan", { "Fire", "Giant" }, "Huge + blazing heat", Color3.fromRGB(255, 90, 30), 0.60, 1.85, 80, "FireAura"),
	recipe("SqueakyKaiju", "Squeaky Kaiju", { "Giant", "Helium" }, "Towering size + balloon gas", Color3.fromRGB(255, 220, 80), 1.88, 1.90, 90, "Float"),
	recipe("MegaPinball", "Mega Pinball", { "Bouncy", "Giant" }, "Colossal rubber physics", Color3.fromRGB(255, 110, 200), 0.68, 1.75, 75, "SuperBounce"),
	recipe("GlacierBrute", "Glacier Brute", { "Cryo", "Giant" }, "Colossus frozen solid", Color3.fromRGB(100, 225, 255), 0.64, 1.80, 80, "FrostAura"),
	recipe("RampageHulk", "Rampage Hulk", { "Aggressive", "Giant" }, "Giant + pure street fury", Color3.fromRGB(60, 215, 85), 0.58, 1.85, 95, "HyperBrawl"),
	recipe("GravityColossus", "Gravity Colossus", { "Giant", "Magnet" }, "Massive magnetic pull", Color3.fromRGB(90, 130, 255), 0.62, 1.80, 85, "MagnetPull"),
	recipe("ChipmunkGremlin", "Chipmunk Gremlin", { "Helium", "Tiny" }, "Shrunk + squeaky float", Color3.fromRGB(255, 235, 130), 2.00, 0.52, 80, "Float"),
	recipe("PocketInferno", "Pocket Inferno", { "Fire", "Tiny" }, "Tiny fiery street menace", Color3.fromRGB(255, 115, 45), 1.55, 0.55, 75, "FireAura"),
	recipe("SuperFlea", "Super Flea", { "Bouncy", "Tiny" }, "Microscopic rubber jumper", Color3.fromRGB(245, 130, 240), 1.60, 0.55, 75, "SuperBounce"),
	recipe("AnkleBiter", "Ankle Biter", { "Aggressive", "Tiny" }, "Tiny + angry brawler", Color3.fromRGB(240, 60, 80), 1.65, 0.55, 85, "HyperBrawl"),
	recipe("FrostSprite", "Frost Sprite", { "Cryo", "Tiny" }, "Mini icy street slider", Color3.fromRGB(130, 240, 255), 1.60, 0.55, 75, "FrostAura"),
	recipe("ScrapImp", "Scrap Imp", { "Magnet", "Tiny" }, "Small magnet collecting junk", Color3.fromRGB(115, 155, 255), 1.55, 0.55, 80, "MagnetPull"),
	recipe("PinballMeteor", "Pinball Meteor", { "Bouncy", "Fire" }, "Bouncing blazing fireball", Color3.fromRGB(255, 135, 50), 1.05, 1.05, 85, "FireBounce"),
	recipe("SkyHopper", "Sky Hopper", { "Bouncy", "Helium" }, "Moon-gravity rubber jumper", Color3.fromRGB(255, 200, 235), 1.80, 1.00, 80, "FloatBounce"),
	recipe("IcePinball", "Ice Pinball", { "Bouncy", "Cryo" }, "Slippery ricochet dummy", Color3.fromRGB(145, 235, 255), 1.15, 1.00, 80, "SuperBounce"),
	recipe("ThermalShock", "Thermal Shock", { "Cryo", "Fire" }, "Fire meets deep freeze", Color3.fromRGB(215, 185, 255), 1.00, 1.05, 95, "SteamBlast"),
	recipe("PyroManiac", "Pyro Maniac", { "Aggressive", "Fire" }, "Raging street arsonist", Color3.fromRGB(255, 65, 35), 0.85, 1.12, 90, "FireAura"),
	recipe("BlimpBomb", "Blimp Bomb", { "Fire", "Helium" }, "Floats skyward then booms", Color3.fromRGB(255, 170, 60), 1.85, 1.15, 95, "BlimpPop"),
	recipe("PolarVortex", "Polar Vortex", { "Cryo", "Magnet" }, "Draws crowd into frost", Color3.fromRGB(85, 195, 255), 0.95, 1.05, 90, "MagnetPull"),
	recipe("SqueakyMenace", "Squeaky Menace", { "Aggressive", "Helium" }, "Furious chipmunk brawler", Color3.fromRGB(255, 115, 125), 1.92, 1.00, 85, "HyperBrawl"),
	recipe("ApexKaiju", "Apex Kaiju", { "Aggressive", "Fire", "Giant" }, "3-serum: Giant + Fire + Rage", Color3.fromRGB(255, 55, 20), 0.55, 2.05, 160, "ApexBoss"),
	recipe("QuantumGremlin", "Quantum Gremlin", { "Bouncy", "Helium", "Tiny" }, "3-serum: Tiny + Bouncy + Helium", Color3.fromRGB(180, 255, 145), 2.05, 0.50, 150, "FloatBounce"),
} :: { Types.MutationRecipe })

AlchemyCatalog.Milestones = table.freeze({
	table.freeze({ Count = 3, RewardCash = 120, Title = "Lab Apprentice" }),
	table.freeze({ Count = 8, RewardCash = 250, Title = "Mad Alchemist" }),
	table.freeze({ Count = 15, RewardCash = 400, Title = "Mutation Master" }),
	table.freeze({ Count = 22, RewardCash = 750, Title = "Complete Codex!" }),
})

AlchemyCatalog.ProstheticOrder = table.freeze({
	"SpringLegs", "JetpackArm", "MagnetHead", "WreckingArm", "ThrusterPack",
} :: { Types.ProstheticId })

AlchemyCatalog.Prosthetics = table.freeze({
	SpringLegs = table.freeze({ Name = "Spring Legs", Slot = "Legs" :: Types.ProstheticSlot, Color = Color3.fromRGB(255, 210, 40), Desc = "Super-leaps & bouncy ragdolls" }),
	JetpackArm = table.freeze({ Name = "Jetpack Arm", Slot = "Arms" :: Types.ProstheticSlot, Color = Color3.fromRGB(255, 95, 45), Desc = "Wild spinning rocket arm" }),
	MagnetHead = table.freeze({ Name = "Magnet Head", Slot = "Head" :: Types.ProstheticSlot, Color = Color3.fromRGB(85, 170, 255), Desc = "Pulls loose props onto head" }),
	WreckingArm = table.freeze({ Name = "Wrecking Arm", Slot = "Arms" :: Types.ProstheticSlot, Color = Color3.fromRGB(165, 175, 190), Desc = "Massive iron smash fist" }),
	ThrusterPack = table.freeze({ Name = "Thruster Pack", Slot = "Back" :: Types.ProstheticSlot, Color = Color3.fromRGB(65, 235, 190), Desc = "Ignites on panic or ragdoll" }),
})

local recipeByKey: { [string]: Types.MutationRecipe } = {}
for _, r in AlchemyCatalog.Recipes do
	local sorted = table.clone(r.Ingredients)
	table.sort(sorted)
	recipeByKey[table.concat(sorted, "+")] = r
end

function AlchemyCatalog.MakeKey(ingredients: { Types.SerumId }): string
	local seen: { [string]: boolean } = {}
	local clean: { string } = {}
	for _, id in ingredients do
		if AlchemyCatalog.Serums[id] and not seen[id] then
			seen[id] = true
			table.insert(clean, id)
		end
	end
	table.sort(clean)
	return table.concat(clean, "+")
end

function AlchemyCatalog.ResolveRecipe(ingredients: { Types.SerumId }): Types.MutationRecipe?
	local key = AlchemyCatalog.MakeKey(ingredients)
	if recipeByKey[key] then
		return recipeByKey[key]
	end
	return nil
end

return table.freeze(AlchemyCatalog)
