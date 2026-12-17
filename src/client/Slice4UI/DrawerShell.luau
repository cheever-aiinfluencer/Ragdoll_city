--!strict
-- ScreenGui chrome, LAB [L] dock button, responsive UIScale & tab header shell for Slice 4.

local UiKit = require(script.Parent:WaitForChild("UiKit"))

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
	_onDockClick: () -> (),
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

	-- Lab drawer is opened from the consolidated WORLD hub or [L] hotkey (no extra HUD button).
	-- Resize the viewport and scroll the contents instead of shrinking controls.
	local drawer = UiKit.Frame(gui, "AlchemyDrawer", UDim2.fromOffset(586, 486), UDim2.fromScale(0.5, 0.5), T.BgPanel, 0.04)
	drawer.AnchorPoint = Vector2.new(0.5, 0.5)
	drawer.Visible = false
	UiKit.Corner(drawer, 12)
	UiKit.Stroke(drawer, Color3.fromRGB(13,18,41), 3)
	UiKit.Padding(drawer, 8, 8, 8, 8)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = drawer

	local header = UiKit.Frame(drawer, "Header", UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 0), T.BgPanel, 1)
	UiKit.Label(header, "Title", "BIO-LAB", UDim2.new(1,-172,1,0), UDim2.fromOffset(5, 0), 22, T.TextBright, Enum.Font.GothamBlack)
	local badgeBg = UiKit.Frame(header, "CodexPill", UDim2.fromOffset(110, 32), UDim2.new(1, -164, 0.5, -16), Color3.fromRGB(38, 26, 68))
	UiKit.Corner(badgeBg, 6)
	UiKit.Stroke(badgeBg, T.NeonPurple, 1.2)
	local codexBadge = UiKit.Label(badgeBg, "Text", "Codex 0/22", UDim2.fromScale(1, 1), UDim2.new(), 15, T.NeonCyan, Enum.Font.GothamBold, Enum.TextXAlignment.Center)

	local closeBtn = UiKit.Button(header, "CloseBtn", "X", UDim2.fromOffset(44,44), UDim2.new(1,-44,0,0), T.NeonRed, 19, T.TextBright)
	UiKit.Corner(closeBtn, 6)
	table.insert(conns, closeBtn.Activated:Connect(onCloseClick))

	local tabBar = UiKit.Frame(drawer, "TabBar", UDim2.new(1,0,0,44), UDim2.fromOffset(0,51), T.BgPanel, 1)
	local tabList = Instance.new("UIListLayout")
	tabList.FillDirection = Enum.FillDirection.Horizontal
	tabList.Padding = UDim.new(0, 6)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.Parent = tabBar

	local content = UiKit.Frame(drawer, "Content", UDim2.new(1,0,1,-104), UDim2.fromOffset(0,104), T.BgPanel, 1)
	local tabButtons: { [TabKey]: { Btn: TextButton, Stroke: UIStroke } } = {}
	local tabPages: { [TabKey]: Frame } = {}
	for idx, def in TAB_DEFS do
		local tBtn = UiKit.Button(tabBar, "Tab_" .. def.Id, def.Label, UDim2.new(1 / 3, -4, 1, 0), UDim2.new(), T.BgCardDim, 15, T.TextSoft)
		tBtn.LayoutOrder = idx
		UiKit.Corner(tBtn, 7)
		tabButtons[def.Id] = { Btn = tBtn, Stroke = UiKit.Stroke(tBtn, T.StrokeMuted, 1.2) }
		local page = UiKit.Frame(content, "Page_" .. def.Id, UDim2.fromScale(1, 1), UDim2.new(), T.BgPanel, 1)
		page.Visible = (def.Id == "Mixer")
		if def.Id ~= "Codex" then
			local scroll = Instance.new("ScrollingFrame")
			scroll.Name,scroll.BackgroundTransparency,scroll.BorderSizePixel = "Body",1,0
			scroll.Size,scroll.ScrollingDirection = UDim2.fromScale(1,1),Enum.ScrollingDirection.Y
			scroll.CanvasSize = UDim2.fromOffset(0,348)
			scroll.ScrollBarThickness,scroll.ScrollBarImageColor3,scroll.Parent = 4,T.NeonCyan,page
			page = UiKit.Frame(scroll,"Controls",UDim2.new(1,-11,0,344),UDim2.fromOffset(2,2),T.BgPanel,1)
		end
		tabPages[def.Id] = page
		table.insert(conns, tBtn.Activated:Connect(function()
			onSelectTab(def.Id)
		end))
	end

	local function updateScale()
		local cam = workspace.CurrentCamera
		if cam then
			local vp = gui.AbsoluteSize
			drawer.Size = UDim2.fromOffset(math.min(vp.X - 24,586), math.min(vp.Y - 24,486))
		end
	end

	local function applyState(isOpen: boolean, activeTab: TabKey)
		drawer.Visible = isOpen
		for _, def in TAB_DEFS do
			local selected = (def.Id == activeTab)
			local host = content:FindFirstChild("Page_" .. def.Id) :: Frame
			host.Visible = selected
			local tb = tabButtons[def.Id]
			tb.Btn.BackgroundColor3 = if selected then Color3.fromRGB(78, 42, 155) else T.BgCardDim
			tb.Btn.TextColor3 = if selected then T.TextBright else T.TextSoft
			tb.Stroke.Color = if selected then T.NeonCyan else T.StrokeMuted
		end
	end

	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale))
	task.defer(updateScale)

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
