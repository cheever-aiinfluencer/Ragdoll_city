--!strict
-- Server-authoritative NPC street-brawl AI: guard stance, circling footwork, telegraphed wind-ups,
-- counter-interrupts, NPC blocking, and player Block/Parry/Dodge resolution.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

local Strike = require(script.Parent.NpcBrawlStrike)
export type BrawlCallbacks = Strike.BrawlCallbacks

type AttackState = {
	Kind: "Jab" | "Haymaker" | "Shove" | "Baton" | "Kick" | "Stomp",
	WindupEnd: number,
}

local WINDUP_SEC, PARRY_WINDOW_SEC, BLOCK_DAMAGE_MULT = 0.44, 0.55, 0.25
local CIRCLE_MIN, CIRCLE_MAX, MELEE_COOLDOWN = 4.6, 6.4, 1.25
local NpcBrawlHelper = {}
local pending: { [Model]: AttackState } = {}
local strafeDir: { [Model]: number } = {}
local strafeFlipAt: { [Model]: number } = {}

local function setNpcPose(model: Model, pose: string?)
	if model.Parent and model:GetAttribute("NpcCombatPose") ~= pose then
		model:SetAttribute("NpcCombatPose", pose)
	end
end

function NpcBrawlHelper.Clear(model: Model)
	pending[model] = nil
	strafeDir[model], strafeFlipAt[model] = nil, nil
	if model.Parent then
		model:SetAttribute("NpcCombatPose", nil)
		model:SetAttribute("NpcAttackState", nil)
		model:SetAttribute("NpcBlockingUntil", nil)
	end
end

function NpcBrawlHelper.IsWindingUp(model: Model): boolean
	return pending[model] ~= nil
end

function NpcBrawlHelper.IsBlocking(model: Model, now: number): boolean
	local u = model:GetAttribute("NpcBlockingUntil")
	return type(u) == "number" and u > now
end

-- Punching an NPC during its wind-up cancels the swing and counter-staggers them wide open.
function NpcBrawlHelper.TryInterrupt(model: Model): boolean
	if not pending[model] then return false end
	pending[model] = nil
	if model.Parent then
		model:SetAttribute("NpcAttackState", nil)
		model:SetAttribute("NpcCombatPose", nil)
	end
	return true
end

-- A wind-up bark can consume the ordinary dialogue cooldown just before contact.
-- Use the same reactive voice remote as WhipThrow, with a per-attacker cooldown.
local function parryBark(model: Model, now: number)
	local untilTime = model:GetAttribute("ParryBarkUntil")
	if type(untilTime) == "number" and now < untilTime then return end
	model:SetAttribute("ParryBarkUntil", now + GameConfig.Voice.BarkCooldownPerDummySec)
	Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients({
		DummyId = tostring(model:GetAttribute("DummyId") or model.Name),
		Archetype = model:GetAttribute("Archetype") or "Coward",
		Category = "TimedParry", Text = "Whoa! Perfect block!", UseTTS = true,
		PitchScale = model:GetAttribute("VoicePitchMult"),
	})
end

local function defend(model: Model, root: BasePart, target: Model, tRoot: BasePart, isCop: boolean,
	kind: string, cb: BrawlCallbacks, hitPlayer: Player, tHum: Humanoid, baseDir: Vector3): boolean
	local now = os.clock()
	local dodgeUntil = hitPlayer:GetAttribute("DodgeUntil")
	if type(dodgeUntil) == "number" and dodgeUntil > now then
		Strike.broadcast("FighterDodge", tRoot.Position, -baseDir, { Actor = target, Evaded = true })
		return true
	end
	local isBlocking = hitPlayer:GetAttribute("IsBlocking") == true
	local bStart = hitPlayer:GetAttribute("BlockStartedAt")
	local parryUntil = hitPlayer:GetAttribute("ParryUntil")
	local timedParry = (type(parryUntil) == "number" and parryUntil > now)
		or (isBlocking and type(bStart) == "number" and bStart <= now and (now - bStart) <= PARRY_WINDOW_SEC)
	if timedParry then
		-- TIMED PARRY! Zero damage, spark VFX, stagger/ragdoll the attacker!
		Strike.broadcast("FighterParry", tRoot.Position + baseDir * -1.4, -baseDir, { Actor = target, Attacker = model, TimedParry = true })
		parryBark(model, now)
		if cb.RagdollRig and type(cb.RagdollRig.EnterRagdoll) == "function" then
			cb.RagdollRig.EnterRagdoll(model, 2.2, (-baseDir + Vector3.new(0, 0.28, 0)).Unit * 54, root, root.Position)
		end
		if cb.OnNpcDowned then cb.OnNpcDowned(model, 2.2) end
		if cb.OnPlayerParry then cb.OnPlayerParry(hitPlayer, model) end
		return true
	end
	if isBlocking then
		-- Standard Block: 75% damage reduction, zero knockback!
		Strike.broadcast("FighterBlock", tRoot.Position - baseDir * 1.2, -baseDir, { Actor = target })
		local baseDmg = if isCop then 13 elseif kind == "Haymaker" then 18 else 12
		local chip = math.max(1, math.floor(baseDmg * BLOCK_DAMAGE_MULT))
		tHum:TakeDamage(chip)
		return true
	end
	return false
