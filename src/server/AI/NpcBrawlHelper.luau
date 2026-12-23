--!strict
-- Server-authoritative NPC street-brawl AI: guard stance, circling footwork, telegraphed wind-ups,
-- counter-interrupts, NPC blocking, and player Block/Parry/Dodge resolution.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

export type BrawlCallbacks = {
	Navigation: any,
	RagdollRig: any,
	LimbDamage: any,
	Bounties: any,
	OnBark: ((Model, string, string?) -> ())?,
	OnStuntEvent: ((Player?, string, { [string]: any }?) -> ())?,
	OnPlayerParry: ((Player, Model) -> ())?,
	OnNpcDowned: ((Model, number) -> ())?,
}

type AttackState = {
	Target: Model,
	Kind: "Jab" | "Haymaker" | "Shove" | "Baton" | "Kick" | "Stomp",
	WindupEnd: number,
	Token: number,
}

local WINDUP_SEC, PARRY_WINDOW_SEC, BLOCK_DAMAGE_MULT = 0.36, 0.32, 0.25
local CIRCLE_MIN, CIRCLE_MAX, MELEE_COOLDOWN = 4.6, 6.4, 1.25
local LIMBS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local NpcBrawlHelper = {}
local pending: { [Model]: AttackState } = {}
local strafeDir: { [Model]: number } = {}
local strafeFlipAt: { [Model]: number } = {}
local seqToken = 0

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

