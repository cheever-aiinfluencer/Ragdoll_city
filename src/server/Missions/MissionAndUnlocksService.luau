--!strict
-- Phase 2: Server-authoritative GTA Mission Chain, Permanent Unlocks, Personal Garage Spawner,
-- Kevlar Body Armor Shield, Skyline Safehouse Fast-Travel, and Burner Phone Clear-Stars.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[MissionAndUnlocksService] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10) :: ModuleScript)

export type MissionDeps = {
	ProfileService: { [string]: any },
	ProgressionAndCrates: { [string]: any }?,
	WantedEscalationService: { [string]: any }?,
	VehicleFactory: { [string]: any }?,
	StuntClipboard: { [string]: any }?,
}

local MissionAndUnlocksService = {}

local depsRef: MissionDeps? = nil
local initialized = false
local peakWanted: { [Player]: number } = {}
local lastClearStarsAt: { [Player]: number } = {}
local lastGarageSpawnAt: { [Player]: number } = {}
local lastSafehouseAt: { [Player]: number } = {}
local personalVehicles: { [Player]: Model } = {}
local charConns: { [Player]: { RBXScriptConnection } } = {}

local function toast(player: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	if player.Parent then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, msg, accent)
	end
end

local function getProfile(player: Player): Types.PlayerProfileV1?
	local deps = depsRef
	if not deps or not deps.ProfileService then return nil end
	return deps.ProfileService.GetProfile(player)
end

local function getArmorMaxForLevel(level: number): number
	local tiers = GameConfig.Perks.ArmorTierMax
	return tiers[math.clamp(math.floor(level), 0, 2)] or 0
end

local function attachKevlarVest(char: Model, tier: number)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then return end
	local old = char:FindFirstChild("PlayerBodyArmorVest")
	if old then old:Destroy() end

	local vest = Instance.new("Part")
	vest.Name = "PlayerBodyArmorVest"
	vest.Size = torso.Size + Vector3.new(0.24, 0.08, 0.30)
	vest.Color = if tier >= 2 then Color3.fromRGB(22, 26, 36) else Color3.fromRGB(28, 36, 48)
	vest.Material = Enum.Material.SmoothPlastic
	vest.Anchored, vest.CanCollide, vest.Massless, vest.CanQuery, vest.CanTouch = false, false, true, false, false
	vest.CFrame = torso.CFrame
	vest.Parent = char
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = torso, vest, vest

	local trim = Instance.new("Part")
	trim.Name = "ArmorStripe"
	trim.Size = Vector3.new(vest.Size.X * 0.74, 0.16, vest.Size.Z + 0.04)
	trim.Color = if tier >= 2 then Color3.fromRGB(246, 198, 52) else Color3.fromRGB(58, 178, 255)
	trim.Material = Enum.Material.Neon
	trim.Anchored, trim.CanCollide, trim.Massless, trim.CanQuery, trim.CanTouch = false, false, true, false, false
	trim.CFrame = torso.CFrame * CFrame.new(0, 0.25, 0)
	trim.Parent = vest
	local w2 = Instance.new("WeldConstraint")
	w2.Part0, w2.Part1, w2.Parent = vest, trim, trim
end

function MissionAndUnlocksService.ApplyArmorToCharacter(player: Player, char: Model, minLevel: number?)
	local prof = getProfile(player)
	local savedLevel = if prof and typeof(prof.ArmorLevel) == "number" then prof.ArmorLevel else 0
	local effectiveLevel = math.max(savedLevel, minLevel or 0)
	local maxArmor = getArmorMaxForLevel(effectiveLevel)
	char:SetAttribute("MaxBodyArmor", maxArmor)
	char:SetAttribute("BodyArmor", maxArmor)
	if maxArmor > 0 then
		attachKevlarVest(char, effectiveLevel)
	end
end

local function getRemaining(map: { [Player]: number }, player: Player, cooldownSec: number): number
	local last = map[player]
	if not last then return 0 end
	return math.max(0, math.ceil(cooldownSec - (os.clock() - last)))
end

