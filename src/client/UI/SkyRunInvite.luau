--!strict
local Shared = game.ReplicatedStorage.Shared
local Run = require(Shared.SkyRun)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.UiTheme)
local Modal = require(script.Parent.ModalManager)
local C = Theme.Colors
local player = game.Players.LocalPlayer

return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local invite = Theme.makeButton(gui, "", C.SteelDark, UDim2.fromOffset(236, 52), 12, 9)
	invite.Name, invite.Visible, invite.TextColor3 = "SkyRunInvite", false, C.AccentGold
	invite.AnchorPoint = Vector2.new(1, 0)
	table.insert(connections, invite.Activated:Connect(function()
		if Modal.GetActiveId() ~= "Tasks" then return end
		Modal.Close("Tasks")
		Remotes.get(Remotes.Names.RequestTeleportDistrict):FireServer("AirPark")
	end))

	-- Only face the course after a successful, explicitly requested trip.
	local pending = false
	table.insert(connections, player:GetAttributeChangedSignal("SkyArrival"):Connect(function()
		pending = true
	end))

	return function(now: number, size: Vector2, open: boolean, inside: boolean, driving: boolean)
		if pending then
			local camera = workspace.CurrentCamera
			if now - (player:GetAttribute("SkyArrival") or 0) > 2 then
				pending = false
			elseif inside and camera and camera.CameraType == Enum.CameraType.Custom then
				pending = false
				local focus = camera.Focus.Position
				local distance = (camera.CFrame.Position - focus).Magnitude
				if distance > 2 then
					camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0.23, -1).Unit * distance, focus)
				end
			end
		end
		invite.Visible = open and not driving and not inside and player:GetAttribute("CityIntroStep") == 0
		if not invite.Visible then return end
		local day = Run.day(now)
		local best = player:GetAttribute("SkyDay") == day and player:GetAttribute("SkyBest")
		local wide = size.X >= 660
		local width = if wide then 236 else math.min(210, size.X - 205)
		invite.Size = UDim2.fromOffset(width, 50)
		invite.Position = UDim2.new(1, if wide then -260 else -188, 0, if wide then 64 else 110)
		invite.TextSize = if width < 182 then 10 else 12
		local course = Run.course(day)
		invite.Text = "AIR PARK   /   DAILY  ›\n" .. (if best then string.format("Beat %.2fs", best) else course.name .. "  •  Gold < " .. course.gold .. "s")
	end
end
