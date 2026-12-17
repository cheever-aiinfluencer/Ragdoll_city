--!strict
-- Choose the two nearest pursuit units locally. Roblox handles source-relative Doppler.
local Debris = game:GetService("Debris")
local Run = game:GetService("RunService")
local function create(root: BasePart, group: SoundGroup, horn: boolean): Sound
	local sound = Instance.new("Sound")
	sound.Name = if horn then "TrafficHorn" else "PursuitSiren"
	sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	sound.Volume = if horn then 0.42 else 0.32
	sound.Looped = not horn
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance, sound.RollOffMaxDistance = 12, 110
	sound.SoundGroup, sound.Parent = group, root
	sound.PlaybackSpeed = if horn then 0.52 else 1.18
	sound:Play()
	return sound
end
return function(group: SoundGroup)
	local active: { [BasePart]: Sound } = {}
	local lastHorn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local elapsed = 0
	Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.15 then
			return
		end
		elapsed = 0
		local folder = workspace:FindFirstChild("Vehicles")
		local cam = workspace.CurrentCamera
		local candidates: { BasePart } = {}
		local now = workspace:GetServerTimeNow()
		if folder and cam then
			local origin = cam.CFrame.Position
			for _, car in folder:GetChildren() do
				if not car:IsA("Model") or not car.PrimaryPart then
					continue
				end
				local root = car.PrimaryPart
				if (root.Position - origin).Magnitude > 110 then
					continue
				end
				if car:GetAttribute("SirenActive") then
					table.insert(candidates, root)
				end
				local at = car:GetAttribute("HornAt")
				if at and now - at < 0.6 and lastHorn[car] ~= at then
					lastHorn[car] = at
					Debris:AddItem(create(root, group, true), 0.55)
				end
			end
			table.sort(candidates, function(a, b)
				return (a.Position - origin).Magnitude < (b.Position - origin).Magnitude
			end)
		end
		for root, sound in active do
			if (root ~= candidates[1] and root ~= candidates[2]) or not sound.Parent then
				sound:Destroy()
				active[root] = nil
			end
		end
		for i = 1, math.min(2, #candidates) do
			local root = candidates[i]
			local sound = active[root] or create(root, group, false)
			active[root] = sound
			sound.PlaybackSpeed = 1.14 + 0.31 * math.sin(now * 5.5 + i)
		end
	end)
end
