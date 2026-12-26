--!strict
-- Machined Grey-Steel & Glass 7-Day Free Daily Rewards modal view (Days 1-6 + Day 7 Jackpot).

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
type DayCardRefs = {
	Day: number,
	Card: Frame,
	Stroke: UIStroke?,
	Stripe: Frame,
	DayLbl: TextLabel,
	StatusLbl: TextLabel,
	CashLbl: TextLabel,
}
type DayState = "Claimed" | "Ready" | "Upcoming"

local C = UiTheme.Colors
local BG_CLAIMED = Color3.fromRGB(22, 42, 36)
local BG_READY = Color3.fromRGB(34, 48, 38)
local BG_DAY7_READY = Color3.fromRGB(52, 44, 24)
local MUTED_GREEN = Color3.fromRGB(108, 206, 152)

local DailyRewardPanelView = {}

local function formatCash(amount: number): string
	local rev = string.reverse(tostring(math.floor(amount)))
	local grouped = string.gsub(rev, "(%d%d%d)", "%1,")
	local trimmed = string.gsub(grouped, ",$", "")
	return "$" .. string.reverse(trimmed)
end

local function formatCooldown(seconds: number): string
	if seconds <= 0 then return "Checking..." end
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
	local card = UiTheme.makePanel(parent, UDim2.fromOffset(168, 72), nil, C.PanelLight, 0.22, 10)
	card.Name, card.LayoutOrder, card.ZIndex = "DayCard_" .. tostring(tier.Day), tier.Day, 5
	local stroke = UiTheme.addStroke(card, C.PanelStroke, 1.2, 0.4)
	UiTheme.addPadding(card, 10, 6)

	local stripe = UiTheme.makePanel(card, UDim2.new(0, 3, 1, -8), UDim2.fromOffset(-4, 4), C.PanelStroke, 0, 2)
	stripe.ZIndex = 6

	local dayLbl = UiTheme.makeLabel(card, "DAY " .. tostring(tier.Day), 10, true, C.TextMuted)
	dayLbl.Size, dayLbl.Position, dayLbl.ZIndex = UDim2.new(0.45, 0, 0, 14), UDim2.fromOffset(4, 0), 6

	local statusLbl = UiTheme.makeLabel(card, "UPCOMING", 9, true, C.TextMuted)
	statusLbl.Position, statusLbl.Size, statusLbl.TextXAlignment, statusLbl.ZIndex =
		UDim2.fromScale(0.45, 0), UDim2.new(0.55, 0, 0, 14), Enum.TextXAlignment.Right, 6

	local cashLbl = UiTheme.makeLabel(card, "+" .. formatCash(tier.Cash), 18, true, C.CashGreen)
	cashLbl.Font, cashLbl.Position, cashLbl.Size, cashLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(4, 17), UDim2.new(1, -4, 0, 22), 6

	local titleLbl = UiTheme.makeLabel(card, tier.Title, 11, false, C.TextMuted)
	titleLbl.Position, titleLbl.Size, titleLbl.TextTruncate, titleLbl.ZIndex =
		UDim2.fromOffset(4, 42), UDim2.new(1, -4, 0, 14), Enum.TextTruncate.AtEnd, 6

	return { Day = tier.Day, Card = card, Stroke = stroke, Stripe = stripe, DayLbl = dayLbl, StatusLbl = statusLbl, CashLbl = cashLbl }
end

local function buildDay7Card(parent: Instance, tier: MonetizationConfig.DailyRewardTier): DayCardRefs
	local card = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 66), UDim2.fromOffset(0, 198), C.PanelLight, 0.16, 11)
	card.Name, card.ZIndex = "DayCard_7", 5
	local stroke = UiTheme.addStroke(card, C.AccentGold, 1.5, 0.25)
	UiTheme.addPadding(card, 12, 8)

	local stripe = UiTheme.makePanel(card, UDim2.new(0, 4, 1, -8), UDim2.fromOffset(-4, 4), C.AccentGold, 0, 2)
	stripe.ZIndex = 6

	local dayLbl = UiTheme.makeLabel(card, "DAY 7 JACKPOT  •  " .. string.upper(tier.Title), 13, true, C.AccentGold)
	dayLbl.Font, dayLbl.Position, dayLbl.Size, dayLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(6, 2), UDim2.new(1, -142, 0, 20), 6

	local note = (tier.BonusNote or "Weekly bonus") .. "  •  Resets every 7 days"
	local noteLbl = UiTheme.makeLabel(card, note, 11, false, C.TextMuted)
	noteLbl.Position, noteLbl.Size, noteLbl.ZIndex = UDim2.fromOffset(6, 26), UDim2.new(1, -142, 0, 18), 6

	local cashLbl = UiTheme.makeLabel(card, "+" .. formatCash(tier.Cash), 20, true, C.AccentGold)
	cashLbl.Font, cashLbl.AnchorPoint, cashLbl.Position = Enum.Font.GothamBlack, Vector2.new(1, 0), UDim2.new(1, 0, 0, 2)
	cashLbl.Size, cashLbl.TextXAlignment, cashLbl.ZIndex = UDim2.fromOffset(130, 26), Enum.TextXAlignment.Right, 6

	local statusLbl = UiTheme.makeLabel(card, "UPCOMING", 10, true, C.TextMuted)
	statusLbl.AnchorPoint, statusLbl.Position = Vector2.new(1, 1), UDim2.new(1, 0, 1, -2)
	statusLbl.Size, statusLbl.TextXAlignment, statusLbl.ZIndex = UDim2.fromOffset(130, 16), Enum.TextXAlignment.Right, 6

	return { Day = 7, Card = card, Stroke = stroke, Stripe = stripe, DayLbl = dayLbl, StatusLbl = statusLbl, CashLbl = cashLbl }
