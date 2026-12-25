--!strict
-- All combat parts, trails, beams and attachments share a single live instance budget.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Limits = require(game:GetService("ReplicatedStorage").Shared.GameConfig).Limits
local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local Fx = {}
local live = 0

function Fx.space(cost: number): boolean
	return live + cost <= Limits.MaxDebrisParts
end

-- Callers check space for an entire group before creating it, without yielding.
function Fx.keep(inst: Instance, lifetime: number)
	live += 1
	inst.Destroying:Once(function() live -= 1 end)
	Debris:AddItem(inst, lifetime)
end

function Fx.part(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, mat: Enum.Material, col: Color3, trans: number, lifetime: number): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.CFrame = name, shape, size, cf
	p.Material, p.Color, p.Transparency = mat, col, trans
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	Fx.keep(p, lifetime)
	p.Parent = Workspace
	return p
end

function Fx.light(parent: BasePart, col: Color3, brightness: number, range: number, dur: number)
	local lt = Instance.new("PointLight")
	lt.Color, lt.Brightness, lt.Range, lt.Shadows, lt.Parent = col, brightness, range, false, parent
	TweenService:Create(lt, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	Debris:AddItem(lt, dur + 0.05)
end

function Fx.trail(part: BasePart, c1: Color3, c2: Color3, dur: number, halfH: number, lifetime: number, owned: { Instance }?)
	if not Fx.space(3) then return end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, halfH, 0), Vector3.new(0, -halfH, 0)
	local tr = Instance.new("Trail")
	tr.Name, tr.Attachment0, tr.Attachment1 = "CombatTrail", a0, a1
	tr.Lifetime, tr.LightEmission, tr.FaceCamera, tr.MinLength = lifetime, 0.9, true, 0.06
	tr.Color, tr.Transparency = ColorSequence.new(c1, c2), NumberSequence.new(0.12, 1)
	tr.WidthScale = NumberSequence.new(1.12, 0.05)
	Fx.keep(a0, dur + lifetime + 0.06)
	Fx.keep(a1, dur + lifetime + 0.06)
	Fx.keep(tr, dur + lifetime + 0.04)
	if owned then
		table.insert(owned, a0)
		table.insert(owned, a1)
		table.insert(owned, tr)
	end
	a0.Parent, a1.Parent, tr.Parent = part, part, part
	task.delay(dur, function() if tr.Parent then tr.Enabled = false end end)
end

local INK_BLACK = Color3.fromRGB(10, 12, 18)
-- Builds a sleek 3-layer translucent cel-shaded ribbon: crisp black ink outline, airy neon fill, subtle white core.
function Fx.beam(
	parent: Instance, a0: Attachment, a1: Attachment, c1: Color3, c2: Color3,
	w0: number, w1: number, curve0: number, curve1: number, segs: number, faceCam: boolean,
	name: string?, tracked: { Instance }?, dur: number
): Beam
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, 0.26),
		NumberSequenceKeypoint.new(0.84, 0.26), NumberSequenceKeypoint.new(1, 1),
	})
	local function mk(n: string, col: ColorSequence, bw0: number, bw1: number, zOff: number, emit: number, trans: NumberSequence): Beam
		local b = Instance.new("Beam")
		b.Name, b.Attachment0, b.Attachment1 = n, a0, a1
		b.Color, b.Width0, b.Width1 = col, bw0, bw1
		b.CurveSize0, b.CurveSize1, b.Segments = curve0, curve1, segs
		b.FaceCamera, b.ZOffset, b.LightEmission, b.LightInfluence = faceCam, zOff, emit, 0
		b.Transparency, b.Parent = trans, parent
		if tracked then table.insert(tracked, b) end
		Fx.keep(b, dur)
		return b
	end
	local pad0, pad1 = math.max(0.16, w0 * 0.28), math.max(0.20, w1 * 0.28)
	mk((name or "AnimeRibbon") .. "_Ink", ColorSequence.new(INK_BLACK), w0 + pad0, w1 + pad1, -0.18, 0, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, 0.22),
		NumberSequenceKeypoint.new(0.84, 0.22), NumberSequenceKeypoint.new(1, 1),
	}))
	local fill = mk(name or "AnimeRibbon", ColorSequence.new(c1, c2), w0, w1, 0, 0.72, fade)
	mk((name or "AnimeRibbon") .. "_Core", ColorSequence.new(Color3.new(1, 1, 1)), w0 * 0.26, w1 * 0.22, 0.08, 0.9, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.32),
		NumberSequenceKeypoint.new(0.78, 0.32), NumberSequenceKeypoint.new(1, 1),
	}))
	return fill
end

function Fx.near(pos: Vector3, maxDist: number): boolean
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude <= maxDist
end

function Fx.sound(parent: BasePart?, file: string, vol: number, pitch: number, dur: number)
	if not parent then return end
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.SoundGroup = "CombatSfx", "rbxasset://sounds/" .. file, Mix.groups.Impact
	s.Volume, s.PlaybackSpeed, s.RollOffMinDistance, s.RollOffMaxDistance = vol, pitch, 12, 85
	s.Parent = parent; s:Play(); Debris:AddItem(s, dur)
end

function Fx.ring(pos: Vector3, r0: number, r1: number, col: Color3, dur: number, thick: number?)
	if not Fx.space(1) then return nil end
	local th = thick or 0.32
	local p = Fx.part("CombatRing", Enum.PartType.Cylinder, Vector3.new(th, r0, r0), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Neon, col, 0.1, dur + 0.08)
	TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(th * 0.35, r1, r1), Transparency = 1 }):Play()
	return p
end

return Fx
