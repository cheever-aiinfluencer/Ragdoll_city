--!strict
-- Body Scan & Bolt-On Cybernetic Prosthetics tab builder for Slice 4 Lab Drawer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

type ProstheticDef = {
	Name: string,
	Slot: Types.ProstheticSlot,
	Color: Color3,
	Desc: string,
}

type LimbRow = {
	ValueLabel: TextLabel,
	Fill: Frame,
}

type ProstheticRow = {
	Button: TextButton,
	Stroke: UIStroke,
	SlotTag: TextLabel,
	Def: ProstheticDef,
}

export type ScanCallbacks = {
	OnScanNearest: () -> (),
	OnInstallProsthetic: (prostheticId: Types.ProstheticId) -> (),
}

export type ScanTabHandle = {
	Refresh: (scan: Types.BodyScanResult?) -> (),
}

local Theme = UiKit.Theme
local PROSTHETICS = AlchemyCatalog.Prosthetics :: { [string]: ProstheticDef }
local BASE_HP = GameConfig.Ragdoll.BaseLimbHP
local FRACTURE_HP = GameConfig.Ragdoll.FractureThresholdHP

local LIMB_LIST: { { Id: Types.LimbId, Label: string } } = {
	{ Id = "Head", Label = "Head" },
	{ Id = "Torso", Label = "Torso" },
	{ Id = "LeftArm", Label = "Left Arm" },
	{ Id = "RightArm", Label = "Right Arm" },
	{ Id = "LeftLeg", Label = "Left Leg" },
	{ Id = "RightLeg", Label = "Right Leg" },
}

local BodyScanPanel = {}

local function getLimbColor(hp: number, fractured: boolean): Color3
	if fractured or hp <= FRACTURE_HP then
		return Theme.NeonRed
	elseif hp <= 65 then
		return Theme.NeonAmber
	end
	return Theme.NeonGreen
end