local function buildSnapshot(player: Player): Types.MissionSnapshot
	local prof = getProfile(player)
	local order = GameConfig.Missions.Order
	local catalog = GameConfig.Missions.Catalog
	local total = #order

	local completed: { [string]: boolean } = if prof and prof.CompletedMissions then table.clone(prof.CompletedMissions) else {}
	local ownedVehicles: { [string]: boolean } = if prof and prof.OwnedVehicles then table.clone(prof.OwnedVehicles) else { CitySedan = true }
	local perks: { [string]: boolean } = if prof and prof.UnlockedPerks then table.clone(prof.UnlockedPerks) else {}
	local armorLevel = if prof and typeof(prof.ArmorLevel) == "number" then prof.ArmorLevel else 0

	local activeId: string? = if prof and typeof(prof.ActiveMissionId) == "string" and prof.ActiveMissionId ~= "" then prof.ActiveMissionId else nil
	local def = if activeId then catalog[activeId] else nil

	local missionIndex = total
	if activeId then
		for i, id in order do
			if id == activeId then
				missionIndex = i
				break
			end
		end
	end

	local allCompleted = def == nil
	return {
		ActiveMissionId = activeId,
		MissionIndex = missionIndex,
		TotalMissions = total,
		Title = if def then def.Title else "City Kingpin",
		Objective = if def then def.Objective else "All 6 GTA City Missions Complete!",
		RewardText = if def then def.RewardText else "All Vehicles, Safehouse, Armor & Burner Phone Unlocked",
		Progress = if def and prof and typeof(prof.MissionProgress) == "number" then math.min(prof.MissionProgress, def.Goal) else 1,
		Goal = if def then def.Goal else 1,
		AllCompleted = allCompleted,
		CompletedMissions = completed,
		OwnedVehicles = ownedVehicles,
		UnlockedPerks = perks,
		ArmorLevel = armorLevel,
		ClearStarsCooldown = getRemaining(lastClearStarsAt, player, GameConfig.Perks.ClearStarsCooldownSec),
		GarageCooldown = getRemaining(lastGarageSpawnAt, player, GameConfig.Perks.GarageCooldownSec),
		SafehouseCooldown = getRemaining(lastSafehouseAt, player, GameConfig.Perks.SafehouseCooldownSec),
	}
end

function MissionAndUnlocksService.SyncPlayer(player: Player)
	if not player.Parent then return end
	Remotes.get(Remotes.Names.MissionStateSync):FireClient(player, buildSnapshot(player))
end

local function completeActiveMission(player: Player, prof: Types.PlayerProfileV1, def: any)
	local completed = prof.CompletedMissions or {}
	prof.CompletedMissions = completed
	completed[def.Id] = true

	local ownedVeh = prof.OwnedVehicles or { CitySedan = true }
	prof.OwnedVehicles = ownedVeh
	for _, vid in def.UnlockVehicles do
		ownedVeh[vid] = true
	end

	local perks = prof.UnlockedPerks or {}
	prof.UnlockedPerks = perks
	for _, perkId in def.UnlockPerks do
		perks[perkId] = true
	end

	if typeof(def.ArmorLevel) == "number" and def.ArmorLevel > (prof.ArmorLevel or 0) then
		prof.ArmorLevel = def.ArmorLevel
		if player.Character then
			MissionAndUnlocksService.ApplyArmorToCharacter(player, player.Character, def.ArmorLevel)
		end
	end

	-- Advance to next uncompleted mission in order
	local nextId = ""
	for _, mid in GameConfig.Missions.Order do
		if not completed[mid] then
			nextId = mid
			break
		end
	end
	prof.ActiveMissionId = nextId
	prof.MissionProgress = 0

	local deps = depsRef
	if deps then
		if deps.ProgressionAndCrates and type(deps.ProgressionAndCrates.AwardCash) == "function" then
			local hrp = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
			local pos = if hrp and hrp:IsA("BasePart") then hrp.Position + Vector3.new(0, 3, 0) else Vector3.new(0, 5, 0)
			deps.ProgressionAndCrates.AwardCash(player, def.RewardCash, pos, "MISSION COMPLETE!")
		elseif deps.ProfileService and type(deps.ProfileService.AddCash) == "function" then
			deps.ProfileService.AddCash(player, def.RewardCash)
		end
		if deps.StuntClipboard and type(deps.StuntClipboard.SyncPlayer) == "function" then
			deps.StuntClipboard.SyncPlayer(player)
		end
	end

	toast(player, string.format("MISSION COMPLETE: %s! (%s)", def.Title, def.RewardText), "Reward")
	MissionAndUnlocksService.SyncPlayer(player)
