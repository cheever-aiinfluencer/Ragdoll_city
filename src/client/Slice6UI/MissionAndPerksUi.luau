--!strict
-- Phase 2 Client UI: GTA Mission Tracker, Blue Kevlar Body Armor Shield Bar,
-- Unlocked Perks Action Strip ([N] Garage, [O] Safehouse, [K] Clear Stars), & Personal Garage Modal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds") :: ModuleScript)
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local UIFolder = (script.Parent :: Instance).Parent:WaitForChild("UI")
local ModalManager = require(UIFolder:WaitForChild("ModalManager") :: ModuleScript)
local UiTheme = require(UIFolder:WaitForChild("UiTheme") :: ModuleScript)

local C = UiTheme.Colors
local ARMOR_BLUE = Color3.fromRGB(58, 178, 255)
local ARMOR_BG = Color3.fromRGB(22, 34, 48)
local LOCKED_BG = Color3.fromRGB(32, 36, 44)
local MODAL_ID = "PersonalGarage"

type VehicleRowRefs = {
	VehicleId: string,
	ActionBtn: TextButton,
	HintLabel: TextLabel,
	Stroke: UIStroke,
}

local MissionAndPerksUi = {}

local initialized = false
local connections: { RBXScriptConnection } = {}
local charArmorConns: { RBXScriptConnection } = {}
local latestSnap: Types.MissionSnapshot? = nil
local localCooldowns = { ClearStars = 0, Garage = 0, Safehouse = 0 }

local armorPanel: Frame? = nil
local armorFill: Frame? = nil
local armorLabel: TextLabel? = nil
local missionHeader: TextLabel? = nil
local missionObj: TextLabel? = nil
local missionReward: TextLabel? = nil
local missionProgFill: Frame? = nil
local missionProgText: TextLabel? = nil
local garageBtn: TextButton? = nil
local safehouseBtn: TextButton? = nil
local clearStarsBtn: TextButton? = nil
local garageModal: Frame? = nil
local vehicleRows: { VehicleRowRefs } = {}

local function fireAction(action: string, arg: string?)
	Remotes.get(Remotes.Names.RequestMissionAction):FireServer(action, arg)
end

local function updateArmorBar(char: Model?)
	if not armorPanel or not armorFill or not armorLabel then return end
	if not char then
		armorPanel.Visible = false
		return
	end
	local maxA = char:GetAttribute("MaxBodyArmor")
	local curA = char:GetAttribute("BodyArmor")
	local maxNum = if typeof(maxA) == "number" then maxA else 0
	local curNum = if typeof(curA) == "number" then curA else 0
	if maxNum <= 0 then
		armorPanel.Visible = false
		return
	end
	armorPanel.Visible = true
	local pct = math.clamp(curNum / maxNum, 0, 1)
	armorFill.Size = UDim2.fromScale(pct, 1)
	armorLabel.Text = string.format("KEVLAR ARMOR  %d / %d", math.ceil(curNum), math.ceil(maxNum))
end

local function bindCharacterArmor(char: Model)
	for _, c in charArmorConns do c:Disconnect() end
	table.clear(charArmorConns)
	updateArmorBar(char)
	table.insert(charArmorConns, char:GetAttributeChangedSignal("BodyArmor"):Connect(function()
		updateArmorBar(char)
	end))
	table.insert(charArmorConns, char:GetAttributeChangedSignal("MaxBodyArmor"):Connect(function()
		updateArmorBar(char)
	end))
end

local function stylePerkPill(btn: TextButton?, baseLabel: string, unlocked: boolean, cdSec: number, activeColor: Color3)
	if not btn then return end
	if not unlocked then
		btn.Text = "🔒 " .. baseLabel
		btn.BackgroundColor3 = LOCKED_BG
		btn.TextColor3 = C.TextMuted
	elseif cdSec > 0 then
		btn.Text = string.format("%s %ds", baseLabel, cdSec)
		btn.BackgroundColor3 = C.PanelLight
		btn.TextColor3 = C.AccentGold
	else
		btn.Text = baseLabel
		btn.BackgroundColor3 = activeColor
		btn.TextColor3 = Color3.fromRGB(16, 20, 26)
	end
end

