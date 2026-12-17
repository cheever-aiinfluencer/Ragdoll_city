--!strict
-- Configures crystal-clear early-afternoon sunlight, light atmosphere, and restrained post-processing.

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")

local WorldLightingBuilder = {}

function WorldLightingBuilder.ConfigureCityLighting()
	Lighting.ClockTime = 14.1
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 2.08
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.42
	Lighting.EnvironmentDiffuseScale = 0.7
	Lighting.EnvironmentSpecularScale = 0.62
	Lighting.Ambient = Color3.fromRGB(73, 84, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(108, 125, 158)
	Lighting.ColorShift_Top = Color3.fromRGB(128, 113, 96)
	Lighting.ColorShift_Bottom = Color3.fromRGB(40, 54, 84)
	Lighting.ExposureCompensation = -0.09

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.Name = "CityAfternoonSky"
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 8
	sky.StarCount = 0
	sky.Parent = Lighting

	-- Break up the cloud cover so the blue sky separates rooftop silhouettes.
	local terrain = workspace.Terrain
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Name = "CityAfternoonClouds"
		clouds.Enabled = true
		clouds.Cover = 0.40
		clouds.Density = 0.49
		clouds.Color = Color3.fromRGB(250, 252, 255)
		clouds.Parent = terrain
	end

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Name = "CityUrbanAtmosphere"
	atmo.Density = 0.24
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(170, 209, 255)
	atmo.Decay = Color3.fromRGB(91, 145, 211)
	atmo.Glare = 0.04
	atmo.Haze = 0.68
	atmo.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Name = "CityColorCorrection"
	cc.Enabled = true
	cc.Saturation = 0.13
	cc.Contrast = 0.035
	cc.Brightness = 0
	cc.TintColor = Color3.fromRGB(251, 253, 255)
	cc.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Name = "CityBloom"
	bloom.Enabled = true
	bloom.Intensity = 0.035
	bloom.Size = 8
	bloom.Threshold = 2.2
	bloom.Parent = Lighting

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	rays.Name = "CitySunRays"
	rays.Enabled = true
	rays.Intensity = 0.018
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
