--!strict
-- Inactive catalog entries remain browsable without checkout handlers.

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
local Shell = require(script.Parent.CityDrawer)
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

local function action(btn: TextButton, id: number, conns: {RBXScriptConnection}, onBuy: () -> ())
	if id <= 0 then
		btn.Name,btn.Text,btn.AutoButtonColor = "Preview", "PREVIEW", false
		btn.BackgroundColor3,btn.TextColor3 = C.PillBg,C.TextMuted
	else
		table.insert(conns, btn.Activated:Connect(onBuy))
	end
end

local function buildPassCard(parent: Instance, def: MonetizationConfig.GamePassDef, conns: { RBXScriptConnection }, onBuy: () -> ()): PassCardRefs
	local card = UiTheme.makePanel(parent, UDim2.fromOffset(250, 164), nil, C.PanelLight, 0, 12)
	card.Name = "Pass_" .. def.Key
	UiTheme.addStroke(card, def.AccentColor, 1.6, 0.25)
	UiTheme.addPadding(card, 10, 8)
	local name = UiTheme.makeLabel(card, def.Name, 16, true, def.AccentColor)
	name.Size, name.Font = UDim2.new(1,0,0,25), Enum.Font.GothamBlack
	constrainText(name, 13, 16)
	local perks = UiTheme.makeLabel(card, "• " .. table.concat(def.Perks, "\n• "), 13, false, C.TextMain)
	perks.Position,perks.Size,perks.TextWrapped = UDim2.fromOffset(0,26),UDim2.new(1,0,0,72),true
	constrainText(perks,11,13)
	local btn = UiTheme.makeButton(card, string.format("BUY %d R$", def.PriceRobux), def.AccentColor, UDim2.new(1,0,0,46), 14, 9)
	btn.Position,btn.TextColor3 = UDim2.new(0,0,1,-46),C.PanelBg
	action(btn,def.PassId,conns,onBuy)
	return { Def = def, Card = card, Stroke = card:FindFirstChildOfClass("UIStroke"), ActionBtn = btn }
end

local function buildProductCard(parent: Instance, def: MonetizationConfig.DevProductDef, order: number, conns: { RBXScriptConnection }, onBuy: () -> ())
	local starter = def.Kind == "StarterPack"
	local color = if starter then C.AccentGold else def.AccentColor
	local card = UiTheme.makePanel(parent, UDim2.new(1,-6,0,84), nil, C.PanelLight,0,12)
	card.Name,card.LayoutOrder = if order == 0 then "StarterPackSpotlight" else "Product_" .. def.Key, order
	UiTheme.addStroke(card,color,1.6,.2)
	UiTheme.addPadding(card,12,9)
	local name = UiTheme.makeLabel(card, def.Name, 17, true,color)
	name.Font, name.Size = Enum.Font.GothamBlack, UDim2.new(1,-126,0,22)
	local description = UiTheme.makeLabel(card, def.Tagline,14,false,C.TextMain)
	description.Position,description.Size,description.TextWrapped = UDim2.fromOffset(0,22),UDim2.new(1,-126,0,44),true
	constrainText(description,12,14)
	local btn = UiTheme.makeButton(card, string.format("BUY %d R$",def.PriceRobux),color,UDim2.fromOffset(110,48),14,10)
	btn.Position,btn.TextColor3 = UDim2.new(1,-110,.5,-24),C.PanelBg
	setStroke(btn,color,1.4,.2)
	action(btn,def.ProductId,conns,onBuy)
end

