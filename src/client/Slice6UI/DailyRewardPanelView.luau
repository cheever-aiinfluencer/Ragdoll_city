--!strict
-- Slice 6 7-Day Free Daily Rewards modal view: 3x2 grid (Days 1-6) + featured Day 7 Jackpot + honest cooldown.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Shell = require(script.Parent.CityDrawer)
local Remotes = require(Shared.Remotes)
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

export type DailyPanelHandle = {
	Drawer: Frame,
	SetOpen: (open: boolean) -> (),
	UpdateDaily: (snapshot: Types.DailyRewardSnapshot) -> (),
}
type DayCardRefs = { Day: number, Card: Frame, Stroke: UIStroke?, DayLbl: TextLabel, StatusLbl: TextLabel, CashLbl: TextLabel }
type DayState = "Claimed" | "Ready" | "Upcoming"

local C = UiTheme.Colors
local BG_CLAIMED, BG_READY, BG_DAY7_READY = Color3.fromRGB(22, 42, 34), Color3.fromRGB(36, 48, 34), Color3.fromRGB(52, 44, 24)
local MUTED_GREEN = Color3.fromRGB(110, 192, 144)

local DailyRewardPanelView = {}

local function formatCash(amount: number): string
	local rev = string.reverse(tostring(math.floor(amount)))
	local grouped = string.gsub(rev, "(%d%d%d)", "%1,")
	local trimmed = string.gsub(grouped, ",$", "")
	return "$" .. string.reverse(trimmed)
end

local function formatCooldown(seconds: number): string
	if seconds <= 0 then return "Checking…" end
	local mins = math.ceil(seconds / 60)
	return string.format("%dh %dm", math.floor(mins / 60), mins % 60)
end

local function getDayState(day: number, snap: Types.DailyRewardSnapshot): DayState
	local nextDay = math.clamp(snap.NextDay, 1, 7)
	if snap.CanClaim then
		return if day < nextDay then "Claimed" elseif day == nextDay then "Ready" else "Upcoming"
	end
	if nextDay == 1 and snap.CurrentStreak >= 7 then return "Claimed" end
	return if day < nextDay then "Claimed" else "Upcoming"
end

local function buildSmallDayCard(parent: Instance, tier: MonetizationConfig.DailyRewardTier): DayCardRefs
	local card = UiTheme.makePanel(parent, UDim2.fromOffset(156, 64), nil, C.PanelLight, 0.12, 9)
	card.Name, card.LayoutOrder = "DayCard_" .. tostring(tier.Day), tier.Day
	UiTheme.addStroke(card, C.PanelStroke, 1.3, 0.3)
	UiTheme.addPadding(card, 8, 5)

	local dayLbl = UiTheme.makeLabel(card, "DAY " .. tostring(tier.Day), 11, true, C.TextMuted)
	dayLbl.Size = UDim2.new(0.5, 0, 0, 15)
	local statusLbl = UiTheme.makeLabel(card, "UPCOMING", 10, true, C.TextMuted)
	statusLbl.Position, statusLbl.Size, statusLbl.TextXAlignment = UDim2.fromScale(0.45, 0), UDim2.new(0.55, 0, 0, 15), Enum.TextXAlignment.Right
	local cashLbl = UiTheme.makeLabel(card, "+" .. formatCash(tier.Cash), 18, true, C.CashGreen)
	cashLbl.Position, cashLbl.Size = UDim2.fromOffset(0, 17), UDim2.new(1, 0, 0, 20)
	local titleLbl = UiTheme.makeLabel(card, tier.Title, 12, false, C.TextMuted)
	titleLbl.Position, titleLbl.Size, titleLbl.TextTruncate = UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 15), Enum.TextTruncate.AtEnd

	return { Day = tier.Day, Card = card, Stroke = card:FindFirstChildOfClass("UIStroke"), DayLbl = dayLbl, StatusLbl = statusLbl, CashLbl = cashLbl }
end

