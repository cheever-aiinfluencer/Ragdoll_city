--!strict
-- Sequential Client Bootstrap (Slice 1 — Owned by Coordinator).
-- Wires GrabClient, SlowMoAndVfx, SpatialVoiceClient, HudController, and InputBinder cleanly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Ensure shared contracts & server-created remotes exist before binding controllers
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[Client] Missing ReplicatedStorage.Shared")

local Remotes = require(Shared:WaitForChild("Remotes", 10))
Remotes.get(Remotes.Names.HudStateSync)

local PhysicsFolder = script:WaitForChild("Physics", 10)
local VoiceFolder = script:WaitForChild("Voice", 10)
local UIFolder = script:WaitForChild("UI", 10)
assert(PhysicsFolder and VoiceFolder and UIFolder, "[Client] Missing client domain folders")

local AutoAimController = require(PhysicsFolder:WaitForChild("AutoAimController", 10))
local GrabClient = require(PhysicsFolder:WaitForChild("GrabClient", 10))
local LanyardClient = require(PhysicsFolder:WaitForChild("LanyardClient", 10))
local PlayerMeleeAnim = require(PhysicsFolder:WaitForChild("PlayerMeleeAnim", 10))
local CombatMotionClient = require(PhysicsFolder:WaitForChild("CombatMotionClient", 10))
local SlowMoAndVfx = require(PhysicsFolder:WaitForChild("SlowMoAndVfx", 10))
local SpatialVoiceClient = require(VoiceFolder:WaitForChild("SpatialVoiceClient", 10))
local ModalManager = require(UIFolder:WaitForChild("ModalManager", 10))
local HudController = require(UIFolder:WaitForChild("HudController", 10))
local InputBinder = require(UIFolder:WaitForChild("InputBinder", 10))

-- 0. Unified Modal Manager (strict 1-modal-at-a-time + Esc / Gamepad B)
ModalManager.Init()
require(script:WaitForChild("Audio"):WaitForChild("AudioMixController")).Init(ModalManager)

-- 1. Physics & VFX clients (InputBinder owns keybindings to prevent double triggers)
AutoAimController.Init()
LanyardClient.Init()
GrabClient.Init({
	AutoBindInput = false,
})

SlowMoAndVfx.Init({
	BindKey = false,
	OnSlowMoChanged = function(active: boolean, _pitchScale: number)
		HudController.SetSlowMoIndicator(active)
	end,
})

PlayerMeleeAnim.Init({
	GetPitchScale = SlowMoAndVfx.GetPitchScale,
})
CombatMotionClient.Init()

-- 2. 3D Spatial Voice & TTS client (reads Slow-Mo pitch scale)
SpatialVoiceClient.Init({
	GetPitchScale = SlowMoAndVfx.GetPitchScale,
})

-- 3. HUD Controller (binds Clean-Mode & X-Ray Impact Cam toggles to SlowMoAndVfx)
HudController.Init({
	SlowMoAndVfx = {
		SetCleanMode = SlowMoAndVfx.SetCleanMode,
		SetVfxMode = function(mode: string)
			SlowMoAndVfx.SetCleanMode(mode == "CleanXRay")
		end,
		SetXRayEnabled = SlowMoAndVfx.SetXRayEnabled,
		IsXRayEnabled = SlowMoAndVfx.IsXRayEnabled,
	},
	InputBinder = InputBinder,
})

-- 4. Slice 2 Client UI (Weapons & Arsenal Modal, 4-Slot Quick Bar, Radar & Toy VFX)
local ToybarAndShopUi: any = nil
local Slice2UIFolder = script:WaitForChild("Slice2UI", 10)
if Slice2UIFolder then
	ToybarAndShopUi = require(Slice2UIFolder:WaitForChild("ToybarAndShopUi", 10))
	local WeaponWheelUi = require(Slice2UIFolder:WaitForChild("WeaponWheelUi", 10))
	local MinimapAndToyFx = require(Slice2UIFolder:WaitForChild("MinimapAndToyFx", 10))
	local VehicleHudClient = require(Slice2UIFolder:WaitForChild("VehicleHudClient", 10))
	ToybarAndShopUi.Init({ BindKeys = true })
	WeaponWheelUi.Init({ ToyClient = ToybarAndShopUi })
	MinimapAndToyFx.Init({})
	VehicleHudClient.Init()
end

-- 5. Cross-Platform Input Binder (Desktop keyboard/mouse + Phone/Tablet Touch + Console Gamepad)
InputBinder.Init({
	GrabClient = {
		ToggleGrab = GrabClient.ToggleGrab,
		StartGrab = GrabClient.TryStartGrab,
		TryGrab = GrabClient.TryStartGrab,
		ReleaseGrab = function()
			GrabClient.ReleaseGrab(true)
		end,
		EndGrab = function()
			GrabClient.ReleaseGrab(false)
		end,
		IsGrabbing = GrabClient.IsGrabbing,
	},
	LanyardClient = LanyardClient,
	ToyClient = ToybarAndShopUi,
	SlowMoAndVfx = {
		ToggleSlowMo = function()
			SlowMoAndVfx.ToggleSlowMo()
		end,
		ToggleXRay = SlowMoAndVfx.ToggleXRay,
	},
	PlayerMeleeAnim = PlayerMeleeAnim,
	HudController = HudController,
})

