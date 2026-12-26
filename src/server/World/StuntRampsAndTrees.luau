--!strict
-- Builds 12 snapping destructible street trees with auto-regrow + shared vehicle/cash helpers for stunt ramps.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local PartUtil = require((script.Parent :: Instance):WaitForChild("WorldPartUtil") :: ModuleScript)
local ServerRoot = (script.Parent :: Instance).Parent :: Instance
local Progression = require(ServerRoot:WaitForChild("Data"):WaitForChild("ProgressionAndCrates") :: ModuleScript)

local StuntRampsAndTrees = {}

type DynamicPart = { Part: Part, HomeCF: CFrame, IsPrimary: boolean, IsCanopy: boolean, Weld: WeldConstraint? }
type TreeRecord = { Model: Model, Trunk: Part, CrownLow: Part, Parts: { DynamicPart }, Intact: boolean, LastTouch: number, Version: number }

local TREE_MIN_IMPACT, TREE_REGROW_SEC = 26, 25
local activeTrees: { TreeRecord } = {}
local onStuntJumpCb: ((Player, string) -> ())? = nil

function StuntRampsAndTrees.SetOnStuntJump(cb: ((Player, string) -> ())?)
	onStuntJumpCb = cb
end

function StuntRampsAndTrees.ResolveVehicle(hit: BasePart): (Model?, BasePart?, Player?)
	local cur: Instance? = hit
	while cur and cur ~= workspace do
		if cur:IsA("Model") then
			local seat = cur:FindFirstChildOfClass("VehicleSeat")
			if seat then
				local occ = seat.Occupant
				local driver = if occ and occ.Parent then Players:GetPlayerFromCharacter(occ.Parent) else nil
				return cur, cur.PrimaryPart or seat, driver
			end
		end
		cur = cur.Parent
	end
	return nil, nil, nil
end

function StuntRampsAndTrees.AwardDriverCash(driver: Player?, pos: Vector3, amount: number, label: string, isTree: boolean?, retryCF: CFrame?)
	if not driver or driver.Parent ~= Players then return end
	-- Credit once to the synced wallet. Keep the original driver-only burst below.
	Progression.AwardCash(driver, amount)
	Remotes.get(Remotes.Names.CashBurstEvent):FireClient(driver, pos, amount, label)
	if not isTree then
		require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(driver, 8, "FirstStuntOrRamp")
		require(script.Parent.Parent.Data.StarterOnboardingService).NotifyEvent(driver,"LaunchRamp")
		local humanoid = driver.Character and driver.Character:FindFirstChildOfClass("Humanoid")
		require(script.Parent.Parent.Combat.StuntClipboard).RecordEvent(driver, "VehicleRamp", {
			Pos = pos,
			RewardCash = amount,
			Label = label,
			RetryCF = retryCF,
		})
		if humanoid and humanoid.SeatPart then require(script.Parent.LaunchTrail)(humanoid.SeatPart) end
	end
	if onStuntJumpCb then
		task.spawn(require(script.Parent.Parent.AI.CityLife).react,"Jump",pos,driver)
		onStuntJumpCb(driver, label)
	end
end

local function emitLeafBurst(pos: Vector3)
	local p = PartUtil.MakePart({ Name = "LeafBurst", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(pos), Color = Color3.fromRGB(68, 124, 52), CanCollide = false, CastShadow = false, Transparency = 1, Parent = workspace })
	p.CanTouch, p.CanQuery = false, false
	local em = Instance.new("ParticleEmitter")
	em.Color = ColorSequence.new(Color3.fromRGB(62, 122, 46), Color3.fromRGB(116, 166, 66))
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.25) })
	em.Lifetime, em.Speed = NumberRange.new(0.85, 1.55), NumberRange.new(12, 26)
	em.SpreadAngle, em.RotSpeed = Vector2.new(180, 180), NumberRange.new(-220, 220)
	em.Acceleration, em.Drag, em.Enabled, em.Parent = Vector3.new(0, -18, 0), 1.6, false, p
	em:Emit(28)
	Debris:AddItem(p, 2.2)
end

