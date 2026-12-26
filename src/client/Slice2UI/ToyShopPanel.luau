--!strict
-- Machined Grey-Steel & Glass Arsenal modal (framed weapon tiles + stat bars) and Unified 1-8 Bottom Combat Dock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets"))

export type ToySpec = {
	Name: string, Category: string, Kind: string, Cost: number, Tier: number,
	Cooldown: number, Range: number, Damage: number, Impulse: number, Color: Color3, Desc: string,
}
export type ToyCardRefs = {
	ToyId: string, Category: string, Root: Frame, Stroke: UIStroke,
	ActionBtn: TextButton, ActionLabel: TextLabel, ProgressFill: Frame,
}
export type QuickSlotRefs = {
	Index: number, Button: TextButton, Stroke: UIStroke, Accent: Frame, KeyLabel: TextLabel, NameLabel: TextLabel, IconImage: ImageLabel,
}
export type ToyboxUiRefs = {
	ToysToggleBtn: TextButton, SpawnCarBtn: TextButton, GarageBtn: TextButton, Modal: Frame, QuickBar: Frame, CloseBtn: TextButton,
	CashLabel: TextLabel, UnlockedLabel: TextLabel, Tabs: { [string]: TextButton }, Cards: { [string]: ToyCardRefs },
	QuickSlots: { QuickSlotRefs }, ActiveToyName: TextLabel, ActiveToyKind: TextLabel,
	TrialBadge: TextLabel, UseToyBtn: TextButton, FirstFocus: GuiObject,
}

local C = UiTheme.Colors
local CATEGORIES = table.freeze({ "All", "Melee", "Guns", "Throwables", "Experimental", "Gadgets" })
local CATEGORY_COLORS: { [string]: Color3 } = table.freeze({
	Melee = C.AccentOrange, Guns = C.AccentBlue, Throwables = C.AccentRed, Experimental = C.AccentPurple, Gadgets = C.SlowMoCyan,
})
local TIERS: { [number]: { Text: string, Color: Color3 } } = table.freeze({
	[1] = { Text = "STARTER", Color = C.CashGreen }, [2] = { Text = "TIER 2", Color = C.AccentBlue },
	[3] = { Text = "TIER 3", Color = C.AccentPurple }, [4] = { Text = "TIER 4", Color = C.AccentGold },
})

local ToyShopPanel = {}
ToyShopPanel.Categories = CATEGORIES
ToyShopPanel.CategoryColors = CATEGORY_COLORS

local function clampText(lbl: TextLabel | TextButton, minSz: number, maxSz: number)
	lbl.TextScaled, lbl.TextTruncate = true, Enum.TextTruncate.AtEnd
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize, tc.MaxTextSize, tc.Parent = minSz, maxSz, lbl
end

local function makeBox(parent: Instance, sz: UDim2, pos: UDim2, col: Color3, rot: number?, r: number?): Frame
	local f = Instance.new("Frame")
	f.Size, f.Position, f.BackgroundColor3, f.BorderSizePixel = sz, pos, col, 0
	if rot then f.Rotation = rot end
	if r then UiTheme.addCorner(f, r) end
	f.Parent = parent
	return f
end

local function makeText(parent: Instance, text: string, sz: UDim2, pos: UDim2, minS: number, maxS: number, bold: boolean, col: Color3, center: boolean?): TextLabel
	local lbl = UiTheme.makeLabel(parent, text, maxS, bold, col)
	lbl.Size, lbl.Position = sz, pos
	if center then lbl.TextXAlignment = Enum.TextXAlignment.Center end
	clampText(lbl, minS, maxS)
	return lbl
end

local function makeTag(parent: Instance, text: string, sz: UDim2, pos: UDim2, minS: number, maxS: number, bg: Color3, fg: Color3, r: number): TextLabel
	local lbl = makeText(parent, text, sz, pos, minS, maxS, true, fg, true)
	lbl.BackgroundTransparency, lbl.BackgroundColor3 = 0, bg
	UiTheme.addCorner(lbl, r)
	return lbl
end

