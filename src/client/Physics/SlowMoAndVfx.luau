--!strict
-- Client Slow-Mo cues, visceral hit feedback (limb flash/bruise, burst, shockwave, SFX, cam shake) & Cash Burst FX.

local Debris, Lighting = game:GetService("Debris"), game:GetService("Lighting")
local ReplicatedStorage, RunService = game:GetService("ReplicatedStorage"), game:GetService("RunService")
local TweenService, UserInputService = game:GetService("TweenService"), game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local View = require(script.Parent.PresentationView)
local Reactions = require(script.Parent.NpcReactions)
local XRayImpactCam = require((script.Parent :: Instance):WaitForChild("XRayImpactCam") :: ModuleScript)

export type SlowMoVfxDeps = { BindKey: boolean?, OnSlowMoChanged: ((active: boolean, pitchScale: number) -> ())? }
local PART_TO_LIMB: { [string]: string } = {
	Head = "Head", UpperTorso = "Torso", LowerTorso = "Torso", Torso = "Torso", LeftUpperArm = "LeftArm", LeftLowerArm = "LeftArm", LeftHand = "LeftArm", ["Left Arm"] = "LeftArm",
	RightUpperArm = "RightArm", RightLowerArm = "RightArm", RightHand = "RightArm", ["Right Arm"] = "RightArm", LeftUpperLeg = "LeftLeg", LeftLowerLeg = "LeftLeg", LeftFoot = "LeftLeg",
	["Left Leg"] = "LeftLeg", RightUpperLeg = "RightLeg", RightLowerLeg = "RightLeg", RightFoot = "RightLeg", ["Right Leg"] = "RightLeg",
}
local BLOOD_PALETTE: { [string]: { Main: Color3, Dark: Color3 } } = {
	Red = { Main = Color3.fromRGB(215, 18, 28), Dark = Color3.fromRGB(130, 8, 16) }, Purple = { Main = Color3.fromRGB(178, 56, 245), Dark = Color3.fromRGB(96, 22, 152) },
	Cyan = { Main = Color3.fromRGB(62, 232, 255), Dark = Color3.fromRGB(24, 128, 178) }, Lime = { Main = Color3.fromRGB(96, 235, 78), Dark = Color3.fromRGB(36, 134, 34) },
	Gold = { Main = Color3.fromRGB(255, 204, 54), Dark = Color3.fromRGB(178, 118, 18) },
}
local SHAKE_BIND, COMBO_WINDOW_SEC = "RagdollImpactShake", 3.5
local SlowMoAndVfx = {}
local deps: SlowMoVfxDeps = {}
local initialized, slowMoActive, shakeBound = false, false, false
local pitchScale, lastToggleTime, baseFov, shakeAmp, shakeDur, shakeLeft, cashCombo, lastCashBurstAt = 1, 0, 70, 0, 0.16, 0, 0, 0
local cleanMode = (GameConfig.Maturity.DefaultVfxMode == "CleanXRay")
local violenceStyle: Types.ViolenceStyle, bloodColorName = if cleanMode then "CyanXRay" else "MildRed", "Red"
local toggleSlowMoRemote: RemoteEvent?, colorCorrection: ColorCorrectionEffect? = nil, nil
local activeDebris: { Instance }, activeSplats: { Instance }, activeCashFx: { Instance } = {}, {}, {}
local function enforceCap(list: { Instance }, cap: number, inst: Instance, lifetime: number)
	while #list >= cap do local oldest = table.remove(list, 1); if oldest and oldest.Parent then oldest:Destroy() end end
	table.insert(list, inst); Debris:AddItem(inst, lifetime)
end
local function makePart(name: string, size: Vector3, cf: CFrame, trans: number): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = name, size, cf, trans
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = true, false, false, false, false, workspace
	return p
