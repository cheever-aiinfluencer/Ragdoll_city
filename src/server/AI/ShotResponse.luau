--!strict
-- Group repeated impacts from one shooter without suppressing a new victim.
local ShotResponse = {}
type Impact = {Time: number, Position: Vector3, Victim: Model?}
local recent: {[Instance]: Impact} = setmetatable({}, {__mode = "k"}) :: any

function ShotResponse.isRepeat(actor: Instance, position: Vector3, victim: Model?): boolean
	local now = os.clock()
	local previous = recent[actor]
	if previous and previous.Victim == victim and now - previous.Time < 0.55
		and (previous.Position - position).Magnitude <= 8 then
		return true
	end
	recent[actor] = {Time = now, Position = position, Victim = victim}
	return false
end

local driveBy = {"Get back from the road!", "They're shooting from the car!", "Watch out for that car!"}
local nearMiss = {"That went right past me!", "Everybody down!", "Get behind something!"}
local hit = {"Somebody call a medic!", "They're hit! Stay back!", "Get help, quick!"}

function ShotResponse.warning(actor: Instance?, victim: Model?): string
	local hum = actor and actor:FindFirstChildOfClass("Humanoid")
	local lines = if hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then driveBy
		elseif victim then hit else nearMiss
	return lines[math.random(#lines)]
end

return ShotResponse
