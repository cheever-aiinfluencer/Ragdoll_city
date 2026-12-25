--!strict
local TweenService = game:GetService("TweenService")
local Fx = require(script.Parent.CombatFxBudget)
local Ground = require(script.Parent.CombatGroundFx)
local Spiral = require(script.Parent.CombatSpirals)
local View = require(script.Parent.PresentationView)
local AnimeVfxPrimitives = {
	SpawnGroundCrater = Ground.SpawnGroundCrater,
	SpawnForceFieldBlowout = Ground.SpawnForceFieldBlowout,
	SpawnSpiralRibbons = Spiral.SpawnSpiralRibbons,
	IsOnGround = Spiral.IsOnGround,
}

-- True curved glowing anime Crescent Slash Arc built from dual layered curved Beams sweeping across 130 degrees.
function AnimeVfxPrimitives.SpawnCrescentSlash(cf: CFrame, radius: number, c1: Color3, c2: Color3, dur: number, reduced: boolean)
	if not Fx.space(6) then return end
	local hub = Fx.part("CrescentHub", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), cf, Enum.Material.Neon, c1, 1, dur + 0.06)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(-radius * 0.72, 0, -radius * 0.35), Vector3.new(radius * 0.72, 0, -radius * 0.35)
	Fx.keep(a0, dur + 0.06); Fx.keep(a1, dur + 0.06)
	a0.Parent, a1.Parent = hub, hub

	Fx.beam(hub, a0, a1, c1, c2, 1.35, 1.35, -radius * 0.92, -radius * 0.92, 18, false, "CrescentSlash", nil, dur + 0.06)
	if not reduced then
		Fx.light(hub, c1, 3.2, radius * 2.4, dur)
	end

	local startCF = cf * CFrame.Angles(0, math.rad(-52), 0)
	local endCF = cf * CFrame.Angles(0, math.rad(68), 0) * CFrame.new(0, 0, -radius * 0.35)
	hub.CFrame = startCF
	TweenService:Create(hub, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = endCF }):Play()
end

-- Sharp radial anime hit-spark needles + core star flash.
function AnimeVfxPrimitives.SpawnRadialSparks(pos: Vector3, c1: Color3, c2: Color3, count: number, spread: number, reduced: boolean)
	if not Fx.space(1) then return end
	local core = Fx.part("ImpactStar", Enum.PartType.Ball, Vector3.new(1.1, 1.1, 1.1), CFrame.new(pos), Enum.Material.Neon, Color3.new(1, 1, 1), 0.05, 0.24)
	Fx.light(core, c1, 4.0, spread * 1.8, 0.22)
	TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(spread * 0.55, spread * 0.55, spread * 0.55), Transparency = 1 }):Play()
	if reduced then return end
	local n = math.clamp(count, 4, 12)
	for i = 1, n do
		if not Fx.space(4) then break end
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.35) * 0.9, math.random() - 0.5).Unit
		local needle = Fx.part("ImpactNeedle", Enum.PartType.Block, Vector3.new(0.14, 0.14, 1.6), CFrame.lookAt(pos + dir * 0.6, pos + dir * 3), Enum.Material.Neon, if i % 2 == 0 then c1 else c2, 0.05, 0.38)
		TweenService:Create(needle, TweenInfo.new(0.24 + math.random() * 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(pos + dir * (spread * (0.65 + math.random() * 0.5)), pos + dir * (spread * 1.8)),
			Size = Vector3.new(0.04, 0.04, 3.8),
			Transparency = 1,
		}):Play()
	end
end

-- Jagged crackling anime lightning arc between two world points (hands -> ragdoll, uppercut surge, KO shock).
function AnimeVfxPrimitives.SpawnLightningArc(p0: Vector3, p1: Vector3, col: Color3, dur: number, jitter: number?)
	local segs = 5
	if not Fx.space(segs + 3) then return end
	local jit = jitter or 1.4
	local pts: { Vector3 } = { p0 }
	for i = 1, segs - 1 do
		local t = i / segs
		local base = p0:Lerp(p1, t)
		pts[i + 1] = base + Vector3.new((math.random() - 0.5) * jit * 2, (math.random() - 0.5) * jit * 1.6, (math.random() - 0.5) * jit * 2)
	end
	pts[segs + 1] = p1
	for i = 1, segs do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		if len < 0.05 then continue end
		local bolt = Fx.part("LightningSeg", Enum.PartType.Block, Vector3.new(0.16, 0.16, len), CFrame.lookAt((a + b) * 0.5, b), Enum.Material.Neon, col:Lerp(Color3.new(1, 1, 1), 0.35), 0.04, dur + 0.05)
		TweenService:Create(bolt, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.03, 0.03, len), Transparency = 1 }):Play()
	end
end

