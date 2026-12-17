--!strict
-- Unified Modal Manager: strict 1-modal-at-a-time mutual exclusion, Console focus, Escape/ButtonB close.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

export type ModalCallbacks = {
	Close: () -> (),
	IsOpen: () -> boolean,
	FocusTarget: GuiObject?,
}

local Motion = require(script.Parent.ModalMotion)
local ModalManager = {}

local CLOSE_ACTION = "RagdollModalManagerCloseB"
local registry: { [string]: ModalCallbacks } = {}
local activeId: string? = nil
local bound = false
local connections: { RBXScriptConnection } = {}
local listeners: { (string?) -> () } = {}

local function notify(currentId: string?)
	for _, fn in listeners do
		task.spawn(fn, currentId)
	end
end

local hudFocus = false
local function isGamepadActive(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local function applyGamepadFocus(target: GuiObject?)
	if not isGamepadActive() then
		return
	end
	if not target then
		return
	end
	task.defer(function()
		if not target.Parent then
			return
		end
		if isGamepadActive() and activeId and registry[activeId] and registry[activeId].FocusTarget == target then
			pcall(function()
				GuiService.SelectedObject = target
			end)
		end
	end)
end

local function clearGamepadFocusIfIdle()
	if not ModalManager.IsAnyOpen() and GuiService.SelectedObject ~= nil then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
	end
end

local function ensureBound()
	if bound then
		return
	end
	bound = true

	ContextActionService:BindActionAtPriority(
		CLOSE_ACTION,
		function(_actionName: string, state: Enum.UserInputState): Enum.ContextActionResult
			if state == Enum.UserInputState.Begin and ModalManager.IsAnyOpen() then
				ModalManager.Close()
				return Enum.ContextActionResult.Sink
			elseif state == Enum.UserInputState.Begin and hudFocus and GuiService.SelectedObject then
				hudFocus = false
				GuiService.SelectedObject = nil
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end,
		false,
		Enum.ContextActionPriority.High.Value + 50,
		Enum.KeyCode.ButtonB
	)

	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject)
		-- A controller can take over a menu originally opened with mouse or touch.
		local key = input.KeyCode
		if not GuiService.SelectedObject and not GuiService.MenuIsOpen and not UserInputService:GetFocusedTextBox()
			and (key == Enum.KeyCode.DPadUp or key == Enum.KeyCode.DPadDown or key == Enum.KeyCode.DPadLeft or key == Enum.KeyCode.DPadRight) then
			local entry = if activeId then registry[activeId] elseif key == Enum.KeyCode.DPadUp then registry.Tasks else nil
			local target = entry and entry.FocusTarget
			if target and target.Parent and target.Visible and target.Selectable then hudFocus = activeId == nil; GuiService.SelectedObject = target end
		end
		if input.KeyCode == Enum.KeyCode.Escape and ModalManager.IsAnyOpen() then
			ModalManager.Close()
		end
	end))
end

function ModalManager.Init()
	ensureBound()
end

function ModalManager.Register(id: string, callbacks: ModalCallbacks)
	ensureBound()
	registry[id] = callbacks
end

function ModalManager.Unregister(id: string)
	registry[id] = nil
	if activeId == id then
		Motion.stop()
		activeId = nil
		clearGamepadFocusIfIdle()
		notify(nil)
	end
end

function ModalManager.SetFocusTarget(id: string, target: GuiObject?)
	local entry = registry[id]
	if entry then
		entry.FocusTarget = target
	end
end

function ModalManager.IsAnyOpen(): boolean
	for _, entry in registry do
		if entry.IsOpen() then
			return true
		end
	end
	return false
end

function ModalManager.GetActiveId(): string?
	if activeId then
		local entry = registry[activeId]
		if entry and entry.IsOpen() then
			return activeId
		end
	end
	for id, entry in registry do
		if entry.IsOpen() then
			activeId = id
			return id
		end
	end
	return nil
end

function ModalManager.Open(id: string)
	Motion.stop()
	ensureBound()
	for otherId, entry in registry do
		if otherId ~= id and entry.IsOpen() then
			pcall(entry.Close)
		end
	end
	hudFocus = false
	activeId = id
	local entry = registry[id]
	if entry and entry.FocusTarget then
		applyGamepadFocus(entry.FocusTarget)
		Motion.play(entry.FocusTarget, nil)
	end
	notify(id)
end

function ModalManager.Close(id: string?)
	local targetId = if id ~= nil then id else ModalManager.GetActiveId()
	if not targetId then
		activeId = nil
		clearGamepadFocusIfIdle()
		return
	end
	local entry = registry[targetId]
	local function finish()
		if entry and entry.IsOpen() then pcall(entry.Close) end
		if activeId == targetId then activeId = nil end
		clearGamepadFocusIfIdle()
		notify(ModalManager.GetActiveId())
	end
	if entry and entry.IsOpen() and activeId == targetId then
		Motion.play(entry.FocusTarget, finish)
	else
		finish()
	end
end

function ModalManager.CloseAll()
	Motion.stop()
	for _, entry in registry do
		if entry.IsOpen() then
			pcall(entry.Close)
		end
	end
	activeId = nil
	clearGamepadFocusIfIdle()
	notify(nil)
end

function ModalManager.OnChange(fn: (string?) -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local idx = table.find(listeners, fn)
		if idx then
			table.remove(listeners, idx)
		end
	end
end

function ModalManager.Destroy()
	ModalManager.CloseAll()
	if bound then
		ContextActionService:UnbindAction(CLOSE_ACTION)
		bound = false
	end
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	table.clear(registry)
	table.clear(listeners)
end

return ModalManager
