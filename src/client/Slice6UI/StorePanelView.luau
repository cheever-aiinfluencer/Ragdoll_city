--!strict
-- Slice 6 Ethical Store modal view: Featured 9 R$ Starter Pack showcase, Permanent Game Passes (2x2), Bundles & Free Earn Path.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

export type StoreTab = "Passes" | "Bundles"
export type StoreCallbacks = {
	OnPromptPass: (passKey: string) -> (),
	OnPromptProduct: (productKey: string) -> (),
	OnOpenDaily: (() -> ())?,
	OnClose: (() -> ())?,
}
export type StorePanelHandle = { Drawer: Frame, SetOpen: (open: boolean) -> (), UpdateMonetization: (snapshot: Types.MonetizationSnapshot) -> (), SelectTab: (tab: StoreTab) -> () }
type PassCardRefs = { Def: MonetizationConfig.GamePassDef, Card: Frame, Stroke: UIStroke?, ActionBtn: TextButton }

local C = UiTheme.Colors
local STARTER_BADGE_TEXT = "BEST VALUE · SAVE 94%"
local StorePanelView = {}

local function constrainText(obj: TextLabel | TextButton, minSz: number, maxSz: number, padX: number?)
	obj.TextScaled, obj.TextTruncate = true, Enum.TextTruncate.AtEnd
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize, tc.MaxTextSize, tc.Parent = minSz, maxSz, obj
	if padX and padX > 0 then UiTheme.addPadding(obj, padX, 0) end
end

local function setStroke(gui: GuiObject, color: Color3, thickness: number, transparency: number)
	local s = gui:FindFirstChildOfClass("UIStroke")
	if s then s.Color, s.Thickness, s.Transparency = color, thickness, transparency end
end

local function buildPassCard(parent: Instance, def: MonetizationConfig.GamePassDef, conns: { RBXScriptConnection }, onBuy: () -> ()): PassCardRefs
	local card = UiTheme.makePanel(parent, UDim2.fromOffset(252, 140), nil, C.PanelLight, 0.16, 10)
	card.Name = "Pass_" .. def.Key; UiTheme.addStroke(card, def.AccentColor, 1.4, 0.35); UiTheme.addPadding(card, 9, 7)

	local nameLbl = UiTheme.makeLabel(card, def.Name, 12, true, C.TextMain)
	nameLbl.Size = UDim2.new(1, -68, 0, 19); constrainText(nameLbl, 9, 12)

	local pricePill = UiTheme.makePanel(card, UDim2.fromOffset(64, 19), UDim2.new(1, -64, 0, 0), C.PillBg, 0.1, 10)
	UiTheme.addStroke(pricePill, def.AccentColor, 1.1, 0.25)
	local priceLbl = UiTheme.makeLabel(pricePill, string.format("%d R$", def.PriceRobux), 11, true, def.AccentColor)
	priceLbl.Size, priceLbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center; constrainText(priceLbl, 8, 11, 2)

	local tagLbl = UiTheme.makeLabel(card, def.Tagline, 10, false, C.TextMuted)
	tagLbl.Position, tagLbl.Size, tagLbl.TextWrapped, tagLbl.TextYAlignment = UDim2.fromOffset(0, 21), UDim2.new(1, 0, 0, 24), true, Enum.TextYAlignment.Top
	constrainText(tagLbl, 8, 10)

	local perkLines = table.create(#def.Perks)
	for i, perk in def.Perks do perkLines[i] = "• " .. perk end
	local perksLbl = UiTheme.makeLabel(card, table.concat(perkLines, "\n"), 10, false, C.TextMain)
	perksLbl.Position, perksLbl.Size, perksLbl.TextWrapped, perksLbl.TextYAlignment = UDim2.fromOffset(0, 47), UDim2.new(1, 0, 0, 44), true, Enum.TextYAlignment.Top
	constrainText(perksLbl, 8, 10)

	local btn = UiTheme.makeButton(card, string.format("BUY %d R$", def.PriceRobux), def.AccentColor, UDim2.new(1, 0, 0, 30), 11, 7)
	btn.Position, btn.TextColor3 = UDim2.new(0, 0, 1, -30), C.PanelBg
	constrainText(btn, 9, 11, 4); setStroke(btn, def.AccentColor, 1.2, 0.2)
	table.insert(conns, btn.Activated:Connect(onBuy))
	return { Def = def, Card = card, Stroke = card:FindFirstChildOfClass("UIStroke"), ActionBtn = btn }
end

local function buildStarterCard(
	parent: Instance, def: MonetizationConfig.DevProductDef, heightPx: number,
	widthUDim: UDim, order: number, name: string, conns: { RBXScriptConnection }, onBuy: () -> ()
)
	local card = UiTheme.makePanel(parent, UDim2.new(widthUDim, UDim.new(0, heightPx)), nil, C.PillBg, 0.08, 10)
	card.Name, card.LayoutOrder = name, order
	UiTheme.addStroke(card, C.AccentGold, 1.8, 0.14); UiTheme.addPadding(card, 10, 7)
	UiTheme.makePanel(card, UDim2.new(0, 4, 1, 0), UDim2.fromOffset(0, 0), C.AccentGold, 0, 2)

	local nameLbl = UiTheme.makeLabel(card, string.upper(def.Name), 13, true, C.AccentGold)
	nameLbl.Position, nameLbl.Size = UDim2.fromOffset(12, 0), UDim2.fromOffset(116, 19); constrainText(nameLbl, 10, 13)

	local badge = UiTheme.makePanel(card, UDim2.fromOffset(152, 18), UDim2.fromOffset(132, 1), C.AccentGold, 0, 9)
	badge.Name = "BestValueStarterBadge"; UiTheme.addStroke(badge, Color3.fromRGB(255, 240, 186), 1, 0.3)
	local badgeLbl = UiTheme.makeLabel(badge, STARTER_BADGE_TEXT, 9, true, C.PanelBg)
	badgeLbl.Size, badgeLbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center; constrainText(badgeLbl, 8, 10, 4)

	local tagLbl = UiTheme.makeLabel(card, def.Tagline, 10, false, C.TextMain)
	tagLbl.Position, tagLbl.Size, tagLbl.TextWrapped, tagLbl.TextYAlignment = UDim2.fromOffset(12, 22), UDim2.new(1, -138, 1, -22), true, Enum.TextYAlignment.Top
	constrainText(tagLbl, 8, 10)

	local btn = UiTheme.makeButton(card, string.format("BUY %d R$", def.PriceRobux), C.AccentGold, UDim2.fromOffset(116, 36), 12, 8)
	btn.AnchorPoint, btn.Position, btn.TextColor3 = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), C.PanelBg
	constrainText(btn, 10, 12, 4); setStroke(btn, Color3.fromRGB(255, 236, 168), 1.3, 0.2)
	table.insert(conns, btn.Activated:Connect(onBuy))
