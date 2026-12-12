--!strict
-- Pure UI view builder for Slice 3 Build Mode (dock button, 3x3 contraption drawer, 5-slot presets bar).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

type TrapSpec = { Name: string, Size: Vector3, Color: Color3 }

export type DrawerCallbacks = {
	OnToggle: () -> (), OnClose: () -> (), OnRotate: () -> (), OnUndo: () -> (), OnClear: () -> (),
	OnPlace: () -> (), OnSelectPart: (Types.TrapPartId) -> (), OnLoadPreset: (number) -> (), OnSavePreset: (number) -> (),
}

export type DrawerHandle = {
	ScreenGui: ScreenGui, SetOpen: (boolean) -> (), SetSelected: (Types.TrapPartId) -> (),
	SetCounts: (number, number) -> (), SetZoneAndValid: (boolean, boolean) -> (),
	SetPresets: ({ Types.PresetSummary }?) -> (), Destroy: () -> (),
}

local CATALOG = GameConfig.Contraptions.Catalog :: { [string]: TrapSpec }
local ORDER = GameConfig.Contraptions.Order :: { string }
local MAX_SLOTS = GameConfig.Limits.MaxPresetSlots
local C_BG, C_CARD = Color3.fromRGB(16, 21, 32), Color3.fromRGB(27, 35, 52)
local C_CYAN, C_GREEN = Color3.fromRGB(65, 210, 255), Color3.fromRGB(56, 215, 115)
local C_AMBER, C_RED = Color3.fromRGB(245, 180, 50), Color3.fromRGB(220, 72, 85)
local C_TEXT, C_DIM = Color3.fromRGB(240, 246, 255), Color3.fromRGB(150, 168, 195)

local TrapDrawerView = {}

local function styleBox(inst: GuiObject, radius: number, strokeColor: Color3?, thickness: number?): UIStroke?
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = inst
	if not strokeColor then
		return nil
	end
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode = strokeColor, thickness or 1.4, Enum.ApplyStrokeMode.Border
	stroke.Parent = inst
	return stroke
end

