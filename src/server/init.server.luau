--!strict
-- Sequential Server Bootstrap (Slice 1 — Owned by Coordinator).
-- Wires shared remotes, world builders, ragdoll physics, talking AI, combat, stunts, and slow-mo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[Server] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))

-- 1. Create all RemoteEvents before any domain module binds listeners
Remotes.initServer()

-- 2. Require domain modules with bounded WaitForChild
local RagdollFolder = script:WaitForChild("Ragdoll", 10)
local AIFolder = script:WaitForChild("AI", 10)
local WorldFolder = script:WaitForChild("World", 10)
local CombatFolder = script:WaitForChild("Combat", 10)
assert(RagdollFolder and AIFolder and WorldFolder and CombatFolder, "[Server] Missing domain folders")

local RagdollRig = require(RagdollFolder:WaitForChild("RagdollRig", 10))
local LimbDamage = require(RagdollFolder:WaitForChild("LimbDamage", 10))
local GrabService = require(RagdollFolder:WaitForChild("GrabService", 10))

local NpcRigBuilder = require(AIFolder:WaitForChild("NpcRigBuilder", 10))
local NpcFaceBuilder = require(AIFolder:WaitForChild("NpcFaceBuilder", 10))
local DummySpawner = require(AIFolder:WaitForChild("DummySpawner", 10))
local NpcBrain = require(AIFolder:WaitForChild("NpcBrain", 10))
local ProvocationService = require(AIFolder:WaitForChild("ProvocationService", 10))

local CityBlockBuilder = require(WorldFolder:WaitForChild("CityBlockBuilder", 10))
local WorkshopLabBuilder = require(WorldFolder:WaitForChild("WorkshopLabBuilder", 10))
local LabHazardController = require(WorldFolder:WaitForChild("LabHazardController", 10))
local WorldResetService = require(WorldFolder:WaitForChild("WorldResetService", 10))

local MeleeService = require(CombatFolder:WaitForChild("MeleeService", 10))
local StuntClipboard = require(CombatFolder:WaitForChild("StuntClipboard", 10))

-- 3. Server Slow-Mo state & stunt event normalizer
local BASE_GRAVITY = workspace.Gravity
local slowMoActive = false
local lastSlowMoToggle = 0

local STUNT_MAP: { [string]: string } = {
	BoneCrack = "Fracture",
	BigThrow = "GrabThrow",
	TauntProvoke = "Taunt",
	StartBrawl = "BrawlStart",
	CopVsNpc = "BrawlStart",
	CopArrestNpc = "CopAlert",
	LabHazardTriggered = "LabHazardHit",
	LabReleasedToStreet = "BayDoorOpen",
}

local ZONE_STARTERS: { [string]: { string } } = {
	Street = { "Hothead", "Hothead", "Coward", "Coward", "Medic", "Cop" },
	Lab = { "Hothead", "Coward", "Medic" },
}

local onSlice5ChaosEvent: ((Player?, string) -> ())? = nil
local onPassBStuntEvent: ((Player?, string) -> ())? = nil
local onPhase2MissionEvent: ((Player?, string) -> ())? = nil
local onRetentionStuntEvent: ((Player?, string) -> ())? = nil
local getSandboxBaseGravityFn: (() -> number)? = nil
local hasDirectorPowersFn: ((Player) -> boolean)? = nil

local function forwardStunt(player: Player?, eventName: string, data: { [string]: any }?)
	local mapped = STUNT_MAP[eventName] or eventName
	StuntClipboard.RecordEvent(player, mapped, data)
	if onSlice5ChaosEvent then
		onSlice5ChaosEvent(player, mapped)
	end
	if onPassBStuntEvent then
		onPassBStuntEvent(player, mapped)
	end
	if onPhase2MissionEvent then
		onPhase2MissionEvent(player, mapped)
	end
	if onRetentionStuntEvent then
		onRetentionStuntEvent(player, mapped)
	end
end

local function syncBayDoorState(isOpen: boolean)
	workspace:SetAttribute("BayDoorOpen", isOpen)
	NpcBrain.SetBayDoorOpen(isOpen)
	StuntClipboard.SetWorldSnapshotInfo({ BayDoorOpen = isOpen })
end

