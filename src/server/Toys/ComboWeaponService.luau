--!strict
-- Wires RequestUseToy (validation, cooldowns, CanUseToy) to all 21 Gadgets, Melee, Guns, Throwables & Experimental Weapons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("ToyPhysicsUtil") :: ModuleScript)
local Elemental = require(script.Parent:WaitForChild("ElementalEffects") :: ModuleScript)
local Combat = require(script.Parent:WaitForChild("WeaponCombatHelper") :: ModuleScript)
local Bounties = require(script.Parent.Parent:WaitForChild("Vehicles"):WaitForChild("Bounties") :: ModuleScript)

export type ComboWeaponDeps = {
	GadgetService: { UseGadget: (Player, Types.GadgetId, Vector3, Vector3) -> boolean, ClearAll: () -> () }?,
	RagdollRig: { [string]: any }?,
	LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
	CanUseToy: ((Player, string) -> boolean)?,
}

local VACUUM_RANGE, TICK_SEC = 28, 0.16

local ComboWeaponService = {}
local depsRef: ComboWeaponDeps = {}
local fxFolder: Folder? = nil
local fxRemote: RemoteEvent? = nil
local cooldowns: { [Player]: { [string]: number } } = {}
local vacuumBlast: { [Player]: boolean } = {}
local remoteConn: RBXScriptConnection? = nil
local heartbeatConn: RBXScriptConnection? = nil
local removingConn: RBXScriptConnection? = nil
local tickAccum = 0

local function getFolder(): Folder
	if not fxFolder or not fxFolder.Parent then fxFolder = Util.GetFolder("ToyEffects") end
	return fxFolder :: Folder
end

local function fireFx(kind: string, pos: Vector3, dir: Vector3?, extra: any?)
	if fxRemote then fxRemote:FireAllClients(kind, pos, dir, extra) end
end

local function useGravityGun(player: Player, origin: Vector3, dir: Vector3, range: number)
	local hit = Util.RaycastAim(player, origin, dir, range, { getFolder() })
	local targetPart: BasePart? = if hit and hit.Instance:IsA("BasePart") then hit.Instance else nil
	local dummy = if targetPart then Util.FindTagged(targetPart, "IsDummy") else nil
	local veh = if targetPart and not dummy then Util.FindTagged(targetPart, "IsVehicle") else nil

	local launch = (dir * 0.82 + Vector3.new(0, 0.57, 0)).Unit
	local fxPos = if hit then hit.Position elseif targetPart then targetPart.Position else origin + dir * 24
	if dummy and targetPart then
		Util.EnterRagdoll(depsRef, dummy, 4.5, launch * 95, targetPart)
		Util.ApplyDamage(depsRef, dummy, targetPart, 22, launch * 72, player)
		Util.AlertNearby(depsRef, fxPos, 30, "RagdollHit", player)
	elseif veh then
		local vRoot = Util.GetRoot(veh) or targetPart
		if vRoot and not vRoot.Anchored then
			vRoot:ApplyImpulse(launch * math.clamp(vRoot.AssemblyMass * 72, 1200, 18000))
			vRoot:ApplyAngularImpulse(Vector3.new(1, 0.6, -1).Unit * math.clamp(vRoot.AssemblyMass * 12, 200, 3200))
			Bounties.recordVehicleAssist(player, veh, "Police")
			Util.AlertNearby(depsRef, vRoot.Position, 36, "Explosion", player)
			if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "GravityFling", { Position = vRoot.Position }) end
		end
	elseif targetPart and not targetPart.Anchored then
		targetPart:ApplyImpulse(launch * math.clamp(targetPart.AssemblyMass * 80, 60, 4200))
	end
	fireFx("GravityBlast", fxPos, dir)
end

local function useSizeRay(player: Player, origin: Vector3, dir: Vector3, range: number)
	local hit = Util.RaycastAim(player, origin, dir, range, { getFolder() })
	local dummy = if hit then Util.FindTagged(hit.Instance, "IsDummy") else nil
	local targetPart: BasePart? = if hit and hit.Instance:IsA("BasePart") then hit.Instance else nil
	if not dummy then fireFx("SizeBeam", origin, dir, nil); return end

	local cur = (dummy:GetAttribute("SizeScale") :: number?) or 1.0
	local nextScale, pitch = 0.55, 1.65
	if cur < 0.8 then nextScale, pitch = 1.75, 0.65
	elseif cur > 1.3 then nextScale, pitch = 1.0, 1.0 end

	pcall(function() dummy:ScaleTo(nextScale) end)
	if nextScale > cur then dummy:PivotTo(dummy:GetPivot() + Vector3.new(0, (nextScale - cur) * 1.4, 0)) end
	dummy:SetAttribute("SizeScale", nextScale)
	dummy:SetAttribute("VoicePitchMult", pitch)
	local pos = if targetPart then targetPart.Position else dummy:GetPivot().Position
	fireFx("SizeBeam", origin, dir, { TargetPos = pos, Scale = nextScale })
end

