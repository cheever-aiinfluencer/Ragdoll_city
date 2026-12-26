--!strict
-- Modular machined grey-steel & glass HUD panel builders used by HudController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local SteelWidgets = require(script.Parent:WaitForChild("SteelWidgets"))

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
	PrestigeGoal: UnlockGoalRefs?,
	StuntRows: { StuntRowRefs },
	ResetStreetBtn: TextButton?,
	ResetLabBtn: TextButton?,
	CleanBtn: TextButton?,
	XRayBtn: TextButton?,
}

local C = UiTheme.Colors
local HudPanels = {}

local function addTextConstraint(lbl: TextLabel, minSz: number, maxSz: number)
	lbl.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize, c.MaxTextSize, c.Parent = minSz, maxSz, lbl
end

local function hookPlayerTelemetry(
	rankBadge: TextLabel,
	styleLabel: TextLabel,
	hpBar: { Root: Frame, Fill: Frame, SetRatio: (number, Color3?) -> () },
	hpText: TextLabel,
	conns: { RBXScriptConnection }
)
	local player = Players.LocalPlayer
	if not player then return end

	local function refreshRank()
		local xp = tonumber(player:GetAttribute("FighterXp")) or 0
		local rank = FighterMoves.GetRankForXp(xp)
		rankBadge.Text = "RNK " .. tostring(rank.Rank)
		styleLabel.Text = string.upper(rank.Title)
	end
	refreshRank()
	table.insert(conns, player:GetAttributeChangedSignal("FighterXp"):Connect(refreshRank))
	table.insert(conns, player:GetAttributeChangedSignal("FighterRank"):Connect(refreshRank))

	local hpConn: RBXScriptConnection? = nil
	local function bindChar(char: Model)
		if hpConn then hpConn:Disconnect(); hpConn = nil end
		local hum = char:WaitForChild("Humanoid", 6)
		if not hum or not hum:IsA("Humanoid") then return end
		local function syncHp()
			local maxHp = math.max(1, hum.MaxHealth)
			local curHp = math.clamp(hum.Health, 0, maxHp)
			local ratio = curHp / maxHp
			local col = if ratio > 0.5 then C.SlowMoCyan elseif ratio > 0.25 then C.AccentGold else C.AccentRed
			hpBar.SetRatio(ratio, col)
			hpText.Text = string.format("%d/%d", math.ceil(curHp), math.ceil(maxHp))
		end
		syncHp()
		hpConn = hum.HealthChanged:Connect(syncHp)
		table.insert(conns, hpConn)
	end
	table.insert(conns, player.CharacterAdded:Connect(bindChar))
	if player.Character then task.spawn(bindChar, player.Character) end
end

local function buildUnlockGoalPill(holder: Frame): UnlockGoalRefs
	local pill = Instance.new("TextButton")
	pill.Name = "UnlockGoalPill"
	pill.Size = UDim2.new(1, 0, 0, 34)
	pill.Position = UDim2.fromOffset(0, 158)
	pill.BackgroundColor3 = C.PillBg
	pill.BackgroundTransparency = 0.2
	pill.BorderSizePixel = 0
	pill.AutoButtonColor = true
	pill.Text = ""
	pill.ZIndex = 4
	pill.Parent = holder
	UiTheme.addCorner(pill, 8)
	UiTheme.addPadding(pill, 8, 4)

	local stroke = UiTheme.addStroke(pill, C.AccentGold, 1.2, 0.36)

	local title = UiTheme.makeLabel(pill, "NEXT UNLOCK: Loading...", 10, true, C.AccentGold)
	title.Size = UDim2.new(1, -82, 0, 14)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 5
	addTextConstraint(title, 8, 10)

	local costLbl = UiTheme.makeLabel(pill, "$0 / $0", 10, true, C.TextMuted)
	costLbl.AnchorPoint = Vector2.new(1, 0)
	costLbl.Position = UDim2.fromScale(1, 0)
	costLbl.Size = UDim2.fromOffset(78, 14)
	costLbl.TextXAlignment = Enum.TextXAlignment.Right
	costLbl.TextTruncate = Enum.TextTruncate.AtEnd
	costLbl.ZIndex = 5
	addTextConstraint(costLbl, 8, 10)

	local barBg = UiTheme.makePanel(pill, UDim2.new(1, 0, 0, 6), UDim2.fromOffset(0, 19), C.SteelDark, 0.08, 3)
	barBg.ClipsDescendants, barBg.ZIndex = true, 5
	local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, Color3.new(1, 1, 1), 0, 3)
	barFill.ZIndex = 6
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(C.SlowMoCyan, C.AccentGold)
	grad.Parent = barFill

	return { Button = pill, Stroke = stroke, Title = title, CostLabel = costLbl, BarFill = barFill }