local function buildIconBadge(parent: Frame, toyId: string, spec: ToySpec)
	local tint = CATEGORY_COLORS[spec.Category] or C.SlowMoCyan
	-- Machined recessed dark-glass weapon showcase well with subtle accent aura
	local swatch = UiTheme.makePanel(parent, UDim2.fromOffset(78, 78), UDim2.fromOffset(10, 10), C.SteelDark, 0.08, 10)
	swatch.ZIndex = 3
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, tint:Lerp(Color3.fromRGB(32, 40, 52), 0.72)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(16, 21, 28)),
		ColorSequenceKeypoint.new(1, tint:Lerp(Color3.fromRGB(14, 19, 26), 0.78)),
	})
	gradient.Rotation, gradient.Parent = 135, swatch
	UiTheme.addStroke(swatch, tint, 1.3, 0.35)

	local glow = UiTheme.makePanel(swatch, UDim2.fromOffset(54, 54), UDim2.fromScale(0.5, 0.5), tint, 0.84, 99)
	glow.AnchorPoint, glow.ZIndex = Vector2.new(0.5, 0.5), 4

	local customIcon = CustomAssetIds.GetIcon("Weapons", toyId)
	if customIcon then
		local img = UiTheme.makeIcon(swatch, customIcon, UDim2.fromOffset(70, 70), UDim2.fromScale(0.5, 0.5), 5)
		img.Name, img.AnchorPoint = "WeaponIcon", Vector2.new(0.5, 0.5)
		return
	end
	local badge = UiTheme.makePanel(swatch, UDim2.fromOffset(38, 38), UDim2.fromOffset(2, 2), nil, 1)
	badge.ZIndex = 5
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = 1.9, badge
	if spec.Category == "Melee" then
		makeBox(badge, UDim2.fromOffset(22, 6), UDim2.fromOffset(8, 16), spec.Color, -38, 3)
		makeBox(badge, UDim2.fromOffset(8, 4), UDim2.fromOffset(6, 24), C.TextMain, -38, 2)
	elseif spec.Category == "Guns" then
		makeBox(badge, UDim2.fromOffset(22, 7), UDim2.fromOffset(8, 12), spec.Color, 0, 2)
		makeBox(badge, UDim2.fromOffset(7, 11), UDim2.fromOffset(10, 18), C.TextMuted, 12, 2)
		makeBox(badge, UDim2.fromOffset(4, 3), UDim2.fromOffset(28, 14), C.AccentGold, 0, 1)
	elseif spec.Category == "Throwables" then
		makeBox(badge, UDim2.fromOffset(18, 18), UDim2.fromOffset(10, 13), spec.Color, 0, 9)
		makeBox(badge, UDim2.fromOffset(8, 5), UDim2.fromOffset(15, 7), C.AccentGold, 0, 2)
	elseif spec.Category == "Experimental" then
		makeBox(badge, UDim2.fromOffset(16, 16), UDim2.fromOffset(11, 11), spec.Color, 45, 3)
		makeBox(badge, UDim2.fromOffset(8, 8), UDim2.fromOffset(15, 15), C.TextMain, 45, 4)
	else
		makeBox(badge, UDim2.fromOffset(20, 4), UDim2.fromOffset(9, 11), spec.Color, 0, 2)
		makeBox(badge, UDim2.fromOffset(20, 4), UDim2.fromOffset(9, 23), spec.Color, 0, 2)
		makeBox(badge, UDim2.fromOffset(10, 10), UDim2.fromOffset(14, 14), C.TextMain, 0, 5)
	end
end

