--!strict
-- Machined Grey-Steel Contraption Build Mode Workbench (part cards, live budget bar, 5-slot presets).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
local C = UiTheme.Colors

local TrapDrawerView = {}

local function styleBox(inst: GuiObject, radius: number, strokeColor: Color3?, thickness: number?, trans: number?): UIStroke?
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = inst
	if not strokeColor then return nil end
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency = strokeColor, thickness or 1.2, trans or 0.35
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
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
	btn.Font, btn.Text, btn.TextSize, btn.TextColor3 = Enum.Font.GothamBold, text, textSize, C.TextMain
	btn.Parent = parent
	styleBox(btn, radius, C.PanelStroke, 1, 0.45)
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
	gui.ScreenInsets, gui.ZIndexBehavior = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint = "ContraptionDrawer", Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.BackgroundColor3, panel.Active, panel.Visible = C.PanelBg, true, false
	panel.Parent = gui
	UiTheme.applyGlass(panel, C.SlowMoCyan, { CornerRadius = 14, StrokeThickness = 1.5, Transparency = 0.12, SheenPeriod = 6.6, CornerBolts = true })
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel

	local header = Instance.new("Frame")
	header.BackgroundColor3, header.BackgroundTransparency, header.BorderSizePixel = C.SteelDark, 0.22, 0
	header.Size, header.Position, header.ZIndex, header.Parent = UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 10), 4, panel
	styleBox(header, 10, C.PanelStroke, 1, 0.45)
	local trim = UiTheme.makePanel(header, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), C.SlowMoCyan, 0, 2)
	trim.ZIndex = 5

	local countLbl = makeLabel(header, string.format("WORKBENCH  0/%d", maxCount), UDim2.new(1, -138, 1, 0), 15, C.TextMain, true)
	countLbl.Font, countLbl.Position, countLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(16, 0), 5

	local zoneLbl = makeLabel(header, "STREET", UDim2.fromOffset(68, 24), 11, C.SlowMoCyan, true)
	zoneLbl.BackgroundTransparency, zoneLbl.BackgroundColor3, zoneLbl.ZIndex = 0.16, C.PanelBg, 5
	zoneLbl.TextXAlignment, zoneLbl.Position = Enum.TextXAlignment.Center, UDim2.new(1, -114, 0.5, -12)
	styleBox(zoneLbl, 99, C.SlowMoCyan, 1, 0.35)

	local closeBtn = makeBtn(header, "×", UDim2.fromOffset(34, 34), Color3.fromRGB(48, 32, 40), 20, 8)
	closeBtn.Name, closeBtn.Position, closeBtn.TextColor3, closeBtn.ZIndex = "CloseBtn", UDim2.new(1, -39, 0.5, -17), C.AccentRed, 6
	local xS = closeBtn:FindFirstChildOfClass("UIStroke")
	if xS then xS.Color, xS.Transparency = C.AccentRed, 0.35 end
	onTap(closeBtn, cb.OnClose)

	local actions = Instance.new("Frame")
	actions.Name, actions.BackgroundTransparency, actions.ZIndex, actions.Parent = "ActionBar", 1, 4, panel
	actions.Position, actions.Size = UDim2.new(0, 10, 1, -54), UDim2.new(1, -20, 0, 44)
	local actList = Instance.new("UIListLayout")
	actList.FillDirection, actList.Padding, actList.SortOrder, actList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder, actions
	local function action(title: string, color: Color3, index: number, fn: () -> ())
		local b = makeBtn(actions, title, UDim2.new(1 / 3, -4, 1, 0), color, 13, 9)
		b.Name, b.LayoutOrder, b.Font = title, index, Enum.Font.GothamBlack
		onTap(b, fn)
		return b
	end
	local placeBtn = action("PLACE", C.CashGreen, 1, cb.OnPlace)
	placeBtn.TextColor3 = C.SteelDark
	action("ROTATE", C.PanelLight, 2, cb.OnRotate)
	action("UNDO", C.PanelLight, 3, cb.OnUndo)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel = "BuildScroll", 1, 0
	scroll.Size, scroll.Position, scroll.ZIndex = UDim2.new(1, -16, 1, -124), UDim2.fromOffset(10, 62), 4
	scroll.CanvasSize, scroll.AutomaticCanvasSize, scroll.ScrollingDirection = UDim2.new(), Enum.AutomaticSize.Y, Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness, scroll.ScrollBarImageColor3, scroll.Parent = 4, C.SlowMoCyan, panel

	local gridFrame = Instance.new("Frame")
	gridFrame.BackgroundTransparency, gridFrame.Position, gridFrame.Parent = 1, UDim2.fromOffset(2, 2), scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.fromOffset(8, 8), Enum.SortOrder.LayoutOrder, gridFrame
	local icon = require(script.Parent.TrapBadge)

	for idx, rawId in ORDER do
		local partId = rawId :: Types.TrapPartId
		local spec = CATALOG[partId]
		if spec then
			local cell = makeBtn(gridFrame, "", UDim2.fromOffset(120, 62), C.PanelLight, 13, 9)
			cell.LayoutOrder, cell.BackgroundTransparency = idx, 0.22
			local st = cell:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color, st.Thickness, st.Transparency = C.PanelStroke, 1.1, 0.45
				partStrokes[partId] = st
			end
			cell.Name = "Part_" .. rawId
			icon(cell, rawId, spec.Color)
			local nameLbl = makeLabel(cell, string.upper(spec.Name), UDim2.new(1, -52, 1, 0), 11, C.TextMain, true)
			nameLbl.Position, nameLbl.TextWrapped = UDim2.fromOffset(48, 0), true
			onTap(cell, function() cb.OnSelectPart(partId) end)
		end
	end

	local presetHdr = makeLabel(scroll, "SAVED BLUEPRINTS", UDim2.new(1, -116, 0, 36), 11, C.TextMuted, true)
	presetHdr.Font = Enum.Font.GothamBlack
	local clear = makeBtn(scroll, "CLEAR ALL", UDim2.fromOffset(98, 34), Color3.fromRGB(54, 28, 38), 11, 8)
	clear.TextColor3 = C.AccentRed
	local clS = clear:FindFirstChildOfClass("UIStroke")
	if clS then clS.Color, clS.Transparency = C.AccentRed, 0.35 end
	onTap(clear, cb.OnClear)

	for slot = 1, MAX_SLOTS do
		local row = Instance.new("Frame")
		row.BackgroundColor3, row.BackgroundTransparency, row.BorderSizePixel = C.SteelDark, 0.24, 0
		row.Size, row.Parent = UDim2.new(1, -10, 0, 42), scroll
		styleBox(row, 8, C.PanelStroke, 1, 0.5)
		local lbl = makeLabel(row, "#" .. slot .. " Empty", UDim2.new(1, -138, 1, 0), 12, C.TextMuted, true)
		lbl.Position = UDim2.fromOffset(10, 0)
		presetLabels[slot] = lbl
		local loadBtn = makeBtn(row, "LOAD", UDim2.fromOffset(56, 30), C.PanelLight, 11, 7)
		loadBtn.Position = UDim2.new(1, -124, 0.5, -15)
		onTap(loadBtn, function() cb.OnLoadPreset(slot) end)
		local saveBtn = makeBtn(row, "SAVE", UDim2.fromOffset(56, 30), C.AccentGold, 11, 7)
		saveBtn.Position, saveBtn.TextColor3 = UDim2.new(1, -62, 0.5, -15), C.SteelDark
		onTap(saveBtn, function() cb.OnSavePreset(slot) end)
	end

	local function resize()
		local size = gui.AbsoluteSize
		local cols = if size.X < 900 or size.Y < 480 then 2 else 3
		local height = math.ceil(#ORDER / cols) * 70 - 8
		local portrait = size.Y > size.X
		panel.AnchorPoint = if portrait then Vector2.new(0.5, 1) else Vector2.new(0, 0.5)
		panel.Position = if portrait then UDim2.new(0.5, 0, 1, -12) else UDim2.new(0, 12, 0.5, 0)
		panel.Size = UDim2.fromOffset(math.min(size.X - 24, if cols == 2 then 292 else 456), math.min(size.Y - 24, if portrait then size.Y * 0.55 else 660))
		gridFrame.Size, grid.CellSize = UDim2.new(1, -10, 0, height), UDim2.new(1 / cols, -6, 0, 62)
		presetHdr.Position, clear.Position = UDim2.fromOffset(2, height + 12), UDim2.new(1, -108, 0, height + 12)
		for slot, lbl in presetLabels do
			local parent = lbl.Parent :: Frame
			parent.Position = UDim2.fromOffset(0, height + 10 + slot * 48)
		end
	end
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	resize()

	return {
		ScreenGui = gui,
		SetOpen = function(open: boolean) panel.Visible = open end,
		SetSelected = function(partId: Types.TrapPartId)
			for id, st in partStrokes do
				local sel = id == partId
				st.Color, st.Thickness, st.Transparency = if sel then C.SlowMoCyan else C.PanelStroke, if sel then 2.0 else 1.1, if sel then 0.05 else 0.45
			end
		end,
		SetCounts = function(active: number, limit: number)
			countLbl.Text = string.format("WORKBENCH  %d/%d", active, limit)
		end,
		SetZoneAndValid = function(inLab: boolean, valid: boolean)
			zoneLbl.Text = if inLab then "LAB" else "STREET"
			zoneLbl.TextColor3 = if inLab then C.SlowMoCyan else C.AccentGold
			placeBtn.BackgroundColor3 = if valid then C.CashGreen else C.PanelLight
			placeBtn.TextColor3 = if valid then C.SteelDark else C.TextMuted
		end,
		SetPresets = function(presets: { Types.PresetSummary }?)
			for i = 1, MAX_SLOTS do
				presetLabels[i].Text, presetLabels[i].TextColor3 = string.format("#%d Empty", i), C.TextMuted
			end
			if type(presets) ~= "table" then return end
			for _, p in presets do
				local lbl = presetLabels[p.Slot]
				if lbl then
					local name = if p.Name ~= "" then p.Name else ("Slot " .. tostring(p.Slot))
					lbl.Text = string.format("#%d %s (%d)", p.Slot, name, p.Count)
					lbl.TextColor3 = if p.Count > 0 then C.TextMain else C.TextMuted
				end
			end
		end,
		Destroy = function()
			for _, c in conns do c:Disconnect() end
			table.clear(conns)
			gui:Destroy()
		end,
	}
end

return TrapDrawerView