end

function HudPanels.buildTopLeft(gui: ScreenGui, conns: { RBXScriptConnection }): TopLeftRefs
	local panel = UiTheme.makePanel(gui, UDim2.fromOffset(244, 144), UDim2.fromOffset(12, 10), nil, 1)
	panel.Name = "TopLeftStatus"
	UiTheme.attachResponsiveScale(panel, conns, 0.72)

	-- Sculpted 3:1 Brushed-Steel Player Plate (660x220 -> 240x80) with sheer glass fallback
	local statusCard = UiTheme.makePanel(panel, UDim2.fromOffset(240, 80), UDim2.fromOffset(0, 0), C.PanelBg, 1, 9)
	statusCard.Name = "StatusCard"
	local heroPlate = SteelWidgets.makeHeroPlate(statusCard, "HudPlayerPlate", 0, Color3.new(1, 1, 1), 0.05)
	if not heroPlate then
		statusCard.BackgroundTransparency = 0.56
		UiTheme.applyGlass(statusCard, C.SlowMoCyan, {
			CornerRadius = 9,
			FrameKind = "None",
			StrokeThickness = 1.0,
			StrokeTransparency = 0.50,
			Transparency = 0.56,
			DiamondGrid = true,
			GridAlpha = 0.89,
			SheenPeriod = 6.2,
			CornerBolts = true,
		})
	end

	-- Left recessed avatar portrait socket + overlapping Rank pill
	local portrait = UiTheme.makePanel(statusCard, UDim2.fromOffset(48, 52), UDim2.fromOffset(11, 12), C.SteelDark, if heroPlate then 0.65 else 0.44, 7)
	portrait.Name, portrait.ZIndex = "AvatarFrame", 4
	if not heroPlate then
		UiTheme.addStroke(portrait, C.SteelBright, 1.0, 0.54)
	end

	local avatarImg = UiTheme.makeIcon(portrait, "", UDim2.fromOffset(44, 44), UDim2.fromOffset(2, 2), 5)
	avatarImg.Name = "AvatarHeadshot"
	UiTheme.addCorner(avatarImg, 5)
	local lp = Players.LocalPlayer
	if lp and lp.UserId > 0 then
		task.spawn(function()
			local ok, thumb = pcall(function()
				return Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok and type(thumb) == "string" and avatarImg.Parent then
				avatarImg.Image = thumb
			end
		end)
	end

	local rankPill = UiTheme.makePanel(portrait, UDim2.fromOffset(44, 14), UDim2.new(0.5, 0, 1, 4), C.SteelDark, 0.12, 4)
	rankPill.AnchorPoint, rankPill.ZIndex = Vector2.new(0.5, 1), 7
	UiTheme.addStroke(rankPill, C.SlowMoCyan, 1, 0.34)
	local rankBadge = UiTheme.makeLabel(rankPill, "RNK 1", 9, true, C.SlowMoCyan)
	rankBadge.Size, rankBadge.TextXAlignment, rankBadge.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 8

	-- Right telemetry column aligned inside HudPlayerPlate cutout: Cash + single-line Style Pill + Segmented HP Bar
	local infoX = 68
	local cashRow = UiTheme.makePanel(statusCard, UDim2.fromOffset(158, 21), UDim2.fromOffset(infoX, 11), nil, 1)
	cashRow.Name, cashRow.ZIndex = "CashRow", 4

	local cashTag = UiTheme.makePanel(cashRow, UDim2.fromOffset(17, 16), UDim2.fromOffset(0, 2), Color3.fromRGB(24, 96, 62), 0.14, 4)
	cashTag.ZIndex = 5
	UiTheme.addStroke(cashTag, C.CashGreen, 1, 0.30)
	local dollarIcon = UiTheme.makeLabel(cashTag, "$", 11, true, C.CashGreen)
	dollarIcon.Size, dollarIcon.TextXAlignment, dollarIcon.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 6

	local cashLabel = UiTheme.makeLabel(cashRow, "$0", 17, true, C.AccentGold)
	cashLabel.Font, cashLabel.Position, cashLabel.Size, cashLabel.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(21, 0), UDim2.fromOffset(62, 21), 5
	addTextConstraint(cashLabel, 11, 18)

	local _, styleLabel = SteelWidgets.makeBadgePill(cashRow, "ROOKIE", C.SlowMoCyan, UDim2.fromOffset(80, 17), UDim2.fromScale(1, 0.5), 5)
	styleLabel.TextScaled = false
	styleLabel.TextSize = 8
	styleLabel.TextWrapped = false
	local stylePill = styleLabel.Parent :: Frame
	stylePill.AnchorPoint = Vector2.new(1, 0.5)

	-- Segmented Cyan Health Bar with crisp readout beneath
	local hpBar = SteelWidgets.makeSegmentedBar(statusCard, 8, C.SlowMoCyan, UDim2.fromOffset(158, 11), UDim2.fromOffset(infoX, 37), 5)
	local hpCaption = UiTheme.makeLabel(statusCard, "VITALITY", 8, true, C.TextMuted)
	hpCaption.Position, hpCaption.Size, hpCaption.ZIndex = UDim2.fromOffset(infoX, 52), UDim2.fromOffset(58, 12), 5
	local hpText = UiTheme.makeLabel(statusCard, "100/100", 9, true, C.TextMain)
	hpText.Position, hpText.Size, hpText.TextXAlignment, hpText.ZIndex = UDim2.fromOffset(infoX + 74, 52), UDim2.fromOffset(72, 12), Enum.TextXAlignment.Right, 5

	hookPlayerTelemetry(rankBadge, styleLabel, hpBar, hpText, conns)

	-- Hidden DummyCountLabel for API compatibility
	local dummyCountLabel = UiTheme.makeLabel(panel, "Dummies: 0", 10, true, C.TextMuted)
	dummyCountLabel.Name, dummyCountLabel.Visible = "DummyCountHidden", false

	-- Steel 9-slice Wanted & Heat Sub-Tray tucked under StatusCard (never stretches HudPlayerPlate!)
	local wantedTray = SteelWidgets.makeGlassCard(panel, UDim2.fromOffset(240, 36), UDim2.fromOffset(0, 82), C.AccentRed, 8)
	wantedTray.Name, wantedTray.Visible, wantedTray.ZIndex = "WantedTray", false, 4

	local starRow = UiTheme.makePanel(wantedTray, UDim2.fromOffset(112, 22), UDim2.fromOffset(8, 7), nil, 1)
	starRow.Name, starRow.ZIndex = "WantedRow", 5
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 4)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = starRow

	local starLabels: { TextLabel } = {}
	local starImages: { ImageLabel } = {}
	local hexPipId = CustomAssetIds.GetIcon("UiFrames", "HudHexPip")
	local starIconId = hexPipId or CustomAssetIds.GetIcon("HudIcons", "WantedStar")
	for i = 1, 5 do
		if hexPipId then
			local pipImg = UiTheme.makeIcon(starRow, hexPipId, UDim2.fromOffset(19, 19), nil, 6)
			pipImg.Name = "WantedHex" .. tostring(i)
			pipImg.ImageColor3 = Color3.fromRGB(72, 84, 102)
			pipImg.ImageTransparency = 0.42
			starImages[i] = pipImg
		else
			local slot = UiTheme.makePanel(starRow, UDim2.fromOffset(18, 18), nil, C.SteelDark, 0.42, 4)
			slot.Name, slot.ZIndex = "StarSlot_" .. tostring(i), 5
			UiTheme.addStroke(slot, C.SteelBright, 1, 0.56)
			if starIconId then
				local sImg = UiTheme.makeIcon(slot, starIconId, UDim2.fromOffset(14, 14), UDim2.fromScale(0.5, 0.5), 6)
				sImg.Name, sImg.AnchorPoint = "WantedStar" .. tostring(i), Vector2.new(0.5, 0.5)
				sImg.ImageColor3 = C.StarDim
				sImg.ImageTransparency = 0.25
				starImages[i] = sImg
			else
				local star = UiTheme.makeLabel(slot, "◆", 13, true, C.StarDim)
				star.Size, star.TextXAlignment, star.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 6
				starLabels[i] = star
			end
		end
	end

	require(script.Parent.HeatGauge)(wantedTray, starRow, conns)

	local slowMoBadge = SteelWidgets.makeBadgePill(panel, "SLOW-MO ACTIVE", C.SlowMoCyan, UDim2.fromOffset(152, 22), UDim2.fromOffset(0, 122), 8)
	slowMoBadge.Name, slowMoBadge.Visible = "SlowMoBadge", false

	return {
		CashLabel = cashLabel,
		DummyCountLabel = dummyCountLabel,
		SlowMoBadge = slowMoBadge,
		StarLabels = starLabels,
		StarImages = starImages,
	}