local function syncDummyCount()
	StuntClipboard.SetWorldSnapshotInfo({ ActiveDummyCount = #DummySpawner.GetActiveDummies() })
end

local function toggleRagdoll(model: Model, active: boolean, duration: number?)
	if active then RagdollRig.EnterRagdoll(model, duration) else RagdollRig.ExitRagdoll(model) end
end

-- 4. Kick off non-blocking face preload, then build world first (City Block + Workshop Lab)
NpcFaceBuilder.Preload()
workspace:SetAttribute("CityDayStart",workspace:GetServerTimeNow())
CityBlockBuilder.Init()
CityBlockBuilder.Build()
WorkshopLabBuilder.Init()
WorkshopLabBuilder.Build()
workspace:SetAttribute("BayDoorOpen", false)

-- 5. StuntClipboard & player lifecycle
StuntClipboard.Init({
	GetBayDoorOpen = WorkshopLabBuilder.IsBayDoorOpen,
	GetActiveDummyCount = function() return #DummySpawner.GetActiveDummies() end,
	GetSlowMoActive = function() return slowMoActive end,
})
Players.PlayerAdded:Connect(function(player: Player)
	StuntClipboard.OnPlayerAdded(player)
	Remotes.get(Remotes.Names.SlowMoChanged):FireClient(
		player, slowMoActive, if slowMoActive then GameConfig.SlowMo.TimeScale else 1.0
	)
end)
Players.PlayerRemoving:Connect(StuntClipboard.OnPlayerRemoving)
for _, player in Players:GetPlayers() do StuntClipboard.OnPlayerAdded(player) end

-- 6. Ragdoll & Physics Core (Agent 1)
RagdollRig.Init({
	OnCorpseCleanup = function(model: Model)
		local zone = model:GetAttribute("Zone")
		local arch = model:GetAttribute("Archetype")
		local respawn = (zone == "Street" or zone == "Lab")
			and not model:GetAttribute("IsGangMember")
			and not model:GetAttribute("IsSwat")
			and not model:GetAttribute("IsGiantBoss")
			and not model:GetAttribute("IsTrafficDriver")
			and typeof(arch) == "string"
		DummySpawner.DespawnDummy(model)
		if respawn and #DummySpawner.GetActiveDummies() < GameConfig.Limits.MaxActiveDummies then
			DummySpawner.SpawnDummy(arch :: string, nil, zone :: string)
		end
	end,
})
LimbDamage.Init({
	RagdollRig = RagdollRig,
	OnStuntEvent = function(eventName: string, player: Player?, data: { [string]: any }?)
		forwardStunt(player, eventName, data)
	end,
})
GrabService.Init({
	RagdollRig = RagdollRig,
	LimbDamage = LimbDamage,
	OnStuntEvent = function(eventName: string, player: Player?, data: { [string]: any }?)
		forwardStunt(player, eventName, data)
	end,
})

-- 7. Talking GTA NPC AI (Agent 2)
NpcRigBuilder.InitTemplate()
DummySpawner.Init({
	RagdollRig = { SetupRig = RagdollRig.SetupCharacter },
	LimbDamage = LimbDamage,
	OnDummySpawned = function(model: Model, archetype: any)
		NpcBrain.RegisterNpc(model, archetype)
		syncDummyCount()
	end,
	OnDummyDespawned = function(model: Model)
		NpcBrain.UnregisterNpc(model)
		GrabService.ReleaseTarget(model)
		RagdollRig.Cleanup(model)
		LimbDamage.Cleanup(model)
		syncDummyCount()
	end,
})

NpcBrain.Init({
	DummySpawner = DummySpawner,
	RagdollRig = RagdollRig,
	LimbDamage = {
		ApplyLimbDamage = LimbDamage.ApplyLimbDamage,
		SetMovementSpeed = LimbDamage.SetMovementSpeed,
		HealDummy = LimbDamage.HealDummy,
		HasFracture = function(model: Model): boolean
			local snap = LimbDamage.GetLimbState(model)
			return snap ~= nil and snap.FracturedCount > 0
		end,
	},
	OnBark = function(npc: Model, category: any, text: string?)
		ProvocationService.EmitBark(npc, category, text)
	end,
	OnStuntEvent = forwardStunt,
})

ProvocationService.Init({
	DummySpawner = DummySpawner,
	NpcBrain = NpcBrain,
	OnStuntEvent = forwardStunt,
})

-- 8. Lab Hazards & World Reset (Agent 3 — after WorkshopLabBuilder.Build())
local labBuilderProxy = {
	GetHazardNodes = WorkshopLabBuilder.GetHazardNodes,
	GetLabFolder = WorkshopLabBuilder.GetLabFolder,
	IsBayDoorOpen = WorkshopLabBuilder.IsBayDoorOpen,
	ToggleBayDoor = function(open: boolean?): boolean
		local isOpen = WorkshopLabBuilder.ToggleBayDoor(open)
		syncBayDoorState(isOpen)
		return isOpen
	end,
}

LabHazardController.Init({
	WorkshopLabBuilder = labBuilderProxy,
	RagdollRig = { SetRagdolled = toggleRagdoll, Ragdoll = RagdollRig.EnterRagdoll },
	LimbDamage = {
		ApplyDamage = function(dummy: Model, limbId: string, amount: number, force: number?)
			local imp = if force and force > 0 then Vector3.new(0, force, 0) else nil
			LimbDamage.ApplyLimbDamage(dummy, limbId, amount, imp, nil)
		end,
		DamageLimb = function(dummy: Model, limbId: string, amount: number)
			LimbDamage.ApplyLimbDamage(dummy, limbId, amount, nil, nil)
		end,
	},
	NpcBrain = {
		AlertNearby = function(origin: Vector3, radius: number, eventType: string)
			local mapped = if eventType == "Fire" then "Fire" elseif eventType == "Hazard" then "Explosion" else "Threat"
			NpcBrain.AlertNearby(origin, radius, mapped, nil)
		end,
	},
	OnStuntEvent = function(eventName: string, payload: { [string]: any })
		local p = payload.Player
		forwardStunt(if typeof(p) == "Instance" and p:IsA("Player") then p else nil, eventName, payload)
	end,
})

WorldResetService.Init({
	CityBlockBuilder = CityBlockBuilder,
	WorkshopLabBuilder = labBuilderProxy,
	LabHazardController = LabHazardController,
	GrabService = {
		ReleaseAll = function()
			for _, p in Players:GetPlayers() do GrabService.ReleasePlayerGrab(p) end
		end,
		Release = GrabService.ReleasePlayerGrab,
	},
	DummySpawner = {
		ResetZone = function(zone: string)
			DummySpawner.ClearZone(zone)
			local starter = ZONE_STARTERS[zone]
			if starter then
				for _, arch in starter do DummySpawner.SpawnDummy(arch, nil, zone) end
			end
		end,
	},
})

local origResetScope = WorldResetService.ResetScope
WorldResetService.ResetScope = function(scope: string, player: Player?)
	origResetScope(scope, player)
	if player then StuntClipboard.RecordEvent(player, "WorldReset") end
end

-- 9. Player Melee Combat (Agent 4)
MeleeService.Init({
	RagdollRig = { SetRagdoll = toggleRagdoll, EnableRagdoll = RagdollRig.EnterRagdoll },
	LimbDamage = LimbDamage,
	NpcBrain = {
		TriggerAggro = function(model: Model, player: Player) NpcBrain.TriggerAggro(model, player) end,
		AlertNearby = function(origin: Vector3, radius: number, attacker: Player?, threatType: string?)
			NpcBrain.AlertNearby(origin, radius, threatType or "Assault", attacker)
		end,
	},
	StuntClipboard = StuntClipboard,
})

-- 10. Server Slow-Mo toggle handler (rate-limited; Director Powers bypasses cooldown)
Remotes.get(Remotes.Names.ToggleSlowMo).OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	local isDirector = hasDirectorPowersFn ~= nil and hasDirectorPowersFn(player)
	local cd = if isDirector then 0.1 else GameConfig.SlowMo.CooldownSec
	if now - lastSlowMoToggle < cd then return end
	lastSlowMoToggle = now
	slowMoActive = not slowMoActive
	workspace:SetAttribute("SlowMoActive", slowMoActive)
	local baseG = if getSandboxBaseGravityFn then getSandboxBaseGravityFn() else BASE_GRAVITY
	workspace.Gravity = if slowMoActive then baseG * GameConfig.SlowMo.GravityScale else baseG
	local scale = if slowMoActive then GameConfig.SlowMo.TimeScale else 1.0
	Remotes.get(Remotes.Names.SlowMoChanged):FireAllClients(slowMoActive, scale)
	StuntClipboard.SetWorldSnapshotInfo({ SlowMoActive = slowMoActive })
end)

-- 11. Populate starter street + lab talking dummies
DummySpawner.SpawnInitialPopulation()
syncDummyCount()

-- 12. Slice 2, 3 & 4 Systems (Vehicles, Toys, DataStore, Contraptions, Alchemy, Prosthetics)
local Slice2Wiring = require(script:WaitForChild("Slice2Wiring", 10))
local slice2 = Slice2Wiring.Init(script, {
	RagdollRig = RagdollRig, LimbDamage = LimbDamage, DummySpawner = DummySpawner,
	NpcBrain = NpcBrain, ProvocationService = ProvocationService, StuntClipboard = StuntClipboard,
	WorldResetService = WorldResetService, ForwardStunt = forwardStunt,
})
local slice3 = require(script:WaitForChild("Slice3Wiring", 10)).Init(script, {
	RagdollRig = RagdollRig, LimbDamage = LimbDamage, NpcBrain = NpcBrain,
	WorldResetService = WorldResetService, ProfileService = slice2.ProfileService, ForwardStunt = forwardStunt,
})
require(script:WaitForChild("Slice4Wiring", 10)).Init(script, {
	DummySpawner = DummySpawner, RagdollRig = RagdollRig, LimbDamage = LimbDamage, NpcBrain = NpcBrain,
	ProvocationService = ProvocationService, ProfileService = slice2.ProfileService,
	StuntClipboard = StuntClipboard, WorldResetService = WorldResetService, ForwardStunt = forwardStunt,
})
local slice5 = require(script:WaitForChild("Slice5Wiring", 10)).Init(script, {
	DummySpawner = DummySpawner, RagdollRig = RagdollRig, LimbDamage = LimbDamage, NpcBrain = NpcBrain,
	ProvocationService = ProvocationService, ProfileService = slice2.ProfileService,
	StuntClipboard = StuntClipboard, WorldResetService = WorldResetService, ForwardStunt = forwardStunt,
})
onSlice5ChaosEvent = slice5.OnGlobalChaosEvent
local slice6 = require(script:WaitForChild("Slice6Wiring", 10)).Init(script, {
	ProfileService = slice2.ProfileService,
	ProgressionAndCrates = slice2.ProgressionAndCrates,
	StuntClipboard = StuntClipboard,
	ContraptionService = slice3.ContraptionService,
	PresetService = slice3.PresetService,
	ChaosBreachService = slice5.ChaosBreachService,
	PartyCoopService = slice5.PartyCoopService,
	DummySpawner = DummySpawner,
	NpcBrain = NpcBrain,
	LimbDamage = LimbDamage,
	RagdollRig = RagdollRig,
	WantedService = slice2.WantedEscalationService,
})
hasDirectorPowersFn = slice6.PassManager.HasDirectorPowers
onPassBStuntEvent = slice6.OnPassBStuntEvent
getSandboxBaseGravityFn = slice6.SandboxRulesService.GetBaseGravity

-- 13. Wave 3 & Phase 2 Systems: GTA Mission Chain & Unlocks, Enterable Robberies & Rival Gangs
local MissionsFolder = script:WaitForChild("Missions", 10)
local MissionAndUnlocksService = require((MissionsFolder :: Instance):WaitForChild("MissionAndUnlocksService", 10))
local StuntRampsAndTrees = require(WorldFolder:WaitForChild("StuntRampsAndTrees", 10))
local StuntChain = require(CombatFolder:WaitForChild("StuntChain", 10))
local StuntRematchService = require(CombatFolder:WaitForChild("StuntRematchService", 10))
local FighterMovesService = require(CombatFolder:WaitForChild("FighterMovesService", 10))
local CityLife = require(AIFolder:WaitForChild("CityLife", 10))
FighterMovesService.Init({
	ProfileService = slice2.ProfileService,
	StuntClipboard = StuntClipboard,
	RagdollRig = RagdollRig,
	LimbDamage = LimbDamage,
	NpcBrain = NpcBrain,
})
NpcBrain.SetOnPlayerParry(function(player: Player, _attacker: Model)
	FighterMovesService.AwardXp(player, 18, "Parry")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "⚡ PERFECT PARRY! +18 Fighter XP", "Reward")
end)
StuntRematchService.Init({
	GetPartyMemberUserIds = slice5.PartyCoopService.GetPartyMemberUserIds,
	Celebrate = CityLife.celebrate,
})
StuntChain.setOnFinish(function(player: Player, headline: string, steps: number, pos: Vector3?, retryCF: CFrame?)
	StuntRematchService.OnStuntCompleted(player, {
		Title = headline,
		Kind = "Chain",
		Steps = steps,
		Pos = pos,
		RetryCF = retryCF,
	})
end)
MissionAndUnlocksService.Init({
	ProfileService = slice2.ProfileService,
	ProgressionAndCrates = slice2.ProgressionAndCrates,
	WantedEscalationService = slice2.WantedEscalationService,
	VehicleFactory = slice2.VehicleFactory,
	StuntClipboard = StuntClipboard,
})
slice2.SetOnWantedHook(MissionAndUnlocksService.OnWantedChanged)
StuntRampsAndTrees.SetOnStuntJump(function(driver: Player, _label: string)
	MissionAndUnlocksService.NotifyEvent(driver, "StuntRamp", 1)
end)
onPhase2MissionEvent = function(player: Player?, mapped: string)
	if mapped == "DummyKO" then
		MissionAndUnlocksService.NotifyEvent(player, "TargetKO", 1)
	end