local function buildDay7Card(parent: Instance, tier: MonetizationConfig.DailyRewardTier): DayCardRefs
	local card = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 62), UDim2.fromOffset(0, 188), C.PanelLight, 0.08, 10)
	card.Name = "DayCard_7"
	UiTheme.addStroke(card, C.AccentGold, 1.6, 0.22)
	UiTheme.addPadding(card, 12, 7)

	local dayLbl = UiTheme.makeLabel(card, "DAY 7  •  " .. string.upper(tier.Title), 13, true, C.AccentGold)
	dayLbl.Size = UDim2.new(1, -138, 0, 20)
	local note = (tier.BonusNote or "Weekly bonus") .. "  •  Resets in 7 Days"
	local noteLbl = UiTheme.makeLabel(card, note, 11, false, C.TextMuted)
	noteLbl.Position, noteLbl.Size = UDim2.fromOffset(0, 24), UDim2.new(1, -138, 0, 20)

	local cashLbl = UiTheme.makeLabel(card, "+" .. formatCash(tier.Cash), 18, true, C.AccentGold)
	cashLbl.AnchorPoint, cashLbl.Position = Vector2.new(1, 0), UDim2.new(1, 0, 0, 2)
	cashLbl.Size, cashLbl.TextXAlignment = UDim2.fromOffset(128, 24), Enum.TextXAlignment.Right
	local statusLbl = UiTheme.makeLabel(card, "UPCOMING", 10, true, C.TextMuted)
	statusLbl.AnchorPoint, statusLbl.Position = Vector2.new(1, 1), UDim2.new(1, 0, 1, -1)
	statusLbl.Size, statusLbl.TextXAlignment = UDim2.fromOffset(128, 16), Enum.TextXAlignment.Right

	return { Day = 7, Card = card, Stroke = card:FindFirstChildOfClass("UIStroke"), DayLbl = dayLbl, StatusLbl = statusLbl, CashLbl = cashLbl }
end

local function applyCardStyle(refs: DayCardRefs, state: DayState)
	local isDay7 = refs.Day == 7
	if state == "Claimed" then
		refs.Card.BackgroundColor3 = BG_CLAIMED
		refs.StatusLbl.Text, refs.StatusLbl.TextColor3 = "CLAIMED ✓", MUTED_GREEN
		refs.DayLbl.TextColor3, refs.CashLbl.TextColor3 = MUTED_GREEN, MUTED_GREEN
		if refs.Stroke then refs.Stroke.Color, refs.Stroke.Thickness, refs.Stroke.Transparency = MUTED_GREEN, 1.3, 0.45 end
	elseif state == "Ready" then
		refs.Card.BackgroundColor3 = if isDay7 then BG_DAY7_READY else BG_READY
		refs.StatusLbl.Text, refs.StatusLbl.TextColor3 = if isDay7 then "READY TODAY!" else "READY", C.AccentGold
		refs.DayLbl.TextColor3, refs.CashLbl.TextColor3 = C.AccentGold, if isDay7 then C.AccentGold else C.CashGreen
		if refs.Stroke then refs.Stroke.Color, refs.Stroke.Thickness, refs.Stroke.Transparency = C.AccentGold, 2.2, 0.05 end
	else
		refs.Card.BackgroundColor3 = C.PanelLight
		refs.StatusLbl.Text, refs.StatusLbl.TextColor3 = "UPCOMING", C.TextMuted
		refs.DayLbl.TextColor3 = if isDay7 then C.AccentGold else C.TextMuted
		refs.CashLbl.TextColor3 = if isDay7 then C.AccentGold else C.TextMain
		if refs.Stroke then
			refs.Stroke.Color, refs.Stroke.Thickness, refs.Stroke.Transparency = if isDay7 then C.AccentGold else C.PanelStroke, 1.3, 0.4
		end
	end
end

