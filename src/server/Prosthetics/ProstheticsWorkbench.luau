--!strict
-- Lab Body Scan & Cybernetic Prosthetics Workbench controller: handles RequestBodyScan & RequestInstallProsthetic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog") :: ModuleScript)
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local ProstheticPhysicsRunner = require(script.Parent:WaitForChild("ProstheticPhysicsRunner") :: ModuleScript)
local WorkbenchModelBuilder = require(script.Parent:WaitForChild("WorkbenchModelBuilder") :: ModuleScript)

export type WorkbenchDeps = {
	DummySpawner: { [string]: any }?,
	RagdollRig: { [string]: any }?,
	LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?,
	ProfileService: { [string]: any }?,
	StuntClipboard: { [string]: any }?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
}

local ALL_LIMBS: { Types.LimbId } = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local SCAN_COOLDOWN_SEC, INSTALL_COOLDOWN_SEC = 0.4, 0.5
local NEAR_SCAN_MAX, NEAR_INSTALL_MAX = 65, 38

local ProstheticsWorkbench = {}

local depsRef: WorkbenchDeps = {}
local initialized = false
local scanCooldowns: { [Player]: number } = {}
local installCooldowns: { [Player]: number } = {}

local function getDummyPos(model: Model): Vector3
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else model:GetPivot().Position
end

local function isValidDummy(inst: unknown): Model?
	if typeof(inst) == "Instance" and inst:IsA("Model") and inst.Parent and inst:GetAttribute("IsDummy") == true then
		return inst
	end
	return nil
end

local function listActiveDummies(): { Model }
	if depsRef.DummySpawner and type(depsRef.DummySpawner.GetActiveDummies) == "function" then
		local list = depsRef.DummySpawner.GetActiveDummies()
		if type(list) == "table" then return list :: { Model } end
	end
	local out: { Model } = {}
	local folder = workspace:FindFirstChild("Dummies")
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("IsDummy") == true then table.insert(out, child) end
		end
	end
	return out
end

local function resolveDummy(player: Player, dummyModel: unknown, spawnIfMissing: boolean): Model?
	local explicit = isValidDummy(dummyModel)
	if explicit then return explicit end

	local dummies = listActiveDummies()
	local benchPos = WorldAnchors.Alchemy.ProstheticsBenchPos
	local char = player.Character
	local pRoot = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local pPos = if pRoot and pRoot:IsA("BasePart") then pRoot.Position else benchPos

	local bestPlayer: Model?, bestPDist = nil, if spawnIfMissing then NEAR_INSTALL_MAX else NEAR_SCAN_MAX
	local bestLab: Model?, bestLDist = nil, if spawnIfMissing then NEAR_INSTALL_MAX else math.huge
	local bestAny: Model?, bestADist = nil, math.huge

	for _, d in dummies do
		if not d.Parent then continue end
		local pos = getDummyPos(d)
		local dp = (pos - pPos).Magnitude
		if dp < bestPDist then bestPlayer, bestPDist = d, dp end
		if dp < bestADist then bestAny, bestADist = d, dp end
		if d:GetAttribute("Zone") == "Lab" or WorldAnchors.isInsideLab(pos) then
			local dl = (pos - benchPos).Magnitude
			if dl < bestLDist then bestLab, bestLDist = d, dl end
		end
	end

	local chosen = bestPlayer or bestLab or (if not spawnIfMissing then bestAny else nil)
	if chosen then return chosen end
	if spawnIfMissing and depsRef.DummySpawner and type(depsRef.DummySpawner.SpawnDummy) == "function" then
		return depsRef.DummySpawner.SpawnDummy("Hothead", CFrame.new(benchPos + Vector3.new(0, 3.2, 0)), "Lab")
	end
	return nil
end