function StorePanelView.Build(parentGui: ScreenGui, conns: { RBXScriptConnection }, callbacks: StoreCallbacks): StorePanelHandle
	local drawer = Shell.build(parentGui, conns, "StoreModalDrawer", "CITY SHOP", C.AccentGold, 580, callbacks.OnClose)
	local sub = UiTheme.makeLabel(drawer,"Earn all 21 toys free",14,true,C.CashGreen)
	sub.Size,sub.Position = UDim2.fromOffset(176,44), UDim2.fromOffset(289,0)
	local tabBar = UiTheme.makePanel(drawer,UDim2.new(1,0,0,46),UDim2.fromOffset(0,54),nil,1)
	local tabLayout = Instance.new("UIListLayout"); tabLayout.FillDirection, tabLayout.Padding, tabLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), tabBar
	local passesTabBtn = UiTheme.makeButton(tabBar, "GAME PASSES", C.AccentGold, UDim2.new(1 / 3, -4, 1, 0), 12, 8)
	local bundlesTabBtn = UiTheme.makeButton(tabBar, "BUNDLES", C.PanelLight, UDim2.new(1 / 3, -4, 1, 0), 12, 8)
	local dailyTabBtn = UiTheme.makeButton(tabBar, "DAILY FREE", Color3.fromRGB(24, 62, 42), UDim2.new(1 / 3, -4, 1, 0), 12, 8)
	constrainText(passesTabBtn, 9, 12, 4); constrainText(bundlesTabBtn, 9, 12, 4); constrainText(dailyTabBtn, 9, 12, 4)
	dailyTabBtn.Name = "DailyFree"
	setStroke(dailyTabBtn, C.CashGreen, 1.3, 0.2)
	UiTheme.attachButtonIcon(dailyTabBtn, CustomAssetIds.GetIcon("HudIcons", "DailyGift"), 16)
	table.insert(conns, dailyTabBtn.Activated:Connect(function()
		if callbacks.OnOpenDaily then callbacks.OnOpenDaily() end
	end))

	local passesPage = Shell.scroll(drawer,"PassesPage",110,0)
	local starterDef = (MonetizationConfig.DevProducts :: { [string]: MonetizationConfig.DevProductDef }).StarterPack
	if starterDef then
		buildProductCard(passesPage, starterDef, 0, conns, function() callbacks.OnPromptProduct(starterDef.Key) end)
	end

	local passesGrid = UiTheme.makePanel(passesPage, UDim2.new(1, -6, 0, 338), UDim2.fromOffset(0, 94), nil, 1); passesGrid.Name = "PassesGrid"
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

	local bundlesPage = UiTheme.makePanel(drawer, UDim2.new(1,0,1,-110), UDim2.fromOffset(0,110),nil,1)
	bundlesPage.Name, bundlesPage.Visible = "BundlesPage", false
	local prodList = Shell.scroll(bundlesPage,"DevProductList",0,64)
	local listLayout = Instance.new("UIListLayout"); listLayout.Padding, listLayout.SortOrder, listLayout.Parent = UDim.new(0, 10), Enum.SortOrder.LayoutOrder, prodList

	for idx, productKey in MonetizationConfig.DevProductOrder do
		local def = (MonetizationConfig.DevProducts :: { [string]: MonetizationConfig.DevProductDef })[productKey]
		if def then buildProductCard(prodList, def, idx, conns, function() callbacks.OnPromptProduct(productKey) end) end
	end

	local freeBanner = UiTheme.makePanel(bundlesPage, UDim2.new(1, 0, 0, 58), UDim2.new(0, 0, 1, -58), Color3.fromRGB(20, 44, 34), 0.1, 10)
	UiTheme.addStroke(freeBanner, C.CashGreen, 1.5, 0.2); UiTheme.addPadding(freeBanner, 12, 6)
	local freeTitle = UiTheme.makeLabel(freeBanner, "EARN CASH IN THE CITY", 11, true, C.CashGreen)
	freeTitle.Size = UDim2.new(1, 0, 0, 15); constrainText(freeTitle, 9, 11)
	local freeBody = UiTheme.makeLabel(freeBanner, "Finish stunts, open crates and claim daily rewards to unlock all 21 toys free.", 10, false, C.TextMain)
	freeBody.Position, freeBody.Size, freeBody.TextWrapped, freeBody.TextYAlignment = UDim2.fromOffset(0, 16), UDim2.new(1, 0, 0, 30), true, Enum.TextYAlignment.Top
	constrainText(freeBody, 11, 13)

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
			ownedByKey[passKey] = isOwned
			if refs.Def.PassId <= 0 then continue end
			refs.ActionBtn.AutoButtonColor = not isOwned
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
	selectTab("Passes")
	return { Drawer = drawer, SetOpen = setOpen, UpdateMonetization = updateMonetization, SelectTab = selectTab }
end

return StorePanelView
