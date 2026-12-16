--!strict
-- Configures crystal-clear early-afternoon sunlight, light atmosphere, and restrained post-processing.

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")

local WorldLightingBuilder = {}

function WorldLightingBuilder.ConfigureCityLighting()
	Lighting.ClockTime = 15.2
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 2.25
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.32
	Lighting.EnvironmentDiffuseScale = 0.7
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.Ambient = Color3.fromRGB(58, 64, 74)
	Lighting.OutdoorAmbient = Color3.fromRGB(92, 96, 106)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 226, 192)
	Lighting.ColorShift_Bottom = Color3.fromRGB(56, 66, 82)
	Lighting.ExposureCompensation = -0.18

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.Name = "CityAfternoonSky"
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 8
	sky.StarCount = 0
	sky.Parent = Lighting

	-- Grounded late-afternoon volumetric cloud cover over the city
	local terrain = workspace.Terrain
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Name = "CityAfternoonClouds"
		clouds.Enabled = true
		clouds.Cover = 0.56
		clouds.Density = 0.62
		clouds.Color = Color3.fromRGB(228, 232, 238)
		clouds.Parent = terrain
	end

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Name = "CityUrbanAtmosphere"
	atmo.Density = 0.18
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(196, 206, 218)
	atmo.Decay = Color3.fromRGB(132, 146, 166)
	atmo.Glare = 0.10
	atmo.Haze = 0.45
	atmo.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Name = "CityColorCorrection"
	cc.Enabled = true
	cc.Saturation = 0.02
	cc.Contrast = 0.06
	cc.Brightness = 0
	cc.TintColor = Color3.fromRGB(255, 249, 240)
	cc.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Name = "CityBloom"
	bloom.Enabled = true
	bloom.Intensity = 0.05
	bloom.Size = 8
	bloom.Threshold = 2.2
	bloom.Parent = Lighting

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	rays.Name = "CitySunRays"
	rays.Enabled = true
	rays.Intensity = 0.035
	rays.Spread = 0.65
	rays.Parent = Lighting

	-- Keep skyline sharp: disable any stray DepthOfFieldEffect
	for _, child in Lighting:GetChildren() do
		if child:IsA("DepthOfFieldEffect") then
			child.Enabled = false
		end
	end

	pcall(function()
		(MaterialService :: any).Use2022Materials = true
	end)
end

-- Only visit static map geometry. Never walk characters or traffic.
local protected = { "Ramp", "Tree", "Pole", "Facade", "Wall", "Pillar", "Trunk", "Post", "Roof", "Chassis", "Vehicle" }
-- Thin floor finishes and sign details are backed by opaque surfaces.
local details = {
	FloorTile = true,
	MartTile = true,
	BodegaTile = true,
	AwningStripe = true,
	SignTrim = true,
	CeilingLight = true,
	BushMain = true,
	PicketPost = true,
	FencePost = true,
}
local function trim(node: Instance)
	for _, word in protected do
		if node.Name ~= "Facades" and not details[node.Name] and node.Name:find(word, 1, true) then
			return
		end
	end
	if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid") or node:GetAttribute("IsVehicle")) then
		return
	end
	if node:IsA("BasePart") and node.Anchored and node.CastShadow then
		local s = node.Size
		if details[node.Name] or math.max(s.X, s.Y, s.Z) < 3 or s.X * s.Y * s.Z < 6 then
			node.CastShadow = false
		end
	end
	for _, child in node:GetChildren() do
		trim(child)
	end
end
function WorldLightingBuilder.TrimShadows()
	for _, name in { "CityBlock", "WorkshopLab", "CityDistricts", "AlchemyStations" } do
		local root = workspace:FindFirstChild(name)
		if root then
			trim(root)
		end
	end
end
return WorldLightingBuilder
