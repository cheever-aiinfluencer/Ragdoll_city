--!strict
-- Machined Grey-Steel & Glass Sandbox & NPC Studio 2-Tab Drawer UI (`SANDBOX [G]`).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local ModalManager = require(UIFolder:WaitForChild("ModalManager"))
local UiTheme = require(UIFolder:WaitForChild("UiTheme"))
local SandboxNpcLookTab = require(script.Parent:WaitForChild("SandboxNpcLookTab"))

export type SandboxSettingsDeps = {
	BindKeys: boolean?, OnAutoAimChanged: ((boolean) -> ())?, IsAutoAimEnabled: (() -> boolean)?,
	OnViolenceStyleChanged: ((Types.ViolenceStyle, string) -> ())?,
	OnDoctorModeToggled: ((boolean) -> ())?, IsDoctorModeActive: (() -> boolean)?,
	OnXRayToggled: ((boolean) -> ())?, IsXRayEnabled: (() -> boolean)?,
}

local MODAL_ID, ACTION_TOGGLE, C = "Sandbox", "RagdollToggleSandboxDrawer", UiTheme.Colors
local VIOLENCE_OPTS = {
	{ Id = "MildRed", Label = "Mild Red" }, { Id = "StylizedPurple", Label = "Purple" },
	{ Id = "CyanXRay", Label = "Cyan X-Ray" }, { Id = "Off", Label = "OFF" },
}
local COUNT_OPTS = { { Id = 6, Label = "6" }, { Id = 12, Label = "12" }, { Id = 18, Label = "18" }, { Id = 24, Label = "24" } }
local HOSTILITY_OPTS = {
	{ Id = "Peaceful", Label = "Peaceful" }, { Id = "Normal", Label = "Normal" },
	{ Id = "Aggressive", Label = "Aggressive" }, { Id = "Riot", Label = "Riot" },
}

local SandboxSettingsUi = {}
local initialized, isOpen, autoAimOn, doctorActive = false, false, true, false
local activeTab: "Sandbox" | "NpcLook" = "Sandbox"
local depsRef: SandboxSettingsDeps = {}
local connections: { RBXScriptConnection }, refreshCallbacks: { () -> () } = {}, {}
local guiRef: ScreenGui?, sandboxPage: ScrollingFrame? = nil, nil
local toggleBtn: TextButton?, tabSandboxBtn: TextButton?, tabLookBtn: TextButton? = nil, nil, nil
local drawerPanel: Frame?, lookPage: Frame? = nil, nil
local lookTabHandle: SandboxNpcLookTab.NpcLookTabHandle? = nil

local state: Types.SandboxSettingsSnapshot = {
	ViolenceStyle = "MildRed", RagdollCount = 18, Hostility = "Normal", WantedEnabled = true,
	GravityPercent = 100, RunSpeed = 16, GangFriendlyFire = false,
	NpcBody = "Mixed", NpcFace = "Mixed", OutfitAccent = "Default", BloodColor = "Red",
}

local function constrainText(obj: TextLabel | TextButton, minSz: number, maxSz: number, padX: number?)
	obj.TextScaled, obj.TextTruncate = true, Enum.TextTruncate.AtEnd
	local tc = Instance.new("UITextSizeConstraint"); tc.MinTextSize, tc.MaxTextSize, tc.Parent = minSz, maxSz, obj
	if padX and padX > 0 then UiTheme.addPadding(obj, padX, 0) end
end

local function refreshAll()
	for _, fn in refreshCallbacks do fn() end
	if lookTabHandle then lookTabHandle.Refresh(state) end
end

local function fireRule(key: string, value: any)
	local s: any = state; s[key] = value
	if (key == "ViolenceStyle" or key == "BloodColor") and depsRef.OnViolenceStyleChanged then
		depsRef.OnViolenceStyleChanged(state.ViolenceStyle, state.BloodColor)
	end
	Remotes.get(Remotes.Names.RequestSandboxRule):FireServer(key, value)
	refreshAll()
