--!strict
local Players = game:GetService("Players")
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Recovery = {}
type State = { car: Model, root: BasePart, since: number, hold: number? }
local active: { [Player]: State } = {}
local cooldown: { [Player]: number } = {}

local function overturned(player: Player): (Model?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not hum or hum.Health <= 0 or not seat or not seat:IsA("VehicleSeat") or seat.Occupant ~= hum then
		return nil, nil
	end
	local car = seat.Parent
	if
		not car
		or not car:IsA("Model")
		or car.Parent ~= workspace:FindFirstChild("Vehicles")
		or car:FindFirstChild("DriverSeat") ~= seat
	then
		return nil, nil
	end
	local root = car.PrimaryPart
	if not root or root.Anchored or root.CFrame.UpVector.Y >= 0.15 or root.AssemblyLinearVelocity.Magnitude >= 3 then
		return nil, nil
	end
	return car, root
end

local function clear(player: Player)
	if active[player] then
		active[player] = nil
		player:SetAttribute("CanFlip", nil)
	end
end

local function flip(player: Player, state: State)
	local root = state.root
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { state.car, player.Character :: Model }
	params.RespectCanCollide = true
	local pos = root.Position
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.001 then
		flat = Vector3.zAxis
	end
	local cf = CFrame.lookAt(pos, pos + flat.Unit)
	local size = root.Size
	for _, x in { -0.45, 0, 0.45 } do
		for _, z in { -0.45, 0, 0.45 } do
			if
				workspace:Raycast(
					cf:PointToWorldSpace(Vector3.new(x * size.X, 0, z * size.Z)),
					Vector3.yAxis * 7,
					params
				)
			then
				Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Blocked above • move clear to flip", "Info")
				return
			end
		end
	end
	cooldown[player] = os.clock() + 3
	clear(player)
	-- Keep the driver's last physics update from undoing the server pivot.
	root:SetNetworkOwner(nil)
	state.car:PivotTo((cf + Vector3.yAxis * 2) * root.CFrame:ToObjectSpace(state.car:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	task.delay(0.3, function()
		local car, driver = state.car, state.car:FindFirstChild("DriverSeat")
		if
			car.Parent
			and root.Parent
			and driver
			and driver:IsA("VehicleSeat")
			and driver.Occupant
			and driver.Occupant.Parent == player.Character
		then
			root:SetNetworkOwner(player)
		end
	end)
end

function Recovery.init()
	local remote = Remotes.get(Remotes.Names.RequestVehicleFlip)
	remote.OnServerEvent:Connect(function(player: Player, action: unknown)
		local state = active[player]
		if not state or not player:GetAttribute("CanFlip") then
			return
		end
		local car, root = overturned(player)
		if car ~= state.car or root ~= state.root then
			clear(player)
			return
		end
		if action == "Begin" then
			state.hold = state.hold or os.clock()
			return
		end
		local start = state.hold
		state.hold = nil
		if action == "Finish" and start and os.clock() - start >= 0.6 and os.clock() - start < 2 then
			flip(player, state)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		active[p] = nil
		cooldown[p] = nil
	end)
	task.spawn(function()
		while task.wait(0.1) do
			local now = os.clock()
			for _, p in Players:GetPlayers() do
				local car, root = overturned(p)
				local state = active[p]
				if not car or not root or now < (cooldown[p] or 0) then
					clear(p)
				elseif not state or state.car ~= car then
					clear(p)
					active[p] = { car = car, root = root, since = now, hold = nil }
				elseif now - state.since >= 1.5 and not p:GetAttribute("CanFlip") then
					p:SetAttribute("CanFlip", true)
				end
			end
		end
	end)
end
return Recovery