local function buildScanResult(dummy: Model): Types.BodyScanResult
	local limbHP: { [string]: number } = {}
	local fractured: { [string]: boolean } = {}
	local snap = if depsRef.LimbDamage and type(depsRef.LimbDamage.GetLimbState) == "function"
		then depsRef.LimbDamage.GetLimbState(dummy)
		else nil

	for _, limb in ALL_LIMBS do
		if snap and snap.HP and snap.Fractured then
			limbHP[limb] = math.floor((snap.HP[limb] or GameConfig.Ragdoll.BaseLimbHP) + 0.5)
			fractured[limb] = snap.Fractured[limb] == true
		else
			local hpAttr = dummy:GetAttribute("LimbHP_" .. limb)
			limbHP[limb] = if type(hpAttr) == "number" then math.floor(hpAttr + 0.5) else GameConfig.Ragdoll.BaseLimbHP
			fractured[limb] = dummy:GetAttribute("LimbFractured_" .. limb) == true
		end
	end

	local mood = if depsRef.NpcBrain and type(depsRef.NpcBrain.GetNpcState) == "function"
		then tostring(depsRef.NpcBrain.GetNpcState(dummy) or "Idle")
		else tostring(dummy:GetAttribute("Mood") or "Idle")
	local mutAttr = dummy:GetAttribute("MutationName")
	local mutName: string? = if type(mutAttr) == "string" and mutAttr ~= "" then mutAttr else nil
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	local alive = not (dummy:GetAttribute("IsKnockedOut") == true or (hum ~= nil and hum.Health <= 0))
	local totalHp, injuredLimbs, brokenBones = 0, {}, {}
	for _, limb in ALL_LIMBS do
		local hp = limbHP[limb] or GameConfig.Ragdoll.BaseLimbHP
		totalHp += hp
		if hp < GameConfig.Ragdoll.BaseLimbHP then table.insert(injuredLimbs, limb) end
		if fractured[limb] then table.insert(brokenBones, limb) end
	end
	local bloodAttr = dummy:GetAttribute("BloodPercent")
	local bloodPct = if typeof(bloodAttr) == "number" then math.clamp(math.floor(bloodAttr + 0.5), 0, 100)
		else math.clamp(math.floor((totalHp / (#ALL_LIMBS * GameConfig.Ragdoll.BaseLimbHP)) * 100 + 0.5), 0, 100)

	return {
		DummyId = tostring(dummy:GetAttribute("DummyId") or dummy.Name),
		Archetype = tostring(dummy:GetAttribute("Archetype") or "Hothead"),
		Mood = mood,
		MutationName = mutName,
		LimbHP = limbHP,
		Fractured = fractured,
		Prosthetics = ProstheticPhysicsRunner.GetInstalledMap(dummy),
		Alive = alive,
		BloodPercent = bloodPct,
		InjuredLimbs = injuredLimbs,
		BrokenBones = brokenBones,
	}
end

function ProstheticsWorkbench.ScanDummy(player: Player, dummyModel: Model?): Types.BodyScanResult?
	local dummy = resolveDummy(player, dummyModel, false)
	if not dummy then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "No dummy nearby to scan!", "Info")
		return nil
	end
	local scan = buildScanResult(dummy)
	Remotes.get(Remotes.Names.BodyScanSync):FireClient(player, scan)
	return scan
end

function ProstheticsWorkbench.Init(deps: WorkbenchDeps?)
	if deps then depsRef = deps end
	ProstheticPhysicsRunner.Init({ RagdollRig = depsRef.RagdollRig, LimbDamage = depsRef.LimbDamage, NpcBrain = depsRef.NpcBrain })
	if initialized then return end
	initialized = true
	WorkbenchModelBuilder.Build(function(player: Player)
		ProstheticsWorkbench.ScanDummy(player, nil)
	end)

	Remotes.get(Remotes.Names.RequestBodyScan).OnServerEvent:Connect(function(player: Player, dummyModel: unknown)
		local now = os.clock()
		if now - (scanCooldowns[player] or 0) < SCAN_COOLDOWN_SEC then return end
		scanCooldowns[player] = now
		ProstheticsWorkbench.ScanDummy(player, isValidDummy(dummyModel))
	end)

	Remotes.get(Remotes.Names.RequestInstallProsthetic).OnServerEvent:Connect(function(player: Player, prostheticId: unknown, dummyModel: unknown)
		if type(prostheticId) ~= "string" then return end
		local spec = AlchemyCatalog.Prosthetics[prostheticId :: Types.ProstheticId]
		if not spec then return end
		local now = os.clock()
		if now - (installCooldowns[player] or 0) < INSTALL_COOLDOWN_SEC then return end
		installCooldowns[player] = now

		local dummy = resolveDummy(player, dummyModel, true)
		if not dummy then return end
		local typedId = prostheticId :: Types.ProstheticId
		if not ProstheticPhysicsRunner.InstallProsthetic(dummy, typedId) then return end

		if depsRef.ProfileService and type(depsRef.ProfileService.SetProsthetic) == "function" then
			depsRef.ProfileService.SetProsthetic(player, spec.Slot, typedId)
		end
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Bolted on " .. spec.Name .. "!", "Reward")
		local payload = { Dummy = dummy, ProstheticId = typedId, Slot = spec.Slot }
		if depsRef.OnStuntEvent then
			depsRef.OnStuntEvent(player, "ProstheticInstalled", payload)
		elseif depsRef.StuntClipboard and type(depsRef.StuntClipboard.RecordEvent) == "function" then
			depsRef.StuntClipboard.RecordEvent(player, "ProstheticInstalled", payload)
		end
		ProstheticsWorkbench.ScanDummy(player, dummy)
	end)

	Players.PlayerRemoving:Connect(function(p: Player)
		scanCooldowns[p] = nil
		installCooldowns[p] = nil
	end)
end

function ProstheticsWorkbench.ClearAll()
	ProstheticPhysicsRunner.ClearAll()
	table.clear(scanCooldowns)
	table.clear(installCooldowns)
end

return ProstheticsWorkbench
