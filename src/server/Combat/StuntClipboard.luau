--!strict
-- Server-authoritative session Cash/XP, Wanted stars (0-5), rotating 3-slot Stunt Clipboard & 5-min City Paycheck.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local StuntChain = require(script.Parent.StuntChain)
local StuntRematchService = require(script.Parent.StuntRematchService)

type StuntTemplate = {
	Id: string, Title: string, Goal: number, RewardCash: number, RewardXP: number, Events: { [string]: boolean },
}
export type PlayerSessionState = {
	Cash: number, XP: number, WantedStars: number, Heat: number, LastCrimeAt: number,
	NextPaycheckAt: number, Stunts: { Types.StuntEntry }, PoolCursor: number,
}
export type StuntDeps = {
	GetBayDoorOpen: (() -> boolean)?, GetActiveDummyCount: (() -> number)?, GetSlowMoActive: (() -> boolean)?,
}

local StuntClipboard = {}

local MAX_STUNT_SLOTS, HEAT_DECAY_DELAY_SEC, HEAT_DECAY_PER_TICK = 3, 18, 9
local PAYCHECK_INTERVAL_SEC, PAYCHECK_BASE_CASH = 300, 50

local STUNT_POOL: { StuntTemplate } = {
	{ Id = "ProvokeDummy", Title = "Provoke 2 Dummies (Taunt)", Goal = 2, RewardCash = 60, RewardXP = 25, Events = { Taunt = true, Provoke = true } },
	{ Id = "LandMelee", Title = "Land 3 Punches or Shoves", Goal = 3, RewardCash = 75, RewardXP = 30, Events = { MeleePunch = true, MeleeShove = true, MeleeHit = true } },
	{ Id = "SmashProps", Title = "Smash 2 Street Props", Goal = 2, RewardCash = 80, RewardXP = 35, Events = { PropSmash = true } },
	{ Id = "BreakBone", Title = "Fracture a Dummy Limb", Goal = 1, RewardCash = 100, RewardXP = 45, Events = { Fracture = true, BoneBreak = true } },
	{ Id = "LabHazardHit", Title = "Hit a Dummy with a Lab Hazard", Goal = 1, RewardCash = 110, RewardXP = 50, Events = { LabHazardHit = true, LabHazard = true } },
	{ Id = "ReleaseBayDoor", Title = "Open the Lab Bay Door", Goal = 1, RewardCash = 90, RewardXP = 40, Events = { BayDoorOpen = true, ReleaseBayDoor = true } },
	{ Id = "GrabThrow", Title = "Grab & Throw 2 Dummies", Goal = 2, RewardCash = 85, RewardXP = 35, Events = { GrabThrow = true, ThrowDummy = true } },
	{ Id = "StreetBrawl", Title = "Spark 2 Street Brawls", Goal = 2, RewardCash = 95, RewardXP = 40, Events = { BrawlStart = true, NpcAggro = true, CopAlert = true } },
}

local TEMPLATE_BY_ID: { [string]: StuntTemplate } = {}
for _, tpl in STUNT_POOL do TEMPLATE_BY_ID[tpl.Id] = tpl end

local EVENT_HEAT: { [string]: number } = {
	MeleePunch = 12, MeleeShove = 10, PropSmash = 8, Fracture = 18,
	LabHazardHit = 14, BayDoorOpen = 22, GrabThrow = 10, CopAlert = 24, BrawlStart = 15,
}

local deps: StuntDeps = {}
local playerStates: { [Player]: PlayerSessionState } = {}
local worldBayDoorOpen, worldDummyCount, worldSlowMoActive = false, 0, false
local initialized, useExternalWanted = false, false

function StuntClipboard.SetExternalWantedEnabled(enabled: boolean)
	useExternalWanted = enabled
end

local function makeEntry(tpl: StuntTemplate): Types.StuntEntry
	return { Id = tpl.Id, Title = tpl.Title, Progress = 0, Goal = tpl.Goal, RewardCash = tpl.RewardCash, Completed = false }
end

local function pickNextStunt(state: PlayerSessionState, excludeIds: { [string]: boolean }): Types.StuntEntry
	local count = #STUNT_POOL
	for _ = 1, count do
		state.PoolCursor = (state.PoolCursor % count) + 1
		local tpl = STUNT_POOL[state.PoolCursor]
		if not excludeIds[tpl.Id] then return makeEntry(tpl) end
	end
	return makeEntry(STUNT_POOL[1])
end

local function getPlayerWorldPos(player: Player): Vector3?
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") then hrp.Position else nil
end

local function fireCashBurst(player: Player, amount: number, label: string?)
	local pos = getPlayerWorldPos(player)
	if pos then
		Remotes.get(Remotes.Names.CashBurstEvent):FireAllClients(pos + Vector3.new(0, 2.5, 0), amount, label)
	end
