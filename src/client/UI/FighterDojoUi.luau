--!strict
-- Machined Grey-Steel Fighter Dojo modal [Y], Left Rail Dojo tile, and Unified Hotbar 5-8 Graphic Move Slots.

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
local SteelWidgets = require(script.Parent:WaitForChild("SteelWidgets"))

type MoveSlotRef = { Btn: TextButton, Stroke: UIStroke, Accent: Frame, Emblem: Frame, Title: TextLabel, LockBadge: TextLabel, CdFill: Frame, CdText: TextLabel }
local C = UiTheme.Colors
local MODAL_ID, ACTION_TOGGLE = "FighterDojo", "RagdollToggleFighterDojo"

local FighterDojoUi = {}
local initialized, isOpen = false, false
local connections: { RBXScriptConnection } = {}
local modalGui: ScreenGui?, dockGui: ScreenGui? = nil, nil
local drawerFrame: Frame? = nil
local rankLabel: TextLabel?, xpLabel: TextLabel? = nil, nil
local xpMeter: { Root: Frame, Fill: Frame, SetRatio: (number, Color3?) -> () }? = nil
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

	if rankLabel then rankLabel.Text = string.format("RANK %d  •  %s", rank.Rank, string.upper(rank.Title)) end
	if xpLabel then
		xpLabel.Text = if nextRank then string.format("%d / %d XP", xp, nextRank.MinXp) else string.format("%d XP • MAX RANK", xp)
	end
	if xpMeter then
		local ratio = if nextRank then math.clamp((xp - rank.MinXp) / math.max(1, nextRank.MinXp - rank.MinXp), 0, 1) else 1
		xpMeter.SetRatio(ratio, C.AccentGold)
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
				btn.Text = if cdRem > 0 then string.format("CD %ds", cdRem) else string.format("CAST [%s]", spec.Hotkey)
				btn.BackgroundColor3 = if cdRem > 0 then C.SteelDark else spec.Color
				btn.TextColor3 = if cdRem > 0 then C.TextMuted else C.SteelDark
			else
				btn.Text = string.format("UNLOCK $%d\nor %d XP", spec.BuyCost, spec.UnlockXp)
				btn.BackgroundColor3 = C.CashGreen
				btn.TextColor3 = C.SteelDark
			end
		end

		local slot = barSlots[id]
		if slot then
			local ready = owned and cdRem == 0
			local steelSlice = slot.Btn:FindFirstChild("SlotSteel9Slice")
			if steelSlice and steelSlice:IsA("ImageLabel") then
				slot.Btn.BackgroundTransparency = 1
				steelSlice.ImageTransparency = if ready then 0.08 else 0.24
			else
				slot.Btn.BackgroundColor3 = if ready then C.PanelBg else Color3.fromRGB(14, 18, 26)
				slot.Btn.BackgroundTransparency = if ready then 0.48 else 0.68
			end
			slot.Stroke.Color = if ready then spec.Color else C.SteelBright
			slot.Stroke.Transparency = if ready then 0.18 else 0.58
			slot.Accent.BackgroundColor3 = if owned then spec.Color else C.PanelStroke
			slot.Accent.BackgroundTransparency = if ready then 0.08 else 0.65
			slot.Emblem.Visible = owned
			slot.LockBadge.Visible = not owned
			slot.Title.TextColor3 = if ready then C.TextMain else C.TextMuted
			local ratio = if owned and cdSec > 0 then math.clamp(cdSec / math.max(spec.CooldownSec, 1), 0, 1) else 0
			slot.CdFill.Visible = ratio > 0
			slot.CdFill.Size = UDim2.fromScale(1, ratio)
			slot.CdText.Visible = owned and cdRem > 0
			if cdRem > 0 then slot.CdText.Text = string.format("%.1fs", cdSec) end
		end
	end
end

