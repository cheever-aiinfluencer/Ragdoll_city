--!strict
-- Modular HUD panel builders used internally by HudController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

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
	ResetStreetBtn: TextButton,
	ResetLabBtn: TextButton,
	CleanBtn: TextButton,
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
	pill.Size = UDim2.fromOffset(252, 38)
	pill.Position = UDim2.fromOffset(0, 0)
	pill.BackgroundColor3 = UiTheme.Colors.PanelBg
	pill.BackgroundTransparency = 0.1
	pill.BorderSizePixel = 0
	pill.AutoButtonColor = true
	pill.Text = ""
	pill.Parent = holder
	UiTheme.addCorner(pill, 10)
	UiTheme.addPadding(pill, 10, 5)

	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.Colors.AccentGold
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill

	local title = UiTheme.makeLabel(pill, "🏆 Unlock: Loading...", 11, true, UiTheme.Colors.AccentGold)
	title.Size = UDim2.new(1, -86, 0, 17)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	addTextConstraint(title, 9, 11)

	local costLbl = UiTheme.makeLabel(pill, "$0 / $0", 10, true, UiTheme.Colors.TextMuted)
	costLbl.AnchorPoint = Vector2.new(1, 0)
	costLbl.Position = UDim2.fromScale(1, 0)
	costLbl.Size = UDim2.fromOffset(82, 17)
	costLbl.TextXAlignment = Enum.TextXAlignment.Right
	costLbl.TextTruncate = Enum.TextTruncate.AtEnd
	addTextConstraint(costLbl, 8, 11)

	local barBg = UiTheme.makePanel(pill, UDim2.new(1, 0, 0, 7), UDim2.fromOffset(0, 20), UiTheme.Colors.PanelLight, 0.1, 4)
	barBg.ClipsDescendants = true
	local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, Color3.new(1, 1, 1), 0, 4)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(UiTheme.Colors.CashGreen, UiTheme.Colors.AccentGold)
	grad.Parent = barFill

	return { Button = pill, Stroke = stroke, Title = title, CostLabel = costLbl, BarFill = barFill }
end

