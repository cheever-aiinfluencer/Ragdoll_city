--!strict
-- Disables idle modal and contextual ScreenGuis so hidden trees do not burn UI layout or vertex work.

local Players = game:GetService("Players")

local WATCHED_GUIS: { [string]: boolean } = {
	RagdollBuildUi = true,
	RagdollArsenalModalGui = true,
	CityChaosDrawerGui = true,
	RagdollAlchemyUi = true,
	Slice6StoreDailyGui = true,
	Slice4DoctorGui = true,
	Slice6SandboxGui = true,
	Slice6LobbyGui = true,
	Phase2MissionsAndPerksGui = true,
	HqCustomizerGui = true,
	CollectionBookGui = true,
	TomorrowBoardGui = true,
	CrateRevealGui = true,
	CoopGatePromptGui = true,
	CityReceipts = true,
	GunSight = true,
}

type GuiEntry = {
	Gui: ScreenGui,
	ChildConns: { [Instance]: { RBXScriptConnection } },
	ContainerConns: { [Instance]: { RBXScriptConnection } },
}

local IdleScreenGuiCuller = {}

local function recompute(entry: GuiEntry)
	if not entry.Gui.Parent then
		return
	end
	local anyVisible = false
	local function scan(container: Instance)
		for _, child in container:GetChildren() do
			if child:IsA("GuiObject") then
				if child.Visible then
					anyVisible = true
					return
				end
			elseif child:IsA("Folder") then
				scan(child)
				if anyVisible then
					return
				end
			end
		end
	end
	scan(entry.Gui)
	if entry.Gui.Enabled ~= anyVisible then
		entry.Gui.Enabled = anyVisible
	end
end

local function disconnectList(list: { RBXScriptConnection }?)
	if not list then
		return
	end
	for _, conn in list do
		conn:Disconnect()
	end
end

local function untrackGui(entries: { [ScreenGui]: GuiEntry }, gui: ScreenGui)
	local entry = entries[gui]
	if not entry then
		return
	end
	entries[gui] = nil
	for inst, list in entry.ChildConns do
		disconnectList(list)
		entry.ChildConns[inst] = nil
	end
	for inst, list in entry.ContainerConns do
		disconnectList(list)
		entry.ContainerConns[inst] = nil
	end
end

local function trackGui(entries: { [ScreenGui]: GuiEntry }, gui: ScreenGui)
	if entries[gui] or not WATCHED_GUIS[gui.Name] then
		return
	end
	local entry: GuiEntry = {
		Gui = gui,
		ChildConns = {},
		ContainerConns = {},
	}
	entries[gui] = entry

	local watchContainer: (container: Instance) -> ()

	local function unwatchChild(child: Instance)
		disconnectList(entry.ChildConns[child])
		entry.ChildConns[child] = nil
		if entry.ContainerConns[child] then
			disconnectList(entry.ContainerConns[child])
			entry.ContainerConns[child] = nil
			for _, sub in child:GetChildren() do
				unwatchChild(sub)
			end
		end
	end

	local function watchChild(child: Instance)
		if entry.ChildConns[child] then
			return
		end
		if child:IsA("GuiObject") then
			entry.ChildConns[child] = {
				child:GetPropertyChangedSignal("Visible"):Connect(function()
					recompute(entry)
				end),
			}
		elseif child:IsA("Folder") then
			watchContainer(child)
		end
	end

	watchContainer = function(container: Instance)
		if entry.ContainerConns[container] then
			return
		end
		for _, child in container:GetChildren() do
			watchChild(child)
		end
		local conns: { RBXScriptConnection } = {
			container.ChildAdded:Connect(function(child: Instance)
				watchChild(child)
				recompute(entry)
			end),
			container.ChildRemoved:Connect(function(child: Instance)
				unwatchChild(child)
				recompute(entry)
			end),
		}
		if container == gui then
			table.insert(conns, gui.Destroying:Once(function()
				untrackGui(entries, gui)
			end))
		end
		entry.ContainerConns[container] = conns
	end

	watchContainer(gui)
	recompute(entry)
end

function IdleScreenGuiCuller.Init(playerGuiOverride: Instance?): () -> ()
	local playerGui: Instance? = playerGuiOverride
	if not playerGui then
		local lp = Players.LocalPlayer
		playerGui = if lp then lp:WaitForChild("PlayerGui", 10) else nil
	end
	if not playerGui then
		return function() end
	end

	local entries: { [ScreenGui]: GuiEntry } = {}
	for _, child in playerGui:GetChildren() do
		if child:IsA("ScreenGui") then
			trackGui(entries, child)
		end
	end

	local addedConn = playerGui.ChildAdded:Connect(function(child: Instance)
		if child:IsA("ScreenGui") then
			trackGui(entries, child)
		end
	end)
	local removedConn = playerGui.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("ScreenGui") then
			untrackGui(entries, child)
		end
	end)

	return function()
		addedConn:Disconnect()
		removedConn:Disconnect()
		local toClear: { ScreenGui } = {}
		for gui in entries do
			table.insert(toClear, gui)
		end
		for _, gui in toClear do
			untrackGui(entries, gui)
		end
	end
end

return IdleScreenGuiCuller
