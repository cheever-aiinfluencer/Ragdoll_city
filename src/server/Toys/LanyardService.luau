--!strict
-- Server-authoritative Hold-R Lanyard: AlignPosition + RopeConstraint drag, directional Throw, and persistent Tie.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local ToyPhysicsUtil = require(script.Parent.ToyPhysicsUtil)

type ActiveLanyard = {
	Player: Player, TargetPart: BasePart, TargetModel: Model?, IsDummy: boolean, HandPart: BasePart,
	HandAtt: Attachment, TargetAtt: Attachment, AlignPos: AlignPosition, Rope: RopeConstraint,
	LastRagdollRefresh: number, Conns: { RBXScriptConnection },
}

local MAX_DRAG_DIST, MAX_ATTACH_MASS, ATTACH_COOLDOWN, UPDATE_MIN_INTERVAL = 65, 380, 0.14, 0.03
local TIE_LIFETIME_SEC, MAX_ACTIVE_TIES, THROW_SPEED = 18, 24, 98
local SLAM_LIMBS = { "Head", "UpperTorso", "Torso", "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local LanyardService = {}
local initialized = false
local deps: ToyPhysicsUtil.ToyDeps & { [string]: any } = {}
local activeByPlayer: { [Player]: ActiveLanyard } = {}
local lastAttachAt: { [Player]: number }, lastUpdateAt: { [Player]: number } = {}, {}
local activeTies: { { Instance } } = {}
local actionRemote: RemoteEvent?, stateRemote: RemoteEvent?, cashBurstRemote: RemoteEvent? = nil, nil, nil
local serverConns: { RBXScriptConnection } = {}

local function isFiniteVec(v: unknown): boolean
	if typeof(v) ~= "Vector3" then return false end
	local vec = v :: Vector3
	return vec == vec and vec.Magnitude < 1e5
end

local function getPlayerParts(player: Player): (Model?, BasePart?, BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil, nil, nil end
	local hum, hrp = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then return nil, nil, nil, nil end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or hrp
	return char, hrp, if hand and hand:IsA("BasePart") then hand else hrp, hum
end

local function findDummyModel(part: BasePart): Model?
	local tagged = ToyPhysicsUtil.FindTagged(part, "IsDummy")
	if tagged then return tagged end
	local m = part:FindFirstAncestorOfClass("Model")
	return if m and m ~= workspace and m:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(m) then m else nil
end

local function isValidAttachTarget(player: Player, part: unknown, hrp: BasePart): (BasePart?, Model?, boolean)
	if typeof(part) ~= "Instance" or not (part :: Instance):IsA("BasePart") then return nil, nil, false end
	local bp = part :: BasePart
	if not bp:IsDescendantOf(workspace) or bp.Anchored then return nil, nil, false end
	if player.Character and bp:IsDescendantOf(player.Character) then return nil, nil, false end
	local model = bp:FindFirstAncestorOfClass("Model")
	if model and Players:GetPlayerFromCharacter(model) then return nil, nil, false end
	if (bp.Position - hrp.Position).Magnitude > MAX_DRAG_DIST then return nil, nil, false end
	local dummy = findDummyModel(bp)
	if dummy then
		local prefer = dummy:FindFirstChild("UpperTorso") or dummy:FindFirstChild("Torso") or dummy:FindFirstChild("HumanoidRootPart")
		return if prefer and prefer:IsA("BasePart") and not prefer.Anchored then prefer else bp, dummy, true
	end
	if bp.AssemblyMass > MAX_ATTACH_MASS then return nil, nil, false end
	return bp, if model and model ~= workspace then model else nil, false
end

local function triggerVoiceBark(dummy: Model, kind: string)
	local voice = (deps :: any).NpcVoice or (deps :: any).VoiceService or (deps :: any).Voice
	local fn = if voice then (voice.PlayBark or voice.TriggerBark or voice.Speak) else nil
	if type(fn) == "function" then pcall(fn, dummy, kind) end
end
local function broadcastState(payload: { [string]: any }) if stateRemote then stateRemote:FireAllClients(payload) end end

local function attachSlamConns(player: Player, dummy: Model, minSpeed: number, maxHits: number?): { RBXScriptConnection }
	local conns: { RBXScriptConnection } = {}
	local lastSlamAt, hits = 0, 0
	local function onLimbTouch(limbPart: BasePart, other: BasePart)
		if not dummy.Parent or not other.CanCollide or other:IsDescendantOf(dummy) then return end
		if player.Character and other:IsDescendantOf(player.Character) then return end
		if maxHits and hits >= maxHits then return end
		local now = os.clock()
		if (now - lastSlamAt) < 0.22 then return end
		local vel = limbPart.AssemblyLinearVelocity
		local spd = vel.Magnitude
		if spd < minSpeed then return end
		lastSlamAt = now
		hits += 1
		local dmg = math.clamp((spd - 16) * 0.92, 16, 74)
		dummy:SetAttribute("_PendingHitKind", "Impact")
		dummy:SetAttribute("_PendingHitPos", limbPart.Position)
		dummy:SetAttribute("_PendingHitNormal", if spd > 0.01 then -vel.Unit else Vector3.yAxis)
		ToyPhysicsUtil.ApplyDamage(deps, dummy, limbPart, dmg, vel, player)
	end
	for _, limbName in SLAM_LIMBS do
		local p = dummy:FindFirstChild(limbName)
		if p and p:IsA("BasePart") then
			table.insert(conns, p.Touched:Connect(function(other: BasePart)
				onLimbTouch(p, other)
			end))
		end
	end
	return conns
end

local function releasePlayer(player: Player, silent: boolean?)
	local state = activeByPlayer[player]
	if not state then return end
	activeByPlayer[player] = nil
	if state.IsDummy and state.TargetModel and state.TargetModel.Parent then
		state.TargetModel:SetAttribute("IsTethered", false)
	end
	for _, conn in state.Conns do conn:Disconnect() end
	for _, inst in { state.AlignPos, state.Rope, state.HandAtt, state.TargetAtt } :: { Instance } do if inst.Parent then inst:Destroy() end end
	if not silent then broadcastState({ Action = "Released", UserId = player.UserId }) end
end

local function handleAttach(player: Player, targetPart: unknown, worldPos: unknown)
	local now = os.clock()
	if lastAttachAt[player] and (now - lastAttachAt[player]) < ATTACH_COOLDOWN then return end
	lastAttachAt[player] = now
	local _, hrp, handPart, hum = getPlayerParts(player)
	if not hrp or not handPart or not hum then broadcastState({ Action = "Rejected", UserId = player.UserId }); return end
	local dragPart, targetModel, isDummy = isValidAttachTarget(player, targetPart, hrp)
	if not dragPart then broadcastState({ Action = "Rejected", UserId = player.UserId }); return end

	releasePlayer(player, true)
	if isDummy and targetModel then
		targetModel:SetAttribute("IsTethered", true)
		ToyPhysicsUtil.EnterRagdoll(deps, targetModel, 8.0)
		triggerVoiceBark(targetModel, "Grab")
	end
	pcall(function() dragPart:SetNetworkOwner(nil) end)

	local localOffset = Vector3.zero
	if isFiniteVec(worldPos) and ((worldPos :: Vector3) - dragPart.Position).Magnitude <= 4.5 then
		localOffset = dragPart.CFrame:VectorToObjectSpace((worldPos :: Vector3) - dragPart.Position)
	end
	local handAtt, targetAtt = ToyPhysicsUtil.MakeAtt("LanyardHandAtt", handPart, Vector3.zero), ToyPhysicsUtil.MakeAtt("LanyardTargetAtt", dragPart, localOffset)

	local align = Instance.new("AlignPosition")
	align.Name, align.Mode, align.Attachment0 = "LanyardAlignPos", Enum.PositionAlignmentMode.OneAttachment, targetAtt
	align.Position, align.MaxForce = dragPart.Position + Vector3.new(0, 1.5, 0), math.clamp(dragPart.AssemblyMass * 2600, 18000, 120000)
	align.MaxVelocity, align.Responsiveness, align.Parent = 95, 22, dragPart

	local rope = ToyPhysicsUtil.MakeRope(handAtt, targetAtt, math.clamp((dragPart.Position - handPart.Position).Magnitude + 4, 14, MAX_DRAG_DIST), 0.14, BrickColor.new("New Yeller"), dragPart)
	local conns: { RBXScriptConnection } = {
		dragPart.AncestryChanged:Connect(function(_, p) if not p then releasePlayer(player) end end),
		handPart.AncestryChanged:Connect(function(_, p) if not p then releasePlayer(player) end end),
		hum.Died:Connect(function() releasePlayer(player) end),
		player.CharacterRemoving:Connect(function() releasePlayer(player) end),
	}
	if isDummy and targetModel then
		for _, sc in attachSlamConns(player, targetModel, 32, nil) do
			table.insert(conns, sc)
		end
	end
	activeByPlayer[player] = {
		Player = player, TargetPart = dragPart, TargetModel = targetModel, IsDummy = isDummy, HandPart = handPart,
		HandAtt = handAtt, TargetAtt = targetAtt, AlignPos = align, Rope = rope, LastRagdollRefresh = now, Conns = conns,
	}
	broadcastState({ Action = "Attached", UserId = player.UserId, TargetPart = dragPart, TargetModel = targetModel, HandPart = handPart })
end

local function handleUpdate(player: Player, worldPos: unknown)
	local state = activeByPlayer[player]
	if not state or not isFiniteVec(worldPos) then return end
	local now = os.clock()
	if lastUpdateAt[player] and (now - lastUpdateAt[player]) < UPDATE_MIN_INTERVAL then return end
	lastUpdateAt[player] = now
	local _, hrp = getPlayerParts(player)
	if not hrp or not state.TargetPart.Parent or state.TargetPart.Anchored then releasePlayer(player); return end
	local delta = (worldPos :: Vector3) - hrp.Position
	if delta.Magnitude > MAX_DRAG_DIST then delta = delta.Unit * MAX_DRAG_DIST end
	local desired = hrp.Position + Vector3.new(delta.X, math.clamp(delta.Y, -12, 42), delta.Z)
	state.AlignPos.Position = desired
	state.Rope.Length = math.clamp((desired - state.HandPart.Position).Magnitude + 6, 16, MAX_DRAG_DIST)
	if state.IsDummy and state.TargetModel and (now - state.LastRagdollRefresh) >= 5.0 then
		state.LastRagdollRefresh = now; ToyPhysicsUtil.EnterRagdoll(deps, state.TargetModel, 8.0)
	end
end

local function handleThrow(player: Player, dir: unknown)
	local state = activeByPlayer[player]
	if not state then return end
	local _, hrp = getPlayerParts(player)
	local targetPart, targetModel, isDummy = state.TargetPart, state.TargetModel, state.IsDummy
	releasePlayer(player, true)
	if not targetPart.Parent or targetPart.Anchored then broadcastState({ Action = "Released", UserId = player.UserId }); return end

	local aimDir = if isFiniteVec(dir) and (dir :: Vector3).Magnitude > 0.01 then (dir :: Vector3).Unit elseif hrp then hrp.CFrame.LookVector else Vector3.new(0, 0, -1)
	local launchDir, clampedMass, startPos = (aimDir + Vector3.new(0, 0.32, 0)).Unit, math.clamp(targetPart.AssemblyMass, 2, 45), targetPart.Position
	if isDummy and targetModel then
		ToyPhysicsUtil.EnterRagdoll(deps, targetModel, 7.0)
		targetModel:SetAttribute("_PendingHitKind", "Impact")
		targetModel:SetAttribute("ThrowOwner", player.UserId)
		targetModel:SetAttribute("ThrownAt", os.clock())
		targetModel:SetAttribute("_PendingHitPos", startPos)
		targetModel:SetAttribute("_PendingHitNormal", -launchDir)
		ToyPhysicsUtil.ApplyDamage(deps, targetModel, targetPart, 10, launchDir * THROW_SPEED, player)
		ToyPhysicsUtil.AlertNearby(deps, startPos, 38, "Assault", player.Character)
		triggerVoiceBark(targetModel, "Throw")
		local throwConns = attachSlamConns(player, targetModel, 28, 2)
		task.delay(2.4, function()
			for _, tc in throwConns do tc:Disconnect() end
		end)
	end
	targetPart:ApplyImpulse(launchDir * THROW_SPEED * clampedMass)
	targetPart:ApplyAngularImpulse(Vector3.new(10, 14, -8) * clampedMass * 0.25)

	broadcastState({ Action = "Thrown", UserId = player.UserId, Position = startPos, TargetPart = targetPart, Direction = launchDir })
	if deps.OnStuntEvent then deps.OnStuntEvent(player, "LanyardThrow", { Position = startPos, Target = targetModel }) end
	task.delay(0.95, function()
		if not targetPart.Parent then return end
		local endPos, dist = targetPart.Position, (targetPart.Position - startPos).Magnitude
		if dist < 8 then return end
		local cash = math.clamp(math.round(dist * 1.4), 15, 140)
		if cashBurstRemote then cashBurstRemote:FireAllClients(endPos, cash, string.format("LANYARD %dM!", math.round(dist))) end
		if deps.OnStuntEvent then deps.OnStuntEvent(player, "LanyardLaunch", { Distance = dist, Cash = cash, Position = endPos, Target = targetModel }) end
	end)
end

local function handleTie(player: Player, targetPartB: unknown, worldPosB: unknown)
	local state = activeByPlayer[player]
	if not state then return end
	local _, hrp = getPlayerParts(player)
	if not hrp or typeof(targetPartB) ~= "Instance" or not (targetPartB :: Instance):IsA("BasePart") then return end
	local partB, partA, localOffsetA = targetPartB :: BasePart, state.TargetPart, state.TargetAtt.Position
	if not partA.Parent or not partB:IsDescendantOf(workspace) or partB == partA then return end
	if player.Character and partB:IsDescendantOf(player.Character) then return end
	if (partB.Position - hrp.Position).Magnitude > MAX_DRAG_DIST or (partB.Position - partA.Position).Magnitude > 48 then return end

	releasePlayer(player, true)
	local localOffsetB = if isFiniteVec(worldPosB) and ((worldPosB :: Vector3) - partB.Position).Magnitude <= 5
		then partB.CFrame:VectorToObjectSpace((worldPosB :: Vector3) - partB.Position) else Vector3.zero
	local attA, attB = ToyPhysicsUtil.MakeAtt("LanyardTieA", partA, localOffsetA), ToyPhysicsUtil.MakeAtt("LanyardTieB", partB, localOffsetB)
	local rope = ToyPhysicsUtil.MakeRope(attA, attB, math.clamp((attA.WorldPosition - attB.WorldPosition).Magnitude, 3, 28), 0.16, BrickColor.new("Bright orange"), partA)
	local bundle: { Instance } = { rope, attA, attB }
	table.insert(activeTies, bundle)
	while #activeTies > MAX_ACTIVE_TIES do
		local oldest = table.remove(activeTies, 1)
		if oldest then for _, inst in oldest do if inst.Parent then inst:Destroy() end end end
	end
	for _, inst in bundle do Debris:AddItem(inst, TIE_LIFETIME_SEC) end
	local dummyB = findDummyModel(partB)
	require(script.Parent.StreetDrag)(player,partA,partB,rope)
	if dummyB then ToyPhysicsUtil.EnterRagdoll(deps, dummyB, 6.0) end
	if cashBurstRemote then cashBurstRemote:FireAllClients(partB.Position, 20, "TIED UP!") end
	if deps.OnStuntEvent then deps.OnStuntEvent(player, "LanyardTie", { Position = partB.Position }) end
	broadcastState({ Action = "Tied", UserId = player.UserId, PartA = partA, PartB = partB })
end

function LanyardService.Init(inDeps: (ToyPhysicsUtil.ToyDeps & { [string]: any })?)
	if initialized then return end
	initialized, deps = true, inDeps or {}
	actionRemote, stateRemote, cashBurstRemote = Remotes.get(Remotes.Names.RequestLanyardAction), Remotes.get(Remotes.Names.LanyardStateEvent), Remotes.get(Remotes.Names.CashBurstEvent)
	table.insert(serverConns, (actionRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player, action: unknown, p1: unknown, p2: unknown, p3: unknown)
		if type(action) ~= "string" then return end
		if action == "Attach" then handleAttach(player, p1, p2) elseif action == "Update" then handleUpdate(player, p2 or p1)
		elseif action == "Throw" then handleThrow(player, p3 or p2) elseif action == "Tie" then handleTie(player, p1, p2)
		elseif action == "Release" then releasePlayer(player) end
	end))
	table.insert(serverConns, Players.PlayerRemoving:Connect(function(player: Player) releasePlayer(player, true); lastAttachAt[player] = nil; lastUpdateAt[player] = nil end))
	table.insert(serverConns, RunService.Heartbeat:Connect(function()
		for player, state in activeByPlayer do
			local _, hrp = getPlayerParts(player)
			if not hrp or not state.TargetPart.Parent or state.TargetPart.Anchored or (state.TargetPart.Position - hrp.Position).Magnitude > (MAX_DRAG_DIST + 10) then releasePlayer(player) end
		end
	end))
end
function LanyardService.ReleasePlayer(player: Player) releasePlayer(player) end
function LanyardService.IsPlayerHolding(player: Player): boolean return activeByPlayer[player] ~= nil end
function LanyardService.Destroy()
	initialized = false
	for player in activeByPlayer do releasePlayer(player, true) end
	for _, c in serverConns do c:Disconnect() end
	table.clear(serverConns); table.clear(lastAttachAt); table.clear(lastUpdateAt)
end

return LanyardService