local function buildCard(gridHost: ScrollingFrame, toyId: string, idx: number, spec: ToySpec): ToyCardRefs
	local tint = CATEGORY_COLORS[spec.Category] or C.SlowMoCyan
	local card, stroke = SteelWidgets.makeGlassCard(gridHost, UDim2.fromOffset(228, 182), nil, C.PanelStroke, 11)
	card.Name, card.LayoutOrder, card.ZIndex = toyId, idx, 2

	-- Subtle top category accent bar
	local topTrim = makeBox(card, UDim2.new(1, -24, 0, 2), UDim2.fromOffset(12, 0), tint, 0, 2)
	topTrim.BackgroundTransparency, topTrim.ZIndex = 0.25, 3

	buildIconBadge(card, toyId, spec)

	local tInfo = TIERS[spec.Tier] or TIERS[1]
	SteelWidgets.makeBadgePill(card, tInfo.Text, tInfo.Color, UDim2.fromOffset(62, 18), UDim2.fromOffset(96, 10), 4)

	local name = makeText(card, string.upper(spec.Name), UDim2.new(1, -106, 0, 26), UDim2.fromOffset(96, 30), 10, 16, true, C.TextMain)
	name.Font, name.ZIndex = Enum.Font.GothamBlack, 4

	-- Crisp visual DMG + RNG stat bars instead of raw text
	SteelWidgets.makeStatMeter(card, "DMG", tostring(spec.Damage), math.clamp(spec.Damage / 85, 0.06, 1), C.AccentRed, UDim2.new(1, -106, 0, 13), UDim2.fromOffset(96, 58), 4)
	SteelWidgets.makeStatMeter(card, "RNG", tostring(spec.Range), math.clamp(spec.Range / 140, 0.08, 1), C.SlowMoCyan, UDim2.new(1, -106, 0, 13), UDim2.fromOffset(96, 73), 4)

	local desc = makeText(card, spec.Desc, UDim2.new(1, -20, 0, 32), UDim2.fromOffset(10, 96), 9, 12, false, C.TextMuted)
	desc.TextWrapped, desc.ZIndex = true, 4

	local btn = UiTheme.makeButton(card, "", C.PillBg, UDim2.new(1, -20, 0, 36), 13, 8)
	btn.Position, btn.ClipsDescendants, btn.ZIndex = UDim2.new(0, 10, 1, -46), true, 4
	local fill = makeBox(btn, UDim2.fromScale(0, 1), UDim2.new(), C.AccentGold, 0, 6)
	fill.BackgroundTransparency, fill.ZIndex, fill.Visible = 0.62, 5, false
	local actionLbl = makeText(btn, "$" .. tostring(spec.Cost), UDim2.fromScale(1, 1), UDim2.new(), 11, 15, true, C.TextMain, true)
	actionLbl.ZIndex, actionLbl.Font = 6, Enum.Font.GothamBlack

	return { ToyId = toyId, Category = spec.Category, Root = card, Stroke = stroke, ActionBtn = btn, ActionLabel = actionLbl, ProgressFill = fill }
end

