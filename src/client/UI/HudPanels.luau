--!strict
-- Modular HUD panel builders used internally by HudController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

export type StuntRowRefs = { Title: TextLabel, Progress: TextLabel, Reward: TextLabel, BarFill: Frame }
export type UnlockGoalRefs = {
	Button: TextButton,
	Stroke: UIStroke,
	Title: TextLabel,
	CostLabel: TextLabel,
	BarFill: Frame,
}
export type TopLeftRefs = {
	CashLabel: TextLabel,
	DummyCountLabel: TextLabel,
	SlowMoBadge: Frame,
	StarLabels: { TextLabel },
	StarImages: { ImageLabel },
}
export type TopRightRefs = {
	UnlockGoal: UnlockGoalRefs,
	StuntRows: { StuntRowRefs },
	ResetStreetBtn: TextButton?,
	ResetLabBtn: TextButton?,
	CleanBtn: TextButton?,
	XRayBtn: TextButton?,
}

local HudPanels = {}

local function addTextConstraint(lbl: TextLabel, minSz: number, maxSz: number)
	lbl.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize, c.MaxTextSize, c.Parent = minSz, maxSz, lbl
end

local function buildUnlockGoalPill(holder: Frame): UnlockGoalRefs
	local pill = Instance.new("TextButton")
	pill.Name = "UnlockGoalPill"
	pill.Size = UDim2.new(1, 0, 0, 30)
	pill.Position = UDim2.fromOffset(0, 148)
	pill.BackgroundColor3 = UiTheme.Colors.PanelLight
	pill.BackgroundTransparency = 0.25
	pill.BorderSizePixel = 0
	pill.AutoButtonColor = true
	pill.Text = ""
	pill.Parent = holder
	UiTheme.addCorner(pill, 7)
	UiTheme.addPadding(pill, 8, 3)

	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.Colors.AccentGold
	stroke.Thickness = 1.2
	stroke.Transparency = 0.45
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill

	local title = UiTheme.makeLabel(pill, "🏆 Unlock: Loading...", 10, true, UiTheme.Colors.AccentGold)
	title.Size = UDim2.new(1, -80, 0, 14)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	addTextConstraint(title, 8, 10)

	local costLbl = UiTheme.makeLabel(pill, "$0 / $0", 10, true, UiTheme.Colors.TextMuted)
	costLbl.AnchorPoint = Vector2.new(1, 0)
	costLbl.Position = UDim2.fromScale(1, 0)
	costLbl.Size = UDim2.fromOffset(76, 14)
	costLbl.TextXAlignment = Enum.TextXAlignment.Right
	costLbl.TextTruncate = Enum.TextTruncate.AtEnd
	addTextConstraint(costLbl, 8, 10)

	local barBg = UiTheme.makePanel(pill, UDim2.new(1, 0, 0, 6), UDim2.fromOffset(0, 17), UiTheme.Colors.PanelBg, 0.05, 3)
	barBg.ClipsDescendants = true
	local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, Color3.new(1, 1, 1), 0, 3)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(UiTheme.Colors.CashGreen, UiTheme.Colors.AccentGold)
	grad.Parent = barFill

	return { Button = pill, Stroke = stroke, Title = title, CostLabel = costLbl, BarFill = barFill }
end

