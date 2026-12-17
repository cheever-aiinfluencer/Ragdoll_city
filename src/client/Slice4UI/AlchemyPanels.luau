--!strict
-- Pure UI panel builders for Slice 4 Alchemy Lab Drawer (Mixer + re-exported Codex & Scan).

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
	{ Id = "NearestLab", Label = "Inject Lab" },
	{ Id = "SpawnLab", Label = "Spawn Lab" },
	{ Id = "SpawnStreet", Label = "Unleash Street!" },
}

local AlchemyPanels = {}
AlchemyPanels.BuildCodexTab = CodexPanel.BuildCodexTab
AlchemyPanels.BuildScanTab = BodyScanPanel.BuildScanTab

function AlchemyPanels.BuildMixerTab(parent: Frame, callbacks: MixerCallbacks): MixerTabHandle
	UiKit.Label(parent, "Header", "BASE SERUMS (PICK 2–3 TO BLEND)", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 0), 14, Theme.TextSoft, Enum.Font.GothamBold)

	local gridWrap = UiKit.Frame(parent, "SerumGrid", UDim2.new(1, 0, 0, 118), UDim2.fromOffset(0, 25), Theme.BgCard, 1)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.25, -5, 0, 56)
	grid.CellPadding = UDim2.fromOffset(5, 5)
	grid.FillDirectionMaxCells = 4
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridWrap

	local serumTiles: { [string]: { Btn: TextButton, Stroke: UIStroke, Badge: TextLabel, Def: SerumDef } } = {}
	for idx, sid in AlchemyCatalog.SerumOrder do
		local def = SERUMS[sid]
		local btn = UiKit.Button(gridWrap, "Serum_" .. sid, "", UDim2.fromOffset(80, 44), UDim2.new(), Theme.BgCard:Lerp(def.Color, 0.14), 12)
		btn.LayoutOrder = idx
		UiKit.Corner(btn, 7)
		local stroke = UiKit.Stroke(btn, def.Color, 1.2, 0.45)

		local strip = UiKit.Frame(btn, "Strip", UDim2.new(1, -40, 0, 5), UDim2.fromOffset(5, 4), def.Color)
		UiKit.Corner(strip, 2)
		UiKit.Label(btn, "Name", def.Name, UDim2.new(1, -8, 0, 18), UDim2.fromOffset(4, 13), 15, Theme.TextBright, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		local tag = if def.Scale ~= 1 then string.format("%.2gx Size", def.Scale) else string.format("%.2gx Pitch", def.VoicePitch)
		UiKit.Label(btn, "Meta", tag, UDim2.new(1, -8, 0, 18), UDim2.fromOffset(4, 33), 13, Theme.TextSoft, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
		local badge = UiKit.Label(btn, "Order", "", UDim2.fromOffset(27, 15), UDim2.new(1, -32, 0, 0), 12, def.Color, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

		btn.Activated:Connect(function()
			callbacks.OnToggleSerum(sid)
		end)
		serumTiles[sid] = { Btn = btn, Stroke = stroke, Badge = badge, Def = def }
	end

	-- 3 visual blend slots + Clear button
	local slotRow = UiKit.Frame(parent, "BlendRow", UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, 150), Theme.BgCard, 1)
	local slots: { { Btn: TextButton, Stroke: UIStroke } } = {}
	for i = 1, 3 do
		local sBtn = UiKit.Button(slotRow, "Slot" .. i, "Slot " .. i, UDim2.new(0.25,-5,0,44), UDim2.new((i - 1) * 0.25,0,0,2), Theme.BgSlot, 14, Theme.TextMuted)
		UiKit.Corner(sBtn, 7)
		local sStroke = UiKit.Stroke(sBtn, Theme.StrokeMuted, 1.2)
		sBtn.Activated:Connect(function()
			callbacks.OnRemoveSlot(i)
		end)
		table.insert(slots, { Btn = sBtn, Stroke = sStroke })
	end

	local clearBtn = UiKit.Button(slotRow, "ClearBtn", "CLEAR", UDim2.new(0.25,-5,0,44), UDim2.new(0.75,0,0,2), Color3.fromRGB(87,39,64), 14, Theme.TextSoft)
	UiKit.Corner(clearBtn, 7)
	UiKit.Stroke(clearBtn, Color3.fromRGB(130, 75, 110), 1.2)
	clearBtn.Activated:Connect(function()
		callbacks.OnClear()
	end)

	-- 3 target mode pills
	local modeRow = UiKit.Frame(parent, "ModeRow", UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 205), Theme.BgCard, 1)
	local modeList = Instance.new("UIListLayout")
	modeList.FillDirection = Enum.FillDirection.Horizontal
	modeList.Padding = UDim.new(0, 6)
	modeList.SortOrder = Enum.SortOrder.LayoutOrder
	modeList.Parent = modeRow

	local modeBtns: { [string]: { Btn: TextButton, Stroke: UIStroke } } = {}
	for idx, entry in TARGET_MODES do
		local pill = UiKit.Button(modeRow, "Mode_" .. entry.Id, entry.Label, UDim2.new(1 / 3, -4, 1, 0), UDim2.new(), Theme.BgCardDim, 14, Theme.TextSoft)
		pill.LayoutOrder = idx
		pill.TextWrapped = true
		UiKit.Corner(pill, 7)
		local pStroke = UiKit.Stroke(pill, Theme.StrokeMuted, 1.2)
		pill.Activated:Connect(function()
			callbacks.OnSelectMode(entry.Id)
		end)
		modeBtns[entry.Id] = { Btn = pill, Stroke = pStroke }
	end

	-- Live recipe preview & bright MIX & INJECT CTA
	local previewLbl = UiKit.Label(parent, "Preview", "Select 2–3 serums above to mix", UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 251), 14, Theme.TextSoft, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	previewLbl.TextWrapped = true
	local mixBtn = UiKit.Button(parent, "MixBtn", "MIX & INJECT", UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 291), Color3.fromRGB(0, 212, 185), 18, Color3.fromRGB(8, 16, 22))
	mixBtn.Font = Enum.Font.GothamBlack
	UiKit.Corner(mixBtn, 9)
	local mixStroke = UiKit.Stroke(mixBtn, Theme.NeonCyan, 1.8)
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
			tile.Stroke.Thickness = if ord then 2.2 else 1.2
			tile.Stroke.Transparency = if ord then 0 else 0.5
			tile.Btn.BackgroundColor3 = if ord then Theme.BgCard:Lerp(tile.Def.Color, 0.34) else Theme.BgCard:Lerp(tile.Def.Color, 0.12)
			tile.Badge.Text = if ord then ("#" .. ord) else ""
		end

		for i = 1, 3 do
			local sid = selected[i]
			local slot = slots[i]
			if sid and SERUMS[sid] then
				local def = SERUMS[sid]
				slot.Btn.Text = def.Name
				slot.Btn.TextColor3 = Theme.TextBright
				slot.Btn.BackgroundColor3 = Theme.BgCard:Lerp(def.Color, 0.32)
				slot.Stroke.Color = def.Color
			else
				slot.Btn.Text = "Slot " .. i
				slot.Btn.TextColor3 = Theme.TextMuted
				slot.Btn.BackgroundColor3 = Theme.BgSlot
				slot.Stroke.Color = Theme.StrokeMuted
			end
		end

		for _, entry in TARGET_MODES do
			local item = modeBtns[entry.Id]
			local active = entry.Id == mode
			item.Btn.BackgroundColor3 = if active then Color3.fromRGB(88, 48, 178) else Theme.BgCardDim
			item.Btn.TextColor3 = if active then Theme.TextBright else Theme.TextSoft
			item.Stroke.Color = if active then Theme.NeonCyan else Theme.StrokeMuted
			item.Stroke.Thickness = if active then 1.8 else 1.1
		end

		local count = #selected
		mixBtn.Interactable = count >= 2
		mixBtn.BackgroundColor3 = if count >= 2 then Color3.fromRGB(0, 212, 185) else Color3.fromRGB(40, 46, 64)
		mixBtn.TextColor3 = if count >= 2 then Color3.fromRGB(8, 16, 22) else Theme.TextMuted
		mixStroke.Color = if count >= 2 then Theme.NeonCyan else Theme.StrokeMuted

		if count == 0 then
			previewLbl.Text = "Pick 2–3 serums, choose target, press MIX & INJECT"
			previewLbl.TextColor3 = Theme.TextMuted
		elseif count == 1 then
			previewLbl.Text = SERUMS[selected[1]].Name .. " selected • Pick one more serum"
			previewLbl.TextColor3 = SERUMS[selected[1]].Color
		else
			local recipe = AlchemyCatalog.ResolveRecipe(selected)
			if recipe and discovered[recipe.Id] then
				previewLbl.Text = "Known Formula: " .. recipe.Name .. " (" .. recipe.EffectTag .. ")"
				previewLbl.TextColor3 = recipe.Color
			elseif recipe then
				previewLbl.Text = "NEW COMPOUND DETECTED — MIX TO DISCOVER!"
				previewLbl.TextColor3 = Theme.NeonGold
			else
				previewLbl.Text = "Experimental Blend (" .. count .. " Serums)"
				previewLbl.TextColor3 = Theme.NeonCyan
			end
		end
	end

	local function flashStatus(text: string)
		mixBtn.Text = text
		task.delay(0.45, function()
			if mixBtn.Parent then
				mixBtn.Text = "MIX & INJECT"
			end
		end)
	end

	return { Refresh = refresh, FlashStatus = flashStatus }
end

return table.freeze(AlchemyPanels)