local function refreshPerkButtons()
	local snap = latestSnap
	local perks = if snap then snap.UnlockedPerks else {}
	stylePerkPill(garageBtn, "[N] GARAGE", perks.GarageSpawner == true, localCooldowns.Garage, C.AccentGold)
	stylePerkPill(safehouseBtn, "[O] HOME", perks.SafehouseKey == true, localCooldowns.Safehouse, C.CashGreen)
	stylePerkPill(clearStarsBtn, "[K] CLEAR ★", perks.ClearStars == true, localCooldowns.ClearStars, C.SlowMoCyan)
end

local function refreshGarageModal()
	local snap = latestSnap
	local owned = if snap then snap.OwnedVehicles else {}
	local hasGarage = snap ~= nil and snap.UnlockedPerks.GarageSpawner == true
	for _, row in vehicleRows do
		local isOwned = hasGarage and owned[row.VehicleId] == true
		local entry = GameConfig.GarageVehicles.Catalog[row.VehicleId]
		if isOwned then
			row.ActionBtn.Text = if localCooldowns.Garage > 0 then string.format("%ds", localCooldowns.Garage) else "SPAWN"
			row.ActionBtn.BackgroundColor3 = if localCooldowns.Garage > 0 then C.PanelLight else C.CashGreen
			row.ActionBtn.TextColor3 = if localCooldowns.Garage > 0 then C.AccentGold else Color3.fromRGB(14, 22, 18)
			row.HintLabel.Text = string.format("Owned · Top Speed %s", if entry then entry.Speed else "45")
			row.HintLabel.TextColor3 = C.CashGreen
			row.Stroke.Color = C.CashGreen
		else
			row.ActionBtn.Text = "LOCKED"
			row.ActionBtn.BackgroundColor3 = LOCKED_BG
			row.ActionBtn.TextColor3 = C.TextMuted
			row.HintLabel.Text = if entry then entry.UnlockHint else "Complete missions to unlock"
			row.HintLabel.TextColor3 = C.TextMuted
			row.Stroke.Color = C.PanelLight
		end
	end
end

local function setGarageOpen(open: boolean)
	if not garageModal then return end
	if open then
		refreshGarageModal()
		garageModal.Visible = true
		ModalManager.Open(MODAL_ID)
	else
		garageModal.Visible = false
		if ModalManager.GetActiveId() == MODAL_ID then
			ModalManager.Close(MODAL_ID)
		end
	end
end

local function applySnapshot(snap: Types.MissionSnapshot)
	latestSnap = snap
	localCooldowns.ClearStars = math.max(0, math.floor(snap.ClearStarsCooldown or 0))
	localCooldowns.Garage = math.max(0, math.floor(snap.GarageCooldown or 0))
	localCooldowns.Safehouse = math.max(0, math.floor(snap.SafehouseCooldown or 0))

	if missionHeader then
		if snap.AllCompleted then
			missionHeader.Text = string.format("★ %s (%d/%d)", string.upper(snap.Title), snap.TotalMissions, snap.TotalMissions)
		else
			missionHeader.Text = string.format("MISSION %d/%d · %s", snap.MissionIndex, snap.TotalMissions, string.upper(snap.Title))
		end
	end
	if missionObj then
		missionObj.Text = snap.Objective
	end
	if missionReward then
		missionReward.Text = snap.RewardText
	end
	if missionProgFill and missionProgText then
		local goal = math.max(1, snap.Goal)
		local pct = math.clamp(snap.Progress / goal, 0, 1)
		missionProgFill.Size = UDim2.fromScale(pct, 1)
		missionProgText.Text = if snap.AllCompleted then "DONE" else string.format("%d/%d", snap.Progress, goal)
	end

	refreshPerkButtons()
	if garageModal and garageModal.Visible then
		refreshGarageModal()
	end
end

