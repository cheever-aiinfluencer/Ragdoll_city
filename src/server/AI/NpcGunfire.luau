--!strict
-- Server-authoritative AI gunfire for Cops, SWAT, Juggernauts, Chopper turret, and Rival Gang Members.
-- Uses real raycasts with line-of-sight cover blocking, glowing 3D tracers, muzzle flash, SFX, and lethal player damage.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RagdollHandler = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RagdollHandler") :: ModuleScript)
local Bounties = require(script.Parent.Parent:WaitForChild("Vehicles"):WaitForChild("Bounties") :: ModuleScript)

export type FireProfile = {
	Bursts: number,
	BurstGap: number,
	Damage: number,
	Spread: number,
	Cooldown: number,
	Range: number,
	Color: Color3,
	Pitch: number,
	Volume: number,
}

local PROFILES: { [string]: FireProfile } = {
	Cop = { Bursts = 1, BurstGap = 0, Damage = 5, Spread = 0.085, Cooldown = 2.0, Range = 54, Color = Color3.fromRGB(255, 224, 96), Pitch = 1.15, Volume = 0.45 },
	Gang = { Bursts = 1, BurstGap = 0, Damage = 5, Spread = 0.095, Cooldown = 2.2, Range = 48, Color = Color3.fromRGB(255, 194, 72), Pitch = 1.05, Volume = 0.42 },
	Swat = { Bursts = 2, BurstGap = 0.16, Damage = 6, Spread = 0.08, Cooldown = 2.4, Range = 64, Color = Color3.fromRGB(255, 128, 56), Pitch = 1.42, Volume = 0.52 },
	Juggernaut = { Bursts = 3, BurstGap = 0.14, Damage = 7, Spread = 0.085, Cooldown = 2.5, Range = 70, Color = Color3.fromRGB(255, 76, 48), Pitch = 0.78, Volume = 0.62 },
	Chopper = { Bursts = 2, BurstGap = 0.18, Damage = 5, Spread = 0.09, Cooldown = 3.6, Range = 115, Color = Color3.fromRGB(255, 210, 88), Pitch = 0.92, Volume = 0.55 },
}

local NpcGunfire = {}

function NpcGunfire.GetProfile(model: Model): FireProfile?
	if model:GetAttribute("IsJuggernaut") == true then return PROFILES.Juggernaut end
	if model:GetAttribute("IsSwat") == true then return PROFILES.Swat end
	if model:GetAttribute("Archetype") == "Cop" then return PROFILES.Cop end
	if model:GetAttribute("GangId") ~= nil then return PROFILES.Gang end
	return nil
end

function NpcGunfire.CanShoot(model: Model): boolean
	return NpcGunfire.GetProfile(model) ~= nil
end

local PARRY_WINDOW_SEC = 0.55

local function fireToyFx(kind: string, pos: Vector3, dir: Vector3, extra: any)
	local rs: any = ReplicatedStorage
	local rf = if type(rs.FindFirstChild) == "function" then rs:FindFirstChild("RagdollRemotes") else nil
	local ev = if rf then rf:FindFirstChild("ToyFxEvent") else nil
	if ev and ev:IsA("RemoteEvent") then ev:FireAllClients(kind, pos, dir, extra) end
end

local function spawnTracer(fromPos: Vector3, toPos: Vector3, col: Color3, pitch: number, vol: number)
	local delta = toPos - fromPos
	local dist = delta.Magnitude
	if dist < 0.5 then return end

	local beam = Instance.new("Part")
	beam.Name = "NpcBulletTracer"
	beam.Size = Vector3.new(0.11, 0.11, dist)
	beam.CFrame = CFrame.lookAt(fromPos + delta * 0.5, toPos)
	beam.Color, beam.Material = col, Enum.Material.Neon
	beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
	beam.Parent = workspace
	Debris:AddItem(beam, 0.09)

	local flash = Instance.new("Part")
	flash.Name = "NpcMuzzleFlash"
	flash.Size = Vector3.new(0.45, 0.45, 0.45)
	flash.Shape = Enum.PartType.Ball
	flash.CFrame = CFrame.new(fromPos)
	flash.Color, flash.Material = col, Enum.Material.Neon
	flash.Anchored, flash.CanCollide, flash.CanQuery, flash.CanTouch, flash.CastShadow = true, false, false, false, false
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed = "rbxasset://sounds/impact_explosion_03.mp3", vol, pitch + (math.random() - 0.5) * 0.1
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = Enum.RollOffMode.InverseTapered, 16, 110, flash
	flash.Parent = workspace
	s:Play()
	Debris:AddItem(flash, 0.45)
end

