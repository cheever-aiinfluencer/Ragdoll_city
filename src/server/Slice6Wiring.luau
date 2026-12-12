--!strict
-- Coordinator Slice 6 Wiring (Ethical Monetization, 7-Day Daily Rewards & Analytics).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[Slice6Wiring] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))

local Slice6Wiring = {}

export type Slice6Handles = {
	ProfileService: any,
	ProgressionAndCrates: any,
	StuntClipboard: any,
	ContraptionService: any,
	PresetService: any,
	ChaosBreachService: any,
	PartyCoopService: any?,
	DummySpawner: any?,
	NpcBrain: any?,
	LimbDamage: any?,
	RagdollRig: any?,
	WantedService: any?,
}

function Slice6Wiring.Init(serverRoot: Instance, deps: Slice6Handles)
	local MonetizationFolder = serverRoot:WaitForChild("Monetization", 10)
	local AnalyticsFolder = serverRoot:WaitForChild("Analytics", 10)
	local WorldFolder = serverRoot:WaitForChild("World", 10)
	local DataFolder = serverRoot:WaitForChild("Data", 10)
	assert(MonetizationFolder and AnalyticsFolder and WorldFolder and DataFolder, "[Slice6Wiring] Missing server folders")

	local PassManager = require(MonetizationFolder:WaitForChild("PassManager", 10))
	local DevProductService = require(MonetizationFolder:WaitForChild("DevProductService", 10))
	local DailyRewardService = require(MonetizationFolder:WaitForChild("DailyRewardService", 10))
	local AnalyticsTracker = require(AnalyticsFolder:WaitForChild("AnalyticsTracker", 10))
	local SandboxRulesService = require(WorldFolder:WaitForChild("SandboxRulesService", 10))
	local MultiplayerLobbyService = require(DataFolder:WaitForChild("MultiplayerLobbyService", 10))
	local StarterOnboardingService = require(DataFolder:WaitForChild("StarterOnboardingService", 10))

	-- Helper: awards cash to both session StuntClipboard and persisted ProfileService
	local function awardCash(player: Player, amount: number, reason: string?, skipMultiplier: boolean?)
		if not player or not player.Parent or amount <= 0 then return end
		local mult = if not skipMultiplier then PassManager.GetCashMultiplier(player) else 1
		local finalAmount = math.floor(amount * mult)
		if finalAmount <= 0 then return end
		if deps.StuntClipboard and type(deps.StuntClipboard.AwardCash) == "function" then
			deps.StuntClipboard.AwardCash(player, finalAmount, reason, true)
		end
		if deps.ProfileService and type(deps.ProfileService.AddCash) == "function" then
			deps.ProfileService.AddCash(player, finalAmount)
		end
	end

	local function unlockAllToys(player: Player)
		if not deps.ProfileService or type(deps.ProfileService.UnlockToy) ~= "function" then return end
		for _, toyId in GameConfig.Toys.Order do
			deps.ProfileService.UnlockToy(player, toyId)
		end
		if deps.StuntClipboard and type(deps.StuntClipboard.SyncPlayer) == "function" then
			deps.StuntClipboard.SyncPlayer(player)
		end
	end

	-- 1. Analytics tracker
	AnalyticsTracker.Init()

	-- 2. Game Pass manager (cached ownership + PromptGamePassPurchaseFinished)
	PassManager.Init({
		UnlockAllToys = unlockAllToys,
		OnPassGranted = function(player: Player, passKey: string)
			if passKey == "ExtraBudget" and deps.PresetService and type(deps.PresetService.SyncPlayer) == "function" then
				deps.PresetService.SyncPlayer(player)
			end
			if deps.StuntClipboard and type(deps.StuntClipboard.SyncPlayer) == "function" then
				deps.StuntClipboard.SyncPlayer(player)
			end
		end,
		OnPurchaseAnalytics = function(player: Player, priceRobux: number, itemKey: string)
			AnalyticsTracker.RecordFirstPurchase(player, priceRobux, itemKey)
		end,
	})

	-- 3. Wire Game Pass multipliers, contraption budget, instant breach & analytics hooks
	if deps.StuntClipboard then
		if type(deps.StuntClipboard.SetCashMultiplierProvider) == "function" then
			deps.StuntClipboard.SetCashMultiplierProvider(function(player: Player): number
				return PassManager.GetCashMultiplier(player)
			end)
		end
		if type(deps.StuntClipboard.SetOnStuntCompleted) == "function" then
			deps.StuntClipboard.SetOnStuntCompleted(function(player: Player, stuntId: string)
				AnalyticsTracker.RecordFirstStunt(player, stuntId)
			end)
		end
	end

	if deps.ContraptionService and type(deps.ContraptionService.SetMaxTrapsProvider) == "function" then
		deps.ContraptionService.SetMaxTrapsProvider(function(player: Player): number
			return PassManager.GetContraptionBudget(player)
		end)
	end

	if deps.ChaosBreachService and type(deps.ChaosBreachService.SetHooks) == "function" then
		deps.ChaosBreachService.SetHooks({
			HasInstantBreach = function(player: Player): boolean
				return PassManager.HasDirectorPowers(player)
			end,
			OnBreachStarted = function(player: Player?, breachId: Types.BreachId)
				if player then
					AnalyticsTracker.RecordFirstBreach(player, breachId)
				else
					for _, p in Players:GetPlayers() do
						AnalyticsTracker.RecordFirstBreach(p, breachId)
					end
				end
			end,
		})
	end

	-- 4. Developer Products (idempotent ProcessReceipt + server-wide Breach trigger + Starter Pack)
	DevProductService.Init({
		AwardCash = awardCash,
		UnlockToy = function(player: Player, toyId: string)
			if deps.ProfileService and type(deps.ProfileService.UnlockToy) == "function" then
				deps.ProfileService.UnlockToy(player, toyId)
			end
			if deps.StuntClipboard and type(deps.StuntClipboard.SyncPlayer) == "function" then
				deps.StuntClipboard.SyncPlayer(player)
			end
		end,
		SaveProfile = function(player: Player)
			if deps.ProfileService and type(deps.ProfileService.SaveProfile) == "function" then
				deps.ProfileService.SaveProfile(player)
			end
		end,
		IsBreachActive = function(): boolean
			if deps.ChaosBreachService and type(deps.ChaosBreachService.GetSnapshot) == "function" then
				local snap = deps.ChaosBreachService.GetSnapshot(nil)
				return snap.ActiveBreach ~= nil
			end
			return false
		end,
		TriggerServerBreach = function(player: Player): boolean
			if deps.ChaosBreachService and type(deps.ChaosBreachService.TriggerBreach) == "function" then
				return deps.ChaosBreachService.TriggerBreach(nil, player) == true
			end
			return false
		end,
		OnPurchaseAnalytics = function(player: Player, priceRobux: number, itemKey: string)
			AnalyticsTracker.RecordFirstPurchase(player, priceRobux, itemKey)
		end,
	})

	-- 5. 7-Day Daily Rewards (stored additively in RagdollCity_Profiles_v1)
	DailyRewardService.Init({
		ProfileService = deps.ProfileService,
		AwardCash = function(player: Player, amount: number, reason: string?)
			awardCash(player, amount, reason, true)
		end,
		OnDay7Bonus = function(_player: Player)
			if deps.ProgressionAndCrates and type(deps.ProgressionAndCrates.SpawnSupplyCrate) == "function" then
				deps.ProgressionAndCrates.SpawnSupplyCrate()
			end
		end,
	})

	-- 5b. Pass B: Sandbox Rules, Multiplayer Lobby (6-char code + PvP Safe Shield) & 7-Step Onboarding
	SandboxRulesService.Init({
		DummySpawner = deps.DummySpawner,
		NpcBrain = deps.NpcBrain,
		LimbDamage = deps.LimbDamage,
		RagdollRig = deps.RagdollRig,
		WantedService = deps.WantedService,
	})
	MultiplayerLobbyService.Init({ PartyCoopService = deps.PartyCoopService })
	StarterOnboardingService.Init({
		StuntClipboard = deps.StuntClipboard,
		ProfileService = deps.ProfileService,
		AwardCash = function(player: Player, amount: number, reason: string?)
			awardCash(player, amount, reason, false)
		end,
	})
	if deps.ProfileService and type(deps.ProfileService.UnlockToy) == "function" then
		local origUnlock = deps.ProfileService.UnlockToy
		deps.ProfileService.UnlockToy = function(player: Player, toyId: string)
			local res = origUnlock(player, toyId)
			StarterOnboardingService.NotifyEvent(player, "UnlockWeapon")
			return res
		end
	end
	Remotes.get(Remotes.Names.RequestSpawnVehicle).OnServerEvent:Connect(function(player: Player)
		StarterOnboardingService.NotifyEvent(player, "CallCar")
	end)

	local function onPassBStuntEvent(player: Player?, eventName: string)
		if not player then return end
		if eventName == "LabHazardHit" then
			StarterOnboardingService.NotifyEvent(player, "TriggerHazard")
		elseif eventName == "SerumMutated" then
			StarterOnboardingService.NotifyEvent(player, "MixSyringe")
		elseif eventName == "BayDoorOpen" then
			StarterOnboardingService.NotifyEvent(player, "ReleaseBayDoor")
		end
	end

	-- 6. Player lifecycle (ensure profile is loaded before Pass & Daily sync)
	local function onPlayerJoin(player: Player)
		if deps.ProfileService and type(deps.ProfileService.LoadProfile) == "function" then
			deps.ProfileService.LoadProfile(player)
		end
		PassManager.OnPlayerAdded(player)
		DailyRewardService.OnPlayerAdded(player)
		AnalyticsTracker.OnPlayerAdded(player)
		MultiplayerLobbyService.OnPlayerAdded(player)
		StarterOnboardingService.OnPlayerAdded(player)
	end

	Players.PlayerAdded:Connect(onPlayerJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerJoin, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		PassManager.OnPlayerRemoving(player)
		DevProductService.OnPlayerRemoving(player)
		DailyRewardService.OnPlayerRemoving(player)
		AnalyticsTracker.OnPlayerRemoving(player)
		MultiplayerLobbyService.OnPlayerRemoving(player)
		StarterOnboardingService.OnPlayerRemoving(player)
	end)

	return {
		PassManager = PassManager,
		DevProductService = DevProductService,
		DailyRewardService = DailyRewardService,
		AnalyticsTracker = AnalyticsTracker,
		SandboxRulesService = SandboxRulesService,
		MultiplayerLobbyService = MultiplayerLobbyService,
		StarterOnboardingService = StarterOnboardingService,
		OnPassBStuntEvent = onPassBStuntEvent,
	}
end

return Slice6Wiring