end

function MissionAndUnlocksService.NotifyEvent(player: Player?, eventType: string, amount: number?)
	if not player or not player.Parent then return end
	local prof = getProfile(player)
	if not prof then return end
	local activeId = prof.ActiveMissionId
	if typeof(activeId) ~= "string" or activeId == "" then return end
	local def = GameConfig.Missions.Catalog[activeId]
	if not def or def.EventType ~= eventType then return end

	local nextProg = (prof.MissionProgress or 0) + (amount or 1)
	if nextProg >= def.Goal then
		completeActiveMission(player, prof, def)
	else
		prof.MissionProgress = nextProg
		MissionAndUnlocksService.SyncPlayer(player)
	end
end

function MissionAndUnlocksService.OnWantedChanged(player: Player, newStars: number)
	if not player.Parent then return end
	if newStars >= 2 then
		peakWanted[player] = math.max(peakWanted[player] or 0, newStars)
		return
	end
	if newStars == 0 and (peakWanted[player] or 0) >= 2 then
		peakWanted[player] = 0
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum and hum.Health > 0 then
			MissionAndUnlocksService.NotifyEvent(player, "EscapeWanted2", 1)
		end
	end
end

local function handleSpawnVehicle(player: Player, vehicleId: string)
	local prof = getProfile(player)
	local deps = depsRef
	if not prof or not deps or not deps.VehicleFactory then return end
	local perks = prof.UnlockedPerks or {}
	if not perks.GarageSpawner then
		toast(player, "Complete Mission 1 (Boost a Ride) to unlock Personal Garage!", "Alert")
		return
	end
	local catalogEntry = GameConfig.GarageVehicles.Catalog[vehicleId]
	local owned = prof.OwnedVehicles or {}
	if not catalogEntry or owned[vehicleId] ~= true then
		toast(player, "Complete missions to unlock this vehicle!", "Alert")
		return
	end
	local rem = getRemaining(lastGarageSpawnAt, player, GameConfig.Perks.GarageCooldownSec)
	if rem > 0 then
		toast(player, string.format("Garage delivery ready in %ds.", rem), "Info")
		return
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not hrp or not hrp:IsA("BasePart") then return end

	-- Clean up previous personal vehicle if empty
	local prev = personalVehicles[player]
	if prev and prev.Parent then
		local seat = prev:FindFirstChildOfClass("VehicleSeat")
		if not seat or seat.Occupant == nil then
			if type(deps.VehicleFactory.DestroyVehicle) == "function" then
				deps.VehicleFactory.DestroyVehicle(prev)
			else
				prev:Destroy()
			end
		end
	end

	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if look.Magnitude < 0.05 then look = Vector3.new(0, 0, -1) else look = look.Unit end
	local targetXZ = hrp.Position + look * 16
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(Vector3.new(targetXZ.X, hrp.Position.Y + 12, targetXZ.Z), Vector3.new(0, -40, 0), params)
	local groundY = if hit then hit.Position.Y else math.max(0.2, hrp.Position.Y - 3)
	local yaw = math.atan2(-look.X, -look.Z)
	local spawnCF = CFrame.new(targetXZ.X, groundY + 3.2, targetXZ.Z) * CFrame.Angles(0, yaw, 0)

	local model = deps.VehicleFactory.SpawnVehicle(vehicleId, spawnCF)
	if model then
		model:SetAttribute("PersonalOwnerUserId", player.UserId)
		local okHq, hqSvc = pcall(require, script.Parent.Parent.HQ.PlayerHqService)
		if okHq and type(hqSvc.ApplyVehicleStyle) == "function" then
			hqSvc.ApplyVehicleStyle(player, model)
		end
		personalVehicles[player] = model
		lastGarageSpawnAt[player] = os.clock()
		toast(player, string.format("GARAGE DELIVERY: %s dropped ahead!", catalogEntry.Name), "Reward")
		MissionAndUnlocksService.SyncPlayer(player)
	end
end

