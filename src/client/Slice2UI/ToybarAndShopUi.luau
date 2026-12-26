--!strict
-- Studio-grade Weapons & Arsenal controller: ModalManager integration, category tabs, 4-slot quick bar & firing API.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local ToyShopPanel = require(script.Parent:WaitForChild("ToyShopPanel"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
local ModalManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ModalManager"))
local GunAim = require(script.Parent.Parent.Physics.GunAim)
local AutoAimController = require(script.Parent.Parent:WaitForChild("Physics"):WaitForChild("AutoAimController") :: ModuleScript)

export type ToybarDeps = { BindKeys: boolean? }
local ToybarAndShopUi = {}

local MODAL_ID = "Arsenal"
local CATALOG = GameConfig.Toys.Catalog :: { [string]: ToyShopPanel.ToySpec }
local QUICK_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4,
}
local initialized, shopOpen = false, false
local screenGui: ScreenGui?, modalGui: ScreenGui?, uiRefs: ToyShopPanel.ToyboxUiRefs?, tickThread: thread? = nil, nil, nil, nil
local connections: { RBXScriptConnection } = {}
local cash, trialRemainingSec, lastCarSpawnAt = 0, 0, 0
local nextUse: {[string]: number} = {}
local unlockedSet: { [string]: boolean } = {}
local quickSlots: { string } = { "TetherRope", "BaseballBat", "Pistol9mm", "Balloon" }
local activeSlotIndex, activeCategory = 1, "All"
local equippedToy: string? = "TetherRope"
local trialToy: string? = nil
local attempts: {[string]:number} = {}
local shortId: string? = nil
local promptCount, wanted = 0, 0
local getCash: TextButton? = nil

local function clearOffer()
	shortId = nil
	if getCash then getCash.Visible = false end
end

local function onWanted(stars: number)
	wanted = stars
	if wanted > 0 and getCash then getCash.Visible = false end
end

local function on(sig: RBXScriptSignal, fn: (...any) -> ()) table.insert(connections, sig:Connect(fn)) end
local function formatCash(amount: number): string
	local r = math.floor(amount)
	return if r >= 1000 then string.format("$%d,%03d", math.floor(r / 1000), r % 1000) else string.format("$%d", r)
end
local function resetStarterUnlocks()
	table.clear(unlockedSet)
	for _, id in GameConfig.Toys.Order do if CATALOG[id] and CATALOG[id].Cost <= 0 then unlockedSet[id] = true end end
end
local function isUsableToy(toyId: string): boolean
	return unlockedSet[toyId] == true or (trialToy == toyId and trialRemainingSec > 0)
end
local function syncAutoAimContext(toyOverride: string?)
	local toyId = if toyOverride ~= nil then toyOverride else equippedToy
	local spec = if toyId then CATALOG[toyId] else nil
	AutoAimController.SetToolContext(toyId, if spec then spec.Range else 55)
end
local function putInQuickSlot(toyId: string)
	for i, id in quickSlots do if id == toyId then activeSlotIndex = i; return end end
	quickSlots[activeSlotIndex] = toyId
end
local function setCardState(c: ToyShopPanel.ToyCardRefs, bg: Color3, txt: string, fg: Color3, sCol: Color3, sTr: number, ratio: number?)
	c.ActionBtn.BackgroundColor3, c.ActionLabel.Text, c.ActionLabel.TextColor3 = bg, txt, fg
	c.Stroke.Color, c.Stroke.Transparency = sCol, sTr
	c.ProgressFill.Visible = ratio ~= nil
	if ratio ~= nil then c.ProgressFill.Size = UDim2.fromScale(ratio, 1) end
end

local function refreshUi()
	local refs = uiRefs
	if not refs then return end
	local C = UiTheme.Colors
	refs.Modal.Visible = shopOpen
	refs.ToysToggleBtn.BackgroundColor3 = if shopOpen then C.AccentGold else C.AccentBlue
	refs.ToysToggleBtn.TextColor3 = if shopOpen then C.PanelBg else C.TextMain

	if shopOpen then
		refs.CashLabel.Text = formatCash(cash)
		local unlockedCount = 0
		for _, id in GameConfig.Toys.Order do
			if unlockedSet[id] then unlockedCount += 1 end
			local card, spec = refs.Cards[id], CATALOG[id]
			if card and spec then
				card.Root.Visible = (activeCategory == "All" or card.Category == activeCategory)
				if equippedToy == id then setCardState(card, C.CashGreen, "EQUIPPED", C.PanelBg, C.CashGreen, 0.05)
				elseif (not unlockedSet[id]) and trialToy == id and trialRemainingSec > 0 then
					setCardState(card, C.AccentPurple, string.format("TRIAL %ds", math.ceil(trialRemainingSec)), C.TextMain, C.AccentPurple, 0.1)
				elseif unlockedSet[id] then setCardState(card, C.SlowMoCyan, "EQUIP", C.PanelBg, C.PanelStroke, 0.3)
				elseif cash >= spec.Cost then setCardState(card, C.AccentGold, string.format("BUY $%d", spec.Cost), C.PanelBg, C.AccentGold, 0.15)
				else setCardState(card, C.PillBg, if shortId == id then "Need " .. formatCash(spec.Cost - cash) else formatCash(spec.Cost), C.TextMuted, C.PanelStroke, 0.5, math.clamp(cash / math.max(spec.Cost, 1), 0, 1)) end
			end
		end
		refs.UnlockedLabel.Text = string.format("Arsenal · %d/%d", unlockedCount, #GameConfig.Toys.Order)
		for cat, tabBtn in refs.Tabs do
			local sel = cat == activeCategory
			tabBtn.BackgroundColor3, tabBtn.TextColor3 = if sel then C.SlowMoCyan else C.PanelLight, if sel then C.SteelDark else C.TextMuted
		end
	end
	for i, sRef in refs.QuickSlots do
		local slotId = quickSlots[i]
		local spec, isEq = if slotId then CATALOG[slotId] else nil, slotId ~= nil and slotId == equippedToy
		sRef.NameLabel.Text = if spec then spec.Name else "---"
		sRef.Accent.BackgroundColor3 = if spec then spec.Color else C.PanelStroke
		sRef.Accent.BackgroundTransparency = if isEq then 0 else 0.55
		local steelSlice = sRef.Button:FindFirstChild("SlotSteel9Slice")
		if steelSlice and steelSlice:IsA("ImageLabel") then
			sRef.Button.BackgroundTransparency = 1
			steelSlice.ImageTransparency = if isEq then 0.05 else 0.18
		else
			sRef.Button.BackgroundColor3 = if isEq then C.PanelBg else C.SteelDark
			sRef.Button.BackgroundTransparency = if isEq then 0.44 else 0.64
		end
		sRef.Stroke.Color = if isEq then C.SlowMoCyan else C.SteelBright
		sRef.Stroke.Transparency = if isEq then 0.10 else 0.54
		local iconId = if slotId then CustomAssetIds.GetIcon("Weapons", slotId) else nil
		if iconId then
			sRef.IconImage.Image, sRef.IconImage.Visible = iconId, true
			sRef.NameLabel.Visible = false
		else
			sRef.IconImage.Visible = false
			sRef.NameLabel.Visible = true
		end
	end

	local spec = if equippedToy then CATALOG[equippedToy] else nil
	if spec then
		refs.ActiveToyName.Text, refs.ActiveToyKind.Text = spec.Name, string.upper(spec.Category)
		refs.ActiveToyKind.BackgroundColor3 = ToyShopPanel.CategoryColors[spec.Category] or C.SlowMoCyan
		refs.UseToyBtn.Text = if equippedToy == "TetherRope" then "HOLD [R]" else "FIRE"
		refs.UseToyBtn.BackgroundColor3, refs.UseToyBtn.TextColor3 = if equippedToy == "TetherRope" then C.AccentGold else C.CashGreen, C.PanelBg
	else
		refs.ActiveToyName.Text, refs.ActiveToyKind.Text = "Unarmed (Fists)", "MELEE"
		refs.ActiveToyKind.BackgroundColor3, refs.UseToyBtn.BackgroundColor3 = C.PanelLight, C.PanelLight
		refs.UseToyBtn.Text, refs.UseToyBtn.TextColor3 = "PUNCH", C.TextMain
	end
	refs.TrialBadge.Visible = trialToy ~= nil and equippedToy == trialToy and trialRemainingSec > 0
	if refs.TrialBadge.Visible then refs.TrialBadge.Text = string.format("TRIAL %ds", math.ceil(trialRemainingSec)) end
end

local function equipToyLocalAndServer(toyId: string)
	if not isUsableToy(toyId) then return end
	putInQuickSlot(toyId); equippedToy = toyId; syncAutoAimContext(toyId); refreshUi()
	Remotes.get(Remotes.Names.RequestEquipToy):FireServer(toyId)
end

local function computeAimRaycast(range: number): (Vector3, Vector3, Vector3, BasePart?)
	local cam, player = Workspace.CurrentCamera, Players.LocalPlayer
	local char = if player then player.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local camPos = if cam then cam.CFrame.Position else Vector3.new(0, 6, 0)
	local camDir = if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
	if char then params.FilterDescendantsInstances = { char } end
	local hit = Workspace:Raycast(camPos, camDir * math.max(range, 80), params)
	local hitPos = if hit then hit.Position else camPos + camDir * range
	local hitPart = if hit and hit.Instance:IsA("BasePart") then hit.Instance else nil
	local origin = if hrp and hrp:IsA("BasePart") then hrp.Position + Vector3.new(0, 1.5, 0) else camPos
	local delta = hitPos - origin
	return origin, (if delta.Magnitude > 0.5 then delta.Unit else camDir), hitPos, hitPart
end

function ToybarAndShopUi.UseEquippedToy()
	if not equippedToy then return end
	local spec, now = CATALOG[equippedToy], os.clock()
	if not spec or now < (nextUse[equippedToy] or 0) then return end
	if GunAim.active() then
		local target, start = GunAim.sample()
		if not target or not start then return end
		nextUse[equippedToy] = now + spec.Cooldown
		Remotes.get(Remotes.Names.RequestUseToy):FireServer(equippedToy, start, (target-start).Unit)
		return
	end
	if spec.Category == "Melee" then
		require(script.Parent.Parent.Physics.PlayerMeleeAnim).PlayPunch()
	end
	nextUse[equippedToy] = now + spec.Cooldown
	if (spec.Category == "Gadgets" or spec.Category == "Throwables") and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local target, start = GunAim.sample(spec.Range)
		if target and start then Remotes.get(Remotes.Names.RequestUseToy):FireServer(equippedToy,start,(target-start).Unit) end
		return
	end
	local origin, lookDir, hitPos, hitPart = computeAimRaycast(spec.Range)
	local aimPos, aimPart = AutoAimController.GetAimTarget(spec.Range, nil)
	if aimPos and aimPart then
		hitPos, hitPart = aimPos, aimPart
		if (hitPos - origin).Magnitude > 0.2 then lookDir = (hitPos - origin).Unit end
	end
	Remotes.get(Remotes.Names.RequestUseToy):FireServer(equippedToy, origin, lookDir, hitPos, hitPart)
end

function ToybarAndShopUi.FireActiveWeapon(): boolean
	if not equippedToy or equippedToy == "Fists" or equippedToy == "TetherRope" then return false end
	ToybarAndShopUi.UseEquippedToy(); return true
end

function ToybarAndShopUi.CycleWeapon(delta: number)
	local step = if delta >= 0 then 1 else -1
	for offset = 1, #quickSlots do
		local idx = ((activeSlotIndex - 1 + step * offset) % #quickSlots) + 1
		if quickSlots[idx] and isUsableToy(quickSlots[idx]) then activeSlotIndex = idx; equipToyLocalAndServer(quickSlots[idx]); return end
	end
end

function ToybarAndShopUi.GetEquippedToy(): string? return equippedToy end
function ToybarAndShopUi.GetTrialToy(): (string?, number) return trialToy, trialRemainingSec end
function ToybarAndShopUi.IsToyUsable(toyId: string): boolean return isUsableToy(toyId) end
function ToybarAndShopUi.GetUnlockedToys(): { [string]: boolean }
	local copy: { [string]: boolean } = {}
	for id, yes in unlockedSet do
		if yes then copy[id] = true end
	end
	return copy
end
function ToybarAndShopUi.EquipToy(toyId: string?)
	if toyId == nil or toyId == "Fists" then
		equippedToy = nil
		syncAutoAimContext(nil)
		refreshUi()
		Remotes.get(Remotes.Names.RequestEquipToy):FireServer("")
		return
	end
	equipToyLocalAndServer(toyId)
end
function ToybarAndShopUi.IsShopOpen(): boolean return shopOpen end
function ToybarAndShopUi.OpenShop() if not shopOpen then shopOpen = true; refreshUi(); ModalManager.Open(MODAL_ID); Remotes.get(Remotes.Names.ArsenalOpened):FireServer() end end
function ToybarAndShopUi.CloseShop() if shopOpen then ModalManager.Close(MODAL_ID) end end
function ToybarAndShopUi.ToggleShop() if shopOpen then ToybarAndShopUi.CloseShop() else ToybarAndShopUi.OpenShop() end end

local previousCount: number? = nil
local previousCash: number? = nil
local function applySnapshot(snapshot: Types.HudSnapshot)
	onWanted(snapshot.WantedStars or 0)
	if cash ~= snapshot.Cash then clearOffer() end
	cash = snapshot.Cash or 0; resetStarterUnlocks()
	if snapshot.UnlockedToys then for _, id in snapshot.UnlockedToys do unlockedSet[id] = true end end
	if snapshot.EquippedToy ~= nil then
		equippedToy = snapshot.EquippedToy :: any
		if equippedToy then putInQuickSlot(equippedToy) end
	end
	if snapshot.TrialToy and snapshot.TrialToy ~= trialToy and (snapshot.TrialRemainingSec or 0)>0 then
		require(script.Parent.Parent.UI.TrialReveal)(snapshot.TrialToy,snapshot.TrialRemainingSec)
	end
	trialToy, trialRemainingSec = snapshot.TrialToy :: any, snapshot.TrialRemainingSec or 0
	syncAutoAimContext(); refreshUi()
	local refs = uiRefs
	local count = if snapshot.UnlockedToys then #snapshot.UnlockedToys else nil
	local nextItem = (snapshot :: any).NextUnlock
	local purchased = previousCount and count and count > previousCount
	local affordable = previousCash and nextItem and previousCash < nextItem.Cost and cash >= nextItem.Cost
	if refs and (purchased or affordable) then
		local tile = require(script.Parent.Parent.UI.DockTile)
		local card = equippedToy and refs.Cards[equippedToy]
		if shopOpen and card and purchased then
			tile.flashSheen(card.Root)
		elseif refs.ToysToggleBtn.Parent and (refs.ToysToggleBtn.Parent :: GuiObject).Visible then
			tile.flashSheen(refs.ToysToggleBtn)
			if purchased then tile.flashSheen(refs.QuickSlots[activeSlotIndex].Button) end
		end
	end
	previousCount, previousCash = count or previousCount, cash
end

local function onInputBegan(input: InputObject, gp: boolean)
	if gp or UserInputService:GetFocusedTextBox() ~= nil then return end
	if input.KeyCode == Enum.KeyCode.B then ToybarAndShopUi.ToggleShop(); return end
	if ModalManager.IsAnyOpen() then return end
	local slotIdx = QUICK_KEYS[input.KeyCode]
	if slotIdx and quickSlots[slotIdx] then activeSlotIndex = slotIdx; equipToyLocalAndServer(quickSlots[slotIdx]) end
end

function ToybarAndShopUi.Init(deps: ToybarDeps?)
	if initialized then return end
	initialized = true; resetStarterUnlocks(); AutoAimController.Init()
	local player = Players.LocalPlayer
	if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.IgnoreGuiInset = "RagdollToyboxUi", false, 14, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, player:WaitForChild("PlayerGui")
	screenGui = gui

	local mGui = Instance.new("ScreenGui")
	mGui.Name, mGui.ResetOnSpawn, mGui.DisplayOrder, mGui.IgnoreGuiInset = "RagdollArsenalModalGui", false, 15, false
	mGui.ScreenInsets, mGui.ZIndexBehavior, mGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, gui.Parent
	modalGui = mGui

	local refs = ToyShopPanel.build(gui, connections, mGui)
	uiRefs = refs
	local chip = UiTheme.makeButton(refs.Modal,"Get Cash",UiTheme.Colors.CashGreen,UDim2.fromOffset(125,44),16,10)
	chip.Name, chip.Visible, chip.Position = "GetCash", false, UDim2.new(1,-186,0,4)
	chip.TextColor3,chip.ZIndex = UiTheme.Colors.PanelBg, 24
	getCash = chip
	on(chip.Activated,function()
		if wanted == 0 and chip.Visible and shopOpen then
			require(script.Parent.Parent.Slice6UI.StoreAndDailyUi).GetCash()
		end
	end)
	on(Remotes.get(Remotes.Names.WantedSyncEvent).OnClientEvent,onWanted)
	ModalManager.Register(MODAL_ID, {
		Close = function() shopOpen = false; clearOffer(); refreshUi() end,
		IsOpen = function(): boolean return shopOpen end,
		FocusTarget = refs.FirstFocus,
	})
	on(Remotes.get(Remotes.Names.OnboardingStateSync).OnClientEvent, function(snapshot)
		local nextCar = snapshot.Active and snapshot.StepId == "CallCar"
		refs.SpawnCarBtn.Text = if nextCar then "▶ + CAR" else "+ CALL CAR"
		refs.SpawnCarBtn.BackgroundColor3 = if nextCar then UiTheme.Colors.AccentGold else UiTheme.Colors.PanelLight
		refs.SpawnCarBtn.TextColor3 = if nextCar then UiTheme.Colors.SteelDark else UiTheme.Colors.AccentOrange
	end)
	on(refs.ToysToggleBtn.Activated, ToybarAndShopUi.ToggleShop)
	on(refs.CloseBtn.Activated, ToybarAndShopUi.CloseShop)
	require(script.Parent.Parent.Physics.CameraDirector).bindFire(refs.UseToyBtn)
	on(refs.UseToyBtn.Activated, ToybarAndShopUi.UseEquippedToy)
	on(refs.SpawnCarBtn.Activated, function()
		if os.clock() - lastCarSpawnAt < 0.5 then return end
		lastCarSpawnAt = os.clock(); Remotes.get(Remotes.Names.RequestSpawnVehicle):FireServer("MuscleCar")
	end)
	on(refs.GarageBtn.Activated, function()
		local clientRoot = if script.Parent then script.Parent.Parent else nil
		local slice6 = if clientRoot then clientRoot:FindFirstChild("Slice6UI") else nil
		local mod = if slice6 then slice6:FindFirstChild("MissionAndPerksUi") else nil
		if mod and mod:IsA("ModuleScript") then
			local ok, mUi = pcall(require, mod)
			if ok and typeof(mUi) == "table" and typeof(mUi.OpenGarage) == "function" then
				mUi.OpenGarage()
			end
		end
	end)
	for cat, tabBtn in refs.Tabs do on(tabBtn.Activated, function() activeCategory = cat; clearOffer(); refreshUi() end) end
	for _, card in refs.Cards do
		on(card.ActionBtn.Activated, function()
			local id = card.ToyId
			if shortId ~= id then clearOffer() end
			if isUsableToy(id) then equipToyLocalAndServer(id)
			elseif cash >= CATALOG[id].Cost then Remotes.get(Remotes.Names.RequestBuyToy):FireServer(id)
			else
				shortId = id
				attempts[id] = (attempts[id] or 0) + 1
				refreshUi()
				if attempts[id] == 3 and wanted == 0 and promptCount < 3 then
					promptCount += 1
					chip.Visible = true
					local serial = promptCount
					task.delay(6, function() if serial == promptCount and chip.Parent then chip.Visible = false end end)
				end
			end
		end)
	end
	for _, sRef in refs.QuickSlots do
		on(sRef.Button.Activated, function()
			activeSlotIndex = sRef.Index
			local id = quickSlots[sRef.Index]
			if id then
				local spec = CATALOG[id]
				UiTheme.spawnRipple(sRef.Button, if spec then spec.Color else UiTheme.Colors.SlowMoCyan)
				equipToyLocalAndServer(id)
			end
		end)
	end
	if deps == nil or deps.BindKeys ~= false then on(UserInputService.InputBegan, onInputBegan) end
	on(Remotes.get(Remotes.Names.HudStateSync).OnClientEvent, applySnapshot)
	tickThread = task.spawn(function()
		while initialized do task.wait(0.5); if trialRemainingSec > 0 then trialRemainingSec = math.max(0, trialRemainingSec - 0.5); refreshUi() end end
	end)
	syncAutoAimContext(); refreshUi()
end

function ToybarAndShopUi.Destroy()
	previousCount, previousCash = nil, nil
	getCash, shortId = nil, nil
	ModalManager.Unregister(MODAL_ID)
	local refs = uiRefs
	initialized, shopOpen, uiRefs = false, false, nil
	if tickThread then task.cancel(tickThread); tickThread = nil end
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if refs then
		if refs.ToysToggleBtn.Parent then refs.ToysToggleBtn:Destroy() end
		if refs.SpawnCarBtn.Parent then refs.SpawnCarBtn:Destroy() end
	end
	if modalGui then modalGui:Destroy(); modalGui = nil end
	if screenGui then screenGui:Destroy(); screenGui = nil end
end

return ToybarAndShopUi
