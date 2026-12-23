--!strict
-- Interchangeable Server Delivery Runner for composable Fight Moves.
-- Executes Movement + Delivery blocks (ConeBurst, VortexOrbit, DelayedShockwave, MultiHitFlurry) for any recipe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FighterMoves = require(Shared:WaitForChild("FighterMoves") :: ModuleScript)

export type DeliveryContext = {
	Player: Player,
	Character: Model,
	Humanoid: Humanoid,
	Hrp: BasePart,
	CollectTargets: (center: Vector3, radius: number, forward: Vector3?, minDot: number?) -> ({ Model }, { Player }),
	StrikeDummy: (dummy: Model, dmg: number, impulse: Vector3, ragSec: number) -> (),
	StrikePvp: (victim: Player, dmg: number, impulse: Vector3) -> (),
	ChipDummy: (dummy: Model, dmg: number, dir: Vector3) -> (),
	EnterRagdoll: (dummy: Model, dur: number, vel: Vector3, root: BasePart) -> (),
	AwardXp: (amount: number, reason: string) -> (),
	NextVortexToken: () -> number,
	IsVortexToken: (token: number) -> boolean,
	OnShockwaveHit: ((center: Vector3, dummies: { Model }) -> ())?,
}

local MoveDeliveryRunner = {}

local function isAlive(ctx: DeliveryContext): boolean
	return ctx.Character.Parent ~= nil and ctx.Humanoid.Health > 0 and ctx.Hrp.Parent ~= nil
end

local function applyMovement(ctx: DeliveryContext, spec: FighterMoves.FighterMoveSpec, dir: Vector3)
	local mv = spec.Movement
	if not mv or mv.Kind == "None" then return end
	local vec = dir * mv.Forward + Vector3.new(0, mv.Up, 0)
	if vec.Magnitude > 0.01 then
		ctx.Hrp:ApplyImpulse(vec * ctx.Hrp.AssemblyMass)
	end
end

local function runConeBurst(ctx: DeliveryContext, spec: FighterMoves.FighterMoveSpec, dir: Vector3, dmg: number, imp: number)
	local dl = spec.Delivery
	local fwdOff = dl.ForwardOffset or 4
	local minDot = dl.MinDot or 0.15
	local upBias = dl.UpBias or 0.85
	local dummies, pvps = ctx.CollectTargets(ctx.Hrp.Position + dir * fwdOff, spec.Range, dir, minDot)
	local launch = (dir * (1 - math.clamp(upBias * 0.55, 0, 0.7)) + Vector3.new(0, upBias, 0)).Unit * imp
	for _, m in dummies do ctx.StrikeDummy(m, dmg, launch, dl.RagdollSec) end
	for _, v in pvps do ctx.StrikePvp(v, dmg, launch) end
	if #dummies + #pvps > 0 then ctx.AwardXp(spec.XpReward, spec.Id) end
end

local function runVortexOrbit(ctx: DeliveryContext, spec: FighterMoves.FighterMoveSpec, dir: Vector3, dmg: number, imp: number)
	local dl = spec.Delivery
	local tok = ctx.NextVortexToken()
	local steps = math.clamp(math.floor(dl.Pulses or 6), 2, 12)
	local interval = math.clamp(dl.IntervalSec or 0.22, 0.08, 0.5)
	local orbitSpd = dl.OrbitSpeed or 38
	local pullMax = dl.PullMax or 30
	local lift = dl.Lift or 14
	local upBias = dl.UpBias or 0.65
	local hitsAny = false

	task.spawn(function()
		for s = 1, steps do
			if not ctx.IsVortexToken(tok) or not isAlive(ctx) then return end
			local center = ctx.Hrp.Position
			local dummies, pvps = ctx.CollectTargets(center, spec.Range, nil, nil)
			for _, m in dummies do
				hitsAny = true
				local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
				if r and r:IsA("BasePart") then
					local rel = r.Position - center
					local out = if rel.Magnitude > 0.2 then Vector3.new(rel.X, 0, rel.Z).Unit else Vector3.new(1, 0, 0)
					local tangent = Vector3.new(-out.Z, 0, out.X)
					if s < steps then
						local pull = tangent * orbitSpd - out * math.clamp(rel.Magnitude * 2.2, 6, pullMax) + Vector3.new(0, lift, 0)
						if s == 1 then ctx.EnterRagdoll(m, dl.RagdollSec, pull, r)
						else r.AssemblyLinearVelocity = pull end
						ctx.ChipDummy(m, dmg * 0.18, tangent)
					else
						ctx.StrikeDummy(m, dmg * 0.45, (out * 0.75 + Vector3.new(0, upBias, 0)).Unit * imp, dl.RagdollSec)
					end
				end
			end
			if s == steps then
				for _, v in pvps do hitsAny = true; ctx.StrikePvp(v, dmg, (dir + Vector3.new(0, upBias, 0)).Unit * imp) end
			end
			task.wait(interval)
		end
		if hitsAny then ctx.AwardXp(spec.XpReward, spec.Id) end
	end)
