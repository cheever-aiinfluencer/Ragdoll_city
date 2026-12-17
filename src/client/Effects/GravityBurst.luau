--!strict
-- Visuals only. WeaponCombatHelper owns the hit, pull and detonation.
local Debris = game:GetService("Debris")
local Run = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local View = require(script.Parent.Parent.Physics.PresentationView)
local limits = require(game.ReplicatedStorage.Shared.GameConfig).Limits
local Burst = {}
local holes: { Folder } = {}
local slams: { Folder } = {}
local violet, lilac = Color3.fromRGB(144, 45, 255), Color3.fromRGB(255, 184, 255)
local gold = Color3.fromRGB(255, 148, 36)

local function group(queue: { Folder }, name: string, duration: number): Folder
	if #queue >= 2 then
		local oldest = table.remove(queue, 1)
		if oldest then oldest:Destroy() end
	end
	local root = Instance.new("Folder")
	root.Name, root.Parent = name, workspace
	table.insert(queue, root)
	root.Destroying:Once(function()
		local i = table.find(queue, root)
		if i then table.remove(queue, i) end
	end)
	Debris:AddItem(root, math.min(duration, limits.DebrisLifetimeSec))
	return root
end

local function solid(root: Folder, shard: boolean, cf: CFrame): BasePart
	local obj: BasePart = if shard then Instance.new("CornerWedgePart") else Instance.new("Part")
	obj.Anchored, obj.CastShadow, obj.CanCollide, obj.CanTouch, obj.CanQuery = true, false, false, false, false
	obj.Size, obj.CFrame, obj.Transparency = Vector3.one * 0.1, cf, 1
	obj.Parent = root
	return obj
end

-- Four cubic arcs with tangent handles form a hollow orbit. Taper gives it a leading edge.
local function orbit(root: Folder, cf: CFrame, radius: number, width: number, color: Color3, endColor: Color3)
	local pivot = solid(root, false, cf)
	local points: { Attachment } = {}
	for i = 1, 4 do
		local point = Instance.new("Attachment")
		point.CFrame = CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0, radius)
		point.Parent = pivot
		points[i] = point
	end
	for i = 1, 4 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = points[i], points[i % 4 + 1]
		beam.CurveSize0, beam.CurveSize1 = 0.552285 * radius, 0.552285 * radius
		beam.Width0, beam.Width1 = width * i / 4, width * (i + 1) / 4
		beam.FaceCamera, beam.Segments, beam.LightEmission, beam.LightInfluence = true, 10, 0.45, 0
		beam.Color = ColorSequence.new(color:Lerp(endColor, (i-1)/4), color:Lerp(endColor, i/4))
		beam.Transparency, beam.Parent = NumberSequence.new(0.08), pivot
	end
	return pivot
end

local function singularity(pos: Vector3, motion: boolean)
	local root = group(holes, "GravityOrbits", 3.2)
	local center = CFrame.new(pos)
	local core = solid(root, false, center) :: Part
	core.Shape, core.Size, core.Color = Enum.PartType.Ball, Vector3.one * 4.24, Color3.fromRGB(7, 3, 16)
	core.Transparency, core.Material = 0, Enum.Material.Neon
	local rim = Instance.new("Highlight")
	rim.DepthMode, rim.FillTransparency, rim.OutlineColor = Enum.HighlightDepthMode.Occluded, 1, lilac
	rim.Adornee, rim.Parent = core, core
	local tilt = center * CFrame.Angles(0.28, 0, -0.37)
	local outer = orbit(root, tilt, 5.15, 0.17, violet, lilac)
	local inner = orbit(root, tilt, 3.55, 0.58, violet, lilac)
	local polar = orbit(root, center * CFrame.Angles(1.32, 0, 0.38), 2.8, 0.13, lilac, violet)
	if not motion then return end
	local start = os.clock()
	local update = Run.Heartbeat:Connect(function()
		local t = os.clock() - start
		if not root.Parent then return end
		if not View.allowMotion(true) then return end
		local twist = t * 2.6 + math.max(t - 2.65, 0)^2 * 9
		local axis = tilt * CFrame.Angles(0.14 * math.sin(t*3), 0, 0)
		outer.CFrame = axis * CFrame.Angles(0, twist, 0)
		inner.CFrame = axis * CFrame.Angles(0, twist*1.85, 0)
		polar.CFrame = center * CFrame.Angles(1.32, 0, 0.38) * CFrame.Angles(0, -twist, 0)
	end)
	root.Destroying:Once(function() update:Disconnect() end)
