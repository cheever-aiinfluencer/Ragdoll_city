--!strict
-- Shared Fighter Progression Ranks & Data-Driven Anime/FF Special Moves catalog.
-- Each move composes interchangeable Movement, Delivery, Vfx, and Animation blocks from FighterMoveBlocks.
-- Uses existing PlayerProfileV1 fields (Xp, Cash, UnlockedPerks["FightMove_" .. Id]) — zero schema changes.

local Blocks = require(script.Parent:WaitForChild("FighterMoveBlocks") :: ModuleScript)

export type FighterMoveId = string

export type FighterMoveSpec = {
	Id: FighterMoveId,
	Name: string,
	ShortName: string,
	Hotkey: string,
	KeyCodeName: string,
	UnlockXp: number,
	BuyCost: number,
	CooldownSec: number,
	Range: number,
	Damage: number,
	Impulse: number,
	XpReward: number,
	Color: Color3,
	Description: string,
	Movement: Blocks.MovementBlock,
	Delivery: Blocks.DeliveryBlock,
	Vfx: Blocks.VfxBlock,
	Animation: Blocks.AnimationBlock,
	RagdollControl: Blocks.RagdollControlBlock?,
}

export type FighterRankSpec = {
	Rank: number,
	Title: string,
	MinXp: number,
	DamageMult: number,
	ForceMult: number,
	CooldownMult: number,
}

local FighterMoves = {}

FighterMoves.PERK_PREFIX = "FightMove_"
FighterMoves.Blocks = Blocks

FighterMoves.Ranks = table.freeze({
	{ Rank = 1, Title = "Street Rookie", MinXp = 0, DamageMult = 1.00, ForceMult = 1.00, CooldownMult = 1.00 },
	{ Rank = 2, Title = "Street Brawler", MinXp = 80, DamageMult = 1.08, ForceMult = 1.10, CooldownMult = 0.96 },
	{ Rank = 3, Title = "Ring Contender", MinXp = 200, DamageMult = 1.15, ForceMult = 1.16, CooldownMult = 0.92 },
	{ Rank = 4, Title = "City Sensei", MinXp = 400, DamageMult = 1.22, ForceMult = 1.22, CooldownMult = 0.88 },
	{ Rank = 5, Title = "Ragdoll Legend", MinXp = 750, DamageMult = 1.30, ForceMult = 1.28, CooldownMult = 0.82 },
}) :: { FighterRankSpec }

FighterMoves.Order = {
	"RisingUppercut",
	"WhirlingVortex",
	"MeteorSlam",
	"PhantomBarrage",
} :: { FighterMoveId }

