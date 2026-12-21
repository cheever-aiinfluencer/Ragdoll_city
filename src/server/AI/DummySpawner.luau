--!strict
-- Spawns smooth rounded pure-white R15 mannequin NPCs, enforces entity caps, and wires RequestSpawnDummy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local NpcRigBuilder = require((script.Parent :: Instance):WaitForChild("NpcRigBuilder") :: ModuleScript)
local NpcAppearanceBuilder = require((script.Parent :: Instance):WaitForChild("NpcAppearanceBuilder") :: ModuleScript)

export type DummySpawnerDeps = {
	RagdollRig: { [string]: any }?,
	LimbDamage: { [string]: any }?,
	OnDummySpawned: ((model: Model, archetype: Types.NpcArchetype, zone: string) -> ())?,
	OnDummyDespawned: ((model: Model) -> ())?,
}

local WALK_SPEEDS: { [Types.NpcArchetype]: number } = {
	Hothead = 14,
	Coward = 13,
	Medic = 15,
	Cop = 15,
}

local SPAWN_COOLDOWN_SEC = 0.5
local STREET_ARCH_CYCLE: { Types.NpcArchetype } = { "Coward", "Hothead", "Coward", "Hothead", "Cop" }
local DummySpawner = {}

local depsRef: DummySpawnerDeps = {}
local dummiesFolder: Folder? = nil
local activeDummies: { Model } = {}
local spawnSeq = 0
local spawnIdx: { [string]: number } = { Street = 0, Lab = 0 }
local playerCooldowns: { [Player]: number } = {}
local targetStreetCount = GameConfig.Limits.MaxStreetDummies
local initialized = false

local function getFolder(): Folder
	if dummiesFolder and dummiesFolder.Parent then return dummiesFolder end
	local existing = workspace:FindFirstChild("Dummies")
	if existing and existing:IsA("Folder") then dummiesFolder = existing; return existing end
	local f = Instance.new("Folder")
	f.Name, f.Parent = "Dummies", workspace
	dummiesFolder = f
	return f
end

local function buildDummyModel(dummyId: string, archetype: Types.NpcArchetype, zone: string, cf: CFrame, seqNum: number): Model
	local walkSpeed = WALK_SPEEDS[archetype] or 13.5
	local subjectNum = ((seqNum - 1) % 99) + 1
	local isStreetCivilian = zone ~= "Lab" and archetype ~= "Cop"
	local displayName = if zone == "Lab"
		then string.format("Dummy #%02d", subjectNum)
		elseif archetype == "Cop" then "Police"
		else ""
	local model = NpcRigBuilder.BuildR15Rig(dummyId, displayName, walkSpeed, cf)

	if isStreetCivilian then
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end

	model:SetAttribute("DummyId", dummyId)
	model:SetAttribute("IsDummy", true)
	model:SetAttribute("Archetype", archetype)
	model:SetAttribute("Zone", zone)
	model:SetAttribute("Grabbable", true)
	model:SetAttribute("Mood", "Stroll")
	if zone == "Lab" then
		model:SetAttribute("SubjectNumber", subjectNum)
	end

	NpcAppearanceBuilder.Apply(model, archetype, zone, subjectNum)
	return model
end

local function evictOldest(preferZone: string?)
	local pick: Model? = nil
	for _, d in activeDummies do
		local okZone = (preferZone == nil) or (d:GetAttribute("Zone") == preferZone)
		if okZone and not d:GetAttribute("CityRole") and not d:GetAttribute("IsGangMember") and not d:GetAttribute("CityGreeter") and not d:GetAttribute("IsRagdolled") and not d:GetAttribute("IsGrabbed") then pick = d; break end
	end
	if not pick and preferZone then
		for _, d in activeDummies do
			if d:GetAttribute("Zone") == preferZone then pick = d; break end
		end
	end
	if pick or activeDummies[1] then DummySpawner.DespawnDummy((pick or activeDummies[1]) :: Model) end
end

local function pruneActive()
	for i = #activeDummies, 1, -1 do
		if not activeDummies[i].Parent then
			table.remove(activeDummies, i)
		end
	end
end

local function countZone(zone: string): number
	pruneActive()
	local n = 0
	for _, d in activeDummies do
		if d:GetAttribute("Zone") == zone then n += 1 end
	end
	return n
end

function DummySpawner.ApplySwatGear(model: Model, isJuggernaut: boolean?)
	NpcAppearanceBuilder.ApplySwatGear(model, isJuggernaut)
end

function DummySpawner.DespawnDummy(model: Model)
	local idx = table.find(activeDummies, model)
	if idx then table.remove(activeDummies, idx) end
	if depsRef.OnDummyDespawned then depsRef.OnDummyDespawned(model) end
	if model.Parent then model:Destroy() end
end

