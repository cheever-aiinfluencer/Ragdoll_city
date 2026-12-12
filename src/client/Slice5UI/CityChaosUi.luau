--!strict
-- Slice 5 City Chaos & Co-op UI controller: CITY [C] toggle pill, 3-tab dark-glass drawer, and live remote sync.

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
local CityChaosPanels = require(script.Parent:WaitForChild("CityChaosPanels"))
local BreachBannerAndFx = require(script.Parent:WaitForChild("BreachBannerAndFx"))
local MultiplayerLobbyUi = require(script.Parent.Parent:WaitForChild("Slice6UI"):WaitForChild("MultiplayerLobbyUi"))

export type CityChaosDeps = { BindKeys: boolean? }
type TabKey = "Districts" | "Breach" | "Coop"

local ACTION_TOGGLE = "RagdollToggleCityChaos"
local MODAL_ID = "CityChaos"
local C = UiTheme.Colors

local CityChaosUi = {}

local initialized, isOpen, breachActive, coopModeActive = false, false, false, false
local connections: { RBXScriptConnection } = {}
local screenGui: ScreenGui? = nil
local drawerFrame: Frame? = nil
local toggleBtn: TextButton? = nil
local liveDot: Frame? = nil
local tabButtons: { [TabKey]: TextButton } = {}
local tabPages: { [TabKey]: Frame } = {}
local breachPanel: CityChaosPanels.BreachPanelHandle? = nil
local coopPanel: CityChaosPanels.CoopPanelHandle? = nil

local function refreshToggleVisual()
	if toggleBtn then
		toggleBtn.BackgroundColor3 = if isOpen then C.AccentOrange else C.PanelBg
		toggleBtn.TextColor3 = if isOpen then C.PanelBg else C.TextMain
	end
	if liveDot then
		liveDot.Visible = breachActive or coopModeActive
		liveDot.BackgroundColor3 = if breachActive then C.AccentRed else C.AccentGold
	end
end

local function selectTab(tab: TabKey)
	for key, btn in tabButtons do
		local active = key == tab
		btn.BackgroundColor3 = if active then C.AccentOrange else C.PanelLight
		btn.TextColor3 = if active then C.PanelBg else C.TextMain
	end
	for key, page in tabPages do
		page.Visible = key == tab
	end
end

local function closeLocal()
	isOpen = false
	if drawerFrame then drawerFrame.Visible = false end
	refreshToggleVisual()
end

function CityChaosUi.SetOpen(open: boolean)
	if open then
		if isOpen then return end
		isOpen = true
		if drawerFrame then drawerFrame.Visible = true end
		refreshToggleVisual()
		ModalManager.Open(MODAL_ID)
	else
		if isOpen then
			ModalManager.Close(MODAL_ID)
		else
			closeLocal()
		end
	end
end

local function applyBreachSnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local typed = snapshot :: Types.BreachStateSnapshot
	breachActive = typed.ActiveBreach ~= nil
	if breachPanel then breachPanel.Update(typed) end
	BreachBannerAndFx.UpdateBreach(typed)
	refreshToggleVisual()
end

local function applyCoopSnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local typed = snapshot :: Types.CoopStateSnapshot
	coopModeActive = typed.ActiveMode ~= "FreeRoam"
	if coopPanel then coopPanel.Update(typed) end
	BreachBannerAndFx.UpdateCoop(typed)
	refreshToggleVisual()
end

local function makeCallbacks(): CityChaosPanels.PanelCallbacks
	return {
		OnTeleportDistrict = function(id: string) Remotes.get(Remotes.Names.RequestTeleportDistrict):FireServer(id) end,
		OnDistrictAction = function(id: Types.DistrictId) Remotes.get(Remotes.Names.RequestTriggerDistrictAction):FireServer(id) end,
		OnResetDistrict = function(id: Types.DistrictId) Remotes.get(Remotes.Names.RequestResetDistrict):FireServer(id) end,
		OnTriggerBreach = function(id: Types.BreachId) Remotes.get(Remotes.Names.RequestTriggerBreach):FireServer(id) end,
		OnClaimCrate = function() Remotes.get(Remotes.Names.RequestClaimBlueprintCrate):FireServer() end,
		OnCoopAction = function(action: string, payload: { [string]: any }?)
			Remotes.get(Remotes.Names.RequestCoopAction):FireServer(action, payload)
		end,
	}
end

