--!strict
-- Fighter Dojo modal [Y], Left Neon Rail Dojo tile, and Unified Hotbar 5-8 Special Move slots with liquid-glass ripples.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds") :: ModuleScript)
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local ModalManager = require(script.Parent:WaitForChild("ModalManager"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

type MoveSlotRef = { Btn: TextButton, Stroke: UIStroke, Accent: Frame, Title: TextLabel, Sub: TextLabel, CdFill: Frame, CdText: TextLabel }
local C = UiTheme.Colors
local MODAL_ID, ACTION_TOGGLE = "FighterDojo", "RagdollToggleFighterDojo"

local FighterDojoUi = {}
local initialized, isOpen = false, false
local connections: { RBXScriptConnection } = {}
local modalGui: ScreenGui?, dockGui: ScreenGui? = nil, nil
local drawerFrame: Frame? = nil
local rankLabel: TextLabel?, xpFill: Frame?, xpLabel: TextLabel? = nil, nil, nil
local moveRowBtns: { [string]: TextButton } = {}
local barSlots: { [string]: MoveSlotRef } = {}

local function getLookDir(): Vector3
	local cam = Workspace.CurrentCamera
	if cam then return cam.CFrame.LookVector end
	local p = Players.LocalPlayer
	local r = if p and p.Character then p.Character:FindFirstChild("HumanoidRootPart") else nil
	return if r and r:IsA("BasePart") then r.CFrame.LookVector else Vector3.new(0, 0, -1)
end

local function parseUnlocked(player: Player): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local raw = player:GetAttribute("FighterMoves")
	if type(raw) == "string" and raw ~= "" then
		for id in string.gmatch(raw, "[^,]+") do out[id] = true end
	end
	return out
end

local function fireMove(moveId: FighterMoves.FighterMoveId)
	Remotes.get(Remotes.Names.RequestMelee):FireServer("Special:" .. moveId, getLookDir())
end

local function fireBuy(moveId: FighterMoves.FighterMoveId)
	Remotes.get(Remotes.Names.RequestMelee):FireServer("UnlockMove", moveId)
end

local function refresh()
	local p = Players.LocalPlayer
	if not p then return end
	local xp = tonumber(p:GetAttribute("FighterXp")) or 0
	local rank, nextRank = FighterMoves.GetRankForXp(xp)
	local unlocked = parseUnlocked(p)
	local now = Workspace:GetServerTimeNow()

	if drawerFrame then drawerFrame.Visible = isOpen end
	if modalGui then modalGui.Enabled = isOpen end

	if rankLabel then rankLabel.Text = string.format("RANK %d • %s", rank.Rank, rank.Title) end
	if xpLabel then
		xpLabel.Text = if nextRank then string.format("%d / %d XP", xp, nextRank.MinXp) else string.format("%d XP • MAX RANK", xp)
	end
	if xpFill then
		local ratio = if nextRank then math.clamp((xp - rank.MinXp) / math.max(1, nextRank.MinXp - rank.MinXp), 0, 1) else 1
		xpFill.Size = UDim2.fromScale(ratio, 1)
	end

	for _, id in FighterMoves.Order do
		local spec = FighterMoves.Catalog[id]
		local owned = unlocked[id] == true
		local cdUntil = tonumber(p:GetAttribute("MoveCd_" .. id)) or 0
		local cdSec = math.max(0, cdUntil - now)
		local cdRem = math.ceil(cdSec)

		local btn = moveRowBtns[id]
		if btn then
			if owned then
				btn.Text = if cdRem > 0 then string.format("CD %ds", cdRem) else string.format("USE [%s]", spec.Hotkey)
				btn.BackgroundColor3 = if cdRem > 0 then C.PanelLight else spec.Color
				btn.TextColor3 = if cdRem > 0 then C.TextMuted else C.PanelBg
			else
				btn.Text = string.format("BUY $%d\nor %d XP", spec.BuyCost, spec.UnlockXp)
				btn.BackgroundColor3 = C.CashGreen
				btn.TextColor3 = C.PanelBg
			end
		end

		local slot = barSlots[id]
		if slot then
			local ready = owned and cdRem == 0
			slot.Btn.BackgroundColor3 = if ready then C.PanelBg else C.PanelLight
			slot.Btn.BackgroundTransparency = if ready then 0.14 else 0.34
			slot.Stroke.Color = if ready then spec.Color else C.PanelStroke
			slot.Stroke.Transparency = if ready then 0.08 else 0.58
			slot.Accent.BackgroundColor3 = if owned then spec.Color else C.PanelStroke
			slot.Title.TextColor3 = if ready then Color3.new(1, 1, 1) else C.TextMuted
			slot.Sub.Text = if not owned then "LOCK" elseif cdRem > 0 then tostring(cdRem) .. "s" else "READY"
			slot.Sub.TextColor3 = if not owned then C.TextMuted elseif cdRem > 0 then C.AccentGold else spec.Color
			local ratio = if owned and cdSec > 0 then math.clamp(cdSec / math.max(spec.CooldownSec, 1), 0, 1) else 0
			slot.CdFill.Visible = ratio > 0
			slot.CdFill.Size = UDim2.fromScale(1, ratio)
			slot.CdText.Visible = owned and cdRem > 0
			if cdRem > 0 then slot.CdText.Text = tostring(cdRem) .. "s" end
		end
	end
end

local function mountUnifiedSlots(host: Frame, p: Player)
	if host:FindFirstChild("MoveSlot_RisingUppercut") then return end
	table.clear(barSlots)
	for idx, id in FighterMoves.Order do
		local spec = FighterMoves.Catalog[id]
		local b = UiTheme.makeButton(host, "", C.PanelLight, UDim2.fromOffset(55, 52), 10, 9)
		b.Name, b.LayoutOrder, b.ClipsDescendants, b.BackgroundTransparency, b.ZIndex = "MoveSlot_" .. id, idx, true, 0.25, 5
		local stroke = b:FindFirstChildOfClass("UIStroke") :: UIStroke
		local acc = UiTheme.makePanel(b, UDim2.new(1, -12, 0, 3), UDim2.fromOffset(6, 2), spec.Color, 0, 2)
		acc.ZIndex = 6
		local keyLbl = UiTheme.makeLabel(b, spec.Hotkey, 9, true, spec.Color)
		keyLbl.Size, keyLbl.Position, keyLbl.ZIndex = UDim2.fromOffset(14, 14), UDim2.fromOffset(4, 5), 7
		local title = UiTheme.makeLabel(b, string.upper(spec.ShortName), 9, true, C.TextMain)
		title.Size, title.Position, title.TextXAlignment, title.ZIndex = UDim2.new(1, -6, 0, 15), UDim2.fromOffset(3, 18), Enum.TextXAlignment.Center, 7
		title.TextTruncate = Enum.TextTruncate.AtEnd
		local sub = UiTheme.makeLabel(b, "LOCK", 8, true, C.TextMuted)
		sub.Size, sub.Position, sub.TextXAlignment, sub.ZIndex = UDim2.new(1, -6, 0, 12), UDim2.fromOffset(3, 35), Enum.TextXAlignment.Center, 7
		local cdFill = UiTheme.makePanel(b, UDim2.fromScale(1, 0), UDim2.fromScale(0, 1), Color3.fromRGB(8, 12, 20), 0.35, 8)
		cdFill.AnchorPoint, cdFill.Visible, cdFill.ZIndex = Vector2.new(0, 1), false, 8
		local cdText = UiTheme.makeLabel(b, "", 12, true, C.AccentGold)
		cdText.Size, cdText.TextXAlignment, cdText.Visible, cdText.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, false, 9
		barSlots[id] = { Btn = b, Stroke = stroke, Accent = acc, Title = title, Sub = sub, CdFill = cdFill, CdText = cdText }
		table.insert(connections, b.Activated:Connect(function()
			UiTheme.spawnRipple(b, spec.Color)
			if parseUnlocked(p)[id] then fireMove(id) else FighterDojoUi.SetOpen(true) end
		end))
	end
	refresh()
end

function FighterDojoUi.SetOpen(open: boolean)
	if isOpen == open then refresh(); return end
	if not open then ModalManager.Close(MODAL_ID); return end
	isOpen = true; refresh(); ModalManager.Open(MODAL_ID)
end

function FighterDojoUi.Init()
	if initialized then return end
	initialized = true
	local p = Players.LocalPlayer
	if not p then return end
	local pg = p:WaitForChild("PlayerGui")

	-- Left Neon Rail Dojo tile [Y] (positioned cleanly by HudLayout)
	local dGui = Instance.new("ScreenGui")
	dGui.Name, dGui.ResetOnSpawn, dGui.IgnoreGuiInset = "FighterDojoDockGui", false, false
	dGui.ScreenInsets, dGui.DisplayOrder, dGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, 14, pg
	dockGui = dGui
	local dockAnchor = UiTheme.makePanel(dGui, UDim2.fromOffset(0, 0), UDim2.fromOffset(14, 92), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "DojoToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, connections)
	local dojoIcon = CustomAssetIds.GetIcon("HudIcons", "Mission") or CustomAssetIds.GetIcon("HudIcons", "SpawnRagdoll")
	local dojoTile = UiTheme.makeIconTile(dockAnchor, "DojoToggleBtn", dojoIcon, C.AccentGold, 68, "Y", "DOJO", "DOJO")
	table.insert(connections, dojoTile.Activated:Connect(function() FighterDojoUi.SetOpen(not isOpen) end))

	-- Attach 5-8 move slots into QuickSlotBar.UnifiedFighterSlots
	local existingHost = pg:FindFirstChild("UnifiedFighterSlots", true)
	if existingHost and existingHost:IsA("Frame") then mountUnifiedSlots(existingHost, p) end
	table.insert(connections, pg.DescendantAdded:Connect(function(inst)
		if inst.Name == "UnifiedFighterSlots" and inst:IsA("Frame") then task.defer(mountUnifiedSlots, inst, p) end
	end))

	-- Sleek Dark Glass Fighter Dojo Modal
	local mGui = Instance.new("ScreenGui")
	mGui.Name, mGui.ResetOnSpawn, mGui.IgnoreGuiInset, mGui.Enabled = "FighterDojoModalGui", false, false, false
	mGui.ScreenInsets, mGui.DisplayOrder, mGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, 18, pg
	modalGui = mGui

	local drawer = UiTheme.makePanel(mGui, UDim2.fromOffset(480, 404), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.1, 15)
	drawer.Name, drawer.AnchorPoint, drawer.Visible = "FighterDojoModal", Vector2.new(0.5, 0.5), false
	UiTheme.applyGlass(drawer, C.AccentGold, { CornerRadius = 15, StrokeThickness = 1.8, SheenPeriod = 6.2, TintBottom = false })
	UiTheme.addPadding(drawer, 14, 12)
	UiTheme.attachResponsiveScale(drawer, connections); drawerFrame = drawer

	local hdr = UiTheme.makeLabel(drawer, "FIGHTER DOJO  •  SPECIAL MOVES", 15, true, C.AccentGold)
	hdr.Size, hdr.ZIndex = UDim2.new(1, -34, 0, 24), 4
	local close = UiTheme.makeButton(drawer, "X", C.AccentRed, UDim2.fromOffset(28, 28), 13, 8)
	close.Position, close.ZIndex = UDim2.new(1, -28, 0, 0), 5
	table.insert(connections, close.Activated:Connect(function() FighterDojoUi.SetOpen(false) end))

	local rankCard = UiTheme.makePanel(drawer, UDim2.new(1, 0, 0, 58), UDim2.fromOffset(0, 32), C.PanelLight, 0.3, 10)
	rankCard.ZIndex = 4; UiTheme.addStroke(rankCard, C.AccentGold, 1.1, 0.55); UiTheme.addPadding(rankCard, 10, 6)
	rankLabel = UiTheme.makeLabel(rankCard, "RANK 1 • Street Rookie", 13, true, C.TextMain)
	rankLabel.Size = UDim2.new(0.6, 0, 0, 18)
	xpLabel = UiTheme.makeLabel(rankCard, "0 / 80 XP", 11, true, C.SlowMoCyan)
	xpLabel.Size, xpLabel.Position, xpLabel.TextXAlignment = UDim2.new(0.4, 0, 0, 18), UDim2.fromScale(0.6, 0), Enum.TextXAlignment.Right
	local xpBg = UiTheme.makePanel(rankCard, UDim2.new(1, 0, 0, 8), UDim2.fromOffset(0, 23), C.PanelBg, 0, 4)
	xpFill = UiTheme.makePanel(xpBg, UDim2.fromScale(0, 1), nil, C.AccentGold, 0, 4)
	local tip = UiTheme.makeLabel(rankCard, "[Z] Prism Tether Spin/Pull-Back • [V / Click] Throw/Slam • [LCtrl] Parry • [LShift] Dodge", 10, false, C.TextMuted)
	tip.Position, tip.Size, tip.TextTruncate = UDim2.fromOffset(0, 35), UDim2.new(1, 0, 0, 14), Enum.TextTruncate.AtEnd

	local listHost = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -100), UDim2.fromOffset(0, 98), nil, 1)
	listHost.ZIndex = 4
	local vLay = Instance.new("UIListLayout"); vLay.Padding, vLay.Parent = UDim.new(0, 7), listHost

	for _, id in FighterMoves.Order do
		local spec = FighterMoves.Catalog[id]
		local row = UiTheme.makePanel(listHost, UDim2.new(1, 0, 0, 62), nil, C.PanelLight, 0.28, 10)
		row.ZIndex = 4; UiTheme.addStroke(row, spec.Color, 1.2, 0.42); UiTheme.addPadding(row, 10, 6)
		local nameL = UiTheme.makeLabel(row, string.format("[%s] %s", spec.Hotkey, spec.Name), 13, true, spec.Color)
		nameL.Size = UDim2.new(1, -112, 0, 18)
		local descL = UiTheme.makeLabel(row, spec.Description, 10, false, C.TextMain)
		descL.Position, descL.Size, descL.TextWrapped = UDim2.fromOffset(0, 20), UDim2.new(1, -112, 0, 30), true
		local actBtn = UiTheme.makeButton(row, "BUY", C.CashGreen, UDim2.fromOffset(102, 42), 11, 8)
		actBtn.AnchorPoint, actBtn.Position, actBtn.TextScaled = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), true
		local ac = Instance.new("UITextSizeConstraint"); ac.MinTextSize, ac.MaxTextSize, ac.Parent = 8, 11, actBtn
		moveRowBtns[id] = actBtn
		table.insert(connections, actBtn.Activated:Connect(function()
			UiTheme.spawnRipple(actBtn, spec.Color)
			if parseUnlocked(p)[id] then FighterDojoUi.SetOpen(false); fireMove(id) else fireBuy(id) end
		end))
	end

	ModalManager.Register(MODAL_ID, { Close = function() isOpen = false; refresh() end, IsOpen = function() return isOpen end, FocusTarget = close })
	ModalManager.OnChange(refresh)
	for _, attr in { "FighterXp", "FighterRank", "FighterMoves" } do
		table.insert(connections, p:GetAttributeChangedSignal(attr):Connect(refresh))
	end
	ContextActionService:BindAction(ACTION_TOGGLE, function(_, st)
		if st ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then return Enum.ContextActionResult.Pass end
		FighterDojoUi.SetOpen(not isOpen); return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Y)
	task.spawn(function() while dGui.Parent do refresh(); task.wait(0.35) end end)
	refresh()
end

function FighterDojoUi.Destroy()
	ModalManager.Unregister(MODAL_ID); ContextActionService:UnbindAction(ACTION_TOGGLE)
	for _, c in connections do c:Disconnect() end; table.clear(connections)
	if modalGui then modalGui:Destroy(); modalGui = nil end
	if dockGui then dockGui:Destroy(); dockGui = nil end
	initialized, isOpen = false, false
end

return FighterDojoUi
