--!strict
-- 7-Day Daily Rewards ladder with 1 forgiven missed day, stored additively in RagdollCity_Profiles_v1 (Slice 6).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[DailyRewardService] Missing ReplicatedStorage.Shared")

local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))

export type DailyProfilePort = {
	GetDailyRewards: (Player) -> Types.DailyRewardData,
	SetDailyRewards: (Player, Types.DailyRewardData) -> (),
	SaveProfile: (Player) -> boolean,
}

export type DailyRewardDeps = {
	ProfileService: DailyProfilePort,
	AwardCash: (Player, number, string?, boolean?) -> (),
	OnDay7Bonus: ((Player) -> ())?,
}

type DailyEvaluation = {
	CurrentStreak: number, NextDay: number, CanClaim: boolean, SecondsUntilNextClaim: number,
	GraceAvailable: boolean, WillUseGrace: boolean, WillReset: boolean,
}

local DailyRewardService = {}

local DAILY_CFG = MonetizationConfig.Daily
local LADDER: { MonetizationConfig.DailyRewardTier } = DAILY_CFG.Ladder :: any
local LADDER_DAYS = #LADDER
local CLAIM_COOLDOWN_SEC: number = DAILY_CFG.ClaimCooldownSec
local NORMAL_WINDOW_SEC: number = DAILY_CFG.NormalWindowSec
local GRACE_WINDOW_SEC: number = DAILY_CFG.MaxStreakWindowWithGraceSec
local CLAIM_RATE_LIMIT_SEC, SYNC_RATE_LIMIT_SEC = 1.0, 0.5

local initialized = false
local deps: DailyRewardDeps? = nil
local claimCooldowns: { [Player]: number } = {}
local syncCooldowns: { [Player]: number } = {}
local lastClaimUsedGrace: { [Player]: boolean } = {}

local function sendToast(player: Player, message: string, accent: "Info" | "Reward" | "Alert")
	if player.Parent then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, message, accent) end
end

local function makeEval(streak: number, nextDay: number, canClaim: boolean, waitSec: number, graceAvail: boolean, useGrace: boolean, willReset: boolean): DailyEvaluation
	return {
		CurrentStreak = streak, NextDay = nextDay, CanClaim = canClaim, SecondsUntilNextClaim = waitSec,
		GraceAvailable = graceAvail, WillUseGrace = useGrace, WillReset = willReset,
	}
end

local function evaluateDaily(data: Types.DailyRewardData, now: number): DailyEvaluation
	if data.LastClaimEpoch <= 0 or data.Streak <= 0 then
		return makeEval(0, 1, true, 0, true, false, false)
	end

	local elapsed = math.max(0, now - data.LastClaimEpoch)
	local nextInCycle = (data.Streak % LADDER_DAYS) + 1
	local graceAvail = not data.GraceUsed

	if elapsed < CLAIM_COOLDOWN_SEC then
		return makeEval(data.Streak, nextInCycle, false, math.max(1, CLAIM_COOLDOWN_SEC - elapsed), graceAvail, false, false)
	elseif elapsed <= NORMAL_WINDOW_SEC then
		return makeEval(data.Streak, nextInCycle, true, 0, graceAvail, false, false)
	elseif elapsed <= GRACE_WINDOW_SEC and graceAvail then
		return makeEval(data.Streak, nextInCycle, true, 0, true, true, false)
	end
	return makeEval(0, 1, true, 0, true, false, true)
end

function DailyRewardService.GetSnapshot(player: Player): Types.DailyRewardSnapshot
	local data: Types.DailyRewardData = if deps
		then deps.ProfileService.GetDailyRewards(player)
		else { Streak = 0, LastClaimEpoch = 0, GraceUsed = false, TotalClaims = 0, LifetimeStreak = 0, BestStreak = 0, ShieldsAvailable = 1, RecoveryQuestActive = false }
	local eval = evaluateDaily(data, os.time())
	return {
		CurrentStreak = eval.CurrentStreak,
		NextDay = eval.NextDay,
		CanClaim = eval.CanClaim,
		SecondsUntilNextClaim = eval.SecondsUntilNextClaim,
		GraceAvailable = eval.GraceAvailable or ((data.ShieldsAvailable or 0) > 0),
		LastClaimUsedGrace = lastClaimUsedGrace[player] == true,
		TotalClaims = data.TotalClaims,
		LifetimeStreak = data.LifetimeStreak or eval.CurrentStreak,
		BestStreak = data.BestStreak or (data.LifetimeStreak or eval.CurrentStreak),
		ShieldsAvailable = data.ShieldsAvailable or (if data.GraceUsed then 0 else 1),
		RecoveryQuestActive = data.RecoveryQuestActive == true,
	}