function DailyRewardPanelView.Build(
	parentGui: ScreenGui,
	conns: { RBXScriptConnection },
	onClaim: () -> (),
	onClose: (() -> ())?,
	onBackToShop: (() -> ())?
): DailyPanelHandle
	local drawer = Shell.build(parentGui, conns, "DailyRewardModalDrawer", "DAILY FREE", C.CashGreen, 432, onClose)
	local body = Shell.scroll(drawer, "RewardLadder", 52, 70)
	local backBtn = UiTheme.makeButton(drawer, "SHOP  ›", C.PanelLight, UDim2.fromOffset(106, 46), 15, 10)
	backBtn.Name, backBtn.Position = "Shop", UDim2.new(1, -164, 0, 0)
	backBtn.Visible = onBackToShop ~= nil
	table.insert(conns, backBtn.Activated:Connect(function()
		if onBackToShop then onBackToShop() end
	end))

	local shieldPill = UiTheme.makePanel(body, UDim2.new(1, -6, 0, 26), UDim2.new(), C.PillBg, 0.16, 10)
	UiTheme.addStroke(shieldPill, C.SlowMoCyan, 1.1, 0.35)
	local shieldStroke = shieldPill:FindFirstChildOfClass("UIStroke")
	local shieldLbl = UiTheme.makeLabel(shieldPill, "Streak Shield: Ready (1 missed day forgiven)", 11, false, C.SlowMoCyan)
	shieldLbl.Position, shieldLbl.Size = UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0)

	local gridFrame = UiTheme.makePanel(body, UDim2.new(1, -6, 0, 146), UDim2.fromOffset(0, 34), nil, 1)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.new(1 / 3, -6, 0.5, -4), UDim2.fromOffset(8, 8), Enum.SortOrder.LayoutOrder, gridFrame

	local cards: { DayCardRefs } = {}
	local ladder = MonetizationConfig.Daily.Ladder
	for _, tier in ladder do
		table.insert(cards, if tier.Day <= 6 then buildSmallDayCard(gridFrame, tier) else buildDay7Card(body, tier))
	end

	local claimBtn = UiTheme.makeButton(drawer, "CLAIM DAY 1 (+$100)", C.ToastReward, UDim2.new(1, 0, 0, 58), 14, 9)
	claimBtn.Name, claimBtn.Position = "ClaimDailyBtn", UDim2.new(0, 0, 1, -58)
	local claimStroke = claimBtn:FindFirstChildOfClass("UIStroke")
	if claimStroke then claimStroke.Color, claimStroke.Thickness, claimStroke.Transparency = C.CashGreen, 1.6, 0.12 end

	local waitBar = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 58), UDim2.new(0, 0, 1, -58), C.PanelLight, 0.12, 9)
	waitBar.Name, waitBar.Visible = "DailyCooldownBar", false
	UiTheme.addStroke(waitBar, C.PanelStroke, 1.2, 0.35)
	local waitLbl = UiTheme.makeLabel(waitBar, "Checking…", 16, true, C.CashGreen)
	waitLbl.Name, waitLbl.Size, waitLbl.TextXAlignment = "NextReward", UDim2.new(1, 0, 0, 33), Enum.TextXAlignment.Center
	local stunt = UiTheme.makeLabel(waitBar, "Try Ice Pinball from the Codex at Harbor Heights’ Air Park", 13, true, C.TextMain)
	stunt.Size, stunt.Position, stunt.TextXAlignment = UDim2.new(1,0,0,21), UDim2.fromOffset(0,30), Enum.TextXAlignment.Center
	local canClaimNow = false
	table.insert(conns, claimBtn.Activated:Connect(function() if canClaimNow then onClaim() end end))
	local deadline, nextSync, nextTier = 0, 0, ""
	local function tickCountdown()
		if canClaimNow or deadline == 0 then return end
		local now = os.clock()
		if drawer.Visible then waitLbl.Text = nextTier .. "   •   " .. formatCooldown(deadline - now) end
		if now >= nextSync then
			nextSync = now + 30
			Remotes.get(Remotes.Names.RequestMonetizationSync):FireServer()
		end
	end
	local function setOpen(open: boolean)
		drawer.Visible = open
		tickCountdown()
	end
	task.spawn(function()
		while drawer.Parent do
			tickCountdown()
			task.wait(1)
		end
	end)

	local function updateDaily(snapshot: Types.DailyRewardSnapshot)
		canClaimNow = snapshot.CanClaim == true
		local tier = ladder[math.clamp(snapshot.NextDay, 1, #ladder)] or ladder[1]

		if snapshot.GraceAvailable then
			shieldLbl.Text, shieldLbl.TextColor3 = "Streak Shield: Ready (1 missed day forgiven)", C.SlowMoCyan
			if shieldStroke then shieldStroke.Color = C.SlowMoCyan end
		else
			shieldLbl.Text, shieldLbl.TextColor3 = "Streak Shield: Used this week", C.AccentGold
			if shieldStroke then shieldStroke.Color = C.AccentGold end
		end

		for _, refs in cards do applyCardStyle(refs, getDayState(refs.Day, snapshot)) end
		claimBtn.Visible, waitBar.Visible = canClaimNow, not canClaimNow
		if canClaimNow then
			claimBtn.Text = string.format("CLAIM DAY %d (+%s)", tier.Day, formatCash(tier.Cash))
		else
			deadline = if snapshot.SecondsUntilNextClaim > 0 then os.clock() + snapshot.SecondsUntilNextClaim else 0
			nextSync = deadline
			nextTier = string.format("Day %d: +%s",tier.Day,formatCash(tier.Cash))
			stunt.Visible = snapshot.TotalClaims > 0
			tickCountdown()
		end
	end

	return { Drawer = drawer, SetOpen = setOpen, UpdateDaily = updateDaily }
end

return DailyRewardPanelView