end
local function playAnchorSfx(anchor: Part, id: string, vol: number, spd: number, minD: number?, maxD: number?)
	if not anchor.Parent then return end
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed = id, math.clamp(vol, 0.05, 0.95), math.clamp(spd * pitchScale, 0.35, 2.4)
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = Enum.RollOffMode.InverseTapered, minD or 12, maxD or 78, anchor; s:Play()
end
local function ensureColorCorrection(): ColorCorrectionEffect
	if colorCorrection and colorCorrection.Parent then return colorCorrection end
	local ex = Lighting:FindFirstChild("RagdollSlowMoCC")
	if ex and ex:IsA("ColorCorrectionEffect") then colorCorrection = ex; return ex end
	local cc = Instance.new("ColorCorrectionEffect"); cc.Name, cc.Parent, colorCorrection = "RagdollSlowMoCC", Lighting, cc; return cc
end
local function getTargetFov(): number return if slowMoActive then math.clamp(baseFov - 6, 55, 85) else baseFov end

local function applySlowMoVisuals(active: boolean, scale: number)
	local wasActive = slowMoActive
	slowMoActive, pitchScale = active, if active then math.clamp(scale, 0.25, 1) else 1
	local ti = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ensureColorCorrection(), ti, {
		Saturation = if active then -0.35 else 0, Contrast = if active then 0.12 else 0,
		TintColor = if active then Color3.fromRGB(205, 228, 255) else Color3.new(1, 1, 1),
	}):Play()
	local cam = workspace.CurrentCamera
	if cam then
		if active and not wasActive and not XRayImpactCam.IsPunching() then baseFov = cam.FieldOfView end
		TweenService:Create(cam, ti, { FieldOfView = getTargetFov() }):Play()
	end
	if deps.OnSlowMoChanged then deps.OnSlowMoChanged(slowMoActive, pitchScale) end
end

local function triggerCameraShake(pos: Vector3, intensity: number)
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable then return end
	local dist = (cam.CFrame.Position - pos).Magnitude
	if dist >= 55 then return end
	local amp, dur = (0.18 + intensity * 0.44) * ((1 - dist / 55) ^ 1.5), 0.12 + intensity * 0.10
	shakeAmp, shakeDur, shakeLeft = math.max(shakeAmp, amp), dur, math.max(shakeLeft, dur)
	if shakeBound then return end
	shakeBound = true
	RunService:BindToRenderStep(SHAKE_BIND, Enum.RenderPriority.Camera.Value + 5, function(dt: number)
		shakeLeft -= dt; local c = workspace.CurrentCamera
		if shakeLeft <= 0 or not View.allowMotion() or not c or c.CameraType == Enum.CameraType.Scriptable then
			shakeLeft, shakeAmp, shakeBound = 0, 0, false; RunService:UnbindFromRenderStep(SHAKE_BIND); return
		end
		local k = (shakeLeft / math.max(shakeDur, 0.01)) ^ 2
		c.CFrame *= CFrame.new((math.random() * 2 - 1) * shakeAmp * k, (math.random() * 2 - 1) * shakeAmp * k, 0) * CFrame.Angles(0, 0, (math.random() * 2 - 1) * 0.025 * k)
	end)
end

local function flashLimbDamage(payload: Types.VfxImpactPayload, intensity: number)
	local target: Model? = if payload.TargetModel and payload.TargetModel:IsA("Model") and payload.TargetModel:IsDescendantOf(workspace) then payload.TargetModel else nil
	if not target then return end
	local parts: { BasePart }, closest: BasePart?, closestDist = {}, nil, math.huge
	for _, ch in target:GetChildren() do
		if ch:IsA("BasePart") and ch.Name ~= "HumanoidRootPart" and ch.Transparency < 0.95 then
			local lId = (ch:GetAttribute("LimbId") :: string?) or PART_TO_LIMB[ch.Name]
			if payload.Limb and lId == payload.Limb then table.insert(parts, ch) end
			local d = (ch.Position - payload.Position).Magnitude
			if d < closestDist then closest, closestDist = ch, d end
		end
	end
	if #parts == 0 and closest then table.insert(parts, closest) end
	local flashCol = if cleanMode then Color3.fromRGB(165, 248, 255) else Color3.fromRGB(255, 198, 128)
	local bruiseAlpha = math.clamp(0.36 + intensity * 0.28, 0.36, 0.64)
	for _, part in parts do
		local origAttr = part:GetAttribute("_OrigColor")
		local orig: Color3 = if typeof(origAttr) == "Color3" then origAttr else part.Color
		if typeof(origAttr) ~= "Color3" then part:SetAttribute("_OrigColor", orig) end
		local seq = ((part:GetAttribute("_FlashSeq") :: number?) or 0) + 1
		part:SetAttribute("_FlashSeq", seq); part.Color = flashCol
		local bruise = if cleanMode then orig:Lerp(Color3.fromRGB(72, 225, 255), 0.42) else orig:Lerp(Color3.fromRGB(172, 22, 32), bruiseAlpha)
		task.delay(0.10, function() if part.Parent and part:GetAttribute("_FlashSeq") == seq then TweenService:Create(part, TweenInfo.new(0.12), { Color = bruise }):Play() end end)
		task.delay(3.5, function() if part.Parent and part:GetAttribute("_FlashSeq") == seq then TweenService:Create(part, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = orig }):Play() end end)
	end
