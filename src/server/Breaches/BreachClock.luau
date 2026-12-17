--!strict
-- Countdown is independent of the capped manual Chaos Meter.
local Shared = game.ReplicatedStorage.Shared
local config = require(Shared.GameConfig).Breaches
local Remotes = require(Shared.Remotes)
local Clock = {}
local interval, warning = 480, 10
local deadline, carry = 0, 0
local announced = false
local nextName = ""
local function publish(t: number)
	deadline = t
	workspace:SetAttribute("NextBreachAt", deadline)
end
function Clock.reset(index: number)
	local nextId = config.Order[index % #config.Order + 1]
	nextName = (config.Catalog :: { [string]: any })[nextId].Name
	workspace:SetAttribute("NextBreachName", nextName)
	carry, announced = 0, false
	publish(workspace:GetServerTimeNow() + interval)
end
function Clock.pause()
	publish(0)
end
function Clock.remaining(): number
	return math.max(0, math.ceil(deadline - workspace:GetServerTimeNow()))
end
function Clock.accelerate(amount: number)
	if deadline == 0 or announced then
		return
	end
	carry += amount
	local ticks = math.floor(carry / 10)
	if ticks == 0 then
		return
	end
	carry %= 10
	local earliest = workspace:GetServerTimeNow() + warning
	if deadline > earliest then
		publish(math.max(earliest, deadline - ticks * 3))
	end
end
function Clock.start(trigger: () -> ())
	Clock.reset(0)
	task.spawn(function()
		while task.wait(0.25) do
			if deadline == 0 then
				continue
			end
			local remaining = Clock.remaining()
			if not announced and remaining <= warning then
				announced = true
				Remotes.get(Remotes.Names.BreachFxEvent)
					:FireAllClients("BreachWarning", { Name = nextName, Duration = warning })
				Remotes.get(Remotes.Names.ToastEvent):FireAllClients(string.upper(nextName) .. " IN 10s!", "Warning")
			end
			if remaining == 0 then
				trigger()
			end
		end
	end)
end
return Clock
