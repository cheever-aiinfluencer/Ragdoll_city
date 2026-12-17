--!strict
-- Pure UI view builder for Slice 3 Build Mode (dock button, responsive contraption drawer, 5-slot presets bar).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))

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
local C_TEXT, C_DIM = Color3.fromRGB(240, 246, 255), Color3.fromRGB(178, 194, 218)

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

	-- Build drawer is opened from the consolidated WORLD hub or [V] hotkey (no extra HUD button).
	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint = "ContraptionDrawer", Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.BackgroundColor3, panel.Active, panel.Visible = C_BG, true, false
	panel.Parent = gui
	styleBox(panel, 15, Color3.fromRGB(13,18,41), 3)
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	local header = Instance.new("Frame")
	header.BackgroundTransparency, header.Size, header.Position, header.Parent = 1, UDim2.new(1,-16,0,44), UDim2.fromOffset(8,8), panel
	local countLbl = makeLabel(header, string.format("BUILD  0/%d",maxCount), UDim2.new(1,-126,1,0), 17, C_TEXT, true)
	countLbl.Font = Enum.Font.GothamBlack
	local zoneLbl = makeLabel(header, "STREET", UDim2.fromOffset(64,28), 13, C_TEXT, true)
	zoneLbl.BackgroundTransparency, zoneLbl.BackgroundColor3 = 0, C_CARD
	zoneLbl.TextXAlignment, zoneLbl.Position = Enum.TextXAlignment.Center, UDim2.new(1,-118,0,8)
	styleBox(zoneLbl,7,nil,nil)
	local closeBtn = makeBtn(header,"X",UDim2.fromOffset(44,44),C_RED,18,10)
	closeBtn.Name, closeBtn.Position = "CloseBtn", UDim2.new(1,-44,0,0)
	onTap(closeBtn,cb.OnClose)
	local actions = Instance.new("Frame")
	actions.Name, actions.BackgroundTransparency, actions.Parent = "ActionBar",1,panel
	actions.Position, actions.Size = UDim2.new(0,8,1,-56),UDim2.new(1,-16,0,48)
	local actList = Instance.new("UIListLayout")
	actList.FillDirection, actList.Padding, actList.SortOrder, actList.Parent = Enum.FillDirection.Horizontal,UDim.new(0,5),Enum.SortOrder.LayoutOrder,actions
	local function action(title: string, color: Color3, index: number, fn: () -> ())
		local b = makeBtn(actions,title,UDim2.new(1/3,-4,1,0),color,14,10)
		b.Name, b.LayoutOrder, b.Font = title,index,Enum.Font.GothamBlack
		onTap(b,fn)
		return b
	end
	local placeBtn = action("PLACE",C_GREEN,1,cb.OnPlace)
	action("ROTATE",C_CARD,2,cb.OnRotate)
	action("UNDO",C_CARD,3,cb.OnUndo)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel = "BuildScroll",1,0
	scroll.Size, scroll.Position = UDim2.new(1,-12,1,-122),UDim2.fromOffset(8,60)
	scroll.CanvasSize,scroll.AutomaticCanvasSize,scroll.ScrollingDirection = UDim2.new(),Enum.AutomaticSize.Y,Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness,scroll.ScrollBarImageColor3,scroll.Parent = 4,C_CYAN,panel
	local gridFrame = Instance.new("Frame")
	gridFrame.BackgroundTransparency,gridFrame.Position,gridFrame.Parent = 1,UDim2.fromOffset(3,3),scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding, grid.SortOrder,grid.Parent = UDim2.fromOffset(8,8),Enum.SortOrder.LayoutOrder,gridFrame
	local icon = require(script.Parent.TrapBadge)
	for idx, rawId in ORDER do
		local partId = rawId :: Types.TrapPartId
		local spec = CATALOG[partId]
		if spec then
			local cell = makeBtn(gridFrame, "", UDim2.fromOffset(120, 66), C_CARD, 14, 9)
			cell.LayoutOrder = idx
			local st = styleBox(cell, 6, Color3.fromRGB(55, 68, 92), 1.0)
			if st then
				partStrokes[partId] = st
			end
			cell.Name = "Part_" .. rawId
			icon(cell,rawId,spec.Color)
			local nameLbl = makeLabel(cell,spec.Name,UDim2.new(1,-51,1,0),13,C_TEXT,true)
			nameLbl.Position, nameLbl.TextWrapped = UDim2.fromOffset(48,0), true
			onTap(cell, function() cb.OnSelectPart(partId) end)
		end
	end

	local presetHdr = makeLabel(scroll,"SAVED BUILDS",UDim2.new(1,-116,0,44),14,C_DIM,true)
	local clear = makeBtn(scroll,"CLEAR ALL",UDim2.fromOffset(101,44),C_RED,13,8)
	onTap(clear,cb.OnClear)
	for slot = 1,MAX_SLOTS do
		local row = Instance.new("Frame")
		row.BackgroundTransparency,row.Size,row.Parent = 1,UDim2.new(1,-10,0,44),scroll
		local lbl = makeLabel(row,"#" .. slot .. " Empty",UDim2.new(1,-136,1,0),13,C_DIM,true)
		presetLabels[slot] = lbl
		local loadBtn = makeBtn(row,"LOAD",UDim2.fromOffset(60,44),C_CARD,13,8)
		loadBtn.Position = UDim2.new(1,-124,0,0)
		onTap(loadBtn,function() cb.OnLoadPreset(slot) end)
		local saveBtn = makeBtn(row,"SAVE",UDim2.fromOffset(58,44),C_AMBER,13,8)
		saveBtn.Position,saveBtn.TextColor3 = UDim2.new(1,-58,0,0),C_BG
		onTap(saveBtn,function() cb.OnSavePreset(slot) end)
	end
	local function resize()
		local size = gui.AbsoluteSize
		local cols = if size.X<900 or size.Y<480 then 2 else 3
		local height = math.ceil(#ORDER/cols)*74-8
		local portrait = size.Y > size.X
		panel.AnchorPoint = if portrait then Vector2.new(0.5,1) else Vector2.new(0,0.5)
		panel.Position = if portrait then UDim2.new(0.5,0,1,-12) else UDim2.new(0,12,0.5,0)
		panel.Size = UDim2.fromOffset(math.min(size.X-24, if cols==2 then 276 else 440), math.min(size.Y-24, if portrait then size.Y*0.53 else 680))
		gridFrame.Size,grid.CellSize = UDim2.new(1,-10,0,height),UDim2.new(1/cols,-6,0,66)
		presetHdr.Position,clear.Position = UDim2.fromOffset(1,height+12),UDim2.new(1,-111,0,height+12)
		for slot,lbl in presetLabels do
			local parent = lbl.Parent :: Frame
			parent.Position = UDim2.fromOffset(0,height+12+slot*50)
		end
	end
	table.insert(conns,gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	resize()
	return {
		ScreenGui = gui,
		SetOpen = function(open: boolean)
			panel.Visible = open
		end,
		SetSelected = function(partId: Types.TrapPartId)
			for id, st in partStrokes do
				local sel = id == partId
				st.Color, st.Thickness = if sel then C_CYAN else Color3.fromRGB(55, 68, 92), if sel then 2.2 else 1.0
			end
		end,
		SetCounts = function(active: number, limit: number)
			countLbl.Text = string.format("BUILD  %d/%d", active, limit)
		end,
		SetZoneAndValid = function(inLab: boolean, valid: boolean)
			zoneLbl.Text = if inLab then "LAB" else "STREET"
			zoneLbl.BackgroundColor3 = if inLab then Color3.fromRGB(45, 115, 210) else Color3.fromRGB(190, 120, 35)
			placeBtn.BackgroundColor3 = if valid then C_GREEN else Color3.fromRGB(70, 82, 98)
			placeBtn.TextColor3 = if valid then C_BG else C_DIM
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
			gui:Destroy()
		end,
	}
end

return TrapDrawerView
