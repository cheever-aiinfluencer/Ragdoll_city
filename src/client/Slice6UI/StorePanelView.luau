--!strict
-- Machined Grey-Steel & Glass City Shop view (Game Passes & Bundles).
-- Inactive catalog entries remain browsable as PREVIEW without checkout handlers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets"))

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
local Shell = require(script.Parent.CityDrawer)
local StorePanelView = {}

local PASS_ICONS: { [string]: string } = {
	DoubleCash = "ShopCart",
	VipPass = "WantedStar",
	ExtraSlots = "BuildWrench",
	DirectorPowers = "SandboxSliders",
}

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

local function action(btn: TextButton, id: number, conns: { RBXScriptConnection }, onBuy: () -> ())
	if id <= 0 then
		btn.Name, btn.Text, btn.AutoButtonColor = "Preview", "PREVIEW", false
		btn.BackgroundColor3, btn.TextColor3 = C.SteelDark, C.TextMuted
		setStroke(btn, C.PanelStroke, 1.1, 0.45)
	else
		table.insert(conns, btn.Activated:Connect(onBuy))
	end
end

local function buildPassCard(parent: Instance, def: MonetizationConfig.GamePassDef, conns: { RBXScriptConnection }, onBuy: () -> ()): PassCardRefs
	local card = UiTheme.makePanel(parent, UDim2.fromOffset(260, 168), nil, C.PanelLight, 0.2, 11)
	card.Name, card.ZIndex = "Pass_" .. def.Key, 5
	local stroke = UiTheme.addStroke(card, def.AccentColor, 1.35, 0.34)
	UiTheme.addPadding(card, 10, 9)

	-- Colored left accent bar
	local stripe = UiTheme.makePanel(card, UDim2.new(0, 3, 1, -10), UDim2.fromOffset(0, 5), def.AccentColor, 0, 2)
	stripe.ZIndex = 6

	-- Recessed icon badge + Title + Tier pill
	local well = UiTheme.makePanel(card, UDim2.fromOffset(34, 34), UDim2.fromOffset(10, 0), C.SteelDark, 0.12, 8)
	well.ZIndex = 6
	UiTheme.addStroke(well, def.AccentColor, 1.1, 0.4)
	local iconId = CustomAssetIds.GetIcon("HudIcons", PASS_ICONS[def.Key] or "ShopCart")
	if iconId then
		local ico = UiTheme.makeIcon(well, iconId, UDim2.fromOffset(22, 22), UDim2.fromScale(0.5, 0.5), 7)
		ico.AnchorPoint = Vector2.new(0.5, 0.5)
	end

	local name = UiTheme.makeLabel(card, string.upper(def.Name), 14, true, def.AccentColor)
	name.Position, name.Size, name.Font, name.ZIndex = UDim2.fromOffset(50, 0), UDim2.new(1, -52, 0, 18), Enum.Font.GothamBlack, 6
	constrainText(name, 11, 14)

	local tierPill = SteelWidgets.makeBadgePill(card, "GAME PASS", def.AccentColor, UDim2.fromOffset(78, 15), UDim2.fromOffset(50, 19), 6)
	tierPill.Name = "TierPill"

	-- Structured perk list
	local perks = UiTheme.makeLabel(card, "✓  " .. table.concat(def.Perks, "\n✓  "), 11, false, C.TextMain)
	perks.Position, perks.Size, perks.TextWrapped, perks.ZIndex = UDim2.fromOffset(10, 40), UDim2.new(1, -12, 0, 68), true, 6
	perks.TextYAlignment = Enum.TextYAlignment.Top
	constrainText(perks, 10, 12)

	local btn = UiTheme.makeButton(card, string.format("BUY  %d R$", def.PriceRobux), def.AccentColor, UDim2.new(1, -10, 0, 36), 13, 8)
	btn.Position, btn.TextColor3, btn.ZIndex = UDim2.new(0, 10, 1, -36), C.SteelDark, 6
	action(btn, def.PassId, conns, onBuy)
	return { Def = def, Card = card, Stroke = stroke, ActionBtn = btn }
end