-- Six silhouettes per pose, sampled without cloning rigs, accessories or joints.
local limbs = {
	{ "RightUpperArm", "RightHand" }, { "LeftUpperArm", "LeftHand" },
	{ "RightUpperLeg", "RightFoot" }, { "LeftUpperLeg", "LeftFoot" },
}
local function snapshot(actor: Model, offset: Vector3, tint: Color3, alpha: number)
	local torso, head = actor:FindFirstChild("UpperTorso"), actor:FindFirstChild("Head")
	if not (torso and torso:IsA("BasePart") and head and head:IsA("BasePart") and Fx.space(6)) then return end
	local function stamp(cf: CFrame, size: Vector3, shape: Enum.PartType)
		local ghost = Fx.part("DashEcho", shape, size, cf + offset, Enum.Material.Neon, tint, alpha, 0.2)
		TweenService:Create(ghost, TweenInfo.new(0.17, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
	end
	stamp(torso.CFrame * CFrame.new(0, -0.25, 0), torso.Size * Vector3.new(0.94, 1.4, 0.9), Enum.PartType.Block)
	stamp(head.CFrame, head.Size * 0.92, Enum.PartType.Ball)
	for _, names in limbs do
		local a, b = actor:FindFirstChild(names[1]), actor:FindFirstChild(names[2])
		if a and a:IsA("BasePart") and b and b:IsA("BasePart") then
			local top = a.Position + a.CFrame.UpVector * a.Size.Y * 0.42
			local len = (top - b.Position).Magnitude
			if len > 0.1 and len < 6 then
				local axis = (b.Position - top).Unit
				local up = if math.abs(axis.Y) < 0.98 then Vector3.yAxis else Vector3.xAxis
				stamp(CFrame.lookAt((top + b.Position) * 0.5, b.Position, up),
					Vector3.new(a.Size.X * 0.8, a.Size.Z * 0.8, len), Enum.PartType.Block)
			end
		end
	end
end

function AnimeVfxPrimitives.dash(actor: Model, origin: Vector3, dir: Vector3, tint: Color3)
	local root = actor:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart") and View.allowMotion(true)) then return end
	local started = os.clock()
	for i = 1, 3 do
		local function sample()
			if not actor.Parent or not root.Parent or actor:GetAttribute("IsRagdolled") or not View.allowMotion(true) then return end
			if os.clock() - started > 0.24 or (root.Position - origin).Magnitude > 18 then return end
			-- Space the echoes along the observed path even when replication arrives in one frame.
			local path = root.Position - origin
			local point = origin + path * ((i - 1) * 0.5) - dir * (0.55 + (3 - i) * 0.45)
			snapshot(actor, point - root.Position, tint, 0.59 + i * 0.045)
		end
		if i == 1 then sample() else task.delay((i - 1) * 0.06, sample) end
	end
end

-- A world-sized, occluded outline leaves the center open even when viewed head-on.
-- One Debris-owned hub contains all the short, tapered rays and the optional ring.
local flashes = 0
local center = Vector2.new(0.5, 0.5)
function AnimeVfxPrimitives.contact(pos: Vector3, col: Color3, accent: Color3, diameter: number,
	rays: number, ring: boolean, reduced: boolean): Part?
	if flashes >= 6 or not Fx.space(1) then return nil end
	local hub = Fx.part("CombatContact", Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(pos), Enum.Material.Neon, col, 1, 0.46)
	flashes += 1
	hub.Destroying:Once(function() flashes -= 1 end)
	local ui = Instance.new("BillboardGui")
	ui.Size, ui.LightInfluence, ui.MaxDistance = UDim2.fromScale(diameter, diameter), 0, 100
	ui.Parent = hub
	local function mark(color: Color3, size: UDim2): Frame
		local frame = Instance.new("Frame")
		frame.BorderSizePixel, frame.BackgroundColor3, frame.AnchorPoint = 0, color, center
		frame.Position, frame.Size, frame.Parent = UDim2.fromScale(0.5, 0.5), size, ui
		return frame
	end
	local fade = TweenInfo.new(if reduced then 0.14 else 0.2, Enum.EasingStyle.Quad)
	if ring then
		local halo = mark(col, UDim2.fromScale(0.24, 0.24))
		halo.BackgroundTransparency = 1
		local corners = Instance.new("UICorner")
		corners.CornerRadius, corners.Parent = UDim.new(0.5, 0), halo
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness, stroke.Transparency, stroke.Parent = col, if reduced then 1 else 3, if reduced then 0.48 else 0, halo
		if not reduced then TweenService:Create(halo, fade, { Size = UDim2.fromScale(0.84, 0.84) }):Play() end
		TweenService:Create(stroke, fade, { Transparency = 1, Thickness = 0.5 }):Play()
	end
	local count = if reduced then (if ring then 0 else 3) else math.clamp(rays, 0, 10)
	for i = 1, count do
		local angle = i * 2 * math.pi / count + 0.28
		local axis = Vector2.new(math.cos(angle), math.sin(angle))
		local ray = mark(if i % 2 == 0 then col else accent, UDim2.fromScale(if reduced then 0.11 else 0.22, 0.025))
		local start, finish = center + axis * 0.13, center + axis * (if i % 2 == 0 then 0.43 else 0.34)
		ray.Rotation, ray.Position = math.deg(angle), UDim2.fromScale(start.X, start.Y)
		ray.BackgroundTransparency = if reduced then 0.5 else 0
		TweenService:Create(ray, fade, {
			Position = if reduced then ray.Position else UDim2.fromScale(finish.X, finish.Y),
			Size = UDim2.fromScale(0.045, 0.008), BackgroundTransparency = 1,
		}):Play()
	end
	return hub
end

return AnimeVfxPrimitives
