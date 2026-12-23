--!strict
local service = game:GetService("SoundService")
local tween = game:GetService("TweenService")
local debris = game:GetService("Debris")
local groups: { [string]: SoundGroup } = {}
for name, volume in { World = 0.8, Impact = 0.7, Vehicle = 0.8, Music = 0.8, UI = 0.85 } do
	local group = Instance.new("SoundGroup")
	group.Name, group.Volume, group.Parent = name, volume, service
	groups[name] = group
end
local Mix = { groups = groups }
local eq = Instance.new("EqualizerSoundEffect")
eq.Parent = groups.World
local function ease(obj: Instance, t: number, props: { [string]: number })
	tween:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
local function sample(
	parent: Instance,
	group: SoundGroup,
	name: string,
	file: string,
	vol: number,
	pitch: number,
	duration: number?
)
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.SoundGroup = name, "rbxasset://sounds/" .. file, group
	s.RollOffMinDistance, s.RollOffMaxDistance = 10, 75
	s.Volume, s.PlaybackSpeed, s.Looped, s.Parent = vol, pitch, duration == nil, parent
	s:Play()
	if duration then
		task.delay(duration - 0.025, function()
			if s.Parent then
				ease(s, 0.025, { Volume = 0 })
			end
		end)
		debris:AddItem(s, duration + 0.03)
	end
	return s
end

local voices, crashing, cheering = 0, false, false
local base = groups.Music.Volume
local function radio(t: number)
	local db = (if voices > 0 then -5 else 0) + (if crashing then -4 else 0) + (if cheering then -3 else 0)
	ease(groups.Music, t, { Volume = base * 10 ^ (db / 20) })
end
function Mix.speech()
	voices += 1
	radio(0.06)
	return function()
		voices -= 1
		radio(0.3)
	end
end
local lastCrash = -math.huge
function Mix.crash()
	if os.clock() - lastCrash < 0.55 then
		return
	end
	lastCrash = os.clock()
	crashing = true
	radio(0.035)
	local clang = sample(service, groups.Vehicle, "Crash", "impact_explosion_03.mp3", 0.48, 1.28, 0.16)
	local ring = Instance.new("FlangeSoundEffect")
	ring.Depth, ring.Mix, ring.Parent = 0.8, 0.65, clang
	task.delay(0.16, function()
		crashing = false
		radio(0.24)
	end)
end

local focus: { [string]: boolean } = {}
function Mix.focus(on: boolean, source: string)
	local was = focus.slow or focus.xray
	focus[source] = on
	local active = focus.slow or focus.xray
	if active == was then
		return
	end
	if active then
		sample(service, groups.Impact, "Swell", "bass.wav", 0.14, 0.72, 0.31)
	end
	ease(
		eq,
		if active then 0.07 else 0.24,
		{ HighGain = if active then -10 else 0, MidGain = if active then -4 else 0 }
	)
end
local pitch = 1
function Mix.fracture(part: BasePart)
	pitch = 1 + (if pitch >= 1 then -1 else 1) * math.random(1, 4) / 100
	local snap = sample(part, groups.Impact, "Crack", "button.wav", 0.67, pitch, 0.09)
	local bright = Instance.new("EqualizerSoundEffect")
	bright.LowGain, bright.HighGain, bright.Parent = -14, 4, snap
	sample(part, groups.Impact, "Thud", "action_jump_land.mp3", 0.54, pitch, 0.16)
end

local notes = { 0, 2, 4, 7 }
local last, combo = -math.huge, 0
function Mix.reward()
	combo = if os.clock() - last > 2.5 then 1 else math.min(combo + 1, #notes)
	last = os.clock()
	sample(service, groups.UI, "Reward", "electronicpingshort.wav", 0.19, 2 ^ (notes[combo] / 12), 0.36)
end

local lastCheer = -math.huge
local cheerToken = 0
function Mix.cheer(tier: number?, reducedMotion: boolean?)
	local now = os.clock()
	if cheering or now - lastCheer < 3.2 then
		return
	end
	lastCheer = now
	cheerToken += 1
	local myToken = cheerToken
	local level = math.clamp(math.floor(tier or 1), 1, 3)
	cheering = true
	radio(0.08)
	if reducedMotion then
		sample(service, groups.UI, "StuntCheerCue", "electronicpingshort.wav", 0.14, 1.12, 0.24)
		task.delay(0.3, function()
			if cheerToken == myToken then
				cheering = false
				radio(0.28)
			end
		end)
		return
	end
	-- Layered contextual crowd cheer from verified built-in sounds (band-passed crowd swell + rising fanfare)
	local swellDur = 0.55 + level * 0.18
	local swell = sample(service, groups.World, "CrowdCheerSwell", "action_falling.ogg", 0.12 + level * 0.04, 1.32 + level * 0.06, swellDur)
	local eqCheer = Instance.new("EqualizerSoundEffect")
	eqCheer.LowGain, eqCheer.MidGain, eqCheer.HighGain, eqCheer.Parent = -18, 6, -6, swell
	local chord = if level >= 3 then { 0, 4, 7, 12 } elseif level == 2 then { 0, 4, 7 } else { 0, 7 }
	for idx, semi in chord do
		task.delay((idx - 1) * 0.075, function()
			if cheerToken ~= myToken then return end
			sample(service, groups.UI, "CheerChime", "electronicpingshort.wav", 0.13 + level * 0.02, 2 ^ (semi / 12), 0.26)
		end)
	end
	if level >= 2 then
		sample(service, groups.World, "CheerPop", "action_jump.mp3", 0.16, 1.18 + level * 0.05, 0.22)
	end
	task.delay(swellDur + 0.08, function()
		if cheerToken == myToken then
			cheering = false
			radio(0.32)
		end
	end)
end

local alarms: { [Sound]: number } = {}
local initialized = false
function Mix.Init(modals)
	if initialized then
		return
	end
	initialized = true
	require(script.Parent.StreetSignals)(groups.Vehicle)
	local function level(s: Sound)
		ease(s, 0.08, { Volume = alarms[s] * (if modals.IsAnyOpen() then 10 ^ (-8 / 20) else 1) })
	end
	local function route(obj: Instance)
		if not obj:IsA("Sound") or obj.SoundGroup then
			return
		end
		local name = obj.Name
		obj.SoundGroup = if name == "Sound" or name:match("^Melee") then groups.Impact else groups.World
		if name == "RobberyAlarmSiren" then
			alarms[obj] = obj.Volume
			obj.AncestryChanged:Connect(function()
				if not obj:IsDescendantOf(workspace) then
					alarms[obj] = nil
				end
			end)
			level(obj)
		end
	end
	workspace.DescendantAdded:Connect(route)
	for _, obj in workspace:GetDescendants() do
		route(obj)
	end
	modals.OnChange(function()
		for s in alarms do
			level(s)
		end
	end)
	local bed = sample(service, groups.World, "StreetBed", "action_falling.ogg", 0.095, 0.74, nil)
	local filter = Instance.new("EqualizerSoundEffect")
	filter.HighGain, filter.MidGain, filter.Parent = -12, -3, bed
end
return Mix