local function makeLabel(parent: Instance, text: string, size: UDim2, textSize: number, color: Color3, bold: boolean?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency, lbl.Size = 1, size
	lbl.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	lbl.Text, lbl.TextSize, lbl.TextColor3 = text, textSize, color
	lbl.TextTruncate, lbl.TextXAlignment = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Left
	lbl.Parent = parent
	return lbl
end

local function makeBtn(parent: Instance, text: string, size: UDim2, bg: Color3, textSize: number, radius: number): TextButton
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor, btn.BackgroundColor3, btn.BorderSizePixel, btn.Size = true, bg, 0, size
	btn.Font, btn.Text, btn.TextSize, btn.TextColor3 = Enum.Font.GothamBold, text, textSize, C_TEXT
	btn.Parent = parent
	styleBox(btn, radius, nil, nil)
	return btn
end

function TrapDrawerView.Create(playerGui: PlayerGui, maxCount: number, cb: DrawerCallbacks): DrawerHandle
	local conns: { RBXScriptConnection } = {}
	local partStrokes: { [string]: UIStroke } = {}
	local presetLabels: { [number]: TextLabel } = {}
	local function onTap(btn: TextButton, fn: () -> ())
		table.insert(conns, btn.Activated:Connect(fn))
	end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "RagdollBuildUi", false, 12
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = playerGui

	local leftDock = UiTheme.getLeftDock(playerGui)
	local dock = makeBtn(leftDock, "BUILD [V]", UDim2.fromOffset(112, 28), C_BG, 12, 8)
	dock.Name, dock.LayoutOrder = "BuildDockBtn", 4
	local dockStroke = styleBox(dock, 8, C_CYAN, 1.8)
	UiTheme.attachButtonIcon(dock, CustomAssetIds.GetIcon("HudIcons", "BuildWrench"), 16)
	onTap(dock, cb.OnToggle)

	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint = "ContraptionDrawer", Vector2.new(0, 0.5)
	panel.Position, panel.Size = UDim2.new(0, 126, 0.48, 0), UDim2.fromOffset(338, 290)
	panel.BackgroundColor3, panel.BackgroundTransparency, panel.Active, panel.Visible = C_BG, 0.08, true, false
	panel.Parent = gui
	styleBox(panel, 10, C_CYAN, 1.5)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = panel
	local vList = Instance.new("UIListLayout")
	vList.Padding, vList.SortOrder = UDim.new(0, 5), Enum.SortOrder.LayoutOrder
	vList.Parent = panel

	local header = Instance.new("Frame")
	header.BackgroundTransparency, header.Size, header.LayoutOrder, header.Parent = 1, UDim2.new(1, 0, 0, 22), 1, panel
	local countLbl = makeLabel(header, string.format("Traps: 0/%d", maxCount), UDim2.fromScale(0.5, 1), 13, C_TEXT, true)

	local zoneLbl = makeLabel(header, "STREET", UDim2.fromOffset(66, 20), 11, C_TEXT, true)
	zoneLbl.BackgroundTransparency, zoneLbl.BackgroundColor3 = 0, Color3.fromRGB(190, 120, 35)
	zoneLbl.TextXAlignment, zoneLbl.Position = Enum.TextXAlignment.Center, UDim2.new(0.52, 0, 0.5, -10)
	styleBox(zoneLbl, 6, nil, nil)

	local closeBtn = makeBtn(header, "X", UDim2.fromOffset(22, 22), C_CARD, 12, 6)
	closeBtn.Position = UDim2.new(1, -22, 0, 0)
	onTap(closeBtn, cb.OnClose)

	local actions = Instance.new("Frame")
	actions.BackgroundTransparency, actions.Size, actions.LayoutOrder, actions.Parent = 1, UDim2.new(1, 0, 0, 26), 2, panel
	local actList = Instance.new("UIListLayout")
	actList.FillDirection, actList.Padding, actList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), actions

	onTap(makeBtn(actions, "[X] Rotate", UDim2.new(0.27, -4, 1, 0), C_CARD, 11, 6), cb.OnRotate)
	onTap(makeBtn(actions, "Undo", UDim2.new(0.21, -4, 1, 0), C_CARD, 11, 6), cb.OnUndo)
	onTap(makeBtn(actions, "Clear All", UDim2.new(0.24, -4, 1, 0), C_RED, 11, 6), cb.OnClear)
	local placeBtn = makeBtn(actions, "PLACE", UDim2.new(0.28, -3, 1, 0), C_GREEN, 12, 6)
	onTap(placeBtn, cb.OnPlace)

	local gridFrame = Instance.new("Frame")
	gridFrame.BackgroundTransparency, gridFrame.Size, gridFrame.LayoutOrder, gridFrame.Parent = 1, UDim2.new(1, 0, 0, 128), 3, panel
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder = UDim2.new(1 / 3, -4, 0, 39), UDim2.fromOffset(5, 5), Enum.SortOrder.LayoutOrder
	grid.Parent = gridFrame

	for idx, rawId in ORDER do
		local partId = rawId :: Types.TrapPartId
		local spec = CATALOG[partId]
		if spec then
			local cell = makeBtn(gridFrame, "", UDim2.fromOffset(100, 39), C_CARD, 11, 6)
			cell.LayoutOrder = idx
			local st = styleBox(cell, 6, Color3.fromRGB(55, 68, 92), 1.0)
			if st then
				partStrokes[partId] = st
			end
			local swatch = Instance.new("Frame")
			swatch.Size, swatch.Position, swatch.BackgroundColor3, swatch.BorderSizePixel = UDim2.fromOffset(8, 25), UDim2.fromOffset(6, 7), spec.Color, 0
			swatch.Parent = cell
			styleBox(swatch, 3, nil, nil)

			local nameLbl = makeLabel(cell, spec.Name, UDim2.new(1, -22, 1, 0), 11, C_TEXT, true)
			nameLbl.Position, nameLbl.TextWrapped = UDim2.fromOffset(18, 0), true
			onTap(cell, function() cb.OnSelectPart(partId) end)
		end
	end

	local presetHdr = makeLabel(panel, "PRESETS (SLOTS 1-5)", UDim2.new(1, 0, 0, 13), 10, C_DIM, true)
	presetHdr.LayoutOrder = 4
	local presetRow = Instance.new("Frame")
	presetRow.BackgroundTransparency, presetRow.Size, presetRow.LayoutOrder, presetRow.Parent = 1, UDim2.new(1, 0, 0, 64), 5, panel
	local pList = Instance.new("UIListLayout")
	pList.FillDirection, pList.Padding, pList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 4), presetRow

	for slot = 1, MAX_SLOTS do
		local card = Instance.new("Frame")
		card.BackgroundColor3, card.Size, card.Parent = C_CARD, UDim2.new(1 / MAX_SLOTS, -4, 1, 0), presetRow
		styleBox(card, 6, Color3.fromRGB(50, 62, 86), 1.0)

		local sLbl = makeLabel(card, string.format("#%d Empty", slot), UDim2.new(1, -6, 0, 16), 9, C_DIM, true)
		sLbl.Position = UDim2.fromOffset(3, 2)
		presetLabels[slot] = sLbl

		local loadBtn = makeBtn(card, "LOAD", UDim2.new(1, -6, 0, 19), Color3.fromRGB(45, 130, 195), 10, 4)
		loadBtn.Position = UDim2.fromOffset(3, 20)
		onTap(loadBtn, function() cb.OnLoadPreset(slot) end)

		local saveBtn = makeBtn(card, "SAVE", UDim2.new(1, -6, 0, 19), C_AMBER, 10, 4)
		saveBtn.Position, saveBtn.TextColor3 = UDim2.fromOffset(3, 42), Color3.fromRGB(20, 24, 34)
		onTap(saveBtn, function() cb.OnSavePreset(slot) end)
	end

	return {
		ScreenGui = gui,
		SetOpen = function(open: boolean)
			panel.Visible = open
			dock.BackgroundColor3 = if open then Color3.fromRGB(28, 72, 62) else C_BG
			if dockStroke then dockStroke.Color = if open then C_GREEN else C_CYAN end
		end,
		SetSelected = function(partId: Types.TrapPartId)
			for id, st in partStrokes do
				local sel = id == partId
				st.Color, st.Thickness = if sel then C_CYAN else Color3.fromRGB(55, 68, 92), if sel then 2.2 else 1.0
			end
		end,
		SetCounts = function(active: number, limit: number)
			countLbl.Text = string.format("Traps: %d/%d", active, limit)
		end,
		SetZoneAndValid = function(inLab: boolean, valid: boolean)
			zoneLbl.Text = if inLab then "LAB" else "STREET"
			zoneLbl.BackgroundColor3 = if inLab then Color3.fromRGB(45, 115, 210) else Color3.fromRGB(190, 120, 35)
			placeBtn.BackgroundColor3 = if valid then C_GREEN else Color3.fromRGB(70, 82, 98)
			placeBtn.TextTransparency = if valid then 0 else 0.35
		end,
		SetPresets = function(presets: { Types.PresetSummary }?)
			for i = 1, MAX_SLOTS do
				presetLabels[i].Text, presetLabels[i].TextColor3 = string.format("#%d Empty", i), C_DIM
			end
			if type(presets) ~= "table" then return end
			for _, p in presets do
				local lbl = presetLabels[p.Slot]
				if lbl then
					local name = if p.Name ~= "" then p.Name else ("Slot " .. tostring(p.Slot))
					lbl.Text = string.format("#%d %s (%d)", p.Slot, name, p.Count)
					lbl.TextColor3 = if p.Count > 0 then C_TEXT else C_DIM
				end
			end
		end,
		Destroy = function()
			for _, c in conns do c:Disconnect() end
			table.clear(conns)
			if dock.Parent then dock:Destroy() end
			gui:Destroy()
		end,
	}
end

return TrapDrawerView
