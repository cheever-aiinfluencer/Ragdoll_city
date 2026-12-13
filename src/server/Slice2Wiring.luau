--!strict
-- Coordinator Slice 2 Wiring (Vehicles, Wanted Stars, Gadgets, Combo Weapons, DataStore, Crates).

local Players = game:GetService("Players")

local Slice2Wiring = {}

export type Slice1Handles = {
	RagdollRig: any,
	LimbDamage: any,
	DummySpawner: any,
	NpcBrain: any,
	ProvocationService: any,
	StuntClipboard: any,
	WorldResetService: any,
	ForwardStunt: (Player?, string, { [string]: any }?) -> (),
}

local CRIME_HEAT: { [string]: number } = {
	MeleePunch = 8,
	MeleeShove = 6,
	MeleeHit = 12,
	PropSmash = 5,
	Fracture = 6,
	BoneCrack = 6,
	DummyKO = 18,
	Explosion = 24,
	BigThrow = 8,
	GrabThrow = 8,
	BrawlStart = 10,
	StartBrawl = 10,
	CopAlert = 20,
	OilFireCombo = 16,
	IceShatter = 12,
	RocketLaunch = 18,
	GravityFling = 10,
	RoadRage = 12,
}
local lastCrimeHeatAt: { [Player]: number } = {}
local lastKoHeatAt: { [Player]: number } = {}
local CRIME_HEAT_THROTTLE_SEC = 1.15
local KO_HEAT_THROTTLE_SEC = 1.6
local extraWantedHook: ((Player, number) -> ())? = nil