function ToyShopPanel.build(gui: ScreenGui, conns: { RBXScriptConnection }, modalHost: ScreenGui?): ToyboxUiRefs
	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "ArsenalToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, conns)
	local toysBtn = UiTheme.makeIconTile(dockAnchor, "ArsenalDockBtn", CustomAssetIds.GetIcon("HudIcons", "ArsenalBag"), C.SlowMoCyan, 66, "B", "ARSENAL", "ARSENAL")
	toysBtn.Position = UDim2.fromOffset(0, 0)

	local modal = UiTheme.makePanel(modalHost or gui, UDim2.fromOffset(756, 488), UDim2.fromScale(0.5, 0.48), C.PanelBg, 0.1, 14)
	modal.Name, modal.AnchorPoint, modal.Visible, modal.SelectionGroup, modal.ZIndex = "ArsenalModal", Vector2.new(0.5, 0.5), false, true, 20
	modal.SelectionBehaviorUp, modal.SelectionBehaviorDown = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	modal.SelectionBehaviorLeft, modal.SelectionBehaviorRight = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	UiTheme.applyGlass(modal, C.SlowMoCyan, {
		CornerRadius = 14,
		FrameKind = "Modal",
		SliceScale = 0.52,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 7.0,
		TintBottom = false,
		CornerBolts = true,
	})
	UiTheme.attachResponsiveScale(modal, conns)

	-- Machined header strip
	local header = UiTheme.makePanel(modal, UDim2.new(1, -24, 0, 48), UDim2.fromOffset(12, 10), C.SteelDark, 0.25, 10)
	header.ZIndex = 22
	UiTheme.addStroke(header, C.PanelStroke, 1, 0.46)
	makeBox(header, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), C.SlowMoCyan, 0, 2).ZIndex = 23

	local bag = CustomAssetIds.GetIcon("HudIcons", "ArsenalBag")
	if bag then UiTheme.makeIcon(header, bag, UDim2.fromOffset(30, 30), UDim2.fromOffset(16, 9), 23) end
	local unlockedLbl = makeText(header, "ARSENAL · 4/21", UDim2.fromOffset(176, 32), UDim2.fromOffset(52, 8), 14, 20, true, C.TextMain)
	unlockedLbl.Name, unlockedLbl.Font, unlockedLbl.ZIndex = "ArsenalCount", Enum.Font.GothamBlack, 23

	local garageBtn = UiTheme.makeButton(header, "GARAGE [N]", Color3.fromRGB(36, 44, 56), UDim2.fromOffset(126, 34), 12, 8)
	garageBtn.Name, garageBtn.Position, garageBtn.TextColor3, garageBtn.ZIndex = "ArsenalGarageBtn", UDim2.fromOffset(240, 7), C.AccentGold, 23
	local gStroke = garageBtn:FindFirstChildOfClass("UIStroke")
	if gStroke then gStroke.Color, gStroke.Transparency = C.AccentGold, 0.35 end
	UiTheme.attachButtonIcon(garageBtn, CustomAssetIds.GetIcon("HudIcons", "GarageKey"), 18)

	local carBtn = UiTheme.makeButton(header, "+ CALL CAR", Color3.fromRGB(36, 44, 56), UDim2.fromOffset(102, 34), 12, 8)
	carBtn.Name, carBtn.Position, carBtn.TextColor3, carBtn.ZIndex = "SpawnCarModalBtn", UDim2.fromOffset(374, 7), C.AccentOrange, 23
	local cStroke = carBtn:FindFirstChildOfClass("UIStroke")
	if cStroke then cStroke.Color, cStroke.Transparency = C.AccentOrange, 0.35 end

	local cashPill = UiTheme.makePill(header, UDim2.fromOffset(118, 34), UDim2.new(1, -166, 0, 7), 8, 2)
	cashPill.ZIndex = 23
	local cashLbl = makeText(cashPill, "$0", UDim2.fromScale(1, 1), UDim2.new(), 12, 18, true, C.AccentGold, true)
	cashLbl.Font, cashLbl.ZIndex = Enum.Font.GothamBlack, 24

	local closeBtn = UiTheme.makeButton(header, "×", Color3.fromRGB(48, 32, 40), UDim2.fromOffset(36, 34), 20, 8)
	closeBtn.Position, closeBtn.TextColor3, closeBtn.ZIndex = UDim2.new(1, -42, 0, 7), C.AccentRed, 23
	local xStroke = closeBtn:FindFirstChildOfClass("UIStroke")
	if xStroke then xStroke.Color, xStroke.Transparency = C.AccentRed, 0.35 end

	local tabRow = UiTheme.makePanel(modal, UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 66), C.SteelDark, 0.32, 8)
	tabRow.ZIndex = 22
	UiTheme.addPadding(tabRow, 3, 3)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection, tabLayout.Padding, tabLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 5), Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	local tabs: { [string]: TextButton } = {}
	for i, cat in CATEGORIES do
		local tBtn = UiTheme.makeButton(tabRow, if cat == "Experimental" then "EXOTIC" else string.upper(cat), C.PanelLight, UDim2.new(1 / #CATEGORIES, -4, 1, 0), 11, 6)
		tBtn.LayoutOrder, tBtn.ZIndex = i, 23
		clampText(tBtn, 9, 13)
		tabs[cat] = tBtn
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel = "CardGrid", 1, 0
	scroll.Position, scroll.Size, scroll.ZIndex = UDim2.fromOffset(12, 106), UDim2.new(1, -24, 1, -116), 22
	scroll.CanvasSize, scroll.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	scroll.ScrollBarThickness, scroll.ScrollBarImageColor3, scroll.Parent = 5, C.SlowMoCyan, modal
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.fromOffset(10, 10), Enum.SortOrder.LayoutOrder, scroll

	local function columns()
		grid.CellSize = if gui.AbsoluteSize.X < 900 or gui.AbsoluteSize.Y < 480 then UDim2.fromOffset(348, 182) else UDim2.fromOffset(230, 182)
	end
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(columns))
	columns()

	local cards: { [string]: ToyCardRefs } = {}
	local catalog = GameConfig.Toys.Catalog :: { [string]: ToySpec }
	for idx, toyId in GameConfig.Toys.Order do
		local spec = catalog[toyId]
		if spec then cards[toyId] = buildCard(scroll, toyId, idx, spec) end
	end
	-- Freeze the order for this visit so the item never moves under a second tap.
	local crowbar = cards.Crowbar.Root
	local normalOrder = crowbar.LayoutOrder
	table.insert(conns, modal:GetPropertyChangedSignal("Visible"):Connect(function()
		local guided = modal.Visible and game.Players.LocalPlayer:GetAttribute("CityIntroStep") == 2
		crowbar.LayoutOrder = if guided then 0 else normalOrder
		if guided then scroll.CanvasPosition = Vector2.zero end
	end))

	-- Sculpted 6.04:1 Machined Steel Bottom Combat Dock (1160x192 -> 556x92) with sheer glass fallback
	local quickBar = UiTheme.makePanel(gui, UDim2.fromOffset(556, 92), UDim2.new(0.5, 0, 1, -10), C.PanelBg, 1, 10)
	quickBar.Name, quickBar.AnchorPoint = "QuickSlotBar", Vector2.new(0.5, 1)
	local dockPlate = SteelWidgets.makeHeroPlate(quickBar, "HudCombatDockPlate", 0, Color3.new(1, 1, 1), 0.06)
	if not dockPlate then
		quickBar.Size = UDim2.fromOffset(540, 74)
		quickBar.BackgroundTransparency = 0.72
		UiTheme.applyGlass(quickBar, C.SlowMoCyan, {
			CornerRadius = 10,
			FrameKind = "None",
			StrokeThickness = 1.0,
			StrokeTransparency = 0.64,
			Transparency = 0.76,
			DiamondGrid = true,
			GridAlpha = 0.93,
			SheenPeriod = 6.8,
			CornerBolts = true,
		})
	end
	UiTheme.attachResponsiveScale(quickBar, conns, 0.68)

	-- Stance / Equipped Weapon pill nested cleanly inside HudCombatDockPlate's raised center hood
	local stanceBar = UiTheme.makePanel(
		quickBar,
		UDim2.fromOffset(if dockPlate then 192 else 206, if dockPlate then 16 else 20),
		UDim2.new(0.5, 0, 0, if dockPlate then 6 else -24),
		C.PillBg,
		if dockPlate then 1 else 0.56,
		7
	)
	stanceBar.AnchorPoint, stanceBar.ZIndex = Vector2.new(0.5, 0), 6
	if not dockPlate then
		UiTheme.addStroke(stanceBar, C.SteelBright, 1.0, 0.56)
	end

	local activeKind = makeTag(stanceBar, "GADGET", UDim2.fromOffset(56, 12), UDim2.fromOffset(4, 2), 7, 8, C.SlowMoCyan, C.SteelDark, 4)
	activeKind.ZIndex = 7
	local activeName = makeText(stanceBar, "Lanyard Rope", UDim2.new(1, -66, 1, 0), UDim2.fromOffset(64, 0), 8, 10, true, C.TextMain)
	activeName.Font, activeName.ZIndex = Enum.Font.GothamBlack, 7
	local trialBadge = makeTag(quickBar, "TRIAL 45s", UDim2.fromOffset(66, 18), UDim2.new(0.5, 114, 0, if dockPlate then 3 else -23), 8, 9, C.AccentPurple, C.TextMain, 6)
	trialBadge.Visible, trialBadge.ZIndex = false, 7
	local useBtn = UiTheme.makeButton(quickBar, "FIRE", C.CashGreen, UDim2.fromOffset(62, 18), 10, 5)
	useBtn.Position, useBtn.Visible = UDim2.fromOffset(204, -21), false
	clampText(useBtn, 8, 10)

	local slotY = if dockPlate then 25 else 7
	local slotPadX = if dockPlate then 18 else 10
	local slotsRow = UiTheme.makePanel(quickBar, UDim2.fromOffset(250, 58), UDim2.fromOffset(slotPadX, slotY), C.PanelBg, 1, 0)
	slotsRow.ZIndex = 4
	local slotLayout = Instance.new("UIListLayout")
	slotLayout.FillDirection, slotLayout.Padding, slotLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	slotLayout.HorizontalAlignment, slotLayout.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	slotLayout.Parent = slotsRow

	local divider = makeBox(quickBar, UDim2.fromOffset(1, 46), UDim2.new(0.5, 0, 0, slotY + 6), C.SlowMoCyan, 0, 1)
	divider.Name, divider.BackgroundTransparency, divider.ZIndex = "HotbarDivider", 0.35, 4
	local divGrad = Instance.new("UIGradient")
	divGrad.Rotation = 90
	divGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.12),
		NumberSequenceKeypoint.new(0.75, 0.12), NumberSequenceKeypoint.new(1, 1),
	})
	divGrad.Parent = divider

	local fighterHost = UiTheme.makePanel(quickBar, UDim2.fromOffset(250, 58), UDim2.new(1, -(250 + slotPadX), 0, slotY), C.PanelBg, 1, 0)
	fighterHost.Name, fighterHost.ZIndex = "UnifiedFighterSlots", 4
	local fLayout = Instance.new("UIListLayout")
	fLayout.FillDirection, fLayout.Padding, fLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	fLayout.HorizontalAlignment, fLayout.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	fLayout.Parent = fighterHost

	local quickSlots: { QuickSlotRefs } = {}
	for i = 1, 4 do
		local sBtn = UiTheme.makeButton(slotsRow, "", C.SteelDark, UDim2.fromOffset(57, 56), 11, 7)
		sBtn.LayoutOrder, sBtn.ClipsDescendants, sBtn.ZIndex = i, true, 5
		local slotStroke = SteelWidgets.skinSteelSlot(sBtn, C.SteelBright, 0.34, 0.62)
		local accent = makeBox(sBtn, UDim2.new(1, -16, 0, 2), UDim2.new(0, 8, 1, -3), C.SlowMoCyan, 0, 2)
		accent.ZIndex = 6
		local keyLbl = SteelWidgets.makeKeycap(sBtn, tostring(i), C.SteelBright, UDim2.fromOffset(3, 3), 8)
		local iconImg = UiTheme.makeIcon(sBtn, "", UDim2.fromOffset(38, 38), UDim2.new(0.5, 0, 0.5, 4), 6)
		iconImg.Name, iconImg.AnchorPoint, iconImg.Visible = "WeaponIcon", Vector2.new(0.5, 0.5), false
		local nmLbl = makeText(sBtn, "---", UDim2.new(1, -10, 0, 28), UDim2.fromOffset(5, 20), 8, 9, true, C.TextMain, true)
		nmLbl.TextWrapped, nmLbl.ZIndex = true, 6
		table.insert(quickSlots, {
			Index = i, Button = sBtn, Stroke = slotStroke,
			Accent = accent, KeyLabel = keyLbl, NameLabel = nmLbl, IconImage = iconImg,
		})
	end

	return {
		ToysToggleBtn = toysBtn, SpawnCarBtn = carBtn, GarageBtn = garageBtn, Modal = modal, QuickBar = quickBar, CloseBtn = closeBtn,
		CashLabel = cashLbl, UnlockedLabel = unlockedLbl, Tabs = tabs, Cards = cards, QuickSlots = quickSlots,
		ActiveToyName = activeName, ActiveToyKind = activeKind, TrialBadge = trialBadge, UseToyBtn = useBtn, FirstFocus = tabs["All"],
	}
end

return ToyShopPanel
