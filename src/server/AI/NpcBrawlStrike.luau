--!strict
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

local LIMBS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local Strike = {}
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

function Strike.apply(model: Model, root: BasePart, target: Model, tRoot: BasePart, isCop: boolean, kind: "Jab" | "Haymaker" | "Shove" | "Baton" | "Kick" | "Stomp", cb: BrawlCallbacks,
	defend: (Player, Humanoid, Vector3) -> boolean)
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

	local hitPlayer = Players:GetPlayerFromCharacter(target)
	local tHum = target:FindFirstChildOfClass("Humanoid")
	if not tHum or tHum.Health <= 0 then return end
	if hitPlayer and defend(hitPlayer, tHum, baseDir) then return end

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

Strike.pick = pickAttackKind
Strike.face = faceTarget
Strike.flatUnit = flatUnit
Strike.broadcast = broadcastFx
return Strike