-- 6. Slice 3 Client UI (Snap-Together Trap Builder, Ghost Preview & 5-Slot Presets)
local Slice3UIFolder = script:WaitForChild("Slice3UI", 10)
if Slice3UIFolder then
	local TrapBuilderUi = require(Slice3UIFolder:WaitForChild("TrapBuilderUi", 10))
	TrapBuilderUi.Init({})
end

-- 7. Slice 4 Client UI (Syringe Alchemy Mixer, 22-Mutation Codex & Click-Only Doctor Body Scan)
local BodyScanUi: any = nil
local Slice4UIFolder = script:WaitForChild("Slice4UI", 10)
if Slice4UIFolder then
	local AlchemyCodexUi = require(Slice4UIFolder:WaitForChild("AlchemyCodexUi", 10))
	AlchemyCodexUi.Init({ GetLockedDummy = AutoAimController.GetLockedDummy })
	BodyScanUi = require(Slice4UIFolder:WaitForChild("BodyScanUi", 10))
end

-- 8. Slice 5 Client UI (Expanded Districts, Chaos Breaches & Co-op Party Modes)
local Slice5UIFolder = script:WaitForChild("Slice5UI", 10)
if Slice5UIFolder then
	local CityChaosUi = require(Slice5UIFolder:WaitForChild("CityChaosUi", 10))
	CityChaosUi.Init({ BindKeys = true })
end

-- 9. Slice 6 + Pass B Client UI (Store, Daily, Sandbox/NPC Look, Doctor Mode, Multiplayer Lobby & 7-Step Waypoint)
local Slice6UIFolder = script:WaitForChild("Slice6UI", 10)
if Slice6UIFolder then
	local StoreAndDailyUi = require(Slice6UIFolder:WaitForChild("StoreAndDailyUi", 10))
	StoreAndDailyUi.Init({
		BindKeys = true,
		OnDirectorPowersChanged = SlowMoAndVfx.SetDirectorBoost,
	})

	local SandboxSettingsUi = require(Slice6UIFolder:WaitForChild("SandboxSettingsUi", 10))
	if BodyScanUi then
		BodyScanUi.Init({
			OnDoctorModeChanged = function(active: boolean)
				SandboxSettingsUi.SetDoctorBadge(active)
			end,
		})
	end
	SandboxSettingsUi.Init({
		BindKeys = true,
		OnAutoAimChanged = function(enabled: boolean)
			AutoAimController.SetEnabled(enabled)
		end,
		IsAutoAimEnabled = AutoAimController.IsEnabled,
		OnViolenceStyleChanged = function(style: any, bloodColor: string)
			SlowMoAndVfx.SetViolenceStyle(style, bloodColor)
		end,
		OnDoctorModeToggled = function(active: boolean)
			if BodyScanUi then BodyScanUi.SetDoctorMode(active) end
		end,
		IsDoctorModeActive = function(): boolean
			return BodyScanUi ~= nil and BodyScanUi.IsDoctorMode()
		end,
		IsXRayEnabled = SlowMoAndVfx.IsXRayEnabled,
		OnXRayToggled = function(enabled: boolean)
			SlowMoAndVfx.SetXRayEnabled(enabled)
		end,
	})

	local MultiplayerLobbyUi = require(Slice6UIFolder:WaitForChild("MultiplayerLobbyUi", 10))
	MultiplayerLobbyUi.Init({})

	local OnboardingWaypointUi = require(Slice6UIFolder:WaitForChild("OnboardingWaypointUi", 10))
	OnboardingWaypointUi.Init()

	local MissionAndPerksUi = require(Slice6UIFolder:WaitForChild("MissionAndPerksUi", 10))
	MissionAndPerksUi.Init()
end

-- Automatic quality (0) lets the engine choose.
local graphics = UserSettings():GetService("UserGameSettings")
local reduceRays = false
local function refreshRays()
	local rays = game:GetService("Lighting"):FindFirstChild("CitySunRays")
	local level = graphics.SavedQualityLevel.Value
	if rays and rays:IsA("SunRaysEffect") then rays.Enabled = not reduceRays and (level == 0 or level > 3) end
end
graphics:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refreshRays)
game:GetService("Lighting").ChildAdded:Connect(refreshRays)
refreshRays()
require(script.Audio.CoastalDay)()
require(script.Physics.CityDetail)(function(limited: boolean)
	reduceRays = limited
	refreshRays()
end)

task.spawn(require(script.UI.StreetFriends))
require(script.UI.CityEntry)()
require(script.UI.CityLiveConsole)()
require(script.UI.FighterDojoUi).Init()

-- Retention Pillars UI (Phases A–E: Crate Reveal, Street HQ Studio, 2P Co-Op Banner, Collection Book, Tomorrow Events)
require(script:WaitForChild("Slice2UI", 10):WaitForChild("CrateRevealUi", 10)).Init()
require(script:WaitForChild("HQ", 10):WaitForChild("HqCustomizerUi", 10)).Init()
require(script:WaitForChild("Slice5UI", 10):WaitForChild("CoopGatePromptUi", 10)).Init()
require(script:WaitForChild("Slice4UI", 10):WaitForChild("CollectionBookUi", 10)).Init()
require(script:WaitForChild("Slice6UI", 10):WaitForChild("TomorrowBoardUi", 10)).Init()

require(script.UI.IdleScreenGuiCuller).Init()
require(script.Physics.WorldLightAndSignCuller).Init()
