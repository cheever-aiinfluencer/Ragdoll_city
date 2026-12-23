--!strict
-- Interchangeable building-block schema & validators for data-driven Fight Moves.
-- Any new move composes Movement + Delivery + Vfx + Animation blocks with zero duplicated server/client logic.

export type MovementKind = "None" | "UppercutHop" | "SlamHop" | "DashForward"
export type DeliveryKind = "ConeBurst" | "VortexOrbit" | "DelayedShockwave" | "MultiHitFlurry"
export type VfxPreset = "Pillar" | "Vortex" | "Shockwave" | "SlashFlurry" | "RingBurst"
export type RagdollSpinKind = "None" | "Backflip" | "Cartwheel" | "Corkscrew" | "WildTumble"

export type RagdollControlBlock = {
	Spin: RagdollSpinKind,
	SpinSpeed: number,
	DominoBowling: boolean,
	KoLaunchMult: number,
}

export type MovementBlock = {
	Kind: MovementKind,
	Forward: number,
	Up: number,
}

export type DeliveryBlock = {
	Kind: DeliveryKind,
	ForwardOffset: number?,
	MinDot: number?,
	UpBias: number?,
	RagdollSec: number,
	DelaySec: number?,
	Pulses: number?,
	Hits: number?,
	IntervalSec: number?,
	OrbitSpeed: number?,
	PullMax: number?,
	Lift: number?,
	StrikeRange: number?,
}

export type VfxBlock = {
	Preset: VfxPreset,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	GroundRipple: boolean,
	ImpactFlash: boolean,
}

export type AnimationBlock = {
	AnimationId: string,
	Speed: number,
}

local FighterMoveBlocks = {}

FighterMoveBlocks.VALID_MOVEMENTS = table.freeze({
	None = true,
	UppercutHop = true,
	SlamHop = true,
	DashForward = true,
})

FighterMoveBlocks.VALID_DELIVERIES = table.freeze({
	ConeBurst = true,
	VortexOrbit = true,
	DelayedShockwave = true,
	MultiHitFlurry = true,
})

FighterMoveBlocks.VALID_VFX_PRESETS = table.freeze({
	Pillar = true,
	Vortex = true,
	Shockwave = true,
	SlashFlurry = true,
	RingBurst = true,
})

FighterMoveBlocks.VALID_RAGDOLL_SPINS = table.freeze({
	None = true,
	Backflip = true,
	Cartwheel = true,
	Corkscrew = true,
	WildTumble = true,
})

local function isPos(v: unknown): boolean
	return type(v) == "number" and v == v and math.abs(v) ~= math.huge and v > 0
end

local function isNonNeg(v: unknown): boolean
	return type(v) == "number" and v == v and math.abs(v) ~= math.huge and v >= 0
end

-- Validates any Fight Move recipe (built-in or Studio-plugin-authored) before execution or registration.
function FighterMoveBlocks.ValidateSpec(spec: any): (boolean, string)
	if type(spec) ~= "table" then return false, "Spec must be a table" end
	if type(spec.Id) ~= "string" or spec.Id == "" then return false, "Missing Id" end
	if type(spec.Name) ~= "string" or spec.Name == "" then return false, "Missing Name" end
	if not isPos(spec.CooldownSec) or not isPos(spec.Range) or not isPos(spec.Damage) or not isPos(spec.Impulse) then
		return false, "CooldownSec, Range, Damage, and Impulse must be positive numbers"
	end
	if not isNonNeg(spec.UnlockXp) or not isNonNeg(spec.BuyCost) or not isNonNeg(spec.XpReward) then
		return false, "UnlockXp, BuyCost, and XpReward must be non-negative numbers"
	end

	local mv = spec.Movement
	if type(mv) ~= "table" or not (FighterMoveBlocks.VALID_MOVEMENTS :: any)[mv.Kind] then
		return false, "Invalid Movement block"
	end
	if not isNonNeg(mv.Forward) or not isNonNeg(mv.Up) then
		return false, "Movement Forward/Up must be non-negative"
	end

	local dl = spec.Delivery
	if type(dl) ~= "table" or not (FighterMoveBlocks.VALID_DELIVERIES :: any)[dl.Kind] then
		return false, "Invalid Delivery block"
	end
	if not isPos(dl.RagdollSec) then return false, "Delivery.RagdollSec must be positive" end

	local vfx = spec.Vfx
	if type(vfx) ~= "table" or not (FighterMoveBlocks.VALID_VFX_PRESETS :: any)[vfx.Preset] then
		return false, "Invalid Vfx block"
	end

	local anim = spec.Animation
	if anim ~= nil and (type(anim) ~= "table" or type(anim.AnimationId) ~= "string" or not isPos(anim.Speed)) then
		return false, "Invalid Animation block"
	end
	local rag = spec.RagdollControl
	if rag ~= nil then
		if type(rag) ~= "table" or not (FighterMoveBlocks.VALID_RAGDOLL_SPINS :: any)[rag.Spin] then
			return false, "Invalid RagdollControl.Spin"
		end
		if not isNonNeg(rag.SpinSpeed) or not isPos(rag.KoLaunchMult) then
			return false, "Invalid RagdollControl numbers"
		end
	end
	return true, "OK"
end

return FighterMoveBlocks
