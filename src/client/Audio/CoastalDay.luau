--!strict
-- Use server time so every driver sees the same sunset without replicating lighting each frame.
local lighting=game:GetService("Lighting")
return function()
	local lamps:{[Light]:number}={}
	local previous = -1
	local lastClock = -1
	local function watch(item:Instance)
		if item:IsA("Light") and item.Parent and (item.Parent.Name:find("Lamp") or item:FindFirstAncestor("Facades") or item:FindFirstAncestor("Promenade")) then
			lamps[item]=item.Brightness
			item:GetPropertyChangedSignal("Enabled"):Connect(function()
				if item.Enabled and item.Parent and previous >= 0 then
					item.Brightness = (lamps[item] or item.Brightness) * (1 + previous * .005)
				end
			end)
		end
	end
	for _,item in workspace:GetDescendants() do watch(item) end
	workspace.DescendantAdded:Connect(watch)
	task.spawn(function()
		local start=workspace:GetAttribute("CityDayStart") or workspace:GetServerTimeNow()
		while script.Parent do
			local phase=(workspace:GetServerTimeNow()-start)*math.pi/300
			local gold=(1-math.cos(phase))/2
			local nextClock=14.5+2.4*gold
			if math.abs(nextClock-lastClock)>=0.008 then
				lastClock=nextClock
				lighting.ClockTime=nextClock
				lighting.ColorShift_Top=Color3.fromRGB(255,211,163):Lerp(Color3.new(),1-gold*.18)
			end
			-- Do not dirty the light grid for imperceptible changes or culled lamps.
			local step = math.floor(gold*30+.5)
			if step ~= previous then
				previous = step
				for lamp,base in lamps do
					if lamp.Parent then
						if lamp.Enabled then lamp.Brightness=base*(1+step*.005) end
					else
						lamps[lamp]=nil
					end
				end
			end
			task.wait(1.5)
		end
	end)
end
