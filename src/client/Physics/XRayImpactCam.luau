--!strict
-- Toggleable X-Ray Impact & Ragdoll Cam:
-- 1) Turns dummy into Fresnel clear-cyan ForceField body revealing 3D rigged skeleton & beating heart
--    whenever grabbed/tethered, ragdoll-slammed, melee-struck, or shot while X-Ray is ON.
-- 2) Localized internal bloom + visibly snapped fractured bone on blunt/ragdoll impact.
-- 3) High-intensity ballistic internal bloom/explosion + shattering ribs/organs on gunshot/explosion.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local Director = require(script.Parent.CameraDirector)
local LanyardClient = require(script.Parent.LanyardClient)
local View = require(script.Parent.PresentationView)
local XRayAnatomy = require(script.Parent.XRayAnatomy)

local TRIGGER_INTENSITY = 0.10
local MAX_CAM_DIST = 125
local CAM_PUNCH_COOLDOWN = 0.68

local XRayImpactCam = {}
local enabled, suppressed, directorBoost, initialized = false, false, false, false
local lastCamPunchAt = 0
local tetheredByUser: { [number]: Model } = {}
local watchedDummies: { [Model]: { RBXScriptConnection } } = {}
local localPreviewHeld: Model? = nil

local function isActive(): boolean
	return enabled and not suppressed
end

local function resolveDummy(inst: Instance?): Model?
	if not inst then return nil end
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if cur:IsA("Model") then
			if Players:GetPlayerFromCharacter(cur) then return nil end
			if cur:GetAttribute("IsDummy") == true or cur:FindFirstChildOfClass("Humanoid") ~= nil then
				return cur
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function syncActiveState()
	XRayAnatomy.SetSystemActive(isActive())
	if not isActive() then
		table.clear(tetheredByUser)
		localPreviewHeld = nil
	end
end

local function watchDummy(dummy: Model)
	if watchedDummies[dummy] then return end
	local conns: { RBXScriptConnection } = {}
	watchedDummies[dummy] = conns

	local function onHoldAttrChanged()
		if not isActive() or not dummy.Parent then return end
		local held = dummy:GetAttribute("IsGrabbed") == true or dummy:GetAttribute("IsTethered") == true
		XRayAnatomy.SetHeld(dummy, held, 2.0)
	end

	table.insert(conns, dummy:GetAttributeChangedSignal("IsGrabbed"):Connect(onHoldAttrChanged))
	table.insert(conns, dummy:GetAttributeChangedSignal("IsTethered"):Connect(onHoldAttrChanged))
	table.insert(conns, dummy.Destroying:Once(function()
		local list = watchedDummies[dummy]
		watchedDummies[dummy] = nil
		if list then
			for _, c in list do c:Disconnect() end
		end
	end))

	if isActive() and (dummy:GetAttribute("IsGrabbed") == true or dummy:GetAttribute("IsTethered") == true) then
		XRayAnatomy.SetHeld(dummy, true)
	end
end

local function bindDummiesFolder()
	local function attachFolder(folder: Instance)
		for _, ch in folder:GetChildren() do
			if ch:IsA("Model") then watchDummy(ch) end
		end
		folder.ChildAdded:Connect(function(ch: Instance)
			if ch:IsA("Model") then watchDummy(ch) end
		end)
	end

	local existing = workspace:FindFirstChild("Dummies")
	if existing then
		attachFolder(existing)
	else
		workspace.ChildAdded:Connect(function(ch: Instance)
			if ch.Name == "Dummies" then attachFolder(ch) end
		end)
	end
end

