--!strict
-- Slice 3 Build Mode controller: wires TrapDrawerView, TrapGhostPreview, input hotkeys, and Slice 3 remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local TrapDrawerView = require(script.Parent:WaitForChild("TrapDrawerView"))
local TrapGhostPreview = require(script.Parent:WaitForChild("TrapGhostPreview"))
local ModalManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ModalManager"))

local MODAL_ID = "TrapBuilder"
local PLACE_COOLDOWN = GameConfig.Contraptions.PlaceCooldownSec
local DEFAULT_MAX_TRAPS = GameConfig.Limits.MaxContraptionParts

local localPlayer = Players.LocalPlayer
local TrapBuilderUi = {}

local initialized = false
local isOpen = false
local selectedPart: Types.TrapPartId = "SpringLauncher"
local lastPlaceClock = 0
local activeCount = 0
local maxCount = DEFAULT_MAX_TRAPS

local view: TrapDrawerView.DrawerHandle? = nil
local connections: { RBXScriptConnection } = {}
local rePlace: RemoteEvent? = nil
local reRemove: RemoteEvent? = nil
local reSave: RemoteEvent? = nil
local reLoad: RemoteEvent? = nil
local reSync: RemoteEvent? = nil

local function selectPart(partId: Types.TrapPartId)
	selectedPart = partId
	TrapGhostPreview.SetPart(partId)
	if view then
		view.SetSelected(partId)
	end
end

local function refreshLiveStatus()
	local handle = view
	if not handle then
		return
	end
	local pos, _, valid = TrapGhostPreview.GetPlacement()
	local refPos = pos
	if not refPos then
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			refPos = root.Position
		end
	end
	local inLab = if refPos then WorldAnchors.isInsideLab(refPos) else false
	handle.SetZoneAndValid(inLab, valid)
end

local function tryPlaceTrap()
	if not isOpen or not rePlace then
		return
	end
	local now = os.clock()
	if now - lastPlaceClock < PLACE_COOLDOWN then
		return
	end
	local pos, yawDeg, valid = TrapGhostPreview.GetPlacement()
	if not pos or not valid then
		return
	end
	lastPlaceClock = now
	rePlace:FireServer(selectedPart, pos, yawDeg)
end

local function closeBuildLocal()
	isOpen = false
	if view then
		view.SetOpen(false)
	end
	TrapGhostPreview.SetActive(false)
end

local function setBuildOpen(open: boolean)
	if open then
		if isOpen then return end
		isOpen = true
		if view then
			view.SetOpen(true)
		end
		TrapGhostPreview.SetActive(true)
		TrapGhostPreview.SetPart(selectedPart)
		refreshLiveStatus()
		task.spawn(function()
			while isOpen and initialized do
				refreshLiveStatus()
				task.wait(0.2)
			end
		end)
		ModalManager.Open(MODAL_ID)
	else
		if isOpen then
			ModalManager.Close(MODAL_ID)
		else
			closeBuildLocal()
		end
	end
end

local function onTrapStateSync(newActive: number, newMax: number, presets: { Types.PresetSummary }?)
	if type(newActive) == "number" then
		activeCount = newActive
	end
	if type(newMax) == "number" and newMax > 0 then
		maxCount = newMax
	end
	if view then
		view.SetCounts(activeCount, maxCount)
		view.SetPresets(presets)
	end
end

function TrapBuilderUi.ToggleBuildMode()
	if not initialized then
		return
	end
	setBuildOpen(not isOpen)
end

function TrapBuilderUi.Init(_deps: { [string]: any }?)
	if initialized then
		return
	end
	initialized = true

	rePlace = Remotes.get(Remotes.Names.RequestPlaceTrap)
	reRemove = Remotes.get(Remotes.Names.RequestRemoveTrap)
	reSave = Remotes.get(Remotes.Names.RequestSavePreset)
	reLoad = Remotes.get(Remotes.Names.RequestLoadPreset)
	reSync = Remotes.get(Remotes.Names.TrapStateSync)

	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local builtView = TrapDrawerView.Create(playerGui, maxCount, {
		OnToggle = TrapBuilderUi.ToggleBuildMode,
		OnClose = function()
			setBuildOpen(false)
		end,
		OnRotate = function()
			TrapGhostPreview.RotateStep(45)
		end,
		OnUndo = function()
			if reRemove then
				reRemove:FireServer(nil)
			end
		end,
		OnClear = function()
			if reRemove then
				reRemove:FireServer("ALL")
			end
		end,
		OnPlace = tryPlaceTrap,
		OnSelectPart = selectPart,
		OnLoadPreset = function(slot: number)
			if reLoad then
				reLoad:FireServer(slot)
			end
		end,
		OnSavePreset = function(slot: number)
			if reSave then
				reSave:FireServer(slot)
			end
		end,
	})
	view = builtView
	local drawer = builtView.ScreenGui:FindFirstChild("ContraptionDrawer")
	local focusTarget: GuiObject? = nil
	if drawer and drawer:IsA("GuiObject") then
		drawer.SelectionGroup = true
		focusTarget = drawer:FindFirstChild("Part_" .. selectedPart, true) :: GuiObject?
	end
	ModalManager.Register(MODAL_ID, {
		Close = closeBuildLocal,
		IsOpen = function(): boolean return isOpen end,
		FocusTarget = focusTarget,
	})
	selectPart(selectedPart)

	if reSync then
		table.insert(connections, reSync.OnClientEvent:Connect(onTrapStateSync))
	end

	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.V then
			TrapBuilderUi.ToggleBuildMode()
		elseif isOpen then
			if input.KeyCode == Enum.KeyCode.X then
				TrapGhostPreview.RotateStep(45)
			elseif input.KeyCode == Enum.KeyCode.P or input.UserInputType == Enum.UserInputType.MouseButton1 then
				tryPlaceTrap()
			elseif input.KeyCode == Enum.KeyCode.Z then
				if reRemove then
					reRemove:FireServer(nil)
				end
			end
		end
	end))
end

function TrapBuilderUi.Destroy()
	if not initialized then
		return
	end
	initialized = false
	closeBuildLocal()
	ModalManager.Unregister(MODAL_ID)
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	TrapGhostPreview.Destroy()
	if view then
		view.Destroy()
		view = nil
	end
end

return TrapBuilderUi
