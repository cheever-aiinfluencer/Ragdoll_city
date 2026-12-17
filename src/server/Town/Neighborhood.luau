--!strict
-- South Coastal Blvd entrance along +Z. New lots fit the existing 540 x 440 city bounds.
local Kit = require(script.Parent.DistrictKit)
local buildVenues = require(script.Parent.Venues)
local Neighborhood = {}
local v, hex = Vector3.new, Color3.fromHex
local cream, ink, mint = hex("FFF4D8"), hex("233353"), hex("21DDB6")
local asphalt, paving = hex("40455A"), hex("C4CAD7")

local function terrace(parent: Instance, x: number, floors: number, color: Color3)
	local p = Kit.plot(parent, "PromenadeFlats", v(x, 0, 400))
	local height = floors * 10
	p("Block", v(30, height, 42), v(0, 0.6 + height / 2, 0), color, true)
	p("Cap", v(32, 1, 44), v(0, height + 1.1, 0), cream, true)
	p("Penthouse", v(18, 5, 16), v(3, height + 4.1, 0), ink, true)
	p("Door", v(6, 8, 0.5), v(0, 4.6, -21.25), ink)
	p("Awning", v(26, 1, 5), v(0, 9.1, -23.5), cream)
	for i = 1, floors - 1 do
		p("Balcony", v(25, 0.75, 3), v(0, 1 + 10 * i, -22.5), cream)
		for _, side in { -1, 1 } do
			p("Glass", v(10, 6, 0.5), v(side * 6, 5 + 10 * i, -21.25), ink)
		end
	end
end

local function boulevard(parent: Instance)
	local p = Kit.plot(parent, "Promenade", v(0, 0, 347))
	p("Approach", v(28, 0.2, 8), v(0, 0.1, -16), asphalt, true, Enum.Material.Asphalt)
	p("MainDrive", v(350, 0.2, 24), v(0, 0.1, 0), asphalt, true, Enum.Material.Asphalt)
	p("NorthCurbW", v(161, 0.62, 0.9), v(-94.5, 0.31, -12.2), hex("DCE2EE"), true, Enum.Material.Concrete)
	p("NorthCurbE", v(161, 0.62, 0.9), v(94.5, 0.31, -12.2), hex("DCE2EE"), true, Enum.Material.Concrete)
	p("SouthCurb", v(350, 0.66, 0.9), v(0, 0.33, 12.2), hex("DCE2EE"), true, Enum.Material.Concrete)
	p("Plaza", v(350, 0.6, 81), v(0, 0.3, 52.5), paving, true, Enum.Material.Concrete)
	for _, s in { -1, 1 } do
		for i = 1, 12 do
			p("CenterStripe", v(7, 0.2, 0.5), v(s * (i * 13 + 7), 0.3, 0), cream, false, Enum.Material.Concrete)
		end
		for _, x in { 52, 56, 60, 64, 68, 72 } do
			p("Crosswalk", v(2, 0.2, 20), v(s * x, 0.3, 0), cream, false, Enum.Material.Concrete)
		end
		for _, lx in { 42, 92, 146 } do
			local pole = p("PromenadeLamp", v(0.6, 13, 0.6), v(s * lx, 7.1, 14.2), ink, true, Enum.Material.Metal)
			p("LampArm", v(0.4, 0.4, 3.2), v(s * lx, 13.4, 12.8), ink, false, Enum.Material.Metal)
			local bulb = p("LampHead", v(1.1, 0.35, 1.5), v(s * lx, 13.1, 11.5), cream, false, Enum.Material.Neon)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = Color3.fromRGB(255, 234, 196), 0.3, 18, false, bulb
			pole.CastShadow = true
		end
		p("SignPost", v(1, 16, 1), v(s * 18, 8.6, -15), ink, true)
		for _, x in { 26, 103, 167 } do
			p("TreeBed", v(8, 1, 8), v(s * x, 1.1, 19), cream, true)
			p("Trunk", v(1.4, 10, 1.4), v(s * x, 6.6, 19), hex("855341"), true)
			p("Canopy", v(10, 11, 9), v(s * x, 14, 19), hex("209669")).Shape = Enum.PartType.Ball
			p("Crown", v(8, 9, 8), v(s * x, 17, 19), hex("5BC866")).Shape = Enum.PartType.Ball
		end
	end
	Kit.typeOn(p("Gateway", v(40, 5, 1), v(0, 16.5, -15), ink), "HARBOR   HEIGHTS", mint)
	p("GatewayStripe", v(40, 0.5, 1), v(0, 19.25, -15), mint)
	p("Garden", v(40, 0.4, 52), v(0, 0.8, 50), hex("6DBB83"), true, Enum.Material.Grass)
	Kit.typeOn(p("Wayfinding", v(36, 6, 1), v(0, 4, 26), ink), "◀ CLINIC    +    AIR PARK ▶")
	for _, s in { -1, 1 } do
		p("FountainRim", v(2, 2, 30), v(15 * s, 2, 52), cream, true)
		p("FountainEdge", v(28, 2, 2), v(0, 2, 52 + 14 * s), cream, true)
	end
	p("ReflectingPool", v(28, 1.5, 26), v(0, 1.75, 52), hex("2BBCEA"), true)
	p("Island", v(11, 3, 11), v(0, 4, 52), cream, true)
	for i = 1, 4 do
		local block = p("Sculpture", v(7, 5, 7), v(0, 5 + 4.2 * i, 52), if i % 2 == 0 then mint else hex("FF9D32"))
		block.CFrame *= CFrame.Angles(0, math.rad(i * 25), math.rad(20))
	end
end

function Neighborhood.Build(root: Instance)
	if root:FindFirstChild("HarborHeights") then
		return
	end
	local parent = Instance.new("Folder")
	parent.Name = "HarborHeights"
	boulevard(parent)
	buildVenues(parent)
	terrace(parent, -119, 4, hex("E97566"))
	terrace(parent, -153, 6, hex("468ECD"))
	terrace(parent, 119, 5, hex("FFB45F"))
	terrace(parent, 153, 3, hex("51BBBC"))
	parent.Parent = root
end
return Neighborhood