function CityChaosUi.Init(deps: CityChaosDeps?)
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "CityChaosGui", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 14
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	-- Anchored identically to TopLeftStatus (12, 10) with matching responsive UIScale; placed at X=248 (10px clear of Dummies counter).
	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "CityToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, connections)

	local cityBtn = UiTheme.makeButton(dockAnchor, "CITY [C]", C.PanelBg, UDim2.fromOffset(108, 34), 12, 10)
	cityBtn.Name, cityBtn.Position = "CityToggleBtn", UDim2.fromOffset(248, 0)
	local existingStroke = cityBtn:FindFirstChildOfClass("UIStroke")
	if existingStroke then
		existingStroke.Color, existingStroke.Thickness, existingStroke.Transparency = C.AccentOrange, 1.6, 0.15
	end
	UiTheme.attachButtonIcon(cityBtn, CustomAssetIds.GetIcon("HudIcons", "CitySkyline"), 18)
	toggleBtn = cityBtn

	local dot = UiTheme.makePanel(cityBtn, UDim2.fromOffset(8, 8), UDim2.new(1, -13, 0, 5), C.AccentRed, 0, 4)
	dot.Name, dot.Visible = "LiveEventDot", false
	liveDot = dot
	table.insert(connections, cityBtn.Activated:Connect(function() CityChaosUi.SetOpen(not isOpen) end))

	local drawer = UiTheme.makePanel(gui, UDim2.fromOffset(424, 386), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.06, 12)
	drawer.Name, drawer.AnchorPoint, drawer.Visible, drawer.SelectionGroup = "CityChaosDrawer", Vector2.new(0.5, 0.5), false, true
	UiTheme.addStroke(drawer, C.AccentOrange, 1.8, 0.2)
	UiTheme.addPadding(drawer, 12, 10)
	UiTheme.attachResponsiveScale(drawer, connections)
	drawerFrame = drawer

	local titleLbl = UiTheme.makeLabel(drawer, "CITY CHAOS & CO-OP", 15, true, C.AccentGold)
	titleLbl.Size = UDim2.new(1, -34, 0, 24)
	local closeBtn = UiTheme.makeButton(drawer, "X", C.PanelLight, UDim2.fromOffset(26, 24), 12, 6)
	closeBtn.AnchorPoint, closeBtn.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	table.insert(connections, closeBtn.Activated:Connect(function() CityChaosUi.SetOpen(false) end))

	local tabBar = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 32), nil, 1)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection, tabLayout.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 6)
	tabLayout.Parent = tabBar

	local tabDefs: { { Key: TabKey, Label: string } } = {
		{ Key = "Districts", Label = "DISTRICTS" },
		{ Key = "Breach", Label = "BREACH" },
		{ Key = "Coop", Label = "CO-OP" },
	}
	for _, def in tabDefs do
		local btn = UiTheme.makeButton(tabBar, def.Label, C.PanelLight, UDim2.new(0.25, -4.5, 1, 0), 11, 7)
		tabButtons[def.Key] = btn
		table.insert(connections, btn.Activated:Connect(function() selectTab(def.Key) end))
		local page = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -68), UDim2.fromOffset(0, 68), nil, 1)
		page.Name, page.Visible = def.Key .. "Page", false
		tabPages[def.Key] = page
	end
	local lobbyTabBtn = UiTheme.makeButton(tabBar, "LOBBY", Color3.fromRGB(22, 42, 68), UDim2.new(0.25, -4.5, 1, 0), 11, 7)
	UiTheme.attachButtonIcon(lobbyTabBtn, CustomAssetIds.GetIcon("HudIcons", "Multiplayer"), 14)
	table.insert(connections, lobbyTabBtn.Activated:Connect(function()
		MultiplayerLobbyUi.SetOpen(true)
	end))

	local callbacks = makeCallbacks()
	CityChaosPanels.BuildDistrictsTab(tabPages.Districts, connections, callbacks)
	breachPanel = CityChaosPanels.BuildBreachTab(tabPages.Breach, connections, callbacks)
	coopPanel = CityChaosPanels.BuildCoopTab(tabPages.Coop, connections, callbacks)
	selectTab("Districts")
	ModalManager.Register(MODAL_ID, {
		Close = closeLocal,
		IsOpen = function(): boolean return isOpen end,
		FocusTarget = tabButtons.Districts or closeBtn,
	})
	BreachBannerAndFx.Init(gui)

	applyBreachSnapshot({ ChaosMeter = 0, ActiveBreach = nil, TimeRemainingSec = 0, CrateActive = false, RareBlueprintsUnlocked = 0 })
	applyCoopSnapshot({
		PartyId = nil, HostUserId = nil, Members = {}, CoopBuildEnabled = false,
		ActiveMode = "FreeRoam", ModeTimeRemainingSec = 0, FactionScores = nil, OnlinePlayers = {},
	})

	table.insert(connections, Remotes.get(Remotes.Names.BreachStateSync).OnClientEvent:Connect(applyBreachSnapshot))
	table.insert(connections, Remotes.get(Remotes.Names.CoopStateSync).OnClientEvent:Connect(applyCoopSnapshot))

	if not deps or deps.BindKeys ~= false then
		ContextActionService:BindAction(ACTION_TOGGLE, function(_name: string, state: Enum.UserInputState)
			if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then
				return Enum.ContextActionResult.Pass
			end
			CityChaosUi.SetOpen(not isOpen)
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.C)
	end
end

function CityChaosUi.Destroy()
	ModalManager.Unregister(MODAL_ID)
	ContextActionService:UnbindAction(ACTION_TOGGLE)
	BreachBannerAndFx.Destroy()
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	drawerFrame, toggleBtn, liveDot, breachPanel, coopPanel = nil, nil, nil, nil, nil
	table.clear(tabButtons); table.clear(tabPages)
	initialized, isOpen, breachActive, coopModeActive = false, false, false, false
end

return CityChaosUi