end

local function refreshChrome()
	if toggleBtn then
		toggleBtn.BackgroundColor3 = if isOpen then C.SlowMoCyan else C.PanelBg
		toggleBtn.TextColor3 = if isOpen then C.SteelDark else C.TextMain
	end
	if drawerPanel then drawerPanel.Visible = isOpen end
	if sandboxPage then sandboxPage.Visible = (activeTab == "Sandbox") end
	if lookPage then lookPage.Visible = (activeTab == "NpcLook") end
	if tabSandboxBtn then
		local on = activeTab == "Sandbox"
		tabSandboxBtn.BackgroundColor3 = if on then C.SlowMoCyan else C.PanelLight
		tabSandboxBtn.TextColor3 = if on then C.SteelDark else C.TextMain
	end
	if tabLookBtn then
		local on = activeTab == "NpcLook"
		tabLookBtn.BackgroundColor3 = if on then C.AccentPurple else C.PanelLight
		tabLookBtn.TextColor3 = if on then C.TextMain else C.TextMuted
	end
end

local function applyOpen(open: boolean, fromModalManager: boolean)
	if isOpen == open then refreshChrome(); return end
	if not open and not fromModalManager then ModalManager.Close(MODAL_ID); return end
	isOpen = open; refreshChrome()
	if not fromModalManager then ModalManager.Open(MODAL_ID) end
end

local function addToggleRow(parent: Instance, title: string, order: number, getVal: () -> boolean, onClick: () -> (), customText: ((boolean) -> string)?)
	local row = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 36), nil, C.PanelLight, 0.24, 9)
	row.LayoutOrder, row.ZIndex = order, 5
	UiTheme.addStroke(row, C.PanelStroke, 1, 0.48)
	UiTheme.addPadding(row, 10, 5)
	local lbl = UiTheme.makeLabel(row, title, 12, true, C.TextMain)
	lbl.Size, lbl.ZIndex = UDim2.new(1, -154, 1, 0), 6; constrainText(lbl, 9, 12)
	local btn = UiTheme.makeButton(row, "ON", C.CashGreen, UDim2.fromOffset(146, 26), 11, 7)
	btn.Position, btn.ZIndex = UDim2.new(1, -146, 0.5, -13), 6; constrainText(btn, 9, 11, 4)
	table.insert(connections, btn.Activated:Connect(onClick))
	table.insert(refreshCallbacks, function()
		local on = getVal()
		btn.Text = if customText then customText(on) elseif on then "ENABLED" else "OFF"
		btn.BackgroundColor3 = if on then C.CashGreen else C.SteelDark
		btn.TextColor3 = if on then C.SteelDark else C.TextMuted
		local st = btn:FindFirstChildOfClass("UIStroke")
		if st then st.Color = if on then C.CashGreen else C.PanelStroke end
	end)
end

