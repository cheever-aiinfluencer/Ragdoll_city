--!strict
-- The register and doors also bind E. Give the local starter crate a separate action.
local Input = game:GetService("UserInputService")
local player = game.Players.LocalPlayer
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.UiTheme)
local View = require(script.Parent.Parent.Physics.PresentationView)
return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local c = Theme.Colors
	local btn = Theme.makeButton(gui, "", c.AccentGold, UDim2.fromOffset(170, 44), 13, 12)
	btn.Name, btn.TextColor3, btn.Visible = "ClaimStarterCrate", c.PanelBg, false
	btn.Position, btn.AnchorPoint = UDim2.new(0.5, 0, 1, -91), Vector2.new(0.5, 1)
	local function claim()
		local id = player:GetAttribute("StarterCrateId")
		if id and btn.Visible and not View.blocked() then
			Remotes.get(Remotes.Names.RequestClaimCrate):FireServer(id)
		end
	end
	table.insert(connections, btn.Activated:Connect(claim))
	table.insert(
		connections,
		Input.InputBegan:Connect(function(i, processed)
			if not processed and i.KeyCode == Enum.KeyCode.U then
				claim()
			end
		end)
	)
	local function watch()
		local id = player:GetAttribute("StarterCrateId")
		btn.Visible = false
		if not id then
			return
		end
		task.spawn(function()
			while gui.Parent and id == player:GetAttribute("StarterCrateId") do
				local folder = workspace:FindFirstChild("SupplyCrates")
				local crate = folder and folder:FindFirstChild(id)
				local char = player.Character
				local root = char and char.PrimaryPart
				local part = crate and crate:IsA("Model") and crate.PrimaryPart
				btn.Visible = part ~= nil
					and root ~= nil
					and (root.Position - part.Position).Magnitude <= 14
					and not View.blocked()
				btn.Text = if Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
					then "OPEN CRATE  [U]"
					else "OPEN CRATE • 45s"
				task.wait(0.15)
			end
		end)
	end
	table.insert(connections, player:GetAttributeChangedSignal("StarterCrateId"):Connect(watch))
	watch()
end