function HudPanels.buildTopLeft(gui: ScreenGui, conns: { RBXScriptConnection }): TopLeftRefs
	local panel = UiTheme.makePanel(gui, UDim2.fromOffset(158, 92), UDim2.fromOffset(12, 10), nil, 1)
	panel.Name = "TopLeftStatus"
	UiTheme.attachResponsiveScale(panel, conns, .8)

	-- ONE unified Sleek Dark Glass Status Card combining Cash + 5 Wanted Stars
	local statusCard = UiTheme.makePanel(panel, UDim2.fromOffset(162, 70), UDim2.fromOffset(0, 0), UiTheme.Colors.PanelBg, 0.14, 13)
	statusCard.Name = "StatusCard"
	UiTheme.applyGlass(statusCard, UiTheme.Colors.CashGreen, { CornerRadius = 13, StrokeThickness = 1.6, SheenPeriod = 5.4 })
	UiTheme.addPadding(statusCard, 10, 5)

	local cashRow = UiTheme.makePanel(statusCard, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 0), nil, 1)
	local cashLabel = UiTheme.makeLabel(cashRow, "$0", 20, true, UiTheme.Colors.CashGreen)
	-- The uploaded Cash asset renders a different object in this place.
	local money = UiTheme.makePanel(cashRow, UDim2.fromOffset(30,20), UDim2.fromOffset(0,5), Color3.fromRGB(21,138,84),0,4)
	money.Name, money.Rotation = "CashStack", -10
	local bill = UiTheme.makePanel(money,UDim2.fromOffset(30,17),UDim2.fromOffset(0,-2),UiTheme.Colors.CashGreen,0,4)
	UiTheme.addStroke(bill,Color3.fromRGB(162,255,195),1,0)
	UiTheme.makePanel(bill,UDim2.fromOffset(7,20),UDim2.fromOffset(12,0),UiTheme.Colors.AccentGold,0,1)
	cashLabel.Position = UDim2.fromOffset(38,0)
	cashLabel.Size = UDim2.new(1,-38,1,0)
	addTextConstraint(cashLabel,13,22)

	-- Keep hidden DummyCountLabel for API compatibility without extra floating box
	local dummyCountLabel = UiTheme.makeLabel(panel, "Dummies: 0", 11, true, UiTheme.Colors.TextMuted)
	dummyCountLabel.Name, dummyCountLabel.Visible = "DummyCountHidden", false

	local starRow = UiTheme.makePanel(statusCard, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 30), nil, 1)
	starRow.Name = "WantedRow"
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 5)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = starRow

	local starLabels: { TextLabel } = {}
	local starImages: { ImageLabel } = {}
	local starIconId = CustomAssetIds.GetIcon("HudIcons", "WantedStar")
	for i = 1, 5 do
		if starIconId then
			local sImg = UiTheme.makeIcon(starRow, starIconId, UDim2.fromOffset(22, 22))
			sImg.Name = "WantedStar" .. tostring(i)
			sImg.ImageColor3 = UiTheme.Colors.StarDim
			sImg.ImageTransparency = 0.55
			starImages[i] = sImg
		else
			local star = UiTheme.makeLabel(starRow, "★", 18, true, UiTheme.Colors.StarDim)
			star.Size = UDim2.fromOffset(22, 22)
			star.TextXAlignment = Enum.TextXAlignment.Center
			starLabels[i] = star
		end
	end

	require(script.Parent.HeatGauge)(statusCard,starRow,conns)
	local slowMoBadge = UiTheme.makePanel(panel, UDim2.fromOffset(158, 22), UDim2.fromOffset(0, 80), UiTheme.Colors.SlowMoCyan, 0, 6)
	slowMoBadge.Visible = false
	local bLbl = UiTheme.makeLabel(slowMoBadge, "SLOW-MO ACTIVE", 11, true, UiTheme.Colors.PanelBg)
	local slowMoIconId = CustomAssetIds.GetIcon("HudIcons", "SlowMoClock")
	if slowMoIconId then
		local smIcon = UiTheme.makeIcon(slowMoBadge, slowMoIconId, UDim2.fromOffset(16, 16), UDim2.new(0, 6, 0.5, 0))
		smIcon.Name, smIcon.AnchorPoint = "SlowMoIcon", Vector2.new(0, 0.5)
		bLbl.Position = UDim2.fromOffset(24, 0)
		bLbl.Size = UDim2.new(1, -36, 1, 0)
		addTextConstraint(bLbl, 8, 11)
	else
		bLbl.Size = UDim2.fromScale(1, 1)
	end
	bLbl.TextXAlignment = Enum.TextXAlignment.Center

	return {
		CashLabel = cashLabel,
		DummyCountLabel = dummyCountLabel,
		SlowMoBadge = slowMoBadge,
		StarLabels = starLabels,
		StarImages = starImages,
	}
end