end

local function resolveBloodColors(): (Color3, Color3)
	if violenceStyle == "StylizedPurple" then return BLOOD_PALETTE.Purple.Main, BLOOD_PALETTE.Purple.Dark end
	if violenceStyle == "CyanXRay" or cleanMode then return BLOOD_PALETTE.Cyan.Main, BLOOD_PALETTE.Cyan.Dark end
	local pal = BLOOD_PALETTE[bloodColorName] or BLOOD_PALETTE.Red; return pal.Main, pal.Dark
end

local function spawnImpactBurst(payload: Types.VfxImpactPayload)
	local pos, intensity = payload.Position, math.clamp(payload.Intensity or 0.5, 0.2, 1)
	local anchor = makePart(if cleanMode then "CleanImpactVfx" else "MildBloodVfx", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), 1)
	if violenceStyle ~= "Off" then flashLimbDamage(payload, intensity) end
	playAnchorSfx(anchor, "rbxasset://sounds/action_jump_land.mp3", 0.48 + intensity * 0.42, 0.94 - intensity * 0.22 + (math.random() - 0.5) * 0.12)
	if payload.BoneBroken then playAnchorSfx(anchor, "rbxasset://sounds/action_footsteps_plastic.mp3", 0.72, 2.15 + (math.random() - 0.5) * 0.18)
	elseif intensity >= 0.65 then playAnchorSfx(anchor, "rbxasset://sounds/impact_explosion_03.mp3", 0.36, 1.65) end
	Reactions.impact(payload.TargetModel, payload.Normal or Vector3.yAxis, intensity)
	local revealed = violenceStyle ~= "Off" and XRayImpactCam.OnImpact(payload, getTargetFov)
	if revealed then shakeLeft = 0
	elseif violenceStyle ~= "Off" and not XRayImpactCam.IsPunching() and View.allowMotion() then
		triggerCameraShake(pos, intensity)
	end
	local bMain, bDark = resolveBloodColors()
	if violenceStyle ~= "Off" then
		local em = Instance.new("ParticleEmitter")
		em.Lifetime, em.SpreadAngle, em.Speed = NumberRange.new(0.28, 0.56), Vector2.new(95, 95), NumberRange.new(14, 24 + intensity * 10)
		em.Acceleration = if cleanMode or violenceStyle == "CyanXRay" then Vector3.new(0, -14, 0) else Vector3.new(0, -40, 0)
		em.Size, em.LightEmission = NumberSequence.new(if cleanMode then 0.58 else 0.55, if cleanMode then 0.08 else 0.12), if cleanMode or violenceStyle == "CyanXRay" or violenceStyle == "StylizedPurple" then 0.85 else 0.12
		em.Color = if cleanMode or violenceStyle == "CyanXRay" then ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 85)), ColorSequenceKeypoint.new(0.5, bMain), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)) }) else ColorSequence.new(bMain, bDark)
		em.Rate, em.Parent = 0, anchor; em:Emit(if revealed then 4 else math.floor(8 + intensity * 10))
	end
	enforceCap(activeDebris, GameConfig.Limits.MaxDebrisParts, anchor, math.min(GameConfig.Limits.DebrisLifetimeSec, 1.25))
	if not cleanMode and violenceStyle ~= "Off" and violenceStyle ~= "CyanXRay" and intensity >= 0.4 then
		local hit = workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -9, 0))
		if hit and hit.Instance.Anchored then
			local rad = 0.8 + intensity * 1.1
			local splat = makePart("MildBloodSplat", Vector3.new(0.05, rad, rad), CFrame.new(hit.Position + Vector3.new(0, 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90)), 0.2)
			splat.Shape, splat.Color, splat.Material = Enum.PartType.Cylinder, bDark, Enum.Material.SmoothPlastic
			enforceCap(activeSplats, GameConfig.Limits.MaxBloodDecals, splat, GameConfig.Limits.DebrisLifetimeSec)
		end
	end
