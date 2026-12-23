--!strict
-- Shared target scanning, ragdoll impact, spring launch, and barrel blast helpers for TrapPhysicsRunner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[TrapPhysicsUtil] Missing ReplicatedStorage.Shared")

local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local TrapBounty = require(script.Parent:WaitForChild("TrapBountyAttribution", 10) :: ModuleScript)

export type RunnerDeps = {
	RagdollRig: { [string]: any }?,
	LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
}

export type TrapEntry = {
	Model: Model,
	PartId: Types.TrapPartId,
	BaseCF: CFrame,
	OwnerUserId: number,
	Phase: number,
	CooldownUntil: number,
	BurstUntil: number,
	FlashUntil: number,
	HitTimes: { [Instance]: number },
}

export type BodyTarget = { Root: BasePart, Dummy: Model?, Vehicle: Model?, Player: Player? }
export type FxFn = (kind: string, pos: Vector3, dir: Vector3?) -> ()

local TrapPhysicsUtil = {}

function TrapPhysicsUtil.GetOwner(uid: number): Player?
	return if type(uid) == "number" and uid ~= 0 then Players:GetPlayerByUserId(uid) else nil
end

function TrapPhysicsUtil.GetRoot(model: Model): BasePart?
	local r = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
	return if r and r:IsA("BasePart") then r else nil
end

function TrapPhysicsUtil.CollectBodies(): { BodyTarget }
	local out: { BodyTarget } = {}
	local dummies = workspace:FindFirstChild("Dummies")
	if dummies then
		for _, m in dummies:GetChildren() do
			if m:IsA("Model") then
				local r = TrapPhysicsUtil.GetRoot(m)
				if r and not r.Anchored then table.insert(out, { Root = r, Dummy = m }) end
			end
		end
	end
	local vehicles = workspace:FindFirstChild("Vehicles")
	if vehicles then
		for _, m in vehicles:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("IsVehicle") == true then
				local r = TrapPhysicsUtil.GetRoot(m)
				if r and not r.Anchored then table.insert(out, { Root = r, Vehicle = m }) end
			end
		end
	end
	TrapBounty.CollectActiveBountyPlayers(out)
	return out
end

function TrapPhysicsUtil.CollectLooseProps(pos: Vector3, radius: number): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = {}
	for _, folderName in { "Contraptions", "Dummies", "Vehicles" } do
		local f = workspace:FindFirstChild(folderName)
		if f then table.insert(excl, f) end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then table.insert(excl, p.Character) end
	end
	params.FilterDescendantsInstances = excl
	local out: { BasePart } = {}
	for _, part in workspace:GetPartBoundsInRadius(pos, radius, params) do
		if not part.Anchored and part.AssemblyMass < 65 then table.insert(out, part) end
	end
	return out
end

function TrapPhysicsUtil.CanHit(entry: TrapEntry, key: Instance, now: number, cd: number): boolean
	local prev = entry.HitTimes[key]
	if prev and now - prev < cd then return false end
	entry.HitTimes[key] = now
	return true
end

function TrapPhysicsUtil.StrikeDummy(deps: RunnerDeps, entry: TrapEntry, dummy: Model, root: BasePart, vel: Vector3, dmg: number, dur: number, limb: string?)
	local owner = TrapPhysicsUtil.GetOwner(entry.OwnerUserId)
	local rig = deps.RagdollRig
	if rig and type(rig.EnterRagdoll) == "function" then rig.EnterRagdoll(dummy, dur, vel, root) end
	root.AssemblyLinearVelocity = vel
	local ld = deps.LimbDamage
	if dmg > 0 and ld and type(ld.ApplyLimbDamage) == "function" then ld.ApplyLimbDamage(dummy, limb or "Torso", dmg, vel, owner) end
	if deps.OnStuntEvent then deps.OnStuntEvent(owner, "TrapHit", { PartId = entry.PartId, Position = root.Position }) end
end