local function onLanyardState(payload: any)
	if type(payload) ~= "table" then return end
	local uid = if type(payload.UserId) == "number" then payload.UserId else nil
	local act = payload.Action

	if act == "Attached" then
		local dummy = resolveDummy(if typeof(payload.TargetModel) == "Instance" then payload.TargetModel else nil)
			or resolveDummy(if typeof(payload.TargetPart) == "Instance" then payload.TargetPart else nil)
		if uid and tetheredByUser[uid] and tetheredByUser[uid] ~= dummy then
			XRayAnatomy.SetHeld(tetheredByUser[uid], false, 1.8)
		end
		if dummy then
			if uid then tetheredByUser[uid] = dummy end
			if isActive() then XRayAnatomy.SetHeld(dummy, true) end
		end
	elseif act == "Thrown" or act == "Released" or act == "Tied" or act == "Rejected" then
		local linger = if act == "Thrown" then 2.8 elseif act == "Tied" then 2.4 else 1.8
		if uid and tetheredByUser[uid] then
			local prev = tetheredByUser[uid]
			tetheredByUser[uid] = nil
			if isActive() then XRayAnatomy.SetHeld(prev, false, linger) end
		end
		if isActive() then
			if act == "Thrown" and typeof(payload.TargetPart) == "Instance" then
				local d = resolveDummy(payload.TargetPart)
				if d then XRayAnatomy.SetHeld(d, false, 2.8) end
			elseif act == "Tied" then
				local dA = resolveDummy(if typeof(payload.PartA) == "Instance" then payload.PartA else nil)
				local dB = resolveDummy(if typeof(payload.PartB) == "Instance" then payload.PartB else nil)
				if dA then XRayAnatomy.SetHeld(dA, false, 2.5) end
				if dB then XRayAnatomy.SetHeld(dB, false, 2.5) end
			end
		end
	end
end

function XRayImpactCam.Init()
	if initialized then return end
	initialized = true
	bindDummiesFolder()
	Remotes.get(Remotes.Names.LanyardStateEvent).OnClientEvent:Connect(onLanyardState)

	-- Zero-latency local Tether preview: turn clear the instant local player grabs a dummy with [R]
	RunService.Heartbeat:Connect(function()
		if not isActive() then return end
		local heldPart, heldModel = LanyardClient.GetHeldTarget()
		local cur = if LanyardClient.IsHolding() then (resolveDummy(heldModel) or resolveDummy(heldPart)) else nil
		if cur ~= localPreviewHeld then
			local prev = localPreviewHeld
			localPreviewHeld = cur
			if prev and prev.Parent and prev:GetAttribute("IsTethered") ~= true and prev:GetAttribute("IsGrabbed") ~= true then
				XRayAnatomy.SetHeld(prev, false, 2.0)
			end
			if cur then
				XRayAnatomy.SetHeld(cur, true)
			end
		end
	end)

	syncActiveState()
end

function XRayImpactCam.SetSuppressed(value: boolean)
	if suppressed == value then return end
	suppressed = value
	syncActiveState()
end

function XRayImpactCam.SetEnabled(isEnabled: boolean)
	if enabled == isEnabled then return end
	enabled = isEnabled
	syncActiveState()
end

function XRayImpactCam.IsEnabled(): boolean return enabled end
function XRayImpactCam.SetDirectorBoost(isBoosted: boolean) directorBoost = isBoosted end
function XRayImpactCam.IsPunching(): boolean return Director.isPunching() end

function XRayImpactCam.OnImpact(payload: Types.VfxImpactPayload): boolean
	local lp = Players.LocalPlayer
	local isWelcome = lp ~= nil and payload.WelcomeUserId == lp.UserId
	if suppressed or (not enabled and not isWelcome) then return false end

	local target = payload.TargetModel
	if not target or not target:IsDescendantOf(workspace) then return false end

	local hitKind = (payload :: any).HitKind
		or (target:GetAttribute("LastHitKind") :: string?)
		or "Impact"
	local intensity = math.clamp(payload.Intensity or 0.5, 0.1, 1)
	if not payload.BoneBroken and hitKind == "Impact" and intensity < TRIGGER_INTENSITY then
		return false
	end

	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - payload.Position).Magnitude > MAX_CAM_DIST then
		return false
	end

	if isWelcome and not enabled then
		XRayAnatomy.SetSystemActive(true)
		task.delay(1.8, function()
			if not enabled then XRayAnatomy.SetSystemActive(false) end
		end)
	end

	XRayAnatomy.TriggerHit(
		target,
		payload.Position,
		payload.Normal or Vector3.yAxis,
		payload.Limb,
		payload.BoneBroken == true,
		hitKind,
		intensity
	)

	local now = os.clock()
	local _, onScreen = cam:WorldToViewportPoint(payload.Position)
	local isLocalAttacker = lp ~= nil and (payload.AttackerUserId == lp.UserId or isWelcome)
	if onScreen and isLocalAttacker and not View.blocked() and (now - lastCamPunchAt) >= CAM_PUNCH_COOLDOWN then
		if payload.BoneBroken or hitKind == "Gun" or hitKind == "Explosion" or intensity >= 0.42 then
			lastCamPunchAt = now
			Director.xray(directorBoost)
		end
	end
	return true
end

XRayImpactCam.TriggerImpact = XRayImpactCam.OnImpact
return XRayImpactCam
