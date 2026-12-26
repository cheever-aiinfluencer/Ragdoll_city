--!strict
-- Shared strict Luau types for Ragdoll Project (Slices 1–4 Contract).
-- Owned by Coordinator. Do not modify from feature subagents without approval.

export type NpcArchetype = "Coward" | "Hothead" | "Medic" | "Cop"

export type NpcMood = "Idle" | "Stroll" | "Annoyed" | "Fighting" | "Panicking" | "Reviving" | "Chasing" | "Ragdolled" | "Downed" | "Hit" | "Grabbed" | "SerumDazed"

export type LimbId = "Head" | "Torso" | "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"

export type LabHazardId = "ZeroG" | "DropPit" | "Crusher" | "WindTunnel" | "FireHazard"

export type VfxMode = "MildBlood" | "CleanXRay"

export type VehicleId = "MuscleCar" | "PoliceCruiser" | "SwatVan" | "CitySedan" | "Lowrider" | "SuperCar" | "ArmoredSUV"

export type GadgetId = "TetherRope" | "MiniRocket" | "Balloon" | "Magnet"

export type WeaponId = "GravityGun" | "OilThrower" | "Flamethrower" | "FreezeRay" | "SizeRay" | "VacuumCannon"

export type ToyId = GadgetId | WeaponId

export type TrapPartId =
	"SpringLauncher"
	| "ConveyorBelt"
	| "IndustrialFan"
	| "PistonCrusher"
	| "WreckingBall"
	| "SpinningHammer"
	| "LaunchRamp"
	| "ExplosiveBarrel"
	| "PressurePlate"

export type TrapPlacement = {
	PartId: TrapPartId,
	OffsetX: number,
	OffsetY: number,
	OffsetZ: number,
	YawDeg: number,
}

export type ContraptionPreset = {
	Slot: number,
	Name: string,
	Zone: "Lab" | "Street",
	Parts: { TrapPlacement },
}

export type PresetSummary = {
	Slot: number,
	Name: string,
	Count: number,
	Zone: string,
}

export type SerumId = "Giant" | "Tiny" | "Bouncy" | "Fire" | "Cryo" | "Aggressive" | "Magnet" | "Helium"

export type ProstheticId = "SpringLegs" | "JetpackArm" | "MagnetHead" | "WreckingArm" | "ThrusterPack"

export type ProstheticSlot = "Legs" | "Arms" | "Head" | "Back"

export type MutationRecipe = {
	Id: string,
	Name: string,
	Ingredients: { SerumId },
	Hint: string,
	Color: Color3,
	VoicePitch: number,
	Scale: number,
	RewardCash: number,
	EffectTag: string,
}

export type BodyScanResult = {
	DummyId: string,
	Archetype: string,
	Mood: string,
	MutationName: string?,
	LimbHP: { [string]: number },
	Fractured: { [string]: boolean },
	Prosthetics: { [string]: string },
	Alive: boolean?,
	BloodPercent: number?,
	InjuredLimbs: { string }?,
	BrokenBones: { string }?,
}

export type VoiceCategory =
	"Provoke"
	| "FightStart"
	| "Pain"
	| "Panic"
	| "Fire"
	| "Witness"
	| "CarDodge"
	| "Medic"
	| "Cop"
	| "Bystander"
	| "DynamicTTS"

export type VoiceLinePayload = {
	DummyId: string,
	Archetype: NpcArchetype,
	Category: VoiceCategory,
	Text: string,
	UseTTS: boolean,
	Opening: boolean?,
	PitchScale: number?,
}

export type VfxImpactPayload = {
	AttackerUserId: number?,
	Position: Vector3,
	Normal: Vector3,
	Intensity: number,
	BoneBroken: boolean,
	WelcomeUserId: number?,
	Limb: LimbId?,
	TargetModel: Model?,
	HitKind: ("Impact" | "Gun" | "Explosion")?,
	Damage: number?,
	PopText: string?,
}

export type StuntEntry = {
	Id: string,
	Title: string,
	Progress: number,
	Goal: number,
	RewardCash: number,
	Completed: boolean,
}

export type MinimapBlip = {
	Id: string,
	Kind: "Cop" | "Swat" | "Vehicle" | "Crate" | "Lab" | "Dummy",
	X: number,
	Z: number,
}

