--!strict
-- Coordinator Retention Wiring (Phases A–E: Public Street HQ, 10h Flex, 2P Co-Op Gates, Collection Book & Tomorrow Board).

local RetentionWiring = {}

export type RetentionHandles = {
	ProfileService: any,
	ProgressionAndCrates: any,
	StuntClipboard: any,
	AnalyticsTracker: any,
	PassManager: any?,
}

local XP_EVENTS: { [string]: number } = {
	MeleePunch = 6,
	MeleeShove = 5,
	PropSmash = 6,
	Fracture = 10,
	DummyKO = 14,
	LabHazardHit = 12,
	BayDoorOpen = 15,
	SerumMutated = 18,
	BlueprintCrateClaimed = 25,
	VehicleRamp = 10,
}

function RetentionWiring.Init(serverRoot: Instance, deps: RetentionHandles)
	local HqFolder = serverRoot:WaitForChild("HQ", 10)
	local CoopFolder = serverRoot:WaitForChild("Coop", 10)
	local DataFolder = serverRoot:WaitForChild("Data", 10)
	local WorldFolder = serverRoot:WaitForChild("World", 10)
	assert(HqFolder and CoopFolder and DataFolder and WorldFolder, "[RetentionWiring] Missing server folders")

	local PlayerHqService = require(HqFolder:WaitForChild("PlayerHqService", 10) :: ModuleScript)
	local PlayerFlexService = require(HqFolder:WaitForChild("PlayerFlexService", 10) :: ModuleScript)
	local CoopGatesService = require(CoopFolder:WaitForChild("CoopGatesService", 10) :: ModuleScript)
	local CollectionBookService = require(DataFolder:WaitForChild("CollectionBookService", 10) :: ModuleScript)
	local TomorrowScheduleService = require(WorldFolder:WaitForChild("TomorrowScheduleService", 10) :: ModuleScript)

	PlayerFlexService.Init(deps.ProfileService)
	CollectionBookService.Init(deps.ProfileService)

	PlayerHqService.Init({
		ProfileService = deps.ProfileService,
		StuntClipboard = deps.StuntClipboard,
		AnalyticsTracker = deps.AnalyticsTracker,
		OnProfileUpdated = function(player: Player)
			CollectionBookService.SyncPlayer(player)
			deps.StuntClipboard.SyncPlayer(player)
		end,
	})

	CoopGatesService.Init({
		ProfileService = deps.ProfileService,
		ProgressionAndCrates = deps.ProgressionAndCrates,
		PlayerFlexService = PlayerFlexService,
		AnalyticsTracker = deps.AnalyticsTracker,
	})

	TomorrowScheduleService.Init({
		ProfileService = deps.ProfileService,
		ProgressionAndCrates = deps.ProgressionAndCrates,
		PlayerFlexService = PlayerFlexService,
		AnalyticsTracker = deps.AnalyticsTracker,
	})

	-- Combine Game Pass cash multiplier with Friend Crew Bonus (+15%..+45%)
	if deps.StuntClipboard and type(deps.StuntClipboard.SetCashMultiplierProvider) == "function" then
		deps.StuntClipboard.SetCashMultiplierProvider(function(player: Player): number
			local passMult = if deps.PassManager then deps.PassManager.GetCashMultiplier(player) else 1
			local crewMult = CoopGatesService.GetFriendCashMultiplier(player)
			return passMult * crewMult
		end)
	end

	-- Extend HudStateSync with Street Rank, 1-Week Prestige Goal & Friend Crew telemetry
	if deps.StuntClipboard and type(deps.StuntClipboard.SetSnapshotExtender) == "function" then
		deps.StuntClipboard.SetSnapshotExtender(function(player: Player, snap: any)
			local rank, title, xp, nextXp = deps.ProfileService.GetStreetRankInfo(player)
			snap.StreetRank = rank
			snap.StreetRankTitle = title
			snap.StreetRankXp = xp
			snap.StreetRankNextXp = nextXp
			snap.FriendCrewCount = CoopGatesService.GetFriendCount(player)
			snap.FriendCrewMult = CoopGatesService.GetFriendCashMultiplier(player)
			if rank < 8 then
				snap.PrestigeGoalTitle = "👑 KINGPIN: Rank 8 Crown"
				snap.PrestigeGoalProgress = rank
				snap.PrestigeGoalMax = 8
			else
				local book = CollectionBookService.BuildSnapshot(player)
				snap.PrestigeGoalTitle = "📖 BOOK: Full City Collection"
				snap.PrestigeGoalProgress = book.TotalUnlocked
				snap.PrestigeGoalMax = book.TotalEntries
			end
		end)
	end

	local function onRetentionEvent(player: Player?, eventName: string)
		if not player or not player.Parent then return end
		local gain = XP_EVENTS[eventName]
		if gain and gain > 0 then
			PlayerFlexService.AwardStreetXp(player, gain, function(p: Player, _newRank: number)
				PlayerHqService.RefreshPlayerPlot(p)
				CollectionBookService.SyncPlayer(p)
				deps.StuntClipboard.SyncPlayer(p)
			end)
		end
	end

	-- Catch melee & stunt events recorded directly through StuntClipboard too
	if deps.StuntClipboard and type(deps.StuntClipboard.RecordEvent) == "function" then
		local prevRecord = deps.StuntClipboard.RecordEvent
		deps.StuntClipboard.RecordEvent = function(player: Player?, eventName: string, data: { [string]: any }?)
			prevRecord(player, eventName, data)
			onRetentionEvent(player, eventName)
		end
	end

	return {
		PlayerHqService = PlayerHqService,
		PlayerFlexService = PlayerFlexService,
		CoopGatesService = CoopGatesService,
		CollectionBookService = CollectionBookService,
		TomorrowScheduleService = TomorrowScheduleService,
		OnRetentionEvent = function(_player: Player?, _eventName: string) end,
	}
end

return RetentionWiring
