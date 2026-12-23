--!strict
-- Sleek Dark Glass + Neon Rose Creator Admin Console [F8] (mounts ONLY for authorized creator / Solo Studio).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds") :: ModuleScript)
local Modal = require(script.Parent:WaitForChild("ModalManager"))
local Theme = require(script.Parent:WaitForChild("UiTheme"))
local Tabs = require(script.Parent:WaitForChild("CreatorAdminTabs"))

local C = Theme.Colors
local MODAL_ID, ACTION_TOGGLE = "CreatorAdmin", "RagdollToggleCreatorAdmin"

return function()
	local player = Players.LocalPlayer
	if not player then return end
	local conns: { RBXScriptConnection } = {}
	local mounted = false

	local function isAllowed(): boolean
		return player:GetAttribute("IsCityAdmin") == true or player:GetAttribute("CityLiveConsole") == true
	end

	local function mount()
		if mounted or not isAllowed() then return end
		local playerGui = player:WaitForChild("PlayerGui")
		if playerGui:FindFirstChild("CityLiveConsole") then mounted = true; return end
		mounted = true

		-- Left Neon Rail ADMIN [F8] tile (positioned cleanly by HudLayout)
		local dockGui = Instance.new("ScreenGui")
		dockGui.Name, dockGui.ResetOnSpawn, dockGui.IgnoreGuiInset = "CreatorAdminDockGui", false, false
		dockGui.ScreenInsets, dockGui.DisplayOrder, dockGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, 14, playerGui
		local dockAnchor = Theme.makePanel(dockGui, UDim2.fromOffset(0, 0), UDim2.fromOffset(14, 244), nil, 1)
		dockAnchor.Name, dockAnchor.ClipsDescendants = "AdminToggleAnchor", false
		Theme.attachResponsiveScale(dockAnchor, conns)
		local adminIcon = CustomAssetIds.GetIcon("HudIcons", "BuildWrench") or CustomAssetIds.GetIcon("HudIcons", "PoliceBadge")
		local toggleTile = Theme.makeIconTile(dockAnchor, "AdminToggleBtn", adminIcon, C.AccentPink, 68, "F8", "ADMIN", "ADMIN")

		-- Sleek Dark Glass Creator Admin Panel
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled = "CityLiveConsole", false, false, false
		gui.ScreenInsets, gui.DisplayOrder, gui.Parent = Enum.ScreenInsets.CoreUISafeInsets, 30, playerGui

		local panel = Theme.makePanel(gui, UDim2.fromOffset(528, 404), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.1, 15)
		panel.Name, panel.AnchorPoint, panel.Visible = "CreatorAdminModal", Vector2.new(0.5, 0.5), false
		Theme.applyGlass(panel, C.AccentPink, { CornerRadius = 15, StrokeThickness = 1.8, SheenPeriod = 5.8, TintBottom = false })
		Theme.addPadding(panel, 14, 12)
		Theme.attachResponsiveScale(panel, conns)

		local title = Theme.makeLabel(panel, "CREATOR ADMIN CONSOLE", 15, true, C.AccentPink)
		title.Size, title.ZIndex = UDim2.new(1, -142, 0, 24), 4
		local badge = Theme.makeLabel(panel, "CREATOR", 10, true, C.PanelBg)
		badge.Size, badge.Position = UDim2.fromOffset(72, 20), UDim2.new(1, -110, 0, 2)
		badge.BackgroundTransparency, badge.BackgroundColor3 = 0, C.AccentPink
		badge.TextXAlignment, badge.ZIndex = Enum.TextXAlignment.Center, 5
		Theme.addCorner(badge, 6)

		local close = Theme.makeButton(panel, "X", C.AccentRed, UDim2.fromOffset(28, 28), 13, 8)
		close.Position, close.ZIndex = UDim2.new(1, -28, 0, -2), 5

		local tabRow = Theme.makePanel(panel, UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 34), nil, 1)
		tabRow.ZIndex = 4
		local tLay = Instance.new("UIGridLayout")
		tLay.CellSize, tLay.CellPadding, tLay.Parent = UDim2.new(1 / 3, -4, 1, 0), UDim2.fromOffset(6, 0), tabRow

		local body = Theme.makePanel(panel, UDim2.new(1, 0, 1, -76), UDim2.fromOffset(0, 74), nil, 1)
		body.ZIndex = 4

		local tabFrames: { [string]: Frame } = {
			Events = Tabs.buildEventsTab(body),
			Players = Tabs.buildPlayersTab(body, conns),
			Spawner = Tabs.buildSpawnerTab(body),
		}
		local tabButtons: { [string]: TextButton } = {}
		local activeTab = "Events"

		local function selectTab(key: string)
			activeTab = key
			for k, f in tabFrames do f.Visible = (k == activeTab) end
			for k, b in tabButtons do
				local sel = k == activeTab
				b.BackgroundColor3 = if sel then C.AccentPink else C.PanelLight
				b.TextColor3 = if sel then C.PanelBg else C.TextMuted
			end
		end

		for _, def in { { "Events", "EVENTS & WORLD" }, { "Players", "PLAYERS & TEST" }, { "Spawner", "SPAWNER & CHAOS" } } do
			local key, label = def[1], def[2]
			local tb = Theme.makeButton(tabRow, label, C.PanelLight, UDim2.new(), 11, 8)
			tb.ZIndex = 5
			tabButtons[key] = tb
			table.insert(conns, tb.Activated:Connect(function()
				Theme.spawnRipple(tb, C.AccentPink)
				selectTab(key)
			end))
		end
		selectTab("Events")

		local function setOpen(open: boolean)
			if open then
				panel.Visible, gui.Enabled = true, true
				Modal.Open(MODAL_ID)
			else
				Modal.Close(MODAL_ID)
			end
		end

		Modal.Register(MODAL_ID, {
			IsOpen = function() return panel.Visible end,
			Close = function() panel.Visible, gui.Enabled = false, false end,
			FocusTarget = close,
		})
		table.insert(conns, toggleTile.Activated:Connect(function() setOpen(not panel.Visible) end))
		table.insert(conns, close.Activated:Connect(function() setOpen(false) end))
		ContextActionService:BindAction(ACTION_TOGGLE, function(_, st)
			if st ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then return Enum.ContextActionResult.Pass end
			setOpen(not panel.Visible)
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.F8)
	end

	player:GetAttributeChangedSignal("IsCityAdmin"):Connect(mount)
	player:GetAttributeChangedSignal("CityLiveConsole"):Connect(mount)
	mount()
end
