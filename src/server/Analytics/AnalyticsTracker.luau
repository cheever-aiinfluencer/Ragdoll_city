--!strict
-- Non-blocking retention & onboarding analytics via AnalyticsService (Slice 6).
-- Safely pcalls all AnalyticsService calls so unpublished Studio / offline tests emit zero errors.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type MilestoneDef = {
	DelaySec: number,
	Name: string,
}

type SessionState = {
	JoinedAt: number,
	FirstStuntLogged: boolean,
	FirstBreachLogged: boolean,
	FirstPurchaseLogged: boolean,
	MilestonesLogged: { [string]: boolean },
	Threads: { thread },
	Active: boolean,
}

local AnalyticsTracker = {}

local MILESTONES: { MilestoneDef } = {
	{ DelaySec = 30, Name = "Onboarding_30s" },
	{ DelaySec = 90, Name = "Onboarding_90s" },
	{ DelaySec = 180, Name = "Onboarding_3min" },
	{ DelaySec = 300, Name = "Onboarding_5min" },
}

local initialized = false
local sessions: { [Player]: SessionState } = {}

local function logEvent(player: Player, eventName: string, value: number?)
	if RunService:IsStudio() and game.PlaceId == 0 then
		return
	end
	pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1)
	end)
end

local function elapsedSeconds(state: SessionState): number
	return math.max(1, math.floor(os.clock() - state.JoinedAt))
end

function AnalyticsTracker.OnPlayerAdded(player: Player)
	if sessions[player] then return end

	local state: SessionState = {
		JoinedAt = os.clock(),
		FirstStuntLogged = false,
		FirstBreachLogged = false,
		FirstPurchaseLogged = false,
		MilestonesLogged = {},
		Threads = {},
		Active = true,
	}
	sessions[player] = state

	for _, milestone in MILESTONES do
		local handle = task.delay(milestone.DelaySec, function()
			if not state.Active or sessions[player] ~= state or not player.Parent then
				return
			end
			if state.MilestonesLogged[milestone.Name] then
				return
			end
			state.MilestonesLogged[milestone.Name] = true
			logEvent(player, milestone.Name, milestone.DelaySec)
		end)
		table.insert(state.Threads, handle)
	end
end

function AnalyticsTracker.RecordFirstStunt(player: Player, _stuntId: string?)
	local state = sessions[player]
	if not state or not state.Active or state.FirstStuntLogged then return end
	state.FirstStuntLogged = true
	logEvent(player, "FirstStunt", elapsedSeconds(state))
end

function AnalyticsTracker.RecordFirstBreach(player: Player, _breachId: string?)
	local state = sessions[player]
	if not state or not state.Active or state.FirstBreachLogged then return end
	state.FirstBreachLogged = true
	logEvent(player, "FirstBreach", elapsedSeconds(state))
end

function AnalyticsTracker.RecordFirstPurchase(player: Player, priceRobux: number, _itemKey: string?)
	local state = sessions[player]
	if not state or not state.Active then return end
	local cleanPrice = if typeof(priceRobux) == "number" and priceRobux > 0 then math.floor(priceRobux) else 1
	if not state.FirstPurchaseLogged then
		state.FirstPurchaseLogged = true
		logEvent(player, "FirstPurchase", cleanPrice)
	else
		logEvent(player, "PurchaseCompleted", cleanPrice)
	end
end

function AnalyticsTracker.OnPlayerRemoving(player: Player)
	local state = sessions[player]
	if not state then return end
	state.Active = false
	for _, handle in state.Threads do
		pcall(task.cancel, handle)
	end
	table.clear(state.Threads)

	logEvent(player, "SessionEnd", elapsedSeconds(state))
	sessions[player] = nil
end

function AnalyticsTracker.Init()
	if initialized then return end
	initialized = true
	for _, player in Players:GetPlayers() do
		AnalyticsTracker.OnPlayerAdded(player)
	end
	Players.PlayerAdded:Connect(AnalyticsTracker.OnPlayerAdded)
	Players.PlayerRemoving:Connect(AnalyticsTracker.OnPlayerRemoving)
end

return AnalyticsTracker
