--!strict
-- Server-authoritative modular contraption placement, caps, undo/clear, and preset export/load.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[ContraptionService] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10) :: ModuleScript)

local TrapPartFactory = require(script.Parent:WaitForChild("TrapPartFactory", 10) :: ModuleScript)
local TrapPhysicsRunner = require(script.Parent:WaitForChild("TrapPhysicsRunner", 10) :: ModuleScript)

export type ServiceDeps = {
	RagdollRig: { [string]: any }?,
	LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
	OnTrapsChanged: ((Player) -> ())?,
	GetMaxTrapsForPlayer: ((Player) -> number)?,
}

type TrapRecord = {
	Id: string, OwnerUserId: number, PartId: Types.TrapPartId,
	Zone: "Lab" | "Street", Pos: Vector3, YawDeg: number, Model: Model,
}

local ContraptionService = {}
local depsRef: ServiceDeps = {}
local allTraps: { TrapRecord } = {}
local byId: { [string]: TrapRecord } = {}
local lastPlaceTime: { [number]: number } = {}
local nextSeq = 0
local placeConn: RBXScriptConnection?, removeConn: RBXScriptConnection? = nil, nil

local function notifyOwner(userId: number)
	local cb = depsRef.OnTrapsChanged
	if not cb then return end
	local player = Players:GetPlayerByUserId(userId)
	if player then cb(player) end
end

local function isValidPartId(partId: unknown): boolean
	return type(partId) == "string" and (GameConfig.Contraptions.Catalog :: any)[partId] ~= nil
end
local function isFinite(v: unknown): boolean
	return type(v) == "number" and v == v and math.abs(v) < 1e6
end
local function isWithinBounds(pos: Vector3): boolean
	local bMin, bMax = WorldAnchors.Contraptions.BoundsMin, WorldAnchors.Contraptions.BoundsMax
	return pos == pos and pos.X >= bMin.X and pos.X <= bMax.X and pos.Z >= bMin.Z and pos.Z <= bMax.Z and pos.Y >= bMin.Y - 0.5 and pos.Y <= bMax.Y
end
local function snapPosition(pos: Vector3): Vector3
	local snap = GameConfig.Contraptions.GridSnapStuds
	local bMin, bMax = WorldAnchors.Contraptions.BoundsMin, WorldAnchors.Contraptions.BoundsMax
	return Vector3.new(math.clamp(math.round(pos.X / snap) * snap, bMin.X, bMax.X), math.clamp(pos.Y, bMin.Y, bMax.Y), math.clamp(math.round(pos.Z / snap) * snap, bMin.Z, bMax.Z))
end
local function removeRecord(rec: TrapRecord)
	byId[rec.Id] = nil
	for i = #allTraps, 1, -1 do
		if allTraps[i] == rec then table.remove(allTraps, i); break end
	end
	TrapPhysicsRunner.Unregister(rec.Model)
	if rec.Model.Parent then rec.Model:Destroy() end
end
local function getMaxCapForUserId(ownerUserId: number): number
	local fn = depsRef.GetMaxTrapsForPlayer
	if fn then
		local player = Players:GetPlayerByUserId(ownerUserId)
		if player then
			local cap = fn(player)
			if type(cap) == "number" and cap >= GameConfig.Limits.MaxContraptionParts then
				return math.floor(cap)
			end
		end
	end
	return GameConfig.Limits.MaxContraptionParts
end
local function evictOldestForCap(ownerUserId: number)
	local cap = getMaxCapForUserId(ownerUserId)
	while #allTraps >= cap do
		local victim: TrapRecord? = nil
		for _, rec in allTraps do
			if rec.OwnerUserId == ownerUserId then victim = rec; break end
		end
		victim = victim or allTraps[1]
		if not victim then break end
		local victimOwner = victim.OwnerUserId
		removeRecord(victim)
		if victimOwner ~= ownerUserId then notifyOwner(victimOwner) end
	end
end
local function spawnTrapInternal(player: Player, partId: Types.TrapPartId, worldPos: Vector3, yawDeg: number): Model?
	if not isValidPartId(partId) or not isWithinBounds(worldPos) or not isFinite(yawDeg) then return nil end
	local snapped, cleanYaw = snapPosition(worldPos), math.floor(yawDeg + 0.5) % 360
	evictOldestForCap(player.UserId)
	nextSeq += 1
	local trapId = string.format("T%d_%d", player.UserId, nextSeq)
	local model = TrapPartFactory.BuildTrap(partId, snapped, cleanYaw, player.UserId, trapId)
	local zone: "Lab" | "Street" = if WorldAnchors.isInsideLab(snapped) then "Lab" else "Street"
	local rec: TrapRecord = { Id = trapId, OwnerUserId = player.UserId, PartId = partId, Zone = zone, Pos = snapped, YawDeg = cleanYaw, Model = model }
	table.insert(allTraps, rec); byId[trapId] = rec
	TrapPhysicsRunner.Register(model)
	return model
end