function BodyScanPanel.BuildScanTab(parent: Frame, callbacks: ScanCallbacks): ScanTabHandle
	-- Top action + dummy readout row
	local scanBtn = UiKit.Button(
		parent,
		"ScanNearestBtn",
		"SCAN NEAREST\nDUMMY",
		UDim2.fromOffset(112, 54),
		UDim2.fromOffset(0, 0),
		Color3.fromRGB(22, 148, 175),
		12,
		Theme.TextBright
	)
	scanBtn.TextWrapped = true
	UiKit.Corner(scanBtn, 8)
	UiKit.Stroke(scanBtn, Theme.NeonCyan, 1.6)
	scanBtn.MouseButton1Click:Connect(function()
		callbacks.OnScanNearest()
	end)

	local readout = UiKit.Frame(parent, "ReadoutCard", UDim2.new(1, -118, 0, 54), UDim2.fromOffset(118, 0), Theme.BgCard)
	UiKit.Corner(readout, 8)
	UiKit.Stroke(readout, Theme.StrokeMuted, 1.2)
	UiKit.Padding(readout, 5, 8, 5, 8)

	local idLabel = UiKit.Label(readout, "DummyId", "No Dummy Scanned", UDim2.new(0.62, 0, 0, 18), UDim2.fromOffset(0, 0), 12, Theme.TextBright, Enum.Font.GothamBold)
	local archBadge = UiKit.Label(readout, "Archetype", "IDLE", UDim2.new(0.36, 0, 0, 18), UDim2.fromScale(0.64, 0), 10, Theme.NeonCyan, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
	local moodLabel = UiKit.Label(readout, "Mood", "Tap Scan near any dummy", UDim2.new(0.54, 0, 0, 18), UDim2.fromOffset(0, 22), 11, Theme.TextSoft)
	local mutBadge = UiKit.Label(readout, "Mutation", "Unmutated", UDim2.new(0.45, 0, 0, 18), UDim2.new(0.55, 0, 0, 22), 10, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

	-- 6 color-coded Limb HP / Fracture progress bars
	UiKit.Label(parent, "LimbHeader", "LIMB VITALS & FRACTURES", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 60), 10, Theme.TextMuted, Enum.Font.GothamBold)
	local limbsWrap = UiKit.Frame(parent, "LimbGrid", UDim2.new(1, 0, 0, 88), UDim2.fromOffset(0, 76), Theme.BgCard, 1)
	local limbGrid = Instance.new("UIGridLayout")
	limbGrid.CellSize = UDim2.new(0.5, -3, 0, 26)
	limbGrid.CellPadding = UDim2.fromOffset(6, 4)
	limbGrid.SortOrder = Enum.SortOrder.LayoutOrder
	limbGrid.Parent = limbsWrap

	local limbRows: { [string]: LimbRow } = {}
	for idx, limb in LIMB_LIST do
		local cell = UiKit.Frame(limbsWrap, "Limb_" .. limb.Id, UDim2.fromOffset(100, 26), UDim2.new(), Theme.BgCardDim)
		cell.LayoutOrder = idx
		UiKit.Corner(cell, 5)
		UiKit.Padding(cell, 2, 6, 3, 6)

		UiKit.Label(cell, "Name", limb.Label, UDim2.new(0.56, 0, 0, 12), UDim2.fromOffset(0, 0), 10, Theme.TextSoft, Enum.Font.GothamBold)
		local valLbl = UiKit.Label(cell, "Val", "--", UDim2.new(0.44, 0, 0, 12), UDim2.fromScale(0.56, 0), 10, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

		local track = UiKit.Frame(cell, "Track", UDim2.new(1, 0, 0, 6), UDim2.fromOffset(0, 14), Theme.BgSlot)
		UiKit.Corner(track, 3)
		local fill = UiKit.Frame(track, "Fill", UDim2.fromScale(0, 1), UDim2.new(), Theme.NeonGreen)
		UiKit.Corner(fill, 3)

		limbRows[limb.Id] = { ValueLabel = valLbl, Fill = fill }
	end

	-- 5 Bolt-On Cybernetic Prosthetics buttons
	UiKit.Label(parent, "ProsHeader", "BOLT-ON CYBERNETIC PROSTHETICS", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 168), 10, Theme.TextMuted, Enum.Font.GothamBold)
	local prosWrap = UiKit.Frame(parent, "ProstheticsGrid", UDim2.new(1, 0, 0, 94), UDim2.fromOffset(0, 184), Theme.BgCard, 1)
	local prosGrid = Instance.new("UIGridLayout")
	prosGrid.CellSize = UDim2.new(0.5, -3, 0, 28)
	prosGrid.CellPadding = UDim2.fromOffset(6, 4)
	prosGrid.SortOrder = Enum.SortOrder.LayoutOrder
	prosGrid.Parent = prosWrap

	local prosRows: { [string]: ProstheticRow } = {}
	for idx, pid in AlchemyCatalog.ProstheticOrder do
		local def = PROSTHETICS[pid]
		local btn = UiKit.Button(prosWrap, "Pros_" .. pid, "", UDim2.fromOffset(100, 28), UDim2.new(), Theme.BgCard, 11)
		btn.LayoutOrder = idx
		UiKit.Corner(btn, 6)
		local stroke = UiKit.Stroke(btn, Theme.StrokeMuted, 1.2)

		local bar = UiKit.Frame(btn, "Accent", UDim2.new(0, 4, 1, -8), UDim2.fromOffset(4, 4), def.Color)
		UiKit.Corner(bar, 2)
		UiKit.Label(btn, "Title", def.Name, UDim2.new(1, -60, 1, 0), UDim2.fromOffset(12, 0), 11, Theme.TextBright, Enum.Font.GothamBold)
		local slotTag = UiKit.Label(btn, "Slot", def.Slot, UDim2.new(0, 44, 1, 0), UDim2.new(1, -48, 0, 0), 9, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

		btn.MouseButton1Click:Connect(function()
			callbacks.OnInstallProsthetic(pid)
		end)
		prosRows[pid] = { Button = btn, Stroke = stroke, SlotTag = slotTag, Def = def }
	end

	local function refresh(scan: Types.BodyScanResult?)
		if not scan then
			return
		end
		idLabel.Text = "ID: " .. tostring(scan.DummyId)
		archBadge.Text = string.upper(tostring(scan.Archetype))
		moodLabel.Text = "Mood: " .. tostring(scan.Mood)
		if scan.MutationName and scan.MutationName ~= "" then
			mutBadge.Text = "MUT: " .. scan.MutationName
			mutBadge.TextColor3 = Theme.NeonPurple
		else
			mutBadge.Text = "Unmutated"
			mutBadge.TextColor3 = Theme.TextMuted
		end

		local hpMap = scan.LimbHP or {}
		local fracMap = scan.Fractured or {}
		for _, limb in LIMB_LIST do
			local row = limbRows[limb.Id]
			local hp = if typeof(hpMap[limb.Id]) == "number" then hpMap[limb.Id] else BASE_HP
			local fractured = fracMap[limb.Id] == true or hp <= FRACTURE_HP
			local col = getLimbColor(hp, fractured)
			local pct = math.clamp(math.floor(hp + 0.5), 0, 100)
			row.Fill.Size = UDim2.fromScale(math.clamp(hp / BASE_HP, 0, 1), 1)
			row.Fill.BackgroundColor3 = col
			row.ValueLabel.Text = if fractured then (tostring(pct) .. "% FX") else (tostring(pct) .. "%")
			row.ValueLabel.TextColor3 = col
		end

		local equipped = scan.Prosthetics or {}
		for _, pid in AlchemyCatalog.ProstheticOrder do
			local row = prosRows[pid]
			local active = equipped[row.Def.Slot] == pid or equipped[pid] ~= nil
			row.Stroke.Color = if active then row.Def.Color else Theme.StrokeMuted
			row.Stroke.Thickness = if active then 2.0 else 1.2
			row.Button.BackgroundColor3 = if active then Theme.BgCard:Lerp(row.Def.Color, 0.24) else Theme.BgCard
			row.SlotTag.Text = if active then "ACTIVE" else row.Def.Slot
			row.SlotTag.TextColor3 = if active then row.Def.Color else Theme.TextMuted
		end
	end

	return { Refresh = refresh }
end

return table.freeze(BodyScanPanel)