local function buildProductCard(parent: Instance, def: MonetizationConfig.DevProductDef, order: number, conns: { RBXScriptConnection }, onBuy: () -> ())
	local starter = def.Kind == "StarterPack"
	local color = if starter then C.AccentGold else def.AccentColor
	local card = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 78), nil, C.PanelLight, 0.2, 11)
	card.Name, card.LayoutOrder, card.ZIndex = if order == 0 then "StarterPackSpotlight" else "Product_" .. def.Key, order, 5
	UiTheme.addStroke(card, color, if starter then 1.6 else 1.25, if starter then 0.22 else 0.36)
	UiTheme.addPadding(card, 10, 8)

	local stripe = UiTheme.makePanel(card, UDim2.new(0, 4, 1, -8), UDim2.fromOffset(0, 4), color, 0, 2)
	stripe.ZIndex = 6

	local well = UiTheme.makePanel(card, UDim2.fromOffset(44, 44), UDim2.fromOffset(10, 8), C.SteelDark, 0.14, 9)
	well.ZIndex = 6
	UiTheme.addStroke(well, color, 1.1, 0.38)
	local iconId = CustomAssetIds.GetIcon("HudIcons", if starter then "DailyGift" else "ShopCart")
	if iconId then
		local ico = UiTheme.makeIcon(well, iconId, UDim2.fromOffset(30, 30), UDim2.fromScale(0.5, 0.5), 7)
		ico.AnchorPoint = Vector2.new(0.5, 0.5)
	end

	local name = UiTheme.makeLabel(card, string.upper(def.Name), 15, true, color)
	name.Font, name.Position, name.Size, name.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(62, 4), UDim2.new(1, -182, 0, 20), 6
	constrainText(name, 12, 15)

	local description = UiTheme.makeLabel(card, def.Tagline, 11, false, C.TextMain)
	description.Position, description.Size, description.TextWrapped, description.ZIndex = UDim2.fromOffset(62, 26), UDim2.new(1, -182, 0, 34), true, 6
	description.TextYAlignment = Enum.TextYAlignment.Top
	constrainText(description, 10, 12)

	local btn = UiTheme.makeButton(card, string.format("BUY %d R$", def.PriceRobux), color, UDim2.fromOffset(106, 40), 13, 9)
	btn.Position, btn.TextColor3, btn.ZIndex = UDim2.new(1, -108, 0.5, -20), C.SteelDark, 6
	setStroke(btn, color, 1.3, 0.25)
	action(btn, def.ProductId, conns, onBuy)
end

