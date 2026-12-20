--!strict
-- Sleek gliding Auto-Aim target-bracket reticle controller for Lanyard, Weapons, Grab & Melee.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type TargetKind = "Dummy" | "Vehicle" | "Destructible"
export type LockedTarget = { Model: Instance, Part: BasePart, Position: Vector3, Kind: TargetKind, Distance: number }

local DEFAULT_RANGE, SCAN_INTERVAL_SEC, COS_HALF_CONE = 75, 0.08, math.cos(math.rad(30))
local COS_VEHICLE_CONE, VEHICLE_MAX_RANGE = math.cos(math.rad(18)), 42
local GLIDE_SPEED, IDLE_BOX_SIZE, LOCK_BOX_SIZE, BRACKET_LEN, BRACKET_THICK = 18, 22, 32, 11, 2
local KIND_BIAS: { [TargetKind]: number } = { Dummy = 0, Vehicle = 2.2, Destructible = 2.4 }
local KIND_COLORS: { [TargetKind]: Color3 } = { Dummy = Color3.fromRGB(110, 248, 255), Vehicle = Color3.fromRGB(255, 134, 72), Destructible = Color3.fromRGB(255, 162, 86) }
local IDLE_COLOR = Color3.fromRGB(228, 242, 252)
local VEHICLE_TARGET_TOOLS: { [string]: boolean } = {
	StickyBomb = true, FragGrenade = true, RpgLauncher = true, GravityGun = true,
	BlackHoleCannon = true, MiniRocket = true, Balloon = true, Magnet = true, VacuumCannon = true,
}

local AutoAimController = {}
local initialized, enabled, hasScreenPos = false, true, false
local _activeToolId: string? = nil
local activeRange, scanAccum, acquirePop, currentBoxSize = DEFAULT_RANGE, 0, 0, IDLE_BOX_SIZE
local currentScreenPos = Vector2.zero
local lockedTarget: LockedTarget?, lastLockedInst: Instance? = nil, nil
local renderConn: RBXScriptConnection?, attrConn: RBXScriptConnection? = nil, nil
local descAddedConn: RBXScriptConnection?, descRemConn: RBXScriptConnection? = nil, nil
local trackedProps: { [Instance]: boolean } = {}
local reticleGui: ScreenGui?, reticleRoot: Frame?, centerDot: Frame? = nil, nil, nil
local bracketBars: { Frame } = {}
local lastPosX, lastPosY, lastSz = -1, -1, -1
local lastColor: Color3?, lastBarTrans = nil, -1
local lastDotColor: Color3?, lastDotTrans = nil, -1

local function getLocalContext(): (Model?, Vector3)
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local cam = Workspace.CurrentCamera
	return char, if hrp and hrp:IsA("BasePart") then hrp.Position + Vector3.new(0, 1.5, 0) elseif cam then cam.CFrame.Position else Vector3.zero
end

local function pickTargetPart(inst: Instance, kind: TargetKind): BasePart?
	if inst:IsA("BasePart") then return inst end
	if not inst:IsA("Model") then return nil end
	local c: Instance? = if kind == "Dummy" then (inst:FindFirstChild("UpperTorso") or inst:FindFirstChild("Torso") or inst:FindFirstChild("HumanoidRootPart") or inst.PrimaryPart)
		elseif kind == "Vehicle" then (inst.PrimaryPart or inst:FindFirstChild("Chassis") or inst:FindFirstChild("DriverSeat")) else inst.PrimaryPart
	return if c and c:IsA("BasePart") then c else inst:FindFirstChildWhichIsA("BasePart")
end

local function isExcluded(inst: Instance, part: BasePart, excludeModel: Instance?): boolean
	return excludeModel ~= nil and (inst == excludeModel or part == excludeModel or inst:IsDescendantOf(excludeModel) or part:IsDescendantOf(excludeModel))
end

local sightParams = RaycastParams.new()
local filterChar: Model? = nil