end

local function buildSnapshot(state: PlayerSessionState): Types.HudSnapshot
	local stuntsCopy: { Types.StuntEntry } = table.create(#state.Stunts)
	for i, s in state.Stunts do
		stuntsCopy[i] = { Id = s.Id, Title = s.Title, Progress = s.Progress, Goal = s.Goal, RewardCash = s.RewardCash, Completed = s.Completed }
	end
	return {
		Cash = state.Cash,
		WantedStars = state.WantedStars,
		SlowMoActive = if deps.GetSlowMoActive then deps.GetSlowMoActive() else worldSlowMoActive,
		BayDoorOpen = if deps.GetBayDoorOpen then deps.GetBayDoorOpen() else worldBayDoorOpen,
		ActiveDummyCount = if deps.GetActiveDummyCount then deps.GetActiveDummyCount() else worldDummyCount,
		Stunts = stuntsCopy,
	}
end

local function sendToast(player: Player, message: string, accent: "Info" | "Reward" | "Alert")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, message, accent)
end

local snapshotExtenders: { (Player, Types.HudSnapshot) -> () } = {}
local cashMultiplierProvider: ((Player) -> number)? = nil
local onStuntCompletedCb: ((Player, string) -> ())? = nil

function StuntClipboard.SetSnapshotExtender(fn: ((Player, Types.HudSnapshot) -> ())?)
	if fn then table.insert(snapshotExtenders, fn) end
end
function StuntClipboard.SetCashMultiplierProvider(fn: ((Player) -> number)?) cashMultiplierProvider = fn end
function StuntClipboard.SetOnStuntCompleted(fn: ((Player, string) -> ())?) onStuntCompletedCb = fn end

function StuntClipboard.SyncPlayer(player: Player)
	local state = playerStates[player]
	if state and player.Parent then
		local snap = buildSnapshot(state)
		for _, fn in snapshotExtenders do fn(player, snap) end
		Remotes.get(Remotes.Names.HudStateSync):FireClient(player, snap)
	end
end

function StuntClipboard.SetWorldSnapshotInfo(info: { BayDoorOpen: boolean?, ActiveDummyCount: number?, SlowMoActive: boolean? })
	local changed = false
	if info.BayDoorOpen ~= nil and info.BayDoorOpen ~= worldBayDoorOpen then worldBayDoorOpen = info.BayDoorOpen; changed = true end
	if info.ActiveDummyCount ~= nil and info.ActiveDummyCount ~= worldDummyCount then worldDummyCount = info.ActiveDummyCount; changed = true end
	if info.SlowMoActive ~= nil and info.SlowMoActive ~= worldSlowMoActive then worldSlowMoActive = info.SlowMoActive; changed = true end
	if changed then
		for player in playerStates do StuntClipboard.SyncPlayer(player) end
	end
end

function StuntClipboard.OnPlayerAdded(player: Player)
	if playerStates[player] then StuntClipboard.SyncPlayer(player); return end
	local state: PlayerSessionState = {
		Cash = 0, XP = 0, WantedStars = 0, Heat = 0, LastCrimeAt = 0,
		NextPaycheckAt = os.clock() + PAYCHECK_INTERVAL_SEC, Stunts = {}, PoolCursor = 0,
	}
	local used: { [string]: boolean } = {}
	for _ = 1, MAX_STUNT_SLOTS do
		local entry = pickNextStunt(state, used)
		used[entry.Id] = true
		table.insert(state.Stunts, entry)
	end
	playerStates[player] = state
	StuntClipboard.SyncPlayer(player)
end

function StuntClipboard.OnPlayerRemoving(player: Player)
	StuntChain.clear(player)
	StuntRematchService.ClearPlayer(player)
	playerStates[player] = nil
end
function StuntClipboard.GetPlayerState(player: Player): PlayerSessionState? return playerStates[player] end

function StuntClipboard.AwardCash(player: Player, amount: number, reason: string?, skipMultiplier: boolean?)
	local state = playerStates[player]
	local mult = if not skipMultiplier and cashMultiplierProvider then math.max(1, cashMultiplierProvider(player)) else 1
	local cleanAmount = math.floor(amount * mult)
	if not state or cleanAmount <= 0 then return end
	state.Cash += cleanAmount
	require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 3, "FirstCashEarned")
	if reason and reason ~= "" then sendToast(player, string.format("+$%d %s", cleanAmount, reason), "Reward") end
	StuntClipboard.SyncPlayer(player)
end