end

local function spawnCashBurst(worldPos: Vector3, amount: number, label: string?)
	local cleanAmt = math.floor(amount)
	if cleanAmt <= 0 then return end
	local now = os.clock()
	cashCombo, lastCashBurstAt = if (now - lastCashBurstAt) <= COMBO_WINDOW_SEC then cashCombo + 1 else 1, now
	local subText: string? = if label and label ~= "" then label elseif cashCombo >= 5 then string.format("MEGA COMBO x%d!", cashCombo) elseif cashCombo >= 2 then string.format("COMBO x%d!", cashCombo) else nil
	local anchor = makePart("CashBurstVfx", Vector3.new(0.2, 0.2, 0.2), CFrame.new(worldPos), 1)
	enforceCap(activeCashFx, 14, anchor, 1.5)
	local em = Instance.new("ParticleEmitter")
	em.Rate, em.Drag, em.LightEmission, em.EmissionDirection, em.SpreadAngle = 0, 1.4, 0.72, Enum.NormalId.Top, Vector2.new(46, 46)
	em.Lifetime, em.Speed, em.Acceleration, em.Rotation, em.RotSpeed = NumberRange.new(0.55, 1.05), NumberRange.new(12, 22), Vector3.new(0, -28, 0), NumberRange.new(0, 360), NumberRange.new(-240, 240)
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.48), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 0.05) })
	em.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(72, 248, 142)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 214, 68)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 250, 198)) })
	em.Parent = anchor; em:Emit(12)
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.AlwaysOnTop, bb.MaxDistance, bb.Size, bb.StudsOffsetWorldSpace, bb.Parent = "CashCallout", true, 90, UDim2.fromOffset(210, 56), Vector3.new(0, 1.2, 0), anchor
	local amtLbl = Instance.new("TextLabel")
	amtLbl.BackgroundTransparency, amtLbl.Size, amtLbl.Font, amtLbl.Text, amtLbl.TextSize = 1, UDim2.new(1, 0, 0, 30), Enum.Font.GothamBlack, string.format("+$%d", cleanAmt), 24
	amtLbl.TextColor3, amtLbl.TextStrokeColor3, amtLbl.TextStrokeTransparency, amtLbl.Parent = Color3.fromRGB(72, 245, 138), Color3.fromRGB(10, 36, 18), 0.18, bb
	local subLbl: TextLabel? = nil
	if subText then
		local sl = Instance.new("TextLabel")
		sl.BackgroundTransparency, sl.Position, sl.Size, sl.Font, sl.Text, sl.TextSize = 1, UDim2.fromOffset(0, 28), UDim2.new(1, 0, 0, 22), Enum.Font.GothamBold, subText, 14
		sl.TextColor3, sl.TextStrokeColor3, sl.TextStrokeTransparency, sl.Parent = Color3.fromRGB(255, 214, 68), Color3.fromRGB(48, 28, 6), 0.22, bb; subLbl = sl
	end
	TweenService:Create(bb, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 5.2, 0) }):Play()
	task.delay(0.35, function()
		if not anchor.Parent then return end
		local fadeTi = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(amtLbl, fadeTi, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		if subLbl then TweenService:Create(subLbl, fadeTi, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
	end)
	local pb = math.min(cashCombo - 1, 5) * 0.08 + (math.random() - 0.5) * 0.08
	playAnchorSfx(anchor, "rbxasset://sounds/volume_slider.ogg", 0.34, 1.55 + pb, 16, 95)
	task.delay(0.06, function() playAnchorSfx(anchor, "rbxasset://sounds/volume_slider.ogg", 0.24, 1.98 + pb, 16, 95) end)
end

function SlowMoAndVfx.Init(initDeps: SlowMoVfxDeps?)
	if initDeps then deps = initDeps end
	if initialized then return end
	initialized = true; Reactions.init(); XRayImpactCam.Init(); XRayImpactCam.SetEnabled(cleanMode); toggleSlowMoRemote = Remotes.get(Remotes.Names.ToggleSlowMo)
	Remotes.get(Remotes.Names.SlowMoChanged).OnClientEvent:Connect(function(a: any, sc: any) if typeof(a) == "boolean" then applySlowMoVisuals(a, if typeof(sc) == "number" then sc else GameConfig.SlowMo.TimeScale) end end)
	Remotes.get(Remotes.Names.VfxImpactEvent).OnClientEvent:Connect(function(p: any) if typeof(p) == "table" and typeof(p.Position) == "Vector3" then spawnImpactBurst(p :: Types.VfxImpactPayload) end end)
	Remotes.get(Remotes.Names.CashBurstEvent).OnClientEvent:Connect(function(wp: any, amt: any, lbl: any) if typeof(wp) == "Vector3" and typeof(amt) == "number" then spawnCashBurst(wp, amt, if typeof(lbl) == "string" then lbl else nil) end end)
	if deps.BindKey ~= false then UserInputService.InputBegan:Connect(function(i: InputObject, gp: boolean) if not gp and i.KeyCode == Enum.KeyCode.T then SlowMoAndVfx.ToggleSlowMo() end end) end
end
function SlowMoAndVfx.ToggleSlowMo(): boolean
	local now = os.clock(); if (now - lastToggleTime) < GameConfig.SlowMo.CooldownSec then return slowMoActive end
	lastToggleTime = now; applySlowMoVisuals(not slowMoActive, GameConfig.SlowMo.TimeScale)
	if toggleSlowMoRemote then toggleSlowMoRemote:FireServer() end; return slowMoActive
end
function SlowMoAndVfx.IsSlowMo(): boolean return slowMoActive end
function SlowMoAndVfx.SetCleanMode(enabled: boolean)
	XRayImpactCam.SetSuppressed(false)
	XRayImpactCam.SetEnabled(enabled)
	cleanMode, violenceStyle = enabled, if enabled then "CyanXRay" else "MildRed"
	if enabled then for _, s in activeSplats do if s.Parent then s:Destroy() end end; table.clear(activeSplats) end
end
function SlowMoAndVfx.SetViolenceStyle(style: Types.ViolenceStyle, bloodCol: string?)
	XRayImpactCam.SetSuppressed(style == "Off")
	XRayImpactCam.SetEnabled(style == "CyanXRay")
	violenceStyle, cleanMode = style, (style == "CyanXRay" or style == "Off")
	if bloodCol and BLOOD_PALETTE[bloodCol] then bloodColorName = bloodCol end
	if cleanMode then for _, s in activeSplats do if s.Parent then s:Destroy() end end; table.clear(activeSplats) end
end
function SlowMoAndVfx.GetViolenceStyle(): Types.ViolenceStyle return violenceStyle end
function SlowMoAndVfx.IsCleanMode(): boolean return cleanMode end
function SlowMoAndVfx.GetPitchScale(): number return pitchScale end
function SlowMoAndVfx.SetXRayEnabled(enabled: boolean) XRayImpactCam.SetEnabled(enabled) end
function SlowMoAndVfx.IsXRayEnabled(): boolean return XRayImpactCam.IsEnabled() end
function SlowMoAndVfx.SetDirectorBoost(enabled: boolean) XRayImpactCam.SetDirectorBoost(enabled) end
return SlowMoAndVfx
