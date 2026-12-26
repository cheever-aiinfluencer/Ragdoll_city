--!strict
-- Only changes directions. The server snapshot owns the current mission and all progress.
local Route = {}
local arrows = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }
local door = Vector3.new(-50, 4.25, -31)
local register = Vector3.new(-50, 4.43, -43.5)
local entry = Vector3.new(-24.5, 4, -32)
local ramp = Vector3.new(-28.75, 3.6, -55)

function Route.distance(delta: Vector3, look: Vector3): string
	local angle = math.atan2(delta.X, -delta.Z) - math.atan2(look.X, -look.Z)
	local arrow = arrows[math.round(angle * 4 / math.pi) % 8 + 1]
	return string.format("%s  %d studs", arrow, math.round(delta.Magnitude))
end

function Route.resolve(
	id: string, pos: Vector3, target: Vector3?, keyboard: boolean, pad: boolean,
	fresh: boolean, gravity: boolean, inLab: boolean, deckY: number
): (string?, Vector3?, string)
	if id == "StreetWelcome" then
		local key = if keyboard then "Press E" elseif pad then "Press Y" else "Tap TAUNT"
		return "Face an NPC • " .. key, nil, ""
	elseif id == "UnlockWeapon" then
		local shop = if keyboard then "Arsenal [B]" else "Arsenal"
		return shop .. (if fresh then " • Buy the crowbar" else " • Buy an item"), nil, ""
	elseif id == "RobRegister" then
		if pos.Z < -31 and pos.Z > -52 and math.abs(pos.X + 50) < 14 then
			return if keyboard then "Hold E at the register" else "Hold the register prompt", register, "Register"
		end
		if gravity and (door - pos).Magnitude > 14 then
			local fire = if keyboard then "Click" elseif pad then "RT" else "FIRE"
			return fire .. " to fling a car or NPC", door, "Burger Blitz"
		end
		return "Walk in • Find the register", door, "Burger Blitz"
	elseif id == "CallCar" then
		return if keyboard then "Arsenal [B] → + CALL CAR" else "Arsenal → + CALL CAR", nil, ""
	elseif id == "LaunchRamp" then
		return "Hit the ramp or enter the lab", nil, ""
	elseif id == "EnterBioLab" or (id == "TriggerHazard" and not inLab) then
		return "Find the cyan LAB ENTRY", entry, "Lab Entry"
	elseif id == "TriggerHazard" then
		if pos.Y < deckY then
			return "Go up the west ramp", ramp, "Ramp up"
		end
		return if keyboard then "E at a hazard lever" else "Pull a hazard lever", target, "Zero-G"
	elseif id == "MixSyringe" then
		if keyboard then return "Mixer [L] • Giant + Bouncy", nil, "" end
		return "Lab mixer • Giant + Bouncy", target, "Mixer"
	elseif id == "ReleaseBayDoor" then
		return if keyboard then "E at the red RELEASE button" else "Use the red RELEASE button", target, "Release"
	end
	return nil, target, "Objective"
end

return Route
