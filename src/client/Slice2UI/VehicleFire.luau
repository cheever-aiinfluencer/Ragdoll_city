--!strict
-- Use a separate sidearm without overwriting the walking loadout. RB leaves the triggers for driving.
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Run = game:GetService("RunService")
local player = game.Players.LocalPlayer
local Shared = game.ReplicatedStorage.Shared
local catalog = require(Shared.GameConfig).Toys.Catalog
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.UiTheme)
local View = require(script.Parent.Parent.Physics.PresentationView)
local GunAim = require(script.Parent.Parent.Physics.GunAim)
local Toys = require(script.Parent.ToybarAndShopUi)

local params = RaycastParams.new()
local lastCar: Model? = nil
local lastChar: Model? = nil
local function aim(camera: Camera, car: Model, char: Model, range: number, pointer: boolean)
	if car ~= lastCar or char ~= lastChar then
		lastCar, lastChar = car, char
		params.FilterDescendantsInstances = { car, char }
	end
	local position = char:GetPivot().Position
	local xy = if pointer then Input:GetMouseLocation() else camera.ViewportSize * Vector2.new(0.5, 0.32)
	local ray = camera:ViewportPointToRay(xy.X, xy.Y)
	local depth = (position-ray.Origin):Dot(camera.CFrame.LookVector)
	local start = ray.Origin + ray.Direction * math.max(0,depth/math.max(.01,ray.Direction:Dot(camera.CFrame.LookVector))-.35)
	local hit = workspace:Raycast(start, ray.Direction * range, params)
	local point = if hit then hit.Position else start + ray.Direction * range
	local actorHit = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	if not pointer and not (actorHit and actorHit:GetAttribute("IsDummy")) and player:GetAttribute("AutoAimEnabled") ~= false then
		local dummies = workspace:FindFirstChild("Dummies")
		local closest = math.min(52, camera.ViewportSize.Y * 0.11)
		if dummies then
			for _, actor in dummies:GetChildren() do
				local body = actor:FindFirstChild("UpperTorso") or actor:FindFirstChild("Torso")
				if not body or not body:IsA("BasePart") then
					continue
				end
				if (body.Position - position).Magnitude >= range then continue end
				local screen, visible = camera:WorldToViewportPoint(body.Position)
				local distance = (Vector2.new(screen.X, screen.Y) - xy).Magnitude
				if visible and distance < closest then
					local block = workspace:Raycast(start, body.Position - start, params)
					if not block or block.Instance:IsDescendantOf(actor) then
						point, closest = body.Position, distance
					end
				end
			end
		end
	end
	return point, xy
end

return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local fire = Theme.makeButton(gui, "FIRE", Theme.Colors.AccentRed, UDim2.fromOffset(76, 56), 16, 18)
	fire.Name, fire.Visible, fire.AnchorPoint = "VehicleFire", false, Vector2.new(1, 0.5)
	fire.Font = Enum.Font.GothamBlack
	Theme.addStroke(fire, Theme.Colors.PanelBg, 3, 0)
	local dot = Instance.new("Frame")
	dot.Name, dot.AnchorPoint, dot.Size = "DriveAim", Vector2.new(0.5, 0.5), UDim2.fromOffset(10, 10)
	dot.Visible, dot.BackgroundColor3, dot.Parent = false, Color3.new(1, 1, 1), gui
	Theme.addCorner(dot, 6)
	Theme.addStroke(dot, Theme.Colors.PanelBg, 2, 0)
	local remote = Remotes.get(Remotes.Names.RequestUseToy)
	local nextShot, nextScan = 0, 0
	local held: InputObject? = nil
	local fromButton = false
	local function context()
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if not seat or not seat:IsA("VehicleSeat") or View.blocked(true) then
			return nil
		end
		local model = seat:FindFirstAncestorOfClass("Model")
		if not model or not model:GetAttribute("IsVehicle") or seat.CFrame.UpVector.Y < 0.25 then
			return nil
		end
		return model
	end
	local function update(press: boolean)
		local now = os.clock()
		if not press and now < nextScan and (not held or now < nextShot) then
			return
		end
		nextScan = now + 0.05
		local car = context()
		local char, camera = player.Character, workspace.CurrentCamera
		if not car or not char or not camera then
			if lastCar then
				lastCar, lastChar = nil, nil
				params.FilterDescendantsInstances = {}
			end
			GunAim.drive(nil)
			fire.Visible, dot.Visible, held = false, false, nil
			return
		end
		local touch = Input.PreferredInput == Enum.PreferredInput.Touch
		local pad = Input.PreferredInput == Enum.PreferredInput.Gamepad
		fire.Visible = true
		fire.Text = if touch then "FIRE" elseif pad then "RB  FIRE" else "FIRE  [F]"
		fire.Position = if touch then UDim2.new(1, -116, 1, -64) else UDim2.new(1, -132, 1, if camera.ViewportSize.Y >= 520 then -238 else -186)
		local id = Toys.GetEquippedToy()
		local gun = if id and catalog[id] and catalog[id].Category == "Guns" then id else "Pistol9mm"
		local spec = catalog[gun]
		local pointer = not fromButton and not touch and not pad and held ~= nil and held.UserInputType == Enum.UserInputType.MouseButton1
		local point, xy = aim(camera, car, char, spec.Range, pointer)
		GunAim.drive(point)
		dot.Visible = not pointer
		if dot.Visible then
			local screen = camera:WorldToViewportPoint(point)
			local center = if screen.Z > 0 then Vector2.new(screen.X, screen.Y) else xy
			dot.Position = UDim2.fromOffset(center.X - gui.AbsolutePosition.X, center.Y - gui.AbsolutePosition.Y)
		end
		if not held or now < nextShot then
			return
		end
		local origin = char:GetPivot().Position + Vector3.yAxis * 1.5
		local delta = point - origin
		if delta.Magnitude < 0.1 then
			return
		end
		nextShot = now + spec.Cooldown
		remote:FireServer(gun, origin, delta.Unit, point)
	end
	local function begin(input: InputObject, button: boolean?)
		if held or not context() then
			return
		end
		fromButton = button == true
		held = input
		update(true)
	end
	local function on(signal: RBXScriptSignal, fn: any)
		table.insert(connections, signal:Connect(fn))
	end
	on(fire.InputBegan, function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			begin(i, true)
		end
	end)
	on(Input.InputBegan, function(i: InputObject, processed: boolean)
		if processed or Gui.SelectedObject then
			return
		end
		if
			i.KeyCode == Enum.KeyCode.ButtonR1
			or i.KeyCode == Enum.KeyCode.F
			or i.UserInputType == Enum.UserInputType.MouseButton1
		then
			begin(i)
		end
	end)
	on(Input.InputEnded, function(i: InputObject)
		if i == held then
			held = nil
		end
	end)
	on(Input.WindowFocusReleased, function()
		held = nil
	end)
	on(Run.Heartbeat, function()
		update(false)
	end)
end