local function fireSingleShot(
	origin: Vector3,
	targetRoot: BasePart,
	exclude: { Instance },
	prof: FireProfile,
	onDummyHit: ((Model, BasePart, number, Vector3) -> ())?,
	isPolice: boolean?
)
	if not targetRoot.Parent then return end
	local aimPos = targetRoot.Position + Vector3.new(0, 0.4, 0)
	local raw = aimPos - origin
	if raw.Magnitude < 0.5 or raw.Magnitude > prof.Range + 10 then return end
	local dir = (raw.Unit + Vector3.new((math.random() - 0.5) * 2 * prof.Spread, (math.random() - 0.5) * 1.4 * prof.Spread, (math.random() - 0.5) * 2 * prof.Spread)).Unit

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(origin, dir * prof.Range, params)
	local endPos = if hit then hit.Position else (origin + dir * prof.Range)
	spawnTracer(origin, endPos, prof.Color, prof.Pitch, prof.Volume)

	if not hit then return end
	local hitModel = hit.Instance:FindFirstAncestorOfClass("Model")
	if not hitModel then return end
	local hitHum = hitModel:FindFirstChildOfClass("Humanoid")
	if not hitHum or hitHum.Health <= 0 then return end

	local hitPlayer = Players:GetPlayerFromCharacter(hitModel)
	if hitPlayer then
		local now = os.clock()
		local dodgeUntil = hitPlayer:GetAttribute("DodgeUntil")
		if type(dodgeUntil) == "number" and dodgeUntil > now then
			fireToyFx("FighterDodge", hit.Position, -dir, { Actor = hitModel, Evaded = true })
			return
		end
		local isBlocking = hitPlayer:GetAttribute("IsBlocking") == true
		local bStart = hitPlayer:GetAttribute("BlockStartedAt")
		local parryUntil = hitPlayer:GetAttribute("ParryUntil")
		local timedParry = (type(parryUntil) == "number" and parryUntil > now)
			or (isBlocking and type(bStart) == "number" and bStart <= now and (now - bStart) <= PARRY_WINDOW_SEC)
		if timedParry then
			-- Anime bullet deflect! Zero damage, spark burst + glowing ricochet back away from player.
			fireToyFx("FighterParry", hit.Position, -dir, { Actor = hitModel, TimedParry = true })
			local deflectDir = (-dir + Vector3.new((math.random() - 0.5) * 0.35, 0.22, (math.random() - 0.5) * 0.35)).Unit
			spawnTracer(hit.Position, hit.Position + deflectDir * 24, Color3.fromRGB(110, 245, 255), 1.68, 0.46)
			return
		end
		local dmg = prof.Damage
		if isBlocking then
			fireToyFx("FighterBlock", hit.Position, -dir, { Actor = hitModel })
			dmg = math.max(1, math.floor(dmg * 0.4))
		end
		local armor = hitModel:GetAttribute("BodyArmor")
		if typeof(armor) == "number" and armor > 0 then
			local absorbed = math.min(armor, dmg)
			hitModel:SetAttribute("BodyArmor", math.max(0, armor - absorbed))
			dmg -= absorbed
		end
		if dmg > 0 then
			hitHum:TakeDamage(dmg)
		end
		if isPolice then
			Bounties.recordPoliceHit(hitPlayer, hitHum.Health <= 0)
		end
		local hrp = hitModel:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp:ApplyImpulse(dir * 12 * math.clamp(hrp.AssemblyMass, 1, 14))
		end
	elseif hitModel:GetAttribute("IsDummy") == true and onDummyHit then
		RagdollHandler.RecordHit(hitModel, hit.Instance, dir)
		hitModel:SetAttribute("_PendingHitKind", "Gun")
		hitModel:SetAttribute("_PendingHitPos", hit.Position)
		hitModel:SetAttribute("_PendingHitNormal", -dir)
		onDummyHit(hitModel, hit.Instance, prof.Damage, dir * 22)
		if hitHum.Health > 0 and hitModel:GetAttribute("IsKnockedOut") ~= true then
			RagdollHandler.ApplyHitReaction(hitModel, hit.Instance, dir, 14, 0.6)
		end
	end
end

function NpcGunfire.HasLineOfSight(origin: Vector3, targetModel: Model, targetRoot: BasePart, exclude: { Instance }): boolean
	local delta = (targetRoot.Position + Vector3.new(0, 0.5, 0)) - origin
	if delta.Magnitude < 1 then return true end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(origin, delta, params)
	return hit == nil or hit.Instance:IsDescendantOf(targetModel)
end

function NpcGunfire.FireBurst(
	shooter: Model,
	shooterRoot: BasePart,
	targetModel: Model,
	targetRoot: BasePart,
	onDummyHit: ((Model, BasePart, number, Vector3) -> ())?
): number
	local prof = NpcGunfire.GetProfile(shooter)
	if not prof then return 1.5 end
	local isPolice = shooter:GetAttribute("Archetype") == "Cop"
		or shooter:GetAttribute("IsSwat") == true
		or shooter:GetAttribute("IsJuggernaut") == true
	local muzzleOff = shooterRoot.CFrame.RightVector * 1.1 + Vector3.new(0, 0.85, 0) + shooterRoot.CFrame.LookVector * 1.1
	local origin = shooterRoot.Position + muzzleOff
	local exclude: { Instance } = { shooter }
	fireSingleShot(origin, targetRoot, exclude, prof, onDummyHit, isPolice)
	for b = 2, prof.Bursts do
		task.delay((b - 1) * prof.BurstGap, function()
			if not shooter.Parent or not shooterRoot.Parent or not targetModel.Parent or not targetRoot.Parent then return end
			local hum = shooter:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or shooter:GetAttribute("IsFrozen") or shooter:GetAttribute("IsRagdolled") == true or shooter:GetAttribute("IsKnockedOut") == true then return end
			local liveOrigin = shooterRoot.Position + shooterRoot.CFrame.RightVector * 1.1 + Vector3.new(0, 0.85, 0) + shooterRoot.CFrame.LookVector * 1.1
			fireSingleShot(liveOrigin, targetRoot, exclude, prof, onDummyHit, isPolice)
		end)
	end
	return prof.Cooldown
end

function NpcGunfire.FireChopperBurst(heliModel: Model, muzzlePos: Vector3, targetModel: Model, targetRoot: BasePart)
	local prof = PROFILES.Chopper
	local exclude: { Instance } = { heliModel }
	if not NpcGunfire.HasLineOfSight(muzzlePos, targetModel, targetRoot, exclude) then return end
	fireSingleShot(muzzlePos, targetRoot, exclude, prof, nil, true)
	task.delay(prof.BurstGap, function()
		if heliModel.Parent and targetRoot.Parent then
			fireSingleShot(muzzlePos, targetRoot, exclude, prof, nil, true)
		end
	end)
end

return NpcGunfire