function ContraptionService.PlaceTrap(player: Player, partId: Types.TrapPartId, worldPos: Vector3, yawDeg: number): Model?
	if not isValidPartId(partId) or typeof(worldPos) ~= "Vector3" or not isFinite(yawDeg) then return nil end
	if not isWithinBounds(worldPos) then return nil end
	local now = os.clock()
	local prev = lastPlaceTime[player.UserId]
	if prev and now - prev < GameConfig.Contraptions.PlaceCooldownSec then return nil end
	local char = player.Character
	local root = if char then (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")) else nil
	if not root or not root:IsA("BasePart") or (worldPos - root.Position).Magnitude > GameConfig.Contraptions.PlaceRangeStuds then return nil end

	lastPlaceTime[player.UserId] = now
	local model = spawnTrapInternal(player, partId, worldPos, yawDeg)
	if model then notifyOwner(player.UserId) end
	return model
end

function ContraptionService.RemoveTrap(player: Player, trapId: string?): boolean
	local uid = player.UserId
	if trapId == "ALL" then
		local removed = false
		for i = #allTraps, 1, -1 do
			if allTraps[i].OwnerUserId == uid then removeRecord(allTraps[i]); removed = true end
		end
		if removed then notifyOwner(uid) end
		return removed
	elseif trapId == nil then
		for i = #allTraps, 1, -1 do
			if allTraps[i].OwnerUserId == uid then removeRecord(allTraps[i]); notifyOwner(uid); return true end
		end
		return false
	elseif type(trapId) == "string" then
		local rec = byId[trapId]
		if rec and rec.OwnerUserId == uid then removeRecord(rec); notifyOwner(uid); return true end
	end
	return false
end

function ContraptionService.ExportPlayerPlacements(player: Player): ({ Types.TrapPlacement }, "Lab" | "Street")
	local owned: { TrapRecord } = {}
	local labCount, streetCount = 0, 0
	for _, rec in allTraps do
		if rec.OwnerUserId == player.UserId and rec.Model.Parent then
			table.insert(owned, rec)
			if rec.Zone == "Lab" then labCount += 1 else streetCount += 1 end
		end
	end
	local zone: "Lab" | "Street" = "Lab"
	if #owned > 0 then
		zone = if labCount > streetCount then "Lab" elseif streetCount > labCount then "Street" else owned[#owned].Zone
	else
		local hrp = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") and not WorldAnchors.isInsideLab(hrp.Position) then zone = "Street" end
	end
	local origin = if zone == "Lab" then WorldAnchors.Contraptions.LabOrigin else WorldAnchors.Contraptions.StreetOrigin
	local out: { Types.TrapPlacement } = {}
	for _, rec in owned do
		table.insert(out, {
			PartId = rec.PartId,
			OffsetX = math.round((rec.Pos.X - origin.X) * 100) / 100,
			OffsetY = math.round((rec.Pos.Y - origin.Y) * 100) / 100,
			OffsetZ = math.round((rec.Pos.Z - origin.Z) * 100) / 100,
			YawDeg = rec.YawDeg,
		})
	end
	return out, zone
end

function ContraptionService.LoadPlacements(player: Player, zone: "Lab" | "Street", placements: { Types.TrapPlacement }): number
	if zone ~= "Lab" and zone ~= "Street" then return 0 end
	ContraptionService.RemoveTrap(player, "ALL")
	local origin = if zone == "Lab" then WorldAnchors.Contraptions.LabOrigin else WorldAnchors.Contraptions.StreetOrigin
	local loaded = 0
	local cap = getMaxCapForUserId(player.UserId)
	for _, p in placements do
		if loaded >= cap then break end
		if type(p) == "table" and isValidPartId(p.PartId) and isFinite(p.OffsetX) and isFinite(p.OffsetY) and isFinite(p.OffsetZ) and isFinite(p.YawDeg) then
			if spawnTrapInternal(player, p.PartId, origin + Vector3.new(p.OffsetX, p.OffsetY, p.OffsetZ), p.YawDeg) then loaded += 1 end
		end
	end
	notifyOwner(player.UserId)
	return loaded
end

function ContraptionService.SetMaxTrapsProvider(fn: ((Player) -> number)?)
	depsRef.GetMaxTrapsForPlayer = fn
end
function ContraptionService.GetPlayerMaxTraps(player: Player): number
	return getMaxCapForUserId(player.UserId)
end
function ContraptionService.GetPlayerTrapCount(player: Player): number
	local count = 0
	for _, rec in allTraps do
		if rec.OwnerUserId == player.UserId and rec.Model.Parent then count += 1 end
	end
	return count
end
function ContraptionService.ClearZone(zone: string)
	local affected: { [number]: boolean } = {}
	for i = #allTraps, 1, -1 do
		if allTraps[i].Zone == zone then affected[allTraps[i].OwnerUserId] = true; removeRecord(allTraps[i]) end
	end
	for uid in affected do notifyOwner(uid) end
end
function ContraptionService.ClearAll()
	local affected: { [number]: boolean } = {}
	for i = #allTraps, 1, -1 do affected[allTraps[i].OwnerUserId] = true; removeRecord(allTraps[i]) end
	TrapPhysicsRunner.ClearAll()
	for uid in affected do notifyOwner(uid) end
end
function ContraptionService.OnPlayerRemoving(player: Player)
	lastPlaceTime[player.UserId] = nil
	ContraptionService.RemoveTrap(player, "ALL")
end

function ContraptionService.Init(deps: ServiceDeps?)
	depsRef = deps or {}
	TrapPhysicsRunner.Init(depsRef)
	if placeConn then placeConn:Disconnect() end
	if removeConn then removeConn:Disconnect() end
	placeConn = Remotes.get(Remotes.Names.RequestPlaceTrap).OnServerEvent:Connect(function(player: Player, partId: unknown, worldPos: unknown, yawDeg: unknown)
		if type(partId) ~= "string" or typeof(worldPos) ~= "Vector3" or type(yawDeg) ~= "number" then return end
		ContraptionService.PlaceTrap(player, partId :: Types.TrapPartId, worldPos, yawDeg)
	end)
	removeConn = Remotes.get(Remotes.Names.RequestRemoveTrap).OnServerEvent:Connect(function(player: Player, trapId: unknown)
		if trapId ~= nil and type(trapId) ~= "string" then return end
		ContraptionService.RemoveTrap(player, trapId :: string?)
	end)
end

return ContraptionService
