--!strict
-- Phase B: Machined Grey-Steel & Glass Public Street HQ & Custom Ride Studio Modal ([H] key / Left-Rail HQ Tile).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds") :: ModuleScript)
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local ModalManager = require(UIFolder:WaitForChild("ModalManager") :: ModuleScript)
local UiTheme = require(UIFolder:WaitForChild("UiTheme") :: ModuleScript)
local Shell = require(script.Parent.Parent:WaitForChild("Slice6UI"):WaitForChild("CityDrawer") :: ModuleScript)

local C = UiTheme.Colors
local HqCustomizerUi = {}
local initialized, isOpen = false, false
local activeTab = "Plot"
local selectedSlot = 1
local latestSnap: Types.HqSnapshot? = nil
local conns: { RBXScriptConnection } = {}
local modalGui: ScreenGui?, toggleGui: ScreenGui?, drawer: Frame?, bodyScroll: ScrollingFrame?, rankHeader: TextLabel? = nil, nil, nil, nil, nil

local function sendHq(action: string, payload: { [string]: any }?)
	Remotes.get(Remotes.Names.RequestHqAction):FireServer(action, payload)
end

local function makeSectionTitle(parent: Instance, text: string, order: number)
	local lbl = UiTheme.makeLabel(parent, string.upper(text), 11, true, C.SlowMoCyan)
	lbl.Size = UDim2.new(1, 0, 0, 18)
	lbl.LayoutOrder = order
	lbl.ZIndex = 5
end

