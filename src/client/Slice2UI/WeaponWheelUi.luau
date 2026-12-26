--!strict
-- GTA-Style 6-Slice Radial Weapon Wheel controller (PC Hold Tab, Console Hold L1 / tap L1 cycles -1, Mobile Hold & drag WHEEL).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local ModalManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ModalManager"))
local Fx = require(script.Parent:WaitForChild("WeaponWheelFx"))
local Logic = require(script.Parent:WaitForChild("WeaponWheelLogic"))
local WheelView = require(script.Parent:WaitForChild("WeaponWheelView"))

export type ToyClientApi = {
	GetEquippedToy: () -> string?, GetTrialToy: (() -> string?)?, GetUnlockedToys: (() -> { [string]: boolean })?,
	EquipToy: ((string?) -> ())?, CycleWeapon: ((number) -> ())?,
}

local ACTION_TAB, ACTION_PAD, PAD_HOLD_SEC = "RagdollWeaponWheelTab", "RagdollWeaponWheelPad", 0.16
local WeaponWheelUi = {}

local initialized, isOpen = false, false
local inputMode: ("Mouse" | "Gamepad" | "Touch") = "Mouse"
local toyClient: ToyClientApi?, view: WheelView.WheelViewRefs? = nil, nil
local connections: { RBXScriptConnection }, unsubModal: (() -> ())?, renderConn: RBXScriptConnection? = {}, nil, nil
local activeSlice: number?, ownedBySlice: { [number]: { string } }, selectedByCategory: { [string]: string } = nil, {}, {}
local stickVec, padVec, touchOrigin, touchCurrent = Vector2.zero, Vector2.zero, Vector2.zero, Vector2.zero
local padHoldToken, padHolding, padOpenedWheel = 0, false, false

local function on(sig: RBXScriptSignal, fn: (...any) -> ()) table.insert(connections, sig:Connect(fn)) end
local function stopRender() if renderConn then renderConn:Disconnect(); renderConn = nil end end
local function isBlocked(): boolean
	local lp = Players.LocalPlayer
	local hum = if lp and lp.Character then lp.Character:FindFirstChildOfClass("Humanoid") else nil
	return not hum or hum.Health <= 0 or ModalManager.IsAnyOpen() or UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen
end
local function getSpec(toyId: string?): Logic.ToySpecLike
	if not toyId or toyId == "" or toyId == Logic.FISTS_ID then return Logic.FISTS_SPEC end
	return (GameConfig.Toys.Catalog[toyId] or Logic.FISTS_SPEC) :: Logic.ToySpecLike
end

