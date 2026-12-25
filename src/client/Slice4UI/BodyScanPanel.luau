--!strict
-- Machined Grey-Steel Body Scan & Bolt-On Cybernetic Prosthetics Workbench tab.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets"))

type ProstheticDef = { Name: string, Slot: Types.ProstheticSlot, Color: Color3, Desc: string }
type LimbRow = { ValueLabel: TextLabel, Bar: { Root: Frame, Fill: Frame, SetRatio: (number, Color3?) -> () } }
type ProstheticRow = { Button: TextButton, Stroke: UIStroke, SlotTag: TextLabel, Def: ProstheticDef }

export type ScanCallbacks = {
	OnScanNearest: () -> (),
	OnInstallProsthetic: (prostheticId: Types.ProstheticId) -> (),
}
export type ScanTabHandle = { Refresh: (scan: Types.BodyScanResult?) -> () }

local Theme = UiKit.Theme
local PROSTHETICS = AlchemyCatalog.Prosthetics :: { [string]: ProstheticDef }
local BASE_HP = GameConfig.Ragdoll.BaseLimbHP
local FRACTURE_HP = GameConfig.Ragdoll.FractureThresholdHP

local LIMB_LIST: { { Id: Types.LimbId, Label: string } } = {
	{ Id = "Head", Label = "HEAD" },
	{ Id = "Torso", Label = "TORSO" },
	{ Id = "LeftArm", Label = "LEFT ARM" },
	{ Id = "RightArm", Label = "RIGHT ARM" },
	{ Id = "LeftLeg", Label = "LEFT LEG" },
	{ Id = "RightLeg", Label = "RIGHT LEG" },
}

local BodyScanPanel = {}

local function getLimbColor(hp: number, fractured: boolean): Color3
	if fractured or hp <= FRACTURE_HP then
		return Theme.NeonRed
	elseif hp <= 65 then
		return Theme.NeonAmber
	end
	return Theme.NeonCyan
end