end

local function runDelayedShockwave(ctx: DeliveryContext, spec: FighterMoves.FighterMoveSpec, dir: Vector3, dmg: number, imp: number)
	local dl = spec.Delivery
	local delaySec = math.clamp(dl.DelaySec or 0.24, 0.05, 1.0)
	local upBias = dl.UpBias or 0.72
	task.delay(delaySec, function()
		if not isAlive(ctx) then return end
		local center = ctx.Hrp.Position
		local dummies, pvps = ctx.CollectTargets(center, spec.Range, nil, nil)
		for _, m in dummies do
			local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			local away = if r and r:IsA("BasePart") and (r.Position - center).Magnitude > 0.2 then (r.Position - center).Unit else dir
			ctx.StrikeDummy(m, dmg, (Vector3.new(away.X, 0, away.Z).Unit * 0.7 + Vector3.new(0, upBias, 0)).Unit * imp, dl.RagdollSec)
		end
		for _, v in pvps do ctx.StrikePvp(v, dmg, (dir + Vector3.new(0, upBias, 0)).Unit * imp) end
		if ctx.OnShockwaveHit and #dummies > 0 then ctx.OnShockwaveHit(center, dummies) end
		if #dummies + #pvps > 0 then ctx.AwardXp(spec.XpReward, spec.Id) end
	end)
end

local function runMultiHitFlurry(ctx: DeliveryContext, spec: FighterMoves.FighterMoveSpec, dir: Vector3, dmg: number, imp: number)
	local dl = spec.Delivery
	local hits = math.clamp(math.floor(dl.Hits or 5), 2, 10)
	local interval = math.clamp(dl.IntervalSec or 0.13, 0.05, 0.4)
	local strikeRange = dl.StrikeRange or math.min(spec.Range, 11)
	local fwdOff = dl.ForwardOffset or 5
	local minDot = dl.MinDot or 0.2
	local upBias = dl.UpBias or 0.45
	local hitsAny = false

	task.spawn(function()
		for hitIdx = 1, hits do
			if not isAlive(ctx) then return end
			local dummies, pvps = ctx.CollectTargets(ctx.Hrp.Position + dir * fwdOff, strikeRange, dir, minDot)
			local isLast = hitIdx == hits
			for _, m in dummies do
				hitsAny = true
				if isLast then ctx.StrikeDummy(m, dmg * 0.45, (dir * 0.85 + Vector3.new(0, upBias, 0)).Unit * imp, dl.RagdollSec)
				else ctx.ChipDummy(m, dmg * 0.16, dir) end
			end
			if isLast then
				for _, v in pvps do hitsAny = true; ctx.StrikePvp(v, dmg, (dir + Vector3.new(0, upBias, 0)).Unit * imp) end
			end
			task.wait(interval)
		end
		if hitsAny then ctx.AwardXp(spec.XpReward, spec.Id) end
	end)
end

function MoveDeliveryRunner.Execute(ctx: DeliveryContext, spec: FighterMoves.FighterMoveSpec, dir: Vector3, dmg: number, imp: number)
	applyMovement(ctx, spec, dir)
	local kind = spec.Delivery.Kind
	if kind == "ConeBurst" then
		runConeBurst(ctx, spec, dir, dmg, imp)
	elseif kind == "VortexOrbit" then
		runVortexOrbit(ctx, spec, dir, dmg, imp)
	elseif kind == "DelayedShockwave" then
		runDelayedShockwave(ctx, spec, dir, dmg, imp)
	elseif kind == "MultiHitFlurry" then
		runMultiHitFlurry(ctx, spec, dir, dmg, imp)
	end
end

return MoveDeliveryRunner
