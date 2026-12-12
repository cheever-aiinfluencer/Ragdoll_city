--!strict
-- ScreenGui chrome, LAB [L] dock button, responsive UIScale & tab header shell for Slice 4.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

export type TabKey = "Mixer" | "Codex" | "BodyScan"

export type TabPages = {
	Mixer: Frame,
	Codex: Frame,
	BodyScan: Frame,
}

export type ShellHandle = {
	Gui: ScreenGui,
	CodexBadge: TextLabel,
	TabPages: TabPages,
	Connections: { RBXScriptConnection },
	ApplyState: (isOpen: boolean, activeTab: TabKey) -> (),
	UpdateScale: () -> (),
}

local T = UiKit.Theme

local TAB_DEFS: { { Id: TabKey, Label: string } } = {
	{ Id = "Mixer", Label = "Mixer" },
	{ Id = "Codex", Label = "Codex" },
	{ Id = "BodyScan", Label = "Body Scan" },
}

local DrawerShell = {}

function DrawerShell.NormalizeTab(tabName: string?): TabKey
	if tabName == "Codex" then
		return "Codex"
	elseif tabName == "BodyScan" or tabName == "Scan" or tabName == "Prosthetics" then
		return "BodyScan"
	end
	return "Mixer"
end

function DrawerShell.Build(
	playerGui: Instance,
	onDockClick: () -> (),
	onCloseClick: () -> (),
	onSelectTab: (tab: TabKey) -> ()
): ShellHandle
	local conns: { RBXScriptConnection } = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "RagdollAlchemyUi"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 13
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Left-edge unified dock button (LayoutOrder = 3)
	local leftDock = UiTheme.getLeftDock(playerGui)
	local dock = UiKit.Button(leftDock, "LabDockBtn", "LAB [L]", UDim2.fromOffset(112, 28), UDim2.new(), Color3.fromRGB(34, 22, 58), 12, T.TextBright)
	dock.LayoutOrder = 3
	UiKit.Corner(dock, 8)
	local dockStroke = UiKit.Stroke(dock, T.NeonPurple, 1.8)
	UiTheme.attachButtonIcon(dock, CustomAssetIds.GetIcon("HudIcons", "LabFlask"), 16)
	table.insert(conns, dock.MouseButton1Click:Connect(onDockClick))
	gui.Destroying:Connect(function()
		if dock.Parent then dock:Destroy() end
	end)

	-- Tabbed 3-panel Lab Drawer (380x360 with responsive UIScale clamp)
	local drawer = UiKit.Frame(gui, "AlchemyDrawer", UDim2.fromOffset(380, 360), UDim2.new(0, 126, 0.48, 0), T.BgPanel, 0.04)
	drawer.AnchorPoint = Vector2.new(0, 0.5)
	drawer.Visible = false
	UiKit.Corner(drawer, 12)
	UiKit.Stroke(drawer, T.NeonPurple, 1.8, 0.15)
	UiKit.Padding(drawer, 8, 8, 8, 8)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = drawer

	local header = UiKit.Frame(drawer, "Header", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 0), T.BgPanel, 1)
	UiKit.Label(header, "Title", "BIO-LAB ALCHEMY", UDim2.fromScale(0.5, 1), UDim2.fromOffset(2, 0), 14, T.NeonCyan, Enum.Font.GothamBlack)
	local badgeBg = UiKit.Frame(header, "CodexPill", UDim2.fromOffset(96, 22), UDim2.new(1, -126, 0.5, -11), Color3.fromRGB(38, 26, 68))
	UiKit.Corner(badgeBg, 6)
	UiKit.Stroke(badgeBg, T.NeonPurple, 1.2)
	local codexBadge = UiKit.Label(badgeBg, "Text", "Codex 0/22", UDim2.fromScale(1, 1), UDim2.new(), 11, T.NeonCyan, Enum.Font.GothamBold, Enum.TextXAlignment.Center)

	local closeBtn = UiKit.Button(header, "CloseBtn", "X", UDim2.fromOffset(24, 24), UDim2.new(1, -24, 0.5, -12), Color3.fromRGB(56, 30, 48), 12, T.TextBright)
	UiKit.Corner(closeBtn, 6)
	table.insert(conns, closeBtn.MouseButton1Click:Connect(onCloseClick))

	local tabBar = UiKit.Frame(drawer, "TabBar", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 34), T.BgPanel, 1)
	local tabList = Instance.new("UIListLayout")
	tabList.FillDirection = Enum.FillDirection.Horizontal
	tabList.Padding = UDim.new(0, 6)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.Parent = tabBar

	local content = UiKit.Frame(drawer, "Content", UDim2.new(1, 0, 1, -68), UDim2.fromOffset(0, 68), T.BgPanel, 1)
	local tabButtons: { [TabKey]: { Btn: TextButton, Stroke: UIStroke } } = {}
	local tabPages: { [TabKey]: Frame } = {}
	for idx, def in TAB_DEFS do
		local tBtn = UiKit.Button(tabBar, "Tab_" .. def.Id, def.Label, UDim2.new(1 / 3, -4, 1, 0), UDim2.new(), T.BgCardDim, 12, T.TextSoft)
		tBtn.LayoutOrder = idx
		UiKit.Corner(tBtn, 7)
		tabButtons[def.Id] = { Btn = tBtn, Stroke = UiKit.Stroke(tBtn, T.StrokeMuted, 1.2) }
		local page = UiKit.Frame(content, "Page_" .. def.Id, UDim2.fromScale(1, 1), UDim2.new(), T.BgPanel, 1)
		page.Visible = (def.Id == "Mixer")
		tabPages[def.Id] = page
		table.insert(conns, tBtn.MouseButton1Click:Connect(function()
			onSelectTab(def.Id)
		end))
	end

	local function updateScale()
		local cam = workspace.CurrentCamera
		if cam then
			local vp = cam.ViewportSize
			scale.Scale = math.clamp(math.min((vp.X - 134) / 386, (vp.Y - 40) / 368), 0.62, 1.0)
		end
	end

	local function applyState(isOpen: boolean, activeTab: TabKey)
		drawer.Visible = isOpen
		dock.BackgroundColor3 = if isOpen then Color3.fromRGB(68, 36, 130) else Color3.fromRGB(34, 22, 58)
		dockStroke.Color = if isOpen then T.NeonCyan else T.NeonPurple
		for _, def in TAB_DEFS do
			local selected = (def.Id == activeTab)
			tabPages[def.Id].Visible = selected
			local tb = tabButtons[def.Id]
			tb.Btn.BackgroundColor3 = if selected then Color3.fromRGB(78, 42, 155) else T.BgCardDim
			tb.Btn.TextColor3 = if selected then T.TextBright else T.TextSoft
			tb.Stroke.Color = if selected then T.NeonCyan else T.StrokeMuted
		end
	end

	updateScale()

	return {
		Gui = gui,
		CodexBadge = codexBadge,
		TabPages = {
			Mixer = tabPages.Mixer,
			Codex = tabPages.Codex,
			BodyScan = tabPages.BodyScan,
		},
		Connections = conns,
		ApplyState = applyState,
		UpdateScale = updateScale,
	}
end

return table.freeze(DrawerShell)
