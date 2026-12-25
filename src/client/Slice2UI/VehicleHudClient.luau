--!strict
-- Sleek dark-glass Vehicle HUD: MPH speedometer, RPM bar, gear badge, DRIFT pill, tire skid SFX, and [Q] CITY FM radio.

local ContextActionService, GuiService = game:GetService("ContextActionService"), game:GetService("GuiService")
local Players, ReplicatedStorage, RunService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService")
local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local UiTheme = require((script.Parent :: Instance).Parent:WaitForChild("UI"):WaitForChild("UiTheme") :: ModuleScript)
local VehicleDriveClient = require((script.Parent :: Instance):WaitForChild("VehicleDriveClient") :: ModuleScript)
local VehicleWheelAnimClient = require((script.Parent :: Instance):WaitForChild("VehicleWheelAnimClient") :: ModuleScript)

type StationDef = { Name: string, Accent: Color3, Tempo: number, Pitches: { number } }
local STATIONS: { StationDef } = {
	{ Name = "OFF", Accent = UiTheme.Colors.TextMuted, Tempo = 0, Pitches = {} },
	{ Name = "CITY FM · SYNTHWAVE", Accent = UiTheme.Colors.AccentPurple, Tempo = 0.24, Pitches = { 0.85, 1.0, 1.12, 1.26, 1.0, 1.12, 0.94, 1.06 } },
	{ Name = "LO-FI CRUISER", Accent = UiTheme.Colors.AccentGold, Tempo = 0.42, Pitches = { 0.62, 0.70, 0.66, 0.78, 0.62, 0.74 } },
	{ Name = "POLICE SCANNER", Accent = UiTheme.Colors.AccentBlue, Tempo = 1.65, Pitches = { 1.45, 1.68, 1.32 } },
}
local VEHICLE_TITLES: { [string]: string } = {
	MuscleCar = "MUSCLE CAR", PoliceCruiser = "POLICE CRUISER", SwatVan = "SWAT VAN",
	CitySedan = "CITY SEDAN", Lowrider = "LOWRIDER", SuperCar = "APEX SUPERCAR", ArmoredSUV = "ARMORED SUV",
}
local RADIO_ACTION, EXIT_ACTION, MPH_SCALE = "VehicleHud_CycleRadio", "VehicleHud_ExitCar", 1.15

local VehicleHudClient = {}
local conns: { RBXScriptConnection }, charConns: { RBXScriptConnection } = {}, {}
local gui: ScreenGui?, card: Frame?, titleLbl: TextLabel?, speedLbl: TextLabel?, gearLbl: TextLabel? = nil, nil, nil, nil, nil
local rpmFill: Frame?, driftPill: Frame?, radioBtn: TextButton?, radioStroke: UIStroke? = nil, nil, nil, nil
local engine: Sound?, sndBeat: Sound?, sndLead: Sound?, sndStatic: Sound?, sndSkid: Sound?, sndClick: Sound? = nil, nil, nil, nil, nil, nil
local leadEq: EqualizerSoundEffect? = nil
local activeSeat: VehicleSeat?, activeChassis: BasePart?, activeModel: Model? = nil, nil, nil
local activeMaxSpd, smoothMph, stationIdx, beatTimer, beatStep = 64, 0, 1, 0, 0
local handbrakeHeld, localSmokeOn, initialized = false, false, false

local function isTouchPreferred(): boolean
	local ok, pref = pcall(function() return UserInputService.PreferredInput end)
	return ok and pref == Enum.PreferredInput.Touch
end

local function makeSound(name: string, id: string, vol: number, looped: boolean, group: SoundGroup): Sound
	local s = Instance.new("Sound"); s.Name, s.SoundId, s.Volume, s.Looped, s.SoundGroup, s.Parent = name, id, vol, looped, group, group; return s
end

local function addEq(parent: Sound, lo: number, mid: number, hi: number): EqualizerSoundEffect
	local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = lo, mid, hi, parent; return eq
