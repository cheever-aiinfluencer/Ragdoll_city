--!strict
-- Server ragdoll adapter delegating to ReplicatedStorage.Shared.RagdollHandler.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollHandler = require(Shared:WaitForChild("RagdollHandler") :: ModuleScript)

export type RagdollDeps = RagdollHandler.RagdollDeps

local RagdollRig = {
	Init = RagdollHandler.Init,
	SetupCharacter = RagdollHandler.PreSetup,
	SetupRig = RagdollHandler.PreSetup,
	EnterRagdoll = RagdollHandler.EnterRagdoll,
	ExitRagdoll = RagdollHandler.ExitRagdoll,
	IsRagdolled = RagdollHandler.IsRagdolled,
	SetGrabbed = RagdollHandler.SetGrabbed,
	Cleanup = RagdollHandler.Cleanup,
	ApplyHitReaction = RagdollHandler.ApplyHitReaction,
	TriggerDeathRagdoll = RagdollHandler.TriggerDeathRagdoll,
	RecordHit = RagdollHandler.RecordHit,
	DisableIdleStates = RagdollHandler.DisableIdleStates,
}

return RagdollRig