function DummySpawner.SpawnDummy(archetype: string, spawnCFrame: CFrame?, zone: string?): Model?
	if not WALK_SPEEDS[archetype :: Types.NpcArchetype] then return nil end
	local typed = archetype :: Types.NpcArchetype
	local resolvedZone = if zone == "Lab" then "Lab" else "Street"
	local zoneCap = if resolvedZone == "Lab" then GameConfig.Limits.MaxLabDummies else targetStreetCount

	while countZone(resolvedZone) >= zoneCap do evictOldest(resolvedZone) end
	while #activeDummies >= GameConfig.Limits.MaxActiveDummies do evictOldest(nil) end

	local spawns = if resolvedZone == "Lab" then WorldAnchors.DummySpawns.Lab else WorldAnchors.DummySpawns.Street
	local i = (spawnIdx[resolvedZone] or 0) % #spawns + 1
	spawnIdx[resolvedZone] = i
	local jitter = Vector3.new((math.random() - 0.5) * 2.5, 0.8, (math.random() - 0.5) * 2.5)

	spawnSeq += 1
	local model = buildDummyModel(string.format("Dummy_%d", spawnSeq), typed, resolvedZone, spawnCFrame or CFrame.new(spawns[i] + jitter), spawnSeq)
	model.Parent = getFolder()
	if model.PrimaryPart then pcall(function() (model.PrimaryPart :: BasePart):SetNetworkOwner(nil) end) end
	table.insert(activeDummies, model)

	if depsRef.RagdollRig then
		local setupFn = depsRef.RagdollRig.SetupCharacter or depsRef.RagdollRig.SetupRig
		if type(setupFn) == "function" then
			setupFn(model)
		end
	end
	if depsRef.LimbDamage and type(depsRef.LimbDamage.RegisterDummy) == "function" then depsRef.LimbDamage.RegisterDummy(model) end
	if depsRef.OnDummySpawned then depsRef.OnDummySpawned(model, typed, resolvedZone) end
	return model
end

function DummySpawner.ClearZone(zone: string?)
	for i = #activeDummies, 1, -1 do
		local d = activeDummies[i]
		if zone == nil or d:GetAttribute("Zone") == zone then DummySpawner.DespawnDummy(d) end
	end
end

function DummySpawner.GetActiveDummies(): { Model }
	local out: { Model } = {}
	for _, d in activeDummies do
		if d.Parent then table.insert(out, d) end
	end
	return out
end

function DummySpawner.HasCapacity(zone: string): boolean
	pruneActive()
	local cap=if zone=="Lab" then GameConfig.Limits.MaxLabDummies else targetStreetCount
	return #activeDummies<GameConfig.Limits.MaxActiveDummies and countZone(zone)<cap
end

function DummySpawner.SetTargetRagdollCount(count: number)
	local clamped = math.clamp(math.floor(count + 0.5), 6, GameConfig.Limits.MaxActiveDummies)
	targetStreetCount = clamped
	while countZone("Street") > targetStreetCount do evictOldest("Street") end
	local maxStreet = math.min(targetStreetCount, GameConfig.Limits.MaxActiveDummies - countZone("Lab"))
	while countZone("Street") < maxStreet and #activeDummies < GameConfig.Limits.MaxActiveDummies do
		local arch = STREET_ARCH_CYCLE[(spawnSeq % #STREET_ARCH_CYCLE) + 1]
		if not DummySpawner.SpawnDummy(arch, nil, "Street") then break end
	end
end

function DummySpawner.ApplyNpcLookToActive(spec: NpcAppearanceBuilder.NpcLookSpec)
	NpcAppearanceBuilder.SetLookPreferences(spec)
	for _, d in activeDummies do
		if d.Parent and d:GetAttribute("Zone") == "Street" then
			NpcAppearanceBuilder.ApplyLookToDummy(d, spec)
		end
	end
end

function DummySpawner.SpawnInitialPopulation()
	local outdoorPlan: { { arch: string, pos: Vector3 } } = {
		{ arch = "Hothead", pos = Vector3.new(-112, 3, -22) }, { arch = "Coward", pos = Vector3.new(-74, 3, 22) },
		{ arch = "Coward", pos = Vector3.new(-42, 3, -22) }, { arch = "Cop", pos = Vector3.new(42, 3, -22) },
		{ arch = "Hothead", pos = Vector3.new(76, 3, 22) }, { arch = "Coward", pos = Vector3.new(112, 3, -22) },
		{ arch = "Coward", pos = Vector3.new(-17, 3, 72) }, { arch = "Hothead", pos = Vector3.new(-34, 3, 152) },
		{ arch = "Coward", pos = Vector3.new(34, 3, 174) }, { arch = "Cop", pos = Vector3.new(-10, 3, 198) },
		{ arch = "Hothead", pos = Vector3.new(-162, 3, 22) }, { arch = "Coward", pos = Vector3.new(-202, 3, 16) },
		{ arch = "Hothead", pos = Vector3.new(-234, 3, -24) }, { arch = "Cop", pos = Vector3.new(162, 3, -22) },
		{ arch = "Hothead", pos = Vector3.new(196, 16.5, -5) }, { arch = "Coward", pos = Vector3.new(186, 3, 22) },
	}
	for _, entry in outdoorPlan do DummySpawner.SpawnDummy(entry.arch, CFrame.new(entry.pos), "Street") end
	for _, a in { "Hothead", "Coward", "Coward" } do DummySpawner.SpawnDummy(a, nil, "Lab") end
end

function DummySpawner.Init(deps: DummySpawnerDeps?)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	getFolder()
	Remotes.get(Remotes.Names.RequestSpawnDummy).OnServerEvent:Connect(function(player: Player, archetype: unknown, location: unknown)
		if type(archetype) ~= "string" or not WALK_SPEEDS[archetype :: Types.NpcArchetype] then return end
		if location ~= "Lab" and location ~= "Street" then return end
		local now = os.clock()
		if now - (playerCooldowns[player] or 0) < SPAWN_COOLDOWN_SEC then return end
		playerCooldowns[player] = now
		DummySpawner.SpawnDummy(archetype, nil, location :: string)
	end)
	Players.PlayerRemoving:Connect(function(p: Player) playerCooldowns[p] = nil end)
end

return DummySpawner
