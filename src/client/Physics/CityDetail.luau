--!strict
-- Keep the nearby character shadows. Trim distant moving meshes only under sustained load.
local Run = game:GetService("RunService")

-- At street level the skyline hides most of the volumetric layer. Keep the skybox,
-- and fade the layer back in for sky views even on a GPU-bound client.
local function cloudControl()
	local owned: Clouds? = nil
	local cover, amount = 0, 1
	local lookingDown = false
	return function(dt: number, overloaded: boolean)
		if not overloaded and not owned then return end
		local camera = workspace.CurrentCamera
		if not camera then return end
		local pitch = camera.CFrame.LookVector.Y
		if pitch < -0.05 then lookingDown = true elseif pitch > 0.05 then lookingDown = false end
		local reduce = overloaded and lookingDown
		local clouds = owned
		if clouds and not clouds.Parent then
			owned, amount = nil, 1
			return
		end
		if not clouds then
			if not reduce then return end
			local layer = workspace.Terrain:FindFirstChild("CityAfternoonClouds")
			if not layer or not layer:IsA("Clouds") or not layer.Enabled then return end
			clouds, owned, cover = layer, layer, layer.Cover
		end
		if reduce and amount == 0 then return end
		amount = math.clamp(amount + math.min(dt, 0.1) * (if reduce then -0.6 else 1.5), 0, 1)
		clouds.Cover = cover * amount
		clouds.Enabled = amount > 0
		if amount == 1 then owned = nil end
	end
end

return function(onChanged: (boolean) -> ())
	local updateClouds = cloudControl()
	local hidden: {[Model]: {BasePart}} = {}
	local elapsed, frames, slow, fast = 0,0,0,0
	local limited = false
	local lighting = game:GetService("Lighting")
	local stats = game:GetService("Stats")
	local critical, recovered, gpu = 0,0,0
	local suspended = false
	local function restore(actor: Model, parts: {BasePart})
		for _,part in parts do
			if part.Parent then part.CastShadow = true end
		end
		hidden[actor] = nil
	end
	Run.RenderStepped:Connect(function(dt)
		updateClouds(dt, suspended)
		elapsed += math.min(dt,.12)
		frames += 1
		gpu += stats.RenderGPUFrameTime
		if elapsed < 1 then return end
		local fps = frames/elapsed
		local gpuTime = gpu/frames
		elapsed,frames,gpu = 0,0,0
		-- Avoid reacting to map loads or short physics spikes. Use a wide recovery margin.
		critical = if limited and fps < 28 and gpuTime > .020 then critical+1 else 0
		recovered = if fps > 48 and gpuTime > .002 and gpuTime < .017 then recovered+1 else 0
		if critical >= 6 and lighting.GlobalShadows and not suspended then
			lighting.GlobalShadows = false
			suspended = true
		elseif suspended and recovered >= 15 then
			lighting.GlobalShadows = true
			suspended = false
		end
		slow = if fps < 45 then slow+1 else 0
		fast = if fps > 55 then fast+1 else 0
		if not limited and slow >= 3 then
			limited = true
			onChanged(true)
		elseif limited and fast >= 10 then
			limited = false
			onChanged(false)
		end
		local cam = workspace.CurrentCamera
		local folder = workspace:FindFirstChild("Dummies")
		if not cam or not folder then return end
		local pos = cam.CFrame.Position
		for actor,parts in hidden do
			if actor.Parent ~= folder or not limited or (actor:GetPivot().Position-pos).Magnitude < 75 then
				restore(actor,parts)
			end
		end
		if not limited then return end
		for _,actor in folder:GetChildren() do
			if actor:IsA("Model") and not hidden[actor] and (actor:GetPivot().Position-pos).Magnitude > 100 then
				local parts = {}
				for _,part in actor:GetChildren() do
					if part:IsA("MeshPart") and part.CastShadow then
						table.insert(parts,part)
						part.CastShadow = false
					end
				end
				hidden[actor] = parts
			end
		end
	end)
end
