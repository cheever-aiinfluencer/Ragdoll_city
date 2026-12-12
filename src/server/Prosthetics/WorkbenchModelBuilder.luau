--!strict
-- Builds the gunmetal surgical cybernetics gantry, articulated welding arm, holographic blueprint screen, and servo tray.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)

local WorkbenchModelBuilder = {}

local GUNMETAL, STEEL, CHROME = Color3.fromRGB(36, 42, 50), Color3.fromRGB(92, 102, 116), Color3.fromRGB(168, 178, 190)
local BED_DARK, CYAN, AMBER = Color3.fromRGB(24, 29, 36), Color3.fromRGB(72, 232, 255), Color3.fromRGB(255, 172, 58)
local lastWeldTipPos: Vector3? = nil

local function makePart(
	parent: Instance, name: string, size: Vector3, cf: CFrame, col: Color3,
	mat: Enum.Material, trans: number?, canCollide: boolean?, shape: Enum.PartType?, refl: number?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, col, mat
	p.Transparency, p.Anchored = trans or 0, true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	if refl then p.Reflectance = refl end
	p.Parent = parent
	return p
end

local function makeSegment(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, col: Color3, mat: Enum.Material, canCollide: boolean?): Part
	local len = math.max((b - a).Magnitude, 0.1)
	return makePart(parent, name, Vector3.new(thick, thick, len), CFrame.lookAt((a + b) * 0.5, b), col, mat, 0, canCollide)
end

local function addLabelGui(part: BasePart, face: Enum.NormalId, text: string, bg: Color3, fg: Color3, padPx: number)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Parent = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 90, 0, part
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundColor3, lbl.BorderSizePixel = UDim2.fromScale(1, 1), bg, 0
	lbl.Font, lbl.Text, lbl.TextColor3, lbl.TextScaled, lbl.Parent = Enum.Font.GothamBlack, text, fg, true, gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom, pad.Parent = UDim.new(0, padPx), UDim.new(0, padPx), UDim.new(0, 6), UDim.new(0, 6), lbl
end

local function addHoloBlueprintGui(part: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Parent = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 90, 0, part
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BackgroundTransparency, bg.BorderSizePixel, bg.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(10, 34, 48), 0.24, 0, gui
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = CYAN, 3, bg

	local title = Instance.new("TextLabel")
	title.Size, title.Position, title.BackgroundTransparency = UDim2.fromScale(0.92, 0.24), UDim2.fromScale(0.04, 0.05), 1
	title.Font, title.TextScaled, title.TextColor3, title.Text, title.Parent = Enum.Font.GothamBlack, true, CYAN, "CYBERNETICS BAY · BOLT-ON READY", bg
	local div = Instance.new("Frame")
	div.Size, div.Position, div.BackgroundColor3, div.BorderSizePixel, div.Parent = UDim2.fromScale(0.92, 0.02), UDim2.fromScale(0.04, 0.31), CYAN, 0, bg

	for i, txt in { "TORSO SERVO · SYNC", "ARM ACTUATOR · ARMED", "LEG PISTON · READY", "NEURAL LINK · 99.8%" } do
		local row = Instance.new("TextLabel")
		row.Size, row.Position, row.BackgroundTransparency = UDim2.fromScale(0.56, 0.13), UDim2.fromScale(0.05, 0.36 + (i - 1) * 0.15), 1
		row.Font, row.TextScaled, row.TextXAlignment = Enum.Font.Code, true, Enum.TextXAlignment.Left
		row.TextColor3, row.Text, row.Parent = Color3.fromRGB(190, 244, 255), txt, bg
		local bar = Instance.new("Frame")
		bar.Size, bar.Position = UDim2.fromScale(0.28 - (i % 2) * 0.05, 0.08), UDim2.fromScale(0.66, 0.385 + (i - 1) * 0.15)
		bar.BackgroundColor3, bar.BorderSizePixel, bar.Parent = if i == 4 then AMBER else CYAN, 0, bg
	end
end

local function buildChassisAndBed(bench: Model, base: CFrame): Part
	-- Brushed-steel chassis + dark ribbed magnetic surgical bed (>= 0.16 stud layer separation, zero Z-fighting)
	local pad = makePart(bench, "OperatingPad", Vector3.new(4.6, 0.44, 5.0), base * CFrame.new(0, 0.22, 0), STEEL, Enum.Material.Metal)
	makePart(bench, "MagneticBed", Vector3.new(3.9, 0.20, 4.5), base * CFrame.new(0, 0.54, 0), BED_DARK, Enum.Material.DiamondPlate)
	for i, rz in { -1.8, -0.9, 0.0, 0.9, 1.8 } do
		makePart(bench, "BedRib_" .. i, Vector3.new(3.3, 0.16, 0.18), base * CFrame.new(0, 0.72, rz), GUNMETAL, Enum.Material.Metal, 0, false)
	end
	for _, sx in { -1.78, 1.78 } do
		makePart(bench, "PadRail" .. (if sx < 0 then "W" else "E"), Vector3.new(0.14, 0.18, 4.2), base * CFrame.new(sx, 0.73, 0), CYAN, Enum.Material.Neon, 0, false)
	end
	for i, mark in { { z = -1.35, w = 1.2 }, { z = -0.45, w = 2.4 }, { z = 0.45, w = 1.7 }, { z = 1.35, w = 2.0 } } do
		makePart(bench, "AlignStrip_" .. i, Vector3.new(mark.w, 0.16, 0.10), base * CFrame.new(0, 0.72, mark.z), CYAN, Enum.Material.Neon, 0, false)
	end
	for _, sx in { -2.16, 2.16 } do
		makePart(bench, "ChassisGuard", Vector3.new(0.24, 0.30, 4.4), base * CFrame.new(sx, 0.59, 0), GUNMETAL, Enum.Material.Metal)
	end
	-- 4 angled floor stabilizer struts seated outside chassis (west edge at X-2.94 cleanly clears ZeroGPost at X-3.10)
	for i, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local foot = base:PointToWorldSpace(Vector3.new(c[1] * 2.62, 0.12, c[2] * 2.40))
		makePart(bench, "StabilizerFoot_" .. i, Vector3.new(0.64, 0.24, 0.64), CFrame.new(foot), GUNMETAL, Enum.Material.Metal)
		local topPt = base:PointToWorldSpace(Vector3.new(c[1] * 2.08, 0.56, c[2] * 1.98))
		makeSegment(bench, "StabilizerStrut_" .. i, foot + Vector3.new(0, 0.08, 0), topPt, 0.28, STEEL, Enum.Material.Metal)
	end
	return pad
end

local function buildGantryAndWeldingArm(bench: Model, base: CFrame): Vector3
	for _, sx in { -2.68, 2.68 } do
		local tag = if sx < 0 then "W" else "E"
		makePart(bench, "ArchBase" .. tag, Vector3.new(0.76, 1.0, 1.25), base * CFrame.new(sx, 0.50, -0.3), GUNMETAL, Enum.Material.Metal)
		makePart(bench, "ArchPillar" .. tag, Vector3.new(0.74, 7.3, 0.92), base * CFrame.new(sx, 4.65, -0.3), GUNMETAL, Enum.Material.Metal)
		local px = sx * 0.78
		makePart(bench, "GantryPiston" .. tag, Vector3.new(6.2, 0.22, 0.22), base * CFrame.new(px, 4.6, -0.3) * CFrame.Angles(0, 0, math.rad(90)), CHROME, Enum.Material.Metal, 0, false, Enum.PartType.Cylinder, 0.28)
		makePart(bench, "PistonMountB" .. tag, Vector3.new(0.46, 0.26, 0.42), base * CFrame.new(px, 1.45, -0.3), STEEL, Enum.Material.Metal, 0, false)
		makePart(bench, "PistonMountT" .. tag, Vector3.new(0.46, 0.26, 0.42), base * CFrame.new(px, 7.75, -0.3), STEEL, Enum.Material.Metal, 0, false)
		makePart(bench, "PillarStrip" .. tag, Vector3.new(0.14, 5.4, 0.14), base * CFrame.new(sx, 4.6, 0.23), CYAN, Enum.Material.Neon, 0, false)
	end
	makePart(bench, "ArchBeam", Vector3.new(6.3, 0.86, 1.24), base * CFrame.new(0, 8.35, -0.3), GUNMETAL, Enum.Material.Metal)
	makePart(bench, "ArchSpine", Vector3.new(5.6, 0.28, 0.72), base * CFrame.new(0, 8.92, -0.3), STEEL, Enum.Material.Metal)
	local beam = makePart(bench, "XRayBeam", Vector3.new(4.1, 6.4, 0.16), base * CFrame.new(0, 4.2, -0.3), CYAN, Enum.Material.Neon, 0.84, false)
	beam.CastShadow = false
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = CYAN, 1.35, 18, false, beam

	-- Articulated overhead robotic welding arm (Z-axial servo joints -> upper boom -> cyan servo elbow -> laser head)
	local zRot = CFrame.Angles(0, math.rad(90), 0)
	local pShoulder = base:PointToWorldSpace(Vector3.new(1.94, 7.85, -0.52))
	local pElbow = base:PointToWorldSpace(Vector3.new(1.04, 6.95, -0.14))
	local pWrist = base:PointToWorldSpace(Vector3.new(0.0, 6.42, 0.0))
	makePart(bench, "WeldShoulder", Vector3.new(0.76, 0.76, 0.76), CFrame.new(pShoulder) * zRot, GUNMETAL, Enum.Material.Metal, 0, false, Enum.PartType.Cylinder)
	makeSegment(bench, "WeldBoomUpper", pShoulder, pElbow, 0.34, GUNMETAL, Enum.Material.Metal, false)
	makeSegment(bench, "WeldActuator", pShoulder + Vector3.new(0, 0.28, 0), pElbow + Vector3.new(0, 0.24, 0), 0.14, CHROME, Enum.Material.Metal, false)
	makePart(bench, "WeldElbowCore", Vector3.new(0.58, 0.66, 0.66), CFrame.new(pElbow) * zRot, GUNMETAL, Enum.Material.Metal, 0, false, Enum.PartType.Cylinder)
	makePart(bench, "WeldElbowGlow", Vector3.new(0.68, 0.44, 0.44), CFrame.new(pElbow) * zRot, CYAN, Enum.Material.Neon, 0, false, Enum.PartType.Cylinder)
	makeSegment(bench, "WeldBoomLower", pElbow, pWrist, 0.28, STEEL, Enum.Material.Metal, false)

	makePart(bench, "WeldHeadBody", Vector3.new(0.58, 0.68, 0.58), CFrame.new(pWrist + Vector3.new(0, -0.18, 0)), GUNMETAL, Enum.Material.Metal, 0, false)
	for _, fx in { -0.34, 0.34 } do
		makePart(bench, "WeldFin", Vector3.new(0.12, 0.50, 0.28), CFrame.new(pWrist + Vector3.new(fx, -0.30, 0)) * CFrame.Angles(0, 0, math.rad(if fx < 0 then 16 else -16)), STEEL, Enum.Material.Metal, 0, false)
	end
	makePart(bench, "WeldNozzleCollar", Vector3.new(0.36, 0.34, 0.36), CFrame.new(pWrist + Vector3.new(0, -0.62, 0)) * CFrame.Angles(0, 0, math.rad(90)), CHROME, Enum.Material.Metal, 0, false, Enum.PartType.Cylinder, 0.25)
	local tipPos = pWrist + Vector3.new(0, -0.82, 0)
	makePart(bench, "WeldLaserLens", Vector3.new(0.24, 0.18, 0.24), CFrame.new(tipPos), CYAN, Enum.Material.Neon, 0, false)
	local sight = makePart(bench, "WeldLaserSight", Vector3.new(0.06, 4.6, 0.06), CFrame.new(tipPos + Vector3.new(0, -2.35, 0)), CYAN, Enum.Material.Neon, 0.70, false)
	sight.CastShadow = false

	local header = makePart(bench, "WorkbenchHeader", Vector3.new(6.4, 1.35, 0.55), base * CFrame.new(0, 9.75, -0.3), GUNMETAL, Enum.Material.Metal)
	addLabelGui(header, Enum.NormalId.Back, "CYBERNETIC WORKBENCH", Color3.fromRGB(12, 22, 34), CYAN, 12)
	addLabelGui(header, Enum.NormalId.Front, "CYBERNETIC WORKBENCH", Color3.fromRGB(12, 22, 34), CYAN, 12)
	return tipPos
end

local function buildHoloAndServoTray(bench: Model, base: CFrame): Part
	-- Side gantry arm + glowing cyan holographic blueprint screen
	local armRoot = base:PointToWorldSpace(Vector3.new(2.68, 4.65, 0.1))
	local screenPos = base:PointToWorldSpace(Vector3.new(4.15, 4.72, 1.35))
	makeSegment(bench, "HoloArm", armRoot, screenPos + Vector3.new(-0.9, 0, -0.35), 0.24, STEEL, Enum.Material.Metal, false)
	local holoCF = CFrame.new(screenPos) * CFrame.Angles(0, math.rad(-24), 0)
	makePart(bench, "HoloFrameTop", Vector3.new(3.48, 0.16, 0.22), holoCF * CFrame.new(0, 1.08, 0), GUNMETAL, Enum.Material.Metal, 0, false)
	makePart(bench, "HoloFrameBot", Vector3.new(3.48, 0.16, 0.22), holoCF * CFrame.new(0, -1.08, 0), GUNMETAL, Enum.Material.Metal, 0, false)
	for _, ex in { -1.69, 1.69 } do
		makePart(bench, "HoloEdge", Vector3.new(0.08, 2.0, 0.14), holoCF * CFrame.new(ex, 0, 0), CYAN, Enum.Material.Neon, 0, false)
	end
	local screen = makePart(bench, "HoloBlueprintScreen", Vector3.new(3.3, 1.98, 0.12), holoCF, Color3.fromRGB(22, 92, 122), Enum.Material.Glass, 0.22, false)
	screen.CastShadow = false
	addHoloBlueprintGui(screen, Enum.NormalId.Back)
	addHoloBlueprintGui(screen, Enum.NormalId.Front)

	-- Chrome side servo tray with raised rim holding spare gleaming prosthetic pistons & articulated claw
	local trayCF = base * CFrame.new(3.98, 2.75, 0.25)
	makePart(bench, "TrayPost", Vector3.new(0.28, 2.75, 0.28), base * CFrame.new(3.98, 1.375, 0.25), GUNMETAL, Enum.Material.Metal)
	makePart(bench, "ServoTray", Vector3.new(1.75, 0.16, 2.45), trayCF, CHROME, Enum.Material.Metal, 0, true, nil, 0.25)
	for _, rz in { -1.18, 1.18 } do
		makePart(bench, "TrayRim", Vector3.new(1.75, 0.12, 0.09), trayCF * CFrame.new(0, 0.14, rz), STEEL, Enum.Material.Metal, 0, false)
	end
	for i, pz in { -0.72, -0.22 } do
		makePart(bench, "SparePiston_" .. i, Vector3.new(1.15, 0.24, 0.24), trayCF * CFrame.new(0, 0.22, pz), CHROME, Enum.Material.Metal, 0, false, Enum.PartType.Cylinder, 0.3)
		makePart(bench, "PistonCollar_" .. i, Vector3.new(0.28, 0.30, 0.30), trayCF * CFrame.new(-0.18, 0.22, pz), GUNMETAL, Enum.Material.Metal, 0, false, Enum.PartType.Cylinder)
		makePart(bench, "PistonBand_" .. i, Vector3.new(0.10, 0.28, 0.28), trayCF * CFrame.new(0.25, 0.22, pz), CYAN, Enum.Material.Neon, 0, false, Enum.PartType.Cylinder)
	end
	local clawHub = trayCF * CFrame.new(-0.15, 0.26, 0.60)
	makePart(bench, "SpareClawHub", Vector3.new(0.42, 0.32, 0.42), clawHub, GUNMETAL, Enum.Material.Metal, 0, false)
	for i, ang in { -28, 0, 28 } do
		makePart(bench, "SpareClawFinger_" .. i, Vector3.new(0.62, 0.12, 0.14), clawHub * CFrame.Angles(0, math.rad(ang), 0) * CFrame.new(0.42, 0.04, 0), CHROME, Enum.Material.Metal, 0, false, nil, 0.3)
	end

	local console = makePart(bench, "ScannerConsole", Vector3.new(1.8, 3.2, 1.45), base * CFrame.new(2.85, 1.6, 3.1), GUNMETAL, Enum.Material.Metal)
	makePart(bench, "ConsoleTrim", Vector3.new(1.94, 0.22, 1.56), base * CFrame.new(2.85, 3.24, 3.1), STEEL, Enum.Material.Metal)
	local cScr = makePart(bench, "ConsoleScreen", Vector3.new(1.46, 0.98, 0.14), base * CFrame.new(2.85, 2.55, 3.86) * CFrame.Angles(math.rad(-14), 0, 0), BED_DARK, Enum.Material.SmoothPlastic, 0, false)
	addLabelGui(cScr, Enum.NormalId.Back, "BODY SCANNER\nPRESS [E] / [L]", Color3.fromRGB(10, 28, 40), CYAN, 8)
	return console
end

function WorkbenchModelBuilder.PlayWeldFX(worldPos: Vector3?)
	local fxPos = worldPos or lastWeldTipPos
	if not fxPos then return end
	local host = Instance.new("Part")
	host.Name, host.Size, host.CFrame = "WeldSparkBurst", Vector3.new(0.2, 0.2, 0.2), CFrame.new(fxPos)
	host.Transparency, host.Anchored, host.CanCollide, host.CastShadow, host.Parent = 1, true, false, false, workspace
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate, sparks.LightEmission = 0, 1
	sparks.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, CYAN), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 240, 200)), ColorSequenceKeypoint.new(1, AMBER) })
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0.04) })
	sparks.Lifetime, sparks.Speed = NumberRange.new(0.25, 0.55), NumberRange.new(10, 22)
	sparks.SpreadAngle, sparks.Drag, sparks.Acceleration, sparks.Parent = Vector2.new(65, 65), 3, Vector3.new(0, -28, 0), host
	local flash = Instance.new("PointLight")
	flash.Color, flash.Brightness, flash.Range, flash.Shadows, flash.Parent = AMBER, 2.2, 14, false, host
	sparks:Emit(14)
	Debris:AddItem(host, 0.70)
end

function WorkbenchModelBuilder.Build(onPromptTriggered: (player: Player) -> ()): Model
	local stations = workspace:FindFirstChild("AlchemyStations")
	if not stations or not stations:IsA("Folder") then
		stations = Instance.new("Folder")
		stations.Name, stations.Parent = "AlchemyStations", workspace
	end
	local old = stations:FindFirstChild("ProstheticsWorkbench")
	if old then old:Destroy() end

	local bench = Instance.new("Model")
	bench.Name, bench.Parent = "ProstheticsWorkbench", stations

	local base = CFrame.new(WorldAnchors.Alchemy.ProstheticsBenchPos)
	local pad = buildChassisAndBed(bench, base)
	local tipPos = buildGantryAndWeldingArm(bench, base)
	lastWeldTipPos = tipPos
	local console = buildHoloAndServoTray(bench, base)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Body Scan & Prosthetics [L]", "Cybernetic Workbench"
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = 0, 12, false, console
	prompt.Triggered:Connect(function(player: Player)
		WorkbenchModelBuilder.PlayWeldFX(tipPos)
		onPromptTriggered(player)
	end)
	bench.PrimaryPart = pad
	return bench
end

return WorkbenchModelBuilder
