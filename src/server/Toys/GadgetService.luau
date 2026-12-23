--!strict
-- Attachable physics gadgets (TetherRope, Balloon, MiniRocket, Magnet) with FIFO cap & Debris cleanup.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("ToyPhysicsUtil") :: ModuleScript)
local Bounties = require(script.Parent.Parent:WaitForChild("Vehicles"):WaitForChild("Bounties") :: ModuleScript)

export type GadgetDeps = Util.ToyDeps
type GadgetRecord = { Instances: { Instance }, Cleanup: (() -> ())?, ExpiresAt: number }
type PendingAnchor = {
	Part: BasePart,
	Att: Attachment,
	Marker: BasePart,
	CreatedAt: number,
	Token: number,
	Character: Model?,
}
type MagnetNode = { Puck: BasePart, ExpiresAt: number }

local BALLOON_COLORS = {
	Color3.fromRGB(255, 72, 120), Color3.fromRGB(72, 224, 255),
	Color3.fromRGB(255, 224, 66), Color3.fromRGB(130, 255, 96), Color3.fromRGB(210, 110, 255),
}
local TETHER_LIFE, TETHER_PIN_TIMEOUT, BALLOON_LIFE, ROCKET_LIFE, MAGNET_LIFE = 18, 12, 10, 2.2, 6.0
local MAGNET_RADIUS, MAGNET_TICK = 24, 0.1

local GadgetService = {}
local depsRef: GadgetDeps = {}
local gadgetFolder: Folder?, fxRemote: RemoteEvent? = nil, nil
local activeGadgets: { GadgetRecord }, activeMagnets: { MagnetNode } = {}, {}
local pendingTethers: { [Player]: PendingAnchor } = {}
local heartbeatConn: RBXScriptConnection?, removingConn: RBXScriptConnection? = nil, nil
local magnetAccum, tetherTokenSeq = 0, 0

local function getFolder(): Folder
	if not gadgetFolder or not gadgetFolder.Parent then gadgetFolder = Util.GetFolder("ToyGadgets") end
	return gadgetFolder :: Folder
end
local function fireFx(kind: string, pos: Vector3, dir: Vector3?, extra: any?)
	if fxRemote then fxRemote:FireAllClients(kind, pos, dir, extra) end
end
local function destroyRecord(rec: GadgetRecord)
	if rec.Cleanup then rec.Cleanup() end
	for _, inst in rec.Instances do if inst.Parent then inst:Destroy() end end
	table.clear(rec.Instances)
end
local function trackGadget(instances: { Instance }, life: number, cleanup: (() -> ())?): GadgetRecord
	local now = os.clock()
	for i = #activeGadgets, 1, -1 do
		if now >= activeGadgets[i].ExpiresAt then destroyRecord(table.remove(activeGadgets, i) :: GadgetRecord) end
	end
	while #activeGadgets >= GameConfig.Limits.MaxAttachedGadgets do
		destroyRecord(table.remove(activeGadgets, 1) :: GadgetRecord)
	end
	for _, inst in instances do Debris:AddItem(inst, life) end
	local rec: GadgetRecord = { Instances = instances, Cleanup = cleanup, ExpiresAt = now + life }
	table.insert(activeGadgets, rec)
	return rec
end
local function emitTetherClear(player: Player, pos: Vector3?)
	fireFx("TetherClear", pos or Vector3.zero, nil, {
		Action = "TetherClear",
		OwnerUserId = player.UserId,
	})
end

local function clearPending(player: Player, keepInstances: boolean?)
	local prev = pendingTethers[player]
	if not prev then return end
	local lastPos = if prev.Att.Parent then prev.Att.WorldPosition elseif prev.Marker.Parent then prev.Marker.Position else Vector3.zero
	pendingTethers[player] = nil
	if not keepInstances then
		if prev.Marker.Parent then prev.Marker:Destroy() end
		if prev.Att.Parent then prev.Att:Destroy() end
	end
	emitTetherClear(player, lastPos)
end

