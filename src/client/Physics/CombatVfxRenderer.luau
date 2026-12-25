--!strict
-- Presentation for server combat events.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fx = require(script.Parent.CombatFxBudget)
local Special = require(script.Parent.CombatSpecialFx)
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)
local View = require(script.Parent.PresentationView)
local Melee = require(script.Parent.PlayerMeleeAnim)
local Director = require(script.Parent.CameraDirector)
local Prim = require(script.Parent.AnimeVfxPrimitives)
local JuggleVfx = require(script.Parent.RagdollJuggleVfx)

local CombatVfxRenderer = {}

local function isLocalActor(actor: Instance?): boolean
	local lp = Players.LocalPlayer
	return lp ~= nil and lp.Character ~= nil and actor == lp.Character
end

local function playOptionalMocap(actor: Instance?, anim: any)
	if not actor or not actor:IsA("Model") or type(anim) ~= "table" then return end
	local id = anim.AnimationId
	if type(id) ~= "string" or id == "" then return end
	local hum = actor:FindFirstChildOfClass("Humanoid")
	local animator = if hum then hum:FindFirstChildOfClass("Animator") else nil
	if not animator then return end
	local a = Instance.new("Animation"); a.AnimationId = id
	local ok, track = pcall(function() return animator:LoadAnimation(a) end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action3
		track:Play(0.08, 1, if type(anim.Speed) == "number" then anim.Speed else 1)
	end
	a:Destroy()
end

local gold, cyan = Color3.fromRGB(255, 222, 82), Color3.fromRGB(78, 238, 255)
local function guard(pos: Vector3, dir: Vector3, tbl: any, reduced: boolean)
	local timed = tbl.TimedParry == true
	local center = if timed then pos + Vector3.yAxis * 0.65 else pos
	local hub = Prim.contact(center, gold, cyan, if timed then 5.2 else 3.4, if timed then 10 else 6, timed, reduced)
	Fx.sound(hub, "electronicpingshort.wav", 0.52, 1.65, 0.5)
	Fx.sound(hub, "button.wav", 0.52, 1.4, 0.25)
	if timed and isLocalActor(tbl.Actor) then
		Melee.Parry()
		if not reduced then Director.parry(dir) end
	end
end

function CombatVfxRenderer.HandleEvent(kind: string, pos: Vector3, dir: Vector3, extra: any)
	local reduced = not View.allowMotion(true)
	local tbl = if type(extra) == "table" then extra else {}
	if kind == "HandTetherRelease" then JuggleVfx.ClearTether(tbl.Actor); return end
	if kind == "FighterSwing" or not Fx.near(pos, 100) then return end
	if kind == "FighterWindup" then
		if not Fx.space(1) then return end
		local glint = Fx.part("WindupGlint", Enum.PartType.Ball, Vector3.one * 0.75, CFrame.new(pos),
			Enum.Material.Neon, Color3.fromRGB(255, 86, 68), 0.1, 0.35)
		TweenService:Create(glint, TweenInfo.new(0.3), { Size = Vector3.one * 2.6, Transparency = 1 }):Play()
	elseif kind == "FighterParry" then
		guard(pos, dir, tbl, reduced)
	elseif kind == "FighterBlock" then
		Fx.sound(Prim.contact(pos, cyan, gold, 2.8, 4, false, reduced), "action_jump_land.mp3", 0.38, 1.35, 0.3)
	elseif kind == "FighterStomp" then
		if type(tbl.DominoChain) == "number" then
			JuggleVfx.PlayDomino(pos, tbl.DominoChain, reduced, isLocalActor(tbl.Actor))
		else
			local hub = Prim.contact(pos, gold, Color3.fromRGB(255, 118, 52), 5.5, 9, false, reduced)
			Fx.sound(hub, "action_jump_land.mp3", 0.58, 0.76, 0.45)
			if not reduced and Fx.near(pos, 32) then Director.shake(0.24, 0.14, 1.8) end
		end
	elseif kind == "FighterDodge" and tbl.Actor and not tbl.Evaded then
		local root = tbl.Actor:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then Fx.sound(root, "action_jump.mp3", 0.32, 1.62, 0.4) end
		if not reduced and Fx.near(pos, 65) then Prim.dash(tbl.Actor, pos, dir, cyan) end
	elseif kind == "HandTetherControl" then
		JuggleVfx.PlayHandTether(pos, tbl, reduced)
	elseif kind == "RagdollKoLaunch" then
		JuggleVfx.PlayKoLaunch(pos, tbl, reduced)
	elseif kind == "QuakeRagdollWatch" then
		Special.watchQuakeRagdollImpacts(tbl, reduced)
	elseif kind == "FighterSpecial" then
		local spec = if type(tbl.MoveId) == "string" then FighterMoves.Catalog[tbl.MoveId] else nil
		local vfx = tbl.Vfx or (if spec then spec.Vfx else nil)
		local radius = if type(tbl.Radius) == "number" then tbl.Radius else (if spec then spec.Range else 16)
		playOptionalMocap(tbl.Actor, tbl.Animation or (if spec then spec.Animation else nil))
		if not vfx then return end
		local c1, c2 = vfx.PrimaryColor or Color3.fromRGB(82, 232, 255), vfx.SecondaryColor or Color3.fromRGB(168, 128, 255)
		if vfx.GroundRipple and vfx.Preset ~= "Shockwave" and not reduced then
			Fx.ring(pos - Vector3.new(0, 2.3, 0), 2.0, radius * 1.2, c2, 0.44, 0.24)
		end
		if vfx.Preset == "Vortex" then Special.spawnVortex(pos, tbl.Actor, radius, c1, c2, reduced)
		elseif vfx.Preset == "Pillar" then Special.spawnPillar(pos, dir, c1, c2, reduced)
		elseif vfx.Preset == "Shockwave" then Special.spawnShockwave(pos, radius, c1, c2, vfx.ImpactFlash == true, reduced)
		elseif vfx.Preset == "SlashFlurry" then
			if not reduced and tbl.Actor and Fx.near(pos, 65) then Prim.dash(tbl.Actor, pos, dir, c1) end
			Special.spawnSlashFlurry(pos, dir, c1, c2, vfx.ImpactFlash == true, reduced)
		elseif vfx.Preset == "RingBurst" then
			if vfx.ImpactFlash then Special.playImpactFlash(c1, reduced) end
			Prim.SpawnCrescentSlash(CFrame.lookAt(pos, pos + dir), radius * 0.72, c1, c2, 0.36, reduced)
			Prim.SpawnRadialSparks(pos, c1, c2, 8, radius * 0.7, reduced)
			if vfx.GroundRipple then Prim.SpawnGroundCrater(pos, radius * 0.75, c1, c2, 6, reduced) end
			if Fx.near(pos, 48) then Director.shake(0.55, 0.25, 4.0) end
		end
	end
end

return CombatVfxRenderer
