--!strict
-- Toggleable X-Ray Impact Cam: glowing welded internal cyan skeleton, red-orange fracture highlights,
-- semi-transparent outer limbs, bone-crack SFX, FOV punch, and persistent fracture outlines when ON.

local Debris, ReplicatedStorage, TweenService = game:GetService("Debris"), game:GetService("ReplicatedStorage"), game:GetService("TweenService")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types") :: ModuleScript)

local TRIGGER_INTENSITY, MAX_CAM_DIST = 0.45, 85
local COOLDOWN_SEC, REVEAL_SEC, PUNCH_IN_SEC, PUNCH_OUT_SEC = 0.75, 0.65, 0.07, 0.28
local CYAN_BONE, FRACTURE_RED, FRACTURE_PULSE = Color3.fromRGB(50, 235, 255), Color3.fromRGB(255, 72, 28), Color3.fromRGB(255, 172, 78)
local SKELETON_FOLDER, FRACTURE_FOLDER = "XRaySkeletonFolder", "XRayFractureOverlay"

local LIMB_PARTS: { [string]: string } = {
	Head = "Head", UpperTorso = "Torso", LowerTorso = "Torso", Torso = "Torso",
	LeftUpperArm = "LeftArm", LeftLowerArm = "LeftArm", ["Left Arm"] = "LeftArm",
	RightUpperArm = "RightArm", RightLowerArm = "RightArm", ["Right Arm"] = "RightArm",
	LeftUpperLeg = "LeftLeg", LeftLowerLeg = "LeftLeg", ["Left Leg"] = "LeftLeg",
	RightUpperLeg = "RightLeg", RightLowerLeg = "RightLeg", ["Right Leg"] = "RightLeg",
}
local ALL_LIMB_IDS: { string } = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local View = require(script.Parent.PresentationView)
local suppressed = false
local XRayImpactCam = {}
local enabled, directorBoost, punching, initialized = false, false, false, false
local lastTriggerAt, punchSeq, fallbackBaseFov = 0, 0, 70
local activePunchTween: Tween? = nil

local function makeBone(host: BasePart, parent: Instance, size: Vector3, off: CFrame, col: Color3, shape: Enum.PartType?, pulse: boolean)
	local b = Instance.new("Part")
	b.Name, b.Size, b.Color, b.Shape = "XRayBone", size, col, shape or Enum.PartType.Block
	b.Material, b.Transparency = Enum.Material.Neon, 0.06
	b.CanCollide, b.CanQuery, b.CanTouch, b.Massless, b.CastShadow = false, false, false, true, false
	b.CFrame, b.Parent = host.CFrame * off, parent
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = host, b, b
	if pulse then
		TweenService:Create(b, TweenInfo.new(0.14, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Color = FRACTURE_PULSE }):Play()
	end
end

local function addLimbBones(part: BasePart, folder: Folder, col: Color3, pulse: boolean)
	local sz, name = part.Size, part.Name
	if name == "Head" then
		local d = math.min(sz.X, sz.Y, sz.Z) * 0.66
		makeBone(part, folder, Vector3.new(d, d, d), CFrame.new(0, sz.Y * 0.08, 0), col, Enum.PartType.Ball, pulse)
		makeBone(part, folder, Vector3.new(sz.X * 0.44, sz.Y * 0.22, sz.Z * 0.42), CFrame.new(0, -sz.Y * 0.26, -sz.Z * 0.06), col, nil, pulse)
	elseif name == "UpperTorso" or name == "Torso" then
		makeBone(part, folder, Vector3.new(0.22, sz.Y * 0.86, 0.22), CFrame.new(0, 0, sz.Z * 0.12), col, nil, pulse)
		for _, yMul in { 0.24, 0, -0.24 } do
			makeBone(part, folder, Vector3.new(sz.X * 0.72, 0.14, sz.Z * 0.56), CFrame.new(0, sz.Y * yMul, 0), col, nil, pulse)
		end
	elseif name == "LowerTorso" then
		makeBone(part, folder, Vector3.new(sz.X * 0.66, math.max(0.24, sz.Y * 0.52), sz.Z * 0.46), CFrame.identity, col, nil, pulse)
	else
		makeBone(part, folder, Vector3.new(math.max(0.16, sz.X * 0.32), math.max(0.38, sz.Y * 0.80), math.max(0.16, sz.Z * 0.32)), CFrame.identity, col, nil, pulse)
	end
end

local function restoreDummyTransparency(target: Model)
	for _, ch in target:GetChildren() do
		if ch:IsA("BasePart") then
			local orig = ch:GetAttribute("_XRayOrigTrans")
			if typeof(orig) == "number" then ch.Transparency = orig end
		end
	end
end

local function refreshFractureOverlay(dummy: Model)
	local old = dummy:FindFirstChild(FRACTURE_FOLDER)
	if old then old:Destroy() end
	if suppressed or not enabled or not dummy.Parent then return end
	local fractured: { [string]: boolean }, anyFrac = {}, false
	for _, id in ALL_LIMB_IDS do
		if dummy:GetAttribute("LimbFractured_" .. id) == true then fractured[id], anyFrac = true, true end
	end
	if not anyFrac then return end

	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = FRACTURE_FOLDER, dummy
	local changed = dummy:GetAttributeChangedSignal("FracturedCount"):Connect(function()
		if folder.Parent then refreshFractureOverlay(dummy) end
	end)
	folder.Destroying:Once(function() changed:Disconnect() end)
	for _, ch in dummy:GetChildren() do
		if ch:IsA("BasePart") and ch.Name ~= "HumanoidRootPart" and LIMB_PARTS[ch.Name] then
			local limbId = (ch:GetAttribute("LimbId") :: string?) or LIMB_PARTS[ch.Name]
			if limbId and fractured[limbId] then
				addLimbBones(ch, folder, FRACTURE_RED, false)
			end
		end
	end
