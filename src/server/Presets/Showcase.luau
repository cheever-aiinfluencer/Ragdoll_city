-- Player slots are read only. The public copy never occupies a personal build slot.
local Players = game:GetService("Players")
local limits = require(game.ReplicatedStorage.Shared.GameConfig).Limits
local factory = require(script.Parent.Parent.Contraptions.TrapPartFactory)
local runner = require(script.Parent.Parent.Contraptions.TrapPhysicsRunner)
local cyan, ink = Color3.fromRGB(80, 247, 233), Color3.fromRGB(25, 33, 57)
local gold = Color3.fromRGB(255, 205, 54)
local origin = Vector3.new(226, 0.6, 396)

local function block(parent, name, position, size, color, light)
	local p = Instance.new("Part")
	p.Name, p.Position, p.Size, p.Color = name, position, size, color
	p.Anchored, p.CastShadow, p.CanCollide = true, false, not light
	p.Material = if light then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function sign(part, text, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.MaxDistance = Enum.NormalId.Front, Vector2.new(900, 180), 170
	gui.LightInfluence, gui.Parent = 0, part
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.Font = 1, Enum.Font.GothamBlack
	label.TextColor3, label.TextScaled, label.Text = color, true, text
	label.Size, label.Position, label.Parent = UDim2.fromScale(0.94, 0.87), UDim2.fromScale(0.03, 0.06), gui
	return label
end

local function project(folder, parts)
	local x1, x2, z1, z2, y1 = math.huge, -math.huge, math.huge, -math.huge, math.huge
	for _, item in parts do
		x1, x2 = math.min(x1, item.OffsetX), math.max(x2, item.OffsetX)
		z1, z2 = math.min(z1, item.OffsetZ), math.max(z2, item.OffsetZ)
		y1 = math.min(y1, item.OffsetY)
	end
	local scale = math.min(1, 72 / math.max(1, x2 - x1), 40 / math.max(1, z2 - z1))
	local last = {}
	for i, item in parts do
		local pos = origin
			+ Vector3.new(
				(item.OffsetX - (x1 + x2) / 2) * scale,
				item.OffsetY - y1,
				(item.OffsetZ - (z1 + z2) / 2) * scale
			)
		local model = factory.BuildTrap(item.PartId, pos, item.YawDeg, 0, "Showcase_" .. i)
		model.Parent = folder
		runner.Register(model)
		-- The normal runner targets cars and dummies. Give walkers a non-damaging ride too.
		local pad = model:FindFirstChild("Pad") or model.PrimaryPart
		local id = item.PartId
		if pad and (id == "SpringLauncher" or id == "ConveyorBelt" or id == "IndustrialFan") then
			pad.Touched:Connect(function(hit)
				local char = hit.Parent
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local root = hum and hum.RootPart
				if not root or hum.Health <= 0 or hum.SeatPart or not Players:GetPlayerFromCharacter(char) then
					return
				end
				if (root.Position - pad.Position).Magnitude > 10 or (last[root] or 0) > os.clock() then
					return
				end
				last[root] = os.clock() + 0.45
				local boost = if id == "SpringLauncher"
					then Vector3.new(0, 80, 0)
					else pad.CFrame.LookVector * 45 + Vector3.new(0, 12, 0)
				root:ApplyImpulse((boost - root.AssemblyLinearVelocity) * root.AssemblyMass)
			end)
		end
	end
end

return function(cache, profiles, toast)
	require(script.Parent.Prestige)(profiles)
	local plaza = Instance.new("Model")
	plaza.Name, plaza.Parent = "StuntShowcase", workspace
	block(plaza, "Access", Vector3.new(223, 0.1, 347), Vector3.new(96, 0.2, 24), Color3.fromRGB(64, 69, 83))
	block(plaza, "Deck", Vector3.new(226, 0.3, 393), Vector3.new(92, 0.6, 68), Color3.fromRGB(64, 76, 101))
	for _, x in { 181, 271 } do
		block(plaza, "Edge", Vector3.new(x, 0.78, 393), Vector3.new(0.5, 0.1, 66), cyan, true)
	end
	for _, x in { 206, 246 } do
		block(plaza, "Support", Vector3.new(x, 8, 363), Vector3.new(1, 16, 1), ink)
	end
	local board = block(plaza, "Marquee", Vector3.new(226, 15, 363), Vector3.new(44, 8, 1.5), ink)
	local idle = "STUNT SHOWCASE\nPick a slot   •   3 min ride"
	local title = sign(board, idle, cyan)
	block(plaza, "Lip", Vector3.new(226, 11, 362), Vector3.new(44, 0.35, 0.5), gold, true)
	local prompts = {}
	local busy = false
	for slot = 1, limits.MaxPresetSlots do
		local station =
			block(plaza, "Slot" .. slot, Vector3.new(226 + (slot - 3) * 8, 2, 363), Vector3.new(4, 2.8, 2.5), ink)
		local number = sign(station, tostring(slot), gold)
		number.Parent.CanvasSize = Vector2.new(150, 105)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Project slot " .. slot, "Stunt Showcase"
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0.6, 7, false
		prompt.Parent = station
		table.insert(prompts, prompt)
		prompt.Triggered:Connect(function(player)
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if busy or not hum or not hum.RootPart or hum.Health <= 0 or hum.SeatPart then
				return
			end
			if (hum.RootPart.Position - station.Position).Magnitude > 9 then
				return
			end
			local preset = cache[player] and cache[player][slot]
			if not preset or #preset.Parts == 0 or #preset.Parts > limits.MaxContraptionParts then
				toast(player, "Save a build to slot " .. slot .. " first", "Info")
				return
			end
			busy = true
			for _, p in prompts do
				p.Enabled = false
			end
			local folder = Instance.new("Folder")
			folder.Name, folder.Parent = "Projection", plaza
			local ok, err = pcall(project, folder, preset.Parts)
			if ok then
				local expires = workspace:GetServerTimeNow() + 180
				folder:SetAttribute("ExpiresAt", expires)
				repeat
					local t = math.max(0, math.ceil(expires - workspace:GetServerTimeNow()))
					title.Text = string.format(
						"STUNT SHOWCASE\n%s   •   #%d   •   %d:%02d",
						player.DisplayName,
						slot,
						math.floor(t / 60),
						t % 60
					)
					task.wait(1)
				until workspace:GetServerTimeNow() >= expires
			else
				warn("[Showcase]", err)
			end
			for _, model in folder:GetChildren() do
				runner.Unregister(model)
			end
			folder:Destroy()
			title.Text, busy = idle, false
			for _, p in prompts do
				p.Enabled = true
			end
		end)
	end
end
