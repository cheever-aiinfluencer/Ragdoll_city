--!strict
local Debris = game:GetService("Debris")

-- Only live effects count toward the FIFO cap. Debris can expire items out of order.
return function(list: { Instance }, cap: number, inst: Instance, lifetime: number)
	while #list >= cap do
		local oldest = table.remove(list, 1)
		if oldest and oldest.Parent then oldest:Destroy() end
	end
	table.insert(list, inst)
	inst.Destroying:Once(function()
		local index = table.find(list, inst)
		if index then table.remove(list, index) end
	end)
	Debris:AddItem(inst, lifetime)
end
