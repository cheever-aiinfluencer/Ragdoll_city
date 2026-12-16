--!strict
-- Follow the most recent successful call. The existing Drive prompt owns entry.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Theme = require(script.Parent.Parent.UI.UiTheme)
local View = require(script.Parent.Parent.Physics.PresentationView)
local player = Players.LocalPlayer

local function latest(): (VehicleSeat?, number)
	local folder = workspace:FindFirstChild("Vehicles")
	local stamp = 0
	local seat: VehicleSeat? = nil
	if folder then
		for _, model in folder:GetChildren() do
			local t = model:GetAttribute("CalledAt")
			if type(t) == "number" and t > stamp and model:GetAttribute("OwnerUserId") == player.UserId then
				local driver = model:FindFirstChild("DriverSeat")
				if driver and driver:IsA("VehicleSeat") then
					stamp, seat = t, driver
				end
			end
		end
	end
	return seat, stamp
end

return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local c = Theme.Colors
	local btn = Theme.makeButton(gui, "", c.PanelBg, UDim2.fromOffset(132, 44), 14, 14)
	btn.Name, btn.AnchorPoint, btn.Visible = "CalledCar", Vector2.new(0.5, 0), false
	Theme.addStroke(btn, c.SlowMoCyan, 2, 0.1)
	local pointer = Theme.makeLabel(btn, "▲", 19, true, c.SlowMoCyan)
	pointer.Size, pointer.Position = UDim2.fromOffset(26, 26), UDim2.new(0, 6, 0.5, -13)
	pointer.TextXAlignment = Enum.TextXAlignment.Center
	local driven = 0
	local untilTime = 0
	local ramp: BasePart? = nil
	local function nearest(pos: Vector3, heading: Vector3): BasePart?
		local map = workspace:FindFirstChild("CityBlock")
		local decor = map and map:FindFirstChild("StreetDecor")
		local best, dist = nil, math.huge
		if decor then
			for _, m in decor:GetChildren() do
				if
					m:IsA("Model")
					and m.Name:match("^StuntRamp_")
					and m.PrimaryPart
					and m:FindFirstChild("LaunchTrigger")
				then
					-- Prefer a reachable entry lip over the back of a closer wedge.
					local delta = m.PrimaryPart.Position - pos
					local direction = -m.PrimaryPart.CFrame.LookVector
					local wrongSide = delta:Dot(direction) < 9 or heading:Dot(direction) < 0.5
					local d = delta.Magnitude + (if wrongSide then 500 else 0)
					if d < dist then
						best, dist = m.PrimaryPart, d
					end
				end
			end
		end
		return best
	end
	local ready: ProximityPrompt? = nil
	local elapsed = 0
	table.insert(
		connections,
		Run.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < 0.12 then
				return
			end
			elapsed = 0
			local seat, stamp = latest()
			local char = player.Character
			local root = char and char.PrimaryPart
			local cam = workspace.CurrentCamera
			ready = nil
			if seat and seat.Occupant and seat.Occupant.Parent == char and cam and root then
				if driven ~= stamp then
					driven = stamp
					untilTime = os.clock() + 6
					ramp = nearest(root.Position, seat.CFrame.LookVector)
				end
				local car = seat.Parent
				if car and car:GetAttribute("RampLaunch") then
					untilTime = 0
				end
				btn.Visible = false
				if
					ramp
					and ramp.Parent
					and os.clock() < untilTime
					and not player:GetAttribute("CanFlip")
					and not View.blocked(true)
				then
					local delta = ramp.Position - root.Position
					local look = cam.CFrame.LookVector
					pointer.Visible, pointer.Rotation =
						true, math.deg(math.atan2(delta.X, -delta.Z) - math.atan2(look.X, -look.Z))
					btn.Size, btn.Position = UDim2.fromOffset(198, 44), UDim2.new(0.5, 0, 0, 12)
					btn.Text, btn.TextColor3, btn.BackgroundColor3 =
						string.format("      STUNT RAMP  %d st", math.round(delta.Magnitude)), c.AccentGold, c.PanelBg
					btn.Active, btn.Selectable, btn.Visible = false, false, true
				end
				return
			end
			untilTime = 0
			btn.Size = UDim2.fromOffset(132, 44)
			if not seat or not cam or not root or seat.Occupant or View.blocked() then
				btn.Visible = false
				return
			end
			local prompt = seat:FindFirstChildOfClass("ProximityPrompt")
			local delta = seat.Position - root.Position
			local distance = delta.Magnitude
			if prompt and prompt.Enabled and distance <= prompt.MaxActivationDistance then
				ready = prompt
			elseif driven == stamp or workspace:GetServerTimeNow() - stamp > 90 then
				btn.Visible = false
				return
			end
			local look = cam.CFrame.LookVector
			local angle = math.atan2(delta.X, -delta.Z) - math.atan2(look.X, -look.Z)
			pointer.Visible, pointer.Rotation = not ready, math.deg(angle)
			local key = if Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then " [E]" else ""
			btn.Position = UDim2.new(0.5, 0, 0, if gui.AbsoluteSize.X < 655 then 78 else 13)
			btn.Text = if ready then "DRIVE" .. key else string.format("      CAR  %d st", math.round(distance))
			btn.TextColor3 = if ready then c.PanelBg else c.SlowMoCyan
			btn.BackgroundColor3 = if ready then c.SlowMoCyan else c.PanelBg
			btn.Active, btn.Selectable, btn.Visible = ready ~= nil, ready ~= nil, true
		end)
	)
	table.insert(
		connections,
		btn.Activated:Connect(function()
			local prompt = ready
			if prompt and prompt.Parent and prompt.Enabled and not View.blocked() then
				prompt:InputHoldBegin()
				prompt:InputHoldEnd()
			end
		end)
	)
end