function TrapPhysicsUtil.FireSpring(deps: RunnerDeps, entry: TrapEntry, bodies: { BodyTarget }, now: number, radius: number, launchY: number, forceFx: boolean, fireFx: FxFn)
	local pad = entry.Model:FindFirstChild("Pad")
	local padPos = if pad and pad:IsA("BasePart") then pad.Position else entry.BaseCF.Position + Vector3.new(0, 1.2, 0)
	local launched = false
	for _, b in bodies do
		if (b.Root.Position - padPos).Magnitude <= radius and TrapPhysicsUtil.CanHit(entry, b.Root, now, 0.45) then
			local cur = b.Root.AssemblyLinearVelocity
			local vel = Vector3.new(cur.X * 0.5, launchY, cur.Z * 0.5)
			if b.Dummy then
				TrapPhysicsUtil.StrikeDummy(deps, entry, b.Dummy, b.Root, vel, 10, 2.8); launched = true
			elseif b.Player then
				if TrapBounty.StrikePlayer(deps, entry.OwnerUserId, b.Player, b.Root, vel, 10) then launched = true end
			else
				b.Root.AssemblyLinearVelocity = vel; launched = true
				if b.Vehicle then TrapBounty.RecordVehicleHit(entry.OwnerUserId, b.Vehicle) end
			end
		end
	end
	for _, p in TrapPhysicsUtil.CollectLooseProps(padPos, radius) do
		if TrapPhysicsUtil.CanHit(entry, p, now, 0.45) then
			p.AssemblyLinearVelocity = Vector3.new(p.AssemblyLinearVelocity.X * 0.5, launchY, p.AssemblyLinearVelocity.Z * 0.5)
			launched = true
		end
	end
	if launched or forceFx then
		entry.BurstUntil = math.max(entry.BurstUntil, now + 0.28)
		if now >= entry.CooldownUntil then
			entry.CooldownUntil = now + 0.3
			fireFx("GravityBlast", padPos)
		end
	end
	if pad and pad:IsA("BasePart") then
		local lift = if now < entry.BurstUntil then 2.05 else 1.2
		pad.CFrame = entry.BaseCF * CFrame.new(0, lift, 0)
		local trim = entry.Model:FindFirstChild("Trim")
		if trim and trim:IsA("BasePart") then trim.CFrame = pad.CFrame * CFrame.new(0, 0.27, 0) end
	end
end

function TrapPhysicsUtil.DetonateBarrel(deps: RunnerDeps, entry: TrapEntry, allEntries: { [Model]: TrapEntry }, fireFx: FxFn)
	if entry.Model:GetAttribute("Exploded") == true then return end
	entry.Model:SetAttribute("Exploded", true)
	local pos = entry.BaseCF.Position + Vector3.new(0, 2.2, 0)
	for _, desc in entry.Model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Transparency = 1
			desc.CanCollide = false
		end
	end
	local owner: Player?, hits: number, bountyChar: Model? = TrapPhysicsUtil.GetOwner(entry.OwnerUserId), 0, nil
	for _, b in TrapPhysicsUtil.CollectBodies() do
		local delta = b.Root.Position - pos
		if delta.Magnitude <= 24 then
			local dir = (if delta.Magnitude > 0.1 then delta.Unit else Vector3.yAxis) + Vector3.new(0, 0.65, 0)
			if b.Dummy then
				hits += 1
				TrapPhysicsUtil.StrikeDummy(deps, entry, b.Dummy, b.Root, dir.Unit * 88, 52, 3.6, "Torso")
			elseif b.Player then
				if TrapBounty.StrikePlayer(deps, entry.OwnerUserId, b.Player, b.Root, dir.Unit * 88, 52) then bountyChar = b.Player.Character end
			else
				b.Root.AssemblyLinearVelocity += dir.Unit * 56
				if b.Vehicle and TrapBounty.RecordVehicleHit(entry.OwnerUserId, b.Vehicle) then
					local seat = b.Vehicle:FindFirstChild("DriverSeat")
					if seat and seat:IsA("VehicleSeat") and seat.Occupant and seat.Occupant.Parent and seat.Occupant.Parent:IsA("Model") then
						bountyChar = seat.Occupant.Parent
					end
				end
			end
		end
	end
	for _, p in TrapPhysicsUtil.CollectLooseProps(pos, 24) do
		local d = p.Position - pos
		p.AssemblyLinearVelocity += ((if d.Magnitude > 0.1 then d.Unit else Vector3.yAxis) + Vector3.new(0, 0.6, 0)).Unit * 75
	end
	fireFx("RocketBoom", pos)
	local nb = deps.NpcBrain
	if nb and type(nb.AlertNearby) == "function" then nb.AlertNearby(pos, 48, "Explosion", bountyChar or owner) end
	if deps.OnStuntEvent then deps.OnStuntEvent(owner, "TrapExplosion", { Position = pos, Hits = hits }) end
	for _, other in allEntries do
		if other ~= entry and other.PartId == "ExplosiveBarrel" and other.Model:GetAttribute("Exploded") ~= true then
			if (other.BaseCF.Position - entry.BaseCF.Position).Magnitude <= 24 then
				task.delay(0.18, function()
					if other.Model.Parent then TrapPhysicsUtil.DetonateBarrel(deps, other, allEntries, fireFx) end
				end)
			end
		end
	end
end

function TrapPhysicsUtil.IsSteppedOn(origin: Vector3, bodies: { BodyTarget }): boolean
	for _, b in bodies do
		local d = b.Root.Position - origin
		if Vector3.new(d.X, 0, d.Z).Magnitude <= 3.3 and d.Y >= -0.5 and d.Y <= 4.8 then return true end
	end
	for _, p in Players:GetPlayers() do
		local hrp = if p.Character then p.Character:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local d = hrp.Position - origin
			if Vector3.new(d.X, 0, d.Z).Magnitude <= 3.3 and d.Y >= -0.5 and d.Y <= 4.8 then return true end
		end
	end
	return false
end

return TrapPhysicsUtil