function StorePanelView.Build(parentGui: ScreenGui, conns: { RBXScriptConnection }, callbacks: StoreCallbacks): StorePanelHandle
	local drawer = Shell.build(parentGui, conns, "StoreModalDrawer", "CITY SHOP", C.AccentGold, 562, callbacks.OnClose)

	-- Translucent fair-play badge inside the machined header
	local header = drawer:FindFirstChild("HeaderBar")
	if header then
		local freePill = SteelWidgets.makeBadgePill(header, "ALL 21 TOYS FREE", C.CashGreen, UDim2.fromOffset(146, 22), UDim2.new(1, -48, 0.5, 0), 6)
		freePill.AnchorPoint = Vector2.new(1, 0.5)
	end

	-- Segmented steel tab bar
	local tabBar = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 52), C.SteelDark, 0.22, 9)
	tabBar.ZIndex = 4
	UiTheme.addPadding(tabBar, 3, 3)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection, tabLayout.Padding, tabLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), tabBar

	local passesTabBtn = UiTheme.makeButton(tabBar, "GAME PASSES", C.AccentGold, UDim2.new(1 / 3, -4, 1, 0), 12, 7)
	local bundlesTabBtn = UiTheme.makeButton(tabBar, "BUNDLES", C.PanelLight, UDim2.new(1 / 3, -4, 1, 0), 12, 7)
	local dailyTabBtn = UiTheme.makeButton(tabBar, "DAILY FREE", Color3.fromRGB(22, 54, 40), UDim2.new(1 / 3, -4, 1, 0), 12, 7)
	passesTabBtn.ZIndex, bundlesTabBtn.ZIndex, dailyTabBtn.ZIndex = 5, 5, 5
	constrainText(passesTabBtn, 9, 12, 4); constrainText(bundlesTabBtn, 9, 12, 4); constrainText(dailyTabBtn, 9, 12, 4)
	dailyTabBtn.Name = "DailyFree"
	dailyTabBtn.TextColor3 = C.CashGreen
	setStroke(dailyTabBtn, C.CashGreen, 1.25, 0.22)
	local dIcon = UiTheme.attachButtonIcon(dailyTabBtn, CustomAssetIds.GetIcon("HudIcons", "DailyGift"), 16)
	if dIcon then dIcon.ZIndex = 6 end
	table.insert(conns, dailyTabBtn.Activated:Connect(function()
		if callbacks.OnOpenDaily then callbacks.OnOpenDaily() end
	end))

	local passesPage = Shell.scroll(drawer, "PassesPage", 98, 0)
	local starterDef = (MonetizationConfig.DevProducts :: { [string]: MonetizationConfig.DevProductDef }).StarterPack
	if starterDef then
		buildProductCard(passesPage, starterDef, 0, conns, function() callbacks.OnPromptProduct(starterDef.Key) end)
	end

	local passesGrid = UiTheme.makePanel(passesPage, UDim2.new(1, -6, 0, 346), UDim2.fromOffset(0, 86), nil, 1)
	passesGrid.Name, passesGrid.ZIndex = "PassesGrid", 5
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

	local bundlesPage = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -98), UDim2.fromOffset(0, 98), nil, 1)
	bundlesPage.Name, bundlesPage.Visible, bundlesPage.ZIndex = "BundlesPage", false, 4
	local prodList = Shell.scroll(bundlesPage, "DevProductList", 0, 62)
	local listLayout = Instance.new("UIListLayout"); listLayout.Padding, listLayout.SortOrder, listLayout.Parent = UDim.new(0, 8), Enum.SortOrder.LayoutOrder, prodList

	for idx, productKey in MonetizationConfig.DevProductOrder do
		local def = (MonetizationConfig.DevProducts :: { [string]: MonetizationConfig.DevProductDef })[productKey]
		if def then buildProductCard(prodList, def, idx, conns, function() callbacks.OnPromptProduct(productKey) end) end
	end

	local freeBanner = UiTheme.makePanel(bundlesPage, UDim2.new(1, 0, 0, 54), UDim2.new(0, 0, 1, -54), C.SteelDark, 0.16, 10)
	freeBanner.ZIndex = 5
	UiTheme.addStroke(freeBanner, C.CashGreen, 1.3, 0.3)
	UiTheme.addPadding(freeBanner, 12, 7)
	local freeTitle = UiTheme.makeLabel(freeBanner, "EARN CASH FREE IN THE CITY", 11, true, C.CashGreen)
	freeTitle.Size, freeTitle.ZIndex = UDim2.new(1, 0, 0, 15), 6; constrainText(freeTitle, 9, 11)
	local freeBody = UiTheme.makeLabel(freeBanner, "Complete stunts, open crates, and claim daily rewards to unlock all 21 toys free.", 11, false, C.TextMuted)
	freeBody.Position, freeBody.Size, freeBody.TextWrapped, freeBody.ZIndex = UDim2.fromOffset(0, 18), UDim2.new(1, 0, 0, 24), true, 6
	constrainText(freeBody, 10, 12)

	local function selectTab(tab: StoreTab)
		local isPasses = tab == "Passes"
		passesPage.Visible, bundlesPage.Visible = isPasses, not isPasses
		passesTabBtn.BackgroundColor3 = if isPasses then C.AccentGold else C.PanelLight
		passesTabBtn.TextColor3 = if isPasses then C.SteelDark else C.TextMain
		bundlesTabBtn.BackgroundColor3 = if not isPasses then C.AccentGold else C.PanelLight
		bundlesTabBtn.TextColor3 = if not isPasses then C.SteelDark else C.TextMain
	end

	local function setOpen(open: boolean) drawer.Visible = open end

	local function updateMonetization(snapshot: Types.MonetizationSnapshot)
		local owned = snapshot.OwnedPasses or {}
		for passKey, refs in passCards do
			local isOwned = owned[passKey] == true
			ownedByKey[passKey] = isOwned
			if refs.Def.PassId <= 0 then continue end
			refs.ActionBtn.AutoButtonColor = not isOwned
			if isOwned then
				refs.ActionBtn.Text, refs.ActionBtn.BackgroundColor3, refs.ActionBtn.TextColor3 = "OWNED ✓", C.ToastReward, C.TextMain
				setStroke(refs.ActionBtn, C.CashGreen, 1.2, 0.15); if refs.Stroke then refs.Stroke.Color = C.CashGreen end
			else
				refs.ActionBtn.Text, refs.ActionBtn.BackgroundColor3, refs.ActionBtn.TextColor3 = string.format("BUY %d R$", refs.Def.PriceRobux), refs.Def.AccentColor, C.SteelDark
				setStroke(refs.ActionBtn, refs.Def.AccentColor, 1.2, 0.2); if refs.Stroke then refs.Stroke.Color = refs.Def.AccentColor end
			end
		end
	end

	table.insert(conns, passesTabBtn.Activated:Connect(function() selectTab("Passes") end))
	table.insert(conns, bundlesTabBtn.Activated:Connect(function() selectTab("Bundles") end))
	selectTab("Passes")
	return { Drawer = drawer, SetOpen = setOpen, UpdateMonetization = updateMonetization, SelectTab = selectTab }
end

return StorePanelView
