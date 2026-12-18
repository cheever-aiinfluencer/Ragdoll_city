--!strict
-- Keep the nearby character shadows. Trim distant moving meshes only under sustained load.
local Run = game:GetService("RunService")
return function(onChanged: (boolean) -> ())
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
