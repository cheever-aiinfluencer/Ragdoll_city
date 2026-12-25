--!strict
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Fx = require(script.Parent.CombatFxBudget)
local Ground = {}

-- Expanding layered ForceField shock dome blowout for Quake slams & heavy ragdoll impacts.
function Ground.SpawnForceFieldBlowout(pos: Vector3, maxRadius: number, c1: Color3, c2: Color3, dur: number, reduced: boolean)
	if not Fx.space(if reduced then 1 else 3) then return end
	local d = math.max(0.22, dur)
	local targetD = math.clamp(maxRadius * 2.1, 12, 48)
	local outer = Fx.part("QuakeForceField", Enum.PartType.Ball, Vector3.new(2.8, 2.8, 2.8), CFrame.new(pos), Enum.Material.ForceField, c1, 0.06, d + 0.08)
	Fx.light(outer, c1, 5.5, targetD * 1.15, d * 0.75)
	TweenService:Create(outer, TweenInfo.new(d, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetD, targetD, targetD),
		Transparency = 1,
	}):Play()
	if reduced then return end

	-- Secondary inner white-gold ForceField pressure wave + crisp equatorial ring
	local inner = Fx.part("QuakeForceFieldCore", Enum.PartType.Ball, Vector3.new(1.8, 1.8, 1.8), CFrame.new(pos), Enum.Material.ForceField, c2:Lerp(Color3.new(1, 1, 1), 0.42), 0.14, d + 0.05)
	TweenService:Create(inner, TweenInfo.new(d * 0.82, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetD * 0.74, targetD * 0.74, targetD * 0.74),
		Transparency = 1,
	}):Play()

	local eq = Fx.part("QuakeForceRing", Enum.PartType.Cylinder, Vector3.new(0.32, 3.2, 3.2), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Neon, c2, 0.2, d + 0.05)
	TweenService:Create(eq, TweenInfo.new(d * 0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, targetD * 1.06, targetD * 1.06),
		Transparency = 1,
	}):Play()
end

-- Raycasts downward to snap ground effects flush to the actual street/sidewalk/floor surface.
function Ground.SnapToGround(pos: Vector3): (Vector3, Color3, Enum.Material)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = {}
	local dFolder = Workspace:FindFirstChild("Dummies")
	if dFolder then table.insert(excl, dFolder) end
	rp.FilterDescendantsInstances = excl
	local hit = Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -18, 0), rp)
	if hit and hit.Instance:IsA("BasePart") then
		return hit.Position + Vector3.new(0, 0.08, 0), hit.Instance.Color, hit.Instance.Material
	end
	return pos - Vector3.new(0, 2.4, 0), Color3.fromRGB(58, 62, 70), Enum.Material.Concrete
end

-- Layered impact crater: scorched disc, glowing fissure ring, upturned angled crater rocks, flying rubble & low rolling dust.
function Ground.SpawnGroundCrater(pos: Vector3, radius: number, glowCol: Color3, accentCol: Color3, rockCount: number, reduced: boolean)
	if not Fx.space(2) then return end
	local gPos, surfCol, surfMat = Ground.SnapToGround(pos)
	local rockMat = if surfMat == Enum.Material.Grass then Enum.Material.Slate else Enum.Material.Concrete
	local darkCol = surfCol:Lerp(Color3.fromRGB(22, 24, 28), 0.45)

	-- Inner glowing energy fissure disc + dark crater shadow ring
	local scorch = Fx.part("CraterScorch", Enum.PartType.Cylinder, Vector3.new(0.14, radius * 0.9, radius * 0.9), CFrame.new(gPos) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.SmoothPlastic, Color3.fromRGB(18, 20, 24), 0.25, 2.1)
	TweenService:Create(scorch, TweenInfo.new(2.0, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()

	local fissure = Fx.part("CraterFissure", Enum.PartType.Cylinder, Vector3.new(0.18, 2, 2), CFrame.new(gPos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Neon, glowCol, 0.08, 0.5)
	Fx.light(fissure, glowCol, 4.5, radius * 2.2, 0.35)
	TweenService:Create(fissure, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.12, radius * 1.45, radius * 1.45), Transparency = 1 }):Play()

	-- Rolling low ground dust cloud (lingers longer than fast energy flash for mass/weight)
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(accentCol:Lerp(Color3.fromRGB(220, 215, 205), 0.72), Color3.fromRGB(90, 92, 98))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.5, 3.6), NumberSequenceKeypoint.new(1, 5.2) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime, dust.Speed, dust.Drag, dust.Rate = NumberRange.new(0.55, 1.05), NumberRange.new(10, 24), 4.2, 0
	dust.SpreadAngle, dust.RotSpeed, dust.Parent = Vector2.new(82, 82), NumberRange.new(-120, 120), scorch
	dust:Emit(if reduced then 6 else 18)

	if reduced then return end
	local count = math.clamp(rockCount, 5, 12)
	local ringR = math.clamp(radius * 0.48, 3.2, 10.5)
	for i = 1, count do
		if not Fx.space(4) then break end
		local ang = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.25
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local sz = Vector3.new(1.2 + math.random() * 1.3, 0.7 + math.random() * 0.9, 1.4 + math.random() * 1.4)
		local rPos = gPos + dir * (ringR + (math.random() - 0.5) * 1.2)
		local finalCF = CFrame.lookAt(rPos + Vector3.new(0, sz.Y * 0.28, 0), gPos + Vector3.new(0, 2.2, 0)) * CFrame.Angles(math.rad(-26 - math.random() * 18), 0, math.rad((math.random() - 0.5) * 16))
		local startCF = finalCF * CFrame.new(0, -1.3, 0)
		local rock = Fx.part("CraterRock", Enum.PartType.Block, sz, startCF, rockMat, darkCol, 0, 2.25)
		TweenService:Create(rock, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = finalCF }):Play()
		task.delay(1.35 + math.random() * 0.4, function()
			if rock.Parent then
				TweenService:Create(rock, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = startCF, Transparency = 1 }):Play()
			end
		end)
	end

	-- 6 spinning flying rubble chunks arcing outward
	for _ = 1, 6 do
		if not Fx.space(4) then break end
		local chunk = Fx.part("FlyRubble", Enum.PartType.Block, Vector3.new(0.55, 0.45, 0.65) * (0.7 + math.random() * 0.7), CFrame.new(gPos + Vector3.new(0, 0.6, 0)), rockMat, darkCol, 0, 1.4)
		chunk.Anchored = false
		chunk.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 34, 18 + math.random() * 20, (math.random() - 0.5) * 34)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
	end
end

return Ground