function HudPanels.buildTopLeft(gui: ScreenGui, conns: { RBXScriptConnection }): TopLeftRefs
	local panel = UiTheme.makePanel(gui, UDim2.fromOffset(244, 96), UDim2.fromOffset(12, 10), nil, 1)
	panel.Name = "TopLeftStatus"
	UiTheme.attachResponsiveScale(panel, conns)

	local cashPill = UiTheme.makePanel(panel, UDim2.fromOffset(132, 34), nil, UiTheme.Colors.PanelBg, 0.12, 10)
	UiTheme.addStroke(cashPill, UiTheme.Colors.CashGreen, 1.5, 0.25)
	UiTheme.addPadding(cashPill, 12, 0)
	local cashLabel = UiTheme.makeLabel(cashPill, "$0", 20, true, UiTheme.Colors.CashGreen)
	local cashIconId = CustomAssetIds.GetIcon("HudIcons", "Cash")
	if cashIconId then
		local cIcon = UiTheme.makeIcon(cashPill, cashIconId, UDim2.fromOffset(22, 22), UDim2.new(0, -4, 0.5, 0))
		cIcon.Name, cIcon.AnchorPoint = "CashIcon", Vector2.new(0, 0.5)
		cashLabel.Position = UDim2.fromOffset(22, 0)
		cashLabel.Size = UDim2.new(1, -22, 1, 0)
		addTextConstraint(cashLabel, 13, 20)
	else
		cashLabel.Size = UDim2.fromScale(1, 1)
	end

	local dummyPill = UiTheme.makePill(panel, UDim2.fromOffset(0, 26), UDim2.fromOffset(138, 4), 12, 4)
	dummyPill.Name = "DummyCountPill"
	dummyPill.AutomaticSize = Enum.AutomaticSize.X
	local dummyCountLabel = UiTheme.makeLabel(dummyPill, "Dummies: 0", 12, true, Color3.fromRGB(234, 240, 250))
	dummyCountLabel.Size = UDim2.fromOffset(0, 18)
	dummyCountLabel.AutomaticSize = Enum.AutomaticSize.X
	dummyCountLabel.TextWrapped = false
	dummyCountLabel.TextXAlignment = Enum.TextXAlignment.Center

	local starRow = UiTheme.makePanel(panel, UDim2.fromOffset(146, 24), UDim2.fromOffset(0, 40), UiTheme.Colors.PanelBg, 0.2, 8)
	UiTheme.addStroke(starRow, Color3.fromRGB(255, 255, 255), 1, 0.84)
	UiTheme.addPadding(starRow, 8, 0)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 4)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = starRow

	local starLabels: { TextLabel } = {}
	local starImages: { ImageLabel } = {}
	local starIconId = CustomAssetIds.GetIcon("HudIcons", "WantedStar")
	for i = 1, 5 do
		if starIconId then
			local sImg = UiTheme.makeIcon(starRow, starIconId, UDim2.fromOffset(20, 20))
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

	local slowMoBadge = UiTheme.makePanel(panel, UDim2.fromOffset(132, 22), UDim2.fromOffset(0, 70), UiTheme.Colors.SlowMoCyan, 0, 6)
	slowMoBadge.Visible = false
	local bLbl = UiTheme.makeLabel(slowMoBadge, "SLOW-MO ACTIVE", 11, true, UiTheme.Colors.PanelBg)
	local slowMoIconId = CustomAssetIds.GetIcon("HudIcons", "SlowMoClock")
	if slowMoIconId then
		local smIcon = UiTheme.makeIcon(slowMoBadge, slowMoIconId, UDim2.fromOffset(16, 16), UDim2.new(0, 4, 0.5, 0))
		smIcon.Name, smIcon.AnchorPoint = "SlowMoIcon", Vector2.new(0, 0.5)
		bLbl.Position = UDim2.fromOffset(22, 0)
		bLbl.Size = UDim2.new(1, -24, 1, 0)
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

function HudPanels.buildTopRight(gui: ScreenGui, conns: { RBXScriptConnection }, cleanEnabled: boolean, _xrayEnabled: boolean?): TopRightRefs
	local holder = UiTheme.makePanel(gui, UDim2.fromOffset(252, 246), UDim2.new(1, -12, 0, 10), nil, 1)
	holder.Name = "TopRightClipboard"
	holder.AnchorPoint = Vector2.new(1, 0)
	UiTheme.attachResponsiveScale(holder, conns)

	local unlockGoal = buildUnlockGoalPill(holder)

	local card = UiTheme.makePanel(holder, UDim2.fromOffset(252, 162), UDim2.fromOffset(0, 42), UiTheme.Colors.PanelBg, 0.1, 12)
	UiTheme.addStroke(card, UiTheme.Colors.AccentGold, 1.5, 0.35)
	UiTheme.addPadding(card, 10, 8)

	local header = UiTheme.makeLabel(card, "STUNT CLIPBOARD", 13, true, UiTheme.Colors.AccentGold)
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

	local utilRow = UiTheme.makePanel(holder, UDim2.fromOffset(252, 32), UDim2.fromOffset(0, 210), nil, 1)
	local utilList = Instance.new("UIListLayout")
	utilList.FillDirection, utilList.Padding, utilList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), utilRow

	return {
		UnlockGoal = unlockGoal,
		StuntRows = stuntRows,
		ResetStreetBtn = UiTheme.makeButton(utilRow, "Reset Street", UiTheme.Colors.PanelLight, UDim2.fromOffset(80, 30), 11),
		ResetLabBtn = UiTheme.makeButton(utilRow, "Reset Lab", UiTheme.Colors.PanelLight, UDim2.fromOffset(72, 30), 11),
		CleanBtn = UiTheme.makeButton(
			utilRow,
			if cleanEnabled then "Clean: ON" else "Clean: OFF",
			if cleanEnabled then UiTheme.Colors.CashGreen else UiTheme.Colors.AccentBlue,
			UDim2.fromOffset(88, 30),
			11
		),
		XRayBtn = nil,
	}
