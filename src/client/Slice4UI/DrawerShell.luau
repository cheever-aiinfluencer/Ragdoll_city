--!strict
-- Machined Grey-Steel & Cyan Bio-Lab Terminal shell (Mixer / Codex / Body Scan tabs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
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
	{ Id = "Mixer", Label = "SERUM MIXER" },
	{ Id = "Codex", Label = "CODEX" },
	{ Id = "BodyScan", Label = "BODY SCAN" },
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

	local drawer = UiKit.Frame(gui, "AlchemyDrawer", UDim2.fromOffset(620, 504), UDim2.fromScale(0.5, 0.5), T.BgPanel, 0.1)
	drawer.AnchorPoint = Vector2.new(0.5, 0.5)
	drawer.Visible = false
	UiTheme.applyGlass(drawer, T.NeonCyan, {
		CornerRadius = 14,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 6.6,
		TintBottom = false,
		CornerBolts = true,
	})
	UiKit.Padding(drawer, 12, 12, 12, 12)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = drawer

	-- Machined Bio-Lab terminal header strip
	local header = UiKit.Frame(drawer, "Header", UDim2.new(1, 0, 0, 46), UDim2.fromOffset(0, 0), T.BgSlot, 0.24)
	header.ZIndex = 4
	UiKit.Corner(header, 10)
	UiKit.Stroke(header, T.StrokeMuted, 1, 0.45)

	local trim = UiKit.Frame(header, "Trim", UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), T.NeonCyan, 0)
	trim.ZIndex = 5
	UiKit.Corner(trim, 2)

	local flask = CustomAssetIds.GetIcon("HudIcons", "LabFlask")
	if flask then
		UiTheme.makeIcon(header, flask, UDim2.fromOffset(28, 28), UDim2.fromOffset(16, 9), 5)
	end

	UiKit.Label(header, "Title", "BIO-LAB TERMINAL", UDim2.new(1, -220, 0, 22), UDim2.fromOffset(50, 4), 17, T.TextBright, Enum.Font.GothamBlack).ZIndex = 5
	UiKit.Label(header, "Subtitle", "SERUM SYNTHESIS  •  MUTATION CODEX  •  CYBERNETICS", UDim2.new(1, -220, 0, 14), UDim2.fromOffset(50, 26), 9, T.NeonCyan, Enum.Font.GothamBold).ZIndex = 5

	local badgeBg = UiKit.Frame(header, "CodexPill", UDim2.fromOffset(114, 28), UDim2.new(1, -162, 0.5, -14), T.BgPanel, 0.16)
	badgeBg.ZIndex = 5
	UiKit.Corner(badgeBg, 99)
	UiKit.Stroke(badgeBg, T.NeonCyan, 1.1, 0.32)
	local codexBadge = UiKit.Label(badgeBg, "Text", "Codex 0/22", UDim2.fromScale(1, 1), UDim2.new(), 12, T.NeonCyan, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	codexBadge.ZIndex = 6

	local closeBtn = UiKit.Button(header, "CloseBtn", "×", UDim2.fromOffset(34, 34), UDim2.new(1, -40, 0.5, -17), Color3.fromRGB(48, 32, 40), 20, T.NeonRed)
	closeBtn.ZIndex = 6
	UiKit.Corner(closeBtn, 8)
	UiKit.Stroke(closeBtn, T.NeonRed, 1.2, 0.35)
	table.insert(conns, closeBtn.Activated:Connect(onCloseClick))

	-- Segmented steel tab bar
	local tabBar = UiKit.Frame(drawer, "TabBar", UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 54), T.BgSlot, 0.28)
	tabBar.ZIndex = 4
	UiKit.Corner(tabBar, 9)
	UiKit.Padding(tabBar, 3, 3, 3, 3)
	local tabList = Instance.new("UIListLayout")
	tabList.FillDirection = Enum.FillDirection.Horizontal
	tabList.Padding = UDim.new(0, 5)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.Parent = tabBar

	local content = UiKit.Frame(drawer, "Content", UDim2.new(1, 0, 1, -98), UDim2.fromOffset(0, 98), T.BgPanel, 1)
	content.ZIndex = 4
	local tabButtons: { [TabKey]: { Btn: TextButton, Stroke: UIStroke } } = {}
	local tabPages: { [TabKey]: Frame } = {}
	for idx, def in TAB_DEFS do
		local tBtn = UiKit.Button(tabBar, "Tab_" .. def.Id, def.Label, UDim2.new(1 / 3, -4, 1, 0), UDim2.new(), T.BgCardDim, 12, T.TextSoft)
		tBtn.LayoutOrder, tBtn.ZIndex = idx, 5
		UiKit.Corner(tBtn, 7)
		tabButtons[def.Id] = { Btn = tBtn, Stroke = UiKit.Stroke(tBtn, T.StrokeMuted, 1.1, 0.45) }
		local page = UiKit.Frame(content, "Page_" .. def.Id, UDim2.fromScale(1, 1), UDim2.new(), T.BgPanel, 1)
		page.Visible = (def.Id == "Mixer")
		if def.Id ~= "Codex" then
			local scroll = Instance.new("ScrollingFrame")
			scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel = "Body", 1, 0
			scroll.Size, scroll.ScrollingDirection = UDim2.fromScale(1, 1), Enum.ScrollingDirection.Y
			scroll.CanvasSize = UDim2.fromOffset(0, 368)
			scroll.ScrollBarThickness, scroll.ScrollBarImageColor3, scroll.Parent = 4, T.NeonCyan, page
			page = UiKit.Frame(scroll, "Controls", UDim2.new(1, -10, 0, 364), UDim2.fromOffset(2, 2), T.BgPanel, 1)
		end
		tabPages[def.Id] = page
		table.insert(conns, tBtn.Activated:Connect(function()
			onSelectTab(def.Id)
		end))
	end

	local function updateScale()
		local vp = gui.AbsoluteSize
		if vp.X < 1 or vp.Y < 1 then return end
		local ratio = math.clamp(math.min((vp.X - 24) / 620, (vp.Y - 20) / 504), 0.52, 1.05)
		scale.Scale = ratio
		scale:SetAttribute("ResponsiveScale", ratio)
		drawer.Size = UDim2.fromOffset(620, 504)
	end

	local function applyState(isOpen: boolean, activeTab: TabKey)
		drawer.Visible = isOpen
		for _, def in TAB_DEFS do
			local selected = (def.Id == activeTab)
			local host = content:FindFirstChild("Page_" .. def.Id) :: Frame
			host.Visible = selected
			local tb = tabButtons[def.Id]
			tb.Btn.BackgroundColor3 = if selected then T.NeonCyan else T.BgCardDim
			tb.Btn.TextColor3 = if selected then T.BgSlot else T.TextSoft
			tb.Stroke.Color = if selected then T.NeonCyan else T.StrokeMuted
			tb.Stroke.Transparency = if selected then 0.08 else 0.55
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
