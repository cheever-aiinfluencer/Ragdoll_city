--!strict
-- The register and doors also bind E. Give the local starter crate a separate action.
local Input = game:GetService("UserInputService")
local player = game.Players.LocalPlayer
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.UiTheme)
local View = require(script.Parent.Parent.Physics.PresentationView)
local arrows = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }
local function bearing(delta: Vector3): string
	local cam = workspace.CurrentCamera
	if not cam then
		return ""
	end
	local look = cam.CFrame.LookVector
	local angle = math.atan2(delta.X, -delta.Z) - math.atan2(look.X, -look.Z)
	return arrows[math.round(angle * 4 / math.pi) % 8 + 1]
end
return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local c = Theme.Colors
	local modal = require(script.Parent.ModalManager)
	local btn = Theme.makeButton(gui, "", c.PanelBg, UDim2.fromOffset(52, 52), 12, 11)
	Theme.applyGlass(btn, c.AccentGold, { CornerRadius = 11, StrokeThickness = 1.4, Transparency = 0.2, SheenPeriod = 4.6 })
	local icon = Instance.new("ImageLabel")
	icon.Size, icon.Position, icon.ZIndex = UDim2.fromOffset(40, 40), UDim2.fromOffset(6, 6), 4
	icon.BackgroundTransparency, icon.Image, icon.Parent =
		1, require(game.ReplicatedStorage.Shared.CustomAssetIds).HudIcons.DailyGift, btn
	local tag = Theme.makeLabel(btn, "OPEN CRATE", 12, true, c.TextMain)
	tag.Name, tag.Font, tag.ZIndex = "CrateCue", Enum.Font.GothamBlack, 4
	tag.Size, tag.Position = UDim2.fromOffset(138, 30), UDim2.fromOffset(60, 11)
	tag.TextXAlignment, tag.TextStrokeColor3, tag.TextStrokeTransparency = Enum.TextXAlignment.Center, c.SteelDark, 0.35
	tag.Active = false
	tag.BackgroundColor3, tag.BackgroundTransparency = c.PanelBg, 0.18
	Theme.addCorner(tag, 8)
	Theme.addStroke(tag, c.AccentGold, 1.2, 0.3)
	local badge = Theme.makeLabel(btn, "1", 12, true, Color3.new(1, 1, 1))
	badge.Name, badge.BackgroundTransparency, badge.BackgroundColor3, badge.ZIndex = "ReadyCount", 0, c.AccentRed, 6
	badge.TextXAlignment = Enum.TextXAlignment.Center
	badge.Size, badge.Position = UDim2.fromOffset(20, 20), UDim2.fromOffset(38, -6)
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(1, 0), badge
	Theme.addStroke(badge, c.SteelDark, 1.5, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = btn
	local ready = false
	btn.Name, btn.TextColor3, btn.Visible = "ClaimStarterCrate", c.PanelBg, false
	btn.AnchorPoint = Vector2.new(0, 0.5)
	local function claim()
		local id = player:GetAttribute("StarterCrateId")
		if id and ready and btn.Visible and not View.blocked() then
			Remotes.get(Remotes.Names.RequestClaimCrate):FireServer(id)
		end
	end
	table.insert(connections, btn.Activated:Connect(claim))
	table.insert(
		connections,
		Input.InputBegan:Connect(function(i, processed)
			if not processed and (i.KeyCode == Enum.KeyCode.U or i.KeyCode == Enum.KeyCode.DPadRight) then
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
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local driving = hum and hum.SeatPart ~= nil
				local dist = if part and root then (root.Position - part.Position).Magnitude else math.huge
				local compact = gui.AbsoluteSize.Y < 480
				local phase = player:GetAttribute("CityIntroStep") or 0
				local isAdmin = player:GetAttribute("IsCityAdmin") == true or player:GetAttribute("CityLiveConsole") == true
				local dock = not driving
				local ratio = math.clamp(gui.AbsoluteSize.Y / 680, 0.72, 1)
				local colsUsed = if phase == 1 and not isAdmin then 2 elseif compact and isAdmin then 3 else 2
				local x = if dock then (if colsUsed == 1 then 86 elseif colsUsed == 2 then 164 else 242) * ratio else 0
				btn.Position = UDim2.fromOffset(16 + x, 12 + 134 * ratio)
				ready = dist <= 14 and not driving
				btn.Visible = not modal.IsAnyOpen() and part ~= nil and root ~= nil
				btn.Active, btn.Selectable = ready, ready
				local key = if Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
					then " [U]"
					elseif Input.PreferredInput == Enum.PreferredInput.Gamepad then " [→]"
					else ""
				tag.Text = if ready
					then "◀ OPEN CRATE" .. key
					elseif part and root then bearing(part.Position - root.Position) .. "  CRATE  " .. math.floor(
						dist
					) .. " st"
					else ""
				tag.Visible = btn.Visible
				local tucked = compact and dock and phase ~= 1
				tag.Position = if tucked then UDim2.fromOffset(0, 64) else UDim2.fromOffset(69, 12)
				local target = if compact then 0.83 else 1
				if btn.Visible and btn:GetAttribute("Shown") ~= id then
					btn:SetAttribute("Shown", id)
					scale.Scale = if View.allowMotion(true) then target * 0.62 else target
					game:GetService("TweenService")
						:Create(
							scale,
							TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
							{ Scale = target }
						)
						:Play()
				elseif scale:GetAttribute("Target") ~= target then
					scale.Scale = target
				end
				scale:SetAttribute("Target", target)
				task.wait(0.15)
			end
		end)
	end
	table.insert(connections, player:GetAttributeChangedSignal("StarterCrateId"):Connect(watch))
	watch()
end