export type DailyRewardData = {
	Streak: number,
	LastClaimEpoch: number,
	GraceUsed: boolean,
	TotalClaims: number,
	LifetimeStreak: number?,
	BestStreak: number?,
	ShieldsAvailable: number?,
	RecoveryQuestActive: boolean?,
}

export type HqThemeId = "NeonStreet" | "GoldPenthouse" | "CyberLab" | "GarageIndustrial" | "ToxicHazard"
export type HqItemId = "CarTurntable" | "TrophyCase" | "Boombox" | "StuntCannon" | "VaultDisplay" | "NeonArch" | "PunchingBag" | "HologramSign"

export type HqPlacedItem = {
	ItemId: HqItemId,
	SlotIndex: number,
	YawDeg: number,
}

export type HqPlotData = {
	ThemeId: HqThemeId,
	AccentHex: string,
	SignText: string,
	SidekickName: string,
	SidekickArchetype: NpcArchetype,
	SidekickColorHex: string,
	PlacedItems: { HqPlacedItem },
	UnlockedItems: { [string]: boolean },
}

export type VehicleStyleData = {
	PrimaryHex: string,
	AccentHex: string,
	UnderglowHex: string,
	PlateText: string,
}

export type IncubatorData = {
	Active: boolean,
	StartedEpoch: number,
	ReadyEpoch: number,
	RecipeId: string,
}

export type PlayerProfileV1 = {
	SchemaVersion: number,
	Cash: number,
	Xp: number,
	UnlockedToys: { [string]: boolean },
	SavedPresets: { any },
	DiscoveredMutations: { [string]: boolean },
	EquippedProsthetics: { [string]: string },
	DailyRewards: DailyRewardData?,
	CompletedMissions: { [string]: boolean }?,
	ActiveMissionId: string?,
	MissionProgress: number?,
	OwnedVehicles: { [string]: boolean }?,
	UnlockedPerks: { [string]: boolean }?,
	ArmorLevel: number?,
	StreetRank: number?,
	StreetXp: number?,
	HqPlot: HqPlotData?,
	VehicleStyle: VehicleStyleData?,
	UnlockedTrophies: { [string]: boolean }?,
	Incubator: IncubatorData?,
}

export type MissionSnapshot = {
	ActiveMissionId: string?,
	MissionIndex: number,
	TotalMissions: number,
	Title: string,
	Objective: string,
	RewardText: string,
	Progress: number,
	Goal: number,
	AllCompleted: boolean,
	CompletedMissions: { [string]: boolean },
	OwnedVehicles: { [string]: boolean },
	UnlockedPerks: { [string]: boolean },
	ArmorLevel: number,
	ClearStarsCooldown: number,
	GarageCooldown: number,
	SafehouseCooldown: number,
}

export type HudSnapshot = {
	Cash: number,
	WantedStars: number,
	SlowMoActive: boolean,
	BayDoorOpen: boolean,
	ActiveDummyCount: number,
	Stunts: { StuntEntry },
	UnlockedToys: { string }?,
	EquippedToy: ToyId?,
	TrialToy: ToyId?,
	TrialRemainingSec: number?,
	ActiveVehicleCount: number?,
	StreetRank: number?,
	StreetRankTitle: string?,
	StreetRankXp: number?,
	StreetRankNextXp: number?,
	PrestigeGoalTitle: string?,
	PrestigeGoalProgress: number?,
	PrestigeGoalMax: number?,
	FriendCrewCount: number?,
	FriendCrewMult: number?,
}

-- Slice 5: Expanded Districts, City Chaos Breaches & Co-op Party Modes
export type DistrictId = "HighwayOverpass" | "ConstructionSite" | "SuburbanCulDeSac"

export type BreachId = "ZeroGOutage" | "GiantMutantBreach" | "SwarmOutbreak" | "MeteorStrike"

export type CoopModeId = "FreeRoam" | "FactionWars" | "ScoreAttack"

export type BreachStateSnapshot = {
	NextBreachInSec: number,
	ChaosMeter: number,
	ActiveBreach: BreachId?,
	TimeRemainingSec: number,
	CrateActive: boolean,
	RareBlueprintsUnlocked: number,
}

export type PartyMemberInfo = {
	UserId: number,
	Name: string,
	Score: number,
}

