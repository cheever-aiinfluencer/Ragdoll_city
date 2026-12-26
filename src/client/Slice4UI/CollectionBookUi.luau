--!strict
-- Phase D: Machined Steel & Glass Silhouette Collection Book ([J] key / Left-Rail BOOK DockTile).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local ModalManager = require(UIFolder:WaitForChild("ModalManager") :: ModuleScript)
local UiTheme = require(UIFolder:WaitForChild("UiTheme") :: ModuleScript)
local Shell = require(script.Parent.Parent:WaitForChild("Slice6UI"):WaitForChild("CityDrawer") :: ModuleScript)

local C = UiTheme.Colors
local RARITY_COLORS: { [string]: Color3 } = {
	Common = C.SlowMoCyan,
	Rare = C.AccentGold,
	Mythic = C.AccentPink,
}

local CollectionBookUi = {}
local initialized, isOpen = false, false
local activeCategory = "All"
local latestSnap: Types.CollectionBookSnapshot? = nil
local conns: { RBXScriptConnection } = {}
local modalGui: ScreenGui?, toggleGui: ScreenGui?, drawer: Frame?, gridScroll: ScrollingFrame?, summaryLbl: TextLabel? = nil, nil, nil, nil, nil

local function renderGrid()
	local scroll = gridScroll
	if not scroll then return end
	for _, ch in scroll:GetChildren() do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	local snap = latestSnap
	if not snap then return end
	if summaryLbl then
		local pct = if snap.TotalEntries > 0 then math.floor((snap.TotalUnlocked / snap.TotalEntries) * 100) else 0
		summaryLbl.Text = string.format("DISCOVERED %d / %d (%d%%)  •  Black silhouettes show what you haven't unlocked yet!", snap.TotalUnlocked, snap.TotalEntries, pct)
	end

	local orderIdx = 0
	for _, entry in snap.Entries do
		if activeCategory ~= "All" and entry.Category ~= activeCategory then continue end
		orderIdx += 1
		local rCol = RARITY_COLORS[entry.Rarity] or C.SlowMoCyan
		local card = UiTheme.makePanel(scroll, UDim2.fromOffset(172, 92), nil, if entry.Unlocked then C.PanelLight else Color3.fromRGB(11, 14, 20), if entry.Unlocked then 0.16 else 0.08, 9)
		card.LayoutOrder = orderIdx
		UiTheme.addStroke(card, if entry.Unlocked then rCol else Color3.fromRGB(48, 56, 68), if entry.Unlocked then 1.4 else 1.0, if entry.Unlocked then 0.25 else 0.5)
		UiTheme.addPadding(card, 8, 6)

		-- Silhouette emblem badge (solid black mystery silhouette when locked!)
		local badge = UiTheme.makePanel(card, UDim2.fromOffset(30, 30), UDim2.fromOffset(0, 2), if entry.Unlocked then rCol else Color3.fromRGB(4, 6, 10), if entry.Unlocked then 0.8 else 0, 7)
		UiTheme.addStroke(badge, if entry.Unlocked then rCol else Color3.fromRGB(64, 74, 90), 1, 0.35)
		local mark = UiTheme.makeLabel(badge, if entry.Unlocked then "✓" else "?", 15, true, if entry.Unlocked then rCol else Color3.fromRGB(92, 104, 124))
		mark.Size, mark.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center

		local nameLbl = UiTheme.makeLabel(card, if entry.Unlocked then entry.Name else "??? (LOCKED)", 12, true, if entry.Unlocked then C.TextMain else Color3.fromRGB(112, 124, 144))
		nameLbl.Position, nameLbl.Size, nameLbl.TextTruncate = UDim2.fromOffset(36, 0), UDim2.new(1, -36, 0, 18), Enum.TextTruncate.AtEnd

		local catLbl = UiTheme.makeLabel(card, string.upper(entry.Category) .. " • " .. string.upper(entry.Rarity), 9, true, if entry.Unlocked then rCol else C.TextMuted)
		catLbl.Position, catLbl.Size = UDim2.fromOffset(36, 17), UDim2.new(1, -36, 0, 14)

		local hintLbl = UiTheme.makeLabel(card, entry.Hint, 10, false, if entry.Unlocked then C.CashGreen else C.TextMuted)
		hintLbl.Position, hintLbl.Size, hintLbl.TextWrapped = UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 42), true
		hintLbl.TextYAlignment = Enum.TextYAlignment.Top
	end
end

