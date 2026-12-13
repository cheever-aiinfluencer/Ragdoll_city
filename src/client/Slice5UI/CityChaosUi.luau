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

	-- Top-bar icon slot 4 (x=336, right next to SANDBOX at 280..328)
	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "CityToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, connections)

	local cityBtn = UiTheme.makeIconTile(dockAnchor, "CityToggleBtn", CustomAssetIds.GetIcon("HudIcons", "CitySkyline"), C.AccentOrange, 48, "C", "WORLD & TOOLS", "WORLD")
	cityBtn.Position = UDim2.fromOffset(336, 8)
	toggleBtn = cityBtn

	local dot = UiTheme.makePanel(cityBtn, UDim2.fromOffset(9, 9), UDim2.new(1, -11, 0, 3), C.AccentRed, 0, 5)
	dot.Name, dot.Visible, dot.ZIndex = "LiveEventDot", false, cityBtn.ZIndex + 4
	liveDot = dot
	table.insert(connections, cityBtn.Activated:Connect(function() CityChaosUi.SetOpen(not isOpen) end))

	local drawer = UiTheme.makePanel(gui, UDim2.fromOffset(434, 444), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.06, 12)
	drawer.Name, drawer.AnchorPoint, drawer.Visible, drawer.SelectionGroup = "CityChaosDrawer", Vector2.new(0.5, 0.5), false, true
	UiTheme.addStroke(drawer, C.AccentOrange, 1.8, 0.2)
	UiTheme.addPadding(drawer, 12, 10)
	UiTheme.attachResponsiveScale(drawer, connections)
	drawerFrame = drawer

	local titleLbl = UiTheme.makeLabel(drawer, "WORLD, TOOLS & SPAWNS", 15, true, C.AccentGold)
	titleLbl.Size = UDim2.new(1, -34, 0, 24)
	local closeBtn = UiTheme.makeButton(drawer, "X", C.PanelLight, UDim2.fromOffset(26, 24), 12, 6)
	closeBtn.AnchorPoint, closeBtn.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	table.insert(connections, closeBtn.Activated:Connect(function() CityChaosUi.SetOpen(false) end))

	-- Consolidated Quick Tools & Spawns strip (Lab, Build, Garage, Home, +Ragdoll, +Cop, +Car, Clear ★)
	local toolsRow = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 30), nil, 1)
	local toolsLayout = Instance.new("UIListLayout")
	toolsLayout.FillDirection, toolsLayout.Padding, toolsLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), toolsRow

	local labBtn = UiTheme.makeButton(toolsRow, "LAB [L]", Color3.fromRGB(58, 34, 104), UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	UiTheme.attachButtonIcon(labBtn, CustomAssetIds.GetIcon("HudIcons", "LabFlask"), 15)
	local buildBtn = UiTheme.makeButton(toolsRow, "BUILD [V]", Color3.fromRGB(24, 62, 82), UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	UiTheme.attachButtonIcon(buildBtn, CustomAssetIds.GetIcon("HudIcons", "BuildWrench"), 15)
	local garageBtn = UiTheme.makeButton(toolsRow, "GARAGE", Color3.fromRGB(78, 56, 20), UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	UiTheme.attachButtonIcon(garageBtn, CustomAssetIds.GetIcon("HudIcons", "GarageKey"), 15)
	local homeBtn = UiTheme.makeButton(toolsRow, "HOME [O]", Color3.fromRGB(24, 72, 48), UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	UiTheme.attachButtonIcon(homeBtn, CustomAssetIds.GetIcon("HudIcons", "Safehouse"), 15)

	local spawnRow = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 62), nil, 1)
	local spawnLayout = Instance.new("UIListLayout")
	spawnLayout.FillDirection, spawnLayout.Padding, spawnLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), spawnRow

	local npcBtn = UiTheme.makeButton(spawnRow, "+ NPC", C.CashGreen, UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	npcBtn.TextColor3 = C.PanelBg
	UiTheme.attachButtonIcon(npcBtn, CustomAssetIds.GetIcon("HudIcons", "SpawnRagdoll"), 15)
	local copBtn = UiTheme.makeButton(spawnRow, "+ COP", C.AccentBlue, UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	UiTheme.attachButtonIcon(copBtn, CustomAssetIds.GetIcon("HudIcons", "PoliceBadge"), 15)
	local carBtn = UiTheme.makeButton(spawnRow, "+ CAR", C.AccentOrange, UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	local clearBtn = UiTheme.makeButton(spawnRow, "CLEAR ★", C.SlowMoCyan, UDim2.new(0.25, -4.5, 1, 0), 10, 7)
	clearBtn.TextColor3 = C.PanelBg

	local clientRoot = if script.Parent then script.Parent.Parent else nil
	table.insert(connections, labBtn.Activated:Connect(function()
		CityChaosUi.SetOpen(false)
		local mod = if clientRoot and clientRoot:FindFirstChild("Slice4UI") then clientRoot.Slice4UI:FindFirstChild("AlchemyCodexUi") else nil
		if mod and mod:IsA("ModuleScript") then local ok, m = pcall(require, mod); if ok and m.TogglePanel then m.TogglePanel() end end
	end))
	table.insert(connections, buildBtn.Activated:Connect(function()
		CityChaosUi.SetOpen(false)
		local mod = if clientRoot and clientRoot:FindFirstChild("Slice3UI") then clientRoot.Slice3UI:FindFirstChild("TrapBuilderUi") else nil
		if mod and mod:IsA("ModuleScript") then local ok, m = pcall(require, mod); if ok and m.ToggleBuildMode then m.ToggleBuildMode() end end
	end))
	table.insert(connections, garageBtn.Activated:Connect(function()
		CityChaosUi.SetOpen(false)
		local mod = if clientRoot and clientRoot:FindFirstChild("Slice6UI") then clientRoot.Slice6UI:FindFirstChild("MissionAndPerksUi") else nil
		if mod and mod:IsA("ModuleScript") then local ok, m = pcall(require, mod); if ok and m.OpenGarage then m.OpenGarage() end end
	end))
	table.insert(connections, homeBtn.Activated:Connect(function()
		Remotes.get(Remotes.Names.RequestMissionAction):FireServer("TeleportSafehouse")
	end))
	local nextHothead = false
	table.insert(connections, npcBtn.Activated:Connect(function()
		nextHothead = not nextHothead
		Remotes.get(Remotes.Names.RequestSpawnDummy):FireServer(if nextHothead then "Hothead" else "Coward", "Street")
	end))
	table.insert(connections, copBtn.Activated:Connect(function()
		Remotes.get(Remotes.Names.RequestSpawnDummy):FireServer("Cop", "Street")
	end))
	table.insert(connections, carBtn.Activated:Connect(function()
		Remotes.get(Remotes.Names.RequestSpawnVehicle):FireServer("MuscleCar")
	end))
	table.insert(connections, clearBtn.Activated:Connect(function()
		Remotes.get(Remotes.Names.RequestMissionAction):FireServer("ClearStars")
	end))

	local tabBar = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 96), nil, 1)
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
		local page = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -132), UDim2.fromOffset(0, 132), nil, 1)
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
