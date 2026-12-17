--!strict
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Coastal = {}
local v = Vector3.new
-- Bend around each end inside the wide coastal roadway, then rejoin South Ave.
local points = {
	v(-6, 0, 297),
	v(-12, 0, 303),
	v(-120, 0, 303),
	v(-128, 0, 310),
	v(-120, 0, 317),
	v(120, 0, 317),
	v(128, 0, 310),
	v(120, 0, 303),
	v(14, 0, 303),
	v(6, 0, 296),
	v(6, 0, 48),
	v(0, 0, 41),
	v(-6, 0, 48),
}
function Coastal.advance(index: number, pos: Vector3): (number, Vector3)
	local planar = v(pos.X, 0, pos.Z)
	if (points[index] - planar).Magnitude < 6 then
		index = index % #points + 1
	end
	return index, (points[index] - planar).Unit
end
function Coastal.brake(car: Model, on: boolean)
	if car:GetAttribute("BrakeLights") == on then
		return
	end
	car:SetAttribute("BrakeLights", on)
	for _, name in { "TaillightL", "TaillightR" } do
		local lamp = car:FindFirstChild(name, true)
		if lamp and lamp:IsA("BasePart") then
			lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.Color = if on then Color3.fromRGB(255, 35, 26) else Color3.fromRGB(138, 34, 32)
		end
	end
end
function Coastal.warnDriver(car: Model, driver: Model?)
	car:SetAttribute("HornAt", workspace:GetServerTimeNow())
	if driver then
		Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients({
			DummyId = tostring(driver:GetAttribute("DummyId") or driver.Name),
			Archetype = "Hothead",
			Category = "FightStart",
			Text = "MOVE IT! YOU'RE BLOCKING THE ROAD!",
			UseTTS = true,
		})
	end
end
return Coastal
