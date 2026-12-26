--!strict
-- Keep E free for the register. A second visitor in the threshold holds the door open.
local Players = game:GetService("Players")

return function(trigger: BasePart, setOpen: (boolean) -> (), closeDelay: number)
	local closeAt = 0
	while trigger.Parent do
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character.PrimaryPart
			if root then
				local offset = root.Position - trigger.Position
				if math.abs(offset.X) <= 5 and math.abs(offset.Z) <= 8 and math.abs(offset.Y) <= 5 then
					closeAt = now + closeDelay
					break
				end
			end
		end
		setOpen(now < closeAt)
		task.wait(0.15)
	end
end
