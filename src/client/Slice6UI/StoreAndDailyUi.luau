--!strict
-- Slice 6 Ethical Store & 7-Day Daily Rewards UI controller: top-left HUD pills, modals, M hotkey & remote sync.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
local ModalManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ModalManager"))
local StorePanelView = require(script.Parent:WaitForChild("StorePanelView"))
local DailyRewardPanelView = require(script.Parent:WaitForChild("DailyRewardPanelView"))

export type StoreAndDailyDeps = {
	BindKeys: boolean?,
	OnDirectorPowersChanged: ((boolean) -> ())?,
}

local ACTION_TOGGLE_STORE = "RagdollToggleStoreModal"
local MODAL_STORE = "Store"
local MODAL_DAILY = "Daily"
local C = UiTheme.Colors

local StoreAndDailyUi = {}

local initialized, storeOpen, dailyOpen, dailyReady = false, false, false, false
local connections: { RBXScriptConnection } = {}
local screenGui: ScreenGui? = nil
local storeBtn: TextButton? = nil
local dailyReadyDot: Frame? = nil
local storeView: StorePanelView.StorePanelHandle? = nil
local dailyView: DailyRewardPanelView.DailyPanelHandle? = nil
local onDirectorPowersChanged: ((boolean) -> ())? = nil

local function refreshToggleVisuals()
	if storeBtn then
		local active = storeOpen or dailyOpen
		storeBtn.BackgroundColor3 = if active then C.AccentGold else C.PanelBg
		storeBtn.TextColor3 = if active then C.PanelBg else C.TextMain
	end
	if dailyReadyDot then dailyReadyDot.Visible = dailyReady end
end

local function closeStoreLocal()
	storeOpen = false
	if storeView then storeView.SetOpen(false) end
	refreshToggleVisuals()
end

local function closeDailyLocal()
	dailyOpen = false
	if dailyView then dailyView.SetOpen(false) end
	refreshToggleVisuals()
end

function StoreAndDailyUi.SetStoreOpen(open: boolean)
	if open then
		if storeOpen then return end
		storeOpen = true
		if storeView then storeView.SetOpen(true) end
		refreshToggleVisuals()
		ModalManager.Open(MODAL_STORE)
	else
		if storeOpen then
			ModalManager.Close(MODAL_STORE)
		else
			closeStoreLocal()
		end
	end
end

function StoreAndDailyUi.SetDailyOpen(open: boolean)
	if open then
		if dailyOpen then return end
		dailyOpen = true
		if dailyView then dailyView.SetOpen(true) end
		refreshToggleVisuals()
		ModalManager.Open(MODAL_DAILY)
	else
		if dailyOpen then
			ModalManager.Close(MODAL_DAILY)
		else
			closeDailyLocal()
		end
	end
end

local function applyMonetizationSnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local typed = snapshot :: Types.MonetizationSnapshot
	if storeView then storeView.UpdateMonetization(typed) end
	if onDirectorPowersChanged then onDirectorPowersChanged(typed.DirectorPowers == true) end
end

local function applyDailySnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local typed = snapshot :: Types.DailyRewardSnapshot
	dailyReady = typed.CanClaim == true
	if dailyView then
		dailyView.UpdateDaily(typed)
		local target = dailyView.Drawer:FindFirstChild(if dailyReady then "ClaimDailyBtn" else "Shop") :: TextButton
		ModalManager.SetFocusTarget(MODAL_DAILY, target)
		if dailyOpen and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			game:GetService("GuiService").SelectedObject = target
		end
	end
	refreshToggleVisuals()
end

local function toggleShop()
	if dailyOpen then StoreAndDailyUi.SetDailyOpen(false)
	elseif storeOpen then StoreAndDailyUi.SetStoreOpen(false)
	elseif dailyReady then StoreAndDailyUi.SetDailyOpen(true)
	else StoreAndDailyUi.SetStoreOpen(true) end
end

function StoreAndDailyUi.GetCash()
	if dailyReady then StoreAndDailyUi.SetDailyOpen(true); return end
	if storeView then storeView.SelectTab("Bundles") end
	StoreAndDailyUi.SetStoreOpen(true)
end