local function mountUnifiedSlots(host: Frame, p: Player)
	if host:FindFirstChild("MoveSlot_RisingUppercut") then return end
	table.clear(barSlots)
	for idx, id in FighterMoves.Order do
		local spec = FighterMoves.Catalog[id]
		local b = UiTheme.makeButton(host, "", C.SteelDark, UDim2.fromOffset(57, 56), 10, 0)
		b.Name, b.LayoutOrder, b.ClipsDescendants, b.ZIndex = "MoveSlot_" .. id, idx, true, 5
		local stroke = SteelWidgets.skinSteelSlot(b, spec.Color, 0.34, 0.62)

		local acc = UiTheme.makePanel(b, UDim2.new(1, -18, 0, 2), UDim2.new(0, 9, 1, -4), spec.Color, 0.1, 2)
		acc.ZIndex = 6
		SteelWidgets.makeKeycap(b, spec.Hotkey, spec.Color, UDim2.fromOffset(4, 4), 8)

		local emblem = SteelWidgets.makeMoveEmblem(b, id, spec.Color, 26, 6)
		emblem.AnchorPoint, emblem.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 2, 0.44, 0)

		local lockBadge = UiTheme.makeLabel(b, "LOCK", 9, true, C.TextMuted)
		lockBadge.Size, lockBadge.Position, lockBadge.TextXAlignment, lockBadge.ZIndex = UDim2.new(1, -6, 0, 16), UDim2.fromOffset(3, 18), Enum.TextXAlignment.Center, 7

		local title = UiTheme.makeLabel(b, string.upper(spec.ShortName), 8, true, C.TextMain)
		title.Size, title.Position, title.TextXAlignment, title.ZIndex = UDim2.new(1, -4, 0, 12), UDim2.new(0, 2, 1, -15), Enum.TextXAlignment.Center, 7
		title.TextTruncate = Enum.TextTruncate.AtEnd

		local cdFill = UiTheme.makePanel(b, UDim2.fromScale(1, 0), UDim2.fromScale(0, 1), Color3.fromRGB(10, 13, 19), 0.28, 8)
		cdFill.AnchorPoint, cdFill.Visible, cdFill.ZIndex = Vector2.new(0, 1), false, 9
		local cdText = UiTheme.makeLabel(b, "", 12, true, C.TextMain)
		cdText.Font, cdText.Size, cdText.TextXAlignment, cdText.Visible, cdText.ZIndex = Enum.Font.GothamBlack, UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, false, 10
		cdText.TextStrokeColor3, cdText.TextStrokeTransparency = C.SteelDark, 0.15

		barSlots[id] = { Btn = b, Stroke = stroke, Accent = acc, Emblem = emblem, Title = title, LockBadge = lockBadge, CdFill = cdFill, CdText = cdText }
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

	local dGui = Instance.new("ScreenGui")
	dGui.Name, dGui.ResetOnSpawn, dGui.IgnoreGuiInset = "FighterDojoDockGui", false, false
	dGui.ScreenInsets, dGui.ZIndexBehavior, dGui.DisplayOrder, dGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 14, pg
	dockGui = dGui
	local dockAnchor = UiTheme.makePanel(dGui, UDim2.fromOffset(0, 0), UDim2.fromOffset(14, 92), nil, 1)
	dockAnchor.Name, dockAnchor.ClipsDescendants = "DojoToggleAnchor", false
	UiTheme.attachResponsiveScale(dockAnchor, connections)
	local dojoIcon = CustomAssetIds.GetIcon("HudIcons", "Mission") or CustomAssetIds.GetIcon("HudIcons", "SpawnRagdoll")
	local dojoTile = UiTheme.makeIconTile(dockAnchor, "DojoToggleBtn", dojoIcon, C.AccentGold, 66, "Y", "DOJO", "DOJO")
	table.insert(connections, dojoTile.Activated:Connect(function() FighterDojoUi.SetOpen(not isOpen) end))

	local existingHost = pg:FindFirstChild("UnifiedFighterSlots", true)
	if existingHost and existingHost:IsA("Frame") then mountUnifiedSlots(existingHost, p) end
	table.insert(connections, pg.DescendantAdded:Connect(function(inst)
		if inst.Name == "UnifiedFighterSlots" and inst:IsA("Frame") then task.defer(mountUnifiedSlots, inst, p) end
	end))

	-- Machined Grey-Steel Fighter Dojo Modal (ZIndexBehavior.Sibling fixes prior dimming bug!)
	local mGui = Instance.new("ScreenGui")
	mGui.Name, mGui.ResetOnSpawn, mGui.IgnoreGuiInset, mGui.Enabled = "FighterDojoModalGui", false, false, false
	mGui.ScreenInsets, mGui.ZIndexBehavior, mGui.DisplayOrder, mGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 18, pg
	modalGui = mGui

	local drawer = UiTheme.makePanel(mGui, UDim2.fromOffset(520, 444), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.1, 14)
	drawer.Name, drawer.AnchorPoint, drawer.Visible = "FighterDojoModal", Vector2.new(0.5, 0.5), false
	UiTheme.applyGlass(drawer, C.AccentGold, {
		CornerRadius = 14,
		FrameKind = "Modal",
		SliceScale = 0.50,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 6.6,
		TintBottom = false,
		CornerBolts = true,
	})
	UiTheme.addPadding(drawer, 12, 12)
	UiTheme.attachResponsiveScale(drawer, connections)
	drawerFrame = drawer

	local _, _, close = SteelWidgets.makeModalHeader(drawer, "FIGHTER DOJO", "COMBAT PROGRESSION  •  SPECIAL MOVES", C.AccentGold, function()
		FighterDojoUi.SetOpen(false)
	end, 44)

	-- Rank & Segmented XP Progress Card
	local rankCard = SteelWidgets.makeGlassCard(drawer, UDim2.new(1, 0, 0, 68), UDim2.fromOffset(0, 52), C.AccentGold, 10)
	rankCard.ZIndex = 4
	UiTheme.addPadding(rankCard, 12, 8)
	rankLabel = UiTheme.makeLabel(rankCard, "RANK 1  •  STREET ROOKIE", 13, true, C.TextMain)
	rankLabel.Font, rankLabel.Size = Enum.Font.GothamBlack, UDim2.new(0.62, 0, 0, 18)
	xpLabel = UiTheme.makeLabel(rankCard, "0 / 80 XP", 11, true, C.AccentGold)
	xpLabel.Size, xpLabel.Position, xpLabel.TextXAlignment = UDim2.new(0.38, 0, 0, 18), UDim2.fromScale(0.62, 0), Enum.TextXAlignment.Right
	xpMeter = SteelWidgets.makeSegmentedBar(rankCard, 10, C.AccentGold, UDim2.new(1, 0, 0, 10), UDim2.fromOffset(0, 22), 5)

	local tipRow = UiTheme.makePanel(rankCard, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 38), nil, 1)
	local tipLay = Instance.new("UIListLayout")
	tipLay.FillDirection, tipLay.Padding, tipLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), tipRow
	for _, tipText in { "[Z] TETHER", "[V] SLAM", "[CTRL] PARRY", "[SHIFT] DODGE" } do
		SteelWidgets.makeBadgePill(tipRow, tipText, C.SlowMoCyan, UDim2.fromOffset(92, 16), nil, 5)
	end

	local listHost = UiTheme.makePanel(drawer, UDim2.new(1, 0, 1, -128), UDim2.fromOffset(0, 128), nil, 1)
	listHost.ZIndex = 4
	local vLay = Instance.new("UIListLayout")
	vLay.Padding, vLay.Parent = UDim.new(0, 8), listHost

	for _, id in FighterMoves.Order do
		local spec = FighterMoves.Catalog[id]
		local row = SteelWidgets.makeGlassCard(listHost, UDim2.new(1, 0, 0, 68), nil, spec.Color, 10)
		UiTheme.addPadding(row, 10, 8)

		-- Framed recessed glass Move Emblem tile
		local iconWell = UiTheme.makePanel(row, UDim2.fromOffset(48, 48), UDim2.fromOffset(0, 2), C.SteelDark, 0.1, 9)
		UiTheme.addStroke(iconWell, spec.Color, 1.3, 0.28)
		local emb = SteelWidgets.makeMoveEmblem(iconWell, id, spec.Color, 34, 6)
		emb.AnchorPoint, emb.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		SteelWidgets.makeKeycap(iconWell, spec.Hotkey, spec.Color, UDim2.fromOffset(-3, -3), 8)

		local nameL = UiTheme.makeLabel(row, string.upper(spec.Name), 13, true, C.TextMain)
		nameL.Font, nameL.Position, nameL.Size = Enum.Font.GothamBlack, UDim2.fromOffset(58, 0), UDim2.new(1, -172, 0, 18)

		local descL = UiTheme.makeLabel(row, spec.Description, 10, false, C.TextMuted)
		descL.Position, descL.Size, descL.TextWrapped = UDim2.fromOffset(58, 20), UDim2.new(1, -172, 0, 32), true

		local actBtn = UiTheme.makeButton(row, "UNLOCK", C.CashGreen, UDim2.fromOffset(106, 44), 11, 8)
		actBtn.AnchorPoint, actBtn.Position, actBtn.TextScaled = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), true
		local ac = Instance.new("UITextSizeConstraint")
		ac.MinTextSize, ac.MaxTextSize, ac.Parent = 8, 11, actBtn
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