local function faceTarget(root: BasePart, targetPos: Vector3)
	local flat = Vector3.new(targetPos.X, root.Position.Y, targetPos.Z)
	if (flat - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
end

local function broadcastFx(kind: string, pos: Vector3, dir: Vector3, extra: any)
	Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients(kind, pos, dir, extra)
end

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

local function pickAttackKind(model: Model, target: Model, isCop: boolean): "Jab" | "Haymaker" | "Shove" | "Baton" | "Kick" | "Stomp"
	if target:GetAttribute("IsRagdolled") == true or target:GetAttribute("IsCrawling") == true then
		return if math.random() < 0.5 then "Stomp" else "Kick"
	end
	if isCop then return "Baton" end
	local r = math.random()
	if model:GetAttribute("IsGangMember") == true then
		return if r < 0.58 then "Jab" elseif r < 0.85 then "Haymaker" else "Shove"
	end
	return if r < 0.45 then "Jab" elseif r < 0.80 then "Haymaker" else "Shove"
end

local function applyStrike(model: Model, root: BasePart, target: Model, tRoot: BasePart, isCop: boolean, kind: "Jab" | "Haymaker" | "Shove" | "Baton" | "Kick" | "Stomp", cb: BrawlCallbacks)
	local offset = tRoot.Position - root.Position
	local dist = offset.Magnitude
	local maxReach = (if isCop then 7.2 else GameConfig.Melee.PunchRangeStuds) + 2.2
	if dist > maxReach then return end

	local baseDir = flatUnit(offset, root.CFrame.LookVector)
	faceTarget(root, tRoot.Position)
	local isHeavy = kind == "Haymaker" or kind == "Shove"
	local mult = if kind == "Haymaker" then 1.25 elseif kind == "Shove" then 1.1 else 0.9
	local speedVec = (baseDir + Vector3.new(0, if isHeavy then 0.24 else 0.14, 0)).Unit * (GameConfig.Melee.PunchImpulse * mult)
	local imp = speedVec * tRoot.AssemblyMass
	local isDummy = target:GetAttribute("IsDummy") == true

	broadcastFx("FighterSwing", root.Position + baseDir * 2.2, baseDir, {
		Actor = model, Kind = kind, Side = if math.random() < 0.5 then 1 else -1, Heavy = isHeavy,
	})

	if isDummy then
		if isCop then
			if cb.OnBark then cb.OnBark(model, "Cop", nil) end
			if cb.RagdollRig and type(cb.RagdollRig.EnterRagdoll) == "function" then
				cb.RagdollRig.EnterRagdoll(target, 3.5, speedVec, tRoot, tRoot.Position)
			end
			if cb.OnNpcDowned then cb.OnNpcDowned(target, 3.5) end
			if cb.OnStuntEvent then cb.OnStuntEvent(Players:GetPlayers()[1], "CopArrestNpc", { Cop = model, Suspect = target }) end
		else
			if cb.OnBark then cb.OnBark(model, "FightStart", nil) end
			if cb.LimbDamage and type(cb.LimbDamage.ApplyLimbDamage) == "function" then
				cb.LimbDamage.ApplyLimbDamage(target, LIMBS[math.random(1, #LIMBS)], GameConfig.Melee.PunchDamage * mult, speedVec * 0.5)
			end
			tRoot:ApplyImpulse(imp * 0.55)
		end
		return
	end

	-- Target is a Player character: check Dodge I-frames, Timed Parry, and Guard Block!
	local hitPlayer = Players:GetPlayerFromCharacter(target)
	local tHum = target:FindFirstChildOfClass("Humanoid")
	if not tHum or tHum.Health <= 0 then return end
	local now = os.clock()

	if hitPlayer then
		local dodgeUntil = hitPlayer:GetAttribute("DodgeUntil")
		if type(dodgeUntil) == "number" and dodgeUntil > now then
			broadcastFx("FighterDodge", tRoot.Position, -baseDir, { Actor = target })
			return
		end
		if hitPlayer:GetAttribute("IsBlocking") == true then
			local bStart = hitPlayer:GetAttribute("BlockStartedAt")
			if type(bStart) == "number" and (now - bStart) <= PARRY_WINDOW_SEC then
				-- TIMED PARRY! Zero damage, spark VFX, stagger/ragdoll the attacker!
				broadcastFx("FighterParry", tRoot.Position + baseDir * -1.4, -baseDir, { Actor = target, Attacker = model })
				if cb.RagdollRig and type(cb.RagdollRig.EnterRagdoll) == "function" then
					cb.RagdollRig.EnterRagdoll(model, 2.2, (-baseDir + Vector3.new(0, 0.28, 0)).Unit * 54, root, root.Position)
				end
				if cb.OnNpcDowned then cb.OnNpcDowned(model, 2.2) end
				if cb.OnPlayerParry then cb.OnPlayerParry(hitPlayer, model) end
				return
			end
			-- Standard Block: 75% damage reduction, zero knockback!
			broadcastFx("FighterBlock", tRoot.Position - baseDir * 1.2, -baseDir, { Actor = target })
			local baseDmg = if isCop then 13 elseif kind == "Haymaker" then 18 else 12
			local chip = math.max(1, math.floor(baseDmg * BLOCK_DAMAGE_MULT))
			tHum:TakeDamage(chip)
			return
		end
	end

	local dmg = if isCop then (if model:GetAttribute("IsJuggernaut") == true then 22 elseif model:GetAttribute("IsSwat") == true then 18 else 13)
		elseif kind == "Haymaker" then 18 elseif kind == "Shove" then 9 else 13
	local armor = target:GetAttribute("BodyArmor")
	if typeof(armor) == "number" and armor > 0 then
		local absorbed = math.min(armor, dmg)
		target:SetAttribute("BodyArmor", math.max(0, armor - absorbed))
		dmg -= absorbed
	end
	if dmg > 0 then tHum:TakeDamage(dmg) end
	if isCop and hitPlayer and cb.Bounties then cb.Bounties.recordPoliceHit(hitPlayer, tHum.Health <= 0) end
	tRoot:ApplyImpulse(imp * (if isHeavy then 0.52 else 0.38))
	Remotes.get(Remotes.Names.VfxImpactEvent):FireAllClients({
		Position = tRoot.Position - baseDir * 1.1, Normal = -baseDir, Intensity = if isHeavy then 0.72 else 0.48, BoneBroken = false, HitKind = "Impact",
	})
end

-- Returns true if the NPC finished an arrest (Cop vs Dummy) and should return to Stroll.
function NpcBrawlHelper.StepMelee(
	model: Model, root: BasePart, hum: Humanoid, target: Model, tRoot: BasePart,
	isCop: boolean, now: number, nextActionAt: number, cb: BrawlCallbacks
): (number, boolean)
	local offset = tRoot.Position - root.Position
	local dist = offset.Magnitude
	local range = if isCop then 6.8 else GameConfig.Melee.PunchRangeStuds + 0.8
	local baseDir = flatUnit(offset, root.CFrame.LookVector)

	-- Active telegraphed wind-up in progress
	local atk = pending[model]
	if atk then
		faceTarget(root, tRoot.Position)
		if now < atk.WindupEnd then
			-- Short forward step-lunge while winding up
			hum:MoveTo(root.Position + baseDir * 1.6)
			return nextActionAt, false
		end
		pending[model] = nil
		model:SetAttribute("NpcAttackState", "Strike")
		applyStrike(model, root, target, tRoot, isCop, atk.Kind, cb)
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

	faceTarget(root, tRoot.Position)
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
	local kind = pickAttackKind(model, target, isCop)
	seqToken += 1
	pending[model] = { Target = target, Kind = kind, WindupEnd = now + WINDUP_SEC, Token = seqToken }
	model:SetAttribute("NpcAttackState", "Windup")
	model:SetAttribute("NpcAttackKind", kind)
	if cb.OnBark and math.random() < 0.45 then
		cb.OnBark(model, if isCop then "Cop" else "FightStart", nil)
	end
	broadcastFx("FighterWindup", root.Position + Vector3.new(0, 1.5, 0), baseDir, { Actor = model, Kind = kind, Duration = WINDUP_SEC })
	return nextActionAt, false
end

return NpcBrawlHelper
