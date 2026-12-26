--!strict
-- Screen, camera & audio polish for the Radial Weapon Wheel: reused BlurEffect, CameraDirector FOV punch, and crisp UI tick SFX.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local ClientRoot = script.Parent.Parent
local AudioMix = require(ClientRoot:WaitForChild("Audio"):WaitForChild("AudioMixController"))
local CameraDirector = require(ClientRoot:WaitForChild("Physics"):WaitForChild("CameraDirector"))
local PresentationView = require(ClientRoot:WaitForChild("Physics"):WaitForChild("PresentationView"))

local BLUR_NAME = "WeaponWheelBlur"
local WeaponWheelFx = {}
local blurFx: BlurEffect? = nil
local isActive = false

local function ensureBlur(): BlurEffect
	if blurFx and blurFx.Parent then return blurFx end
	local existing = Lighting:FindFirstChild(BLUR_NAME)
	local b = if existing and existing:IsA("BlurEffect") then existing else Instance.new("BlurEffect")
	b.Name, b.Size, b.Enabled, b.Parent = BLUR_NAME, 0, false, Lighting
	blurFx = b
	return b
end

function WeaponWheelFx.PlayTick(pitch: number)
	local s = Instance.new("Sound")
	s.Name, s.SoundId = "WeaponWheelTick", "rbxasset://sounds/clickfast.wav"
	s.SoundGroup, s.Volume, s.PlaybackSpeed = AudioMix.groups.UI, 0.22, pitch
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 0.25)
end

function WeaponWheelFx.SetActive(active: boolean)
	isActive = active
	CameraDirector.wheel(active)
	local b = ensureBlur()
	if not PresentationView.allowMotion(true) then
		b.Size, b.Enabled = 0, false
		return
	end
	if active then
		b.Enabled = true
		TweenService:Create(b, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = 9 }):Play()
	else
		local tw = TweenService:Create(b, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = 0 })
		tw:Play()
		tw.Completed:Once(function()
			if not isActive and b.Parent then b.Enabled = false end
		end)
	end
end

function WeaponWheelFx.AllowMotion(): boolean
	return PresentationView.allowMotion(true)
end

function WeaponWheelFx.Destroy()
	isActive = false
	CameraDirector.wheel(false)
	if blurFx then blurFx:Destroy(); blurFx = nil end
end

return WeaponWheelFx
