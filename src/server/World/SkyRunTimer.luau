--!strict
-- Only the player's own ring crossings count. No client times or reward calls.
local Run = require(game.ReplicatedStorage.Shared.SkyRun)
local Timer = {}

function Timer.check(p: Player, now: number)
	local day = Run.day(now)
	local changed = p:GetAttribute("SkyDay") ~= day
	local start = p:GetAttribute("SkyStart")
	if start or changed then
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c.PrimaryPart
		if changed or not root or not h or h.Health <= 0 or h.Sit or not Run.inside(root.Position) or now - start >= Run.Timeout then
			p:SetAttribute("SkyStart", nil)
			p:SetAttribute("SkyGates", nil)
		end
	end
	if changed then
		p:SetAttribute("SkyLast", nil)
		p:SetAttribute("SkyBest", nil)
		p:SetAttribute("SkyDelta", nil)
		p:SetAttribute("SkyDay", day)
	end
end

function Timer.cross(p: Player, x: number, now: number)
	local c = p.Character
	local root = c and c.PrimaryPart
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not root or not h or h.Health <= 0 or h.Sit or not Run.inside(root.Position) then return end
	Timer.check(p, now)
	local course = Run.course(Run.day(now))
	local count = p:GetAttribute("SkyGates") or 0
	local gate = course.gates[count + 1]
	if Run.X[gate] ~= x then return end
	if (root.Position - Vector3.new(x, gate, 395)).Magnitude > 9 then return end

	if count == 0 then
		p:SetAttribute("SkyStart", now)
	elseif count + 1 == #course.gates then
		local elapsed = math.round((now - p:GetAttribute("SkyStart")) * 100) / 100
		local before = p:GetAttribute("SkyBest")
		p:SetAttribute("SkyDelta", if before then elapsed - before else nil)
		p:SetAttribute("SkyLast", elapsed)
		p:SetAttribute("SkyBest", math.min(elapsed, before or math.huge))
		p:SetAttribute("SkyStart", nil)
		p:SetAttribute("SkyGates", nil)
		return
	end
	p:SetAttribute("SkyGates", count + 1)
end

return Timer