local function buildGarageModal(gui: ScreenGui)
	local modal = UiTheme.makePanel(gui, UDim2.fromOffset(440, 368), UDim2.new(0.5, 0, 0.5, -28), C.PanelBg, 0.06, 14)
	modal.Name = "PersonalGarageModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Visible = false
	UiTheme.addStroke(modal, C.AccentGold, 2, 0.15)
	UiTheme.addPadding(modal, 14, 12)
	UiTheme.attachResponsiveScale(modal, connections)
	garageModal = modal

	local title = UiTheme.makeLabel(modal, "PERSONAL GARAGE  ·  SPAWN RIDE [N]", 15, true, C.AccentGold)
	title.Size = UDim2.new(1, -36, 0, 22)

	local closeBtn = UiTheme.makeButton(modal, "X", C.PanelLight, UDim2.fromOffset(28, 24), 13, 6)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.fromScale(1, 0)
	closeBtn.TextColor3 = C.TextMain
	table.insert(connections, closeBtn.Activated:Connect(function()
		setGarageOpen(false)
	end))

	local sub = UiTheme.makeLabel(modal, "Complete GTA City Missions to unlock fast rides & drop them anywhere.", 11, false, C.TextMuted)
	sub.Position = UDim2.fromOffset(0, 24)
	sub.Size = UDim2.new(1, 0, 0, 16)

	local listHolder = UiTheme.makePanel(modal, UDim2.new(1, 0, 1, -48), UDim2.fromOffset(0, 48), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listHolder

	local firstBtn: TextButton? = nil
	for idx, vid in GameConfig.GarageVehicles.Order do
		local entry = GameConfig.GarageVehicles.Catalog[vid]
		if entry then
			local row = UiTheme.makePanel(listHolder, UDim2.new(1, 0, 0, 52), nil, C.PanelLight, 0.18, 10)
			row.LayoutOrder = idx
			local st = UiTheme.addStroke(row, C.PanelLight, 1.4, 0.35)
			UiTheme.addPadding(row, 10, 6)

			local vehIconId = CustomAssetIds.GetIcon("Vehicles", vid)
			local textOffsetX = 0
			local textRightMargin = -96
			if vehIconId then
				local iconBox = UiTheme.makePanel(row, UDim2.fromOffset(40, 40), UDim2.fromScale(0, 0.5), C.PillBg, 0.06, 8)
				iconBox.Name = "VehicleIconBox"
				iconBox.AnchorPoint = Vector2.new(0, 0.5)
				UiTheme.addStroke(iconBox, C.PanelStroke, 1.2, 0.35)
				local vImg = UiTheme.makeIcon(iconBox, vehIconId, UDim2.fromOffset(36, 36), UDim2.fromOffset(2, 2))
				vImg.Name = "VehicleIcon"
				textOffsetX = 48
				textRightMargin = -140
			end

			local nameLbl = UiTheme.makeLabel(row, string.format("%s  [%s]", entry.Name, entry.Tag), 13, true, C.TextMain)
			nameLbl.Position = UDim2.fromOffset(textOffsetX, 0)
			nameLbl.Size = UDim2.new(1, textRightMargin, 0, 20)
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local hintLbl = UiTheme.makeLabel(row, entry.UnlockHint, 11, false, C.TextMuted)
			hintLbl.Position = UDim2.fromOffset(textOffsetX, 21)
			hintLbl.Size = UDim2.new(1, textRightMargin, 0, 18)
			hintLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local btn = UiTheme.makeButton(row, "LOCKED", LOCKED_BG, UDim2.fromOffset(82, 32), 12, 8)
			btn.AnchorPoint = Vector2.new(1, 0.5)
			btn.Position = UDim2.fromScale(1, 0.5)
			btn.TextColor3 = C.TextMuted
			if not firstBtn then firstBtn = btn end
			table.insert(connections, btn.Activated:Connect(function()
				fireAction("SpawnVehicle", vid)
				setGarageOpen(false)
			end))

			table.insert(vehicleRows, {
				VehicleId = vid,
				ActionBtn = btn,
				HintLabel = hintLbl,
				Stroke = st,
			})
		end
	end

	ModalManager.Register(MODAL_ID, {
		Close = function()
			if garageModal then garageModal.Visible = false end
		end,
		IsOpen = function(): boolean
			return garageModal ~= nil and garageModal.Visible
		end,
		FocusTarget = firstBtn,
	})
end

function MissionAndPerksUi.Init()
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Phase2MissionsAndPerksGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 16
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Bottom-Right stack: 100% clear of Left action buttons, Top-Right Stunt Clipboard, and Bottom-Center Dock
	local stack = UiTheme.makePanel(gui, UDim2.fromOffset(252, 0), UDim2.new(1, -12, 1, -12), nil, 1)
	stack.Name = "MissionAndArmorStack"
	stack.AnchorPoint = Vector2.new(1, 1)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	UiTheme.attachResponsiveScale(stack, connections)

	local stackLayout = Instance.new("UIListLayout")
	stackLayout.Padding = UDim.new(0, 6)
	stackLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stackLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	stackLayout.Parent = stack

	-- 1. Blue Kevlar Body Armor Shield Bar
	local aPanel = UiTheme.makePanel(stack, UDim2.fromOffset(252, 24), nil, ARMOR_BG, 0.12, 8)
	aPanel.Name = "KevlarArmorBar"
	aPanel.LayoutOrder = 1
	aPanel.Visible = false
	aPanel.ClipsDescendants = true
	UiTheme.addStroke(aPanel, ARMOR_BLUE, 1.5, 0.2)
	armorPanel = aPanel

	local aFill = UiTheme.makePanel(aPanel, UDim2.fromScale(1, 1), nil, ARMOR_BLUE, 0.22, 6)
	aFill.Name = "Fill"
	armorFill = aFill

	local aLbl = UiTheme.makeLabel(aPanel, "KEVLAR ARMOR  100 / 100", 11, true, Color3.fromRGB(240, 248, 255))
	aLbl.Size = UDim2.fromScale(1, 1)
	aLbl.TextXAlignment = Enum.TextXAlignment.Center
	aLbl.ZIndex = 2
	armorLabel = aLbl
	local armorIconId = CustomAssetIds.GetIcon("HudIcons", "Armor")
	if armorIconId then
		local aIcon = UiTheme.makeIcon(aPanel, armorIconId, UDim2.fromOffset(18, 18), UDim2.new(0, 6, 0.5, 0), 2)
		aIcon.Name = "ArmorIcon"
		aIcon.AnchorPoint = Vector2.new(0, 0.5)
	end

	-- 2. GTA Mission Card
	local mCard = UiTheme.makePanel(stack, UDim2.fromOffset(252, 78), nil, C.PanelBg, 0.1, 10)
	mCard.Name = "GtaMissionCard"
	mCard.LayoutOrder = 2
	UiTheme.addStroke(mCard, C.AccentGold, 1.5, 0.28)
	UiTheme.addPadding(mCard, 10, 7)

	local accent = UiTheme.makePanel(mCard, UDim2.new(0, 3, 1, 0), nil, C.AccentGold, 0, 2)
	accent.Name = "GoldStripe"

	local missionIconId = CustomAssetIds.GetIcon("HudIcons", "Mission")
	local hdrOffsetX = 8
	if missionIconId then
		local mIcon = UiTheme.makeIcon(mCard, missionIconId, UDim2.fromOffset(16, 16), UDim2.fromOffset(8, 0))
		mIcon.Name = "MissionIcon"
		hdrOffsetX = 28
	end
	local hdr = UiTheme.makeLabel(mCard, "MISSION 1/6 · BOOST A RIDE", 11, true, C.AccentGold)
	hdr.Position = UDim2.fromOffset(hdrOffsetX, 0)
	hdr.Size = UDim2.new(1, -(42 + hdrOffsetX), 0, 16)
	hdr.TextTruncate = Enum.TextTruncate.AtEnd
	missionHeader = hdr

	local pText = UiTheme.makeLabel(mCard, "0/1", 10, true, C.SlowMoCyan)
	pText.AnchorPoint = Vector2.new(1, 0)
	pText.Position = UDim2.fromScale(1, 0)
	pText.Size = UDim2.fromOffset(40, 16)
	pText.TextXAlignment = Enum.TextXAlignment.Right
	missionProgText = pText

	local obj = UiTheme.makeLabel(mCard, "Steal & drive any car in the city", 11, false, C.TextMain)
	obj.Position = UDim2.fromOffset(8, 17)
	obj.Size = UDim2.new(1, -8, 0, 16)
	obj.TextTruncate = Enum.TextTruncate.AtEnd
	missionObj = obj

	local barBg = UiTheme.makePanel(mCard, UDim2.new(1, -8, 0, 6), UDim2.fromOffset(8, 36), C.PanelLight, 0.1, 3)
	barBg.ClipsDescendants = true
	local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, C.AccentGold, 0, 3)
	missionProgFill = barFill

	local rew = UiTheme.makeLabel(mCard, "+$350 · Personal Garage & Muscle Car", 10, true, C.CashGreen)
	rew.Position = UDim2.fromOffset(8, 46)
	rew.Size = UDim2.new(1, -8, 0, 16)
	rew.TextTruncate = Enum.TextTruncate.AtEnd
	missionReward = rew

	-- 3. Unlocked Perks Quick-Action Strip ([N] GARAGE, [O] HOME, [K] CLEAR ★)
	local perkRow = UiTheme.makePanel(stack, UDim2.fromOffset(252, 28), nil, nil, 1)
	perkRow.Name = "PerksActionStrip"
	perkRow.LayoutOrder = 3
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.Padding = UDim.new(0, 5)
	rowLayout.Parent = perkRow

	local gBtn = UiTheme.makeButton(perkRow, "🔒 [N] GARAGE", LOCKED_BG, UDim2.fromOffset(86, 26), 10, 7)
	gBtn.TextColor3 = C.TextMuted
	UiTheme.attachButtonIcon(gBtn, CustomAssetIds.GetIcon("HudIcons", "GarageKey"), 14)
	garageBtn = gBtn
	table.insert(connections, gBtn.Activated:Connect(function()
		setGarageOpen(not (garageModal ~= nil and garageModal.Visible))
	end))

	local hBtn = UiTheme.makeButton(perkRow, "🔒 [O] HOME", LOCKED_BG, UDim2.fromOffset(76, 26), 10, 7)
	hBtn.TextColor3 = C.TextMuted
	UiTheme.attachButtonIcon(hBtn, CustomAssetIds.GetIcon("HudIcons", "Safehouse"), 14)
	safehouseBtn = hBtn
	table.insert(connections, hBtn.Activated:Connect(function()
		fireAction("TeleportSafehouse")
	end))

	local kBtn = UiTheme.makeButton(perkRow, "🔒 [K] CLEAR ★", LOCKED_BG, UDim2.fromOffset(80, 26), 10, 7)
	kBtn.TextColor3 = C.TextMuted
	UiTheme.attachButtonIcon(kBtn, CustomAssetIds.GetIcon("HudIcons", "BurnerPhone"), 14)
	clearStarsBtn = kBtn
	table.insert(connections, kBtn.Activated:Connect(function()
		fireAction("ClearStars")
	end))

	buildGarageModal(gui)

	-- Bind character Armor attributes
	table.insert(connections, player.CharacterAdded:Connect(bindCharacterArmor))
	if player.Character then
		bindCharacterArmor(player.Character)
	end

	-- Bind server sync & request initial state
	table.insert(connections, Remotes.get(Remotes.Names.MissionStateSync).OnClientEvent:Connect(function(snap: any)
		if typeof(snap) == "table" then
			applySnapshot(snap :: Types.MissionSnapshot)
		end
	end))

	-- Keybinds ([N] Garage, [O] Safehouse, [K] Clear Stars)
	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then return end
		if input.KeyCode == Enum.KeyCode.N then
			setGarageOpen(not (garageModal ~= nil and garageModal.Visible))
		elseif input.KeyCode == Enum.KeyCode.O then
			fireAction("TeleportSafehouse")
		elseif input.KeyCode == Enum.KeyCode.K then
			fireAction("ClearStars")
		end
	end))

	-- Local 1Hz cooldown countdown display
	task.spawn(function()
		while initialized do
			task.wait(1)
			local changed = false
			if localCooldowns.ClearStars > 0 then localCooldowns.ClearStars -= 1; changed = true end
			if localCooldowns.Garage > 0 then localCooldowns.Garage -= 1; changed = true end
			if localCooldowns.Safehouse > 0 then localCooldowns.Safehouse -= 1; changed = true end
			if changed then
				refreshPerkButtons()
				if garageModal and garageModal.Visible then
					refreshGarageModal()
				end
			end
		end
	end)

	fireAction("Sync")
end

return MissionAndPerksUi
