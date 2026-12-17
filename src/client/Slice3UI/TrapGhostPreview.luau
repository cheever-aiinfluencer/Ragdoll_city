--!strict
-- Translucent neon-framed ghost preview + forward direction arrow for Build Mode (Slice 3).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))

type TrapSpec = { Name: string, Size: Vector3, Color: Color3 }

local CATALOG = GameConfig.Contraptions.Catalog :: { [string]: TrapSpec }
local GRID_SNAP = GameConfig.Contraptions.GridSnapStuds
local PLACE_RANGE = GameConfig.Contraptions.PlaceRangeStuds
local BOUNDS_MIN = WorldAnchors.Contraptions.BoundsMin
local BOUNDS_MAX = WorldAnchors.Contraptions.BoundsMax
local MIN_SURFACE_Y = math.max(BOUNDS_MIN.Y, 0.2)
local VALID_COLOR = Color3.fromRGB(70, 255, 130)
local INVALID_COLOR = Color3.fromRGB(255, 70, 85)

local localPlayer = Players.LocalPlayer
local TrapGhostPreview = {}

local isActive, currentYawDeg, lastValid = false, 0, false
local currentPartId: Types.TrapPartId = "SpringLauncher"
local lastPos: Vector3? = nil
local ghostModel: Model? = nil
local boxPart: Part? = nil
local selectionBox: SelectionBox? = nil
local arrowShaft: Part? = nil
local arrowLeft: Part? = nil
local arrowRight: Part? = nil
local renderConn: RBXScriptConnection? = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function getSpec(partId: Types.TrapPartId): TrapSpec
	return CATALOG[partId] or CATALOG.SpringLauncher
end