end

local function refreshAllFractureOverlays()
	local dummies = workspace:FindFirstChild("Dummies")
	if not dummies then return end
	for _, child in dummies:GetChildren() do
		if child:IsA("Model") then
			refreshFractureOverlay(child)
			if suppressed or not enabled then
				local skel = child:FindFirstChild(SKELETON_FOLDER)
				if skel then skel:Destroy() end
				restoreDummyTransparency(child)
			end
		end
	end
end

local function revealSkeleton(target: Model, struckLimb: Types.LimbId?)
	local old = target:FindFirstChild(SKELETON_FOLDER)
	if old then old:Destroy() end
	local resting = target:FindFirstChild(FRACTURE_FOLDER)
	if resting then resting:Destroy() end
	local seq = ((target:GetAttribute("_XRaySeq") :: number?) or 0) + 1
	target:SetAttribute("_XRaySeq", seq)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = SKELETON_FOLDER, target
	Debris:AddItem(folder, REVEAL_SEC + 0.15)

	for _, ch in target:GetChildren() do
		if ch:IsA("BasePart") and ch.Name ~= "HumanoidRootPart" then
			local origAttr = ch:GetAttribute("_XRayOrigTrans")
			local orig: number = if typeof(origAttr) == "number" then origAttr else ch.Transparency
			if typeof(origAttr) ~= "number" then ch:SetAttribute("_XRayOrigTrans", orig) end
			if orig < 0.95 then ch.Transparency = 0.68 end
			if LIMB_PARTS[ch.Name] then
				local limbId = (ch:GetAttribute("LimbId") :: string?) or LIMB_PARTS[ch.Name]
				local isHot = (struckLimb ~= nil and limbId == struckLimb)
					or (limbId ~= nil and target:GetAttribute("LimbFractured_" .. limbId) == true)
				addLimbBones(ch, folder, if isHot then FRACTURE_RED else CYAN_BONE, isHot)
			end
		end
	end

	task.delay(REVEAL_SEC, function()
		if not target.Parent or target:GetAttribute("_XRaySeq") ~= seq then return end
		if folder.Parent then folder:Destroy() end
		restoreDummyTransparency(target)
		refreshFractureOverlay(target)
	end)
end

local function punchCameraFov(cam: Camera, getBaseFov: (() -> number)?)
	if not punching then fallbackBaseFov = if getBaseFov then getBaseFov() else cam.FieldOfView end
	punchSeq += 1
	local mySeq = punchSeq
	punching = true
	if activePunchTween then activePunchTween:Cancel(); activePunchTween = nil end
	local baseline = if getBaseFov then getBaseFov() else fallbackBaseFov
	local punchIn = TweenService:Create(cam, TweenInfo.new(PUNCH_IN_SEC, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = math.clamp(baseline - (if directorBoost then 7 else 5), 50, 85) })
	activePunchTween = punchIn
	punchIn:Play()
	punchIn.Completed:Once(function(state: Enum.PlaybackState)
		if punchSeq ~= mySeq then return end
		if state == Enum.PlaybackState.Cancelled then punching, activePunchTween = false, nil; return end
		local currentCam = workspace.CurrentCamera
		if not currentCam then punching = false; return end
		local punchOut = TweenService:Create(currentCam, TweenInfo.new(PUNCH_OUT_SEC, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = math.clamp(if getBaseFov then getBaseFov() else fallbackBaseFov, 50, 85) })
		activePunchTween = punchOut
		punchOut:Play()
		punchOut.Completed:Once(function() if punchSeq == mySeq then punching, activePunchTween = false, nil end end)
	end)
end

function XRayImpactCam.Init()
	if initialized then return end
	initialized = true
	if enabled then refreshAllFractureOverlays() end
end

function XRayImpactCam.SetSuppressed(value: boolean)
	if suppressed == value then return end
	suppressed = value
	refreshAllFractureOverlays()
end

function XRayImpactCam.SetEnabled(isEnabled: boolean)
	if enabled == isEnabled then return end
	enabled = isEnabled
	refreshAllFractureOverlays()
end
function XRayImpactCam.IsEnabled(): boolean return enabled end
function XRayImpactCam.SetDirectorBoost(isBoosted: boolean) directorBoost = isBoosted end
function XRayImpactCam.IsPunching(): boolean return punching end

function XRayImpactCam.OnImpact(payload: Types.VfxImpactPayload, getBaseFov: (() -> number)?): boolean
	if suppressed or (not enabled and payload.WelcomeUserId ~= game.Players.LocalPlayer.UserId) or (not payload.BoneBroken and (payload.Intensity or 0) < TRIGGER_INTENSITY) then return false end
	local now, cam = os.clock(), workspace.CurrentCamera
	if now - lastTriggerAt < COOLDOWN_SEC or not cam or (cam.CFrame.Position - payload.Position).Magnitude > MAX_CAM_DIST then return false end
	local _, visible = cam:WorldToViewportPoint(payload.Position)
	local target = payload.TargetModel
	if not visible or not target or not target:IsDescendantOf(workspace) or View.blocked() then return false end
	lastTriggerAt = now
	revealSkeleton(target, payload.Limb)
	if View.allowMotion() then punchCameraFov(cam, getBaseFov) end
	return true
end

XRayImpactCam.TriggerImpact = XRayImpactCam.OnImpact
return XRayImpactCam