local function addPillRow(parent: Instance, title: string, order: number, items: { { Id: any, Label: string } }, getVal: () -> any, onPick: (any) -> ())
	local row = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 54), nil, C.PanelLight, 0.24, 9)
	row.LayoutOrder, row.ZIndex = order, 5
	UiTheme.addStroke(row, C.PanelStroke, 1, 0.48)
	UiTheme.addPadding(row, 10, 6)
	local lbl = UiTheme.makeLabel(row, title, 10, true, C.TextMuted)
	lbl.Size, lbl.ZIndex = UDim2.new(1, 0, 0, 14), 6; constrainText(lbl, 9, 11)
	local bar = UiTheme.makePanel(row, UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 18), nil, 1)
	bar.ZIndex = 6
	local lay = Instance.new("UIListLayout"); lay.FillDirection, lay.Padding, lay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), bar
	local btns: { { Id: any, Btn: TextButton } } = {}
	for _, it in items do
		local b = UiTheme.makeButton(bar, it.Label, C.SteelDark, UDim2.new(1 / #items, -4, 1, 0), 11, 7)
		b.ZIndex = 7; constrainText(b, 9, 11, 4)
		table.insert(btns, { Id = it.Id, Btn = b }); table.insert(connections, b.Activated:Connect(function() onPick(it.Id) end))
	end
	table.insert(refreshCallbacks, function()
		local cur = getVal()
		for _, rec in btns do
			local sel = (rec.Id == cur)
			rec.Btn.BackgroundColor3 = if sel then C.SlowMoCyan else C.SteelDark
			rec.Btn.TextColor3 = if sel then C.SteelDark else C.TextMuted
			local st = rec.Btn:FindFirstChildOfClass("UIStroke")
			if st then st.Color = if sel then C.SlowMoCyan else C.PanelStroke end
		end
	end)
end

local function addSliderRow(parent: Instance, title: string, order: number, minV: number, maxV: number, step: number, suffix: string, getVal: () -> number, onSet: (number) -> ())
	local row = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 38), nil, C.PanelLight, 0.24, 9)
	row.LayoutOrder, row.ZIndex = order, 5
	UiTheme.addStroke(row, C.PanelStroke, 1, 0.48)
	UiTheme.addPadding(row, 10, 5)
	local lbl = UiTheme.makeLabel(row, title, 12, true, C.TextMain)
	lbl.Size, lbl.ZIndex = UDim2.new(0, 116, 1, 0), 6; constrainText(lbl, 9, 12)
	local minus = UiTheme.makeButton(row, "-", C.SteelDark, UDim2.fromOffset(26, 26), 14, 7)
	minus.Position, minus.ZIndex = UDim2.new(0, 120, 0.5, -13), 6
	local track = UiTheme.makeButton(row, "", C.SteelDark, UDim2.new(1, -242, 0, 12), 10, 6)
	track.Position, track.ZIndex = UDim2.new(0, 152, 0.5, -6), 6
	local fill = UiTheme.makePanel(track, UDim2.fromScale(0.5, 1), nil, C.SlowMoCyan, 0, 6)
	fill.ZIndex = 7
	local plus = UiTheme.makeButton(row, "+", C.SteelDark, UDim2.fromOffset(26, 26), 14, 7)
	plus.Position, plus.ZIndex = UDim2.new(1, -82, 0.5, -13), 6
	local valLbl = UiTheme.makeLabel(row, "", 11, true, C.SlowMoCyan)
	valLbl.Size, valLbl.Position, valLbl.TextXAlignment, valLbl.ZIndex =
		UDim2.fromOffset(50, 24), UDim2.new(1, -50, 0.5, -12), Enum.TextXAlignment.Right, 6; constrainText(valLbl, 9, 11)
	local function setClamped(v: number) onSet(math.clamp(math.floor((v - minV) / step + 0.5) * step + minV, minV, maxV)) end
	table.insert(connections, minus.Activated:Connect(function() setClamped(getVal() - step) end))
	table.insert(connections, plus.Activated:Connect(function() setClamped(getVal() + step) end))
	table.insert(connections, track.InputBegan:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			setClamped(minV + math.clamp((inp.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1) * (maxV - minV))
		end
	end))
	table.insert(refreshCallbacks, function()
		local cur = math.clamp(getVal(), minV, maxV)
		fill.Size = UDim2.fromScale((cur - minV) / math.max(1, maxV - minV), 1); valLbl.Text = tostring(cur) .. suffix
	end)
end

function SandboxSettingsUi.SetOpen(open: boolean) applyOpen(open, false) end
function SandboxSettingsUi.GetState(): Types.SandboxSettingsSnapshot return table.clone(state) end
function SandboxSettingsUi.SetDoctorBadge(active: boolean) doctorActive = active; refreshAll() end

