--!strict
-- Main West launches east toward the lab. Keep the normal call if another vehicle
-- is already using this stretch of curb, including a previous visitor's car.
return function(player: Player, vehicles: { Model }, normal: CFrame): CFrame
	if player:GetAttribute("CityIntroStep") ~= 4 or player:GetAttribute("CityNewVisitor") ~= true then
		return normal
	end
	local start = normal + Vector3.new(-112 - normal.X, 0, 0)
	for _, vehicle in vehicles do
		local root = vehicle.PrimaryPart
		if root then
			local offset = start:PointToObjectSpace(root.Position)
			if math.abs(offset.X) < 8 and offset.Z < 17 and offset.Z > -60 then
				return normal
			end
		end
	end
	return start
end
