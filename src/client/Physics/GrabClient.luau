--!strict
-- Client-side grab raycasting, visual energy beam, and throttled drag updates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local AutoAimController = require(script.Parent:WaitForChild("AutoAimController") :: ModuleScript)

export type GrabClientDeps = {
	AutoBindInput: boolean?,
	OnGrabStateChanged: ((grabbing: boolean, target: BasePart?) -> ())?,
}

local UPDATE_INTERVAL_SEC = 0.05
local MIN_HOLD_DIST = 6
local MAX_HOLD_DIST = math.min(GameConfig.Grab.MaxReachStuds - 4, GameConfig.Grab.HoldDistanceStuds + 10)
local localPlayer = Players.LocalPlayer

local GrabClient = {}
local deps: GrabClientDeps = {}
local initialized = false
local reqGrabRemote: RemoteEvent? = nil
local updateGrabRemote: RemoteEvent? = nil
local releaseGrabRemote: RemoteEvent? = nil

local isGrabbing = false
local grabbedPart: BasePart? = nil
local holdDistance = GameConfig.Grab.HoldDistanceStuds
local lastSendTime = 0
local beamInst: Beam? = nil
local attStart: Attachment? = nil
local attEnd: Attachment? = nil
local renderConn: RBXScriptConnection? = nil

local function getAimRay(): Ray?
	local camera = workspace.CurrentCamera
	if not camera then return nil end
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter or UserInputService.TouchEnabled then
		local vp = camera.ViewportSize
		return camera:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
	end
	local mousePos = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(mousePos.X, mousePos.Y)
end

local function getHandAnchor(char: Model): BasePart?
	local part = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function clearVisuals()
	if renderConn then renderConn:Disconnect(); renderConn = nil end
	if beamInst then beamInst:Destroy(); beamInst = nil end
	if attStart then attStart:Destroy(); attStart = nil end
	if attEnd then attEnd:Destroy(); attEnd = nil end
end

local function createBeamVisual(handPart: BasePart, targetPart: BasePart)
	clearVisuals()
	local a0 = Instance.new("Attachment")
	a0.Name, a0.Parent = "GrabBeamStart", handPart
	local a1 = Instance.new("Attachment")
	a1.Name, a1.Parent = "GrabBeamEnd", targetPart

	local beam = Instance.new("Beam")
	beam.Name = "GrabVisualBeam"
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1, beam.FaceCamera, beam.LightEmission = 0.2, 0.12, true, 0.85
	beam.Color = ColorSequence.new(Color3.fromRGB(70, 210, 255), Color3.fromRGB(255, 190, 75))
	beam.Transparency = NumberSequence.new(0.15, 0.35)
	beam.Parent = handPart

	attStart, attEnd, beamInst = a0, a1, beam
end

function GrabClient.Init(initDeps: GrabClientDeps?)
	if initDeps then deps = initDeps end
	if initialized then return end
	initialized = true
	AutoAimController.Init()

	reqGrabRemote = Remotes.get(Remotes.Names.RequestGrab)
	updateGrabRemote = Remotes.get(Remotes.Names.UpdateGrabTarget)
	releaseGrabRemote = Remotes.get(Remotes.Names.ReleaseGrab)

	UserInputService.InputChanged:Connect(function(input: InputObject, gp: boolean)
		if not gp and isGrabbing and input.UserInputType == Enum.UserInputType.MouseWheel then
			holdDistance = math.clamp(holdDistance + input.Position.Z * 2.5, MIN_HOLD_DIST, MAX_HOLD_DIST)
		end
	end)

	if deps.AutoBindInput then
		UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
			if gp then return end
			if input.KeyCode == Enum.KeyCode.G then
				GrabClient.ToggleGrab()
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 and isGrabbing then
				GrabClient.ReleaseGrab(true)
			end
		end)
	end
end

local function resolveGrabbable(part: BasePart): (boolean, Model?)
	if part.Anchored or part:IsA("Terrain") then return false, nil end
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		if Players:GetPlayerFromCharacter(model) then return false, nil end
		return true, model
	end
	if part:GetAttribute("Grabbable") == true or part.AssemblyMass <= 80 then
		return true, nil
	end
	return false, nil
end

function GrabClient.TryStartGrab(): boolean
	if isGrabbing then return false end
	local char = localPlayer.Character
	local hand = if char then getHandAnchor(char) else nil
	local ray = getAimRay()
	if not char or not hand or not ray or not reqGrabRemote then return false end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }

	local hitPart: BasePart?, hitPos: Vector3?, dummyModel: Model? = nil, nil, nil
	local result = workspace:Raycast(ray.Origin, ray.Direction * GameConfig.Grab.MaxReachStuds, params)
	if result and result.Instance and result.Instance:IsA("BasePart") then
		local ok, foundDummy = resolveGrabbable(result.Instance)
		if ok then hitPart, hitPos, dummyModel = result.Instance, result.Position, foundDummy end
	end
	if not hitPart and AutoAimController.IsEnabled() then
		local aimPos, aimPart = AutoAimController.GetAimTarget(GameConfig.Grab.MaxReachStuds)
		if aimPart and aimPos then
			local ok, foundDummy = resolveGrabbable(aimPart)
			if ok then hitPart, hitPos, dummyModel = aimPart, aimPos, foundDummy end
		end
	end
	if not hitPart or not hitPos then return false end

	isGrabbing = true
	grabbedPart = hitPart
	holdDistance = math.clamp((hitPos - ray.Origin).Magnitude, MIN_HOLD_DIST, MAX_HOLD_DIST)
	lastSendTime = 0

	reqGrabRemote:FireServer(dummyModel, hitPart, hitPos)
	createBeamVisual(hand, hitPart)

	renderConn = RunService.RenderStepped:Connect(function()
		if not isGrabbing or not grabbedPart or not grabbedPart.Parent or not localPlayer.Character then
			GrabClient.ReleaseGrab(false)
			return
		end
		local now = os.clock()
		if (now - lastSendTime) < UPDATE_INTERVAL_SEC then return end
		local aim = getAimRay()
		if not aim or not updateGrabRemote then return end
		lastSendTime = now
		local targetPos = aim.Origin + aim.Direction.Unit * holdDistance
		local minY = WorldAnchors.Y.BaseplateTop + 1.5
		if targetPos.Y < minY then
			targetPos = Vector3.new(targetPos.X, minY, targetPos.Z)
		end
		updateGrabRemote:FireServer(targetPos)
	end)

	if deps.OnGrabStateChanged then deps.OnGrabStateChanged(true, hitPart) end
	return true
end

function GrabClient.ReleaseGrab(throwBoost: boolean?)
	if not isGrabbing then return end
	isGrabbing, grabbedPart = false, nil
	clearVisuals()

	local throwVel = Vector3.zero
	if throwBoost then
		local camera = workspace.CurrentCamera
		if camera then
			local raw = camera.CFrame.LookVector * (GameConfig.Grab.MaxThrowSpeed * 0.85) + Vector3.new(0, 18, 0)
			throwVel = if raw.Magnitude > GameConfig.Grab.MaxThrowSpeed then raw.Unit * GameConfig.Grab.MaxThrowSpeed else raw
		end
	end
	if releaseGrabRemote then releaseGrabRemote:FireServer(throwVel) end
	if deps.OnGrabStateChanged then deps.OnGrabStateChanged(false, nil) end
end

function GrabClient.ToggleGrab()
	if isGrabbing then GrabClient.ReleaseGrab(false) else GrabClient.TryStartGrab() end
end

function GrabClient.IsGrabbing(): boolean
	return isGrabbing
end

return GrabClient