end

local function buildProductCard(parent: Instance, def: MonetizationConfig.DevProductDef, order: number, conns: { RBXScriptConnection }, onBuy: () -> ())
	if def.Kind == "StarterPack" then buildStarterCard(parent, def, 72, UDim.new(1, -4), order, "Product_" .. def.Key, conns, onBuy); return end
	local card = UiTheme.makePanel(parent, UDim2.new(1, -4, 0, 58), nil, C.PanelLight, 0.16, 10)
	card.Name, card.LayoutOrder = "Product_" .. def.Key, order
	UiTheme.addStroke(card, def.AccentColor, 1.3, 0.35); UiTheme.addPadding(card, 10, 6)
	UiTheme.makePanel(card, UDim2.new(0, 4, 1, 0), UDim2.fromOffset(0, 0), def.AccentColor, 0, 2)

	local nameLbl = UiTheme.makeLabel(card, def.Name, 13, true, C.TextMain)
	nameLbl.Position, nameLbl.Size = UDim2.fromOffset(12, 0), UDim2.new(1, -136, 0, 18); constrainText(nameLbl, 10, 13)

	local tagLbl = UiTheme.makeLabel(card, def.Tagline, 10, false, C.TextMuted)
	tagLbl.Position, tagLbl.Size, tagLbl.TextWrapped, tagLbl.TextYAlignment = UDim2.fromOffset(12, 20), UDim2.new(1, -136, 0, 26), true, Enum.TextYAlignment.Top
	constrainText(tagLbl, 8, 10)

	local btn = UiTheme.makeButton(card, string.format("BUY %d R$", def.PriceRobux), def.AccentColor, UDim2.fromOffset(116, 34), 12, 8)
	btn.AnchorPoint, btn.Position, btn.TextColor3 = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), C.PanelBg
	constrainText(btn, 9, 12, 4); setStroke(btn, def.AccentColor, 1.2, 0.2)
	table.insert(conns, btn.Activated:Connect(onBuy))
end