function BodyScanPanel.BuildScanTab(parent: Frame, callbacks: ScanCallbacks): ScanTabHandle
	local scanBtn = UiKit.Button(
		parent,
		"ScanNearestBtn",
		"SCAN NEAREST\nSPECIMEN",
		UDim2.fromOffset(122, 54),
		UDim2.fromOffset(0, 0),
		Theme.NeonCyan,
		11,
		Theme.BgSlot
	)
	scanBtn.Font, scanBtn.TextWrapped = Enum.Font.GothamBlack, true
	UiKit.Corner(scanBtn, 9)
	UiKit.Stroke(scanBtn, Theme.NeonCyan, 1.5, 0.1)
	scanBtn.Activated:Connect(function()
		callbacks.OnScanNearest()
	end)

	local readout = UiKit.Frame(parent, "ReadoutCard", UDim2.new(1, -130, 0, 54), UDim2.fromOffset(130, 0), Theme.BgSlot, 0.18)
	UiKit.Corner(readout, 9)
	UiKit.Stroke(readout, Theme.StrokeMuted, 1.1, 0.42)
	UiKit.Padding(readout, 6, 10, 6, 10)

	local idLabel = UiKit.Label(readout, "DummyId", "NO SPECIMEN LOCKED", UDim2.new(0.62, 0, 0, 18), UDim2.fromOffset(0, 0), 12, Theme.TextBright, Enum.Font.GothamBlack)
	local archBadge = UiKit.Label(readout, "Archetype", "STANDBY", UDim2.new(0.36, 0, 0, 18), UDim2.fromScale(0.64, 0), 11, Theme.NeonCyan, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
	local moodLabel = UiKit.Label(readout, "Mood", "Press SCAN near any dummy", UDim2.new(0.56, 0, 0, 18), UDim2.fromOffset(0, 22), 11, Theme.TextSoft)
	local mutBadge = UiKit.Label(readout, "Mutation", "UNMUTATED", UDim2.new(0.44, 0, 0, 18), UDim2.new(0.56, 0, 0, 22), 11, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

	-- 6 Segmented Limb Vitals Telemetry Bars
	UiKit.Label(parent, "LimbHeader", "LIMB TELEMETRY & FRACTURE DIAGNOSTICS", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 62), 10, Theme.TextSoft, Enum.Font.GothamBlack)
	local limbsWrap = UiKit.Frame(parent, "LimbGrid", UDim2.new(1, 0, 0, 96), UDim2.fromOffset(0, 80), Theme.BgCard, 1)
	local limbGrid = Instance.new("UIGridLayout")
	limbGrid.CellSize = UDim2.new(0.5, -4, 0, 28)
	limbGrid.CellPadding = UDim2.fromOffset(6, 5)
	limbGrid.SortOrder = Enum.SortOrder.LayoutOrder
	limbGrid.Parent = limbsWrap

	local limbRows: { [string]: LimbRow } = {}
	for idx, limb in LIMB_LIST do
		local cell = UiKit.Frame(limbsWrap, "Limb_" .. limb.Id, UDim2.fromOffset(100, 28), UDim2.new(), Theme.BgCardDim, 0.2)
		cell.LayoutOrder = idx
		UiKit.Corner(cell, 7)
		UiKit.Stroke(cell, Theme.StrokeMuted, 1, 0.55)
		UiKit.Padding(cell, 3, 7, 3, 7)

		UiKit.Label(cell, "Name", limb.Label, UDim2.new(0.56, 0, 0, 11), UDim2.fromOffset(0, 0), 10, Theme.TextSoft, Enum.Font.GothamBold)
		local valLbl = UiKit.Label(cell, "Val", "--", UDim2.new(0.44, 0, 0, 11), UDim2.fromScale(0.56, 0), 10, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
		local segBar = SteelWidgets.makeSegmentedBar(cell, 6, Theme.NeonCyan, UDim2.new(1, 0, 0, 7), UDim2.fromOffset(0, 14), 5)
		segBar.SetRatio(0, Theme.StrokeMuted)

		limbRows[limb.Id] = { ValueLabel = valLbl, Bar = segBar }
	end

	-- 5 Bolt-On Cybernetic Prosthetic Hardware Modules
	UiKit.Label(parent, "ProsHeader", "CYBERNETIC WORKBENCH  •  BOLT-ON MODULES", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 184), 10, Theme.TextSoft, Enum.Font.GothamBlack)
	local prosWrap = UiKit.Frame(parent, "ProstheticsGrid", UDim2.new(1, 0, 0, 152), UDim2.fromOffset(0, 202), Theme.BgCard, 1)
	local prosGrid = Instance.new("UIGridLayout")
	prosGrid.CellSize = UDim2.new(0.5, -4, 0, 46)
	prosGrid.CellPadding = UDim2.fromOffset(6, 6)
	prosGrid.SortOrder = Enum.SortOrder.LayoutOrder
	prosGrid.Parent = prosWrap

	local prosRows: { [string]: ProstheticRow } = {}
	for idx, pid in AlchemyCatalog.ProstheticOrder do
		local def = PROSTHETICS[pid]
		local btn = UiKit.Button(prosWrap, "Pros_" .. pid, "", UDim2.fromOffset(100, 46), UDim2.new(), Theme.BgCardDim, 11)
		btn.LayoutOrder, btn.BackgroundTransparency = idx, 0.16
		UiKit.Corner(btn, 8)
		local stroke = UiKit.Stroke(btn, Theme.StrokeMuted, 1.1, 0.45)

		local bar = UiKit.Frame(btn, "Accent", UDim2.new(0, 4, 1, -12), UDim2.fromOffset(6, 6), def.Color, 0)
		UiKit.Corner(bar, 2)
		UiKit.Label(btn, "Title", string.upper(def.Name), UDim2.new(1, -68, 0, 18), UDim2.fromOffset(16, 6), 12, Theme.TextBright, Enum.Font.GothamBlack)
		UiKit.Label(btn, "Desc", def.Desc, UDim2.new(1, -68, 0, 14), UDim2.fromOffset(16, 25), 9, Theme.TextMuted, Enum.Font.GothamMedium)

		local slotTag = UiKit.Label(btn, "Slot", string.upper(def.Slot), UDim2.fromOffset(48, 20), UDim2.new(1, -54, 0.5, -10), 9, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		slotTag.BackgroundColor3, slotTag.BackgroundTransparency = Theme.BgSlot, 0.18
		UiKit.Corner(slotTag, 5)

		btn.Activated:Connect(function()
			callbacks.OnInstallProsthetic(pid)
		end)
		prosRows[pid] = { Button = btn, Stroke = stroke, SlotTag = slotTag, Def = def }
	end

	local function refresh(scan: Types.BodyScanResult?)
		if not scan then return end
		idLabel.Text = "SPECIMEN: " .. tostring(scan.DummyId)
		archBadge.Text = string.upper(tostring(scan.Archetype))
		moodLabel.Text = "Status: " .. tostring(scan.Mood)
		if scan.MutationName and scan.MutationName ~= "" then
			mutBadge.Text = "MUT: " .. string.upper(scan.MutationName)
			mutBadge.TextColor3 = Theme.NeonPurple
		else
			mutBadge.Text = "UNMUTATED"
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
			row.Bar.SetRatio(math.clamp(hp / BASE_HP, 0, 1), col)
			row.ValueLabel.Text = if fractured then (tostring(pct) .. "% FX") else (tostring(pct) .. "%")
			row.ValueLabel.TextColor3 = col
		end

		local equipped = scan.Prosthetics or {}
		for _, pid in AlchemyCatalog.ProstheticOrder do
			local row = prosRows[pid]
			local active = equipped[row.Def.Slot] == pid or equipped[pid] ~= nil
			row.Stroke.Color = if active then row.Def.Color else Theme.StrokeMuted
			row.Stroke.Thickness = if active then 1.8 else 1.1
			row.Stroke.Transparency = if active then 0.1 else 0.45
			row.Button.BackgroundColor3 = if active then Theme.BgCard:Lerp(row.Def.Color, 0.22) else Theme.BgCardDim
			row.SlotTag.Text = if active then "ACTIVE" else string.upper(row.Def.Slot)
			row.SlotTag.TextColor3 = if active then row.Def.Color else Theme.TextMuted
		end
	end

	return { Refresh = refresh }
end

return table.freeze(BodyScanPanel)