end

local function applyCardStyle(refs: DayCardRefs, state: DayState)
	local isDay7 = refs.Day == 7
	if state == "Claimed" then
		refs.Card.BackgroundColor3 = BG_CLAIMED
		refs.Stripe.BackgroundColor3 = MUTED_GREEN
		refs.StatusLbl.Text, refs.StatusLbl.TextColor3 = "CLAIMED ✓", MUTED_GREEN
		refs.DayLbl.TextColor3, refs.CashLbl.TextColor3 = MUTED_GREEN, MUTED_GREEN
		if refs.Stroke then refs.Stroke.Color, refs.Stroke.Thickness, refs.Stroke.Transparency = MUTED_GREEN, 1.2, 0.42 end
	elseif state == "Ready" then
		refs.Card.BackgroundColor3 = if isDay7 then BG_DAY7_READY else BG_READY
		refs.Stripe.BackgroundColor3 = C.AccentGold
		refs.StatusLbl.Text, refs.StatusLbl.TextColor3 = if isDay7 then "READY TODAY!" else "READY NOW", C.AccentGold
		refs.DayLbl.TextColor3, refs.CashLbl.TextColor3 = C.AccentGold, if isDay7 then C.AccentGold else C.CashGreen
		if refs.Stroke then refs.Stroke.Color, refs.Stroke.Thickness, refs.Stroke.Transparency = C.AccentGold, 2, 0.08 end
	else
		refs.Card.BackgroundColor3 = C.PanelLight
		refs.Stripe.BackgroundColor3 = if isDay7 then C.AccentGold else C.PanelStroke
		refs.StatusLbl.Text, refs.StatusLbl.TextColor3 = "LOCKED", C.TextMuted
		refs.DayLbl.TextColor3 = if isDay7 then C.AccentGold else C.TextMuted
		refs.CashLbl.TextColor3 = if isDay7 then C.AccentGold else C.TextMain
		if refs.Stroke then
			refs.Stroke.Color, refs.Stroke.Thickness, refs.Stroke.Transparency = if isDay7 then C.AccentGold else C.PanelStroke, 1.2, 0.42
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
	local drawer = Shell.build(parentGui, conns, "DailyRewardModalDrawer", "DAILY REWARDS", C.CashGreen, 434, onClose)
	local body = Shell.scroll(drawer, "RewardLadder", 52, 66)

	-- Place SHOP › button cleanly inside the machined header bar
	local header = drawer:FindFirstChild("HeaderBar") or drawer
	local backBtn = UiTheme.makeButton(header, "SHOP  ›", C.PanelLight, UDim2.fromOffset(92, 32), 12, 8)
	backBtn.Name, backBtn.Position, backBtn.ZIndex = "Shop", UDim2.new(1, -140, 0.5, -16), 6
	backBtn.TextColor3 = C.AccentGold
	local bStroke = backBtn:FindFirstChildOfClass("UIStroke")
	if bStroke then bStroke.Color, bStroke.Transparency = C.AccentGold, 0.35 end
	backBtn.Visible = onBackToShop ~= nil
	table.insert(conns, backBtn.Activated:Connect(function()
		if onBackToShop then onBackToShop() end
	end))

	local shieldPill = UiTheme.makePanel(body, UDim2.new(1, -6, 0, 28), UDim2.new(), C.SteelDark, 0.14, 99)
	shieldPill.ZIndex = 5
	local shieldStroke = UiTheme.addStroke(shieldPill, C.SlowMoCyan, 1.1, 0.32)
	local shieldLbl = UiTheme.makeLabel(shieldPill, "STREAK SHIELD READY  •  1 missed day forgiven", 11, true, C.SlowMoCyan)
	shieldLbl.Position, shieldLbl.Size, shieldLbl.ZIndex = UDim2.fromOffset(14, 0), UDim2.new(1, -28, 1, 0), 6

	local gridFrame = UiTheme.makePanel(body, UDim2.new(1, -6, 0, 154), UDim2.fromOffset(0, 36), nil, 1)
	gridFrame.ZIndex = 5
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.new(1 / 3, -6, 0.5, -4), UDim2.fromOffset(8, 8), Enum.SortOrder.LayoutOrder, gridFrame

	local cards: { DayCardRefs } = {}
	local ladder = MonetizationConfig.Daily.Ladder
	for _, tier in ladder do
		table.insert(cards, if tier.Day <= 6 then buildSmallDayCard(gridFrame, tier) else buildDay7Card(body, tier))
	end

	local claimBtn = UiTheme.makeButton(drawer, "CLAIM DAY 1 (+$100)", C.CashGreen, UDim2.new(1, 0, 0, 52), 15, 10)
	claimBtn.Name, claimBtn.Position, claimBtn.TextColor3, claimBtn.ZIndex = "ClaimDailyBtn", UDim2.new(0, 0, 1, -52), C.SteelDark, 6
	local claimStroke = claimBtn:FindFirstChildOfClass("UIStroke")
	if claimStroke then claimStroke.Color, claimStroke.Thickness, claimStroke.Transparency = C.CashGreen, 1.5, 0.12 end

	local waitBar = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 52), UDim2.new(0, 0, 1, -52), C.SteelDark, 0.16, 10)
	waitBar.Name, waitBar.Visible, waitBar.ZIndex = "DailyCooldownBar", false, 6
	UiTheme.addStroke(waitBar, C.PanelStroke, 1.2, 0.38)
	local waitLbl = UiTheme.makeLabel(waitBar, "Checking...", 15, true, C.CashGreen)
	waitLbl.Name, waitLbl.Size, waitLbl.TextXAlignment, waitLbl.ZIndex = "NextReward", UDim2.new(1, 0, 0, 28), Enum.TextXAlignment.Center, 7
	local Run = require(Shared.SkyRun)
	local stunt = UiTheme.makeLabel(waitBar, "", 12, true, C.TextMain)
	stunt.Size, stunt.Position, stunt.TextXAlignment, stunt.ZIndex = UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 28), Enum.TextXAlignment.Center, 7

	local canClaimNow = false
	table.insert(conns, claimBtn.Activated:Connect(function() if canClaimNow then onClaim() end end))
	local deadline, nextSync, nextTier = 0, 0, ""
	local function tickCountdown()
		if canClaimNow or deadline == 0 then return end
		local now = os.clock()
		if drawer.Visible then
			waitLbl.Text = nextTier .. "   •   " .. formatCooldown(deadline - now)
			local day = Run.day(workspace:GetServerTimeNow())
			stunt.Text = "World → Air Park   •   " .. Run.course(day).name .. " today   /   " .. Run.course(day + 1).name .. " at 00:00 UTC"
		end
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

		local shields = snapshot.ShieldsAvailable or (if snapshot.GraceAvailable then 1 else 0)
		local life = snapshot.LifetimeStreak or snapshot.CurrentStreak
		local best = snapshot.BestStreak or life
		if shields > 0 then
			shieldLbl.Text = string.format("STREAK: %d DAYS (BEST %d)  •  %d SHIELD(S) READY", life, best, shields)
			shieldLbl.TextColor3 = C.SlowMoCyan
			shieldStroke.Color = C.SlowMoCyan
		else
			shieldLbl.Text = string.format("STREAK: %d DAYS (BEST %d)  •  FINISH DAY 7 FOR +1 SHIELD", life, best)
			shieldLbl.TextColor3 = C.AccentGold
			shieldStroke.Color = C.AccentGold
		end

		for _, refs in cards do applyCardStyle(refs, getDayState(refs.Day, snapshot)) end
		claimBtn.Visible, waitBar.Visible = canClaimNow, not canClaimNow
		if canClaimNow then
			claimBtn.Text = string.format("CLAIM DAY %d (+%s)", tier.Day, formatCash(tier.Cash))
		else
			deadline = if snapshot.SecondsUntilNextClaim > 0 then os.clock() + snapshot.SecondsUntilNextClaim else 0
			nextSync = deadline
			nextTier = string.format("NEXT DAY %d: +%s", tier.Day, formatCash(tier.Cash))
			stunt.Visible = snapshot.TotalClaims > 0
			tickCountdown()
		end
	end

	return { Drawer = drawer, SetOpen = setOpen, UpdateDaily = updateDaily }
end

return DailyRewardPanelView