local function performLassoYank(player: Player, prev: PendingAnchor, fallbackOrigin: Vector3): boolean
	local posA = if prev.Att.Parent then prev.Att.WorldPosition else prev.Part.Position
	local char = player.Character
	local pRoot = if char then (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")) else nil
	local playerPos = if pRoot and pRoot:IsA("BasePart") then pRoot.Position else fallbackOrigin
	local endPos = playerPos + Vector3.new(0, 1.2, 0)
	local toPlayer = playerPos - posA
	local dist = toPlayer.Magnitude
	local flat = Vector3.new(toPlayer.X, 0, toPlayer.Z)
	local inward = if flat.Magnitude > 0.1 then flat.Unit elseif dist > 0.1 then toPlayer.Unit else Vector3.yAxis
	local dummyA = Util.FindTagged(prev.Part, "IsDummy")

	if dummyA then
		local hum = dummyA:FindFirstChildOfClass("Humanoid")
		if hum and hum.Sit then hum.Sit = false end
		local pullSpeed = math.clamp(46 + dist * 1.1, 55, 105)
		local yankVel = (inward * 0.86 + Vector3.new(0, 0.51, 0)).Unit * pullSpeed
		local yankPart = if prev.Part.Parent and prev.Part:IsDescendantOf(dummyA) then prev.Part else (Util.GetRoot(dummyA) or prev.Part)
		Util.EnterRagdoll(depsRef, dummyA, 3.8, yankVel, yankPart)
		Util.AlertNearby(depsRef, posA, 26, "RagdollHit", player)
		if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "TetherYank", { Position = posA, Target = dummyA }) end
		clearPending(player)
		fireFx("TetherYank", posA, inward, {
			Action = "TetherYank",
			OwnerUserId = player.UserId,
			StartPos = posA,
			EndPos = endPos,
		})
		return true
	elseif not prev.Part.Anchored then
		local mass = math.clamp(prev.Part.AssemblyMass, 1, 80)
		local pullSpeed = math.clamp(38 + dist * 1.0, 46, 92)
		local pullDir = (inward * 0.85 + Vector3.new(0, 0.52, 0)).Unit
		prev.Part:ApplyImpulse(pullDir * math.clamp(mass * pullSpeed, 65, 5200))
		local veh = Util.FindTagged(prev.Part, "IsVehicle")
		if veh then
			veh:SetAttribute("HitCount", (tonumber(veh:GetAttribute("HitCount")) or 0) + 1)
			Bounties.recordVehicleAssist(player, veh, "Police")
		end
		if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "TetherYank", { Position = posA }) end
		clearPending(player)
		fireFx("TetherYank", posA, inward, {
			Action = "TetherYank",
			OwnerUserId = player.UserId,
			StartPos = posA,
			EndPos = endPos,
		})
		return true
	end

	-- Anchored wall/floor on open-air or same-part Press 2: cleanly cancel pin
	clearPending(player)
	return true
end

