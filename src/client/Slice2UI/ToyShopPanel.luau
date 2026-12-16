--!strict
-- Studio-grade Dark-Glass Weapons & Arsenal modal, category tabs, icon cards, and 4-slot quick bar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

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
	[1] = { Text = "FREE", Color = C.CashGreen }, [2] = { Text = "T2", Color = C.AccentBlue },
	[3] = { Text = "T3", Color = C.AccentPurple }, [4] = { Text = "T4", Color = C.AccentGold },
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
	local badge = UiTheme.makePanel(parent, UDim2.fromOffset(38, 38), UDim2.fromOffset(10, 8), C.PillBg, 0.05, 8)
	UiTheme.addStroke(badge, spec.Color, 1.5, 0.15)
	local customIcon = CustomAssetIds.GetIcon("Weapons", toyId)
	if customIcon then
		local img = UiTheme.makeIcon(badge, customIcon, UDim2.fromOffset(34, 34), UDim2.fromOffset(2, 2))
		img.Name = "WeaponIcon"
		return
	end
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
	local card = UiTheme.makePanel(gridHost, UDim2.fromOffset(226, 124), nil, C.PanelLight, 0.08, 10)
	card.Name, card.LayoutOrder = toyId, idx
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency, stroke.ApplyStrokeMode = C.PanelStroke, 1.3, 0.3, Enum.ApplyStrokeMode.Border
	stroke.Parent = card

	makeBox(card, UDim2.new(0, 4, 1, -16), UDim2.fromOffset(0, 8), CATEGORY_COLORS[spec.Category] or C.SlowMoCyan, 0, 2)
	buildIconBadge(card, toyId, spec)

	local tInfo = TIERS[spec.Tier] or TIERS[1]
	makeTag(card, tInfo.Text, UDim2.fromOffset(48, 16), UDim2.new(1, -56, 0, 8), 8, 10, tInfo.Color, C.PanelBg, 4)
	makeText(card, spec.Name, UDim2.new(1, -114, 0, 18), UDim2.fromOffset(54, 7), 10, 13, true, C.TextMain)
	makeText(card, string.format("DMG %d  ·  RNG %d", spec.Damage, spec.Range), UDim2.new(1, -64, 0, 16), UDim2.fromOffset(54, 27), 9, 11, true, C.SlowMoCyan)
	local desc = makeText(card, spec.Desc, UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 50), 9, 11, false, C.TextMuted)
	desc.TextWrapped = true

	local btn = UiTheme.makeButton(card, "", C.PillBg, UDim2.new(1, -20, 0, 30), 12, 7)
	btn.Position, btn.ClipsDescendants = UDim2.new(0, 10, 1, -38), true
	local fill = makeBox(btn, UDim2.fromScale(0, 1), UDim2.new(), C.AccentGold, 0, 6)
	fill.BackgroundTransparency, fill.ZIndex, fill.Visible = 0.65, 1, false
	local actionLbl = makeText(btn, "$" .. tostring(spec.Cost), UDim2.fromScale(1, 1), UDim2.new(), 10, 13, true, C.TextMain, true)
	actionLbl.ZIndex = 2

	return { ToyId = toyId, Category = spec.Category, Root = card, Stroke = stroke, ActionBtn = btn, ActionLabel = actionLbl, ProgressFill = fill }
end