end

local lastVelocity = Vector3.zero
local function buildAudio()
	local g = Mix.groups.Music
	local hum = makeSound("Engine", "rbxasset://sounds/action_falling.ogg", 0.16, true, Mix.groups.Vehicle)
	addEq(hum, 4, -9, -25)
	engine = hum
	sndBeat = makeSound("RadioBeat", "rbxasset://sounds/bass.wav", 0.14, false, g)
	local lead = makeSound("RadioLead", "rbxasset://sounds/electronicpingshort.wav", 0.08, false, g)
	local rev = Instance.new("ReverbSoundEffect"); rev.DecayTime, rev.DryLevel, rev.WetLevel, rev.Parent = 1.2, 0, -9, lead
	sndLead, leadEq = lead, addEq(lead, 0, 2, -4)
	local stat = makeSound("RadioStatic", "rbxasset://sounds/action_falling.mp3", 0, true, g); addEq(stat, -22, 4, -14); sndStatic = stat
	local skid = makeSound("TireSkid", "rbxasset://sounds/action_swim.mp3", 0, true, Mix.groups.Vehicle); addEq(skid, -26, 9, 4)
	local dist = Instance.new("DistortionSoundEffect"); dist.Level, dist.Parent = 0.35, skid; sndSkid = skid
	sndClick = makeSound("RadioClick", "rbxasset://sounds/button.wav", 0.16, false, Mix.groups.UI)
end

local function setLocalTireSmoke(on: boolean)
	if localSmokeOn == on then return end; localSmokeOn = on
	local ch = activeChassis; if not ch or not ch.Parent then return end
	for _, n in { "RearSmokeL", "RearSmokeR" } do
		local att = ch:FindFirstChild(n); local pe = if att then att:FindFirstChildOfClass("ParticleEmitter") else nil
		if pe then pe.Enabled = on end
	end
end

local function refreshRadioUi()
	local btn = radioBtn; if not btn then return end
	local st = STATIONS[stationIdx]; local prefix = if isTouchPreferred() then "" else "[Q] "
	btn.Text = if stationIdx == 1 then (prefix .. "CITY FM · OFF") else (prefix .. st.Name)
	btn.TextColor3 = if stationIdx == 1 then UiTheme.Colors.TextMuted else UiTheme.Colors.TextMain
	btn.BackgroundColor3, btn.BackgroundTransparency = if stationIdx == 1 then UiTheme.Colors.PillBg else st.Accent, if stationIdx == 1 then 0.25 else 0.72
	if radioStroke then radioStroke.Color, radioStroke.Transparency = st.Accent, if stationIdx == 1 then 0.72 else 0.25 end
	if leadEq then local lo = stationIdx == 3; leadEq.HighGain, leadEq.MidGain, leadEq.LowGain = if lo then -20 else -4, if lo then -4 else 2, if lo then 5 else 0 end
	if sndStatic then
		if stationIdx == 4 and activeSeat then sndStatic.Volume, sndStatic.PlaybackSpeed = 0.055, 1.35; if not sndStatic.IsPlaying then sndStatic:Play() end
		elseif sndStatic.IsPlaying then sndStatic:Stop() end
	end
end