local function useTetherRope(player: Player, hitPart: BasePart?, hitPos: Vector3?, fallbackOrigin: Vector3): boolean
	local prev = pendingTethers[player]
	if prev and (os.clock() - prev.CreatedAt > TETHER_PIN_TIMEOUT or not prev.Part.Parent or not prev.Att.Parent or prev.Character ~= player.Character) then
		clearPending(player)
		prev = nil
	end

	-- Press 1: Pin Point A
	if not prev then
		if not hitPart or not hitPos then return false end
		local localOffset = hitPart.CFrame:PointToObjectSpace(hitPos)
		local marker = Util.MakePart("TetherPin", Enum.PartType.Ball, Vector3.new(0.45, 0.45, 0.45), Color3.fromRGB(255, 215, 40), Enum.Material.Neon, CFrame.new(hitPos), getFolder())
		marker.Massless = true; Util.WeldTo(marker, hitPart)
		local att = Util.MakeAtt("TetherAtt", hitPart, localOffset)
		tetherTokenSeq += 1
		local token = tetherTokenSeq
		local anchor: PendingAnchor = {
			Part = hitPart,
			Att = att,
			Marker = marker,
			CreatedAt = os.clock(),
			Token = token,
			Character = player.Character,
		}
		pendingTethers[player] = anchor
		task.delay(TETHER_PIN_TIMEOUT, function()
			local cur = pendingTethers[player]
			if cur and cur.Token == token then
				clearPending(player)
			end
		end)
		fireFx("TetherPin", hitPos, nil, {
			Action = "TetherPin",
			OwnerUserId = player.UserId,
			Part = hitPart,
			Position = hitPos,
			LocalOffset = localOffset,
		})
		return true
	end

	-- Press 2: Open air, same part, or same dummy -> Lasso Yank (or clear anchored pin)
	local dA = Util.FindTagged(prev.Part, "IsDummy")
	local dB = if hitPart then Util.FindTagged(hitPart, "IsDummy") else nil
	local isOpenAir = (hitPart == nil or hitPos == nil)
	local isSameTarget = (hitPart ~= nil and hitPart == prev.Part) or (dA ~= nil and dB ~= nil and dA == dB)
	if isOpenAir or isSameTarget then
		return performLassoYank(player, prev, fallbackOrigin)
	end

	-- Press 2: Tie Point A -> Point B
	local targetPart = hitPart :: BasePart
	local targetPos = hitPos :: Vector3
	local marker = Util.MakePart("TetherPin", Enum.PartType.Ball, Vector3.new(0.45, 0.45, 0.45), Color3.fromRGB(255, 215, 40), Enum.Material.Neon, CFrame.new(targetPos), getFolder())
	marker.Massless = true; Util.WeldTo(marker, targetPart)
	local att = Util.MakeAtt("TetherAtt", targetPart, targetPart.CFrame:PointToObjectSpace(targetPos))
	clearPending(player, true)

	local posA = prev.Att.WorldPosition
	local dist = (targetPos - posA).Magnitude
	local rope = Util.MakeRope(prev.Att, att, math.clamp(dist * 0.78, 3, 45), 0.14, BrickColor.new("Bright yellow"), prev.Part)
	local pullDir = if dist > 0.1 then (targetPos - posA).Unit else Vector3.yAxis
	if dA then Util.EnterRagdoll(depsRef, dA, 4.0, pullDir * 24, prev.Part) end
	if dB then Util.EnterRagdoll(depsRef, dB, 4.0, -pullDir * 24, targetPart) end
	if (dA or dB) and depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "TetherLink", { Position = targetPos }) end
	trackGadget({ prev.Marker, prev.Att, marker, att, rope }, TETHER_LIFE)
	require(script.Parent.StreetDrag)(player,prev.Part,targetPart,rope)
	fireFx("TetherLink", targetPos, pullDir, { Action = "TetherLink", OwnerUserId = player.UserId, StartPos = posA, EndPos = targetPos })
	return true
end

