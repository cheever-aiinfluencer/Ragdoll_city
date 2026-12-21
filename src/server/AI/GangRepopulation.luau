--!strict
-- Restore defeated gang slots after a quiet delay, only into genuinely free population capacity.
local Repopulation={}
local generation=0
function Repopulation.Reset() generation+=1 end
function Repopulation.Watch(model: Model, spawner: any, replace: ()->Model?)
	local token=generation
	model.Destroying:Once(function()
		local function retry()
			if token~=generation then return end
			if spawner.HasCapacity("Street") then
				local replacement=replace()
				if replacement then Repopulation.Watch(replacement,spawner,replace); return end
			end
			task.delay(4,retry)
		end
		task.delay(20,retry)
	end)
end
return Repopulation
