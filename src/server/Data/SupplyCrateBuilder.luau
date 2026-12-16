--!strict
-- Spawns, animates, tracks, and atomically consumes Containment Supply Crates in workspace.SupplyCrates.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[SupplyCrateBuilder] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10))

type ActiveCrate = { Id: string, Model: Model, DropPos: Vector3 }

local SupplyCrateBuilder = {}

local DROP_POINTS: { Vector3 } = WorldAnchors.Vehicles.CrateDropPoints
local MAX_CRATES: number = GameConfig.Limits.MaxSupplyCrates
local MIN_CRATE_SPACING = 16
local CRATE_HALF_HEIGHT = 1.2
local FALLBACK_X_OFFSETS = { -18, 18, -26, 26 }

local crateSeq = 0
local cratesFolder: Folder? = nil
local activeCrates: { [string]: ActiveCrate } = {}

local function getModelPos(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return if inst.PrimaryPart then inst.PrimaryPart.Position else inst:GetPivot().Position
	end
	return if inst:IsA("BasePart") then inst.Position else nil
end

local function collectOccupiedPositions(folder: Folder): { Vector3 }
	local positions: { Vector3 } = {}
	for id, crate in activeCrates do
		if crate.Model.Parent then
			table.insert(positions, crate.DropPos)
			local livePos = getModelPos(crate.Model)
			if livePos then table.insert(positions, livePos) end
		else
			activeCrates[id] = nil
		end
	end
	for _, child in folder:GetChildren() do
		local pos = getModelPos(child)
		if pos then table.insert(positions, pos) end
	end
	local rareCrate = workspace:FindFirstChild("RareBlueprintCrate")
	local rarePos = if rareCrate then getModelPos(rareCrate) else nil
	if rarePos then table.insert(positions, rarePos) end
	return positions
end

local function isWellSpaced(candidate: Vector3, occupied: { Vector3 }): boolean
	local minSq = MIN_CRATE_SPACING * MIN_CRATE_SPACING
	for _, pos in occupied do
		local dx, dz = candidate.X - pos.X, candidate.Z - pos.Z
		if (dx * dx + dz * dz) < minSq then return false end
	end
	return true
end

local function countActive(folder: Folder): number
	local tracked, inFolder = 0, 0
	for id, crate in activeCrates do
		if crate.Model.Parent then tracked += 1 else activeCrates[id] = nil end
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then inFolder += 1 end
	end
	return math.max(tracked, inFolder)
end

local function pickDropPoint(folder: Folder): Vector3?
	local occupied = collectOccupiedPositions(folder)
	local free: { Vector3 } = {}
	for _, pt in DROP_POINTS do
		if isWellSpaced(pt, occupied) then table.insert(free, pt) end
	end
	if #free > 0 then return free[math.random(1, #free)] end

	for _, pt in DROP_POINTS do
		for _, offsetX in FALLBACK_X_OFFSETS do
			local candidate = Vector3.new(math.clamp(pt.X + offsetX, -72, 72), pt.Y, math.clamp(pt.Z, -14, 14))
			if isWellSpaced(candidate, occupied) then return candidate end
		end
	end
	return nil
end

local function addCratePart(model: Model, name: string, size: Vector3, cf: CFrame, mat: Enum.Material, color: Color3, collide: boolean): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Anchored, part.CanCollide = name, size, cf, true, collide
	part.Material, part.Color = mat, color
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function attachPillLabel(body: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.MaxDistance, gui.AlwaysOnTop = 45, false
	gui.Size, gui.StudsOffset, gui.Parent = UDim2.fromOffset(148, 32), Vector3.new(0, 3.0, 0), body

	local pill = Instance.new("Frame")
	pill.Size, pill.BorderSizePixel = UDim2.fromScale(1, 1), 0
	pill.BackgroundColor3, pill.BackgroundTransparency, pill.Parent = Color3.fromRGB(16, 20, 26), 0.16, gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), pill

	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Transparency, stroke.Thickness = Color3.fromRGB(218, 178, 86), 0.45, 1.2
	stroke.ApplyStrokeMode, stroke.Parent = Enum.ApplyStrokeMode.Border, pill

	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	lbl.Font, lbl.TextScaled, lbl.TextSize = Enum.Font.GothamBold, false, 13
	lbl.TextColor3, lbl.Text, lbl.Parent = Color3.fromRGB(244, 214, 128), "SUPPLY CRATE", pill
end

function SupplyCrateBuilder.InitFolder(): Folder
	local existing = workspace:FindFirstChild("SupplyCrates")
	if existing and existing:IsA("Folder") then
		cratesFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "SupplyCrates", workspace
	cratesFolder = folder
	return folder
end

function SupplyCrateBuilder.GetActiveCount(): number
	return countActive(cratesFolder or SupplyCrateBuilder.InitFolder())
end

function SupplyCrateBuilder.Spawn(onTriggered: (Player, string) -> (), owner: Player?, near: Vector3?): Model?
	local folder = cratesFolder or SupplyCrateBuilder.InitFolder()
	if countActive(folder) >= MAX_CRATES then return nil end
	local dropPt = near or pickDropPoint(folder)
	if not dropPt then return nil end

	crateSeq += 1
	local crateId = "SupplyCrate_" .. tostring(crateSeq)
	local surfaceY = if near then near.Y elseif math.abs(dropPt.Z) > 17 then WorldAnchors.Y.SidewalkTop else WorldAnchors.Y.RoadTop
	local landPos = Vector3.new(dropPt.X, surfaceY + CRATE_HALF_HEIGHT + 0.02, dropPt.Z)
	local startPos = landPos + Vector3.new(0, if near and workspace:Raycast(landPos, Vector3.yAxis * 38) then 4 else 38, 0)

	local model = Instance.new("Model")
	model.Name = crateId
	if owner then model:SetAttribute("StarterOwner",owner.UserId); game:GetService("Debris"):AddItem(model,60) end
	model:SetAttribute("CrateId", crateId)
	model:SetAttribute("IsSupplyCrate", true)

	local bodyCf = CFrame.new(startPos)
	local body = addCratePart(model, "CrateBody", Vector3.new(3.2, 2.4, 2.6), bodyCf, Enum.Material.Metal, Color3.fromRGB(62, 68, 56), owner == nil)
	model.PrimaryPart = body

	-- Grounded military/industrial dark charcoal reinforcement lid, skid base & corner brackets
	local charcoal = Color3.fromRGB(38, 42, 46)
	addCratePart(model, "LidRim", Vector3.new(3.34, 0.34, 2.74), bodyCf * CFrame.new(0, 1.04, 0), Enum.Material.Metal, Color3.fromRGB(46, 50, 46), false)
	addCratePart(model, "BaseSkid", Vector3.new(3.32, 0.24, 2.72), bodyCf * CFrame.new(0, -1.08, 0), Enum.Material.Metal, charcoal, false)
	for i, sx in { -1.52, 1.52 } do
		for j, sz in { -1.22, 1.22 } do
			addCratePart(model, string.format("Corner_%d_%d", i, j), Vector3.new(0.26, 2.44, 0.26), bodyCf * CFrame.new(sx, 0, sz), Enum.Material.Metal, charcoal, false)
		end
	end

	-- Subtle amber latch strip, compact beacon lens & muted tactical parachute
	local amber = Color3.fromRGB(224, 168, 52)
	addCratePart(model, "AmberLatchStrip", Vector3.new(1.15, 0.14, 2.68), bodyCf * CFrame.new(0, 0.72, 0), Enum.Material.Neon, amber, false)
	addCratePart(model, "BeaconCap", Vector3.new(0.32, 0.14, 0.32), bodyCf * CFrame.new(0, 1.26, 0), Enum.Material.Neon, amber, false)

	local canopy = addCratePart(model, "Parachute", Vector3.new(5.4, 1.8, 5.4), bodyCf * CFrame.new(0, 4.6, 0), Enum.Material.Fabric, Color3.fromRGB(118, 114, 92), false)
	canopy.Shape = Enum.PartType.Ball

	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Parent = Color3.fromRGB(235, 182, 72), 1.1, 12, body
	attachPillLabel(body)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Open Supply Crate", "Supply Crate"
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0.35, 14, false
	if owner then prompt.ActionText="Try for 45s"; prompt.ObjectText=owner.DisplayName.."'s starter crate" end
	prompt.Triggered:Connect(function(player: Player) onTriggered(player, crateId) end)
	prompt.Parent = body

	model.Parent = folder
	activeCrates[crateId] = { Id = crateId, Model = model, DropPos = landPos }

	local cfVal = Instance.new("CFrameValue")
	cfVal.Value = CFrame.new(startPos)
	cfVal.Changed:Connect(function(cf: CFrame) if model.Parent then model:PivotTo(cf) end end)
	local tween = TweenService:Create(cfVal, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = CFrame.new(landPos) })
	tween.Completed:Connect(function()
		cfVal:Destroy()
		if canopy.Parent then canopy:Destroy() end
	end)
	tween:Play()
	return model
end

function SupplyCrateBuilder.Consume(player: Player, crateId: string, maxRange: number): boolean
	local crate = activeCrates[crateId]
	if not crate or not crate.Model.Parent or not crate.Model.PrimaryPart then return false end
	local owner=crate.Model:GetAttribute("StarterOwner")
	if owner and owner~=player.UserId then return false end
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then return false end
	if (root.Position - crate.Model.PrimaryPart.Position).Magnitude > maxRange then return false end

	activeCrates[crateId] = nil
	crate.Model:Destroy()
	return true
end
return SupplyCrateBuilder
