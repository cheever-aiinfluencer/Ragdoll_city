--!strict
-- Server-authoritative grab, drag, and throw handler for dummies and grabbable props.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)

type RagdollRigLike = {
	EnterRagdoll: (model: Model, duration: number?, impulse: Vector3?, hitPart: BasePart?) -> (),
	SetGrabbed: (model: Model, grabbed: boolean) -> (),
}
type LimbDamageLike = {
	ApplyLimbDamage: (model: Model, partOrLimb: BasePart | string, amount: number, impulse: Vector3?, attacker: Player?) -> (),
}
export type GrabServiceDeps = {
	RagdollRig: RagdollRigLike,
	LimbDamage: LimbDamageLike?,
	OnGrabThrow: ((player: Player, target: Instance, velocity: Vector3) -> ())?,
	OnStuntEvent: ((eventName: string, player: Player?, data: { [string]: any }?) -> ())?,
}
type GrabSession = {
	player: Player, targetPart: BasePart, dummyModel: Model?, targetKey: Instance,
	attachment: Attachment, alignPos: AlignPosition, alignOri: AlignOrientation?,
	expiresAt: number, destroyingConn: RBXScriptConnection,
}

local MAX_HOLD_SEC, UPDATE_RATE_LIMIT = 18, 0.03
local GrabService = {}
local deps: GrabServiceDeps? = nil
local initialized = false
local playerSessions: { [Player]: GrabSession } = {}
local targetOwners: { [Instance]: Player } = {}
local lastActionTime: { [Player]: number } = {}
local lastUpdateTime: { [Player]: number } = {}

local function isFiniteVec(v: any): boolean
	return typeof(v) == "Vector3" and v == v and (v :: Vector3).Magnitude < 1e5
end

local function getPlayerHrp(player: Player): BasePart?
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hum and hum.Health > 0 and hrp and hrp:IsA("BasePart") then hrp else nil
end

local function clampGrabPos(hrpPos: Vector3, pos: Vector3): Vector3
	local offset = pos - hrpPos
	if offset.Magnitude > GameConfig.Grab.MaxReachStuds then pos = hrpPos + offset.Unit * GameConfig.Grab.MaxReachStuds end
	local minY = WorldAnchors.Y.BaseplateTop + 1.5
	return if pos.Y < minY then Vector3.new(pos.X, minY, pos.Z) else pos
end

local function watchThrowImpact(player: Player, dummy: Model, part: BasePart, speed: number)
	local ld = if deps then deps.LimbDamage else nil
	if not ld then return end
	local hit, conn: RBXScriptConnection? = false, nil
	conn = part.Touched:Connect(function(other: BasePart)
		if hit or not other.CanCollide or other:IsDescendantOf(dummy) then return end
		if player.Character and other:IsDescendantOf(player.Character) then return end
		local vel = part.AssemblyLinearVelocity
		local impact = math.max(vel.Magnitude, speed * 0.55)
		if impact < GameConfig.Ragdoll.ImpactForceToRagdoll then return end
		hit = true
		if conn then conn:Disconnect(); conn = nil end
		ld.ApplyLimbDamage(dummy, part, math.clamp((impact - 20) * 0.85, 14, 75), vel, player)
	end)
	task.delay(1.8, function() if conn then conn:Disconnect(); conn = nil end end)
end

local function cleanupSession(session: GrabSession)
	playerSessions[session.player] = nil
	if targetOwners[session.targetKey] == session.player then targetOwners[session.targetKey] = nil end
	session.destroyingConn:Disconnect()
	if session.alignPos.Parent then session.alignPos:Destroy() end
	if session.alignOri and session.alignOri.Parent then session.alignOri:Destroy() end
	if session.attachment.Parent then session.attachment:Destroy() end
	if session.targetKey.Parent then session.targetKey:SetAttribute("GrabbedByUserId", nil) end
	if session.dummyModel and session.dummyModel.Parent and deps then deps.RagdollRig.SetGrabbed(session.dummyModel, false) end
end

function GrabService.ReleasePlayerGrab(player: Player)
	local s = playerSessions[player]
	if s then cleanupSession(s) end
end

function GrabService.ReleaseTarget(target: Instance)
	local owner = targetOwners[target]
	if owner then GrabService.ReleasePlayerGrab(owner) end
end