function SandboxSettingsUi.Init(deps: SandboxSettingsDeps?)
	if initialized then return end
	initialized, depsRef = true, deps or {}
	autoAimOn = if depsRef.IsAutoAimEnabled then depsRef.IsAutoAimEnabled() else true
	doctorActive = if depsRef.IsDoctorModeActive then depsRef.IsDoctorModeActive() else false
	local player = Players.LocalPlayer; if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "Slice6SandboxGui", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 16
	gui.Parent = player:WaitForChild("PlayerGui"); guiRef = gui

	local dockAnchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.fromOffset(12, 10), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "SandboxToggleAnchor", false; UiTheme.attachResponsiveScale(dockAnchor, connections)
	local btn = UiTheme.makeIconTile(dockAnchor, "SandboxToggleBtn", CustomAssetIds.GetIcon("HudIcons", "SandboxSliders"), C.SlowMoCyan, 48, "G", "SANDBOX", "SANDBOX")
	btn.Position = UDim2.fromOffset(280, 8); toggleBtn = btn
	table.insert(connections, btn.Activated:Connect(function() SandboxSettingsUi.SetOpen(not isOpen) end))

	local drawer = UiTheme.makePanel(gui, UDim2.fromOffset(504, 460), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.1, 14)
	drawer.Name, drawer.AnchorPoint, drawer.Visible = "SandboxModalDrawer", Vector2.new(0.5, 0.5), false
	UiTheme.applyGlass(drawer, C.SlowMoCyan, {
		CornerRadius = 14,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 6.2,
		TintBottom = false,
		CornerBolts = true,
	})
	UiTheme.addPadding(drawer, 12, 12)
	drawerPanel = drawer

	local scale = Instance.new("UIScale")
	scale.Parent = drawer
	local function fitDrawer()
		local vp = gui.AbsoluteSize
		if vp.X < 1 or vp.Y < 1 then return end
		local ratio = math.clamp(math.min((vp.X - 24) / 504, (vp.Y - 20) / 460), 0.52, 1.08)
		scale.Scale = ratio
		scale:SetAttribute("ResponsiveScale", ratio)
	end
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDrawer))
	fitDrawer()

	-- Machined header strip
	local header = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 0), C.SteelDark, 0.22, 10)
	header.ZIndex = 4
	UiTheme.addStroke(header, C.PanelStroke, 1, 0.45)
	UiTheme.makePanel(header, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), C.SlowMoCyan, 0, 2).ZIndex = 5
	local slidersIcon = CustomAssetIds.GetIcon("HudIcons", "SandboxSliders")
	if slidersIcon then
		UiTheme.makeIcon(header, slidersIcon, UDim2.fromOffset(24, 24), UDim2.fromOffset(16, 10), 5)
	end
	local hdr = UiTheme.makeLabel(header, "SANDBOX & NPC STUDIO", 16, true, C.TextMain)
	hdr.Font, hdr.Position, hdr.Size, hdr.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(46, 0), UDim2.new(1, -96, 1, 0), 5
	constrainText(hdr, 12, 16)

	local closeBtn = UiTheme.makeButton(header, "×", Color3.fromRGB(48, 32, 40), UDim2.fromOffset(34, 34), 20, 8)
	closeBtn.Position, closeBtn.TextColor3, closeBtn.ZIndex = UDim2.new(1, -40, 0.5, -17), C.AccentRed, 6
	local cStroke = closeBtn:FindFirstChildOfClass("UIStroke")
	if cStroke then cStroke.Color, cStroke.Transparency = C.AccentRed, 0.35 end
	table.insert(connections, closeBtn.Activated:Connect(function() SandboxSettingsUi.SetOpen(false) end))

	-- Segmented tab bar
	local tabs = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 52), C.SteelDark, 0.22, 9)
	tabs.ZIndex = 4; UiTheme.addPadding(tabs, 3, 3)
	local tSb = UiTheme.makeButton(tabs, "SANDBOX RULES", C.SlowMoCyan, UDim2.new(0.5, -3, 1, 0), 12, 7)
	tSb.ZIndex = 5; constrainText(tSb, 10, 12, 4)
	local tLk = UiTheme.makeButton(tabs, "NPC LOOK STUDIO", C.PanelLight, UDim2.new(0.5, -3, 1, 0), 12, 7)
	tLk.Position, tLk.ZIndex = UDim2.new(0.5, 3, 0, 0), 5; constrainText(tLk, 10, 12, 4)
	tabSandboxBtn, tabLookBtn = tSb, tLk
	table.insert(connections, tSb.Activated:Connect(function() activeTab = "Sandbox"; refreshChrome() end))
	table.insert(connections, tLk.Activated:Connect(function() activeTab = "NpcLook"; refreshChrome() end))

	local sPage = Instance.new("ScrollingFrame")
	sPage.Size, sPage.Position, sPage.BackgroundTransparency, sPage.BorderSizePixel = UDim2.new(1, 0, 1, -96), UDim2.fromOffset(0, 96), 1, 0
	sPage.ClipsDescendants, sPage.ScrollingDirection, sPage.ScrollBarImageColor3, sPage.ZIndex = true, Enum.ScrollingDirection.Y, C.SlowMoCyan, 4
	sPage.ScrollBarThickness, sPage.AutomaticCanvasSize, sPage.CanvasSize, sPage.Parent = 4, Enum.AutomaticSize.Y, UDim2.new(), drawer
	local sList = Instance.new("UIListLayout"); sList.Padding, sList.SortOrder, sList.Parent = UDim.new(0, 6), Enum.SortOrder.LayoutOrder, sPage
	local sPad = Instance.new("UIPadding"); sPad.PaddingBottom, sPad.Parent = UDim.new(0, 6), sPage
	sandboxPage = sPage

	-- World Quick-Actions row
	local utilRow = UiTheme.makePanel(sPage, UDim2.new(1, -6, 0, 36), nil, C.SteelDark, 0.2, 9)
	utilRow.LayoutOrder, utilRow.ZIndex = 0, 5; UiTheme.addPadding(utilRow, 5, 5)
	local utilLayout = Instance.new("UIListLayout")
	utilLayout.FillDirection, utilLayout.Padding, utilLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), utilRow
	local resetStreetBtn = UiTheme.makeButton(utilRow, "RESET STREET", C.PanelLight, UDim2.new(1 / 3, -4, 1, 0), 10, 7)
	resetStreetBtn.ZIndex = 6; constrainText(resetStreetBtn, 8, 10, 2)
	local resetLabBtn = UiTheme.makeButton(utilRow, "RESET LAB", C.PanelLight, UDim2.new(1 / 3, -4, 1, 0), 10, 7)
	resetLabBtn.ZIndex = 6; constrainText(resetLabBtn, 8, 10, 2)
	local clearStarsBtn = UiTheme.makeButton(utilRow, "CLEAR ★ [K]", C.SlowMoCyan, UDim2.new(1 / 3, -4, 1, 0), 10, 7)
	clearStarsBtn.TextColor3, clearStarsBtn.ZIndex = C.SteelDark, 6; constrainText(clearStarsBtn, 8, 10, 2)
	table.insert(connections, resetStreetBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestWorldReset):FireServer("Street") end))
	table.insert(connections, resetLabBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestWorldReset):FireServer("Lab") end))
	table.insert(connections, clearStarsBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestMissionAction):FireServer("ClearStars") end))

	addToggleRow(sPage, "Reduced Motion", 1, function()
		return player:GetAttribute("ReducedMotion") == true
	end, function()
		player:SetAttribute("ReducedMotion", player:GetAttribute("ReducedMotion") ~= true)
		refreshAll()
	end)
	addToggleRow(sPage, "Auto-Aim", 2, function() return autoAimOn end, function()
		autoAimOn = not autoAimOn; if depsRef.OnAutoAimChanged then depsRef.OnAutoAimChanged(autoAimOn) end; refreshAll()
	end)
	addToggleRow(sPage, "X-Ray Ragdoll [X]", 3, function()
		return if depsRef.IsXRayEnabled then depsRef.IsXRayEnabled() else state.ViolenceStyle == "CyanXRay"
	end, function()
		local cur = if depsRef.IsXRayEnabled then depsRef.IsXRayEnabled() else false
		if depsRef.OnXRayToggled then depsRef.OnXRayToggled(not cur) end
		refreshAll()
	end)
	addPillRow(sPage, "VIOLENCE / BLOOD STYLE", 4, VIOLENCE_OPTS, function() return state.ViolenceStyle end, function(v) fireRule("ViolenceStyle", v) end)
	addPillRow(sPage, "RAGDOLL COUNT", 5, COUNT_OPTS, function() return state.RagdollCount end, function(v) fireRule("RagdollCount", v) end)
	addPillRow(sPage, "RAGDOLL HOSTILITY", 6, HOSTILITY_OPTS, function() return state.Hostility end, function(v) fireRule("Hostility", v) end)
	addToggleRow(sPage, "Wanted Stars", 7, function() return state.WantedEnabled end, function() fireRule("WantedEnabled", not state.WantedEnabled) end)
	addSliderRow(sPage, "Gravity", 8, 25, 150, 25, "%", function() return state.GravityPercent end, function(v) fireRule("GravityPercent", v) end)
	addSliderRow(sPage, "Run Speed", 9, 10, 36, 2, "", function() return state.RunSpeed end, function(v) fireRule("RunSpeed", v) end)
	addToggleRow(sPage, "Gang Friendly Fire", 10, function() return state.GangFriendlyFire end, function() fireRule("GangFriendlyFire", not state.GangFriendlyFire) end)
	addToggleRow(sPage, "Doctor Mode", 11, function() return doctorActive end, function()
		doctorActive = not doctorActive; if depsRef.OnDoctorModeToggled then depsRef.OnDoctorModeToggled(doctorActive) end; refreshAll()
	end, function(on: boolean) return if on then "DOCTOR MODE: ON" else "DOCTOR MODE: OFF" end)

	local lPage = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -96), UDim2.fromOffset(0, 96), nil, 1)
	lPage.Visible, lPage.ZIndex = false, 4; lookPage = lPage; lookTabHandle = SandboxNpcLookTab.Build(lPage, connections, fireRule)

	ModalManager.Register(MODAL_ID, { Close = function() applyOpen(false, true) end, IsOpen = function(): boolean return isOpen end, FocusTarget = tSb })

	table.insert(connections, Remotes.get(Remotes.Names.SandboxStateSync).OnClientEvent:Connect(function(snap: any)
		if typeof(snap) ~= "table" then return end
		state = table.clone(snap :: Types.SandboxSettingsSnapshot)
		if depsRef.OnViolenceStyleChanged then depsRef.OnViolenceStyleChanged(state.ViolenceStyle, state.BloodColor) end
		refreshAll()
	end))
	if depsRef.BindKeys ~= false then
		ContextActionService:BindAction(ACTION_TOGGLE, function(_name: string, inputState: Enum.UserInputState)
			if inputState ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then return Enum.ContextActionResult.Pass end
			SandboxSettingsUi.SetOpen(not isOpen); return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.G)
	end
	refreshAll(); refreshChrome()
end

function SandboxSettingsUi.Destroy()
	ModalManager.Unregister(MODAL_ID)
	if depsRef.BindKeys ~= false then ContextActionService:UnbindAction(ACTION_TOGGLE) end
	for _, c in connections do c:Disconnect() end
	table.clear(connections); table.clear(refreshCallbacks)
	if guiRef then guiRef:Destroy(); guiRef = nil end
	toggleBtn, tabSandboxBtn, tabLookBtn, drawerPanel, lookPage, sandboxPage, lookTabHandle = nil, nil, nil, nil, nil, nil, nil
	initialized, isOpen = false, false
end

return SandboxSettingsUi
