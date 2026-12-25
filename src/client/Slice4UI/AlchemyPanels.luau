--!strict
-- Machined Grey-Steel & Glowing Vial UI panel builders for Slice 4 Bio-Lab Mixer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local CodexPanel = require(script.Parent:WaitForChild("CodexPanel"))
local BodyScanPanel = require(script.Parent:WaitForChild("BodyScanPanel"))

export type TargetMode = "NearestLab" | "SpawnLab" | "SpawnStreet"
export type CodexTabHandle = CodexPanel.CodexTabHandle
export type ScanCallbacks = BodyScanPanel.ScanCallbacks
export type ScanTabHandle = BodyScanPanel.ScanTabHandle

type SerumDef = { Name: string, Color: Color3, VoicePitch: number, Scale: number }

export type MixerCallbacks = {
	OnToggleSerum: (serumId: Types.SerumId) -> (),
	OnRemoveSlot: (slotIndex: number) -> (),
	OnClear: () -> (),
	OnSelectMode: (mode: TargetMode) -> (),
	OnMix: () -> (),
}

export type MixerTabHandle = {
	Refresh: (selected: { Types.SerumId }, mode: TargetMode, discovered: { [string]: boolean }) -> (),
	FlashStatus: (text: string) -> (),
}

local Theme = UiKit.Theme
local SERUMS = AlchemyCatalog.Serums :: { [string]: SerumDef }

local TARGET_MODES: { { Id: TargetMode, Label: string } } = {
	{ Id = "NearestLab", Label = "INJECT LAB" },
	{ Id = "SpawnLab", Label = "SPAWN LAB" },
	{ Id = "SpawnStreet", Label = "UNLEASH STREET" },
}

local AlchemyPanels = {}
AlchemyPanels.BuildCodexTab = CodexPanel.BuildCodexTab
AlchemyPanels.BuildScanTab = BodyScanPanel.BuildScanTab

local function buildSerumVial(parent: Instance, col: Color3)
	-- Glass vial capsule with glowing reagent fluid inside
	local tube = UiKit.Frame(parent, "Vial", UDim2.fromOffset(18, 38), UDim2.fromOffset(8, 10), Theme.BgSlot, 0.08)
	UiKit.Corner(tube, 6)
	UiKit.Stroke(tube, Theme.SteelBright, 1, 0.45)

	local cap = UiKit.Frame(tube, "Cap", UDim2.new(1, -4, 0, 5), UDim2.fromOffset(2, 2), Theme.SteelBright, 0.2)
	UiKit.Corner(cap, 2)

	local fluid = UiKit.Frame(tube, "Fluid", UDim2.new(1, -4, 0, 22), UDim2.new(0, 2, 1, -24), col, 0.08)
	UiKit.Corner(fluid, 4)
	local fGrad = Instance.new("UIGradient")
	fGrad.Rotation = 90
	fGrad.Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.42), col)
	fGrad.Parent = fluid
end

