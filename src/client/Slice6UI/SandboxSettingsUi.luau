--!strict
-- Pass B Sandbox & Settings 2-Tab Drawer UI (`SANDBOX [G]` top-bar pill + SANDBOX & NPC LOOK tabs).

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
		toggleBtn.TextColor3 = if isOpen then C.PanelBg else C.TextMain
	end
	if drawerPanel then drawerPanel.Visible = isOpen end
	if sandboxPage then sandboxPage.Visible = (activeTab == "Sandbox") end
	if lookPage then lookPage.Visible = (activeTab == "NpcLook") end
	if tabSandboxBtn then tabSandboxBtn.BackgroundColor3 = if activeTab == "Sandbox" then C.AccentBlue else C.PanelLight end
	if tabLookBtn then tabLookBtn.BackgroundColor3 = if activeTab == "NpcLook" then C.AccentPurple else C.PanelLight end
end

local function applyOpen(open: boolean, fromModalManager: boolean)
	if isOpen == open then refreshChrome(); return end
	if not open and not fromModalManager then ModalManager.Close(MODAL_ID); return end
	isOpen = open; refreshChrome()
	if not fromModalManager then ModalManager.Open(MODAL_ID) end
end

local function addToggleRow(parent: Instance, title: string, order: number, getVal: () -> boolean, onClick: () -> (), customText: ((boolean) -> string)?)
	local row = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 34), nil, C.PanelLight, 0.42, 8)
	row.LayoutOrder = order; UiTheme.addPadding(row, 10, 5)
	local lbl = UiTheme.makeLabel(row, title, 12, true, C.TextMain); lbl.Size = UDim2.new(1, -154, 1, 0); constrainText(lbl, 9, 12)
	local btn = UiTheme.makeButton(row, "ON", C.CashGreen, UDim2.fromOffset(146, 24), 11, 6)
	btn.Position = UDim2.new(1, -146, 0.5, -12); constrainText(btn, 9, 11, 4)
	table.insert(connections, btn.Activated:Connect(onClick))
	table.insert(refreshCallbacks, function()
		local on = getVal()
		btn.Text = if customText then customText(on) elseif on then "ON" else "OFF"
		btn.BackgroundColor3 = if on then C.CashGreen else Color3.fromRGB(64, 72, 92)
		btn.TextColor3 = if on then C.PanelBg else C.TextMain
	end)
end

