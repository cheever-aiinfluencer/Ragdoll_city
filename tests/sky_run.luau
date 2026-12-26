-- Lune test of the actual course calendar and server timekeeper.
local fs = require("@lune/fs")
local V = require("@lune/roblox").Vector3
local function read(path, env)
	local fn = assert(loadstring(fs.readFile("src/" .. path .. ".luau"), path))
	return setfenv(fn, setmetatable(env, { __index = getfenv() }))()
end
local run = read("shared/SkyRun", {})
local timer = read("server/World/SkyRunTimer", {
	game = { ReplicatedStorage = { Shared = { SkyRun = run } } },
	require = function(module) return module end,
	Vector3 = V,
})
local function visitor()
	local a = {}
	local h = { Health = 100, Sit = false }
	local c = { PrimaryPart = {}, FindFirstChildOfClass = function() return h end }
	return {
		Character = c,
		GetAttribute = function(_, k) return a[k] end,
		SetAttribute = function(_, k, value) a[k] = value end,
	}, a, h
end
local function cross(p, gate, now)
	local x = run.X[gate]
	p.Character.PrimaryPart.Position = V.new(x, gate, 395)
	timer.cross(p, x, now)
end
local function lap(p, now, step)
	for i, gate in run.course(run.day(now)).gates do
		cross(p, gate, now + (i - 1) * step)
	end
end
local unique = {}
for day = 0, 6 do
	local course = run.course(day)
	local pattern = table.concat(course.gates, "/")
	assert(not unique[pattern] and course.gold > 0)
	unique[pattern] = true
	local covered = {}
	for i, gate in course.gates do
		assert(run.X[gate] and gate ~= course.gates[i - 1])
		covered[gate] = true
	end
	assert(covered[10] and covered[15] and covered[20])
	assert(course == run.course(day + 7))
	assert(run.course(run.day(86400 * (day + 1) - 0.1)) == course)
	local p, a = visitor()
	lap(p, day * 86400, 2)
	assert(a.SkyLast == (#course.gates - 1) * 2 and a.SkyBest == a.SkyLast)
end
print("[PASS] Seven complete routes and exact UTC rotation")
local p, a, h = visitor()
local other, b = visitor()
local gates = run.course(0).gates
cross(p, gates[2], 100)
assert(not a.SkyStart)
cross(p, gates[1], 101)
cross(p, gates[1], 101.01)
cross(p, gates[4], 101.3)
assert(a.SkyGates == 1 and not b.SkyGates)
cross(other, gates[2], 103)
assert(a.SkyGates == 1 and not b.SkyStart)
print("[PASS] Repeated limbs, wrong order and player isolation")
lap(p, 101, 2)
assert(a.SkyLast == 6 and a.SkyBest == 6 and not a.SkyDelta)
lap(p, 110, 1.5)
assert(a.SkyBest == 4.5 and a.SkyDelta == -1.5)
lap(p, 120, 3)
assert(a.SkyBest == 4.5 and a.SkyDelta == 4.5 and a.SkyLast == 9)
assert(not a.SkyStart and not a.SkyGates)
print("[PASS] Instant retries, best time and signed differences")
cross(p, gates[1], 140)
p.Character.PrimaryPart.Position = V.new(0, 5, 363)
timer.check(p, 141)
assert(not a.SkyStart and not a.SkyGates and a.SkyBest == 4.5)
cross(p, gates[1], 142)
timer.check(p, 142 + run.Timeout)
assert(not a.SkyStart and not a.SkyGates)
cross(p, gates[1], 210)
h.Health = 0
timer.check(p, 211)
cross(p, gates[1], 212)
assert(not a.SkyStart)
h.Health, h.Sit = 100, true
cross(p, gates[1], 213)
assert(not a.SkyStart)
h.Sit = false
timer.cross(p, run.X[gates[2]], 214)
assert(not a.SkyStart)
cross(p, gates[1], 215)
assert(a.SkyStart and a.SkyGates == 1)
h.Sit = true
timer.check(p, 216)
assert(not a.SkyStart and not a.SkyGates and a.SkyBest == 4.5)
h.Sit = false
cross(p, gates[2], 217)
assert(not a.SkyStart)
print("[PASS] Exit, timeout, death and seat guards")
cross(p, gates[1], 86399)
timer.check(p, 86400)
assert(a.SkyDay == 1 and not a.SkyLast and not a.SkyBest and not a.SkyDelta and not a.SkyStart and not a.SkyGates)
lap(p, 86401, 2)
assert(a.SkyBest == 6)
print("[PASS] Midnight cancels in-flight run and retires yesterday's best")