local function useVacuumCannon(player: Player, origin: Vector3, dir: Vector3)
	local isBlast = vacuumBlast[player] == true
	vacuumBlast[player] = not isBlast
	local nozzle = origin + dir * 5

	for _, d in Util.GetDummies() do
		local r = Util.GetRoot(d)
		if r then
			local delta = r.Position - origin
			if delta.Magnitude <= VACUUM_RANGE and (delta.Magnitude < 5 or delta.Unit:Dot(dir) >= 0.42) then
				if isBlast then
					local spread = Vector3.new(math.random() - 0.5, 0.35 + math.random() * 0.35, math.random() - 0.5)
					local scatter = (dir + spread).Unit * 86
					Util.EnterRagdoll(depsRef, d, 4.0, scatter, r)
					Util.ApplyDamage(depsRef, d, "Torso", 18, scatter, player)
				else
					local pull = nozzle - r.Position
					Util.EnterRagdoll(depsRef, d, 2.5, (if pull.Magnitude > 0.2 then pull.Unit else -dir) * 44, r)
				end
			end
		end
	end

	local params = OverlapParams.new()
	params.MaxParts, params.FilterType, params.FilterDescendantsInstances = 28, Enum.RaycastFilterType.Exclude, { getFolder() }
	for _, p in workspace:GetPartBoundsInRadius(origin + dir * 14, 16, params) do
		if Util.IsLooseProp(p) then
			local v = if isBlast
				then (dir + Vector3.new(math.random() - 0.5, 0.4, math.random() - 0.5)).Unit * 72
				else (nozzle - p.Position).Unit * 42
			p:ApplyImpulse(v * math.clamp(p.AssemblyMass, 1, 20))
		end
	end
	if isBlast then Util.AlertNearby(depsRef, origin + dir * 14, 28, "RagdollHit", player) end
	fireFx("VacuumPulse", origin, dir, if isBlast then "Blast" else "Suck")
end

local function onUseToy(player: Player, toyId: unknown, origin: unknown, dir: unknown, hitPos: unknown)
	if typeof(toyId) ~= "string" then return end
	local spec = (GameConfig.Toys.Catalog :: { [string]: any })[toyId]
	if not spec then return end
	if depsRef.CanUseToy and not depsRef.CanUseToy(player, toyId) then return end
	local safeOrigin, unitDir = Util.ValidateAim(player, origin, dir)
	if not safeOrigin or not unitDir then return end

	local now = os.clock()
	local pCd = cooldowns[player]
	if not pCd then pCd = {}; cooldowns[player] = pCd end
	local previous = pCd[toyId]
	if previous and now - previous < spec.Cooldown then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat then
		if not seat:IsA("VehicleSeat") or seat.Occupant ~= hum or spec.Category ~= "Guns" then return end
		if not Util.FindTagged(seat,"IsVehicle") or seat.CFrame.UpVector.Y < 0.25 then return end
		if toyId ~= "Pistol9mm" and require(script.Parent.Parent.Data.ProgressionAndCrates).GetPlayerToyState(player).EquippedToy ~= toyId then return end
	end
	if seat and hitPos ~= nil then
		local corrected = require(script.Parent.VehicleShotAim).Direction(safeOrigin, hitPos)
		if not corrected then return end
		unitDir = corrected
	end
	pCd[toyId] = now

	if spec.Kind == "Gadget" then
		if depsRef.GadgetService then depsRef.GadgetService.UseGadget(player, toyId :: Types.GadgetId, safeOrigin, unitDir) end
	elseif spec.Category == "Melee" then Combat.UseMelee(depsRef, fireFx, getFolder(), player, toyId, safeOrigin, unitDir, spec)
	elseif spec.Category == "Guns" then Combat.UseGun(depsRef, fireFx, getFolder(), player, toyId, safeOrigin, unitDir, spec)
	elseif spec.Category == "Throwables" then Combat.UseThrowable(depsRef, fireFx, getFolder(), player, toyId, safeOrigin, unitDir, spec)
	elseif toyId == "BlackHoleCannon" then Combat.UseBlackHole(depsRef, fireFx, getFolder(), player, safeOrigin, unitDir, spec)
	elseif toyId == "GravityGun" then useGravityGun(player, safeOrigin, unitDir, spec.Range)
	elseif toyId == "OilThrower" then Elemental.UseOilThrower(depsRef, fireFx, getFolder(), player, safeOrigin, unitDir, spec.Range)
	elseif toyId == "Flamethrower" then Elemental.UseFlamethrower(depsRef, fireFx, getFolder(), player, safeOrigin, unitDir, spec.Range)
	elseif toyId == "FreezeRay" then Elemental.UseFreezeRay(depsRef, fireFx, getFolder(), player, safeOrigin, unitDir, spec.Range)
	elseif toyId == "SizeRay" then useSizeRay(player, safeOrigin, unitDir, spec.Range)
	elseif toyId == "VacuumCannon" then useVacuumCannon(player, safeOrigin, unitDir)
	end
end

function ComboWeaponService.ClearAll()
	Elemental.ClearAll()
	Combat.ClearAll()
	if fxFolder and fxFolder.Parent then fxFolder:ClearAllChildren() end
	if depsRef.GadgetService then depsRef.GadgetService.ClearAll() end
end

function ComboWeaponService.Init(deps: ComboWeaponDeps?)
	depsRef = deps or {}
	fxRemote = Remotes.get(Remotes.Names.ToyFxEvent)
	getFolder()
	if not remoteConn then remoteConn = Remotes.get(Remotes.Names.RequestUseToy).OnServerEvent:Connect(onUseToy) end
	if not removingConn then
		removingConn = Players.PlayerRemoving:Connect(function(p: Player) cooldowns[p] = nil; vacuumBlast[p] = nil end)
	end
	if not heartbeatConn then
		heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
			Combat.StepBlackHoles(dt, depsRef, fireFx)
			tickAccum += dt
			if tickAccum < TICK_SEC then return end
			tickAccum = 0
			Elemental.StepOilSlips(depsRef)
		end)
	end
end

return ComboWeaponService
