--!strict
-- Server-authoritative combat for Melee, Guns, Throwables, and BlackHoleCannon.

local Debris = game:GetService("Debris")
local ServerRoot = script.Parent.Parent :: Instance
local Util = require(script.Parent:WaitForChild("ToyPhysicsUtil") :: ModuleScript)
local Progression = require((ServerRoot:WaitForChild("Data") :: Instance):WaitForChild("ProgressionAndCrates") :: ModuleScript)

type FxFn = (kind: string, pos: Vector3, dir: Vector3?, extra: any?) -> ()
type WeaponSpec = { Name: string, Category: string, Kind: string, Cost: number, Cooldown: number, Range: number, Damage: number, Impulse: number }
type BlackHoleEntry = { Model: Model, Pos: Vector3, Player: Player, FxFolder: Folder, Elapsed: number, PulseAccum: number, Damage: number, Impulse: number }

local Elemental = require(script.Parent.ElementalEffects)
local WeaponCombatHelper = {}

local BH_DURATION, BH_RADIUS, MAX_BH = 3.2, 30, 2
local activeBlackHoles: { BlackHoleEntry } = {}

local LEG_PARTS: { [string]: boolean } = {
	LeftUpperLeg = true, RightUpperLeg = true,
	LeftLowerLeg = true, RightLowerLeg = true,
	LeftFoot = true, RightFoot = true,
}
local ARM_PARTS: { [string]: boolean } = {
	LeftUpperArm = true, RightUpperArm = true,
	LeftLowerArm = true, RightLowerArm = true,
	LeftHand = true, RightHand = true,
}

local function awardCash(player: Player, amount: number, pos: Vector3, label: string?)
	if amount > 0 and player.Parent then Progression.AwardCash(player, amount, pos, label) end
end

local function makeOverlap(fxFolder: Folder, maxParts: number): OverlapParams
	local params = OverlapParams.new()
	params.MaxParts, params.FilterType, params.FilterDescendantsInstances = maxParts, Enum.RaycastFilterType.Exclude, { fxFolder }
	return params
end

