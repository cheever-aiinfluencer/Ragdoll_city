--!strict
-- Coordinator Slice 5 Wiring (Expanded City Districts, City Chaos Breaches & Co-op Party Modes).

local Slice5Wiring = {}

export type Slice5Handles = {
	DummySpawner: any,
	RagdollRig: any,
	LimbDamage: any,
	NpcBrain: any,
	ProvocationService: any,
	ProfileService: any,
	StuntClipboard: any,
	WorldResetService: any,
	ForwardStunt: (Player?, string, { [string]: any }?) -> (),
}

function Slice5Wiring.Init(serverRoot: Instance, deps: Slice5Handles)
	local DistrictsFolder = serverRoot:WaitForChild("Districts", 10)
	local BreachesFolder = serverRoot:WaitForChild("Breaches", 10)
	local CoopFolder = serverRoot:WaitForChild("Coop", 10)
	assert(DistrictsFolder and BreachesFolder and CoopFolder, "[Slice5Wiring] Missing Slice 5 folders")

	local DistrictManagerService = require(DistrictsFolder:WaitForChild("DistrictManagerService", 10))
	local ChaosBreachService = require(BreachesFolder:WaitForChild("ChaosBreachService", 10))
	local PartyCoopService = require(CoopFolder:WaitForChild("PartyCoopService", 10))

	local function awardCash(player: Player, amount: number, reason: string?)
		if not player or not player.Parent or amount <= 0 then return end
		if deps.StuntClipboard and type(deps.StuntClipboard.AwardCash) == "function" then
			deps.StuntClipboard.AwardCash(player, amount, reason)
		end
		if deps.ProfileService and type(deps.ProfileService.AddCash) == "function" then
			deps.ProfileService.AddCash(player, amount)
		end
	end

	ChaosBreachService.Init({
		DummySpawner = deps.DummySpawner,
		RagdollRig = deps.RagdollRig,
		LimbDamage = deps.LimbDamage,
		NpcBrain = deps.NpcBrain,
		ProvocationService = deps.ProvocationService,
		StuntClipboard = deps.StuntClipboard,
		AwardCash = awardCash,
		OnStuntEvent = deps.ForwardStunt,
	})

	PartyCoopService.Init({
		DummySpawner = deps.DummySpawner,
		NpcBrain = deps.NpcBrain,
		ProvocationService = deps.ProvocationService,
		StuntClipboard = deps.StuntClipboard,
		ProfileService = deps.ProfileService,
		AwardCash = awardCash,
	})

	DistrictManagerService.Init({
		RagdollRig = deps.RagdollRig,
		OnChaosAdded = function(amount: number, reason: string, player: Player?)
			ChaosBreachService.AddChaos(amount, reason, player)
			PartyCoopService.RecordChaosScore(player, amount)
		end,
		OnStuntEvent = deps.ForwardStunt,
	})

	local origReset = deps.WorldResetService.ResetScope
	deps.WorldResetService.ResetScope = function(scope: string, player: Player?)
		if scope == "All" then
			ChaosBreachService.StopActiveBreach()
			DistrictManagerService.ResetAllDistricts(player)
		end
		origReset(scope, player)
	end

	local function onGlobalChaosEvent(player: Player?, eventName: string)
		local gain = if eventName == "Fracture" or eventName == "GrabThrow" then 9
			elseif eventName == "LabHazardHit" or eventName == "BrawlStart" then 12
			elseif eventName == "BayDoorOpen" then 10
			else 6
		ChaosBreachService.AddChaos(gain, eventName, player)
		PartyCoopService.RecordChaosScore(player, gain)
	end

	return {
		DistrictManagerService = DistrictManagerService,
		ChaosBreachService = ChaosBreachService,
		PartyCoopService = PartyCoopService,
		OnGlobalChaosEvent = onGlobalChaosEvent,
	}
end

return Slice5Wiring
