--!strict
-- Pure Luau radial math, category mapping, and sub-weapon cycling for the 6-slice Weapon Wheel.
-- No Roblox services required so Lune unit tests can exercise every branch directly.

export type SliceDef = {
	Index: number,
	Id: string,
	Label: string,
	AngleDeg: number,
	Rotation: number,
	Color: Color3,
}

export type ToySpecLike = {
	Name: string,
	Category: string,
	Kind: string?,
	Damage: number?,
	Range: number?,
	Cooldown: number?,
	Desc: string?,
}

local WeaponWheelLogic = {}

WeaponWheelLogic.SLICES = table.freeze({
	table.freeze({ Index = 1, Id = "Gadgets", Label = "GADGETS", AngleDeg = -90, Rotation = 0, Color = Color3.fromRGB(34, 232, 210) }),
	table.freeze({ Index = 2, Id = "Guns", Label = "GUNS", AngleDeg = -30, Rotation = 60, Color = Color3.fromRGB(72, 174, 255) }),
	table.freeze({ Index = 3, Id = "Throwables", Label = "THROWABLES", AngleDeg = 30, Rotation = 120, Color = Color3.fromRGB(240, 82, 102) }),
	table.freeze({ Index = 4, Id = "Experimental", Label = "EXPERIMENTAL", AngleDeg = 90, Rotation = 180, Color = Color3.fromRGB(168, 122, 255) }),
	table.freeze({ Index = 5, Id = "Melee", Label = "MELEE", AngleDeg = 150, Rotation = 240, Color = Color3.fromRGB(248, 142, 62) }),
	table.freeze({ Index = 6, Id = "Fists", Label = "FISTS", AngleDeg = -150, Rotation = 300, Color = Color3.fromRGB(246, 192, 66) }),
}) :: { SliceDef }

WeaponWheelLogic.FISTS_ID = "Fists"
WeaponWheelLogic.FISTS_SPEC = table.freeze({
	Name = "Fists & Brawl",
	Category = "Fists",
	Kind = "Unarmed",
	Damage = 18,
	Range = 12,
	Cooldown = 0.35,
	Desc = "Bare-knuckle punches, shoves & counters",
})

function WeaponWheelLogic.sliceUnitVector(index: number): (number, number)
	local def = WeaponWheelLogic.SLICES[math.clamp(index, 1, #WeaponWheelLogic.SLICES)]
	local rad = math.rad(def.AngleDeg)
	return math.cos(rad), math.sin(rad)
end

-- Maps a screen-space vector (dx right, dy down) to slice 1..6, or nil inside the center deadzone.
function WeaponWheelLogic.angleToSliceIndex(dx: number, dy: number, deadzone: number): number?
	if math.sqrt(dx * dx + dy * dy) < deadzone then
		return nil
	end
	local deg = math.deg(math.atan2(dy, dx))
	local shifted = (deg + 120) % 360
	local idx = math.floor(shifted / 60) + 1
	return math.clamp(idx, 1, #WeaponWheelLogic.SLICES)
end

function WeaponWheelLogic.getOwnedInCategory(
	category: string,
	order: { string },
	catalog: { [string]: ToySpecLike },
	unlocked: { [string]: boolean },
	trialToy: string?
): { string }
	if category == WeaponWheelLogic.FISTS_ID then
		return { WeaponWheelLogic.FISTS_ID }
	end
	local items: { string } = {}
	for _, toyId in order do
		local spec = catalog[toyId]
		if spec and spec.Category == category and (unlocked[toyId] == true or trialToy == toyId) then
			table.insert(items, toyId)
		end
	end
	return items
end

function WeaponWheelLogic.cycleSelection(items: { string }, currentId: string?, delta: number): string?
	local count = #items
	if count == 0 then
		return nil
	end
	if count == 1 then
		return items[1]
	end
	local pos = 1
	if currentId then
		local found = table.find(items, currentId)
		if found then
			pos = found
		end
	end
	local nextPos = ((pos - 1 + delta) % count) + 1
	return items[nextPos]
end

function WeaponWheelLogic.findSliceForToy(toyId: string?, catalog: { [string]: ToySpecLike }): number
	if not toyId or toyId == "" or toyId == WeaponWheelLogic.FISTS_ID then
		return 6
	end
	local spec = catalog[toyId]
	local cat = if spec then spec.Category else nil
	if cat then
		for _, def in WeaponWheelLogic.SLICES do
			if def.Id == cat then
				return def.Index
			end
		end
	end
	return 6
end

return WeaponWheelLogic