export type CoopStateSnapshot = {
	PartyId: string?,
	HostUserId: number?,
	Members: { PartyMemberInfo },
	CoopBuildEnabled: boolean,
	ActiveMode: CoopModeId,
	ModeTimeRemainingSec: number,
	FactionScores: { Hotheads: number, Cops: number }?,
	OnlinePlayers: { { UserId: number, Name: string } }?,
}

-- Slice 6: Ethical Monetization & 7-Day Daily Rewards
export type MonetizationSnapshot = {
	OwnedPasses: { [string]: boolean },
	CashMultiplier: number,
	ContraptionBudget: number,
	DirectorPowers: boolean,
}

export type DailyRewardSnapshot = {
	CurrentStreak: number,
	NextDay: number,
	CanClaim: boolean,
	SecondsUntilNextClaim: number,
	GraceAvailable: boolean,
	LastClaimUsedGrace: boolean,
	TotalClaims: number,
	LifetimeStreak: number?,
	BestStreak: number?,
	ShieldsAvailable: number?,
	RecoveryQuestActive: boolean?,
}

-- Pass B: Sandbox Settings, NPC Look, Multiplayer Lobby & Guided Onboarding
export type ViolenceStyle = "MildRed" | "StylizedPurple" | "CyanXRay" | "Off"
export type HostilityMode = "Peaceful" | "Normal" | "Aggressive" | "Riot"
export type NpcBodyStyle = "Man" | "Blocky" | "Woman" | "Mixed"
export type NpcFaceStyle = "Man" | "Woman" | "Mixed" | "Classic"

export type SandboxSettingsSnapshot = {
	ViolenceStyle: ViolenceStyle,
	RagdollCount: number,
	Hostility: HostilityMode,
	WantedEnabled: boolean,
	GravityPercent: number,
	RunSpeed: number,
	GangFriendlyFire: boolean,
	NpcBody: NpcBodyStyle,
	NpcFace: NpcFaceStyle,
	OutfitAccent: string,
	BloodColor: string,
}

export type LobbyStateSnapshot = {
	LobbyMode: "Public" | "Private",
	LobbyCode: string?,
	MemberNames: { string },
	IsHost: boolean,
	PvPEnabled: boolean,
	SafeShieldRemainingSec: number,
}

export type OnboardingSnapshot = {
	Active: boolean,
	Completed: boolean,
	Skipped: boolean,
	CurrentStep: number,
	TotalSteps: number,
	StepId: string,
	StepTitle: string,
	StepHint: string,
	RewardCash: number,
	TargetPos: Vector3?,
}

export type HqSnapshot = {
	PlotIndex: number?,
	Data: HqPlotData,
	VehicleStyle: VehicleStyleData,
	StreetRank: number,
	StreetRankTitle: string,
	StreetXp: number,
	NextRankXp: number,
	UnlockedTrophies: { [string]: boolean },
}

export type CoopGateStatus = {
	GateId: string,
	Title: string,
	PlayersOnPad: number,
	RequiredPlayers: number,
	OnPad: boolean,
	RewardText: string,
	CooldownRemainingSec: number,
	FriendCrewCount: number,
	FriendCrewMult: number,
}

export type CollectionBookEntry = {
	Id: string,
	Name: string,
	Category: "Weapons" | "Mutations" | "Vehicles" | "Trophies",
	Unlocked: boolean,
	Hint: string,
	Rarity: "Common" | "Rare" | "Mythic",
}

export type CollectionBookSnapshot = {
	Entries: { CollectionBookEntry },
	TotalUnlocked: number,
	TotalEntries: number,
	CategoryCounts: { [string]: { Unlocked: number, Total: number } },
}

export type TomorrowBoardSnapshot = {
	TodayTitle: string,
	TodayBonusText: string,
	TomorrowTitle: string,
	TomorrowBonusText: string,
	SecondsUntilReset: number,
	Incubator: IncubatorData,
	IncubatorRemainingSec: number,
	IncubatorReady: boolean,
	IncubatorRecipeName: string,
}

export type CrateRevealPayload = {
	Source: string,
	Rarity: "Common" | "Rare" | "Mythic",
	RewardTitle: string,
	RewardSubtitle: string,
	ReelLabels: { string },
	WinningIndex: number,
}

return {}