local function cycleRadio()
	stationIdx = (stationIdx % #STATIONS) + 1; beatTimer, beatStep = 0, 0
	if sndClick then sndClick.PlaybackSpeed = if stationIdx == 1 then 0.85 else 1.15; sndClick:Play() end; refreshRadioUi()
end

local function updateCardPosition()
	if not card then return end
	local touch = isTouchPreferred()
	local exit = card:FindFirstChild("Exit")
	if exit and exit:IsA("TextButton") then exit.Text = if touch then "EXIT" else "[E] EXIT" end
	card.AnchorPoint = if touch then Vector2.new(1,0) else Vector2.new(1,1)
	card.Position = if touch then UDim2.new(1,-14,0,64) else UDim2.new(1,-18,1,-18)
	refreshRadioUi()
end

local function stopAllAudio()
	if engine then engine:Stop() end
	if sndStatic and sndStatic.IsPlaying then sndStatic:Stop() end
	if sndSkid and sndSkid.IsPlaying then sndSkid:Stop() end; setLocalTireSmoke(false)
end

local function setSeatedVehicle(seat: BasePart?)
	if seat and seat:IsA("VehicleSeat") then
		activeSeat = seat
		lastVelocity = seat.AssemblyLinearVelocity
		if engine then engine:Play() end
		local mdl = seat:FindFirstAncestorOfClass("Model"); activeModel = mdl
		activeChassis = if mdl and mdl.PrimaryPart then mdl.PrimaryPart elseif mdl then mdl:FindFirstChild("Chassis") :: BasePart? else seat
		local vId = if mdl then tostring(mdl:GetAttribute("VehicleId") or "CitySedan") else "CitySedan"
		activeMaxSpd = (GameConfig.Vehicles.MaxSpeedByType :: { [string]: number })[vId] or 64
		if titleLbl then titleLbl.Text = VEHICLE_TITLES[vId] or "CITY VEHICLE" end
		VehicleDriveClient.SetActiveVehicle(seat, activeChassis, activeModel)
		if card then card.Visible = true end; refreshRadioUi()
	else
		VehicleDriveClient.SetActiveVehicle(nil, nil, nil)
		activeSeat, activeChassis, activeModel, handbrakeHeld, smoothMph = nil, nil, nil, false, 0
		if card then card.Visible = false end; if driftPill then driftPill.Visible = false end; stopAllAudio()
	end
end

local function exitVehicle()
	if not activeSeat then return end
	local char = LocalPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local ch = activeChassis or activeSeat
	if hum and hum.Sit then
		hum.Sit = false
		if char and ch and ch.Parent then
			local exitOff = Vector3.new(-(ch.Size.X * 0.5 + 2.6), 1.8, 0)
			local exitPos = (ch.CFrame * CFrame.new(exitOff)).Position
			local look = ch.CFrame.LookVector
			task.delay(0.06, function()
				if char.Parent then char:PivotTo(CFrame.new(exitPos, exitPos + Vector3.new(look.X, 0, look.Z))) end
			end)
		end
	end
end

local function buildUi()
	local sg = Instance.new("ScreenGui")
	sg.Name, sg.ResetOnSpawn, sg.DisplayOrder, sg.ScreenInsets, sg.ZIndexBehavior = "VehicleHudGui", false, 16, Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling
	sg.Parent = LocalPlayer:WaitForChild("PlayerGui"); gui = sg
	local panel = UiTheme.makePanel(sg, UDim2.fromOffset(264, 156), UDim2.new(1, -18, 1, -18), UiTheme.Colors.PanelBg, 0.16, 13)
	panel.Name, panel.AnchorPoint, panel.Visible = "SpeedometerCard", Vector2.new(1, 1), false
	UiTheme.applyGlass(panel, UiTheme.Colors.SlowMoCyan, { CornerRadius = 13, StrokeThickness = 1.5, Transparency = 0.16, SheenPeriod = 6.2, CornerBolts = true })
	UiTheme.addPadding(panel, 12, 11)
	UiTheme.attachResponsiveScale(panel, conns, 0.84); card = panel
	local title = UiTheme.makeLabel(panel, "CITY VEHICLE", 10, true, UiTheme.Colors.TextMuted); title.Size, title.ZIndex = UDim2.new(1, -76, 0, 15), 4; titleLbl = title
	local dPill = UiTheme.makePanel(panel, UDim2.fromOffset(66, 19), UDim2.new(1, 0, 0, -1), UiTheme.Colors.AccentGold, 0.08, 100)
	dPill.AnchorPoint, dPill.Visible, dPill.ZIndex = Vector2.new(1, 0), false, 5; UiTheme.addStroke(dPill, UiTheme.Colors.StarLit, 1.3, 0.15)
	local dTxt = UiTheme.makeLabel(dPill, "DRIFT", 10, true, UiTheme.Colors.SteelDark); dTxt.Font, dTxt.Size, dTxt.TextXAlignment, dTxt.ZIndex = Enum.Font.GothamBlack, UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 6; driftPill = dPill
	local spd = UiTheme.makeLabel(panel, "0", 38, true, UiTheme.Colors.TextMain); spd.Font, spd.Size, spd.Position, spd.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(102, 42), UDim2.fromOffset(0, 18), 4; speedLbl = spd
	local unit = UiTheme.makeLabel(panel, "MPH", 11, true, UiTheme.Colors.SlowMoCyan); unit.Size, unit.Position, unit.ZIndex = UDim2.fromOffset(38, 18), UDim2.fromOffset(102, 38), 4
	local gearBox = UiTheme.makePanel(panel, UDim2.fromOffset(44, 38), UDim2.new(1, 0, 0, 22), UiTheme.Colors.SteelDark, 0.12, 9)
	gearBox.AnchorPoint, gearBox.ZIndex = Vector2.new(1, 0), 4; UiTheme.addStroke(gearBox, UiTheme.Colors.SlowMoCyan, 1.2, 0.36)
	local gLbl = UiTheme.makeLabel(gearBox, "1", 21, true, UiTheme.Colors.SlowMoCyan); gLbl.Font, gLbl.Size, gLbl.TextXAlignment, gLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 5; gearLbl = gLbl
	local track = UiTheme.makePanel(panel, UDim2.new(1, 0, 0, 8), UDim2.fromOffset(0, 66), UiTheme.Colors.SteelDark, 0.1, 4)
	track.ClipsDescendants, track.ZIndex = true, 4; UiTheme.addStroke(track, UiTheme.Colors.PanelStroke, 1, 0.45)
	rpmFill = UiTheme.makePanel(track, UDim2.fromScale(0, 1), nil, UiTheme.Colors.SlowMoCyan, 0, 4); rpmFill.ZIndex = 5
	for i = 1, 9 do
		local notch = UiTheme.makePanel(track, UDim2.new(0, 2, 1, 0), UDim2.fromScale(i / 10, 0), UiTheme.Colors.SteelDark, 0.2, 0)
		notch.ZIndex = 6
	end
	local rBtn = UiTheme.makeButton(panel, "[Q] CITY FM · OFF", UiTheme.Colors.PillBg, UDim2.new(1, -72, 0, 42), 11, 9)
	rBtn.Position, rBtn.BackgroundTransparency, rBtn.ZIndex = UDim2.fromOffset(0, 82), 0.22, 4; radioStroke = rBtn:FindFirstChildOfClass("UIStroke")
	rBtn.TextScaled, rBtn.TextTruncate = true, Enum.TextTruncate.AtEnd; UiTheme.addPadding(rBtn, 6, 0)
	local rTc = Instance.new("UITextSizeConstraint"); rTc.MinTextSize, rTc.MaxTextSize, rTc.Parent = 9, 12, rBtn
	table.insert(conns, rBtn.Activated:Connect(cycleRadio)); radioBtn = rBtn
	local exBtn = UiTheme.makeButton(panel, "[E] EXIT", Color3.fromRGB(54, 28, 36), UDim2.fromOffset(64, 42), 11, 9)
	exBtn.Name, exBtn.TextColor3, exBtn.ZIndex = "Exit", UiTheme.Colors.AccentRed, 4
	local exStroke = exBtn:FindFirstChildOfClass("UIStroke")
	if exStroke then exStroke.Color, exStroke.Transparency = UiTheme.Colors.AccentRed, 0.3 end
	exBtn.Position, exBtn.AnchorPoint = UDim2.new(1, 0, 0, 82), Vector2.new(1, 0)
	exBtn.TextScaled = true; UiTheme.addPadding(exBtn, 4, 0)
	local eTc = Instance.new("UITextSizeConstraint"); eTc.MinTextSize, eTc.MaxTextSize, eTc.Parent = 9, 12, exBtn
	table.insert(conns, exBtn.Activated:Connect(exitVehicle)); updateCardPosition()
end

local function stepRadio(dt: number)
	if stationIdx == 1 or not activeSeat then return end
	local st = STATIONS[stationIdx]; beatTimer += dt; if beatTimer < st.Tempo then return end
	beatTimer -= st.Tempo; beatStep = (beatStep % #st.Pitches) + 1; local pitch = st.Pitches[beatStep]
	if stationIdx == 4 then
		if sndLead then sndLead.Volume, sndLead.PlaybackSpeed = 0.06, pitch; sndLead:Play() end
	else
		if sndBeat and (beatStep % 2 == 1) then sndBeat.Volume, sndBeat.PlaybackSpeed = if stationIdx == 2 then 0.14 else 0.11, if stationIdx == 2 then 0.85 else 0.68; sndBeat:Play() end
		if sndLead then sndLead.Volume, sndLead.PlaybackSpeed = if stationIdx == 2 then 0.075 else 0.055, pitch; sndLead:Play() end
	end
end

local function onRenderStep(dt: number)
	if not activeSeat or not activeSeat.Parent then if card and card.Visible then setSeatedVehicle(nil) end; return end
	local root = activeChassis or activeSeat
	local vel, cf = root.AssemblyLinearVelocity, root.CFrame
	smoothMph += (vel.Magnitude * MPH_SCALE - smoothMph) * math.clamp(dt * 12, 0, 1)
	local fwdSpd, latSpd = vel:Dot(cf.LookVector), math.abs(vel:Dot(cf.RightVector))
	local ratio = math.clamp(vel.Magnitude / math.max(activeMaxSpd, 1), 0, 1)
	if engine then engine.PlaybackSpeed = 0.8 + 0.6 * ratio end
	if lastVelocity.Magnitude > 34 and lastVelocity.Magnitude - vel.Magnitude > 22 then Mix.crash() end
	lastVelocity = vel
	local serverDrift = activeModel ~= nil and activeModel:GetAttribute("Drifting") == true
	local isDrifting = latSpd > 12 or serverDrift or VehicleDriveClient.IsDrifting() or (handbrakeHeld and vel.Magnitude > 18)
	if speedLbl then speedLbl.Text = tostring(math.floor(smoothMph + 0.5)) end
	if gearLbl then
		local g = if fwdSpd < -2.5 then "R" else tostring(math.clamp(math.floor(ratio * 4.95) + 1, 1, 5))
		gearLbl.Text, gearLbl.TextColor3 = g, if g == "R" then UiTheme.Colors.AccentOrange elseif isDrifting then UiTheme.Colors.AccentGold else UiTheme.Colors.SlowMoCyan
	end
	if rpmFill then
		rpmFill.Size = UDim2.fromScale(math.max(ratio, 0.02), 1)
		rpmFill.BackgroundColor3 = if isDrifting or ratio > 0.88 then UiTheme.Colors.AccentRed elseif ratio > 0.65 then UiTheme.Colors.AccentGold elseif ratio > 0.35 then UiTheme.Colors.CashGreen else UiTheme.Colors.SlowMoCyan
	end
	if driftPill then driftPill.Visible = isDrifting end
	if handbrakeHeld and vel.Magnitude > 18 then setLocalTireSmoke(true) elseif not serverDrift then setLocalTireSmoke(false) end
	if sndSkid then
		if isDrifting and vel.Magnitude > 14 then
			sndSkid.Volume, sndSkid.PlaybackSpeed = math.clamp(0.08 + (latSpd / 45) * 0.16, 0.08, 0.22), math.clamp(1.45 + ratio * 0.65, 1.4, 2.15)
			if not sndSkid.IsPlaying then sndSkid:Play() end
		elseif sndSkid.IsPlaying then sndSkid:Stop() end
	end
	stepRadio(dt)
end

local function hookCharacter(char: Model)
	for _, c in charConns do c:Disconnect() end; table.clear(charConns)
	local hum = char:WaitForChild("Humanoid", 8); if not hum or not hum:IsA("Humanoid") then return end
	setSeatedVehicle(if hum.Sit then hum.SeatPart else nil)
	table.insert(charConns, hum.Seated:Connect(function(active: boolean, seatPart: BasePart?) setSeatedVehicle(if active then seatPart else nil) end))
	table.insert(charConns, hum.Died:Connect(function() setSeatedVehicle(nil) end))
end

function VehicleHudClient.Init()
	if initialized then return end
	initialized = true; buildAudio(); buildUi(); VehicleWheelAnimClient.Init()
	if gui then
		require(script.Parent.CalledCar)(gui, conns)
		require(script.Parent.FlipControl)(gui, conns)
		require(script.Parent.VehicleFire)(gui, conns)
	end
	pcall(function() table.insert(conns, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateCardPosition)) end)
	table.insert(conns, GuiService.MenuOpened:Connect(function() handbrakeHeld = false end))
	table.insert(conns, UserInputService.WindowFocusReleased:Connect(function() handbrakeHeld = false end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(inp: InputObject, gpe: boolean)
		if gpe or not activeSeat or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then return end
		if inp.KeyCode == Enum.KeyCode.LeftShift or inp.KeyCode == Enum.KeyCode.ButtonB then handbrakeHeld = true; VehicleDriveClient.SetHandbrake(true) end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(inp: InputObject)
		if inp.KeyCode == Enum.KeyCode.LeftShift or inp.KeyCode == Enum.KeyCode.ButtonB then handbrakeHeld = false; VehicleDriveClient.SetHandbrake(false) end
	end))
	ContextActionService:BindAction(RADIO_ACTION, function(_name: string, state: Enum.UserInputState)
		if state ~= Enum.UserInputState.Begin or not activeSeat or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
		cycleRadio(); return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Q, Enum.KeyCode.DPadRight)
	ContextActionService:BindActionAtPriority(EXIT_ACTION, function(_name: string, state: Enum.UserInputState)
		if state ~= Enum.UserInputState.Begin or not activeSeat or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
		exitVehicle(); return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
	table.insert(conns, RunService.RenderStepped:Connect(onRenderStep))
	table.insert(conns, LocalPlayer.CharacterAdded:Connect(hookCharacter))
	table.insert(conns, LocalPlayer.CharacterRemoving:Connect(function() setSeatedVehicle(nil) end))
	if LocalPlayer.Character then task.spawn(hookCharacter, LocalPlayer.Character) end
end

function VehicleHudClient.Destroy()
	if not initialized then return end
	initialized = false; VehicleDriveClient.Destroy(); VehicleWheelAnimClient.Destroy(); ContextActionService:UnbindAction(RADIO_ACTION); ContextActionService:UnbindAction(EXIT_ACTION)
	for _, c in conns do c:Disconnect() end; table.clear(conns)
	for _, c in charConns do c:Disconnect() end; table.clear(charConns)
	stopAllAudio()
	for _, sound in {engine, sndBeat, sndLead, sndStatic, sndSkid, sndClick} do sound:Destroy() end
	if gui then gui:Destroy(); gui = nil end
	card, titleLbl, speedLbl, gearLbl, rpmFill, driftPill, radioBtn, radioStroke = nil, nil, nil, nil, nil, nil, nil, nil
	activeSeat, activeChassis, activeModel, handbrakeHeld = nil, nil, nil, false
end

return VehicleHudClient
