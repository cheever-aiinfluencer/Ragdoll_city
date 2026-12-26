--!strict
-- Heights match the signs in Harbor Heights. All servers use the same UTC course.
local SkyRun = {}
SkyRun.X = { [10] = -82, [20] = -62, [15] = -42 }
SkyRun.Timeout = 60
export type Course = { name: string, gates: { number }, gold: number }
local courses: { Course } = {
	{ name = "Switchback", gates = { 10, 20, 10, 15 }, gold = 8 },
	{ name = "High Wire", gates = { 20, 15, 10, 15 }, gold = 10 },
	{ name = "Double Dip", gates = { 15, 20, 10, 20 }, gold = 6 },
	{ name = "Skyline", gates = { 10, 15, 20, 15, 20 }, gold = 10 },
	{ name = "Slingshot", gates = { 20, 10, 15, 10 }, gold = 10 },
	{ name = "Pink Flash", gates = { 15, 10, 20, 10, 20 }, gold = 10 },
	{ name = "Full Tilt", gates = { 10, 20, 15, 10, 15 }, gold = 12 },
}

function SkyRun.day(now: number): number
	return math.floor(now / 86400)
end

function SkyRun.course(day: number): Course
	return courses[day % #courses + 1]
end

function SkyRun.inside(pos: Vector3): boolean
	return math.abs(pos.X + 62) < 31 and math.abs(pos.Z - 394) < 26 and pos.Y >= 0 and pos.Y < 33
end

return SkyRun