end

local function slam(pos: Vector3, dir: Vector3, motion: boolean)
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local forward = Vector3.new(dir.X, 0, dir.Z)
	if forward.Magnitude < 0.01 then forward = -Vector3.zAxis end
	local face = CFrame.lookAlong(pos, forward.Unit)
	local function ground(p: Vector3)
		local result = workspace:Raycast(p + Vector3.yAxis * 2, -Vector3.yAxis * 11, params)
		if result and result.Instance.Anchored and result.Normal.Y > 0.8 then return result.Position end
		return nil
	end
	local contact = ground(pos)
	if not contact then return end
	local root = group(slams, "EarthBreak", 1.1)
	local pulse = orbit(root, CFrame.new(contact + Vector3.yAxis * 0.13), 3.2, 0.18, gold, Color3.new(1, 0.9, 0.5))
	Debris:AddItem(pulse, 0.3)
	-- Two concurrent slams and two holes stay under the shared 40-part cap.
	local count = math.min(if motion then 6 else 3, math.floor((limits.MaxDebrisParts - 10) / 4))
	for i = 1, count do
		local side = if i % 2 == 0 then 1 else -1
		local row = math.floor((i-1)/2)
		local floor = ground(face:PointToWorldSpace(Vector3.new(side * (1 + row*0.62), 0, 2 - row*2)))
		if not floor or math.abs(floor.Y - contact.Y) > 1.5 then continue end
		local h = if motion then 2.4 + row*0.95 else 1.35
		local axis = CFrame.new(floor) * face.Rotation * CFrame.Angles(-0.28, side*0.42, -side*0.28)
		for layer = 1, 2 do
			local stone = layer == 1
			local base = axis * CFrame.new(0, -1, if stone then 0 else 0.08)
			local shard = solid(root, true, base)
			shard.Color = if stone then Color3.fromRGB(70 + 9*i, 57 + 7*i, 58 + 5*i) else gold
			shard.Material = if stone then Enum.Material.Slate else Enum.Material.Neon
			local size = if stone then Vector3.new(1.65, h, 1.55) else Vector3.new(1.81, h*0.78, 1.65)
			local peak = axis * CFrame.new(0, size.Y * 0.38, if stone then 0 else 0.08)
			task.delay(if motion then row * 0.065 else 0, function()
				if not shard.Parent then return end
				shard.Transparency = 0
				if motion then
					Tween:Create(shard, TweenInfo.new(0.16, Enum.EasingStyle.Back), {Size=size, CFrame=peak}):Play()
				else
					shard.Size, shard.CFrame = size, peak
				end
				task.delay(0.41, function()
					if not shard.Parent then return end
					Tween:Create(shard, TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{Transparency=1, CFrame=if motion then base else peak}):Play()
				end)
			end)
		end
	end
end

function Burst.play(kind: string, pos: Vector3, dir: Vector3?, extra: any?): boolean
	local hole = kind == "BlackHoleSpawn"
	if not hole and not (kind == "MeleeSwing" and extra == "Sledgehammer") then return false end
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - pos).Magnitude > 160 then return true end
	if hole then singularity(pos, View.allowMotion(true)) else slam(pos, dir or -Vector3.zAxis, View.allowMotion(true)) end
	return true
end

return Burst