end

-- Returns true if the NPC finished an arrest (Cop vs Dummy) and should return to Stroll.
function NpcBrawlHelper.StepMelee(
	model: Model, root: BasePart, hum: Humanoid, target: Model, tRoot: BasePart,
	isCop: boolean, now: number, nextActionAt: number, cb: BrawlCallbacks
): (number, boolean)
	local offset = tRoot.Position - root.Position
	local dist = offset.Magnitude
	local range = if isCop then 6.8 else GameConfig.Melee.PunchRangeStuds + 0.8
	local baseDir = Strike.flatUnit(offset, root.CFrame.LookVector)

	-- Active telegraphed wind-up in progress
	local atk = pending[model]
	if atk then
		Strike.face(root, tRoot.Position)
		if now < atk.WindupEnd then
			-- Short forward step-lunge while winding up
			hum:MoveTo(root.Position + baseDir * 1.6)
			return nextActionAt, false
		end
		pending[model] = nil
		model:SetAttribute("NpcAttackState", "Strike")
		Strike.apply(model, root, target, tRoot, isCop, atk.Kind, cb, function(player, targetHum, dir)
			return defend(model, root, target, tRoot, isCop, atk.Kind, cb, player, targetHum, dir)
		end)
		task.delay(0.28, function()
			if model.Parent and model:GetAttribute("NpcAttackState") == "Strike" then
				model:SetAttribute("NpcAttackState", nil)
			end
		end)
		return now + MELEE_COOLDOWN + math.random() * 0.35, isCop and target:GetAttribute("IsDummy") == true
	end

	-- Approach or circle/strafe in guard stance between swings
	setNpcPose(model, "Guard")
	if dist > range + 2.2 then
		cb.Navigation.MoveTo(model, hum, tRoot.Position, now)
		return nextActionAt, false
	end

	Strike.face(root, tRoot.Position)
	if now < nextActionAt then
		-- Fighting footwork: circle at comfortable melee spacing instead of awkwardly bumping
		if not strafeDir[model] or now >= (strafeFlipAt[model] or 0) then
			strafeDir[model] = if math.random() < 0.5 then -1 else 1
			strafeFlipAt[model] = now + 1.4 + math.random() * 1.2
		end
		local sideVec = Vector3.new(-baseDir.Z, 0, baseDir.X) * (strafeDir[model] or 1)
		local radial = if dist < CIRCLE_MIN then -baseDir * 2.2 elseif dist > CIRCLE_MAX then baseDir * 2.4 else Vector3.zero
		cb.Navigation.Cancel(model)
		hum:MoveTo(root.Position + sideVec * 3.2 + radial)
		-- Tough Hotheads / Gangs briefly guard up occasionally while circling
		if not isCop and not NpcBrawlHelper.IsBlocking(model, now) and math.random() < 0.08 then
			model:SetAttribute("NpcBlockingUntil", now + 0.7)
		end
		return nextActionAt, false
	end

	if dist > range then
		cb.Navigation.MoveTo(model, hum, tRoot.Position, now)
		return nextActionAt, false
	end

	-- Begin readable wind-up telegraph!
	cb.Navigation.Cancel(model)
	model:SetAttribute("NpcBlockingUntil", nil)
	local kind = Strike.pick(model, target, isCop)
	pending[model] = { Kind = kind, WindupEnd = now + WINDUP_SEC }
	model:SetAttribute("NpcAttackState", "Windup")
	model:SetAttribute("NpcAttackKind", kind)
	if cb.OnBark and math.random() < 0.45 then
		cb.OnBark(model, if isCop then "Cop" else "FightStart", nil)
	end
	Strike.broadcast("FighterWindup", root.Position + Vector3.new(0, 1.5, 0), baseDir, { Actor = model, Kind = kind, Duration = WINDUP_SEC })
	return nextActionAt, false
end

return NpcBrawlHelper