local function renderBody()
	local scroll = bodyScroll
	if not scroll then return end
	for _, ch in scroll:GetChildren() do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	local snap = latestSnap
	if not snap then
		local waitLbl = UiTheme.makeLabel(scroll, "Syncing your Street HQ...", 13, true, C.TextMuted)
		waitLbl.Size = UDim2.new(1, 0, 0, 32)
		return
	end
	if rankHeader then
		rankHeader.Text = string.format("LV.%d %s  •  PLOT #%s  •  %d/%d XP",
			snap.StreetRank, string.upper(snap.StreetRankTitle), tostring(snap.PlotIndex or "?"), snap.StreetXp, snap.NextRankXp)
	end

	if activeTab == "Plot" then
		makeSectionTitle(scroll, "Pick Your Public Street Lot & Fast-Travel", 1)
		local lotRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 34), nil, nil, 1)
		lotRow.LayoutOrder = 2
		local lay = Instance.new("UIListLayout")
		lay.FillDirection, lay.Padding, lay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), lotRow
		for i = 1, 6 do
			local mine = snap.PlotIndex == i
			local b = UiTheme.makeButton(lotRow, if mine then "★ #" .. i else "#" .. i, if mine then C.CashGreen else C.PanelLight, UDim2.fromOffset(62, 32), 12, 8)
			b.TextColor3 = if mine then C.SteelDark else C.TextMain
			b.Activated:Connect(function() sendHq("ClaimPad", { PlotIndex = i }) end)
		end
		local tp = UiTheme.makeButton(lotRow, "GO TO HQ", C.SlowMoCyan, UDim2.fromOffset(118, 32), 12, 8)
		tp.TextColor3 = C.SteelDark
		tp.Activated:Connect(function() sendHq("Teleport") end)

		makeSectionTitle(scroll, "HQ Architectural Style", 3)
		for idx, tid in GameConfig.Retention.HqThemes.Order do
			local t = (GameConfig.Retention.HqThemes.Catalog :: { [string]: any })[tid]
			local active = snap.Data.ThemeId == tid
			local row = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 38), nil, C.PanelLight, 0.2, 8)
			row.LayoutOrder = 10 + idx
			UiTheme.addStroke(row, if active then C.CashGreen else C.PanelStroke, 1.2, 0.35)
			local lbl = UiTheme.makeLabel(row, t.Name, 13, true, C.TextMain)
			lbl.Position, lbl.Size = UDim2.fromOffset(12, 0), UDim2.new(1, -136, 1, 0)
			local costTxt = if active then "ACTIVE" elseif t.Cost <= 0 then "EQUIP FREE" else "$" .. tostring(t.Cost)
			local btn = UiTheme.makeButton(row, costTxt, if active then C.CashGreen else C.AccentGold, UDim2.fromOffset(112, 28), 11, 7)
			btn.Position, btn.TextColor3 = UDim2.new(1, -120, 0.5, -14), C.SteelDark
			btn.Activated:Connect(function() sendHq("SetTheme", { ThemeId = tid }) end)
		end

		makeSectionTitle(scroll, "Custom Street Sign (Public Filtered)", 20)
		local signRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 36), nil, nil, 1)
		signRow.LayoutOrder = 21
		local box = Instance.new("TextBox")
		box.Size, box.BackgroundColor3, box.TextColor3 = UDim2.new(1, -108, 1, 0), C.SteelDark, C.TextMain
		box.Font, box.TextSize, box.Text, box.PlaceholderText = Enum.Font.GothamBold, 13, snap.Data.SignText, "Enter HQ Sign..."
		box.ClearTextOnFocus, box.Parent = false, signRow
		UiTheme.addCorner(box, 8)
		local saveBtn = UiTheme.makeButton(signRow, "SAVE SIGN", C.SlowMoCyan, UDim2.fromOffset(98, 36), 12, 8)
		saveBtn.Position, saveBtn.TextColor3 = UDim2.new(1, -98, 0, 0), C.SteelDark
		saveBtn.Activated:Connect(function() sendHq("SetSignText", { Text = box.Text }) end)

	elseif activeTab == "Decor" then
		makeSectionTitle(scroll, "1. Pick Floor Slot (1–6)  ->  2. Place Decor Item", 1)
		local slotRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 32), nil, nil, 1)
		slotRow.LayoutOrder = 2
		local lay = Instance.new("UIListLayout")
		lay.FillDirection, lay.Padding, lay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), slotRow
		for s = 1, 6 do
			local b = UiTheme.makeButton(slotRow, "SLOT " .. s, if selectedSlot == s then C.SlowMoCyan else C.PanelLight, UDim2.fromOffset(80, 30), 11, 7)
			b.TextColor3 = if selectedSlot == s then C.SteelDark else C.TextMain
			b.Activated:Connect(function() selectedSlot = s; renderBody() end)
		end

		for idx, itemId in GameConfig.Retention.HqItems.Order do
			local def = (GameConfig.Retention.HqItems.Catalog :: { [string]: any })[itemId]
			local owned = snap.Data.UnlockedItems[itemId] == true or def.Cost <= 0
			local row = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 44), nil, C.PanelLight, 0.2, 8)
			row.LayoutOrder = 10 + idx
			UiTheme.addStroke(row, if owned then C.SlowMoCyan else C.PanelStroke, 1.1, 0.42)
			local title = UiTheme.makeLabel(row, def.Name, 13, true, C.TextMain)
			title.Position, title.Size = UDim2.fromOffset(10, 4), UDim2.new(1, -135, 0, 18)
			local hint = UiTheme.makeLabel(row, def.SlotHint, 10, false, C.TextMuted)
			hint.Position, hint.Size = UDim2.fromOffset(10, 22), UDim2.new(1, -135, 0, 16)
			local btn = UiTheme.makeButton(row, if owned then "PLACE #" .. selectedSlot else "BUY $" .. def.Cost, if owned then C.CashGreen else C.AccentGold, UDim2.fromOffset(116, 30), 11, 7)
			btn.Position, btn.TextColor3 = UDim2.new(1, -124, 0.5, -15), C.SteelDark
			btn.Activated:Connect(function() sendHq("PlaceItem", { ItemId = itemId, SlotIndex = selectedSlot }) end)
		end

	elseif activeTab == "Sidekick" then
		makeSectionTitle(scroll, "Name & Dress Your Public HQ Sidekick", 1)
		local nameRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 36), nil, nil, 1)
		nameRow.LayoutOrder = 2
		local box = Instance.new("TextBox")
		box.Size, box.BackgroundColor3, box.TextColor3 = UDim2.new(1, -110, 1, 0), C.SteelDark, C.TextMain
		box.Font, box.TextSize, box.Text = Enum.Font.GothamBold, 13, snap.Data.SidekickName
		box.ClearTextOnFocus, box.Parent = false, nameRow
		UiTheme.addCorner(box, 8)
		local saveBtn = UiTheme.makeButton(nameRow, "RENAME", C.SlowMoCyan, UDim2.fromOffset(100, 36), 12, 8)
		saveBtn.Position, saveBtn.TextColor3 = UDim2.new(1, -100, 0, 0), C.SteelDark
		saveBtn.Activated:Connect(function() sendHq("SetSidekick", { Name = box.Text }) end)

		makeSectionTitle(scroll, "Sidekick Personality", 3)
		local archRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 34), nil, nil, 1)
		archRow.LayoutOrder = 4
		local aLay = Instance.new("UIListLayout")
		aLay.FillDirection, aLay.Padding, aLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 8), archRow
		for _, arch in { "Hothead", "Coward", "Medic", "Cop" } do
			local active = snap.Data.SidekickArchetype == arch
			local b = UiTheme.makeButton(archRow, string.upper(arch), if active then C.AccentGold else C.PanelLight, UDim2.fromOffset(122, 32), 11, 8)
			b.TextColor3 = if active then C.SteelDark else C.TextMain
			b.Activated:Connect(function() sendHq("SetSidekick", { Archetype = arch }) end)
		end

		makeSectionTitle(scroll, "Sidekick Outfit Color", 5)
		local swRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 38), nil, nil, 1)
		swRow.LayoutOrder = 6
		local sLay = Instance.new("UIListLayout")
		sLay.FillDirection, sLay.Padding, sLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), swRow
		for _, hex in GameConfig.Retention.PaintSwatches do
			local b = UiTheme.makeButton(swRow, "", Color3.fromHex(hex), UDim2.fromOffset(44, 34), 10, 8)
			b.Activated:Connect(function() sendHq("SetSidekick", { ColorHex = hex }) end)
		end

	elseif activeTab == "Ride" then
		makeSectionTitle(scroll, "Custom Paint (Applies to Garage Spawns & HQ Turntable)", 1)
		local pRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 38), nil, nil, 1)
		pRow.LayoutOrder = 2
		local pLay = Instance.new("UIListLayout")
		pLay.FillDirection, pLay.Padding, pLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), pRow
		for _, hex in GameConfig.Retention.PaintSwatches do
			local b = UiTheme.makeButton(pRow, "", Color3.fromHex(hex), UDim2.fromOffset(44, 34), 10, 8)
			b.Activated:Connect(function()
				Remotes.get(Remotes.Names.RequestVehicleStyle):FireServer({ PrimaryHex = hex })
			end)
		end

		makeSectionTitle(scroll, "Neon Underglow Color", 3)
		local uRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 38), nil, nil, 1)
		uRow.LayoutOrder = 4
		local uLay = Instance.new("UIListLayout")
		uLay.FillDirection, uLay.Padding, uLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), uRow
		for _, hex in GameConfig.Retention.PaintSwatches do
			local b = UiTheme.makeButton(uRow, "", Color3.fromHex(hex), UDim2.fromOffset(44, 34), 10, 8)
			b.Activated:Connect(function()
				Remotes.get(Remotes.Names.RequestVehicleStyle):FireServer({ UnderglowHex = hex })
			end)
		end

		makeSectionTitle(scroll, "Vanity License Plate (Max 8 Chars)", 5)
		local plateRow = UiTheme.makePanel(scroll, UDim2.new(1, 0, 0, 36), nil, nil, 1)
		plateRow.LayoutOrder = 6
		local box = Instance.new("TextBox")
		box.Size, box.BackgroundColor3, box.TextColor3 = UDim2.new(1, -110, 1, 0), C.SteelDark, C.AccentGold
		box.Font, box.TextSize, box.Text = Enum.Font.GothamBlack, 14, snap.VehicleStyle.PlateText
		box.ClearTextOnFocus, box.Parent = false, plateRow
		UiTheme.addCorner(box, 8)
		local saveBtn = UiTheme.makeButton(plateRow, "SAVE PLATE", C.CashGreen, UDim2.fromOffset(100, 36), 12, 8)
		saveBtn.Position, saveBtn.TextColor3 = UDim2.new(1, -100, 0, 0), C.SteelDark
		saveBtn.Activated:Connect(function()
			Remotes.get(Remotes.Names.RequestVehicleStyle):FireServer({ PlateText = box.Text })
		end)
	end