function StoreAndDailyUi.Init(deps: StoreAndDailyDeps?)
	if initialized then return end
	initialized = true

	local player = Players.LocalPlayer
	if not player then return end
	onDirectorPowersChanged = if deps then deps.OnDirectorPowersChanged else nil

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "Slice6StoreDailyGui", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 15
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	-- Top-bar icon slot 2 (x=224, right next to ARSENAL at 168..216)
	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "StoreDailyToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, connections)

	local sBtn = UiTheme.makeIconTile(dockAnchor, "StoreToggleBtn", CustomAssetIds.GetIcon("HudIcons", "ShopCart"), C.AccentGold, 48, "M", "SHOP", "SHOP")
	sBtn.Position = UDim2.fromOffset(224, 8)
	storeBtn = sBtn

	local readyDot = UiTheme.makePanel(sBtn, UDim2.fromOffset(9, 9), UDim2.fromOffset(3, 3), C.CashGreen, 0, 5)
	readyDot.Name, readyDot.Visible, readyDot.ZIndex = "DailyReadyDot", false, sBtn.ZIndex + 4
	dailyReadyDot = readyDot

	table.insert(connections, sBtn.Activated:Connect(toggleShop))

	local sView = StorePanelView.Build(gui, connections, {
		OnPromptPass = function(passKey: string) Remotes.get(Remotes.Names.RequestPromptPass):FireServer(passKey) end,
		OnPromptProduct = function(productKey: string) Remotes.get(Remotes.Names.RequestPromptProduct):FireServer(productKey) end,
		OnOpenDaily = function() StoreAndDailyUi.SetDailyOpen(true) end,
		OnClose = function() StoreAndDailyUi.SetStoreOpen(false) end,
	})
	sView.Drawer.SelectionGroup = true
	storeView = sView

	local dView = DailyRewardPanelView.Build(gui, connections, function()
		Remotes.get(Remotes.Names.RequestClaimDaily):FireServer()
	end, function()
		StoreAndDailyUi.SetDailyOpen(false)
	end, function()
		StoreAndDailyUi.SetStoreOpen(true)
	end)
	dView.Drawer.SelectionGroup = true
	dailyView = dView

	ModalManager.Register(MODAL_STORE, {
		Close = closeStoreLocal,
		IsOpen = function(): boolean return storeOpen end,
		FocusTarget = sView.Drawer:FindFirstChild("DailyFree", true) :: TextButton,
	})
	ModalManager.Register(MODAL_DAILY, {
		Close = closeDailyLocal,
		IsOpen = function(): boolean return dailyOpen end,
		FocusTarget = dView.Drawer:FindFirstChild("Shop") :: TextButton,
	})

	applyMonetizationSnapshot({ OwnedPasses = {}, CashMultiplier = 1, ContraptionBudget = 24, DirectorPowers = false })
	applyDailySnapshot({
		CurrentStreak = 0, NextDay = 1, CanClaim = false, SecondsUntilNextClaim = 0,
		GraceAvailable = true, LastClaimUsedGrace = false, TotalClaims = 0,
	})

	table.insert(connections, Remotes.get(Remotes.Names.MonetizationStateSync).OnClientEvent:Connect(applyMonetizationSnapshot))
	table.insert(connections, Remotes.get(Remotes.Names.DailyRewardSync).OnClientEvent:Connect(applyDailySnapshot))
	Remotes.get(Remotes.Names.RequestMonetizationSync):FireServer()

	if not deps or deps.BindKeys ~= false then
		ContextActionService:BindAction(ACTION_TOGGLE_STORE, function(_name: string, state: Enum.UserInputState)
			if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then
				return Enum.ContextActionResult.Pass
			end
			toggleShop()
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.M)
	end
end

function StoreAndDailyUi.Destroy()
	ModalManager.Unregister(MODAL_STORE)
	ModalManager.Unregister(MODAL_DAILY)
	ContextActionService:UnbindAction(ACTION_TOGGLE_STORE)
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	storeBtn, dailyReadyDot, storeView, dailyView, onDirectorPowersChanged = nil, nil, nil, nil, nil
	initialized, storeOpen, dailyOpen, dailyReady = false, false, false, false
end

return StoreAndDailyUi
