--!strict
local Players = game:GetService("Players")
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Kit = require(script.Parent.DistrictKit)
local v, hex = Vector3.new, Color3.fromHex
local white, red, ink = hex("FBFEFF"), hex("FC3D60"), hex("243050")
local mint, gold = hex("29DBBA"), hex("FFCB30")

local function clinic(parent: Instance)
	local p = Kit.plot(parent, "HarborClinic", v(62, 0, 394))
	Kit.hall(p, 24, "HARBOR   CLINIC", hex("147887"), mint)
	-- Recessed recovery wing above the walk-in unit.
	p("UpperWing", v(52, 14, 34), v(0, 33.5, 4), white, true)
	p("RibbonGlass", v(53, 7, 35), v(0, 33.5, 4), hex("327DA5"))
	p("UpperCap", v(55, 1.5, 37), v(0, 41.25, 4), mint, true)
	p("Emblem", v(15, 15, 2), v(0, 34, -14.5), red)
	p("CrossH", v(11, 3, 1), v(0, 34, -16), white)
	p("CrossV", v(3, 11, 1.5), v(0, 34, -16), white)
	for _, side in { -1, 1 } do
		local x = side * 21
		p("WaitingBench", v(17, 2, 4), v(x, 2, -18), mint, true)
		p("Backrest", v(17, 3, 1), v(x, 4, -20), ink, true)
		for _, z in { 0, 15 } do
			p("BedFrame", v(12, 2.25, 6), v(x, 2.125, z), ink, true)
			p("Cushion", v(12, 0.75, 6), v(x, 3.625, z), white, true)
			p("Pillow", v(2, 0.6, 4), v(x + side * 4, 4.3, z), mint)
			p("FootThrow", v(4, 0.4, 6), v(x - side * 4, 4.2, z), hex("57B6DF"))
		end
	end
	Kit.typeOn(p("CareSign", v(30, 5, 1), v(0, 11, 26.5), ink), "FIRST AID", mint)
	p("Desk", v(16, 3, 4), v(0, 2.5, 9), ink, true)
	local desk = p("AidStation", v(17, 0.6, 5), v(0, 4.3, 9), mint, true)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ObjectText, prompt.ActionText = "FirstAid", "Harbor Clinic", "Restore health"
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.Parent = 0.45, 10, desk
	prompt.Triggered:Connect(function(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char.PrimaryPart
		if not hum or hum.Health <= 0 or hum.Sit or not root or (root.Position - desk.Position).Magnitude > 11 then
			return
		end
		local toast = Remotes.get(Remotes.Names.ToastEvent)
		if player:GetAttribute("PvPEnabled") then
			toast:FireClient(player, "Switch to passive mode for first aid.", "Info")
			return
		end
		hum.Health = hum.MaxHealth
		task.spawn(require(script.Parent.Parent.AI.CityLife).react,"Aid",desk.Position,player)
		toast:FireClient(player, "Harbor Clinic • Full health", "Info")
	end)
end

local function launchPad(p: Kit.Plot, x: number, height: number, accent: Color3)
	p("SafetyEdge", v(16, 0.6, 18), v(x, 1.3, 1), accent, true)
	local mat = p("Trampoline", v(14, 0.4, 16), v(x, 1.8, 1), ink, true)
	for _, s in { -1, 1 } do
		local stripe = p("Arrow", v(5, 0.2, 1), v(x + s * 2, 2.1, 1), accent)
		stripe.CFrame *= CFrame.Angles(0, math.rad(-s * 30), 0)
	end
	Kit.typeOn(p("Height", v(14, 4, 0.5), v(x, 7, 26.75), ink), tostring(height) .. " STUDS", accent)
	local function launch(char: Model?)
		if not char or not char:IsA("Model") or not Players:GetPlayerFromCharacter(char) then
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char.PrimaryPart
		if not root or root.Anchored or not hum or hum.Sit or hum.Health <= 0 then
			return
		end
		local point = mat.CFrame:PointToObjectSpace(root.Position)
		if math.abs(point.X) > 7.5 or math.abs(point.Z) > 8.5 or point.Y < 0 or point.Y > 3.9 then
			return
		end
		local velocity = root.AssemblyLinearVelocity
		if velocity.Y > 1 or workspace.Gravity < 1 then
			return
		end
		if not root:CanSetNetworkOwnership() then
			return
		end
		root:SetNetworkOwner(nil)
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, math.sqrt(2 * workspace.Gravity * height), velocity.Z)
		require(script.Parent.Parent.World.LaunchTrail)(root)
		task.delay(0.25, function()
			if root.Parent and root:CanSetNetworkOwnership() then
				root:SetNetworkOwnershipAuto()
			end
		end)
	end
	-- Feet may already be resting on the mat when a client-owned rig replicates.
	task.spawn(function()
		while mat.Parent do
			for _, player in Players:GetPlayers() do
				launch(player.Character)
			end
			task.wait(0.08)
		end
	end)
end

local function gym(parent: Instance)
	local p = Kit.plot(parent, "AirPark", v(-62, 0, 394))
	Kit.hall(p, 32, "AIR   PARK", hex("6840CB"), gold)
	Kit.typeOn(p("Subhead", v(45, 5, 1), v(0, 26, -28.5), gold), "TRAMPOLINE   HALL", ink)
	p("Rail", v(65, 1, 1), v(0, 14, 26.5), mint)
	for _, s in { -1, 1 } do
		p("Fin", v(3, 29, 3), v(s * 31, 19, -29), gold)
		p("Pad", v(3, 5, 42), v(s * 31, 3.5, 1), red, true)
	end
	launchPad(p, -20, 10, mint)
	launchPad(p, 0, 20, gold)
	launchPad(p, 20, 15, red)
end

return function(parent: Instance)
	gym(parent)
	clinic(parent)
end
