--!strict
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.UiTheme)
local Modal = require(script.Parent.ModalManager)
local player = game.Players.LocalPlayer

local actions = {
	{ "banner", "Announce on Main Street" },
	{ "zero", "Start Zero-G Outage" },
	{ "meteor", "Start Meteor Strike" },
	{ "boss", "Start Giant Mutant Breach" },
	{ "rain", "Award Money Rain" },
}

return function()
	local function mount()
		if player:GetAttribute("CityLiveConsole") ~= true then return end
		local playerGui = player:WaitForChild("PlayerGui")
		if playerGui:FindFirstChild("CityLiveConsole") then return end
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "CityLiveConsole", false, 30
		gui.Parent = playerGui
		local toggle = Theme.makeButton(gui, "CITY LIVE", Theme.Colors.PanelLight, UDim2.fromOffset(98, 32), 13, 8)
		toggle.AnchorPoint, toggle.Position = Vector2.new(1, 1), UDim2.new(1, -12, .68, -8)
		local panel = Theme.makePanel(gui, UDim2.fromOffset(234, 224), UDim2.fromScale(.5, .5), Theme.Colors.PanelBg, 0, 12)
		panel.AnchorPoint, panel.Visible = Vector2.new(.5, .5), false
		local close = Theme.makeButton(panel, "Close City Live", Theme.Colors.PanelLight, UDim2.new(1, -20, 0, 30), 14, 7)
		close.Position = UDim2.fromOffset(10, 10)
		Modal.Register("CityLive", {
			IsOpen = function() return panel.Visible end,
			Close = function() panel.Visible = false end,
			FocusTarget = close,
		})
		toggle.Activated:Connect(function()
			if panel.Visible then
				Modal.Close("CityLive")
			else
				panel.Visible = true
				Modal.Open("CityLive")
			end
		end)
		close.Activated:Connect(function() Modal.Close("CityLive") end)
		for index, action in actions do
			local button = Theme.makeButton(panel, action[2], Theme.Colors.PanelLight, UDim2.new(1, -20, 0, 30), 14, 7)
			button.Position = UDim2.fromOffset(10, 46 + (index - 1) * 34)
			button.Activated:Connect(function()
				Modal.Close("CityLive")
				Remotes.get(Remotes.Names.RequestCityLive):FireServer(action[1])
			end)
		end
	end
	player:GetAttributeChangedSignal("CityLiveConsole"):Connect(mount)
	mount()
end
