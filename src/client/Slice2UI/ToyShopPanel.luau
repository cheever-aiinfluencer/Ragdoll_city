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
	local tint = CATEGORY_COLORS[spec.Category] or C.SlowMoCyan
	local swatch = UiTheme.makePanel(parent, UDim2.fromOffset(82, 82), UDim2.fromOffset(9, 8), Color3.new(1,1,1), 0, 10)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, tint:Lerp(Color3.new(1,1,1),0.68)),
		ColorSequenceKeypoint.new(0.56, tint),
		ColorSequenceKeypoint.new(1, tint:Lerp(C.PanelBg,0.48)),
	})
	gradient.Rotation, gradient.Parent = 55, swatch
	UiTheme.addStroke(swatch, tint, 1.5, 0.15)
	local customIcon = CustomAssetIds.GetIcon("Weapons", toyId)
	if customIcon then
		local img = UiTheme.makeIcon(swatch, customIcon, UDim2.fromOffset(88, 88), UDim2.fromOffset(-3, -3))
		img.Name = "WeaponIcon"
		return
	end
	local badge = UiTheme.makePanel(swatch, UDim2.fromOffset(38, 38), UDim2.fromOffset(3,3), nil, 1)
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = 2, badge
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
	local card = UiTheme.makePanel(gridHost, UDim2.fromOffset(226, 174), nil, Color3.fromHex("222F4B"), 0, 12)
	card.Name, card.LayoutOrder = toyId, idx
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency, stroke.ApplyStrokeMode = C.PanelStroke, 1.3, 0.3, Enum.ApplyStrokeMode.Border
	stroke.Parent = card

	buildIconBadge(card, toyId, spec)

	local tInfo = TIERS[spec.Tier] or TIERS[1]
	local tier = if spec.Tier == 1 then tInfo.Text else "TIER " .. spec.Tier
	makeTag(card, tier, UDim2.fromOffset(59, 19), UDim2.fromOffset(101, 8), 11, 13, tInfo.Color, C.PanelBg, 5)
	local name = makeText(card, spec.Name, UDim2.new(1,-109,0,35), UDim2.fromOffset(101,30), 10,21,true,C.TextMain)
	name.Font, name.TextTruncate = Enum.Font.GothamBlack, Enum.TextTruncate.None
	local stats = string.format("%g DMG   %g RNG", spec.Damage,spec.Range)
	makeText(card,stats,UDim2.new(1,-109,0,22),UDim2.fromOffset(101,66),10,15,true,C.SlowMoCyan)
	local desc = makeText(card, spec.Desc, UDim2.new(1,-20,0,32), UDim2.fromOffset(10,94),9,14,false,Color3.fromHex("DDE7FF"))
	desc.TextWrapped, desc.TextTruncate = true, Enum.TextTruncate.None

	local btn = UiTheme.makeButton(card, "", C.PillBg, UDim2.new(1, -18, 0, 38), 15, 9)
	btn.Position, btn.ClipsDescendants = UDim2.new(0, 9, 1, -46), true
	local fill = makeBox(btn, UDim2.fromScale(0, 1), UDim2.new(), C.AccentGold, 0, 6)
	fill.BackgroundTransparency, fill.ZIndex, fill.Visible = 0.65, 1, false
	local actionLbl = makeText(btn, "$" .. tostring(spec.Cost), UDim2.fromScale(1, 1), UDim2.new(), 12, 18, true, C.TextMain, true)
	actionLbl.ZIndex, actionLbl.Font = 2, Enum.Font.GothamBlack

	return { ToyId = toyId, Category = spec.Category, Root = card, Stroke = stroke, ActionBtn = btn, ActionLabel = actionLbl, ProgressFill = fill }
end