local function useBalloon(hitPart: BasePart, hitPos: Vector3): boolean
	local dummy = Util.FindTagged(hitPart, "IsDummy")
	local attach = if dummy and hitPart.Name == "HumanoidRootPart" then (dummy:FindFirstChild("Torso") :: BasePart? or hitPart) else hitPart
	local col = BALLOON_COLORS[math.random(1, #BALLOON_COLORS)]
	local balloon = Util.MakePart("LiftBalloon", Enum.PartType.Ball, Vector3.new(2.2, 2.5, 2.2), col, Enum.Material.Neon, CFrame.new(hitPos + Vector3.new(0, 3.6, 0)), getFolder())
	balloon.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0.2, 0.5)
	pcall(function() balloon:SetNetworkOwner(nil) end)
	local attB = Util.MakeAtt("BalloonAtt", balloon, Vector3.new(0, -1.1, 0))
	local attT = Util.MakeAtt("BalloonTargetAtt", attach, attach.CFrame:PointToObjectSpace(hitPos))
	local rope = Util.MakeRope(attB, attT, 3.4, 0.06, BrickColor.new("Institutional white"), balloon)
	local bf = Util.MakeForce(attB, Vector3.new(0, balloon:GetMass() * workspace.Gravity * 2.4, 0), Enum.ActuatorRelativeTo.World, true, balloon)
	local insts: { Instance } = { balloon, attB, attT, rope, bf }
	if not attach.Anchored then
		if dummy then Util.EnterRagdoll(depsRef, dummy, 6.5, Vector3.new(0, 14, 0), attach) end
		local lift = Vector3.new(0, math.clamp(attach.AssemblyMass * workspace.Gravity * 1.28, 160, 3600), 0)
		table.insert(insts, Util.MakeForce(attT, lift, Enum.ActuatorRelativeTo.World, true, attach))
	end
	trackGadget(insts, BALLOON_LIFE)
	fireFx("BalloonAttach", hitPos)
	task.delay(BALLOON_LIFE - 0.08, function() if balloon.Parent then fireFx("BalloonPop", balloon.Position) end end)
	return true
end

local function useMiniRocket(player: Player, hitPart: BasePart, hitPos: Vector3, dir: Vector3): boolean
	local thrustDir = (dir * 0.78 + Vector3.new(0, 0.22, 0)).Unit
	local cf = CFrame.lookAt(hitPos, hitPos + thrustDir) * CFrame.Angles(0, math.rad(90), 0)
	local rocket = Util.MakePart("MiniRocket", Enum.PartType.Cylinder, Vector3.new(1.8, 0.65, 0.65), Color3.fromRGB(225, 42, 42), Enum.Material.Metal, cf, getFolder())
	local fire = Instance.new("Fire"); fire.Size, fire.Heat, fire.Parent = 3, 12, rocket
	local att, dummy = Util.MakeAtt("RocketAtt", rocket), Util.FindTagged(hitPart, "IsDummy")
	local thrustMag = rocket:GetMass() * 145
	if not hitPart.Anchored then
		rocket.Massless = true; Util.WeldTo(rocket, hitPart)
		if dummy then Util.EnterRagdoll(depsRef, dummy, 4.5, thrustDir * 26, hitPart) end
		thrustMag = math.clamp(hitPart.AssemblyMass * 135, 420, 9000)
	else pcall(function() rocket:SetNetworkOwner(nil) end) end
	local vf = Util.MakeForce(att, Vector3.new(thrustMag, 0, 0), Enum.ActuatorRelativeTo.Attachment0, false, rocket)
	local rec = trackGadget({ rocket, att, vf }, ROCKET_LIFE + 0.15)
	fireFx("RocketAttach", hitPos, thrustDir)
	task.delay(ROCKET_LIFE, function()
		if not rocket.Parent then return end
		local pos = rocket.Position
		fireFx("RocketBoom", pos); Util.AlertNearby(depsRef, pos, 32, "Explosion", player)
		if hitPart.Parent and not hitPart.Anchored and not dummy then
			hitPart:ApplyImpulse(Vector3.new(0, math.clamp(hitPart.AssemblyMass * 45, 80, 4500), 0))
		end
		Util.RadialDummyBlast(depsRef, pos, 14, 78, 34, 4.2, player)
		require(script.Parent.ElementalEffects).Ignite(depsRef,fireFx,getFolder(),player,pos,14)
		if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "RocketLaunch", { Position = pos }) end
		destroyRecord(rec)
	end)
	return true
end

