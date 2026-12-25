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
local Drawer = require(script.Parent.WorldDrawer)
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
local drawerGui: ScreenGui? = nil
local drawerFrame: Frame? = nil
local latestBreachSnapshot: Types.BreachStateSnapshot? = nil
local latestCoopSnapshot: Types.CoopStateSnapshot? = nil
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
		btn.BackgroundColor3 = if active then C.SlowMoCyan else C.PanelLight
		btn.BackgroundTransparency = if active then 0.04 else 0.26
		btn.TextColor3 = if active then C.SteelDark else C.TextMain
		local stroke = btn:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if active then C.SlowMoCyan else C.PanelStroke
			stroke.Transparency = if active then 0.08 else 0.5
		end
	end
	for key, page in tabPages do
		page.Visible = key == tab
		if page.Visible then
			local scroll = page.Parent :: ScrollingFrame
			scroll.CanvasSize = UDim2.fromOffset(0, page.Position.Y.Offset + page.Size.Y.Offset + 10)
		end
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
		if latestBreachSnapshot and breachPanel then breachPanel.Update(latestBreachSnapshot) end
		if latestCoopSnapshot and coopPanel then coopPanel.Update(latestCoopSnapshot) end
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
	latestBreachSnapshot = typed
	breachActive = typed.ActiveBreach ~= nil
	if isOpen and breachPanel then breachPanel.Update(typed) end
	BreachBannerAndFx.UpdateBreach(typed)
	refreshToggleVisual()
end

local function applyCoopSnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local typed = snapshot :: Types.CoopStateSnapshot
	latestCoopSnapshot = typed
	coopModeActive = typed.ActiveMode ~= "FreeRoam"
	if isOpen and coopPanel then coopPanel.Update(typed) end
	BreachBannerAndFx.UpdateCoop(typed)
	refreshToggleVisual()
end

local function makeCallbacks(): CityChaosPanels.PanelCallbacks
	return {
		OnTeleportDistrict = function(id: string)
			Remotes.get(Remotes.Names.RequestTeleportDistrict):FireServer(id)
			CityChaosUi.SetOpen(false)
		end,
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

	local dGui = Instance.new("ScreenGui")
	dGui.Name, dGui.ResetOnSpawn, dGui.IgnoreGuiInset = "CityChaosDrawerGui", false, false
	dGui.ScreenInsets, dGui.ZIndexBehavior, dGui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 15
	dGui.Parent = gui.Parent
	drawerGui = dGui

	local drawer, body, focus = Drawer.build(dGui,connections,function() CityChaosUi.SetOpen(false) end)
	drawerFrame=drawer
	require(script.Parent.WorldTools)(body,connections,function() CityChaosUi.SetOpen(false) end)
	local tabBar = Drawer.row(body, 166)
	local tabDefs: { { Key: TabKey, Label: string } } = {
		{ Key = "Districts", Label = "DISTRICTS" },
		{ Key = "Breach", Label = "BREACH" },
		{ Key = "Coop", Label = "CO-OP" },
	}
	for _, def in tabDefs do
		local btn = Drawer.action(tabBar, def.Label, C.PanelStroke, nil)
		local trim = btn:FindFirstChild("AccentTrim")
		if trim then trim:Destroy() end
		tabButtons[def.Key] = btn
		table.insert(connections, btn.Activated:Connect(function() selectTab(def.Key) end))
		local page = UiTheme.makePanel(body.Parent :: Instance, UDim2.new(1, -12, 0, if def.Key == "Districts" then 414 else 320), UDim2.fromOffset(4, 214), nil, 1)
		page.Name, page.Visible, page.ZIndex = def.Key .. "Page", false, 4
		tabPages[def.Key] = page
	end
	local lobbyTabBtn = Drawer.action(tabBar, "LOBBY", C.AccentBlue, "Multiplayer")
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
		FocusTarget = focus,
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
	if drawerGui then drawerGui:Destroy(); drawerGui = nil end
	if screenGui then screenGui:Destroy(); screenGui = nil end
	latestBreachSnapshot, latestCoopSnapshot = nil, nil
	drawerFrame, toggleBtn, liveDot, breachPanel, coopPanel = nil, nil, nil, nil, nil
	table.clear(tabButtons); table.clear(tabPages)
	initialized, isOpen, breachActive, coopModeActive = false, false, false, false
end

return CityChaosUi