local function addPillRow(parent: Instance, title: string, order: number, items: { { Id: any, Label: string } }, getVal: () -> any, onPick: (any) -> ())
	local row = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 50), nil, C.PanelLight, 0.42, 8)
	row.LayoutOrder = order; UiTheme.addPadding(row, 10, 5)
	local lbl = UiTheme.makeLabel(row, title, 11, true, C.TextMuted); lbl.Size = UDim2.new(1, 0, 0, 14); constrainText(lbl, 9, 11)
	local bar = UiTheme.makePanel(row, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 17), nil, 1)
	local lay = Instance.new("UIListLayout"); lay.FillDirection, lay.Padding, lay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), bar
	local btns: { { Id: any, Btn: TextButton } } = {}
	for _, it in items do
		local b = UiTheme.makeButton(bar, it.Label, C.PanelBg, UDim2.new(1 / #items, -4, 1, 0), 11, 6); constrainText(b, 9, 11, 4)
		table.insert(btns, { Id = it.Id, Btn = b }); table.insert(connections, b.Activated:Connect(function() onPick(it.Id) end))
	end
	table.insert(refreshCallbacks, function()
		local cur = getVal()
		for _, rec in btns do
			local sel = (rec.Id == cur)
			rec.Btn.BackgroundColor3 = if sel then C.AccentBlue else C.PanelBg
			rec.Btn.TextColor3 = if sel then C.TextMain else C.TextMuted
		end
	end)
end

local function addSliderRow(parent: Instance, title: string, order: number, minV: number, maxV: number, step: number, suffix: string, getVal: () -> number, onSet: (number) -> ())
	local row = UiTheme.makePanel(parent, UDim2.new(1, -6, 0, 36), nil, C.PanelLight, 0.42, 8)
	row.LayoutOrder = order; UiTheme.addPadding(row, 10, 5)
	local lbl = UiTheme.makeLabel(row, title, 12, true, C.TextMain); lbl.Size = UDim2.new(0, 118, 1, 0); constrainText(lbl, 9, 12)
	local minus = UiTheme.makeButton(row, "-", C.PanelBg, UDim2.fromOffset(26, 24), 14, 6); minus.Position = UDim2.new(0, 122, 0.5, -12)
	local track = UiTheme.makeButton(row, "", C.PillBg, UDim2.new(1, -242, 0, 12), 10, 6); track.Position = UDim2.new(0, 154, 0.5, -6)
	local fill = UiTheme.makePanel(track, UDim2.fromScale(0.5, 1), nil, C.SlowMoCyan, 0, 6)
	local plus = UiTheme.makeButton(row, "+", C.PanelBg, UDim2.fromOffset(26, 24), 14, 6); plus.Position = UDim2.new(1, -82, 0.5, -12)
	local valLbl = UiTheme.makeLabel(row, "", 11, true, C.SlowMoCyan)
	valLbl.Size, valLbl.Position, valLbl.TextXAlignment = UDim2.fromOffset(50, 24), UDim2.new(1, -50, 0.5, -12), Enum.TextXAlignment.Right; constrainText(valLbl, 9, 11)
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

	local drawer = UiTheme.makePanel(gui, UDim2.fromOffset(456, 416), UDim2.fromScale(0.5, 0.52), C.PanelBg, 0.06, 14)
	drawer.Name, drawer.AnchorPoint, drawer.Visible = "SandboxModalDrawer", Vector2.new(0.5, 0.5), false
	UiTheme.addStroke(drawer, C.SlowMoCyan, 1.8, 0.25); UiTheme.addPadding(drawer, 12, 10)
	UiTheme.attachResponsiveScale(drawer, connections); drawerPanel = drawer

	local hdr = UiTheme.makeLabel(drawer, "SANDBOX & NPC STUDIO", 15, true, C.SlowMoCyan); hdr.Size = UDim2.new(1, -36, 0, 24); constrainText(hdr, 11, 15)
	local closeBtn = UiTheme.makeButton(drawer, "X", C.AccentRed, UDim2.fromOffset(26, 26), 12, 7); closeBtn.Position = UDim2.new(1, -26, 0, 0)
	table.insert(connections, closeBtn.Activated:Connect(function() SandboxSettingsUi.SetOpen(false) end))

	local tabs = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 32), nil, 1)
	local tSb = UiTheme.makeButton(tabs, "SANDBOX", C.AccentBlue, UDim2.new(0.5, -4, 1, 0), 12, 8); constrainText(tSb, 10, 12, 4)
	local tLk = UiTheme.makeButton(tabs, "NPC LOOK", C.PanelLight, UDim2.new(0.5, -4, 1, 0), 12, 8); constrainText(tLk, 10, 12, 4)
	tLk.Position = UDim2.new(0.5, 4, 0, 0); tabSandboxBtn, tabLookBtn = tSb, tLk
	table.insert(connections, tSb.Activated:Connect(function() activeTab = "Sandbox"; refreshChrome() end))
	table.insert(connections, tLk.Activated:Connect(function() activeTab = "NpcLook"; refreshChrome() end))

	local sPage = Instance.new("ScrollingFrame")
	sPage.Size, sPage.Position, sPage.BackgroundTransparency, sPage.BorderSizePixel = UDim2.new(1, 0, 1, -70), UDim2.fromOffset(0, 70), 1, 0
	sPage.ClipsDescendants, sPage.ScrollingDirection, sPage.ScrollBarImageColor3 = true, Enum.ScrollingDirection.Y, C.PanelStroke
	sPage.ScrollBarThickness, sPage.AutomaticCanvasSize, sPage.CanvasSize, sPage.Parent = 4, Enum.AutomaticSize.Y, UDim2.new(), drawer
	local sList = Instance.new("UIListLayout"); sList.Padding, sList.SortOrder, sList.Parent = UDim.new(0, 6), Enum.SortOrder.LayoutOrder, sPage
	local sPad = Instance.new("UIPadding"); sPad.PaddingBottom, sPad.Parent = UDim.new(0, 6), sPage
	sandboxPage = sPage

	-- Consolidated World Quick-Actions bar (moved out of main HUD for a clean screen)
	local utilRow = UiTheme.makePanel(sPage, UDim2.new(1, -6, 0, 32), nil, C.PanelLight, 0.42, 8)
	utilRow.LayoutOrder = 0; UiTheme.addPadding(utilRow, 6, 4)
	local utilLayout = Instance.new("UIListLayout")
	utilLayout.FillDirection, utilLayout.Padding, utilLayout.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), utilRow
	local resetStreetBtn = UiTheme.makeButton(utilRow, "Reset Street", C.PanelBg, UDim2.new(1 / 3, -4, 1, 0), 10, 6); constrainText(resetStreetBtn, 8, 10, 2)
	local resetLabBtn = UiTheme.makeButton(utilRow, "Reset Lab", C.PanelBg, UDim2.new(1 / 3, -4, 1, 0), 10, 6); constrainText(resetLabBtn, 8, 10, 2)
	local clearStarsBtn = UiTheme.makeButton(utilRow, "Clear ★ [K]", C.SlowMoCyan, UDim2.new(1 / 3, -4, 1, 0), 10, 6)
	clearStarsBtn.TextColor3 = C.PanelBg; constrainText(clearStarsBtn, 8, 10, 2)
	table.insert(connections, resetStreetBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestWorldReset):FireServer("Street") end))
	table.insert(connections, resetLabBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestWorldReset):FireServer("Lab") end))
	table.insert(connections, clearStarsBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestMissionAction):FireServer("ClearStars") end))

	addToggleRow(sPage, "Reduced Motion", 1, function()
		return player:GetAttribute("ReducedMotion") == true
	end, function()
		player:SetAttribute("ReducedMotion", player:GetAttribute("ReducedMotion") ~= true)
		refreshAll()
	end)
	addToggleRow(sPage, "Auto-Aim", 1, function() return autoAimOn end, function()
		autoAimOn = not autoAimOn; if depsRef.OnAutoAimChanged then depsRef.OnAutoAimChanged(autoAimOn) end; refreshAll()
	end)
	addToggleRow(sPage, "X-Ray Ragdoll [X]", 2, function()
		return if depsRef.IsXRayEnabled then depsRef.IsXRayEnabled() else state.ViolenceStyle == "CyanXRay"
	end, function()
		local cur = if depsRef.IsXRayEnabled then depsRef.IsXRayEnabled() else false
		if depsRef.OnXRayToggled then depsRef.OnXRayToggled(not cur) end
		refreshAll()
	end)
	addPillRow(sPage, "VIOLENCE / BLOOD STYLE", 2, VIOLENCE_OPTS, function() return state.ViolenceStyle end, function(v) fireRule("ViolenceStyle", v) end)
	addPillRow(sPage, "RAGDOLL COUNT", 3, COUNT_OPTS, function() return state.RagdollCount end, function(v) fireRule("RagdollCount", v) end)
	addPillRow(sPage, "RAGDOLL HOSTILITY", 4, HOSTILITY_OPTS, function() return state.Hostility end, function(v) fireRule("Hostility", v) end)
	addToggleRow(sPage, "Wanted Stars", 5, function() return state.WantedEnabled end, function() fireRule("WantedEnabled", not state.WantedEnabled) end)
	addSliderRow(sPage, "Gravity", 6, 25, 150, 25, "%", function() return state.GravityPercent end, function(v) fireRule("GravityPercent", v) end)
	addSliderRow(sPage, "Run Speed", 7, 10, 36, 2, "", function() return state.RunSpeed end, function(v) fireRule("RunSpeed", v) end)
	addToggleRow(sPage, "Gang Friendly Fire", 8, function() return state.GangFriendlyFire end, function() fireRule("GangFriendlyFire", not state.GangFriendlyFire) end)
	addToggleRow(sPage, "Doctor Mode", 9, function() return doctorActive end, function()
		doctorActive = not doctorActive; if depsRef.OnDoctorModeToggled then depsRef.OnDoctorModeToggled(doctorActive) end; refreshAll()
	end, function(on: boolean) return if on then "DOCTOR MODE: ON" else "DOCTOR MODE: OFF" end)

	local lPage = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -70), UDim2.fromOffset(0, 70), nil, 1)
	lPage.Visible = false; lookPage = lPage; lookTabHandle = SandboxNpcLookTab.Build(lPage, connections, fireRule)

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
