--!strict
-- Builds the sci-fi industrial Bio-Lab Serum Alchemy Synthesizer with containment tanks, manifolds & telemetry.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[MixerStationBuilder] Missing ReplicatedStorage.Shared")
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog", 10))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10))

local MixerStationBuilder = {}

local GUNMETAL, TITANIUM = Color3.fromRGB(34, 40, 48), Color3.fromRGB(48, 56, 68)
local STEEL, CHROME = Color3.fromRGB(76, 88, 102), Color3.fromRGB(168, 180, 194)
local RUBBER, GLASS_TINT = Color3.fromRGB(22, 24, 28), Color3.fromRGB(195, 232, 248)
local ACCENT_CYAN, HAZARD_Y = Color3.fromRGB(58, 232, 198), Color3.fromRGB(235, 185, 28)
local SYNTH_SFX_ID, CYL_UP = "rbxasset://sounds/electronicpingshort.wav", CFrame.Angles(0, 0, math.rad(90))
local TANKS = {
	{ Name = "EmeraldTank", X = -2.45, Color = Color3.fromRGB(45, 245, 145) },
	{ Name = "CryoTank", X = 0.0, Color = Color3.fromRGB(55, 225, 255) },
	{ Name = "PlasmaTank", X = 2.45, Color = Color3.fromRGB(185, 95, 255) },
}

local stationModel: Model?, promptRef: ProximityPrompt?, activeLightTween: Tween? = nil, nil, nil
local vatLiquid: Part?, syringeLiquid: Part?, glowStripRef: Part?, vatLight: PointLight? = nil, nil, nil, nil
local vatBubbles: ParticleEmitter?, surgeBurst: ParticleEmitter?, statusLabelRef: TextLabel? = nil, nil, nil
local flashToken = 0

local function makePart(
	parent: Instance, name: string, size: Vector3, cf: CFrame,
	color: Color3, material: Enum.Material, shape: Enum.PartType?, collide: boolean?, transp: number?
): Part
	local p = Instance.new("Part")
	local isSolid = if collide ~= nil then collide else true
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, material
	if shape then p.Shape = shape end
	if transp then p.Transparency = transp end
	p.Anchored, p.CanCollide = true, isSolid
	p.CastShadow = isSolid and material ~= Enum.Material.Neon and material ~= Enum.Material.Glass
	p.TopSurface, p.BottomSurface, p.Parent = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, parent
	return p
end

local function makePipe(parent: Instance, name: string, baseCF: CFrame, p1: Vector3, p2: Vector3, diam: number)
	local wp1, wp2 = baseCF:PointToWorldSpace(p1), baseCF:PointToWorldSpace(p2)
	local delta = wp2 - wp1
	local len = delta.Magnitude
	if len < 0.05 then return end
	local up = if math.abs(delta.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt((wp1 + wp2) * 0.5, wp2, up) * CFrame.Angles(0, math.rad(90), 0)
	makePart(parent, name, Vector3.new(len, diam, diam), cf, CHROME, Enum.Material.Metal, Enum.PartType.Cylinder, false)
end

local function makeJoint(parent: Instance, name: string, baseCF: CFrame, pos: Vector3, diam: number)
	makePart(parent, name, Vector3.new(diam, diam, diam), baseCF * CFrame.new(pos), STEEL, Enum.Material.Metal, Enum.PartType.Ball, false)
end

local function addBubbleEmitter(core: Part, color: Color3, rate: number, offsetY: number): (ParticleEmitter, Attachment)
	local att = Instance.new("Attachment")
	att.Name, att.CFrame, att.Parent = "BubbleOrigin", CFrame.new(offsetY, 0, 0) * CFrame.Angles(0, 0, math.rad(-90)), core
	local em = Instance.new("ParticleEmitter")
	em.Name, em.Color = "RisingBubbles", ColorSequence.new(color, Color3.fromRGB(235, 255, 250))
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.06), NumberSequenceKeypoint.new(0.6, 0.13), NumberSequenceKeypoint.new(1, 0.04) })
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) })
	em.Lifetime, em.Rate, em.Speed = NumberRange.new(1.3, 1.9), rate, NumberRange.new(0.85, 1.35)
	em.LightEmission, em.SpreadAngle, em.EmissionDirection, em.Parent = 0.85, Vector2.new(10, 10), Enum.NormalId.Top, att
	return em, att