function ToyShopPanel.build(gui: ScreenGui, conns: { RBXScriptConnection }, modalHost: ScreenGui?): ToyboxUiRefs
	-- Top-bar icon slot 1 (x=168, right next to the 158px StatusCard)
	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "ArsenalToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, conns)
	local toysBtn = UiTheme.makeIconTile(dockAnchor, "ArsenalDockBtn", CustomAssetIds.GetIcon("HudIcons", "ArsenalBag"), C.AccentBlue, 48, "B", "ARSENAL", "ARSENAL")
	toysBtn.Position = UDim2.fromOffset(168, 8)

	local modal = UiTheme.makePanel(modalHost or gui, UDim2.fromOffset(740, 466), UDim2.fromScale(0.5, 0.46), C.PanelBg, 0.06, 14)
	modal.Name, modal.AnchorPoint, modal.Visible, modal.SelectionGroup, modal.ZIndex = "ArsenalModal", Vector2.new(0.5, 0.5), false, true, 20
	modal.SelectionBehaviorUp, modal.SelectionBehaviorDown = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	modal.SelectionBehaviorLeft, modal.SelectionBehaviorRight = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
	UiTheme.applyGlass(modal, C.AccentBlue, { CornerRadius = 15, StrokeThickness = 1.8, SheenPeriod = 6.8, TintBottom = false })
	UiTheme.attachResponsiveScale(modal, conns)

	local bag = CustomAssetIds.GetIcon("HudIcons", "ArsenalBag")
	if bag then UiTheme.makeIcon(modal,bag,UDim2.fromOffset(42,42),UDim2.fromOffset(9,5)) end
	local unlockedLbl = makeText(modal, "Arsenal · 4/21", UDim2.fromOffset(182, 34), UDim2.fromOffset(54, 9), 15, 23, true, C.TextMain)
	unlockedLbl.Font = Enum.Font.GothamBlack
	local garageBtn = UiTheme.makeButton(modal, "GARAGE [N]", C.AccentGold, UDim2.fromOffset(132, 36), 14, 9)
	garageBtn.Name, garageBtn.Position, garageBtn.TextColor3 = "ArsenalGarageBtn", UDim2.fromOffset(247, 8), C.PanelBg
	UiTheme.attachButtonIcon(garageBtn, CustomAssetIds.GetIcon("HudIcons", "GarageKey"), 20)
	local carBtn = UiTheme.makeButton(modal, "+ CAR", C.AccentOrange, UDim2.fromOffset(94, 36), 16, 9)
	carBtn.Name, carBtn.Position, carBtn.TextColor3 = "SpawnCarModalBtn", UDim2.fromOffset(388, 8), C.PanelBg
	unlockedLbl.Name = "ArsenalCount"
	local cashPill = UiTheme.makePill(modal, UDim2.fromOffset(125, 36), UDim2.new(1, -186, 0, 8), 8, 2)
	local cashLbl = makeText(cashPill, "$0", UDim2.fromScale(1, 1), UDim2.new(), 12, 20, true, C.CashGreen, true)
	local closeBtn = UiTheme.makeButton(modal, "X", C.AccentRed, UDim2.fromOffset(40, 36), 20, 9)
	closeBtn.Position = UDim2.new(1, -52, 0, 8)

	local tabRow = UiTheme.makePanel(modal, UDim2.new(1, -28, 0, 32), UDim2.fromOffset(14, 52), C.PanelBg, 1, 0)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection, tabLayout.Padding, tabLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	local tabs: { [string]: TextButton } = {}
	for i, cat in CATEGORIES do
		local tBtn = UiTheme.makeButton(tabRow, if cat=="Experimental" then "EXOTIC" else string.upper(cat), C.PanelLight, UDim2.new(1 / #CATEGORIES, -5, 1, 0), 11, 7)
		tBtn.LayoutOrder = i
		clampText(tBtn, 10, 14)
		tabs[cat] = tBtn
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel = "CardGrid", 1, 0
	scroll.Position, scroll.Size = UDim2.fromOffset(14, 92), UDim2.new(1, -28, 1, -104)
	scroll.CanvasSize, scroll.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	scroll.ScrollBarThickness, scroll.ScrollBarImageColor3, scroll.Parent = 5, C.PanelStroke, modal
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.fromOffset(10, 10), Enum.SortOrder.LayoutOrder, scroll

	local function columns()
		grid.CellSize = if gui.AbsoluteSize.X < 900 or gui.AbsoluteSize.Y < 480 then UDim2.fromOffset(344,174) else UDim2.fromOffset(226,174)
	end
	table.insert(conns,gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(columns))
	columns()
	local cards: { [string]: ToyCardRefs } = {}
	local catalog = GameConfig.Toys.Catalog :: { [string]: ToySpec }
	for idx, toyId in GameConfig.Toys.Order do
		local spec = catalog[toyId]
		if spec then cards[toyId] = buildCard(scroll, toyId, idx, spec) end
	end

	local quickBar = UiTheme.makePanel(gui, UDim2.fromOffset(508, 66), UDim2.new(0.5, 0, 1, -12), C.PanelBg, 0.14, 14)
	quickBar.Name, quickBar.AnchorPoint = "QuickSlotBar", Vector2.new(0.5, 1)
	UiTheme.applyGlass(quickBar, C.SlowMoCyan, { CornerRadius = 14, StrokeThickness = 1.6, SheenPeriod = 5.6 })
	UiTheme.attachResponsiveScale(quickBar, conns, 0.72)

	-- Slim floating active-weapon caption cleanly above the left 1-4 Weapon slots
	local activeKind = makeTag(quickBar, "GADGET", UDim2.fromOffset(72, 16), UDim2.fromOffset(6, -20), 8, 9, C.SlowMoCyan, C.PanelBg, 5)
	local activeName = makeText(quickBar, "Lanyard Rope", UDim2.fromOffset(118, 17), UDim2.fromOffset(82, -21), 9, 11, true, C.TextMain)
	activeName.BackgroundTransparency = 0.14
	activeName.BackgroundColor3 = C.PanelBg
	activeName.TextXAlignment = Enum.TextXAlignment.Center
	UiTheme.addCorner(activeName, 5)
	UiTheme.addStroke(activeName, C.PanelStroke, 1, 0.45)
	local trialBadge = makeTag(quickBar, "TRIAL 45s", UDim2.fromOffset(62, 16), UDim2.fromOffset(204, -20), 8, 9, C.AccentPurple, C.TextMain, 5)
	trialBadge.Visible = false
	local useBtn = UiTheme.makeButton(quickBar, "FIRE", C.CashGreen, UDim2.fromOffset(62, 18), 10, 5)
	useBtn.Position = UDim2.fromOffset(204, -21)
	useBtn.Visible = false -- dedicated touch controls own the action
	clampText(useBtn, 8, 10)

	local slotsRow = UiTheme.makePanel(quickBar, UDim2.fromOffset(240, 56), UDim2.fromOffset(6, 5), C.PanelBg, 1, 0)
	slotsRow.ZIndex = 4
	local slotLayout = Instance.new("UIListLayout")
	slotLayout.FillDirection, slotLayout.Padding, slotLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	slotLayout.HorizontalAlignment, slotLayout.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	slotLayout.Parent = slotsRow

	-- Glowing glass divider between 1-4 Weapons and 5-8 Fighter Special Moves
	local divider = makeBox(quickBar, UDim2.fromOffset(2, 42), UDim2.fromOffset(253, 12), C.SlowMoCyan, 0, 1)
	divider.Name, divider.BackgroundTransparency, divider.ZIndex = "HotbarDivider", 0.35, 4
	local divGrad = Instance.new("UIGradient")
	divGrad.Rotation = 90
	divGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.15), NumberSequenceKeypoint.new(1, 1),
	})
	divGrad.Parent = divider

	-- Host frame for 5-8 Fighter Special Move slots (populated by FighterDojoUi)
	local fighterHost = UiTheme.makePanel(quickBar, UDim2.fromOffset(240, 56), UDim2.fromOffset(262, 5), C.PanelBg, 1, 0)
	fighterHost.Name, fighterHost.ZIndex = "UnifiedFighterSlots", 4
	local fLayout = Instance.new("UIListLayout")
	fLayout.FillDirection, fLayout.Padding, fLayout.SortOrder = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	fLayout.HorizontalAlignment, fLayout.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	fLayout.Parent = fighterHost

	local quickSlots: { QuickSlotRefs } = {}
	for i = 1, 4 do
		local sBtn = UiTheme.makeButton(slotsRow, "", C.PanelLight, UDim2.fromOffset(55, 52), 11, 9)
		sBtn.LayoutOrder, sBtn.ClipsDescendants, sBtn.BackgroundTransparency, sBtn.ZIndex = i, true, 0.22, 5
		local accent = makeBox(sBtn, UDim2.new(1, -12, 0, 3), UDim2.fromOffset(6, 2), C.SlowMoCyan, 0, 2)
		accent.ZIndex = 6
		local keyLbl = makeText(sBtn, tostring(i), UDim2.fromOffset(14, 14), UDim2.fromOffset(4, 5), 8, 10, true, C.AccentGold)
		keyLbl.ZIndex = 7
		local iconImg = UiTheme.makeIcon(sBtn, "", UDim2.fromOffset(38, 38), UDim2.new(0.5, 0, 0.5, 2), 6)
		iconImg.Name, iconImg.AnchorPoint, iconImg.Visible = "WeaponIcon", Vector2.new(0.5, 0.5), false
		local nmLbl = makeText(sBtn, "---", UDim2.new(1, -8, 0, 32), UDim2.fromOffset(4, 16), 8, 10, true, C.TextMain, true)
		nmLbl.TextWrapped, nmLbl.ZIndex = true, 6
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
