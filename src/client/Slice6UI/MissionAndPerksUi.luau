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
local missionCard: Frame? = nil
local missionHeader: TextLabel? = nil
local missionObj: TextLabel? = nil
local missionReward: TextLabel? = nil
local missionProgFill: Frame? = nil
local missionProgText: TextLabel? = nil
local garageModal: Frame? = nil
local vehicleRows: { VehicleRowRefs } = {}

local function fireAction(action: string, arg: string?)
	Remotes.get(Remotes.Names.RequestMissionAction):FireServer(action, arg)
end

function MissionAndPerksUi.TriggerAction(action: string, arg: string?)
	fireAction(action, arg)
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
			row.HintLabel.Text = "Owned  •  " .. entry.Tag
			row.HintLabel.TextColor3 = C.CashGreen
			row.Stroke.Color = C.CashGreen
		else
			row.ActionBtn.Text = "LOCKED"
			row.ActionBtn.BackgroundColor3 = LOCKED_BG
			row.ActionBtn.TextColor3 = C.TextMuted
			row.HintLabel.Text = if not hasGarage and owned[row.VehicleId] then "Complete Mission 1 to open the garage" else entry.UnlockHint
			row.HintLabel.TextColor3 = C.TextMuted
			row.Stroke.Color = C.PanelStroke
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
		ModalManager.Close(MODAL_ID)
	end
end

function MissionAndPerksUi.OpenGarage()
	setGarageOpen(true)
end

local function applySnapshot(snap: Types.MissionSnapshot)
	latestSnap = snap
	localCooldowns.ClearStars = math.max(0, math.floor(snap.ClearStarsCooldown or 0))
	localCooldowns.Garage = math.max(0, math.floor(snap.GarageCooldown or 0))
	localCooldowns.Safehouse = math.max(0, math.floor(snap.SafehouseCooldown or 0))

	if missionCard then
		missionCard.Visible = not snap.AllCompleted
	end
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

	if garageModal and garageModal.Visible then
		refreshGarageModal()
	end
end