end

local function makeLabel(parent: Instance, text: string, pos: UDim2, size: UDim2, font: Enum.Font, color: Color3): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = size, pos, 1
	lbl.Font, lbl.TextScaled, lbl.TextColor3, lbl.Text, lbl.Parent = font, true, color, text, parent
	return lbl
end

local function buildChassis(model: Model, baseCF: CFrame): (Part, Part)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			makePart(model, "RubberFoot", Vector3.new(0.8, 0.24, 0.8), baseCF * CFrame.new(sx * 4.2, 0.12, sz * 2.0), RUBBER, Enum.Material.SmoothPlastic)
			makePart(model, "CornerRail", Vector3.new(0.32, 2.6, 0.32), baseCF * CFrame.new(sx * 4.26, 1.94, if sz < 0 then -1.84 else 2.0), STEEL, Enum.Material.Metal)
		end
		for j = -1, 1 do
			makePart(model, "HazardSide", Vector3.new(0.2, 0.18, 0.96), baseCF * CFrame.new(sx * 4.82, 0.09, j), if j == 0 then HAZARD_Y else RUBBER, Enum.Material.Metal, nil, false)
		end
		makePart(model, if sx < 0 then "GantryLeft" else "GantryRight", Vector3.new(0.36, 4.2, 0.36), baseCF * CFrame.new(sx * 3.9, 5.62, 1.86), STEEL, Enum.Material.Metal)
	end
	for i = 0, 8 do
		makePart(model, "HazardFront_" .. i, Vector3.new(0.8, 0.18, 0.22), baseCF * CFrame.new(-3.2 + i * 0.8, 0.09, -2.62), if i % 2 == 0 then HAZARD_Y else RUBBER, Enum.Material.Metal, nil, false)
	end
	local plinth = makePart(model, "BasePlinth", Vector3.new(9.4, 0.4, 5.0), baseCF * CFrame.new(0, 0.44, 0), GUNMETAL, Enum.Material.DiamondPlate)
	local desk = makePart(model, "ConsoleDesk", Vector3.new(8.2, 2.6, 3.84), baseCF * CFrame.new(0, 1.94, 0.08), TITANIUM, Enum.Material.Metal)
	makePart(model, "HazardBack", Vector3.new(7.2, 0.18, 0.22), baseCF * CFrame.new(0, 0.09, 2.62), RUBBER, Enum.Material.Metal, nil, false)
	makePart(model, "FrontServicePanel", Vector3.new(7.2, 1.76, 0.1), baseCF * CFrame.new(0, 1.8, -1.89), GUNMETAL, Enum.Material.DiamondPlate, nil, false)
	for _, y in { 1.45, 2.15 } do makePart(model, "PanelRib", Vector3.new(6.6, 0.1, 0.08), baseCF * CFrame.new(0, y, -1.98), STEEL, Enum.Material.Metal, nil, false) end
	makePart(model, "StatusStrip", Vector3.new(7.4, 0.1, 0.1), baseCF * CFrame.new(0, 2.9, -1.89), ACCENT_CYAN, Enum.Material.Neon, nil, false)
	makePart(model, "WorkDeck", Vector3.new(9.1, 0.28, 4.44), baseCF * CFrame.new(0, 3.38, 0.04), Color3.fromRGB(56, 66, 78), Enum.Material.Metal)
	makePart(model, "DeckFrontBevel", Vector3.new(8.8, 0.2, 0.12), baseCF * CFrame.new(0, 3.38, -2.24), STEEL, Enum.Material.Metal, nil, false)
	makePart(model, "GantryBeam", Vector3.new(8.3, 0.32, 0.44), baseCF * CFrame.new(0, 7.88, 1.86), TITANIUM, Enum.Material.Metal)
	makePart(model, "RearBulkhead", Vector3.new(7.44, 4.2, 0.14), baseCF * CFrame.new(0, 5.62, 1.97), GUNMETAL, Enum.Material.DiamondPlate)
	return plinth, desk