local function handleClearStars(player: Player)
	local prof = getProfile(player)
	local deps = depsRef
	if not prof or not deps or not deps.WantedEscalationService then return end
	local perks = prof.UnlockedPerks or {}
	if not perks.ClearStars then
		toast(player, "Complete Mission 5 (Ghost the Heat) to unlock Burner Phone!", "Alert")
		return
	end
	local stars = deps.WantedEscalationService.GetStars(player)
	if stars <= 0 then
		toast(player, "No Wanted Stars to clear right now!", "Info")
		return
	end
	local rem = getRemaining(lastClearStarsAt, player, GameConfig.Perks.ClearStarsCooldownSec)
	if rem > 0 then
		toast(player, string.format("Burner Phone recharging (%ds left).", rem), "Info")
		return
	end
	lastClearStarsAt[player] = os.clock()
	deps.WantedEscalationService.ClearWanted(player)
	toast(player, "BURNER PHONE: Wanted Stars wiped! Cops called off!", "Reward")
	MissionAndUnlocksService.SyncPlayer(player)
end

local function handleTeleportSafehouse(player: Player)
	local prof = getProfile(player)
	if not prof then return end
	local perks = prof.UnlockedPerks or {}
	if not perks.SafehouseKey then
		toast(player, "Complete Mission 4 (Street Heat) to unlock Skyline Safehouse!", "Alert")
		return
	end
	local rem = getRemaining(lastSafehouseAt, player, GameConfig.Perks.SafehouseCooldownSec)
	if rem > 0 then
		toast(player, string.format("Safehouse fast-travel ready in %ds.", rem), "Info")
		return
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then return end

	if hum.SeatPart then hum.Sit = false end
	lastSafehouseAt[player] = os.clock()
	local dest = WorldAnchors.Landmarks.Safehouse + Vector3.new(0, 3.0, 0)
	char:PivotTo(CFrame.new(dest))
	hum.Health = hum.MaxHealth
	MissionAndUnlocksService.ApplyArmorToCharacter(player, char)
	toast(player, "SKYLINE SAFEHOUSE: Full Health & Kevlar Armor restored!", "Reward")
	MissionAndUnlocksService.SyncPlayer(player)
end

local function bindCharacter(player: Player, char: Model)
	local list = charConns[player]
	if list then
		for _, c in list do c:Disconnect() end
	end
	local conns: { RBXScriptConnection } = {}
	charConns[player] = conns

	-- Apply unlocked Body Armor tier once character parts finish loading
	task.defer(function()
		if char.Parent and player.Parent then
			MissionAndUnlocksService.ApplyArmorToCharacter(player, char)
		end
	end)

	local hum = char:WaitForChild("Humanoid", 8)
	if hum and hum:IsA("Humanoid") then
		table.insert(conns, hum.Seated:Connect(function(active: boolean, seatPart: BasePart?)
			if active and seatPart and seatPart:IsA("VehicleSeat") then
				require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 7, "FirstVehicleDriven")
				MissionAndUnlocksService.NotifyEvent(player, "DriveVehicle", 1)
			end
		end))
		table.insert(conns, hum.Died:Connect(function()
			peakWanted[player] = 0
		end))
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(char: Model)
		bindCharacter(player, char)
	end)
	if player.Character then
		bindCharacter(player, player.Character)
	end
	task.defer(function()
		if player.Parent then
			MissionAndUnlocksService.SyncPlayer(player)
		end
	end)
end

function MissionAndUnlocksService.Init(deps: MissionDeps)
	if initialized then return end
	initialized = true
	depsRef = deps

	Remotes.get(Remotes.Names.RequestMissionAction).OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if typeof(action) ~= "string" then return end
		if action == "Sync" then
			MissionAndUnlocksService.SyncPlayer(player)
		elseif action == "SpawnVehicle" and typeof(arg) == "string" then
			handleSpawnVehicle(player, arg)
		elseif action == "ClearStars" then
			handleClearStars(player)
		elseif action == "TeleportSafehouse" then
			handleTeleportSafehouse(player)
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		onPlayerAdded(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		peakWanted[player] = nil
		lastClearStarsAt[player] = nil
		lastGarageSpawnAt[player] = nil
		lastSafehouseAt[player] = nil
		personalVehicles[player] = nil
		local list = charConns[player]
		if list then
			for _, c in list do c:Disconnect() end
			charConns[player] = nil
		end
	end)
end

return MissionAndUnlocksService