end

function DailyRewardService.SyncPlayer(player: Player)
	if not player.Parent then return end
	Remotes.get(Remotes.Names.DailyRewardSync):FireClient(player, DailyRewardService.GetSnapshot(player))
end

local function handleClaim(player: Player)
	local d = deps
	if not d or not player.Parent then return end

	local nowClock = os.clock()
	if nowClock - (claimCooldowns[player] or 0) < CLAIM_RATE_LIMIT_SEC then return end
	claimCooldowns[player] = nowClock

	local nowEpoch = os.time()
	local data = d.ProfileService.GetDailyRewards(player)
	local eval = evaluateDaily(data, nowEpoch)
	if not eval.CanClaim then DailyRewardService.SyncPlayer(player); return end

	local day = math.clamp(eval.NextDay, 1, LADDER_DAYS)
	local shields = data.ShieldsAvailable or (if data.GraceUsed then 0 else 1)
	local usedShield = eval.WillUseGrace
	if eval.WillReset and shields > 0 then
		-- Earned Streak Shield automatically saves the player's uncapped lifetime streak!
		shields -= 1
		usedShield = true
	end
	local prevLifetime = data.LifetimeStreak or data.Streak
	local nextLifetime = if eval.WillReset and not usedShield then 1 else (prevLifetime + 1)
	local bestStreak = math.max(data.BestStreak or prevLifetime, nextLifetime)
	if day >= LADDER_DAYS then
		shields = math.min(3, shields + 1)
	end
	local graceUsed = shields <= 0

	local updated: Types.DailyRewardData = {
		Streak = day,
		LastClaimEpoch = nowEpoch,
		GraceUsed = graceUsed,
		TotalClaims = data.TotalClaims + 1,
		LifetimeStreak = nextLifetime,
		BestStreak = bestStreak,
		ShieldsAvailable = shields,
		RecoveryQuestActive = false,
	}
	lastClaimUsedGrace[player] = usedShield

	d.ProfileService.SetDailyRewards(player, updated)
	if nextLifetime >= 7 and typeof((d.ProfileService :: any).UnlockTrophy) == "function" then
		(d.ProfileService :: any).UnlockTrophy(player, "Streak7Survivor")
	end
	task.spawn(d.ProfileService.SaveProfile, player)

	local tier = LADDER[day]
	if tier then d.AwardCash(player, tier.Cash, "Day " .. tostring(day) .. " Daily Reward") end
	if usedShield then
		sendToast(player, string.format("STREAK SHIELD SAVED YOU! %d-Day Streak kept alive!", nextLifetime), "Info")
	end
	if day == LADDER_DAYS then
		if d.OnDay7Bonus then pcall(d.OnDay7Bonus, player) end
		sendToast(player, string.format("7-DAY JACKPOT! (%d-Day Total Streak + Earned Streak Shield!)", nextLifetime), "Reward")
	end

	DailyRewardService.SyncPlayer(player)
end

function DailyRewardService.OnPlayerAdded(player: Player)
	lastClaimUsedGrace[player] = false
	DailyRewardService.SyncPlayer(player)
end

function DailyRewardService.OnPlayerRemoving(player: Player)
	claimCooldowns[player] = nil
	syncCooldowns[player] = nil
	lastClaimUsedGrace[player] = nil
end

function DailyRewardService.Init(serviceDeps: DailyRewardDeps)
	if initialized then return end
	initialized = true
	deps = serviceDeps

	Remotes.get(Remotes.Names.RequestClaimDaily).OnServerEvent:Connect(handleClaim)
	Remotes.get(Remotes.Names.RequestMonetizationSync).OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (syncCooldowns[player] or 0) < SYNC_RATE_LIMIT_SEC then return end
		syncCooldowns[player] = now
		DailyRewardService.SyncPlayer(player)
	end)
end

return DailyRewardService