function AlchemyPanels.BuildMixerTab(parent: Frame, callbacks: MixerCallbacks): MixerTabHandle
	UiKit.Label(parent, "Header", "REAGENT VIALS  •  SELECT 2–3 TO SYNTHESIZE", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 0), 11, Theme.TextSoft, Enum.Font.GothamBlack)

	local gridWrap = UiKit.Frame(parent, "SerumGrid", UDim2.new(1, 0, 0, 126), UDim2.fromOffset(0, 22), Theme.BgCard, 1)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.25, -5, 0, 58)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.FillDirectionMaxCells = 4
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridWrap

	local serumTiles: { [string]: { Btn: TextButton, Stroke: UIStroke, Badge: TextLabel, Def: SerumDef } } = {}
	for idx, sid in AlchemyCatalog.SerumOrder do
		local def = SERUMS[sid]
		local btn = UiKit.Button(gridWrap, "Serum_" .. sid, "", UDim2.fromOffset(80, 58), UDim2.new(), Theme.BgCardDim, 12)
		btn.LayoutOrder, btn.BackgroundTransparency = idx, 0.16
		UiKit.Corner(btn, 9)
		local stroke = UiKit.Stroke(btn, def.Color, 1.2, 0.48)

		buildSerumVial(btn, def.Color)
		UiKit.Label(btn, "Name", string.upper(def.Name), UDim2.new(1, -36, 0, 18), UDim2.fromOffset(32, 11), 13, Theme.TextBright, Enum.Font.GothamBlack)
		local tag = if def.Scale ~= 1 then string.format("%.2gx SIZE", def.Scale) else string.format("%.2gx VOICE", def.VoicePitch)
		UiKit.Label(btn, "Meta", tag, UDim2.new(1, -36, 0, 15), UDim2.fromOffset(32, 31), 10, Theme.TextMuted, Enum.Font.GothamBold)

		local badge = UiKit.Label(btn, "Order", "", UDim2.fromOffset(22, 16), UDim2.new(1, -26, 0, 4), 11, Theme.BgSlot, Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
		badge.BackgroundColor3, badge.BackgroundTransparency = def.Color, 1
		UiKit.Corner(badge, 4)

		btn.Activated:Connect(function()
			callbacks.OnToggleSerum(sid)
		end)
		serumTiles[sid] = { Btn = btn, Stroke = stroke, Badge = badge, Def = def }
	end

	-- 3 Machined Synthesis Chambers + Clear cap
	local slotRow = UiKit.Frame(parent, "BlendRow", UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 156), Theme.BgCard, 1)
	local slots: { { Btn: TextButton, Stroke: UIStroke, Fill: Frame } } = {}
	for i = 1, 3 do
		local sBtn = UiKit.Button(slotRow, "Slot" .. i, "CHAMBER 0" .. i, UDim2.new(0.25, -5, 0, 46), UDim2.new((i - 1) * 0.25, 0, 0, 2), Theme.BgSlot, 12, Theme.TextMuted)
		sBtn.ClipsDescendants, sBtn.BackgroundTransparency = true, 0.14
		UiKit.Corner(sBtn, 9)
		local sStroke = UiKit.Stroke(sBtn, Theme.StrokeMuted, 1.2, 0.4)
		local fill = UiKit.Frame(sBtn, "ChamberFill", UDim2.new(1, -12, 0, 3), UDim2.new(0, 6, 1, -5), Theme.StrokeMuted, 0.5)
		UiKit.Corner(fill, 2)
		sBtn.Activated:Connect(function()
			callbacks.OnRemoveSlot(i)
		end)
		table.insert(slots, { Btn = sBtn, Stroke = sStroke, Fill = fill })
	end

	local clearBtn = UiKit.Button(slotRow, "ClearBtn", "PURGE", UDim2.new(0.25, -5, 0, 46), UDim2.new(0.75, 0, 0, 2), Color3.fromRGB(52, 28, 38), 12, Theme.NeonRed)
	UiKit.Corner(clearBtn, 9)
	UiKit.Stroke(clearBtn, Theme.NeonRed, 1.2, 0.35)
	clearBtn.Activated:Connect(function()
		callbacks.OnClear()
	end)

	-- 3 Target Delivery Mode switches
	local modeRow = UiKit.Frame(parent, "ModeRow", UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 214), Theme.BgSlot, 0.32)
	UiKit.Corner(modeRow, 9)
	UiKit.Padding(modeRow, 3, 3, 3, 3)
	local modeList = Instance.new("UIListLayout")
	modeList.FillDirection = Enum.FillDirection.Horizontal
	modeList.Padding = UDim.new(0, 5)
	modeList.SortOrder = Enum.SortOrder.LayoutOrder
	modeList.Parent = modeRow

	local modeBtns: { [string]: { Btn: TextButton, Stroke: UIStroke } } = {}
	for idx, entry in TARGET_MODES do
		local pill = UiKit.Button(modeRow, "Mode_" .. entry.Id, entry.Label, UDim2.new(1 / 3, -4, 1, 0), UDim2.new(), Theme.BgCardDim, 12, Theme.TextSoft)
		pill.LayoutOrder = idx
		pill.TextWrapped = true
		UiKit.Corner(pill, 7)
		local pStroke = UiKit.Stroke(pill, Theme.StrokeMuted, 1.1, 0.5)
		pill.Activated:Connect(function()
			callbacks.OnSelectMode(entry.Id)
		end)
		modeBtns[entry.Id] = { Btn = pill, Stroke = pStroke }
	end

	-- Telemetry Formula Readout Banner
	local previewBox = UiKit.Frame(parent, "PreviewBox", UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 260), Theme.BgSlot, 0.2)
	UiKit.Corner(previewBox, 8)
	local previewStroke = UiKit.Stroke(previewBox, Theme.StrokeMuted, 1.1, 0.45)
	local previewLbl = UiKit.Label(previewBox, "Preview", "Select 2–3 reagent vials above to synthesize", UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), 12, Theme.TextSoft, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	previewLbl.TextWrapped = true

	-- Primary Reactor Trigger CTA
	local mixBtn = UiKit.Button(parent, "MixBtn", "SYNTHESIZE & INJECT", UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, 306), Theme.NeonCyan, 16, Theme.BgSlot)
	mixBtn.Font = Enum.Font.GothamBlack
	UiKit.Corner(mixBtn, 10)
	local mixStroke = UiKit.Stroke(mixBtn, Theme.NeonCyan, 1.6, 0.12)
	mixBtn.Activated:Connect(function()
		callbacks.OnMix()
	end)

	local function refresh(selected: { Types.SerumId }, mode: TargetMode, discovered: { [string]: boolean })
		local orderMap: { [string]: number } = {}
		for i, sid in selected do
			orderMap[sid] = i
		end
		for _, sid in AlchemyCatalog.SerumOrder do
			local tile = serumTiles[sid]
			local ord = orderMap[sid]
			tile.Stroke.Thickness = if ord then 2.0 else 1.1
			tile.Stroke.Transparency = if ord then 0.05 else 0.55
			tile.Btn.BackgroundColor3 = if ord then Theme.BgCard:Lerp(tile.Def.Color, 0.24) else Theme.BgCardDim
			tile.Badge.Text = if ord then ("#" .. ord) else ""
			tile.Badge.BackgroundTransparency = if ord then 0 else 1
		end

		for i = 1, 3 do
			local sid = selected[i]
			local slot = slots[i]
			if sid and SERUMS[sid] then
				local def = SERUMS[sid]
				slot.Btn.Text = string.upper(def.Name)
				slot.Btn.TextColor3 = Theme.TextBright
				slot.Btn.BackgroundColor3 = Theme.BgCard:Lerp(def.Color, 0.22)
				slot.Stroke.Color, slot.Stroke.Transparency = def.Color, 0.12
				slot.Fill.BackgroundColor3, slot.Fill.BackgroundTransparency = def.Color, 0
			else
				slot.Btn.Text = "CHAMBER 0" .. i
				slot.Btn.TextColor3 = Theme.TextMuted
				slot.Btn.BackgroundColor3 = Theme.BgSlot
				slot.Stroke.Color, slot.Stroke.Transparency = Theme.StrokeMuted, 0.48
				slot.Fill.BackgroundColor3, slot.Fill.BackgroundTransparency = Theme.StrokeMuted, 0.65
			end
		end

		for _, entry in TARGET_MODES do
			local item = modeBtns[entry.Id]
			local active = entry.Id == mode
			item.Btn.BackgroundColor3 = if active then Theme.NeonCyan else Theme.BgCardDim
			item.Btn.TextColor3 = if active then Theme.BgSlot else Theme.TextSoft
			item.Stroke.Color = if active then Theme.NeonCyan else Theme.StrokeMuted
			item.Stroke.Transparency = if active then 0.1 else 0.55
		end

		local count = #selected
		mixBtn.Interactable = count >= 2
		mixBtn.BackgroundColor3 = if count >= 2 then Theme.NeonCyan else Theme.BgCardDim
		mixBtn.TextColor3 = if count >= 2 then Theme.BgSlot else Theme.TextMuted
		mixStroke.Color = if count >= 2 then Theme.NeonCyan else Theme.StrokeMuted

		if count == 0 then
			previewLbl.Text = "Pick 2–3 reagent vials, choose target, press SYNTHESIZE & INJECT"
			previewLbl.TextColor3, previewStroke.Color = Theme.TextMuted, Theme.StrokeMuted
		elseif count == 1 then
			previewLbl.Text = string.upper(SERUMS[selected[1]].Name) .. " LOADED  •  ADD 1–2 MORE VIALS"
			previewLbl.TextColor3, previewStroke.Color = SERUMS[selected[1]].Color, SERUMS[selected[1]].Color
		else
			local recipe = AlchemyCatalog.ResolveRecipe(selected)
			if recipe and discovered[recipe.Id] then
				previewLbl.Text = "KNOWN COMPOUND: " .. string.upper(recipe.Name) .. "  (" .. recipe.EffectTag .. ")"
				previewLbl.TextColor3, previewStroke.Color = recipe.Color, recipe.Color
			elseif recipe then
				previewLbl.Text = "★ NEW MUTATION DETECTED — SYNTHESIZE TO DISCOVER!"
				previewLbl.TextColor3, previewStroke.Color = Theme.NeonGold, Theme.NeonGold
			else
				previewLbl.Text = "EXPERIMENTAL COMPOUND (" .. count .. " REAGENTS)"
				previewLbl.TextColor3, previewStroke.Color = Theme.NeonCyan, Theme.NeonCyan
			end
		end
	end

	local function flashStatus(text: string)
		mixBtn.Text = string.upper(text)
		task.delay(0.45, function()
			if mixBtn.Parent then
				mixBtn.Text = "SYNTHESIZE & INJECT"
			end
		end)
	end

	return { Refresh = refresh, FlashStatus = flashStatus }
end

return table.freeze(AlchemyPanels)