local function refreshCenter()
	if not view then return end
	if not activeSlice then
		local sp = getSpec(if toyClient then toyClient.GetEquippedToy() else nil)
		view.UpdateCenter(nil, sp.Name, sp.Damage or 18, sp.Range or 12, 1, 1, false); return
	end
	local def, items = Logic.SLICES[activeSlice], ownedBySlice[activeSlice] or {}
	if #items == 0 then view.UpdateCenter(activeSlice, def.Label .. " LOCKED", 0, 0, 0, 0, true); return end
	local sel = selectedByCategory[def.Id]
	local pos = if sel then table.find(items, sel) else nil
	if not pos then pos, sel = 1, items[1]; selectedByCategory[def.Id] = sel end
	local sp = getSpec(sel)
	view.UpdateCenter(activeSlice, sp.Name, sp.Damage or 18, sp.Range or 12, #items, pos, false)
end

local function refreshAllSlices()
	if not view then return end
	local unlocked = if toyClient and toyClient.GetUnlockedToys then toyClient.GetUnlockedToys() else {}
	local trial = if toyClient and toyClient.GetTrialToy then toyClient.GetTrialToy() else nil
	local eq = if toyClient then toyClient.GetEquippedToy() else nil
	local eqKey = if eq and eq ~= "" then eq else Logic.FISTS_ID
	for _, def in Logic.SLICES do
		local items = Logic.getOwnedInCategory(def.Id, GameConfig.Toys.Order, GameConfig.Toys.Catalog, unlocked, trial)
		ownedBySlice[def.Index] = items
		local sel = selectedByCategory[def.Id]
		if not sel or not table.find(items, sel) then sel = if table.find(items, eqKey) then eqKey else items[1]; if sel then selectedByCategory[def.Id] = sel end end
		local pos, sp = if sel then (table.find(items, sel) or 1) else 0, if sel then getSpec(sel) else nil
		view.UpdateSlice(def.Index, sel, if sp then sp.Name else "LOCKED", #items, pos, sel ~= nil and sel == eqKey)
	end
end

local function setActiveSlice(nextIdx: number?, silent: boolean?)
	if nextIdx == activeSlice then return end
	local prev = activeSlice; activeSlice = nextIdx
	if view then view.SetActiveSlice(nextIdx, prev, not Fx.AllowMotion()) end
	refreshCenter()
	if not silent and nextIdx ~= nil then Fx.PlayTick(1.22 + nextIdx * 0.03) end
end

local function cycleActiveCategory(delta: number)
	if not isOpen or not activeSlice then return end
	local def, items = Logic.SLICES[activeSlice], ownedBySlice[activeSlice]
	if not items or #items <= 1 then return end
	local nextId = Logic.cycleSelection(items, selectedByCategory[def.Id], delta)
	if not nextId then return end
	selectedByCategory[def.Id] = nextId; refreshAllSlices(); refreshCenter(); Fx.PlayTick(1.48)
end

local function closeWheel(commitEquip: boolean)
	if not isOpen then return end
	isOpen = false; stopRender(); Fx.SetActive(false)
	if view then view.SetOpenVisual(false, not Fx.AllowMotion()) end
	if commitEquip and activeSlice and toyClient and toyClient.EquipToy then
		local def, items = Logic.SLICES[activeSlice], ownedBySlice[activeSlice]
		if items and #items > 0 then
			local chosen = selectedByCategory[def.Id] or items[1]
			local targetId = if chosen == Logic.FISTS_ID then nil else chosen
			if targetId ~= toyClient.GetEquippedToy() then toyClient.EquipToy(targetId); Fx.PlayTick(0.95) end
		end
	end
end

local function openWheel(mode: "Mouse" | "Gamepad" | "Touch")
	if isOpen or isBlocked() or not view then return end
	isOpen, inputMode, stickVec, padVec = true, mode, Vector2.zero, Vector2.zero
	refreshAllSlices()
	activeSlice = nil
	setActiveSlice(Logic.findSliceForToy(if toyClient then toyClient.GetEquippedToy() else nil, GameConfig.Toys.Catalog), true)
	view.SetOpenVisual(true, not Fx.AllowMotion()); Fx.SetActive(true); Fx.PlayTick(1.12)
	stopRender()
	renderConn = RunService.RenderStepped:Connect(function()
		if not isOpen then return end
		local picked: number? = nil
		if inputMode == "Mouse" then
			if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
				local d = UserInputService:GetMouseDelta()
				if d.Magnitude > 0 then stickVec += d * 1.35; if stickVec.Magnitude > 130 then stickVec = stickVec.Unit * 130 end end
				picked = Logic.angleToSliceIndex(stickVec.X, stickVec.Y, 26)
			elseif Workspace.CurrentCamera then
				local vp, mp = Workspace.CurrentCamera.ViewportSize, UserInputService:GetMouseLocation()
				picked = Logic.angleToSliceIndex(mp.X - vp.X * 0.5, mp.Y - vp.Y * 0.5, 58)
			end
		elseif inputMode == "Gamepad" then picked = Logic.angleToSliceIndex(padVec.X, -padVec.Y, 0.28)
		elseif inputMode == "Touch" then local d = touchCurrent - touchOrigin; picked = Logic.angleToSliceIndex(d.X, d.Y, 22) end
		if picked ~= nil then setActiveSlice(picked, false) end
	end)
end

local function refreshTouchButton()
	if not view then return end
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.GamepadEnabled)
	view.TouchGui.Enabled = isTouch and not ModalManager.IsAnyOpen()
end

function WeaponWheelUi.IsOpen(): boolean return isOpen end

function WeaponWheelUi.Init(opts: { ToyClient: ToyClientApi }?)
	if initialized then return end
	initialized, toyClient = true, if opts then opts.ToyClient else nil
	local v = WheelView.Build(connections); view = v

	on(v.PrevBtn.Activated, function() cycleActiveCategory(-1) end)
	on(v.NextBtn.Activated, function() cycleActiveCategory(1) end)
	on(v.TouchBtn.InputBegan, function(inp: InputObject)
		if inp.UserInputType ~= Enum.UserInputType.Touch then return end
		touchOrigin = Vector2.new(inp.Position.X, inp.Position.Y); touchCurrent = touchOrigin; openWheel("Touch")
	end)
	on(UserInputService.InputChanged, function(inp: InputObject)
		if not isOpen then return end
		if inp.UserInputType == Enum.UserInputType.MouseWheel then cycleActiveCategory(if inp.Position.Z > 0 then -1 else 1)
		elseif inp.UserInputType == Enum.UserInputType.Touch and inputMode == "Touch" then touchCurrent = Vector2.new(inp.Position.X, inp.Position.Y)
		elseif inp.KeyCode == Enum.KeyCode.Thumbstick2 or (inp.KeyCode == Enum.KeyCode.Thumbstick1 and padVec.Magnitude < 0.2) then
			padVec = Vector2.new(inp.Position.X, inp.Position.Y)
		end
	end)
	on(UserInputService.InputBegan, function(inp: InputObject)
		if not isOpen then return end
		if inp.KeyCode == Enum.KeyCode.Escape then closeWheel(false)
		elseif inp.KeyCode == Enum.KeyCode.Left or inp.KeyCode == Enum.KeyCode.DPadLeft then cycleActiveCategory(-1)
		elseif inp.KeyCode == Enum.KeyCode.Right or inp.KeyCode == Enum.KeyCode.DPadRight then cycleActiveCategory(1) end
	end)
	on(UserInputService.InputEnded, function(inp: InputObject)
		if isOpen and inputMode == "Touch" and inp.UserInputType == Enum.UserInputType.Touch then closeWheel(true) end
	end)

	ContextActionService:BindActionAtPriority(ACTION_TAB, function(_, st)
		if st == Enum.UserInputState.Begin then
			if isBlocked() then return Enum.ContextActionResult.Pass end
			openWheel("Mouse"); return Enum.ContextActionResult.Sink
		elseif (st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel) and isOpen and inputMode == "Mouse" then
			closeWheel(true); return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 80, Enum.KeyCode.Tab)

	ContextActionService:BindActionAtPriority(ACTION_PAD, function(_, st)
		if st == Enum.UserInputState.Begin then
			if isBlocked() then return Enum.ContextActionResult.Pass end
			padHolding, padOpenedWheel, padHoldToken = true, false, padHoldToken + 1
			local tok = padHoldToken
			task.delay(PAD_HOLD_SEC, function()
				if padHolding and tok == padHoldToken and not isBlocked() then padOpenedWheel = true; openWheel("Gamepad") end
			end)
			return Enum.ContextActionResult.Sink
		elseif st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
			local wasHolding, opened = padHolding, padOpenedWheel; padHolding, padOpenedWheel = false, false
			if opened then closeWheel(true); return Enum.ContextActionResult.Sink
			elseif wasHolding and st == Enum.UserInputState.End and toyClient and toyClient.CycleWeapon then
				toyClient.CycleWeapon(-1); return Enum.ContextActionResult.Sink
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 80, Enum.KeyCode.ButtonL1)

	on(UserInputService.WindowFocusReleased, function() closeWheel(false) end)
	on(UserInputService:GetPropertyChangedSignal("PreferredInput"), refreshTouchButton)
	on(UserInputService.LastInputTypeChanged, refreshTouchButton)
	on(Players.LocalPlayer.CharacterRemoving, function() closeWheel(false) end)
	unsubModal = ModalManager.OnChange(function(openId: string?) if openId ~= nil then closeWheel(false) end; refreshTouchButton() end)
	refreshTouchButton()
end

function WeaponWheelUi.Destroy()
	closeWheel(false); ContextActionService:UnbindAction(ACTION_TAB); ContextActionService:UnbindAction(ACTION_PAD)
	if unsubModal then unsubModal(); unsubModal = nil end
	for _, c in connections do c:Disconnect() end; table.clear(connections)
	if view then view.Destroy(); view = nil end
	Fx.Destroy(); initialized = false
end

return WeaponWheelUi