local function setOpen(open: boolean)
	isOpen = open
	if drawer then drawer.Visible = open end
	if open then
		Remotes.get(Remotes.Names.RequestCollectionSync):FireServer()
		renderGrid()
	end
end

function CollectionBookUi.Toggle()
	if isOpen then ModalManager.Close("CollectionBook") else ModalManager.Open("CollectionBook"); setOpen(true) end
end

function CollectionBookUi.Init()
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end
	local pg = player:WaitForChild("PlayerGui", 10)
	if not pg then return end

	-- Left-Rail Dock Tile
	local tGui = Instance.new("ScreenGui")
	tGui.Name, tGui.ResetOnSpawn, tGui.ScreenInsets = "BookDockTileGui", false, Enum.ScreenInsets.CoreUISafeInsets
	tGui.Parent = pg
	toggleGui = tGui
	local anchor = Instance.new("Frame")
	anchor.Name, anchor.BackgroundTransparency, anchor.Size = "BookToggleAnchor", 1, UDim2.fromOffset(66, 66)
	anchor.Parent = tGui
	Instance.new("UIScale").Parent = anchor
	local tileBtn = UiTheme.makeIconTile(anchor, "BookToggleBtn", CustomAssetIds.GetIcon("HudIcons", "Mission"), C.AccentPurple, 66, "F3", "Collection Book", "BOOK")
	table.insert(conns, tileBtn.Activated:Connect(CollectionBookUi.Toggle))

	local mGui = Instance.new("ScreenGui")
	mGui.Name, mGui.ResetOnSpawn, mGui.DisplayOrder = "CollectionBookGui", false, 53
	mGui.ScreenInsets, mGui.ZIndexBehavior, mGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, pg
	modalGui = mGui

	local d = Shell.build(mGui, conns, "CollectionBookModal", "CITY COLLECTION BOOK", C.AccentPurple, 470, function()
		ModalManager.Close("CollectionBook")
	end)
	drawer = d

	local sLbl = UiTheme.makeLabel(d, "Loading silhouettes...", 11, true, C.AccentGold)
	sLbl.Position, sLbl.Size, sLbl.ZIndex = UDim2.fromOffset(6, 48), UDim2.new(1, -12, 0, 18), 5
	summaryLbl = sLbl

	local tabRow = UiTheme.makePanel(d, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 70), nil, 1)
	tabRow.ZIndex = 5
	local tLay = Instance.new("UIListLayout")
	tLay.FillDirection, tLay.Padding, tLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), tabRow
	local tabBtns: { [string]: TextButton } = {}
	for _, cat in { "All", "Weapons", "Mutations", "Vehicles", "Trophies" } do
		local b = UiTheme.makeButton(tabRow, string.upper(cat), if cat == activeCategory then C.AccentPurple else C.PanelLight, UDim2.fromOffset(104, 28), 10, 7)
		b.TextColor3 = if cat == activeCategory then C.SteelDark else C.TextMain
		tabBtns[cat] = b
		b.Activated:Connect(function()
			activeCategory = cat
			for id, ob in tabBtns do
				ob.BackgroundColor3 = if id == activeCategory then C.AccentPurple else C.PanelLight
				ob.TextColor3 = if id == activeCategory then C.SteelDark else C.TextMain
			end
			renderGrid()
		end)
	end

	local scroll = Shell.scroll(d, "BookGridScroll", 106, 6)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.fromOffset(172, 92), UDim2.fromOffset(8, 8), Enum.SortOrder.LayoutOrder, scroll
	gridScroll = scroll

	ModalManager.Register("CollectionBook", {
		IsOpen = function() return isOpen end,
		Close = function() setOpen(false) end,
	})

	table.insert(conns, Remotes.get(Remotes.Names.CollectionBookSync).OnClientEvent:Connect(function(snap: any)
		if typeof(snap) == "table" then
			latestSnap = snap :: Types.CollectionBookSnapshot
			if isOpen then renderGrid() end
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if not gp and input.KeyCode == Enum.KeyCode.F3 then
			CollectionBookUi.Toggle()
		end
	end))
end

function CollectionBookUi.Destroy()
	ModalManager.Unregister("CollectionBook")
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if modalGui then modalGui:Destroy(); modalGui = nil end
	if toggleGui then toggleGui:Destroy(); toggleGui = nil end
	drawer, gridScroll, summaryLbl, initialized, isOpen = nil, nil, nil, false, false
end

return CollectionBookUi
