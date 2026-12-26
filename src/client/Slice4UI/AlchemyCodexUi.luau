--!strict
-- Slice 4 Bio-Lab Alchemy, Mutation Codex & Body Scan / Prosthetics UI Controller.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local DrawerShell = require(script.Parent:WaitForChild("DrawerShell"))
local CodexPanel = require(script.Parent:WaitForChild("CodexPanel"))
local AlchemyPanels = require(script.Parent:WaitForChild("AlchemyPanels"))
local ModalManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ModalManager"))

type TabKey = DrawerShell.TabKey

local MODAL_ID = "AlchemyLab"
local AlchemyCodexUi = {}

local shell: DrawerShell.ShellHandle? = nil
local mixerHandle: AlchemyPanels.MixerTabHandle? = nil
local codexHandle: AlchemyPanels.CodexTabHandle? = nil
local scanHandle: AlchemyPanels.ScanTabHandle? = nil
local connections: { RBXScriptConnection } = {}
local remotes: { [string]: RemoteEvent } = {}

local activeTab: TabKey = "Mixer"
local isOpen = false
local selectedSerums: { Types.SerumId } = {}
local targetMode: AlchemyPanels.TargetMode = "NearestLab"
local discoveredMap: { [string]: boolean } = {}
local discoveredCount = 0
local discoveredTotal = #AlchemyCatalog.Recipes
local recentDiscoveryId: string? = nil
local claimedMilestones: { number } = {}
local lastScan: Types.BodyScanResult? = nil
local _getLockedDummy: (() -> Model?)? = nil

local function getRemote(name: string): RemoteEvent?
	if remotes[name] then
		return remotes[name]
	end
	local ok, re = pcall(Remotes.get, name)
	if ok and re then
		remotes[name] = re
		return re
	end
	return nil
end

local function refreshAllPanels()
	if mixerHandle then
		mixerHandle.Refresh(selectedSerums, targetMode, discoveredMap)
	end
	if codexHandle then
		codexHandle.Refresh(discoveredMap, discoveredTotal, recentDiscoveryId, claimedMilestones)
	end
	if scanHandle and lastScan then
		scanHandle.Refresh(lastScan)
	end
	if shell then
		shell.CodexBadge.Text = "Codex " .. tostring(discoveredCount) .. "/" .. tostring(discoveredTotal)
	end
end

local function bindRemotesAsync()
	task.spawn(function()
		local codexSync = getRemote(Remotes.Names.AlchemyCodexSync)
		if codexSync and shell then
			table.insert(connections, codexSync.OnClientEvent:Connect(function(ids: any, total: any, recent: any, miles: any)
				discoveredMap, discoveredCount = CodexPanel.ToDiscoveryMap(ids)
				discoveredTotal = if typeof(total) == "number" and total > 0 then total else #AlchemyCatalog.Recipes
				recentDiscoveryId = if typeof(recent) == "string" then recent else nil
				claimedMilestones = if typeof(miles) == "table" then miles else {}
				refreshAllPanels()
			end))
		end

		local scanSync = getRemote(Remotes.Names.BodyScanSync)
		if scanSync and shell then
			table.insert(connections, scanSync.OnClientEvent:Connect(function(scan: any)
				if typeof(scan) == "table" then
					lastScan = scan :: Types.BodyScanResult
					refreshAllPanels()
				end
			end))
		end
	end)
end

local function closeLocal()
	isOpen = false
	if shell then shell.ApplyState(false, activeTab) end
end

function AlchemyCodexUi.TogglePanel(tabName: string?)
	if not shell then return end
	local wantOpen: boolean
	if tabName ~= nil then
		local target = DrawerShell.NormalizeTab(tabName)
		wantOpen = not (isOpen and activeTab == target)
		activeTab = target
	else
		wantOpen = not isOpen
	end
	if wantOpen then
		isOpen = true
		shell.ApplyState(true, activeTab)
		ModalManager.Open(MODAL_ID)
	elseif isOpen then
		ModalManager.Close(MODAL_ID)
	else
		closeLocal()
	end
end

function AlchemyCodexUi.HasDiscovered(id: string): boolean
	return discoveredMap[id] == true
end