function StuntClipboard.RecordEvent(player: Player?, eventName: string, data: { [string]: any }?)
	if not player then return end
	StuntChain.record(player, eventName, data)
	if not playerStates[player] then StuntClipboard.OnPlayerAdded(player) end
	local state = playerStates[player]
	if not state then return end

	local dirty = false
	if eventName == "WorldReset" then
		StuntRematchService.ClearPlayer(player)
		if state.WantedStars > 0 or state.Heat > 0 then state.Heat, state.WantedStars, dirty = 0, 0, true end
	elseif not useExternalWanted and EVENT_HEAT[eventName] then
		state.Heat = math.clamp(state.Heat + EVENT_HEAT[eventName], 0, 100)
		state.LastCrimeAt = os.clock()
		local newStars = math.clamp(math.floor(state.Heat / 20), 0, 5)
		if newStars ~= state.WantedStars then
			local increased = newStars > state.WantedStars
			state.WantedStars, dirty = newStars, true
			if increased then sendToast(player, string.format("Wanted Level %d!", newStars), "Alert") end
		end
	end

	local delta = if data and typeof(data.Amount) == "number" and data.Amount > 0 then math.floor(data.Amount) else 1
	for i = 1, #state.Stunts do
		local entry = state.Stunts[i]
		local tpl = TEMPLATE_BY_ID[entry.Id]
		if tpl and tpl.Events[eventName] then
			entry.Progress = math.min(entry.Goal, entry.Progress + delta)
			dirty = true
			if entry.Progress >= entry.Goal then
				local mult = if cashMultiplierProvider then math.max(1, cashMultiplierProvider(player)) else 1
				local rewardCash = math.floor(tpl.RewardCash * mult)
				state.Cash += rewardCash
				require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 3, "FirstCashEarned")
				state.XP += tpl.RewardXP
				sendToast(player, string.format("+$%d Stunt Complete: %s", rewardCash, tpl.Title), "Reward")
				fireCashBurst(player, rewardCash, "STUNT COMPLETE!")
				if onStuntCompletedCb then onStuntCompletedCb(player, entry.Id) end
				StuntRematchService.OnStuntCompleted(player, { Title = tpl.Title, Kind = "Clipboard", Steps = tpl.Goal, RewardCash = rewardCash })
				local exclude: { [string]: boolean } = { [entry.Id] = true }
				for j, other in state.Stunts do if j ~= i then exclude[other.Id] = true end end
				state.Stunts[i] = pickNextStunt(state, exclude)
			end
		end
	end
	if eventName == "VehicleRamp" or eventName == "AirParkLaunch" then
		StuntRematchService.OnStuntCompleted(player, {
			Title = if data and type(data.Label) == "string" then data.Label elseif eventName == "AirParkLaunch" then "SKY RING!" else "STUNT JUMP!",
			Kind = if eventName == "AirParkLaunch" then "AirPark" else "Ramp",
			Steps = 1,
			Pos = if data and typeof(data.Pos) == "Vector3" then data.Pos else nil,
			RetryCF = if data and typeof(data.RetryCF) == "CFrame" then data.RetryCF else nil,
			RewardCash = if data and type(data.RewardCash) == "number" then data.RewardCash else nil,
		})
	end
	if dirty then StuntClipboard.SyncPlayer(player) end
end

function StuntClipboard.Init(serviceDeps: StuntDeps?)
	if initialized then return end
	initialized = true
	deps = serviceDeps or {}
	for _, player in Players:GetPlayers() do StuntClipboard.OnPlayerAdded(player) end
	Players.PlayerAdded:Connect(StuntClipboard.OnPlayerAdded)
	Players.PlayerRemoving:Connect(StuntClipboard.OnPlayerRemoving)

	task.spawn(function()
		while true do
			task.wait(2)
			local now = os.clock()
			for player, state in playerStates do
				if not player.Parent then playerStates[player] = nil; continue end
				local needsSync = false
				if state.Heat > 0 and (now - state.LastCrimeAt) >= HEAT_DECAY_DELAY_SEC then
					state.Heat = math.max(0, state.Heat - HEAT_DECAY_PER_TICK)
					local newStars = math.clamp(math.floor(state.Heat / 20), 0, 5)
					if newStars ~= state.WantedStars then state.WantedStars, needsSync = newStars, true end
				end
				if now >= state.NextPaycheckAt then
					state.NextPaycheckAt = now + PAYCHECK_INTERVAL_SEC
					local mult = if cashMultiplierProvider then math.max(1, cashMultiplierProvider(player)) else 1
					local payout = math.floor(PAYCHECK_BASE_CASH * mult)
					state.Cash += payout
					require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 3, "FirstCashEarned")
					sendToast(player, string.format("💵 City Paycheck: +$%d!", payout), "Reward")
					fireCashBurst(player, payout, string.format("+$%d PAYCHECK!", payout))
					needsSync = true
				end
				if needsSync then StuntClipboard.SyncPlayer(player) end
			end
		end
	end)
end

return StuntClipboard