local function hasLineOfSight(fromPos: Vector3, targetPart: BasePart, targetModel: Instance): boolean
	local delta = targetPart.Position - fromPos
	if delta.Magnitude < 1.5 then return true end
	local hit = Workspace:Raycast(fromPos, delta, sightParams)
	return hit == nil or hit.Instance == targetPart or hit.Instance:IsDescendantOf(targetModel)
end

local function isDestructibleInst(inst: Instance): boolean
	return inst:GetAttribute("IsDestructible") == true or inst:GetAttribute("Destructible") == true or inst:GetAttribute("IsTrap") == true or string.find(inst.Name, "Barrel") ~= nil
end

local function isInDirectScannedFolder(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= Workspace do
		if cur.Parent == Workspace and (cur.Name == "Dummies" or cur.Name == "Vehicles" or cur.Name == "Contraptions") then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function hasTrackedModelAncestor(inst: Instance): boolean
	local cur = inst.Parent
	while cur and cur ~= Workspace do
		if cur:IsA("Model") and (trackedProps[cur] or isDestructibleInst(cur) or cur:GetAttribute("Grabbable") == true) then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function tryTrackProp(inst: Instance)
	if not inst.Parent or trackedProps[inst] or isInDirectScannedFolder(inst) then return end
	if not (isDestructibleInst(inst) or inst:GetAttribute("Grabbable") == true) then return end
	if inst:IsA("Model") then
		trackedProps[inst] = true
		for _, desc in inst:GetDescendants() do
			if desc:IsA("BasePart") then trackedProps[desc] = nil end
		end
	elseif inst:IsA("BasePart") and not hasTrackedModelAncestor(inst) then
		trackedProps[inst] = true
	end
end

local function allowVehicleLock(): boolean
	return _activeToolId ~= nil and VEHICLE_TARGET_TOOLS[_activeToolId] == true
end

local function scanBestTarget(maxRange: number, excludeModel: Instance?): LockedTarget?
	local cam = Workspace.CurrentCamera
	if not cam then return nil end
	local camCF = cam:GetRenderCFrame()
	local camPos, camLook = camCF.Position, camCF.LookVector
	local char, playerOrigin = getLocalContext()
	if char ~= filterChar then
		filterChar = char
		local exclude = if char then {char} else {}
		sightParams.FilterDescendantsInstances = exclude
	end
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local seatPart = if hum then hum.SeatPart else nil
	if seatPart or (hum and hum.Sit) then return nil end
	local canLockVehicles = allowVehicleLock()
	local seen: { [Instance]: boolean }, bestTarget: LockedTarget?, bestScore = {}, nil, math.huge

	local function consider(inst: Instance, kind: TargetKind)
		if seen[inst] or not inst.Parent or inst:GetAttribute("Smashed") == true then return end
		seen[inst] = true
		if kind == "Vehicle" and not canLockVehicles then return end
		if char and (inst == char or inst:IsDescendantOf(char)) then return end
		if inst:IsA("Model") and Players:GetPlayerFromCharacter(inst) then return end
		local part = pickTargetPart(inst, kind)
		if not part or not part.Parent or isExcluded(inst, part, excludeModel) then return end
		local dist, camDelta = (part.Position - playerOrigin).Magnitude, part.Position - camPos
		local effMaxRange = if kind == "Vehicle" then math.min(maxRange, VEHICLE_MAX_RANGE) else maxRange
		if dist > effMaxRange or dist < 0.4 or camDelta.Magnitude < 0.4 then return end
		local dot = camDelta.Unit:Dot(camLook)
		local minDot = if kind == "Vehicle" then COS_VEHICLE_CONE else COS_HALF_CONE
		if dot < minDot then return end
		local score = (1 - dot) * 45 + dist * 0.1 + KIND_BIAS[kind] - (if lockedTarget and lockedTarget.Model == inst then 0.8 else 0)
		if score >= bestScore then return end
		if not hasLineOfSight(camPos, part, inst) and not hasLineOfSight(playerOrigin, part, inst) then return end
		bestScore, bestTarget = score, { Model = inst, Part = part, Position = part.Position, Kind = kind, Distance = dist }
	end

	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then for _, ch in dummies:GetChildren() do if ch:IsA("Model") and (ch:GetAttribute("IsDummy") == true or ch:FindFirstChildOfClass("Humanoid")) then consider(ch, "Dummy") end end end
	if canLockVehicles then
		local vehicles = Workspace:FindFirstChild("Vehicles")
		if vehicles then for _, ch in vehicles:GetChildren() do if ch:IsA("Model") then consider(ch, "Vehicle") end end end
	end
	local contraptions = Workspace:FindFirstChild("Contraptions")
	if contraptions then for _, ch in contraptions:GetChildren() do if ch:IsA("Model") or ch:IsA("BasePart") then consider(ch, "Destructible") end end end

	for prop in trackedProps do
		if not prop.Parent then
			trackedProps[prop] = nil
		else
			consider(prop, "Destructible")
		end
	end
	return bestTarget
end

local function makeBar(parent: Frame, anchor: Vector2, pos: UDim2, size: UDim2): Frame
	local bar = Instance.new("Frame")
	bar.AnchorPoint, bar.Position, bar.Size, bar.BackgroundColor3, bar.BorderSizePixel = anchor, pos, size, IDLE_COLOR, 0
	local s = Instance.new("UIStroke"); s.Color, s.Thickness, s.Transparency, s.Parent = Color3.fromRGB(6, 12, 18), 1, 0.55, bar
	bar.Parent = parent
	return bar
end

local function buildReticleGui()
	local player = Players.LocalPlayer
	if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ZIndexBehavior, gui.Parent = "AutoAimReticleGui", false, true, 15, Enum.ZIndexBehavior.Sibling, player:WaitForChild("PlayerGui")
	local root = Instance.new("Frame")
	root.Name, root.AnchorPoint, root.BackgroundTransparency, root.Size, root.Position, root.Parent = "ReticleRoot", Vector2.new(0.5, 0.5), 1, UDim2.fromOffset(IDLE_BOX_SIZE, IDLE_BOX_SIZE), UDim2.fromScale(0.5, 0.5), gui
	table.clear(bracketBars)
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local a, p = Vector2.new(c[1], c[2]), UDim2.fromScale(c[1], c[2])
		table.insert(bracketBars, makeBar(root, a, p, UDim2.fromOffset(BRACKET_LEN, BRACKET_THICK)))
		table.insert(bracketBars, makeBar(root, a, p, UDim2.fromOffset(BRACKET_THICK, BRACKET_LEN)))
	end
	local dot = Instance.new("Frame")
	dot.Name, dot.AnchorPoint, dot.Position, dot.Size, dot.BackgroundColor3, dot.BorderSizePixel, dot.Parent = "CenterDot", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(4, 4), Color3.fromRGB(245, 254, 255), 0, root
	local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(1, 0), dot
	local ds = Instance.new("UIStroke"); ds.Color, ds.Thickness, ds.Transparency, ds.Parent = Color3.fromRGB(6, 12, 18), 1, 0.45, dot
	reticleGui, reticleRoot, centerDot = gui, root, dot
end

local View = require(script.Parent.PresentationView)
local Director = require(script.Parent.CameraDirector)

local GunAim = require(script.Parent.GunAim)
local function updateReticleVisual(dt: number)
	local gui, root, cam = reticleGui, reticleRoot, Workspace.CurrentCamera
	if not gui or not root then return end
	if not enabled or not cam then gui.Enabled = false; return end
	gui.Enabled = true
	local vpSize = cam.ViewportSize
	if vpSize.X < 64 or vpSize.Y < 64 then return end
	local centerPos = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
	if not hasScreenPos then currentScreenPos, hasScreenPos = centerPos, true end
	local goalPos, goalSize, color, barTrans, dotTrans = centerPos, IDLE_BOX_SIZE, IDLE_COLOR, 1, 0.34
	local motion = View.allowMotion(true)
	local cur = AutoAimController.GetLockedTarget()
	if cur then
		local vp, onScreen = cam:WorldToViewportPoint(cur.Part.Position)
		if onScreen and vp.Z > 0 then
			if cur.Model ~= lastLockedInst then lastLockedInst, acquirePop = cur.Model, 6 end
			goalPos = Vector2.new(math.clamp(vp.X, 24, math.max(24, vpSize.X - 24)), math.clamp(vp.Y, 24, math.max(24, vpSize.Y - 24)))
			acquirePop = math.max(0, acquirePop - dt * 44)
			goalSize, color, barTrans, dotTrans = LOCK_BOX_SIZE + (if motion then acquirePop else 0), KIND_COLORS[cur.Kind], 0.08, 0.06
		else lastLockedInst = nil end
	else lastLockedInst = nil end
	if not lastLockedInst then
		gui.Enabled = not View.overAvatar(cam, centerPos)
		currentScreenPos, currentBoxSize = centerPos, IDLE_BOX_SIZE
	end
	local alpha = if dt > 0 and motion then (1 - math.exp(-dt * GLIDE_SPEED)) else 1
	currentScreenPos, currentBoxSize = currentScreenPos:Lerp(goalPos, alpha), currentBoxSize + (goalSize - currentBoxSize) * alpha
	local px, py, sz = math.round(currentScreenPos.X), math.round(currentScreenPos.Y), math.round(currentBoxSize)
	if px ~= lastPosX or py ~= lastPosY then lastPosX, lastPosY = px, py; root.Position = UDim2.fromOffset(px, py) end
	if sz ~= lastSz then lastSz = sz; root.Size = UDim2.fromOffset(sz, sz) end
	if color ~= lastColor or barTrans ~= lastBarTrans then
		lastColor, lastBarTrans = color, barTrans
		for _, bar in bracketBars do bar.BackgroundColor3, bar.BackgroundTransparency = color, barTrans end
	end
	if centerDot then
		local dotCol = if cur then Color3.fromRGB(246, 255, 255) else IDLE_COLOR
		if dotCol ~= lastDotColor or dotTrans ~= lastDotTrans then
			lastDotColor, lastDotTrans = dotCol, dotTrans
			centerDot.BackgroundColor3, centerDot.BackgroundTransparency = dotCol, dotTrans
		end
	end
end

function AutoAimController.SetEnabled(nextEnabled: boolean)
	enabled = nextEnabled == true
	local player = Players.LocalPlayer
	if player and player:GetAttribute("AutoAimEnabled") ~= enabled then player:SetAttribute("AutoAimEnabled", enabled) end
	if not enabled then lockedTarget, lastLockedInst = nil, nil; updateReticleVisual(0) else scanAccum = SCAN_INTERVAL_SEC end
end
function AutoAimController.IsEnabled(): boolean return enabled end
function AutoAimController.SetToolContext(toolId: string?, rangeOverride: number?)
	GunAim.set(toolId)
	Director.setTool(toolId)
	_activeToolId, activeRange, scanAccum = toolId, if type(rangeOverride) == "number" and rangeOverride > 2 then rangeOverride else DEFAULT_RANGE, SCAN_INTERVAL_SEC
	if lockedTarget and lockedTarget.Kind == "Vehicle" and not allowVehicleLock() then
		lockedTarget, lastLockedInst = nil, nil
	end
end
function AutoAimController.GetLockedTarget(): LockedTarget?
	if not enabled or not lockedTarget then return nil end
	if not lockedTarget.Part.Parent or not lockedTarget.Model.Parent then lockedTarget = nil; return nil end
	lockedTarget.Position = lockedTarget.Part.Position
	return lockedTarget
end
function AutoAimController.GetLockedDummy(): Model?
	local t = AutoAimController.GetLockedTarget()
	return if t and t.Kind == "Dummy" and t.Model:IsA("Model") then t.Model else nil
end
function AutoAimController.GetLockedPart(maxRange: number?, excludeModel: Instance?): (BasePart?, Model?, Vector3?)
	local pos, part, inst = AutoAimController.GetAimTarget(maxRange, excludeModel)
	if not part or not pos then return nil, nil, nil end
	return part, if inst and inst:IsA("Model") then inst else part:FindFirstAncestorOfClass("Model"), pos
end
function AutoAimController.GetAimTarget(maxRange: number?, excludeModel: Instance?): (Vector3?, BasePart?, Instance?)
	if not enabled then return nil, nil, nil end
	local range, cur = if type(maxRange) == "number" and maxRange > 0 then maxRange else activeRange, AutoAimController.GetLockedTarget()
	if cur and not isExcluded(cur.Model, cur.Part, excludeModel) then
		local _, origin = getLocalContext()
		if (cur.Part.Position - origin).Magnitude <= range then return cur.Part.Position, cur.Part, cur.Model end
	end
	local fresh = scanBestTarget(range, excludeModel)
	return if fresh then fresh.Part.Position else nil, if fresh then fresh.Part else nil, if fresh then fresh.Model else nil
end
function AutoAimController.GetAimPoint(maxRange: number?, excludeModel: Instance?): Vector3? return (AutoAimController.GetAimTarget(maxRange, excludeModel)) end
function AutoAimController.Init(_deps: any?)
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if player then
		local existing = player:GetAttribute("AutoAimEnabled")
		if typeof(existing) == "boolean" then enabled = existing else player:SetAttribute("AutoAimEnabled", enabled) end
		attrConn = player:GetAttributeChangedSignal("AutoAimEnabled"):Connect(function()
			local v = player:GetAttribute("AutoAimEnabled")
			if typeof(v) == "boolean" and v ~= enabled then AutoAimController.SetEnabled(v) end
		end)
	end
	buildReticleGui()
	table.clear(trackedProps)
	for _, desc in Workspace:GetDescendants() do
		if desc:IsA("Model") or desc:IsA("BasePart") then tryTrackProp(desc) end
	end
	descAddedConn = Workspace.DescendantAdded:Connect(function(inst: Instance)
		if inst:IsA("Model") or inst:IsA("BasePart") then
			task.defer(function()
				if initialized and inst.Parent then tryTrackProp(inst) end
			end)
		end
	end)
	descRemConn = Workspace.DescendantRemoving:Connect(function(inst: Instance)
		trackedProps[inst] = nil
	end)
	renderConn = RunService.PreRender:Connect(function(dt: number)
		if GunAim.active() or not enabled or View.blocked() then
			if reticleGui and reticleGui.Enabled then reticleGui.Enabled = false end
			lockedTarget, lastLockedInst, hasScreenPos = nil, nil, false
			scanAccum = SCAN_INTERVAL_SEC
			return
		end
		scanAccum += dt
		if scanAccum >= SCAN_INTERVAL_SEC then scanAccum = 0; lockedTarget = scanBestTarget(activeRange, nil) end
		updateReticleVisual(dt)
	end)
end
function AutoAimController.Destroy()
	initialized = false
	if renderConn then renderConn:Disconnect(); renderConn = nil end
	if attrConn then attrConn:Disconnect(); attrConn = nil end
	if descAddedConn then descAddedConn:Disconnect(); descAddedConn = nil end
	if descRemConn then descRemConn:Disconnect(); descRemConn = nil end
	table.clear(trackedProps)
	if reticleGui then reticleGui:Destroy(); reticleGui = nil end
	table.clear(bracketBars); reticleRoot, centerDot, lockedTarget, lastLockedInst, _activeToolId, hasScreenPos = nil, nil, nil, nil, nil, false
	lastPosX, lastPosY, lastSz, lastColor, lastBarTrans, lastDotColor, lastDotTrans = -1, -1, -1, nil, -1, nil, -1
end

return AutoAimController