local function onRequestGrab(player: Player, dummyModel: any, targetPart: any, hitPos: any)
	local now = os.clock()
	if (now - (lastActionTime[player] or 0)) < GameConfig.Grab.RateLimitSec then return end
	lastActionTime[player] = now

	if typeof(targetPart) ~= "Instance" or not targetPart:IsA("BasePart") then return end
	if targetPart.Anchored or targetPart:IsA("Terrain") or not targetPart:IsDescendantOf(workspace) then return end
	local hrp = getPlayerHrp(player)
	if not hrp or (targetPart.Position - hrp.Position).Magnitude > (GameConfig.Grab.MaxReachStuds + 4) then return end

	local resolvedDummy: Model? = nil
	local model = if typeof(dummyModel) == "Instance" and dummyModel:IsA("Model")
		then dummyModel else targetPart:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		if Players:GetPlayerFromCharacter(model) or not targetPart:IsDescendantOf(model) then return end
		resolvedDummy = model
	elseif targetPart:GetAttribute("Grabbable") ~= true and targetPart.AssemblyMass > 80 then
		return
	end

	local targetKey: Instance = resolvedDummy or targetPart
	if targetOwners[targetKey] and targetOwners[targetKey] ~= player then return end
	GrabService.ReleasePlayerGrab(player)

	if resolvedDummy and deps then
		deps.RagdollRig.EnterRagdoll(resolvedDummy, GameConfig.Ragdoll.MaxRagdollDurationSec)
		deps.RagdollRig.SetGrabbed(resolvedDummy, true)
	end

	local att = Instance.new("Attachment")
	att.Name, att.Parent = "GrabAttachment", targetPart
	local alignPos = Instance.new("AlignPosition")
	alignPos.Name, alignPos.Mode, alignPos.Attachment0 = "GrabAlignPosition", Enum.PositionAlignmentMode.OneAttachment, att
	alignPos.Position = clampGrabPos(hrp.Position, if isFiniteVec(hitPos) then hitPos :: Vector3 else targetPart.Position)
	alignPos.MaxForce, alignPos.MaxVelocity, alignPos.Responsiveness, alignPos.Parent = 65000, 95, 28, targetPart

	local alignOri: AlignOrientation? = nil
	if not resolvedDummy then
		local ori = Instance.new("AlignOrientation")
		ori.Name, ori.Mode = "GrabAlignOrientation", Enum.OrientationAlignmentMode.OneAttachment
		ori.Attachment0, ori.CFrame, ori.MaxTorque, ori.Responsiveness, ori.Parent = att, targetPart.CFrame, 8000, 14, targetPart
		alignOri = ori
	end

	targetKey:SetAttribute("GrabbedByUserId", player.UserId)
	local session: GrabSession
	session = {
		player = player, targetPart = targetPart, dummyModel = resolvedDummy, targetKey = targetKey,
		attachment = att, alignPos = alignPos, alignOri = alignOri, expiresAt = now + MAX_HOLD_SEC,
		destroyingConn = targetPart.Destroying:Connect(function()
			if playerSessions[player] == session then cleanupSession(session) end
		end),
	}
	playerSessions[player], targetOwners[targetKey] = session, player
end

local function onUpdateGrabTarget(player: Player, worldPos: any)
	local session, now = playerSessions[player], os.clock()
	if not session or not isFiniteVec(worldPos) or (now - (lastUpdateTime[player] or 0)) < UPDATE_RATE_LIMIT then return end
	lastUpdateTime[player] = now
	local hrp = getPlayerHrp(player)
	if not hrp then GrabService.ReleasePlayerGrab(player); return end
	session.alignPos.Position = clampGrabPos(hrp.Position, worldPos :: Vector3)
end

local function onReleaseGrab(player: Player, throwVelocity: any)
	local session = playerSessions[player]
	if not session then return end
	local targetPart, dummy, targetKey = session.targetPart, session.dummyModel, session.targetKey
	cleanupSession(session)

	if not targetPart.Parent or not isFiniteVec(throwVelocity) then return end
	local vel = throwVelocity :: Vector3
	if vel.Magnitude < 2 then return end
	local maxSpeed = GameConfig.Grab.MaxThrowSpeed
	local clamped = if vel.Magnitude > maxSpeed then vel.Unit * maxSpeed else vel
	targetPart:ApplyImpulse(clamped * math.clamp(targetPart.AssemblyMass, 1, 18))

	if dummy and clamped.Magnitude >= GameConfig.Ragdoll.ImpactForceToRagdoll then
		watchThrowImpact(player, dummy, targetPart, clamped.Magnitude)
	end
	if deps then
		if deps.OnGrabThrow then deps.OnGrabThrow(player, targetKey, clamped) end
		if deps.OnStuntEvent and clamped.Magnitude >= 70 then
			deps.OnStuntEvent("BigThrow", player, { Target = targetKey, Speed = clamped.Magnitude })
		end
	end
end

function GrabService.Init(initDeps: GrabServiceDeps)
	assert(initDeps and initDeps.RagdollRig, "[GrabService] Init requires deps.RagdollRig")
	deps = initDeps
	if initialized then return end
	initialized = true

	Remotes.get(Remotes.Names.RequestGrab).OnServerEvent:Connect(onRequestGrab)
	Remotes.get(Remotes.Names.UpdateGrabTarget).OnServerEvent:Connect(onUpdateGrabTarget)
	Remotes.get(Remotes.Names.ReleaseGrab).OnServerEvent:Connect(onReleaseGrab)
	Players.PlayerRemoving:Connect(function(player: Player)
		GrabService.ReleasePlayerGrab(player)
		lastActionTime[player], lastUpdateTime[player] = nil, nil
	end)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, s in playerSessions do
			local hrp = getPlayerHrp(player)
			if not hrp or not s.targetPart.Parent or now >= s.expiresAt
				or (s.targetPart.Position - hrp.Position).Magnitude > GameConfig.Grab.MaxReachStuds * 1.6
			then cleanupSession(s) end
		end
	end)
end

return GrabService