local function restoreTree(rec: TreeRecord, animate: boolean)
	rec.Version += 1
	local ver = rec.Version
	rec.Intact = true
	rec.Model:SetAttribute("TreeIntact", true)
	for _, dp in rec.Parts do
		if dp.Weld then dp.Weld.Enabled = false end
		dp.Part.Anchored = true
		dp.Part.AssemblyLinearVelocity, dp.Part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	end
	local function finalize()
		if rec.Version ~= ver or not rec.Model.Parent then return end
		for _, dp in rec.Parts do
			dp.Part.CFrame, dp.Part.Transparency = dp.HomeCF, 0
			dp.Part.CanCollide, dp.Part.Anchored = not dp.IsCanopy, dp.IsPrimary
			if dp.Weld then dp.Weld.Enabled = true end
		end
	end
	if not animate then finalize(); return end
	for _, dp in rec.Parts do dp.Part.CanCollide, dp.Part.Transparency = false, 1 end
	task.spawn(function()
		local start, dur = os.clock(), 0.65
		while rec.Version == ver and rec.Model.Parent do
			local t = math.clamp((os.clock() - start) / dur, 0, 1)
			local alpha = 1 - (1 - t) ^ 3
			local dy = Vector3.new(0, -5.5 * (1 - alpha), 0)
			for _, dp in rec.Parts do dp.Part.CFrame, dp.Part.Transparency = dp.HomeCF + dy, 1 - alpha end
			if t >= 1 then break end
			task.wait()
		end
		finalize()
	end)
end