FighterMoves.Catalog = {
	RisingUppercut = {
		Id = "RisingUppercut", Name = "Skybreaker Uppercut", ShortName = "SKYBREAK",
		Hotkey = "5", KeyCodeName = "Five",
		UnlockXp = 60, BuyCost = 180, CooldownSec = 5.5, Range = 11, Damage = 28, Impulse = 86, XpReward = 14,
		Color = Color3.fromRGB(255, 206, 64),
		Description = "Spiral rising uppercut that launches nearby fighters sky-high.",
		Movement = { Kind = "UppercutHop", Forward = 16, Up = 34 },
		Delivery = { Kind = "ConeBurst", ForwardOffset = 4, MinDot = 0.15, UpBias = 0.9, RagdollSec = 3.2 },
		Vfx = { Preset = "Pillar", PrimaryColor = Color3.fromRGB(255, 212, 68), SecondaryColor = Color3.fromRGB(255, 174, 48), GroundRipple = true, ImpactFlash = false },
		Animation = { AnimationId = "", Speed = 1.15 },
		RagdollControl = { Spin = "Backflip", SpinSpeed = 24, DominoBowling = true, KoLaunchMult = 1.65 },
	},
	WhirlingVortex = {
		Id = "WhirlingVortex", Name = "Whirling Vortex", ShortName = "VORTEX",
		Hotkey = "6", KeyCodeName = "Six",
		UnlockXp = 150, BuyCost = 350, CooldownSec = 8.5, Range = 20, Damage = 24, Impulse = 78, XpReward = 20,
		Color = Color3.fromRGB(82, 232, 255),
		Description = "Summon a spinning wind cyclone that orbits dummies & props, then blasts them outward.",
		Movement = { Kind = "None", Forward = 0, Up = 0 },
		Delivery = { Kind = "VortexOrbit", Pulses = 6, IntervalSec = 0.22, OrbitSpeed = 38, PullMax = 30, Lift = 14, UpBias = 0.65, RagdollSec = 3.6 },
		Vfx = { Preset = "Vortex", PrimaryColor = Color3.fromRGB(76, 232, 255), SecondaryColor = Color3.fromRGB(168, 128, 255), GroundRipple = true, ImpactFlash = false },
		Animation = { AnimationId = "", Speed = 1.0 },
		RagdollControl = { Spin = "Corkscrew", SpinSpeed = 28, DominoBowling = true, KoLaunchMult = 1.7 },
	},
	MeteorSlam = {
		Id = "MeteorSlam", Name = "Quake Slam", ShortName = "QUAKE",
		Hotkey = "7", KeyCodeName = "Seven",
		UnlockXp = 280, BuyCost = 550, CooldownSec = 10.0, Range = 18, Damage = 34, Impulse = 92, XpReward = 24,
		Color = Color3.fromRGB(255, 108, 68),
		Description = "Crush the pavement with an expanding radial shockwave that sends crowds flying.",
		Movement = { Kind = "SlamHop", Forward = 12, Up = 24 },
		Delivery = { Kind = "DelayedShockwave", DelaySec = 0.24, UpBias = 0.72, RagdollSec = 3.8 },
		Vfx = { Preset = "Shockwave", PrimaryColor = Color3.fromRGB(255, 96, 52), SecondaryColor = Color3.fromRGB(255, 206, 72), GroundRipple = true, ImpactFlash = true },
		Animation = { AnimationId = "", Speed = 1.1 },
		RagdollControl = { Spin = "Cartwheel", SpinSpeed = 24, DominoBowling = true, KoLaunchMult = 1.75 },
	},
	PhantomBarrage = {
		Id = "PhantomBarrage", Name = "Phantom Flurry", ShortName = "FLURRY",
		Hotkey = "8", KeyCodeName = "Eight",
		UnlockXp = 450, BuyCost = 850, CooldownSec = 11.0, Range = 16, Damage = 38, Impulse = 98, XpReward = 28,
		Color = Color3.fromRGB(186, 112, 255),
		Description = "Dash-step 5-hit anime afterimage flurry ending in a bone-cracking finisher.",
		Movement = { Kind = "DashForward", Forward = 42, Up = 0 },
		Delivery = { Kind = "MultiHitFlurry", Hits = 5, IntervalSec = 0.13, StrikeRange = 11, ForwardOffset = 5, MinDot = 0.2, UpBias = 0.45, RagdollSec = 3.6 },
		Vfx = { Preset = "SlashFlurry", PrimaryColor = Color3.fromRGB(186, 112, 255), SecondaryColor = Color3.fromRGB(255, 216, 82), GroundRipple = false, ImpactFlash = true },
		Animation = { AnimationId = "", Speed = 1.25 },
		RagdollControl = { Spin = "WildTumble", SpinSpeed = 32, DominoBowling = true, KoLaunchMult = 1.85 },
	},
} :: { [FighterMoveId]: FighterMoveSpec }

function FighterMoves.GetRankForXp(xp: number): (FighterRankSpec, FighterRankSpec?)
	local clean = math.max(0, math.floor(xp or 0))
	local current = FighterMoves.Ranks[1]
	local nextRank: FighterRankSpec? = nil
	for i, spec in FighterMoves.Ranks do
		if clean >= spec.MinXp then
			current = spec
			nextRank = FighterMoves.Ranks[i + 1]
		else
			break
		end
	end
	return current, nextRank
end

function FighterMoves.PerkKey(moveId: FighterMoveId): string
	return FighterMoves.PERK_PREFIX .. moveId
end

function FighterMoves.IsUnlocked(xp: number, unlockedPerks: { [string]: boolean }?, moveId: FighterMoveId): boolean
	local spec = FighterMoves.Catalog[moveId]
	if not spec then return false end
	if xp >= spec.UnlockXp then return true end
	return unlockedPerks ~= nil and unlockedPerks[FighterMoves.PerkKey(moveId)] == true
end

-- Registers a validated custom move recipe cleanly at runtime/tests without modifying runner code.
function FighterMoves.RegisterMove(spec: FighterMoveSpec): (boolean, string)
	local ok, reason = Blocks.ValidateSpec(spec)
	if not ok then return false, reason end
	if not FighterMoves.Catalog[spec.Id] then
		table.insert(FighterMoves.Order, spec.Id)
	end
	FighterMoves.Catalog[spec.Id] = spec
	return true, "Registered"
end

return FighterMoves