local function buildGarageModal(gui: ScreenGui)
	garageModal, vehicleRows = require(script.Parent.GarageView)(gui, connections, function()
		setGarageOpen(false)
	end, function(vid: string)
		local snap = latestSnap
		if not snap or not snap.UnlockedPerks.GarageSpawner or not snap.OwnedVehicles[vid] or localCooldowns.Garage > 0 then return end
		fireAction("SpawnVehicle", vid)
		setGarageOpen(false)
	end)
	ModalManager.Register(MODAL_ID, {
		Close = function()
			if garageModal then garageModal.Visible = false end
		end,
		IsOpen = function(): boolean
			return garageModal ~= nil and garageModal.Visible
		end,
		FocusTarget = vehicleRows[1].ActionBtn,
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

	-- 1. Machined Steel-Glass Blue Kevlar Body Armor Shield Bar
	local aPanel = UiTheme.makePanel(stack, UDim2.fromOffset(252, 26), nil, ARMOR_BG, 0.14, 9)
	aPanel.Name = "KevlarArmorBar"
	aPanel.LayoutOrder = 1
	aPanel.Visible = false
	aPanel.ClipsDescendants = true
	UiTheme.applyGlass(aPanel, ARMOR_BLUE, { CornerRadius = 9, StrokeThickness = 1.4, Transparency = 0.16, SheenPeriod = 5.4 })
	armorPanel = aPanel

	local aFill = UiTheme.makePanel(aPanel, UDim2.fromScale(1, 1), nil, ARMOR_BLUE, 0.25, 7)
	aFill.Name, aFill.ZIndex = "Fill", 4
	armorFill = aFill

	local aLbl = UiTheme.makeLabel(aPanel, "KEVLAR ARMOR  100 / 100", 11, true, Color3.fromRGB(240, 248, 255))
	aLbl.Size = UDim2.fromScale(1, 1)
	aLbl.TextXAlignment = Enum.TextXAlignment.Center
	aLbl.ZIndex = 6
	armorLabel = aLbl
	local armorIconId = CustomAssetIds.GetIcon("HudIcons", "Armor")
	if armorIconId then
		local aIcon = UiTheme.makeIcon(aPanel, armorIconId, UDim2.fromOffset(18, 18), UDim2.new(0, 6, 0.5, 0), 6)
		aIcon.Name = "ArmorIcon"
		aIcon.AnchorPoint = Vector2.new(0, 0.5)
	end

	-- 2. Machined Steel-Glass GTA Mission Card (auto-hides once all 6 missions are complete)
	local mCard = UiTheme.makePanel(stack, UDim2.fromOffset(252, 82), nil, C.PanelBg, 0.14, 11)
	mCard.Name = "GtaMissionCard"
	mCard.LayoutOrder = 2
	missionCard = mCard
	UiTheme.applyGlass(mCard, C.AccentGold, { CornerRadius = 11, StrokeThickness = 1.4, Transparency = 0.16, SheenPeriod = 6.0 })
	UiTheme.addPadding(mCard, 10, 8)

	local accent = UiTheme.makePanel(mCard, UDim2.new(0, 3, 1, 0), nil, C.AccentGold, 0, 2)
	accent.Name, accent.ZIndex = "GoldStripe", 5

	local missionIconId = CustomAssetIds.GetIcon("HudIcons", "Mission")
	local hdrOffsetX = 8
	if missionIconId then
		local mIcon = UiTheme.makeIcon(mCard, missionIconId, UDim2.fromOffset(16, 16), UDim2.fromOffset(8, 0), 5)
		mIcon.Name = "MissionIcon"
		hdrOffsetX = 28
	end
	local hdr = UiTheme.makeLabel(mCard, "MISSION 1/6 · BOOST A RIDE", 11, true, C.AccentGold)
	hdr.Position, hdr.ZIndex = UDim2.fromOffset(hdrOffsetX, 0), 5
	hdr.Size = UDim2.new(1, -(42 + hdrOffsetX), 0, 16)
	hdr.TextTruncate = Enum.TextTruncate.AtEnd
	missionHeader = hdr

	local pText = UiTheme.makeLabel(mCard, "0/1", 10, true, C.SlowMoCyan)
	pText.AnchorPoint = Vector2.new(1, 0)
	pText.Position, pText.ZIndex = UDim2.fromScale(1, 0), 5
	pText.Size = UDim2.fromOffset(40, 16)
	pText.TextXAlignment = Enum.TextXAlignment.Right
	missionProgText = pText

	local obj = UiTheme.makeLabel(mCard, "Steal & drive any car in the city", 11, false, C.TextMain)
	obj.Position, obj.ZIndex = UDim2.fromOffset(8, 18), 5
	obj.Size = UDim2.new(1, -8, 0, 16)
	obj.TextTruncate = Enum.TextTruncate.AtEnd
	missionObj = obj

	local barBg = UiTheme.makePanel(mCard, UDim2.new(1, -8, 0, 7), UDim2.fromOffset(8, 38), C.SteelDark, 0.1, 3)
	barBg.ClipsDescendants, barBg.ZIndex = true, 5
	local barFill = UiTheme.makePanel(barBg, UDim2.fromScale(0, 1), nil, C.AccentGold, 0, 3)
	barFill.ZIndex = 6
	missionProgFill = barFill

	local rew = UiTheme.makeLabel(mCard, "+$350 · Personal Garage & Muscle Car", 10, true, C.CashGreen)
	rew.Position, rew.ZIndex = UDim2.fromOffset(8, 49), 5
	rew.Size = UDim2.new(1, -8, 0, 16)
	rew.TextTruncate = Enum.TextTruncate.AtEnd
	missionReward = rew

	-- Perks ([N] Garage, [O] Home, [K] Clear Stars) consolidated into ARSENAL, WORLD & SANDBOX; hotkeys remain active.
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
			if changed and garageModal and garageModal.Visible then
				refreshGarageModal()
			end
		end
	end)

	fireAction("Sync")
end

return MissionAndPerksUi
