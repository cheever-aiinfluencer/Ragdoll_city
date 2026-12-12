--!strict
-- Coordinator Slice 4 Wiring (Syringe Alchemy Codex & Body Scan / Cybernetic Prosthetics).

local Players = game:GetService("Players")

local Slice4Wiring = {}

export type Slice4Handles = {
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

function Slice4Wiring.Init(serverRoot: Instance, deps: Slice4Handles)
	local AlchemyFolder = serverRoot:WaitForChild("Alchemy", 10)
	local ProstheticsFolder = serverRoot:WaitForChild("Prosthetics", 10)
	assert(AlchemyFolder and ProstheticsFolder, "[Slice4Wiring] Missing Alchemy or Prosthetics folders")

	local SerumMixerService = require(AlchemyFolder:WaitForChild("SerumMixerService", 10))
	local MutationEffectsRunner = require(AlchemyFolder:WaitForChild("MutationEffectsRunner", 10))
	local ProstheticsWorkbench = require(ProstheticsFolder:WaitForChild("ProstheticsWorkbench", 10))

	SerumMixerService.Init({
		DummySpawner = deps.DummySpawner,
		RagdollRig = deps.RagdollRig,
		LimbDamage = deps.LimbDamage,
		NpcBrain = deps.NpcBrain,
		ProvocationService = deps.ProvocationService,
		ProfileService = deps.ProfileService,
		StuntClipboard = deps.StuntClipboard,
		OnStuntEvent = deps.ForwardStunt,
	})

	ProstheticsWorkbench.Init({
		DummySpawner = deps.DummySpawner,
		RagdollRig = deps.RagdollRig,
		LimbDamage = deps.LimbDamage,
		NpcBrain = deps.NpcBrain,
		ProfileService = deps.ProfileService,
		StuntClipboard = deps.StuntClipboard,
		OnStuntEvent = deps.ForwardStunt,
	})

	local function onPlayerJoin(player: Player)
		deps.ProfileService.LoadProfile(player)
		SerumMixerService.OnPlayerAdded(player)
	end

	Players.PlayerAdded:Connect(onPlayerJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerJoin, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		SerumMixerService.OnPlayerRemoving(player)
	end)

	-- Clean mutation & prosthetic runners on full world reset
	local origReset = deps.WorldResetService.ResetScope
	deps.WorldResetService.ResetScope = function(scope: string, player: Player?)
		if scope == "All" then
			MutationEffectsRunner.ClearAll()
			ProstheticsWorkbench.ClearAll()
		end
		origReset(scope, player)
	end

	return {
		SerumMixerService = SerumMixerService,
		ProstheticsWorkbench = ProstheticsWorkbench,
	}
end

return Slice4Wiring