local function spreadDir(dir: Vector3, maxRad: number): Vector3
	if maxRad <= 0 then return dir end
	local right = dir:Cross(if math.abs(dir.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis).Unit
	local up = right:Cross(dir).Unit
	return (dir + right * ((math.random() * 2 - 1) * maxRad) + up * ((math.random() * 2 - 1) * maxRad)).Unit
end

local function detonateBlast(deps: Util.ToyDeps, fireFx: FxFn, fxFolder: Folder, player: Player, pos: Vector3, radius: number, speed: number, dmg: number, toyId: string)
	local hits, vehHits = Util.RadialDummyBlast(deps, pos, radius, speed, dmg, 4.8, player), 0
	local hitVehs: { [Model]: boolean } = {}
	for _, p in workspace:GetPartBoundsInRadius(pos, radius, makeOverlap(fxFolder, 48)) do
		local veh = Util.FindTagged(p, "IsVehicle")
		if veh and not hitVehs[veh] then
			hitVehs[veh] = true
			local vRoot = Util.GetRoot(veh) or p
			if vRoot and not vRoot.Anchored then
				vehHits += 1
				local d = vRoot.Position - pos
				local push = ((if d.Magnitude > 0.2 then d.Unit else Vector3.yAxis) + Vector3.new(0, 0.72, 0)).Unit
				vRoot:ApplyImpulse(push * math.clamp(vRoot.AssemblyMass * speed * 0.65, 1400, 20000))
				vRoot:ApplyAngularImpulse(Vector3.new(0.8, 0.5, -0.9).Unit * math.clamp(vRoot.AssemblyMass * 11, 220, 3200))
			end
		elseif Util.IsLooseProp(p) then
			local d = p.Position - pos
			p:ApplyImpulse(((if d.Magnitude > 0.2 then d.Unit else Vector3.yAxis) + Vector3.new(0, 0.65, 0)).Unit * math.clamp(p.AssemblyMass * speed * 0.75, 45, 3600))
		end
	end
	awardCash(player, hits * 14 + vehHits * 18, pos, if hits >= 2 then "MEGA BLAST!" else "BOOM!")
	Util.AlertNearby(deps, pos, radius + 36, "Explosion", player)
	if deps.OnStuntEvent then deps.OnStuntEvent(player, "Explosion", { ToyId = toyId, Hits = hits, Position = pos }) end
	fireFx("Explosion", pos, Vector3.yAxis, toyId)
	Elemental.Ignite(deps,fireFx,fxFolder,player,pos,radius)
end

function WeaponCombatHelper.UseMelee(deps: Util.ToyDeps, fireFx: FxFn, fxFolder: Folder, player: Player, toyId: string, origin: Vector3, dir: Vector3, spec: WeaponSpec)
	local swingPos = origin + dir * (spec.Range * 0.55)
	local flatSwing = Vector3.new(dir.X, 0, dir.Z)
	local swingDir = if flatSwing.Magnitude > 0.05 then flatSwing.Unit else dir
	local hits, cash, anyCrack, lastHitPos = 0, 0, false, swingPos
	for _, d in Util.GetDummies() do
		local root = Util.GetRoot(d)
		local delta = if root then (root.Position - origin) else Vector3.zero
		if root and delta.Magnitude <= spec.Range and (delta.Magnitude <= 4.2 or delta.Unit:Dot(dir) >= 0.32) then
			hits += 1; lastHitPos = root.Position
			local cracked = toyId == "Sledgehammer" or (toyId == "Crowbar" and math.random() < 0.75) or (toyId == "BaseballBat" and math.random() < 0.4)
			local dmg = if cracked then math.max(spec.Damage, 58) else spec.Damage
			local launch = (swingDir + Vector3.new(0, 0.18, 0)).Unit * math.max(spec.Impulse, if cracked then 82 else spec.Impulse)
			local upper = d:FindFirstChild("UpperTorso")
			local strikePart: BasePart = if upper and upper:IsA("BasePart") then upper else root
			local hitPos = strikePart.Position - swingDir * (math.min(strikePart.Size.X, strikePart.Size.Z) * 0.35)
			if d:GetAttribute("IsFrozen") then
				Elemental.ShatterMelee(deps,fireFx,d,strikePart,player)
				cash += if cracked then 14 else 9
				anyCrack = true
				continue
			end
			d:SetAttribute("_PendingHitKind", "Impact")
			d:SetAttribute("_PendingHitPos", hitPos)
			d:SetAttribute("_PendingHitNormal", -swingDir)
			Util.ApplyDamage(deps, d, strikePart, dmg, swingDir * 0.5, player)
			local hum = d:FindFirstChildOfClass("Humanoid")
			local isKo = (hum ~= nil and hum.Health <= 0) or d:GetAttribute("IsKnockedOut") == true
			local dur = if isKo then 0 elseif toyId == "Sledgehammer" then 4.6 else 3.4
			Util.EnterRagdoll(deps, d, dur, launch, strikePart, hitPos)
			if cracked then anyCrack = true end
			cash += if cracked then 14 else 9
		end
	end
	local hitVehs: { [Model]: boolean } = {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.lookAt(swingPos, swingPos + dir), Vector3.new(6, 4.8, spec.Range), makeOverlap(fxFolder, 28)) do
		if Util.IsLooseProp(p) then
			p:ApplyImpulse((swingDir + Vector3.new(0, 0.25, 0)).Unit * math.clamp(p.AssemblyMass * spec.Impulse * 0.8, 35, 3200))
		elseif toyId == "Sledgehammer" then
			local veh = Util.FindTagged(p, "IsVehicle")
			local vRoot = if veh and not hitVehs[veh] then Util.GetRoot(veh) else nil
			if veh and vRoot and not vRoot.Anchored then
				hitVehs[veh] = true
				vRoot:ApplyImpulse((swingDir + Vector3.new(0, 0.25, 0)).Unit * math.clamp(vRoot.AssemblyMass * 32, 600, 6500))
			end
		end
	end
	if hits > 0 then
		awardCash(player, cash, lastHitPos, if anyCrack then "BONE CRACK!" else "SMASH!")
		Util.AlertNearby(deps, lastHitPos, 32, "RagdollHit", player)
		if deps.OnStuntEvent then deps.OnStuntEvent(player, "MeleeHit", { ToyId = toyId, Hits = hits, Position = lastHitPos }) end
	end
	fireFx("MeleeSwing", swingPos, dir, toyId)
end

function WeaponCombatHelper.UseGun(deps: Util.ToyDeps, fireFx: FxFn, fxFolder: Folder, player: Player, toyId: string, origin: Vector3, dir: Vector3, spec: WeaponSpec)
	if toyId == "RpgLauncher" then
		local hit = Util.RaycastAim(player, origin, dir, spec.Range, { fxFolder })
		local hitPos = if hit then hit.Position else origin + dir * spec.Range
		fireFx("GunShot", origin, hitPos, {OwnerUserId=player.UserId, ToyId=toyId})
		detonateBlast(deps, fireFx, fxFolder, player, hitPos, 24, spec.Impulse, spec.Damage, toyId)
		return
	end
	local pellets = if toyId == "Shotgun" then 6 else 1
	local spread = if toyId == "Shotgun" then 0.085 elseif toyId == "SubmachineGun" then 0.025 else 0
	local perDmg = if toyId == "Shotgun" then math.max(12, math.floor(spec.Damage / 3.2)) else spec.Damage
	local propImp = if toyId == "Shotgun" then 26 elseif toyId == "HeavyPistol45" then 32 else 18
	local dummyHits, cash, anyHead, anyKo, anyCop, lastHitPos = 0, 0, false, false, false, origin + dir * 24
	local lastDummy: Model? = nil
	local shotgunImpulseUsed: { [Model]: number } = {}
	local now = os.clock()

	-- Share the driver's car exclusion across this shot only. Seats can change between shots.
	local aimParams = Util.AimParams(player, { fxFolder })
	for _ = 1, pellets do
		local rayDir = spreadDir(dir, spread)
		local hit = workspace:Raycast(origin, rayDir * spec.Range, aimParams)
		local hitPos = if hit then hit.Position else origin + rayDir * spec.Range
		fireFx("GunShot", origin, hitPos, {OwnerUserId=player.UserId, ToyId=toyId})
		local inst = if hit and hit.Instance:IsA("BasePart") then hit.Instance else nil
		if inst then
			local dummy = Util.FindTagged(inst, "IsDummy")
			if dummy then
				dummyHits += 1; lastHitPos = hitPos; lastDummy = dummy
				if dummy:GetAttribute("Archetype") == "Cop" or dummy:GetAttribute("IsSwat") == true or dummy:GetAttribute("IsJuggernaut") == true then
					anyCop = true
				end
				local dist = (hitPos - origin).Magnitude
				local flatDir = (rayDir + Vector3.new(0, 0.04, 0)).Unit
				local isHead = inst.Name == "Head"
				local isLeg = LEG_PARTS[inst.Name] == true
				local isArm = ARM_PARTS[inst.Name] == true
				local dmg = math.floor(perDmg * (if isHead then 1.6 else 1.0))
				local hum = dummy:FindFirstChildOfClass("Humanoid")
				local wasUp = (not hum or hum.Health > 0) and dummy:GetAttribute("IsKnockedOut") ~= true and dummy:GetAttribute("Downed") ~= true
				local curHp = if hum then hum.Health else 100
				local isAlreadyRagdolled = dummy:GetAttribute("IsRagdolled") == true
				local lastStagger = dummy:GetAttribute("BallisticStaggerAt")
				local alreadyStaggered = typeof(lastStagger) == "number" and (now - lastStagger) < 2.2

				local ballisticSpeed: number
				if toyId == "Pistol9mm" then
					ballisticSpeed = 18
				elseif toyId == "HeavyPistol45" then
					ballisticSpeed = 32
				elseif toyId == "Shotgun" then
					local distCap = math.clamp(42 - dist * 0.45, 14, 42)
					local used = shotgunImpulseUsed[dummy] or 0
					local remaining = math.max(0, distCap - used)
					ballisticSpeed = math.min(remaining, distCap * 0.34)
					shotgunImpulseUsed[dummy] = used + ballisticSpeed
				elseif toyId == "SubmachineGun" then
					ballisticSpeed = 15
				else
					ballisticSpeed = math.clamp(spec.Impulse * 0.45, 16, 36)
				end

				local shouldRagdoll = true
				if toyId == "Pistol9mm" then
					shouldRagdoll = isHead or isLeg or isAlreadyRagdolled or alreadyStaggered or curHp < 65
				elseif toyId == "SubmachineGun" then
					shouldRagdoll = isHead or isLeg or isAlreadyRagdolled or alreadyStaggered or curHp < 75
				end

				if not shouldRagdoll then
					dummy:SetAttribute("BallisticStaggerAt", now)
					dummy:SetAttribute("LastHitAt", now)
					if not inst.Anchored then
						inst:ApplyImpulseAtPosition(flatDir * (ballisticSpeed * 0.45) * math.clamp(inst.AssemblyMass, 0.8, 10), hitPos)
					end
					dummy:SetAttribute("_PendingHitKind", "Gun")
					dummy:SetAttribute("_PendingHitPos", hitPos)
					dummy:SetAttribute("_PendingHitNormal", -rayDir)
					Util.ApplyDamage(deps, dummy, inst, math.min(dmg, 24), flatDir * 0.5, player)
				else
					dummy:SetAttribute("_PendingHitKind", "Gun")
					dummy:SetAttribute("_PendingHitPos", hitPos)
					dummy:SetAttribute("_PendingHitNormal", -rayDir)
					Util.ApplyDamage(deps, dummy, inst, dmg, flatDir * 0.5, player)
					local isDeadOrKo = (hum ~= nil and hum.Health <= 0) or dummy:GetAttribute("IsKnockedOut") == true
					local ballisticVec: Vector3
					local ragDur: number
					if isHead then
						ballisticVec = flatDir * (ballisticSpeed * 0.75)
						ragDur = 4.2
					elseif isLeg then
						ballisticVec = flatDir * (ballisticSpeed * 0.9)
						ragDur = 3.2
					elseif isArm then
						local sideSign = if string.sub(inst.Name, 1, 4) == "Left" then -1 else 1
						local lateral = flatDir:Cross(Vector3.yAxis)
						local armDir = if lateral.Magnitude > 0.01 then (flatDir + lateral.Unit * (sideSign * 0.25)).Unit else flatDir
						ballisticVec = armDir * (ballisticSpeed * 0.85)
						ragDur = if toyId == "Shotgun" or toyId == "HeavyPistol45" then 3.6 else 2.6
					else
						ballisticVec = flatDir * ballisticSpeed
						ragDur = if toyId == "Shotgun" or toyId == "HeavyPistol45" then 3.8 else 2.6
					end
					Util.EnterRagdoll(deps, dummy, if isDeadOrKo then 0 else ragDur, ballisticVec, inst, hitPos)
					if isLeg and ballisticSpeed > 0.1 then
						local upper = dummy:FindFirstChild("UpperTorso") or Util.GetRoot(dummy)
						if upper and upper:IsA("BasePart") and not upper.Anchored then
							upper:ApplyImpulse(Vector3.new(0, -0.12 * ballisticSpeed * math.clamp(upper.AssemblyMass, 1.5, 16), 0))
						end
					end
				end

				local isKo = wasUp and ((hum ~= nil and hum.Health <= 0) or dummy:GetAttribute("IsKnockedOut") == true or dummy:GetAttribute("Downed") == true)
				anyHead = anyHead or isHead; anyKo = anyKo or isKo
				cash += (if isHead then 12 else 6) + (if isKo then 16 else 0)
			else
				local veh = Util.FindTagged(inst, "IsVehicle")
				local vRoot = if veh then Util.GetRoot(veh) else nil
				if vRoot and not vRoot.Anchored then vRoot:ApplyImpulse(rayDir * math.clamp(vRoot.AssemblyMass * propImp * 0.2, 180, 2600))
				elseif Util.IsLooseProp(inst) then inst:ApplyImpulse((rayDir + Vector3.new(0, 0.12, 0)).Unit * math.clamp(inst.AssemblyMass * propImp * 0.7, 25, 1600)) end
			end
		end
	end
	if dummyHits > 0 then awardCash(player, math.min(cash, 45), lastHitPos, if anyKo then "KO!" elseif anyHead then "HEADSHOT!" else nil) end
	Util.AlertNearby(deps, lastHitPos, 52, "GunShot", player, lastDummy)
	if deps.OnStuntEvent then
		deps.OnStuntEvent(player, "GunShot", { ToyId = toyId, Hits = dummyHits, Headshot = anyHead, HitCop = anyCop, Position = lastHitPos })
	end
end

function WeaponCombatHelper.UseThrowable(deps: Util.ToyDeps, fireFx: FxFn, fxFolder: Folder, player: Player, toyId: string, origin: Vector3, dir: Vector3, spec: WeaponSpec)
	local spawnCF = CFrame.new(origin + dir * 2.4)
	if toyId == "FragGrenade" then
		local g = Util.MakePart("FragProj", Enum.PartType.Ball, Vector3.new(0.75, 0.75, 0.75), Color3.fromRGB(78, 122, 70), Enum.Material.Metal, spawnCF, fxFolder)
		g.CanCollide, g.CustomPhysicalProperties = true, PhysicalProperties.new(1.2, 0.4, 0.58, 1, 1)
		g.AssemblyLinearVelocity, g.AssemblyAngularVelocity = dir * 64 + Vector3.new(0, 18, 0), Vector3.new(8, 14, -6)
		Debris:AddItem(g, 2.2); fireFx("ThrowableLaunch", g.Position, dir, toyId)
		task.delay(1.3, function()
			if not g.Parent then return end
			local pos = g.Position; g:Destroy(); detonateBlast(deps, fireFx, fxFolder, player, pos, 20, spec.Impulse, spec.Damage, toyId)
		end)
		return
	end
	local bomb = Util.MakePart("StickyProj", Enum.PartType.Block, Vector3.new(0.85, 0.42, 1.1), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, spawnCF, fxFolder)
	bomb.CanCollide, bomb.AssemblyLinearVelocity = true, dir * 62 + Vector3.new(0, 12, 0)
	local led = Util.MakePart("StickyLed", Enum.PartType.Ball, Vector3.new(0.22, 0.18, 0.22), Color3.fromRGB(255, 42, 42), Enum.Material.Neon, spawnCF * CFrame.new(0, 0.26, 0), bomb)
	led.Massless = true; Util.WeldTo(led, bomb)
	local pl = Instance.new("PointLight"); pl.Color, pl.Range, pl.Brightness, pl.Parent = Color3.fromRGB(255, 42, 42), 8, 2, led
	Debris:AddItem(bomb, 2.8); fireFx("ThrowableLaunch", bomb.Position, dir, toyId)

	local stuck, touchConn: RBXScriptConnection? = false, nil
	touchConn = bomb.Touched:Connect(function(other: BasePart)
		if stuck or not bomb.Parent or other:IsDescendantOf(fxFolder) or (player.Character and other:IsDescendantOf(player.Character)) then return end
		if not other.CanCollide and not Util.FindTagged(other, "IsDummy") then return end
		stuck = true; if touchConn then touchConn:Disconnect(); touchConn = nil end
		bomb.CanCollide, bomb.AssemblyLinearVelocity = false, Vector3.zero
		Util.WeldTo(bomb, other); fireFx("StickyAttach", bomb.Position, Vector3.yAxis, toyId)
	end)
	task.spawn(function()
		for i, waitSec in { 0.35, 0.3, 0.25, 0.2, 0.16, 0.12, 0.12 } do
			if not bomb.Parent then break end
			local lit = (i % 2) == 1
			led.Color, pl.Enabled = if lit then Color3.fromRGB(255, 42, 42) else Color3.fromRGB(85, 18, 18), lit
			if lit then fireFx("StickyBeep", bomb.Position, nil, toyId) end
			task.wait(waitSec)
		end
		if touchConn then touchConn:Disconnect(); touchConn = nil end
		if not bomb.Parent then return end
		local pos = bomb.Position; bomb:Destroy(); detonateBlast(deps, fireFx, fxFolder, player, pos, 22, spec.Impulse, spec.Damage, toyId)
	end)
end

local function makeBhPart(name: string, sh: Enum.PartType, sz: Vector3, col: Color3, mat: Enum.Material, cf: CFrame, tr: number, parent: Instance): Part
	local p = Util.MakePart(name, sh, sz, col, mat, cf, parent)
	p.Anchored, p.Transparency, p.CanQuery, p.CanTouch = true, tr, false, false
	return p
end

function WeaponCombatHelper.UseBlackHole(_deps: Util.ToyDeps, fireFx: FxFn, fxFolder: Folder, player: Player, origin: Vector3, dir: Vector3, spec: WeaponSpec)
	local hit = Util.RaycastAim(player, origin, dir, spec.Range, { fxFolder })
	local center = (if hit then hit.Position else origin + dir * math.min(spec.Range, 44)) + Vector3.new(0, 5, 0)
	if #activeBlackHoles >= MAX_BH then
		local old = table.remove(activeBlackHoles, 1); if old and old.Model.Parent then old.Model:Destroy() end
	end
	local m = Instance.new("Model"); m.Name = "BlackHoleSingularity"
	local core = makeBhPart("Core", Enum.PartType.Ball, Vector3.new(4.2, 4.2, 4.2), Color3.fromRGB(14, 8, 22), Enum.Material.SmoothPlastic, CFrame.new(center), 0, m)
	-- Only replicate the static center. Orbit geometry is client-local.
	core.CastShadow = false
	local pl = Instance.new("PointLight"); pl.Color, pl.Range, pl.Brightness, pl.Parent = Color3.fromRGB(164, 72, 255), 17, 1.7, core
	m.Parent = fxFolder; Debris:AddItem(m, BH_DURATION + 0.6)
	table.insert(activeBlackHoles, { Model = m, Pos = center, Player = player, FxFolder = fxFolder, Elapsed = 0, PulseAccum = 0, Damage = spec.Damage, Impulse = spec.Impulse })
	fireFx("BlackHoleSpawn", center, dir, "BlackHoleCannon")
end

function WeaponCombatHelper.StepBlackHoles(dt: number, deps: Util.ToyDeps, fireFx: FxFn)
	for i = #activeBlackHoles, 1, -1 do
		local bh = activeBlackHoles[i]
		bh.Elapsed += dt
		if not bh.Model.Parent or bh.Elapsed >= BH_DURATION then
			table.remove(activeBlackHoles, i)
			if bh.Model.Parent then bh.Model:Destroy(); detonateBlast(deps, fireFx, bh.FxFolder, bh.Player, bh.Pos, 32, bh.Impulse, bh.Damage, "BlackHoleCannon") end
		else
			bh.PulseAccum += dt
			if bh.PulseAccum >= 0.16 then
				bh.PulseAccum = 0
				Util.ForEachDummyNear(bh.Pos, BH_RADIUS, function(d, root, delta)
					local inward = if delta.Magnitude > 0.5 then -delta.Unit else Vector3.yAxis
					Util.EnterRagdoll(deps, d, 2.2, (inward * 0.72 + Vector3.new(-inward.Z, 0.35, inward.X).Unit * 0.45).Unit * 46, root)
				end)
				for _, p in workspace:GetPartBoundsInRadius(bh.Pos, BH_RADIUS, makeOverlap(bh.FxFolder, 28)) do
					local toC = bh.Pos - p.Position
					if Util.IsLooseProp(p) and toC.Magnitude > 1 then p:ApplyImpulse((toC.Unit + Vector3.new(0, 0.35, 0)).Unit * math.clamp(p.AssemblyMass * 32, 18, 950)) end
				end
			end
		end
	end
end

function WeaponCombatHelper.ClearAll()
	for _, bh in activeBlackHoles do if bh.Model.Parent then bh.Model:Destroy() end end
	table.clear(activeBlackHoles)
end

return WeaponCombatHelper