local function makePart(name: string, mat: Enum.Material, trans: number, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = name, true, false, false, false, false
	p.Material, p.Transparency, p.Size, p.Color, p.Parent = mat, trans, size, VALID_COLOR, parent
	return p
end

local function ensureGhostModel()
	if ghostModel and boxPart then
		return
	end
	local model = Instance.new("Model")
	model.Name = "RagdollTrapGhost"
	local box = makePart("GhostBox", Enum.Material.ForceField, 0.55, getSpec(currentPartId).Size, model)

	local outline = Instance.new("SelectionBox")
	outline.Name, outline.Adornee, outline.LineThickness = "NeonFrame", box, 0.08
	outline.SurfaceTransparency, outline.Color3, outline.SurfaceColor3, outline.Parent = 0.86, VALID_COLOR, VALID_COLOR, box

	arrowShaft = makePart("ArrowShaft", Enum.Material.Neon, 0.15, Vector3.new(0.38, 0.2, 2.2), model)
	arrowLeft = makePart("ArrowLeft", Enum.Material.Neon, 0.15, Vector3.new(0.32, 0.2, 1.15), model)
	arrowRight = makePart("ArrowRight", Enum.Material.Neon, 0.15, Vector3.new(0.32, 0.2, 1.15), model)
	model.PrimaryPart = box
	ghostModel, boxPart, selectionBox = model, box, outline
end

local function applyGhostVisuals(cf: CFrame, size: Vector3, valid: boolean)
	local box, outline, shaft, leftW, rightW = boxPart, selectionBox, arrowShaft, arrowLeft, arrowRight
	if not (box and outline and shaft and leftW and rightW) then
		return
	end
	local color = if valid then VALID_COLOR else INVALID_COLOR
	box.Size, box.CFrame, box.Color = size, cf, color
	outline.Color3, outline.SurfaceColor3 = color, color

	local halfY = size.Y * 0.5
	local arrowY = -halfY + math.min(halfY, 1.2)
	local arrowZ = -(size.Z * 0.5 + 1.45)

	shaft.Color, shaft.CFrame = color, cf * CFrame.new(0, arrowY, arrowZ + 0.35)
	leftW.Color, leftW.CFrame = color, cf * CFrame.new(-0.36, arrowY, arrowZ - 0.38) * CFrame.Angles(0, math.rad(-35), 0)
	rightW.Color, rightW.CFrame = color, cf * CFrame.new(0.36, arrowY, arrowZ - 0.38) * CFrame.Angles(0, math.rad(35), 0)
end

local function computeAimPoint(): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local vp = camera.ViewportSize
	local aim = if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse
		then (if vp.Y > vp.X then Vector2.new(vp.X * 0.5, vp.Y * 0.37) else Vector2.new(vp.X * 0.65, vp.Y * 0.52))
		else UserInputService:GetMouseLocation()
	local unitRay = camera:ViewportPointToRay(aim.X, aim.Y)

	local exclude: { Instance } = {}
	if localPlayer.Character then
		table.insert(exclude, localPlayer.Character)
	end
	if ghostModel then
		table.insert(exclude, ghostModel)
	end
	rayParams.FilterDescendantsInstances = exclude

	local hit = workspace:Raycast(unitRay.Origin, unitRay.Direction * 240, rayParams)
	if hit then
		return hit.Position
	end
	if unitRay.Direction.Y < -0.02 then
		local t = math.clamp((MIN_SURFACE_Y - unitRay.Origin.Y) / unitRay.Direction.Y, 6, 120)
		return unitRay.Origin + unitRay.Direction * t
	end
	return unitRay.Origin + unitRay.Direction * 24
end

local function checkValid(pos: Vector3): boolean
	if pos.X < BOUNDS_MIN.X or pos.X > BOUNDS_MAX.X
		or pos.Y < BOUNDS_MIN.Y or pos.Y > BOUNDS_MAX.Y
		or pos.Z < BOUNDS_MIN.Z or pos.Z > BOUNDS_MAX.Z then
		return false
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return (pos - root.Position).Magnitude <= PLACE_RANGE
	end
	local camera = workspace.CurrentCamera
	return camera ~= nil and (pos - camera.CFrame.Position).Magnitude <= PLACE_RANGE
end

local function updatePreview()
	if not isActive then
		return
	end
	local aimPos = computeAimPoint()
	if not aimPos then
		lastPos, lastValid = nil, false
		return
	end
	local spec = getSpec(currentPartId)
	local sx = math.round(aimPos.X / GRID_SNAP) * GRID_SNAP
	local sz = math.round(aimPos.Z / GRID_SNAP) * GRID_SNAP
	local surfaceY = math.max(aimPos.Y, MIN_SURFACE_Y)
	local halfY = spec.Size.Y * 0.5
	local targetY = math.clamp(surfaceY + halfY, MIN_SURFACE_Y + halfY, BOUNDS_MAX.Y)

	local worldPos = Vector3.new(sx, targetY, sz)
	local valid = checkValid(Vector3.new(sx, surfaceY + halfY, sz))
	lastPos, lastValid = worldPos, valid
	applyGhostVisuals(CFrame.new(worldPos) * CFrame.Angles(0, math.rad(currentYawDeg), 0), spec.Size, valid)
end

function TrapGhostPreview.SetActive(enabled: boolean)
	if isActive == enabled then
		return
	end
	isActive = enabled
	if enabled then
		ensureGhostModel()
		if ghostModel then
			ghostModel.Parent = workspace
		end
		updatePreview()
		renderConn = RunService.RenderStepped:Connect(updatePreview)
	else
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		if ghostModel then
			ghostModel.Parent = nil
		end
		lastPos, lastValid = nil, false
	end
end

function TrapGhostPreview.SetPart(partId: Types.TrapPartId)
	if CATALOG[partId] then
		currentPartId = partId
		if isActive then
			updatePreview()
		end
	end
end

function TrapGhostPreview.RotateStep(deltaDeg: number)
	currentYawDeg = (currentYawDeg + deltaDeg) % 360
	if isActive then
		updatePreview()
	end
end

function TrapGhostPreview.GetPlacement(): (Vector3?, number, boolean)
	if not isActive then
		return nil, currentYawDeg, false
	end
	return lastPos, currentYawDeg, lastValid
end

function TrapGhostPreview.IsActive(): boolean
	return isActive
end

function TrapGhostPreview.Destroy()
	TrapGhostPreview.SetActive(false)
	if ghostModel then
		ghostModel:Destroy()
		ghostModel = nil
	end
	boxPart, selectionBox, arrowShaft, arrowLeft, arrowRight = nil, nil, nil, nil, nil
end

return TrapGhostPreview