-- Preview only. The normal Synthesize button still owns the request to the server.
function AlchemyCodexUi.Preview(recipe: Types.MutationRecipe)
	if not shell or ModalManager.IsAnyOpen() then return end
	selectedSerums = table.clone(recipe.Ingredients)
	refreshAllPanels()
	AlchemyCodexUi.TogglePanel("Mixer")
end

function AlchemyCodexUi.Init(deps: { [string]: any }?)
	if shell or not Players.LocalPlayer then return end
	if deps and type(deps.GetLockedDummy) == "function" then
		_getLockedDummy = deps.GetLockedDummy
	end
	local built = DrawerShell.Build(Players.LocalPlayer:WaitForChild("PlayerGui"), function()
		AlchemyCodexUi.TogglePanel(nil)
	end, function()
		if isOpen then ModalManager.Close(MODAL_ID) else closeLocal() end
	end, function(tab: TabKey)
		activeTab = tab
		if shell then shell.ApplyState(isOpen, activeTab) end
	end)
	shell = built
	local drawer = built.Gui:FindFirstChild("AlchemyDrawer")
	local focusTarget: GuiObject? = nil
	if drawer and drawer:IsA("GuiObject") then
		drawer.SelectionGroup = true
		focusTarget = drawer:FindFirstChild("Tab_Mixer", true) :: GuiObject?
	end
	ModalManager.Register(MODAL_ID, {
		Close = closeLocal,
		IsOpen = function(): boolean return isOpen end,
		FocusTarget = focusTarget,
	})
	for _, c in built.Connections do
		table.insert(connections, c)
	end

	mixerHandle = AlchemyPanels.BuildMixerTab(built.TabPages.Mixer, {
		OnToggleSerum = function(sid: Types.SerumId)
			local idx = table.find(selectedSerums, sid)
			if idx then
				table.remove(selectedSerums, idx)
			elseif #selectedSerums < 3 then
				table.insert(selectedSerums, sid)
			end
			refreshAllPanels()
		end,
		OnRemoveSlot = function(slotIndex: number)
			if selectedSerums[slotIndex] then
				table.remove(selectedSerums, slotIndex)
				refreshAllPanels()
			end
		end,
		OnClear = function()
			table.clear(selectedSerums)
			refreshAllPanels()
		end,
		OnSelectMode = function(mode: AlchemyPanels.TargetMode)
			targetMode = mode
			refreshAllPanels()
		end,
		OnMix = function()
			if #selectedSerums < 2 then
				if mixerHandle then
					mixerHandle.FlashStatus("PICK 2–3 SERUMS!")
				end
				return
			end
			local re = getRemote(Remotes.Names.RequestMixSerum)
			if re then
				local lockedDummy = if _getLockedDummy then _getLockedDummy() else nil
				re:FireServer(table.clone(selectedSerums), targetMode, lockedDummy)
				if mixerHandle then
					mixerHandle.FlashStatus("INJECTING...")
				end
			end
		end,
	})

	codexHandle = AlchemyPanels.BuildCodexTab(built.TabPages.Codex)
	scanHandle = AlchemyPanels.BuildScanTab(built.TabPages.BodyScan, {
		OnScanNearest = function()
			local re = getRemote(Remotes.Names.RequestBodyScan)
			if re then
				re:FireServer(nil)
			end
		end,
		OnInstallProsthetic = function(prostheticId: Types.ProstheticId)
			local re = getRemote(Remotes.Names.RequestInstallProsthetic)
			if re then
				re:FireServer(prostheticId, nil)
			end
		end,
	})

	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not gameProcessed and UserInputService:GetFocusedTextBox() == nil and input.KeyCode == Enum.KeyCode.L then
			AlchemyCodexUi.TogglePanel(nil)
		end
	end))
	local cam = workspace.CurrentCamera
	if cam then
		table.insert(connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(built.UpdateScale))
	end

	bindRemotesAsync()
	built.ApplyState(isOpen, activeTab)
	refreshAllPanels()
end

function AlchemyCodexUi.Destroy()
	ModalManager.Unregister(MODAL_ID)
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
	table.clear(remotes)
	if shell then
		shell.Gui:Destroy()
		shell = nil
	end
	mixerHandle = nil
	codexHandle = nil
	scanHandle = nil
	isOpen = false
end

return AlchemyCodexUi