function HudPanels.buildTopRight(gui: ScreenGui, conns: { RBXScriptConnection }, _cleanEnabled: boolean, _xrayEnabled: boolean?): TopRightRefs
	local holder = UiTheme.makePanel(gui, UDim2.fromOffset(252, 198), UDim2.new(1, -12, 0, 10), nil, 1)
	holder.Name = "TopRightClipboard"
	holder.AnchorPoint = Vector2.new(1, 0)
	UiTheme.attachResponsiveScale(holder, conns)

	-- ONE unified Tasks card combining 3 Stunt Tasks + Next Unlock Goal footer
	local card = UiTheme.makePanel(holder, UDim2.fromOffset(252, 194), UDim2.fromOffset(0, 0), UiTheme.Colors.PanelBg, 0.12, 13)
	UiTheme.applyGlass(card, UiTheme.Colors.AccentGold, { CornerRadius = 13, StrokeThickness = 1.6, SheenPeriod = 6.2 })
	UiTheme.addPadding(card, 10, 8)

	local header = UiTheme.makeLabel(card, "TASKS", 13, true, UiTheme.Colors.AccentGold)
	header.Size = UDim2.new(1, 0, 0, 18)

	local stuntRows: { StuntRowRefs } = {}
	for i = 1, 3 do
		local row = UiTheme.makePanel(card, UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 22 + (i - 1) * 41), UiTheme.Colors.PanelLight, 0.2, 7)
		UiTheme.addPadding(row, 8, 4)

		local title = UiTheme.makeLabel(row, "Loading stunt...", 11, true, UiTheme.Colors.TextMain)
		title.Size = UDim2.new(1, -54, 0, 16)
		title.TextTruncate = Enum.TextTruncate.AtEnd

		local reward = UiTheme.makeLabel(row, "+$0", 11, true, UiTheme.Colors.CashGreen)
		reward.AnchorPoint, reward.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		reward.Size, reward.TextXAlignment = UDim2.fromOffset(50, 16), Enum.TextXAlignment.Right

		local barBg = UiTheme.makePanel(row, UDim2.new(1, -42, 0, 6), UDim2.fromOffset(0, 20), UiTheme.Colors.PanelBg, 0, 3)
		local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, UiTheme.Colors.AccentGold, 0, 3)

		local prog = UiTheme.makeLabel(row, "0/1", 10, false, UiTheme.Colors.TextMuted)
		prog.AnchorPoint, prog.Position = Vector2.new(1, 1), UDim2.fromScale(1, 1)
		prog.Size, prog.TextXAlignment = UDim2.fromOffset(38, 12), Enum.TextXAlignment.Right

		stuntRows[i] = { Title = title, Progress = prog, Reward = reward, BarFill = barFill }
	end

	local unlockGoal = buildUnlockGoalPill(card)

	return {
		UnlockGoal = unlockGoal,
		StuntRows = stuntRows,
		ResetStreetBtn = nil,
		ResetLabBtn = nil,
		CleanBtn = nil,
		XRayBtn = nil,
	}
end

function HudPanels.buildBottomDock(_gui: ScreenGui, _conns: { RBXScriptConnection }, _onSpawn: (Types.NpcArchetype) -> ())
	-- Consolidated: +Ragdoll / +Cop moved into the WORLD hub to keep bottom-center strictly to the 4-icon Weapon Hotbar.
end

function HudPanels.buildToast(gui: ScreenGui, conns: { RBXScriptConnection }): (Frame, TextLabel)
	local banner = UiTheme.makePanel(gui, UDim2.fromOffset(320, 36), UDim2.new(0.5, 0, 0, -48), UiTheme.Colors.ToastReward, 0, 10)
	banner.Name, banner.AnchorPoint, banner.Visible = "ToastBanner", Vector2.new(0.5, 0), false
	UiTheme.addStroke(banner, Color3.fromRGB(255, 255, 255), 1.2, 0.6)
	UiTheme.attachResponsiveScale(banner, conns)

	local lbl = UiTheme.makeLabel(banner, "", 14, true, UiTheme.Colors.TextMain)
	lbl.Size, lbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center
	addTextConstraint(lbl, 9, 14)
	return banner, lbl
end

return HudPanels