end

local function buildTanksAndManifold(model: Model, baseCF: CFrame)
	for _, spec in TANKS do
		local x, z = spec.X, 1.02
		makePart(model, spec.Name .. "_BotRing", Vector3.new(0.32, 1.54, 1.54), baseCF * CFrame.new(x, 3.68, z) * CYL_UP, STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
		makePart(model, spec.Name .. "_Glass", Vector3.new(3.2, 1.36, 1.36), baseCF * CFrame.new(x, 5.44, z) * CYL_UP, GLASS_TINT, Enum.Material.Glass, Enum.PartType.Cylinder, true, 0.52)
		local core = makePart(model, spec.Name .. "_Core", Vector3.new(2.86, 0.88, 0.88), baseCF * CFrame.new(x, 5.44, z) * CYL_UP, spec.Color, Enum.Material.Neon, Enum.PartType.Cylinder, false)
		addBubbleEmitter(core, spec.Color, 7, -1.2)
		makePart(model, spec.Name .. "_TopRing", Vector3.new(0.32, 1.54, 1.54), baseCF * CFrame.new(x, 7.2, z) * CYL_UP, STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
		makePipe(model, spec.Name .. "_Riser", baseCF, Vector3.new(x, 7.36, z), Vector3.new(x, 7.9, z), 0.24)
		makeJoint(model, spec.Name .. "_Elbow", baseCF, Vector3.new(x, 7.9, z), 0.36)
	end
	makePipe(model, "ManifoldCross", baseCF, Vector3.new(-2.45, 7.9, 1.02), Vector3.new(2.45, 7.9, 1.02), 0.26)
	makePipe(model, "ManifoldForward", baseCF, Vector3.new(0, 7.9, 1.02), Vector3.new(0, 7.9, -0.58), 0.26)
	makeJoint(model, "ManifoldDropElbow", baseCF, Vector3.new(0, 7.9, -0.58), 0.36)
	makePipe(model, "ManifoldDrop", baseCF, Vector3.new(0, 7.9, -0.58), Vector3.new(0, 5.8, -0.58), 0.26)
	for _, sx in { -1, 1 } do
		local knee = Vector3.new(sx * 1.55, 7.35, 0.18)
		makePipe(model, "FeedPipeUpper", baseCF, Vector3.new(sx * 2.45, 7.9, 1.02), knee, 0.2)
		makeJoint(model, "FeedKnee", baseCF, knee, 0.3)
		makePipe(model, "FeedPipeLower", baseCF, knee, Vector3.new(sx * 0.56, 5.8, -0.58), 0.2)
	end
end

local function buildMixingCoreAndCradle(model: Model, baseCF: CFrame)
	local z = -0.58
	makePart(model, "ChamberBaseFlange", Vector3.new(0.32, 1.86, 1.86), baseCF * CFrame.new(0, 3.68, z) * CYL_UP, STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
	makePart(model, "MixingVatGlass", Vector3.new(1.72, 1.62, 1.62), baseCF * CFrame.new(0, 4.7, z) * CYL_UP, GLASS_TINT, Enum.Material.Glass, Enum.PartType.Cylinder, true, 0.46)
	makePart(model, "ChamberTopFlange", Vector3.new(0.32, 1.86, 1.86), baseCF * CFrame.new(0, 5.72, z) * CYL_UP, STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, deg in { -55, 55, 180 } do
		local rad = math.rad(deg)
		makePart(model, "ChamberStrut", Vector3.new(0.12, 1.72, 0.12), baseCF * CFrame.new(math.sin(rad) * 0.86, 4.7, z - math.cos(rad) * 0.86), STEEL, Enum.Material.Metal, nil, false)
	end
	local liquid = makePart(model, "MixingVatLiquid", Vector3.new(1.44, 1.14, 1.14), baseCF * CFrame.new(0, 4.7, z) * CYL_UP, ACCENT_CYAN, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Brightness, light.Range, light.Shadows, light.Parent = "VatGlow", ACCENT_CYAN, 1.6, 14, false, liquid
	local bubbles, att = addBubbleEmitter(liquid, ACCENT_CYAN, 9, -0.55); bubbles.Name = "VatBubbles"
	local burst = Instance.new("ParticleEmitter")
	burst.Name, burst.Rate, burst.LightEmission, burst.Drag = "MixSurgeBurst", 0, 1, 4
	burst.Color = ColorSequence.new(ACCENT_CYAN, Color3.fromRGB(240, 252, 255))
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.5, 0.28), NumberSequenceKeypoint.new(1, 0.04) })
	burst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
	burst.Lifetime, burst.Speed, burst.SpreadAngle, burst.EmissionDirection, burst.Parent = NumberRange.new(0.35, 0.72), NumberRange.new(3.2, 6.8), Vector2.new(55, 55), Enum.NormalId.Top, att

	makePart(model, "SyringeCradleTray", Vector3.new(2.16, 0.18, 0.72), baseCF * CFrame.new(0, 3.61, -1.68), CHROME, Enum.Material.Metal, nil, false)
	glowStripRef = makePart(model, "SyringeGlowStrip", Vector3.new(1.84, 0.1, 0.06), baseCF * CFrame.new(0, 3.61, -2.07), ACCENT_CYAN, Enum.Material.Neon, nil, false)
	for _, sx in { -0.64, 0.64 } do makePart(model, "SyringeYoke", Vector3.new(0.14, 0.28, 0.42), baseCF * CFrame.new(sx, 3.84, -1.68), CHROME, Enum.Material.Metal, nil, false) end
	makePart(model, "SyringeBarrel", Vector3.new(1.12, 0.24, 0.24), baseCF * CFrame.new(0, 3.98, -1.68), GLASS_TINT, Enum.Material.Glass, Enum.PartType.Cylinder, false, 0.42)
	syringeLiquid = makePart(model, "SyringeLiquid", Vector3.new(0.76, 0.16, 0.16), baseCF * CFrame.new(0, 3.98, -1.68), ACCENT_CYAN, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(model, "SyringePlunger", Vector3.new(0.4, 0.07, 0.07), baseCF * CFrame.new(-0.76, 3.98, -1.68), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(model, "SyringeThumbCap", Vector3.new(0.07, 0.24, 0.24), baseCF * CFrame.new(-0.98, 3.98, -1.68), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(model, "SyringeNeedle", Vector3.new(0.42, 0.05, 0.05), baseCF * CFrame.new(0.76, 3.98, -1.68), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	vatLiquid, vatLight, vatBubbles, surgeBurst = liquid, light, bubbles, burst
end

local function buildTelemetryAndVials(model: Model, baseCF: CFrame)
	makePart(model, "MonitorStand", Vector3.new(0.48, 0.56, 0.44), baseCF * CFrame.new(-2.85, 3.8, -0.94), STEEL, Enum.Material.Metal, nil, false)
	local screenCF = baseCF * CFrame.new(-2.85, 4.54, -1.06) * CFrame.Angles(0, math.rad(-14), 0) * CFrame.Angles(math.rad(20), 0, 0)
	makePart(model, "TelemetryHousing", Vector3.new(2.96, 1.58, 0.26), screenCF, TITANIUM, Enum.Material.Metal, nil, false)
	local screen = makePart(model, "TelemetryScreen", Vector3.new(2.64, 1.26, 0.06), screenCF * CFrame.new(0, 0, -0.16), Color3.fromRGB(8, 16, 24), Enum.Material.Glass, nil, false)
	for _, dy in { -0.72, 0.72 } do makePart(model, "MonitorBezel", Vector3.new(2.96, 0.14, 0.08), screenCF * CFrame.new(0, dy, -0.18), STEEL, Enum.Material.Metal, nil, false) end
	for _, dx in { -1.41, 1.41 } do makePart(model, "MonitorBezel", Vector3.new(0.14, 1.3, 0.08), screenCF * CFrame.new(dx, 0, -0.18), STEEL, Enum.Material.Metal, nil, false) end
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.ClipsDescendants, gui.Parent = "TelemetryGui", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 90, 0, true, screen
	local frame = Instance.new("Frame"); frame.Size, frame.BackgroundColor3, frame.BorderSizePixel, frame.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(7, 16, 24), 0, gui
	local stroke = Instance.new("UIStroke"); stroke.Color, stroke.Thickness, stroke.Parent = ACCENT_CYAN, 2, frame
	makeLabel(frame, "SERUM ALCHEMY SYNTHESIZER", UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0.34, 0), Enum.Font.GothamBlack, Color3.fromRGB(115, 255, 215))
	statusLabelRef = makeLabel(frame, string.format("READY · %d FORMULAS", #AlchemyCatalog.Recipes), UDim2.new(0, 8, 0.42, 0), UDim2.new(1, -16, 0.3, 0), Enum.Font.GothamBold, Color3.fromRGB(220, 240, 252))
	makeLabel(frame, "EMERALD · CRYO · PLASMA  [ONLINE]", UDim2.new(0, 8, 0.77, 0), UDim2.new(1, -16, 0.17, 0), Enum.Font.Code, Color3.fromRGB(95, 195, 185))

	local rackCF = baseCF * CFrame.new(2.85, 3.52, -1.06) * CFrame.Angles(0, math.rad(14), 0)
	makePart(model, "VialRackLow", Vector3.new(2.36, 0.32, 0.62), rackCF * CFrame.new(0, 0.16, -0.32), STEEL, Enum.Material.Metal, nil, false)
	makePart(model, "VialRackHigh", Vector3.new(2.36, 0.64, 0.62), rackCF * CFrame.new(0, 0.32, 0.3), STEEL, Enum.Material.Metal, nil, false)
	for _, sx in { -1.24, 1.24 } do makePart(model, "VialRackCheek", Vector3.new(0.12, 0.68, 1.26), rackCF * CFrame.new(sx, 0.34, -0.01), TITANIUM, Enum.Material.Metal, nil, false) end
	for i = 1, 6 do
		local id = AlchemyCatalog.SerumOrder[i]; local def = if id then AlchemyCatalog.Serums[id] else nil
		if def then
			local row, col = if i <= 3 then 0 else 1, (i - 1) % 3
			local vx, vy, vz = -0.74 + col * 0.74, if row == 0 then 0.62 else 0.94, if row == 0 then -0.32 else 0.3
			makePart(model, "ReagentGlass_" .. id, Vector3.new(0.6, 0.28, 0.28), rackCF * CFrame.new(vx, vy, vz) * CYL_UP, GLASS_TINT, Enum.Material.Glass, Enum.PartType.Cylinder, false, 0.45)
			makePart(model, "ReagentCore_" .. id, Vector3.new(0.46, 0.17, 0.17), rackCF * CFrame.new(vx, vy - 0.02, vz) * CYL_UP, def.Color, Enum.Material.Neon, Enum.PartType.Cylinder, false)
			makePart(model, "ReagentCap_" .. id, Vector3.new(0.1, 0.24, 0.24), rackCF * CFrame.new(vx, vy + 0.35, vz) * CYL_UP, RUBBER, Enum.Material.Metal, Enum.PartType.Cylinder, false)
		end
	end
end

function MixerStationBuilder.Build(): (Model, ProximityPrompt)
	if stationModel and stationModel.Parent and promptRef then return stationModel, promptRef end
	local existingFolder = workspace:FindFirstChild("AlchemyStations")
	local rootFolder: Folder = if existingFolder and existingFolder:IsA("Folder") then existingFolder else Instance.new("Folder")
	if not rootFolder.Parent then rootFolder.Name, rootFolder.Parent = "AlchemyStations", workspace end
	local existing = rootFolder:FindFirstChild("SerumMixerStation"); if existing then existing:Destroy() end
	local pos = WorldAnchors.Alchemy.MixerStationPos
	local baseCF = CFrame.lookAt(pos, Vector3.new(0, pos.Y, -46))
	local model = Instance.new("Model"); model.Name = "SerumMixerStation"
	local plinth, desk = buildChassis(model, baseCF)
	buildTanksAndManifold(model, baseCF); buildMixingCoreAndCradle(model, baseCF); buildTelemetryAndVials(model, baseCF)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ObjectText, prompt.ActionText = "OpenMixerPrompt", "Serum Mixer", "Open Serum Mixer [L]"
	prompt.KeyboardKeyCode, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Enum.KeyCode.F, 0, 12, false
	prompt:SetAttribute("StationKind", "SerumMixer"); prompt.Parent = desk
	model.PrimaryPart = plinth; model:SetAttribute("StationKind", "SerumMixer"); model.Parent = rootFolder
	stationModel, promptRef = model, prompt
	return model, prompt
end

function MixerStationBuilder.FlashVat(color: Color3)
	for _, p in { vatLiquid, syringeLiquid, glowStripRef } do if p and p.Parent then p.Color = color end end
	if vatLight and vatLight.Parent then
		if activeLightTween then activeLightTween:Cancel() end
		vatLight.Color, vatLight.Brightness, vatLight.Range = color, 4.2, 22
		activeLightTween = TweenService:Create(vatLight, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 1.6, Range = 14 })
		activeLightTween:Play()
	end
	if vatBubbles and vatBubbles.Parent then vatBubbles.Color = ColorSequence.new(color, Color3.fromRGB(240, 255, 252)); vatBubbles:Emit(10) end
	if surgeBurst and surgeBurst.Parent then surgeBurst.Color = ColorSequence.new(color, Color3.fromRGB(245, 252, 255)); surgeBurst:Emit(14) end
	if vatLiquid and vatLiquid.Parent then
		local sfx = Instance.new("Sound")
		sfx.Name, sfx.SoundId, sfx.Volume, sfx.PlaybackSpeed = "MixSynthChime", SYNTH_SFX_ID, 0.45, 0.85
		sfx.RollOffMode, sfx.RollOffMinDistance, sfx.RollOffMaxDistance, sfx.Parent = Enum.RollOffMode.InverseTapered, 8, 55, vatLiquid
		sfx:Play(); TweenService:Create(sfx, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { PlaybackSpeed = 1.55 }):Play()
		Debris:AddItem(sfx, 1.4)
	end
	if statusLabelRef and statusLabelRef.Parent then
		flashToken += 1; local myToken = flashToken
		statusLabelRef.Text, statusLabelRef.TextColor3 = "SYNTHESIZING · MUTAGEN ACTIVE", color:Lerp(Color3.new(1, 1, 1), 0.35)
		task.delay(1.8, function()
			if flashToken == myToken and statusLabelRef and statusLabelRef.Parent then
				statusLabelRef.Text, statusLabelRef.TextColor3 = string.format("READY · %d FORMULAS", #AlchemyCatalog.Recipes), Color3.fromRGB(220, 240, 252)
			end
		end)
	end
end

MixerStationBuilder.PlayMixFx = MixerStationBuilder.FlashVat
return MixerStationBuilder
