--!strict
-- Ready-to-spawn starter contraption presets for Lab Rube Goldberg chambers and Street Ambush traps.
-- All offsets are relative to WorldAnchors.Contraptions.LabOrigin or StreetOrigin and snapped to 2 studs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[StarterBlueprints] Missing ReplicatedStorage.Shared")
local Types = require(Shared:WaitForChild("Types", 10))

local StarterBlueprints = {}

local DEFAULTS: { Types.ContraptionPreset } = {
	{
		Slot = 1,
		Name = "Lab Chaos Gauntlet",
		Zone = "Lab",
		Parts = {
			-- Turbo Fan (+X) feeds Conveyor (+X) -> Spinning Hammer -> Spring Pad -> Trigger Plate + Boom Barrels
			{ PartId = "IndustrialFan", OffsetX = -18, OffsetY = 0, OffsetZ = 0, YawDeg = 270 },
			{ PartId = "ConveyorBelt", OffsetX = -10, OffsetY = 0, OffsetZ = 0, YawDeg = 270 },
			{ PartId = "SpinningHammer", OffsetX = 4, OffsetY = 0, OffsetZ = 0, YawDeg = 0 },
			{ PartId = "SpringLauncher", OffsetX = 14, OffsetY = 0, OffsetZ = 0, YawDeg = 0 },
			{ PartId = "PressurePlate", OffsetX = 14, OffsetY = 0, OffsetZ = 8, YawDeg = 0 },
			{ PartId = "ExplosiveBarrel", OffsetX = 18, OffsetY = 0, OffsetZ = 8, YawDeg = 0 },
			{ PartId = "ExplosiveBarrel", OffsetX = 18, OffsetY = 0, OffsetZ = 2, YawDeg = 0 },
		},
	},
	{
		Slot = 2,
		Name = "SWAT Street Ambush",
		Zone = "Street",
		Parts = {
			-- Two Stunt Ramps facing westbound SWAT & eastbound Police lanes into a center Wrecking Ball + Barrels
			{ PartId = "LaunchRamp", OffsetX = 14, OffsetY = 0, OffsetZ = -8, YawDeg = 90 },
			{ PartId = "LaunchRamp", OffsetX = -14, OffsetY = 0, OffsetZ = 8, YawDeg = 270 },
			{ PartId = "WreckingBall", OffsetX = 0, OffsetY = 0, OffsetZ = 0, YawDeg = 0 },
			{ PartId = "PressurePlate", OffsetX = 0, OffsetY = 0, OffsetZ = -8, YawDeg = 0 },
			{ PartId = "ExplosiveBarrel", OffsetX = -6, OffsetY = 0, OffsetZ = -8, YawDeg = 0 },
			{ PartId = "ExplosiveBarrel", OffsetX = 6, OffsetY = 0, OffsetZ = 8, YawDeg = 0 },
			{ PartId = "ExplosiveBarrel", OffsetX = 0, OffsetY = 0, OffsetZ = 8, YawDeg = 0 },
		},
	},
}

function StarterBlueprints.ClonePreset(preset: Types.ContraptionPreset): Types.ContraptionPreset
	local partsCopy: { Types.TrapPlacement } = table.create(#preset.Parts)
	for i, part in preset.Parts do
		partsCopy[i] = {
			PartId = part.PartId,
			OffsetX = part.OffsetX,
			OffsetY = part.OffsetY,
			OffsetZ = part.OffsetZ,
			YawDeg = part.YawDeg,
		}
	end
	return {
		Slot = preset.Slot,
		Name = preset.Name,
		Zone = preset.Zone,
		Parts = partsCopy,
	}
end

function StarterBlueprints.GetDefaults(): { Types.ContraptionPreset }
	local copies: { Types.ContraptionPreset } = table.create(#DEFAULTS)
	for i, preset in DEFAULTS do
		copies[i] = StarterBlueprints.ClonePreset(preset)
	end
	return copies
end

return StarterBlueprints