function StorePanelView.Build(parentGui: ScreenGui, conns: { RBXScriptConnection }, callbacks: StoreCallbacks): StorePanelHandle
	local drawer = UiTheme.makePanel(parentGui, UDim2.fromOffset(548, 468), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.05, 14)
	drawer.Name, drawer.AnchorPoint, drawer.Visible = "StoreModalDrawer", Vector2.new(0.5, 0.5), false
	UiTheme.addStroke(drawer, C.AccentGold, 1.8, 0.18); UiTheme.addPadding(drawer, 14, 12); UiTheme.attachResponsiveScale(drawer, conns)

	local titleLbl = UiTheme.makeLabel(drawer, "CITY LAB STORE", 16, true, C.AccentGold)
	titleLbl.Size = UDim2.new(1, -196, 0, 22); constrainText(titleLbl, 12, 16)

	local paidPill = UiTheme.makePanel(drawer, UDim2.fromOffset(146, 20), UDim2.new(1, -184, 0, 1), C.PillBg, 0.1, 10)
	UiTheme.addStroke(paidPill, C.AccentGold, 1, 0.35)
	local paidLbl = UiTheme.makeLabel(paidPill, "OPTIONAL ROBUX SHOP", 9, true, C.AccentGold)
	paidLbl.Size, paidLbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center; constrainText(paidLbl, 8, 9, 4)

	local subLbl = UiTheme.makeLabel(drawer, "Optional upgrades — 100% of core toys are earnable free!", 11, false, C.CashGreen)
	subLbl.Position, subLbl.Size = UDim2.fromOffset(0, 23), UDim2.new(1, -40, 0, 17); constrainText(subLbl, 9, 11)

	local closeBtn = UiTheme.makeButton(drawer, "X", C.PanelLight, UDim2.fromOffset(30, 30), 13, 8)
	closeBtn.AnchorPoint, closeBtn.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)

	local tabBar = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 44), nil, 1)
	local tabLayout = Instance.new("UIListLayout"); tabLayout.FillDirection, tabLayout.Padding, tabLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), tabBar
	local passesTabBtn = UiTheme.makeButton(tabBar, "GAME PASSES", C.AccentGold, UDim2.new(1 / 3, -4, 1, 0), 12, 8)
	local bundlesTabBtn = UiTheme.makeButton(tabBar, "BUNDLES", C.PanelLight, UDim2.new(1 / 3, -4, 1, 0), 12, 8)
	local dailyTabBtn = UiTheme.makeButton(tabBar, "DAILY FREE", Color3.fromRGB(24, 62, 42), UDim2.new(1 / 3, -4, 1, 0), 12, 8)
	constrainText(passesTabBtn, 9, 12, 4); constrainText(bundlesTabBtn, 9, 12, 4); constrainText(dailyTabBtn, 9, 12, 4)
	setStroke(dailyTabBtn, C.CashGreen, 1.3, 0.2)
	UiTheme.attachButtonIcon(dailyTabBtn, CustomAssetIds.GetIcon("HudIcons", "DailyGift"), 16)
	table.insert(conns, dailyTabBtn.Activated:Connect(function()
		if callbacks.OnOpenDaily then callbacks.OnOpenDaily() end
	end))

	local passesPage = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -80), UDim2.fromOffset(0, 80), nil, 1); passesPage.Name = "PassesPage"
	local starterDef = (MonetizationConfig.DevProducts :: { [string]: MonetizationConfig.DevProductDef }).StarterPack
	if starterDef then
		buildStarterCard(passesPage, starterDef, 64, UDim.new(1, 0), 0, "StarterPackSpotlight", conns, function() callbacks.OnPromptProduct(starterDef.Key) end)
	end

	local passesGrid = UiTheme.makePanel(passesPage, UDim2.new(1, 0, 1, -72), UDim2.fromOffset(0, 72), nil, 1); passesGrid.Name = "PassesGrid"
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.new(0.5, -5, 0.5, -5), UDim2.fromOffset(10, 10), Enum.SortOrder.LayoutOrder, passesGrid

	local ownedByKey: { [string]: boolean }, passCards: { [string]: PassCardRefs } = {}, {}
	for idx, passKey in MonetizationConfig.PassOrder do
		local def = (MonetizationConfig.Passes :: { [string]: MonetizationConfig.GamePassDef })[passKey]
		if def then
			local refs = buildPassCard(passesGrid, def, conns, function() if not ownedByKey[passKey] then callbacks.OnPromptPass(passKey) end end)
			refs.Card.LayoutOrder = idx; passCards[passKey] = refs
		end
	end

	local bundlesPage = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -80), UDim2.fromOffset(0, 80), nil, 1)
	bundlesPage.Name, bundlesPage.Visible = "BundlesPage", false

	local prodList = Instance.new("ScrollingFrame")
	prodList.Name, prodList.Size, prodList.Position = "DevProductList", UDim2.new(1, 0, 1, -66), UDim2.fromOffset(0, 0)
	prodList.BackgroundTransparency, prodList.BorderSizePixel, prodList.ClipsDescendants = 1, 0, true
	prodList.CanvasSize, prodList.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	prodList.ScrollingDirection, prodList.ScrollBarThickness, prodList.ScrollBarImageColor3 = Enum.ScrollingDirection.Y, 4, C.PanelStroke
	prodList.Parent = bundlesPage
	local listLayout = Instance.new("UIListLayout"); listLayout.Padding, listLayout.SortOrder, listLayout.Parent = UDim.new(0, 6), Enum.SortOrder.LayoutOrder, prodList

	for idx, productKey in MonetizationConfig.DevProductOrder do
		local def = (MonetizationConfig.DevProducts :: { [string]: MonetizationConfig.DevProductDef })[productKey]
		if def then buildProductCard(prodList, def, idx, conns, function() callbacks.OnPromptProduct(productKey) end) end
	end

	local freeBanner = UiTheme.makePanel(bundlesPage, UDim2.new(1, 0, 0, 58), UDim2.new(0, 0, 1, -58), Color3.fromRGB(20, 44, 34), 0.1, 10)
	UiTheme.addStroke(freeBanner, C.CashGreen, 1.5, 0.2); UiTheme.addPadding(freeBanner, 12, 6)
	local freeTitle = UiTheme.makeLabel(freeBanner, "100% FAIR PROGRESSION — NO PAYWALLS", 11, true, C.CashGreen)
	freeTitle.Size = UDim2.new(1, 0, 0, 15); constrainText(freeTitle, 9, 11)
	local freeBody = UiTheme.makeLabel(freeBanner, "FREE EARN PATH: Complete Stunts, claim Supply Crates, and collect Daily Rewards to earn Cash & unlock all 10 toys free!", 10, false, C.TextMain)
	freeBody.Position, freeBody.Size, freeBody.TextWrapped, freeBody.TextYAlignment = UDim2.fromOffset(0, 16), UDim2.new(1, 0, 0, 30), true, Enum.TextYAlignment.Top
	constrainText(freeBody, 8, 10)

	local function selectTab(tab: StoreTab)
		local isPasses = tab == "Passes"
		passesPage.Visible, bundlesPage.Visible = isPasses, not isPasses
		passesTabBtn.BackgroundColor3, passesTabBtn.TextColor3 = if isPasses then C.AccentGold else C.PanelLight, if isPasses then C.PanelBg else C.TextMain
		bundlesTabBtn.BackgroundColor3, bundlesTabBtn.TextColor3 = if not isPasses then C.AccentGold else C.PanelLight, if not isPasses then C.PanelBg else C.TextMain
	end

	local function setOpen(open: boolean) drawer.Visible = open end

	local function updateMonetization(snapshot: Types.MonetizationSnapshot)
		local owned = snapshot.OwnedPasses or {}
		for passKey, refs in passCards do
			local isOwned = owned[passKey] == true
			ownedByKey[passKey] = isOwned; refs.ActionBtn.AutoButtonColor = not isOwned
			if isOwned then
				refs.ActionBtn.Text, refs.ActionBtn.BackgroundColor3, refs.ActionBtn.TextColor3 = "OWNED ✓", C.ToastReward, C.TextMain
				setStroke(refs.ActionBtn, C.CashGreen, 1.2, 0.15); if refs.Stroke then refs.Stroke.Color = C.CashGreen end
			else
				refs.ActionBtn.Text, refs.ActionBtn.BackgroundColor3, refs.ActionBtn.TextColor3 = string.format("BUY %d R$", refs.Def.PriceRobux), refs.Def.AccentColor, C.PanelBg
				setStroke(refs.ActionBtn, refs.Def.AccentColor, 1.2, 0.2); if refs.Stroke then refs.Stroke.Color = refs.Def.AccentColor end
			end
		end
	end

	table.insert(conns, passesTabBtn.Activated:Connect(function() selectTab("Passes") end))
	table.insert(conns, bundlesTabBtn.Activated:Connect(function() selectTab("Bundles") end))
	table.insert(conns, closeBtn.Activated:Connect(function() if callbacks.OnClose then callbacks.OnClose() else setOpen(false) end end))

	selectTab("Passes")
	return { Drawer = drawer, SetOpen = setOpen, UpdateMonetization = updateMonetization, SelectTab = selectTab }
end

return StorePanelView