end

local function setOpen(open: boolean)
	isOpen = open
	if drawer then drawer.Visible = open end
	if open then
		sendHq("Sync")
		renderBody()
	end
end

function HqCustomizerUi.Toggle()
	if isOpen then ModalManager.Close("HqCustomizer") else ModalManager.Open("HqCustomizer"); setOpen(true) end
end

function HqCustomizerUi.Init()
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end
	local pg = player:WaitForChild("PlayerGui", 10)
	if not pg then return end

	-- Left-Rail Dock Tile (registered into HudLayout.TILE_ORDER)
	local tGui = Instance.new("ScreenGui")
	tGui.Name, tGui.ResetOnSpawn, tGui.ScreenInsets = "HqDockTileGui", false, Enum.ScreenInsets.CoreUISafeInsets
	tGui.Parent = pg
	toggleGui = tGui
	local anchor = Instance.new("Frame")
	anchor.Name, anchor.BackgroundTransparency, anchor.Size = "HqToggleAnchor", 1, UDim2.fromOffset(66, 66)
	anchor.Parent = tGui
	Instance.new("UIScale").Parent = anchor
	local tileBtn = UiTheme.makeIconTile(anchor, "HqToggleBtn", CustomAssetIds.GetIcon("HudIcons", "Safehouse"), C.SlowMoCyan, 66, "F2", "Street HQ", "MY HQ")
	table.insert(conns, tileBtn.Activated:Connect(HqCustomizerUi.Toggle))

	-- Modal ScreenGui (culled by IdleScreenGuiCuller when closed)
	local mGui = Instance.new("ScreenGui")
	mGui.Name, mGui.ResetOnSpawn, mGui.DisplayOrder = "HqCustomizerGui", false, 52
	mGui.ScreenInsets, mGui.ZIndexBehavior, mGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, pg
	modalGui = mGui

	local d = Shell.build(mGui, conns, "HqCustomizerModal", "STREET HQ & RIDE STUDIO", C.SlowMoCyan, 470, function()
		ModalManager.Close("HqCustomizer")
	end)
	drawer = d

	local rLbl = UiTheme.makeLabel(d, "LV.1 ROOKIE", 11, true, C.AccentGold)
	rLbl.Position, rLbl.Size, rLbl.ZIndex = UDim2.fromOffset(6, 48), UDim2.new(1, -12, 0, 18), 5
	rankHeader = rLbl

	local tabRow = UiTheme.makePanel(d, UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 70), nil, 1)
	tabRow.ZIndex = 5
	local tLay = Instance.new("UIListLayout")
	tLay.FillDirection, tLay.Padding, tLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), tabRow
	local tabs = { { id = "Plot", txt = "PLOT & SIGN" }, { id = "Decor", txt = "DECOR SLOTS" }, { id = "Sidekick", txt = "SIDEKICK" }, { id = "Ride", txt = "CUSTOM RIDE" } }
	local tabBtns: { [string]: TextButton } = {}
	for _, t in tabs do
		local b = UiTheme.makeButton(tabRow, t.txt, if t.id == activeTab then C.SlowMoCyan else C.PanelLight, UDim2.fromOffset(132, 30), 11, 8)
		b.TextColor3 = if t.id == activeTab then C.SteelDark else C.TextMain
		tabBtns[t.id] = b
		b.Activated:Connect(function()
			activeTab = t.id
			for id, ob in tabBtns do
				ob.BackgroundColor3 = if id == activeTab then C.SlowMoCyan else C.PanelLight
				ob.TextColor3 = if id == activeTab then C.SteelDark else C.TextMain
			end
			renderBody()
		end)
	end

	local scroll = Shell.scroll(d, "HqBodyScroll", 108, 6)
	local bLay = Instance.new("UIListLayout")
	bLay.Padding, bLay.SortOrder, bLay.Parent = UDim.new(0, 8), Enum.SortOrder.LayoutOrder, scroll
	bodyScroll = scroll

	ModalManager.Register("HqCustomizer", {
		IsOpen = function() return isOpen end,
		Close = function() setOpen(false) end,
	})

	table.insert(conns, Remotes.get(Remotes.Names.HqStateSync).OnClientEvent:Connect(function(snap: any)
		if typeof(snap) == "table" then
			latestSnap = snap :: Types.HqSnapshot
			if isOpen then renderBody() end
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if not gp and input.KeyCode == Enum.KeyCode.F2 then
			HqCustomizerUi.Toggle()
		end
	end))
end

function HqCustomizerUi.Destroy()
	ModalManager.Unregister("HqCustomizer")
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if modalGui then modalGui:Destroy(); modalGui = nil end
	if toggleGui then toggleGui:Destroy(); toggleGui = nil end
	drawer, bodyScroll, rankHeader, initialized, isOpen = nil, nil, nil, false, false
end

return HqCustomizerUi