end

local StoreRobberyService = require(WorldFolder:WaitForChild("StoreRobberyService", 10))
StoreRobberyService.Init({
	ProgressionAndCrates = slice2.ProgressionAndCrates,
	ProfileService = slice2.ProfileService,
	WantedEscalationService = slice2.WantedEscalationService,
	SpeechEvent = ProvocationService.EmitBark,
	OnRobberyComplete = function(player: Player, _storeName: string, _payout: number)
		slice6.StarterOnboardingService.NotifyEvent(player, "RobRegister")
		MissionAndUnlocksService.NotifyEvent(player, "RobStore", 1)
	end,
})

local GangPatrolService = require(AIFolder:WaitForChild("GangPatrolService", 10))
GangPatrolService.Init({
	DummySpawner = DummySpawner,
	NpcBrain = NpcBrain,
	ProvocationService = ProvocationService,
	VehicleFactory = slice2.VehicleFactory,
	SandboxRulesService = slice6.SandboxRulesService,
	RagdollRig = RagdollRig,
	LimbDamage = LimbDamage,
})

require(WorldFolder.WorldLightingBuilder).TrimShadows()

require(script.Vehicles.VehicleRecovery).init()

require(script.AI.StreetWelcome).init()
require(script.World.VenueActivitiesService).init()
require(script.Vault.ContainmentVault).Init(DummySpawner, slice2.ProfileService)
require(script.LiveOps.LiveOpsService).Init()
require(script.LiveOps.CreatorAdminService).Init({
	ChaosBreachService = slice5.ChaosBreachService,
	SandboxRulesService = slice6.SandboxRulesService,
	WorldResetService = WorldResetService,
	ProfileService = slice2.ProfileService,
	ProgressionAndCrates = slice2.ProgressionAndCrates,
	StuntClipboard = StuntClipboard,
	FighterMovesService = FighterMovesService,
	WantedEscalationService = slice2.WantedEscalationService,
	VehicleFactory = slice2.VehicleFactory,
	DummySpawner = DummySpawner,
	RagdollRig = RagdollRig,
	LimbDamage = LimbDamage,
})
require(script.Combat.SessionGifts).init(slice2.VehicleFactory)

-- 14. Retention Pillars Wiring (Phases A–E: Public Street HQ, 10h Flex, 2P Co-Op Gates, Collection Book, Tomorrow Board)
local retention = require(script:WaitForChild("RetentionWiring", 10)).Init(script, {
	ProfileService = slice2.ProfileService,
	ProgressionAndCrates = slice2.ProgressionAndCrates,
	StuntClipboard = StuntClipboard,
	AnalyticsTracker = slice6.AnalyticsTracker,
	PassManager = slice6.PassManager,
})
onRetentionStuntEvent = retention.OnRetentionEvent
