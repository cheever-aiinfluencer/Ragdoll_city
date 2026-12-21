--!strict
-- Client aim is a requested point only. The authoritative ray still starts at
-- the server character and uses the weapon's range and cover filters.
local VehicleShotAim = {}
function VehicleShotAim.Direction(serverOrigin: Vector3, point: unknown): Vector3?
	if typeof(point) ~= "Vector3" or not (point.Magnitude < math.huge) then return nil end
	local delta = point - serverOrigin
	if not (delta.Magnitude > 0.001 and delta.Magnitude < math.huge) then return nil end
	return delta.Unit
end
return VehicleShotAim
