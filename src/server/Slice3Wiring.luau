--!strict
-- Coordinator Slice 3 Wiring (Snap-Together Contraptions, Trap Physics & 5-Slot Presets).

local Players = game:GetService("Players")

local Slice3Wiring = {}

export type Slice3Handles = {
	RagdollRig: any,
	LimbDamage: any,
	NpcBrain: any,
	WorldResetService: any,
	ProfileService: any,
	ForwardStunt: (Player?, string, { [string]: any }?) -> (),
}

function Slice3Wiring.Init(serverRoot: Instance, deps: Slice3Handles)
	local ContraptionsFolder = serverRoot:WaitForChild("Contraptions", 10)
	local PresetsFolder = serverRoot:WaitForChild("Presets", 10)
	assert(ContraptionsFolder and PresetsFolder, "[Slice3Wiring] Missing Contraptions or Presets folders")

	local ContraptionService = require(ContraptionsFolder:WaitForChild("ContraptionService", 10))
	local PresetService = require(PresetsFolder:WaitForChild("PresetService", 10))

	ContraptionService.Init({
		RagdollRig = deps.RagdollRig,
		LimbDamage = deps.LimbDamage,
		NpcBrain = deps.NpcBrain,
		OnStuntEvent = deps.ForwardStunt,
		OnTrapsChanged = function(player: Player)
			PresetService.SyncPlayer(player)
		end,
	})

	PresetService.Init({
		ProfileService = deps.ProfileService,
		ContraptionService = ContraptionService,
		OnStuntEvent = deps.ForwardStunt,
	})

	local function onPlayerJoin(player: Player)
		-- Ensure profile is initialized before seeding/loading presets
		deps.ProfileService.LoadProfile(player)
		PresetService.OnPlayerAdded(player)
	end

	Players.PlayerAdded:Connect(onPlayerJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerJoin, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		ContraptionService.OnPlayerRemoving(player)
		PresetService.OnPlayerRemoving(player)
	end)

	-- Hook WorldResetService so Reset Lab/Street/All clears traps in that zone and resyncs trap counts
	local origReset = deps.WorldResetService.ResetScope
	deps.WorldResetService.ResetScope = function(scope: string, player: Player?)
		if scope == "All" then
			ContraptionService.ClearAll()
		elseif scope == "Lab" or scope == "Street" then
			ContraptionService.ClearZone(scope)
		end
		origReset(scope, player)
		for _, p in Players:GetPlayers() do
			PresetService.SyncPlayer(p)
		end
	end

	return {
		ContraptionService = ContraptionService,
		PresetService = PresetService,
	}
end

return Slice3Wiring