function ToyShopPanel.build(gui: ScreenGui, conns: { RBXScriptConnection }): ToyboxUiRefs
	-- Top-bar icon slot 1 (x=168, right next to the 158px StatusCard)
	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "ArsenalToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, conns)
	local toysBtn = UiTheme.makeIconTile(dockAnchor, "ArsenalDockBtn", CustomAssetIds.GetIcon("HudIcons", "ArsenalBag"), C.AccentBlue, 48, "B", "ARSENAL", "ARSENAL")
	toysBtn.Position = UDim2.fromOffset(168, 8)

	local modal = UiTheme.makePanel(gui, UDim2.fromOffset(740, 466), UDim2.fromScale(0.5, 0.46), C.PanelBg, 0.06, 14)
	modal.Name, modal.AnchorPoint, modal.Visible, modal.SelectionGroup, modal.ZIndex = "ArsenalModal", Vector2.new(0.5, 0.5), false, true, 20
	modal.SelectionBehaviorUp, modal.SelectionBehaviorDown = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	modal.SelectionBehaviorLeft, modal.SelectionBehaviorRight = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	UiTheme.addStroke(modal, C.PanelStroke, 1.5, 0.15)
	UiTheme.attachResponsiveScale(modal, conns)

	makeBox(modal, UDim2.fromOffset(4, 24), UDim2.fromOffset(16, 14), C.AccentGold, 0, 2)
	makeText(modal, "ARSENAL", UDim2.fromOffset(210, 28), UDim2.fromOffset(28, 12), 13, 17, true, C.TextMain)
	local garageBtn = UiTheme.makeButton(modal, "GARAGE [N]", C.AccentGold, UDim2.fromOffset(102, 28), 11, 8)
	garageBtn.Name, garageBtn.Position, garageBtn.TextColor3 = "ArsenalGarageBtn", UDim2.fromOffset(244, 12), C.PanelBg
	UiTheme.attachButtonIcon(garageBtn, CustomAssetIds.GetIcon("HudIcons", "GarageKey"), 15)
	local carBtn = UiTheme.makeButton(modal, "+ CAR", C.AccentOrange, UDim2.fromOffset(72, 28), 11, 8)
	carBtn.Name, carBtn.Position = "SpawnCarModalBtn", UDim2.fromOffset(352, 12)
	local unlockedPill = UiTheme.makePill(modal, UDim2.fromOffset(124, 28), UDim2.new(1, -284, 0, 12), 8, 2)
	local unlockedLbl = makeText(unlockedPill, "4 / 21 UNLOCKED", UDim2.fromScale(1, 1), UDim2.new(), 9, 11, true, C.TextMuted, true)
	local cashPill = UiTheme.makePill(modal, UDim2.fromOffset(102, 28), UDim2.new(1, -154, 0, 12), 8, 2)
	local cashLbl = makeText(cashPill, "$0", UDim2.fromScale(1, 1), UDim2.new(), 10, 14, true, C.CashGreen, true)
	local closeBtn = UiTheme.makeButton(modal, "X", C.AccentRed, UDim2.fromOffset(32, 30), 14, 8)
	closeBtn.Position = UDim2.new(1, -44, 0, 11)
	clampText(closeBtn, 11, 14)

	local tabRow = UiTheme.makePanel(modal, UDim2.new(1, -28, 0, 32), UDim2.fromOffset(14, 52), C.PanelBg, 1, 0)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection, tabLayout.Padding, tabLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	local tabs: { [string]: TextButton } = {}
	for i, cat in CATEGORIES do
		local tBtn = UiTheme.makeButton(tabRow, string.upper(cat), C.PanelLight, UDim2.new(1 / #CATEGORIES, -5, 1, 0), 11, 7)
		tBtn.LayoutOrder = i
		clampText(tBtn, 9, 11)
		tabs[cat] = tBtn
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel = "CardGrid", 1, 0
	scroll.Position, scroll.Size = UDim2.fromOffset(14, 92), UDim2.new(1, -28, 1, -104)
	scroll.CanvasSize, scroll.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	scroll.ScrollBarThickness, scroll.ScrollBarImageColor3, scroll.Parent = 5, C.PanelStroke, modal
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.fromOffset(226, 124), UDim2.fromOffset(10, 10), Enum.SortOrder.LayoutOrder, scroll

	local cards: { [string]: ToyCardRefs } = {}
	local catalog = GameConfig.Toys.Catalog :: { [string]: ToySpec }
	for idx, toyId in GameConfig.Toys.Order do
		local spec = catalog[toyId]
		if spec then cards[toyId] = buildCard(scroll, toyId, idx, spec) end
	end

	local quickBar = UiTheme.makePanel(gui, UDim2.fromOffset(262, 62), UDim2.new(0.5, 0, 1, -16), C.PanelBg, 0.14, 12)
	quickBar.Name, quickBar.AnchorPoint = "QuickSlotBar", Vector2.new(0.5, 1)
	UiTheme.addStroke(quickBar, C.PanelStroke, 1.3, 0.25)
	UiTheme.attachResponsiveScale(quickBar, conns, 0.84)

	-- Slim floating active-weapon caption cleanly above the 4 icon tiles
	local activeKind = makeTag(quickBar, "GADGET", UDim2.fromOffset(58, 16), UDim2.fromOffset(4, -20), 8, 9, C.SlowMoCyan, C.PanelBg, 5)
	local activeName = makeText(quickBar, "Lanyard Rope", UDim2.fromOffset(146, 18), UDim2.fromOffset(66, -21), 9, 11, true, C.TextMain)
	activeName.BackgroundTransparency = 0.04
	activeName.BackgroundColor3 = C.PanelBg
	activeName.TextXAlignment = Enum.TextXAlignment.Center
	UiTheme.addCorner(activeName, 5)
	local trialBadge = makeTag(quickBar, "TRIAL 45s", UDim2.fromOffset(62, 16), UDim2.new(1, -66, 0, -20), 8, 9, C.AccentPurple, C.TextMain, 5)
	trialBadge.Visible = false
	local useBtn = UiTheme.makeButton(quickBar, "FIRE", C.CashGreen, UDim2.fromOffset(62, 18), 10, 5)
	useBtn.Position = UDim2.new(1, -66, 0, -21)
	useBtn.Visible = false -- dedicated touch controls own the action
	clampText(useBtn, 8, 10)

	local slotsRow = UiTheme.makePanel(quickBar, UDim2.new(1, -12, 1, -10), UDim2.fromOffset(6, 5), C.PanelBg, 1, 0)
	local slotLayout = Instance.new("UIListLayout")
	slotLayout.FillDirection, slotLayout.Padding, slotLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	slotLayout.HorizontalAlignment, slotLayout.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	slotLayout.Parent = slotsRow
	local quickSlots: { QuickSlotRefs } = {}
	for i = 1, 4 do
		local sBtn = UiTheme.makeButton(slotsRow, "", C.PanelLight, UDim2.fromOffset(58, 52), 11, 8)
		sBtn.LayoutOrder = i
		local accent = makeBox(sBtn, UDim2.new(1, -10, 0, 3), UDim2.fromOffset(5, 2), C.SlowMoCyan, 0, 2)
		local keyLbl = makeText(sBtn, tostring(i), UDim2.fromOffset(14, 14), UDim2.fromOffset(4, 5), 8, 10, true, C.AccentGold)
		keyLbl.ZIndex = 3
		local iconImg = UiTheme.makeIcon(sBtn, "", UDim2.fromOffset(40, 40), UDim2.new(0.5, 0, 0.5, 2), 2)
		iconImg.Name, iconImg.AnchorPoint, iconImg.Visible = "WeaponIcon", Vector2.new(0.5, 0.5), false
		local nmLbl = makeText(sBtn, "---", UDim2.new(1, -8, 0, 32), UDim2.fromOffset(4, 16), 8, 10, true, C.TextMain, true)
		nmLbl.TextWrapped = true
		table.insert(quickSlots, {
			Index = i, Button = sBtn, Stroke = sBtn:FindFirstChildOfClass("UIStroke") :: UIStroke,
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