function Slice2Wiring.Init(serverRoot: Instance, s1: Slice1Handles)
	local VehiclesFolder = serverRoot:WaitForChild("Vehicles", 10)
	local ToysFolder = serverRoot:WaitForChild("Toys", 10)
	local DataFolder = serverRoot:WaitForChild("Data", 10)
	assert(VehiclesFolder and ToysFolder and DataFolder, "[Slice2Wiring] Missing Slice 2 server folders")

	local VehicleFactory = require(VehiclesFolder:WaitForChild("VehicleFactory", 10))
	local TrafficAndRoadRage = require(VehiclesFolder:WaitForChild("TrafficAndRoadRage", 10))
	local WantedEscalationService = require(VehiclesFolder:WaitForChild("WantedEscalationService", 10))

	local GadgetService = require(ToysFolder:WaitForChild("GadgetService", 10))
	local ComboWeaponService = require(ToysFolder:WaitForChild("ComboWeaponService", 10))
	local LanyardService = require(ToysFolder:WaitForChild("LanyardService", 10))

	local ProfileService = require(DataFolder:WaitForChild("ProfileService", 10))
	local ProgressionAndCrates = require(DataFolder:WaitForChild("ProgressionAndCrates", 10))
	local WorldFolder = serverRoot:WaitForChild("World", 10)
	local LandmarkActionsService = require((WorldFolder :: Instance):WaitForChild("LandmarkActionsService", 10))

	-- 1. ProfileService & Progression + Supply Crates
	ProfileService.Init()
	Players.PlayerRemoving:Connect(function(p: Player)
		lastCrimeHeatAt[p] = nil
		lastKoHeatAt[p] = nil
	end)
	ProgressionAndCrates.Init({
		ProfileService = ProfileService,
		StuntClipboard = s1.StuntClipboard,
		OnProfileChanged = function(player: Player)
			s1.StuntClipboard.SyncPlayer(player)
		end,
	})

	-- 2. Wanted Escalation (1–5 Stars + 2Hz Minimap Blips) + Landmark Actions (Pay-n-Spray, Safehouse, Armor)
	WantedEscalationService.Init({
		DummySpawner = s1.DummySpawner,
		NpcBrain = s1.NpcBrain,
		VehicleFactory = VehicleFactory,
		OnWantedChanged = function(player: Player, stars: number)
			s1.StuntClipboard.SyncPlayer(player)
			if extraWantedHook then
				extraWantedHook(player, stars)
			end
		end,
	})
	LandmarkActionsService.Init({
		ProfileService = ProfileService,
		WantedEscalationService = WantedEscalationService,
		StuntClipboard = s1.StuntClipboard,
	})

	-- 3. Merge Slice 2 toy & wanted state into every HudStateSync
	s1.StuntClipboard.SetSnapshotExtender(function(player: Player, snap: any)
		local toyState = ProgressionAndCrates.GetPlayerToyState(player)
		snap.UnlockedToys = toyState.UnlockedToys
		snap.EquippedToy = toyState.EquippedToy
		snap.TrialToy = toyState.TrialToy
		snap.TrialRemainingSec = toyState.TrialRemainingSec
		snap.NextUnlock = toyState.NextUnlock
		snap.ActiveVehicleCount = TrafficAndRoadRage.GetVehicleCount()
		snap.WantedStars = WantedEscalationService.GetStars(player)
	end)

	-- 4. Hook crime heat into StuntClipboard.RecordEvent & expose stunt/heat helper
	if type(s1.StuntClipboard.SetExternalWantedEnabled) == "function" then
		s1.StuntClipboard.SetExternalWantedEnabled(true)
	end
	local origRecord = s1.StuntClipboard.RecordEvent
	s1.StuntClipboard.RecordEvent = function(player: Player?, eventName: string, data: { [string]: any }?)
		origRecord(player, eventName, data)
		if not player then return end
		if eventName == "WorldReset" then
			WantedEscalationService.ClearWanted(player)
		else
			local curStars = WantedEscalationService.GetStars(player)
			local heat = CRIME_HEAT[eventName]
			local firstCopHit = false
			if eventName == "GunShot" and data then
				local hits = if typeof(data.Hits) == "number" then data.Hits else 0
				if data.HitCop == true then
					if curStars == 0 then
						heat = 48
						firstCopHit = true
					else
						heat = 14
					end
				elseif hits > 0 then
					heat = 14
				end
			elseif eventName == "CopAlert" and curStars == 0 then
				heat = 42
				firstCopHit = true
			end
			if heat and heat > 0 then
				local now = os.clock()
				if eventName == "DummyKO" then
					if now - (lastKoHeatAt[player] or 0) >= KO_HEAT_THROTTLE_SEC then
						lastKoHeatAt[player] = now
						lastCrimeHeatAt[player] = now
						WantedEscalationService.AddHeat(player, heat, eventName)
					end
				elseif firstCopHit or (now - (lastCrimeHeatAt[player] or 0) >= CRIME_HEAT_THROTTLE_SEC) then
					lastCrimeHeatAt[player] = now
					WantedEscalationService.AddHeat(player, heat, eventName)
				end
			end
		end
	end

	-- 5. Traffic & Road Rage AI
	TrafficAndRoadRage.Init({
		DummySpawner = s1.DummySpawner,
		NpcBrain = s1.NpcBrain,
		ProvocationService = s1.ProvocationService,
		RagdollRig = s1.RagdollRig,
		LimbDamage = s1.LimbDamage,
		VehicleFactory = VehicleFactory,
		WantedService = WantedEscalationService,
		OnStuntEvent = function(player: Player?, eventName: string, data: { [string]: any }?)
			s1.ForwardStunt(player, eventName, data)
		end,
	})

	-- 6. Attachable Gadgets & Systemic Combo Weapons
	GadgetService.Init({
		RagdollRig = s1.RagdollRig,
		LimbDamage = s1.LimbDamage,
		NpcBrain = s1.NpcBrain,
		CanUseToy = ProgressionAndCrates.CanUseToy,
		OnStuntEvent = function(player: Player?, eventName: string, data: { [string]: any }?)
			s1.ForwardStunt(player, eventName, data)
		end,
	})

	ComboWeaponService.Init({
		GadgetService = GadgetService,
		RagdollRig = s1.RagdollRig,
		LimbDamage = s1.LimbDamage,
		NpcBrain = s1.NpcBrain,
		CanUseToy = ProgressionAndCrates.CanUseToy,
		AwardCash = ProgressionAndCrates.AwardCash,
		OnStuntEvent = function(player: Player?, eventName: string, data: { [string]: any }?)
			s1.ForwardStunt(player, eventName, data)
		end,
	})

	LanyardService.Init({
		RagdollRig = s1.RagdollRig,
		LimbDamage = s1.LimbDamage,
		NpcBrain = s1.NpcBrain,
		ProvocationService = s1.ProvocationService,
		AwardCash = ProgressionAndCrates.AwardCash,
		OnStuntEvent = function(player: Player?, eventName: string, data: { [string]: any }?)
			s1.ForwardStunt(player, eventName, data)
		end,
	})

	-- 7. Player lifecycle (load profile BEFORE progression sync; flush progression BEFORE profile save)
	local function onPlayerJoin(player: Player)
		ProfileService.LoadProfile(player)
		ProgressionAndCrates.OnPlayerAdded(player)
		s1.StuntClipboard.SyncPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayerJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerJoin, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		ProgressionAndCrates.OnPlayerRemoving(player)
		WantedEscalationService.OnPlayerRemoving(player)
		ProfileService.OnPlayerRemoving(player)
	end)

	-- 8. Extend WorldResetService so Street/All clears gadgets, oil/ice, wanted, and restarts traffic
	local origReset = s1.WorldResetService.ResetScope
	s1.WorldResetService.ResetScope = function(scope: string, player: Player?)
		ComboWeaponService.ClearAll()
		if scope == "Street" or scope == "All" then
			TrafficAndRoadRage.StopAndClear()
		end
		origReset(scope, player)
		if scope == "Street" or scope == "All" then
			TrafficAndRoadRage.StartTraffic()
		end
	end

	-- 9. Start ambient street traffic
	TrafficAndRoadRage.StartTraffic()

	return {
		ProfileService = ProfileService,
		ProgressionAndCrates = ProgressionAndCrates,
		VehicleFactory = VehicleFactory,
		TrafficAndRoadRage = TrafficAndRoadRage,
		WantedEscalationService = WantedEscalationService,
		GadgetService = GadgetService,
		ComboWeaponService = ComboWeaponService,
		SetOnWantedHook = function(cb: ((Player, number) -> ())?)
			extraWantedHook = cb
		end,
	}
end

return Slice2Wiring