end

function HudPanels.buildTopRight(gui: ScreenGui, conns: { RBXScriptConnection }, _cleanEnabled: boolean, _xrayEnabled: boolean?): TopRightRefs
	local holder = UiTheme.makePanel(gui, UDim2.fromOffset(268, 252), UDim2.new(1, -12, 0, 10), nil, 1)
	holder.Name = "TopRightClipboard"
	holder.AnchorPoint = Vector2.new(1, 0)
	UiTheme.attachResponsiveScale(holder, conns)

	local card = UiTheme.makePanel(holder, UDim2.fromOffset(268, 248), UDim2.fromOffset(0, 0), C.PanelBg, 0.14, 12)
	UiTheme.applyGlass(card, C.AccentGold, {
		CornerRadius = 12,
		FrameKind = "Modal",
		SliceScale = 0.42,
		StrokeThickness = 1.4,
		SheenPeriod = 6.4,
		CornerBolts = true,
	})
	UiTheme.addPadding(card, 10, 8)

	local headerBar = UiTheme.makePanel(card, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 0), nil, 1)
	headerBar.ZIndex = 4
	UiTheme.makePanel(headerBar, UDim2.fromOffset(3, 14), UDim2.fromOffset(0, 3), C.AccentGold, 0, 2).ZIndex = 5
	local header = UiTheme.makeLabel(headerBar, "CITY STUNT TASKS", 12, true, C.TextMain)
	header.Font, header.Position, header.Size, header.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(8, 0), UDim2.new(1, -10, 1, 0), 5

	local stuntRows: { StuntRowRefs } = {}
	for i = 1, 3 do
		local row = SteelWidgets.makeGlassCard(card, UDim2.new(1, 0, 0, 39), UDim2.fromOffset(0, 26 + (i - 1) * 43), C.PanelStroke, 8)
		row.ZIndex = 4
		UiTheme.addPadding(row, 8, 5)

		local title = UiTheme.makeLabel(row, "Loading stunt...", 11, true, C.TextMain)
		title.Size, title.TextTruncate, title.ZIndex = UDim2.new(1, -56, 0, 15), Enum.TextTruncate.AtEnd, 5

		local reward = UiTheme.makeLabel(row, "+$0", 11, true, C.CashGreen)
		reward.AnchorPoint, reward.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		reward.Size, reward.TextXAlignment, reward.ZIndex = UDim2.fromOffset(52, 15), Enum.TextXAlignment.Right, 5

		local barBg = UiTheme.makePanel(row, UDim2.new(1, -44, 0, 6), UDim2.fromOffset(0, 21), C.SteelDark, 0.1, 3)
		barBg.ClipsDescendants, barBg.ZIndex = true, 5
		local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, C.AccentGold, 0, 3)
		barFill.ZIndex = 6

		local prog = UiTheme.makeLabel(row, "0/1", 9, true, C.TextMuted)
		prog.AnchorPoint, prog.Position = Vector2.new(1, 1), UDim2.fromScale(1, 1)
		prog.Size, prog.TextXAlignment, prog.ZIndex = UDim2.fromOffset(38, 12), Enum.TextXAlignment.Right, 5

		stuntRows[i] = { Title = title, Progress = prog, Reward = reward, BarFill = barFill }
	end

	local unlockGoal = buildUnlockGoalPill(card)

	-- 1-Week Prestige Goal row (Pillar 4: 3-Goals Hierarchy)
	local prestigeGoal = buildUnlockGoalPill(card)
	prestigeGoal.Button.Name = "PrestigeGoalPill"
	prestigeGoal.Button.Position = UDim2.fromOffset(0, 198)
	prestigeGoal.Stroke.Color = C.AccentPurple
	prestigeGoal.Title.Text = "👑 KINGPIN GOAL: Rank 8 Crown"
	prestigeGoal.Title.TextColor3 = C.AccentPurple
	prestigeGoal.CostLabel.Text = "LV.1 / 8"

	return {
		UnlockGoal = unlockGoal,
		PrestigeGoal = prestigeGoal,
		StuntRows = stuntRows,
		ResetStreetBtn = nil,
		ResetLabBtn = nil,
		CleanBtn = nil,
		XRayBtn = nil,
	}
end

function HudPanels.buildBottomDock(_gui: ScreenGui, _conns: { RBXScriptConnection }, _onSpawn: (Types.NpcArchetype) -> ())
end

function HudPanels.buildToast(gui: ScreenGui, conns: { RBXScriptConnection }): (Frame, TextLabel)
	local banner = UiTheme.makePanel(gui, UDim2.fromOffset(330, 36), UDim2.new(0.5, 0, 0, -48), C.PanelBg, 0.12, 10)
	banner.Name, banner.AnchorPoint, banner.Visible = "ToastBanner", Vector2.new(0.5, 0), false
	UiTheme.addStroke(banner, C.SlowMoCyan, 1.3, 0.25)
	UiTheme.attachResponsiveScale(banner, conns)

	local lbl = UiTheme.makeLabel(banner, "", 13, true, C.TextMain)
	lbl.Size, lbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center
	addTextConstraint(lbl, 9, 14)
	return banner, lbl
end

return HudPanels
