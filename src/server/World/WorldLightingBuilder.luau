--!strict
-- Configures crystal-clear early-afternoon sunlight, light atmosphere, and restrained post-processing.

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")

local WorldLightingBuilder = {}

function WorldLightingBuilder.ConfigureCityLighting()
	Lighting.ClockTime = 13.8
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 2.8
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.10
	Lighting.EnvironmentDiffuseScale = 0.7
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.Ambient = Color3.fromRGB(58, 64, 74)
	Lighting.OutdoorAmbient = Color3.fromRGB(92, 96, 106)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 226, 192)
	Lighting.ColorShift_Bottom = Color3.fromRGB(56, 66, 82)
	Lighting.ExposureCompensation = -0.04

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
	atmo.Density = 0.14
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(196, 206, 218)
	atmo.Decay = Color3.fromRGB(132, 146, 166)
	atmo.Glare = 0.10
	atmo.Haze = 0.25
	atmo.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Name = "CityColorCorrection"
	cc.Enabled = true
	cc.Saturation = 0.04
	cc.Contrast = 0.14
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromRGB(255, 249, 240)
	cc.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Name = "CityBloom"
	bloom.Enabled = true
	bloom.Intensity = 0.08
	bloom.Size = 8
	bloom.Threshold = 2.0
	bloom.Parent = Lighting

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	rays.Name = "CitySunRays"
	rays.Enabled = true
	rays.Intensity = 0.08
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

return WorldLightingBuilder
