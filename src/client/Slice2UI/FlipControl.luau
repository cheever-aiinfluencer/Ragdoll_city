--!strict
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local player = game.Players.LocalPlayer
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.UiTheme)
local Modal = require(script.Parent.Parent.UI.ModalManager)
local Gui = game:GetService("GuiService")
return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local remote = Remotes.get(Remotes.Names.RequestVehicleFlip)
	local c = Theme.Colors
	local button = Theme.makeButton(gui, "", c.AccentGold, UDim2.fromOffset(176, 48), 15, 14)
	button.Name, button.Visible, button.AnchorPoint, button.Position =
		"FlipCar", false, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12)
	button.TextColor3 = c.PanelBg
	local held: InputObject? = nil
	local since = 0
	local function cancel()
		if held then
			remote:FireServer("Cancel")
			held = nil
		end
	end
	local function begin(i: InputObject)
		if not held and button.Visible then
			held = i
			since = os.clock()
			remote:FireServer("Begin")
		end
	end
	local function on(signal: RBXScriptSignal, fn: any)
		table.insert(connections, signal:Connect(fn))
	end
	on(button.InputBegan, function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			begin(i)
		end
	end)
	on(Input.InputEnded, function(i: InputObject)
		if
			held == i
			or (
				held
				and (i.KeyCode == Enum.KeyCode.ButtonX or i.KeyCode == Enum.KeyCode.F)
				and held.KeyCode == i.KeyCode
			)
		then
			cancel()
		end
	end)
	on(Input.WindowFocusReleased, cancel)
	on(button.MouseLeave, function()
		if held and held.UserInputType == Enum.UserInputType.MouseButton1 then
			cancel()
		end
	end)
	on(Input.TouchMoved, function(i: InputObject)
		if held ~= i then
			return
		end
		local p = Vector2.new(i.Position.X, i.Position.Y) - button.AbsolutePosition
		if p.X < 0 or p.Y < 0 or p.X > button.AbsoluteSize.X or p.Y > button.AbsoluteSize.Y then
			cancel()
		end
	end)
	-- A nearby seat prompt can consume ButtonX before a context action sees it.
	-- Only handle it while the server permits recovery and gameplay has focus.
	on(Input.InputBegan, function(i: InputObject)
		if
			(i.KeyCode == Enum.KeyCode.ButtonX or i.KeyCode == Enum.KeyCode.F)
			and not Gui.MenuIsOpen
			and not Gui.SelectedObject
			and not Input:GetFocusedTextBox()
			and not Modal.IsAnyOpen()
		then
			begin(i)
		end
	end)
	on(Run.Heartbeat, function()
		button.Visible = player:GetAttribute("CanFlip") == true
			and not Modal.IsAnyOpen()
			and not Gui.MenuIsOpen
			and not Input:GetFocusedTextBox()
		if not button.Visible then
			cancel()
			return
		end
		local elapsed = os.clock() - since
		if held and elapsed >= 0.6 then
			held = nil
			task.delay(0.065, function()
				if gui.Parent then
					remote:FireServer("Finish")
				end
			end)
		end
		local key = if Input.PreferredInput == Enum.PreferredInput.Touch
			then ""
			elseif Input.PreferredInput == Enum.PreferredInput.Gamepad then " [X]"
			else " [F]"
		button.Text = if held
			then string.format("FLIP   %d%%", math.floor(elapsed / 0.6 * 100))
			else "HOLD" .. key .. "  •  FLIP"
	end)
end