local function useMagnet(hitPart: BasePart, hitPos: Vector3, normal: Vector3): boolean
	local nrm = if normal.Magnitude > 0.01 then normal else Vector3.yAxis
	local cf = CFrame.lookAt(hitPos + nrm * 0.25, hitPos + nrm * 1.25) * CFrame.Angles(0, math.rad(90), 0)
	local puck = Util.MakePart("ChaosMagnet", Enum.PartType.Cylinder, Vector3.new(0.45, 1.35, 1.35), Color3.fromRGB(0, 225, 255), Enum.Material.Neon, cf, getFolder())
	puck.Massless = true; Util.WeldTo(puck, hitPart)
	local light = Instance.new("PointLight"); light.Color, light.Range, light.Brightness, light.Parent = Color3.fromRGB(255, 65, 90), 12, 2.2, puck
	local node: MagnetNode = { Puck = puck, ExpiresAt = os.clock() + MAGNET_LIFE }
	table.insert(activeMagnets, node)
	trackGadget({ puck }, MAGNET_LIFE, function()
		local idx = table.find(activeMagnets, node)
		if idx then table.remove(activeMagnets, idx) end
	end)
	fireFx("MagnetAttach", hitPos, nrm); return true
end

local function stepMagnets()
	local now, params = os.clock(), OverlapParams.new()
	params.MaxParts, params.FilterType, params.FilterDescendantsInstances = 24, Enum.RaycastFilterType.Exclude, { getFolder() }
	for i = #activeMagnets, 1, -1 do
		local node = activeMagnets[i]
		if now >= node.ExpiresAt or not node.Puck.Parent then table.remove(activeMagnets, i); continue end
		local pos = node.Puck.Position
		Util.ForEachDummyNear(pos, MAGNET_RADIUS, function(d, root, delta)
			if delta.Magnitude > 2.6 then Util.EnterRagdoll(depsRef, d, 2.2, (-delta.Unit + Vector3.new(0, 0.18, 0)).Unit * 24, root) end
		end)
		for _, part in workspace:GetPartBoundsInRadius(pos, MAGNET_RADIUS, params) do
			if Util.IsLooseProp(part) and (pos - part.Position).Magnitude > 2.2 then
				part:ApplyImpulse((pos - part.Position).Unit * math.clamp(part.AssemblyMass * 22, 10, 650))
			end
		end
	end
end

function GadgetService.UseGadget(player: Player, toyId: Types.GadgetId, origin: Vector3, dir: Vector3): boolean
	if depsRef.CanUseToy and not depsRef.CanUseToy(player, toyId) then return false end
	local spec = (GameConfig.Toys.Catalog :: { [string]: any })[toyId]
	if not spec or spec.Kind ~= "Gadget" then return false end
	local safeOrigin, unitDir = Util.ValidateAim(player, origin, dir)
	if not safeOrigin or not unitDir then return false end
	local hit = Util.RaycastAim(player, safeOrigin, unitDir, spec.Range, { getFolder() })
	local part = if hit and hit.Instance:IsA("BasePart") then hit.Instance :: BasePart else nil
	local hitPos = if hit then hit.Position else nil
	if toyId == "TetherRope" then
		return useTetherRope(player, part, hitPos, safeOrigin)
	end
	if not part or not hitPos or not hit then return false end
	if toyId == "Balloon" then return useBalloon(part, hitPos)
	elseif toyId == "MiniRocket" then return useMiniRocket(player, part, hitPos, unitDir)
	elseif toyId == "Magnet" then return useMagnet(part, hitPos, hit.Normal) end
	return false
end

function GadgetService.ClearAll()
	for i = #activeGadgets, 1, -1 do destroyRecord(activeGadgets[i]) end
	table.clear(activeGadgets); table.clear(activeMagnets)
	local playersToClear: { Player } = {}
	for player in pendingTethers do table.insert(playersToClear, player) end
	for _, player in playersToClear do clearPending(player) end
	if gadgetFolder and gadgetFolder.Parent then gadgetFolder:ClearAllChildren() end
end
function GadgetService.Init(deps: GadgetDeps?)
	depsRef = deps or {}
	fxRemote = Remotes.get(Remotes.Names.ToyFxEvent); getFolder()
	if not removingConn then
		removingConn = Players.PlayerRemoving:Connect(function(p: Player)
			clearPending(p)
		end)
	end
	if not heartbeatConn then
		heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
			if #activeMagnets == 0 then return end
			magnetAccum += dt; if magnetAccum < MAGNET_TICK then return end
			magnetAccum = 0; stepMagnets()
		end)
	end
end
return GadgetService