local function buildDestructibleTree(parent: Folder, idx: number, pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "StreetTree_" .. idx
	-- Grounded planter curb (+0.22), cast-iron metal tree grate (+0.38), collar (+0.56) & wood stump
	PartUtil.MakePart({ Name = "PlanterCurb", Size = Vector3.new(3.8, 0.22, 3.8), CFrame = CFrame.new(pos + Vector3.new(0, 0.11, 0)), Color = Color3.fromRGB(108, 102, 96), Material = Enum.Material.Concrete, Parent = m })
	PartUtil.MakePart({ Name = "MetalTreeGrate", Size = Vector3.new(3.1, 0.16, 3.1), CFrame = CFrame.new(pos + Vector3.new(0, 0.30, 0)), Color = Color3.fromRGB(40, 44, 50), Material = Enum.Material.DiamondPlate, Parent = m })
	PartUtil.MakePart({ Name = "GrateCollar", Size = Vector3.new(0.18, 1.85, 1.85), CFrame = CFrame.new(pos + Vector3.new(0, 0.47, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(32, 36, 42), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	PartUtil.MakePart({ Name = "WoodStump", Size = Vector3.new(0.9, 1.4, 1.4), CFrame = CFrame.new(pos + Vector3.new(0, 0.85, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(64, 48, 36), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })

	local trunkCF = CFrame.new(pos + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local trunk = PartUtil.MakePart({ Name = "TrunkBase", Size = Vector3.new(4.6, 1.35, 1.35), CFrame = trunkCF, Color = Color3.fromRGB(70, 54, 42), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Anchored = true, Parent = m })
	trunk.CustomPhysicalProperties = PhysicalProperties.new(0.65, 0.55, 0.15)
	local upperCF = CFrame.new(pos + Vector3.new(0, 7.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local upper = PartUtil.MakePart({ Name = "TrunkUpper", Size = Vector3.new(4.2, 0.96, 0.96), CFrame = upperCF, Color = Color3.fromRGB(78, 60, 46), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Anchored = false, Parent = m })

	local function weldPart(p: Part): WeldConstraint
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = trunk, p, p
		return w
	end
	local dyn: { DynamicPart } = {
		{ Part = trunk, HomeCF = trunkCF, IsPrimary = true, IsCanopy = false, Weld = nil },
		{ Part = upper, HomeCF = upperCF, IsPrimary = false, IsCanopy = false, Weld = weldPart(upper) },
	}
	local crownSpecs = {
		{ name = "CrownLow", sz = Vector3.new(7.4, 4.0, 7.4), off = Vector3.new(0, 9.6, 0), col = Color3.fromRGB(52, 70, 44) },
		{ name = "CrownMid", sz = Vector3.new(6.2, 3.7, 6.2), off = Vector3.new(0.85, 11.6, -0.55), col = Color3.fromRGB(64, 84, 52) },
		{ name = "CrownTop", sz = Vector3.new(4.8, 3.2, 4.8), off = Vector3.new(-0.65, 12.9, 0.5), col = Color3.fromRGB(74, 94, 56) },
	}
	local cLow: Part = trunk
	for i, cs in crownSpecs do
		local cf = CFrame.new(pos + cs.off)
		local p = PartUtil.MakePart({ Name = cs.name, Size = cs.sz, CFrame = cf, Color = cs.col, Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, Anchored = false, CanCollide = false, Parent = m })
		p.Massless = true
		if i == 1 then cLow = p end
		table.insert(dyn, { Part = p, HomeCF = cf, IsPrimary = false, IsCanopy = true, Weld = weldPart(p) })
	end

	m.PrimaryPart = trunk
	m:SetAttribute("DestructibleTree", true); m:SetAttribute("TreeIntact", true)
	m:SetAttribute("HomeCFrame", trunkCF); m:SetAttribute("PropZone", "Street")
	m.Parent = parent

	local rec: TreeRecord = { Model = m, Trunk = trunk, CrownLow = cLow, Parts = dyn, Intact = true, LastTouch = 0, Version = 0 }
	table.insert(activeTrees, rec)
	trunk.Touched:Connect(function(hit: BasePart)
		if not rec.Intact or hit.Anchored or hit:IsDescendantOf(m) then return end
		local now = os.clock()
		if now - rec.LastTouch < 0.35 then return end
		local vel = hit.AssemblyLinearVelocity
		local speed = vel.Magnitude
		if speed < TREE_MIN_IMPACT then return end
		local veh, _, driver = StuntRampsAndTrees.ResolveVehicle(hit)
		if not veh then
			if hit.Parent and Players:GetPlayerFromCharacter(hit.Parent) and speed < 44 then return end
			if hit.AssemblyMass < 2 then return end
		end
		rec.LastTouch, rec.Intact, rec.Version = now, false, rec.Version + 1
		local snapVer = rec.Version
		m:SetAttribute("TreeIntact", false)
		cLow.CanCollide, trunk.Anchored = true, false
		local away = Vector3.new(vel.X, 0, vel.Z)
		if away.Magnitude < 1 then away = Vector3.new(trunk.Position.X - hit.Position.X, 0, trunk.Position.Z - hit.Position.Z) end
		away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(1, 0, 0)
		local mass = math.max(trunk.AssemblyMass, 6)
		trunk:ApplyImpulse((away * math.clamp(speed * 0.95, 26, 62) + Vector3.new(0, math.clamp(speed * 0.4, 12, 26), 0)) * mass)
		trunk.AssemblyAngularVelocity = Vector3.new(0, 1, 0):Cross(away) * math.clamp(speed * 0.18, 4.5, 11)
		emitLeafBurst(trunk.Position + Vector3.new(0, 5.5, 0))
		StuntRampsAndTrees.AwardDriverCash(driver, trunk.Position + Vector3.new(0, 4, 0), 15, "+$15 TIMBER!", true)
		task.delay(TREE_REGROW_SEC, function()
			if rec.Version == snapVer and rec.Model.Parent then restoreTree(rec, true) end
		end)
	end)
end

function StuntRampsAndTrees.BuildTrees(parent: Folder)
	table.clear(activeTrees)
	local y = WorldAnchors.Y.SidewalkTop
	for i, pos in {
		Vector3.new(-122, y, -18.8), Vector3.new(-82, y, -18.8), Vector3.new(-42, y, -18.8),
		Vector3.new(42, y, -18.8), Vector3.new(82, y, -18.8), Vector3.new(122, y, -18.8),
		Vector3.new(-122, y, 18.8), Vector3.new(-82, y, 18.8), Vector3.new(-42, y, 18.8),
		Vector3.new(42, y, 18.8), Vector3.new(82, y, 18.8), Vector3.new(122, y, 18.8),
	} do
		buildDestructibleTree(parent, i, pos)
	end
end

function StuntRampsAndTrees.ResetTrees()
	for _, rec in activeTrees do
		if rec.Model.Parent then restoreTree(rec, false) end
	end
end

return StuntRampsAndTrees