end

function HudPanels.buildBottomDock(gui: ScreenGui, conns: { RBXScriptConnection }, onSpawn: (Types.NpcArchetype) -> ())
	local dock = UiTheme.makePanel(gui, UDim2.fromOffset(370, 62), UDim2.new(0.5, 0, 1, -10), nil, 1)
	dock.Name, dock.AnchorPoint = "BottomDock", Vector2.new(0.5, 1)
	UiTheme.attachResponsiveScale(dock, conns)

	local spawnBar = UiTheme.makePanel(dock, UDim2.fromOffset(244, 36), UDim2.fromScale(0.5, 0), UiTheme.Colors.PanelBg, 0.14, 10)
	spawnBar.AnchorPoint = Vector2.new(0.5, 0)
	UiTheme.addStroke(spawnBar, UiTheme.Colors.PanelStroke, 1.2, 0.3)
	UiTheme.addPadding(spawnBar, 6, 4)

	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment, row.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	row.Padding, row.Parent = UDim.new(0, 8), spawnBar

	local nextCitizenHothead = false
	local ragdollBtn = UiTheme.makeButton(spawnBar, "+ Ragdoll", UiTheme.Colors.CashGreen, UDim2.fromOffset(114, 28), 12)
	UiTheme.attachButtonIcon(ragdollBtn, CustomAssetIds.GetIcon("HudIcons", "SpawnRagdoll"), 18)
	table.insert(conns, ragdollBtn.Activated:Connect(function()
		nextCitizenHothead = not nextCitizenHothead
		local arch: Types.NpcArchetype = if nextCitizenHothead then "Hothead" else "Coward"
		onSpawn(arch)
	end))

	local copBtn = UiTheme.makeButton(spawnBar, "+ Cop", UiTheme.Colors.AccentBlue, UDim2.fromOffset(104, 28), 12)
	UiTheme.attachButtonIcon(copBtn, CustomAssetIds.GetIcon("HudIcons", "PoliceBadge"), 18)
	table.insert(conns, copBtn.Activated:Connect(function()
		onSpawn("Cop")
	end))

	local legendPill = UiTheme.makePill(dock, UDim2.fromOffset(0, 20), UDim2.new(0.5, 0, 0, 41), 12, 2)
	legendPill.Name, legendPill.AnchorPoint = "ControlsLegendPill", Vector2.new(0.5, 0)
	legendPill.AutomaticSize, legendPill.Visible = Enum.AutomaticSize.X, not UserInputService.TouchEnabled

	local legend = UiTheme.makeLabel(legendPill, "LMB/F Punch | Q Shove | RMB/G Grab | E Taunt | T Slow-Mo", 11, false, Color3.fromRGB(220, 228, 242))
	legend.Size, legend.AutomaticSize = UDim2.fromOffset(0, 16), Enum.AutomaticSize.X
	legend.TextWrapped, legend.TextXAlignment = false, Enum.TextXAlignment.Center
end

function HudPanels.buildToast(gui: ScreenGui, conns: { RBXScriptConnection }): (Frame, TextLabel)
	local banner = UiTheme.makePanel(gui, UDim2.fromOffset(320, 36), UDim2.new(0.5, 0, 0, -48), UiTheme.Colors.ToastReward, 0, 10)
	banner.Name, banner.AnchorPoint, banner.Visible = "ToastBanner", Vector2.new(0.5, 0), false
	UiTheme.addStroke(banner, Color3.fromRGB(255, 255, 255), 1.2, 0.6)
	UiTheme.attachResponsiveScale(banner, conns)

	local lbl = UiTheme.makeLabel(banner, "", 13, true, UiTheme.Colors.TextMain)
	lbl.Size, lbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center
	return banner, lbl
end

return HudPanels
