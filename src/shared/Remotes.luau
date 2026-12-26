--!strict
-- Single source of truth for all RemoteEvents (Slices 1–4 Contract).
-- Server calls Remotes.initServer(); Client calls Remotes.get(name).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "RagdollRemotes"

local Remotes = {}

Remotes.Names = table.freeze({
	-- Slice 1: Client -> Server
	RequestGrab = "RequestGrab",
	UpdateGrabTarget = "UpdateGrabTarget",
	ReleaseGrab = "ReleaseGrab",
	RequestMelee = "RequestMelee",
	RequestTaunt = "RequestTaunt",
	ToggleSlowMo = "ToggleSlowMo",
	TriggerLabHazard = "TriggerLabHazard",
	TriggerBayDoor = "TriggerBayDoor",
	RequestWorldReset = "RequestWorldReset",
	RequestSpawnDummy = "RequestSpawnDummy",

	-- Slice 2: Client -> Server
	RequestEquipToy = "RequestEquipToy",
	RequestBuyToy = "RequestBuyToy",
	RequestCityLive = "RequestCityLive",
	RequestUseToy = "RequestUseToy",
	RequestSpawnVehicle = "RequestSpawnVehicle",
	RequestVehicleFlip = "RequestVehicleFlip",
	ArsenalOpened = "ArsenalOpened",
	RequestClaimCrate = "RequestClaimCrate",

	-- Slice 3: Client -> Server
	RequestPlaceTrap = "RequestPlaceTrap",
	RequestRemoveTrap = "RequestRemoveTrap",
	RequestSavePreset = "RequestSavePreset",
	RequestLoadPreset = "RequestLoadPreset",

	-- Slice 4: Client -> Server
	RequestMixSerum = "RequestMixSerum",               -- (ingredients: { SerumId }, targetMode: "NearestLab" | "SpawnLab" | "SpawnStreet")
	RequestBodyScan = "RequestBodyScan",               -- (dummyModel: Model?)
	RequestInstallProsthetic = "RequestInstallProsthetic", -- (prostheticId: ProstheticId, dummyModel: Model?)

	-- Slice 5: Client -> Server
	RequestResetDistrict = "RequestResetDistrict",                 -- (districtId: DistrictId)
	RequestTeleportDistrict = "RequestTeleportDistrict",           -- (districtId: DistrictId | "MainStreet")
	RequestTriggerDistrictAction = "RequestTriggerDistrictAction", -- (districtId: DistrictId, action: string?)
	RequestTriggerBreach = "RequestTriggerBreach",                 -- (breachId: BreachId?)
	RequestClaimBlueprintCrate = "RequestClaimBlueprintCrate",     -- ()
	RequestCoopAction = "RequestCoopAction",                       -- (action: string, payload: { [string]: any }?)

	-- Slice 6: Client -> Server (Ethical Monetization & Daily Rewards)
	RequestMonetizationSync = "RequestMonetizationSync",           -- ()
	RequestPromptPass = "RequestPromptPass",                       -- (passKey: string)
	RequestPromptProduct = "RequestPromptProduct",                 -- (productKey: string)
	ClaimSessionGift = "ClaimSessionGift",
	RequestClaimDaily = "RequestClaimDaily",                       -- ()

	-- Pass B: Sandbox Rules, Doctor Actions, Multiplayer Lobby & 7-Step Onboarding (Client -> Server)
	RequestSandboxRule = "RequestSandboxRule",                     -- (ruleKey: string, value: any)
	RequestDoctorAction = "RequestDoctorAction",                   -- (action: "Heal" | "Revive", dummyModel: Model)
	RequestLobbyAction = "RequestLobbyAction",                     -- (action: string, payload: { [string]: any }?)
	RequestOnboardingAction = "RequestOnboardingAction",           -- (action: string, payload: any?)

	-- Studio-Quality Spec: Hold-R Lanyard & Enterable Store Robberies (Client -> Server)
	RequestLanyardAction = "RequestLanyardAction",                 -- (action: "Attach"|"Update"|"Throw"|"Tie"|"Release", targetPart: BasePart?, worldPos: Vector3?, dir: Vector3?)
	RequestRobberyAction = "RequestRobberyAction",                 -- (storeId: string, action: "Start"|"Cancel"|"Complete")

	-- Phase 2: GTA Missions, Personal Garage & Permanent Perks (Client -> Server)
	RequestMissionAction = "RequestMissionAction",                 -- (action: "Sync"|"SpawnVehicle"|"ClearStars"|"TeleportSafehouse", arg: string?)

	-- Retention Pillars (Client -> Server)
	RequestHqAction = "RequestHqAction",                           -- (action: string, payload: { [string]: any }?)
	RequestVehicleStyle = "RequestVehicleStyle",                   -- (style: VehicleStyleData)
	RequestCollectionSync = "RequestCollectionSync",               -- ()
	RequestTomorrowAction = "RequestTomorrowAction",               -- (action: "Sync"|"StartIncubator"|"ClaimIncubator")
	RequestCoopGateSync = "RequestCoopGateSync",                   -- ()

	-- Slice 1: Server -> Client
	NpcVoiceEvent = "NpcVoiceEvent",
	VfxImpactEvent = "VfxImpactEvent",
	HudStateSync = "HudStateSync",
	SlowMoChanged = "SlowMoChanged",
	ToastEvent = "ToastEvent",

	-- Slice 2: Server -> Client
	WantedSyncEvent = "WantedSyncEvent",
	MinimapSyncEvent = "MinimapSyncEvent",
	ToyFxEvent = "ToyFxEvent",

	-- Slice 3: Server -> Client
	TrapStateSync = "TrapStateSync",

	-- Slice 4: Server -> Client
	AlchemyCodexSync = "AlchemyCodexSync", -- (discoveredIds: { string }, totalCount: number, recentId: string?, milestones: { number })
	BodyScanSync = "BodyScanSync",         -- (scan: BodyScanResult)

	-- Slice 5: Server -> Client
	BreachStateSync = "BreachStateSync",   -- (snapshot: BreachStateSnapshot)
	BreachFxEvent = "BreachFxEvent",       -- (eventKind: string, payload: { [string]: any })
	CoopStateSync = "CoopStateSync",       -- (snapshot: CoopStateSnapshot)

	-- Slice 6: Server -> Client
	MonetizationStateSync = "MonetizationStateSync", -- (snapshot: MonetizationSnapshot)
	DailyRewardSync = "DailyRewardSync",             -- (snapshot: DailyRewardSnapshot)

	-- Pass B: Server -> Client
	SandboxStateSync = "SandboxStateSync",           -- (snapshot: SandboxSettingsSnapshot)
	LobbyStateSync = "LobbyStateSync",               -- (snapshot: LobbyStateSnapshot)
	OnboardingStateSync = "OnboardingStateSync",     -- (snapshot: OnboardingSnapshot)

	-- Studio-Quality Spec: Server -> Client
	LanyardStateEvent = "LanyardStateEvent",         -- (payload: { [string]: any })
	RobberyEvent = "RobberyEvent",                   -- (payload: { [string]: any })
	CashBurstEvent = "CashBurstEvent",               -- (worldPos: Vector3, amount: number, label: string?)

	-- Phase 2: Server -> Client
	MissionStateSync = "MissionStateSync",           -- (snapshot: MissionSnapshot)

	-- Retention Pillars (Server -> Client)
	HqStateSync = "HqStateSync",                     -- (snapshot: HqSnapshot)
	CollectionBookSync = "CollectionBookSync",       -- (snapshot: CollectionBookSnapshot)
	TomorrowBoardSync = "TomorrowBoardSync",         -- (snapshot: TomorrowBoardSnapshot)
	CrateRevealEvent = "CrateRevealEvent",           -- (payload: CrateRevealPayload)
	CoopGateStateEvent = "CoopGateStateEvent",       -- (status: CoopGateStatus)
	RankUpEvent = "RankUpEvent",                     -- (newRank: number, title: string, unlockText: string)
})

local cachedFolder: Folder? = nil

function Remotes.initServer(): Folder
	assert(RunService:IsServer(), "Remotes.initServer() must run on the server")
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	local folder: Folder
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end

	for _, remoteName in Remotes.Names :: { [string]: string } do
		if not folder:FindFirstChild(remoteName) then
			local re = Instance.new("RemoteEvent")
			re.Name = remoteName
			re.Parent = folder
		end
	end

	cachedFolder = folder
	return folder
end

function Remotes.get(remoteName: string): RemoteEvent
	if not cachedFolder then
		local found = ReplicatedStorage:WaitForChild(FOLDER_NAME, 10)
		assert(found and found:IsA("Folder"), "[Remotes] Timed out waiting for " .. FOLDER_NAME)
		cachedFolder = found
	end

	local folder = cachedFolder :: Folder
	local remote = folder:WaitForChild(remoteName, 10)
	assert(remote and remote:IsA("RemoteEvent"), "[Remotes] Missing RemoteEvent: " .. remoteName)
	return remote
end

return Remotes
