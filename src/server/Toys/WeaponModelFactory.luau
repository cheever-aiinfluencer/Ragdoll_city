--!strict
-- Builds & welds sleek multi-part 3D handheld weapon models for all 21 catalog toys.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ServerRoot = (script.Parent :: Instance).Parent :: Instance
local WorldFolder = ServerRoot:WaitForChild("World")
local CustomAssetLoader = require(WorldFolder:WaitForChild("CustomAssetLoader") :: ModuleScript)
CustomAssetLoader.EnsureFolders()

local WeaponModelFactory = {}

type PartSpec = { p: Vector3, s: Vector3, c: Color3, m: Enum.Material?, sh: Enum.PartType?, r: Vector3?, tag: string? }
type AnimEntry = { Model: Model, BlinkPart: BasePart?, BlinkLight: PointLight?, SpinWeld: Weld?, SpinBase: CFrame?, Phase: number }

local MODEL_NAME = "EquippedWeaponModel"
local C, V = Color3.fromRGB, Vector3.new
local MM, MW, MN, MF, MG, MI = Enum.Material.Metal, Enum.Material.Wood, Enum.Material.Neon, Enum.Material.Fabric, Enum.Material.Glass, Enum.Material.Ice
local SC, SB = Enum.PartType.Cylinder, Enum.PartType.Ball
local function P(p: Vector3, s: Vector3, c: Color3, m: Enum.Material?, sh: Enum.PartType?, r: Vector3?, tag: string?): PartSpec
	return { p = p, s = s, c = c, m = m, sh = sh, r = r, tag = tag }
end

local BLUEPRINTS: { [string]: { PartSpec } } = {
	BaseballBat = {
		P(V(0, 0.15, 0), V(0.85, 0.2, 0.2), C(36, 36, 40), MF, SC, V(0, 0, 90)),
		P(V(0, 1.0, -0.32), V(1.1, 0.23, 0.23), C(196, 152, 92), MW, SC, V(-20, 0, 90)),
		P(V(0, 2.05, -0.7), V(1.35, 0.36, 0.36), C(214, 218, 226), MM, SC, V(-20, 0, 90)),
		P(V(0, 2.7, -0.94), V(0.36, 0.36, 0.36), C(214, 218, 226), MM, SB),
		P(V(0, 1.48, -0.49), V(0.14, 0.3, 0.3), C(235, 178, 46), MM, SC, V(-20, 0, 90)) },
	Crowbar = {
		P(V(0, 0.1, 0), V(0.75, 0.2, 0.2), C(34, 34, 38), MF, SC, V(0, 0, 90)),
		P(V(0, 1.15, -0.36), V(0.16, 1.8, 0.18), C(208, 44, 44), MM, nil, V(-18, 0, 0)),
		P(V(0, 2.08, -0.82), V(0.16, 0.55, 0.22), C(208, 44, 44), MM, nil, V(-72, 0, 0)),
		P(V(0, 2.04, -1.16), V(0.24, 0.08, 0.34), C(186, 192, 200), MM, nil, V(-25, 0, 0)),
		P(V(0, -0.35, 0.12), V(0.2, 0.32, 0.1), C(186, 192, 200), MM, nil, V(24, 0, 0)) },
	Sledgehammer = {
		P(V(0, 0.1, 0), V(0.85, 0.22, 0.22), C(36, 38, 42), MF, SC, V(0, 0, 90)),
		P(V(0, 1.4, -0.42), V(2.4, 0.2, 0.2), C(148, 156, 168), MM, SC, V(-18, 0, 90)),
		P(V(0, 2.38, -0.74), V(0.32, 0.22, 0.32), C(240, 188, 40), MM, nil, V(-18, 0, 0)),
		P(V(0, 2.66, -0.84), V(0.68, 0.62, 1.24), C(68, 74, 84), MM, nil, V(-18, 0, 0)),
		P(V(0, 2.66, -1.48), V(0.56, 0.52, 0.14), C(172, 178, 188), MM, nil, V(-18, 0, 0)),
		P(V(0, 2.66, -0.2), V(0.56, 0.52, 0.14), C(172, 178, 188), MM, nil, V(-18, 0, 0)) },
	Pistol9mm = {
		P(V(0, -0.08, 0.05), V(0.2, 0.64, 0.3), C(40, 44, 50), nil, nil, V(16, 0, 0)),
		P(V(0, 0.24, -0.34), V(0.22, 0.22, 1.05), C(54, 58, 66)),
		P(V(0, 0.38, -0.36), V(0.24, 0.24, 1.12), C(78, 84, 94), MM),
		P(V(0, 0.38, -0.94), V(0.14, 0.14, 0.14), C(155, 160, 170), MM, SC, V(0, 90, 0)),
		P(V(0, 0.52, -0.82), V(0.06, 0.06, 0.06), C(72, 255, 118), MN) },
	HeavyPistol45 = {
		P(V(0, -0.1, 0.06), V(0.24, 0.72, 0.34), C(108, 66, 40), MW, nil, V(14, 0, 0)),
		P(V(0, 0.26, -0.45), V(0.26, 0.26, 1.3), C(52, 56, 62), MM),
		P(V(0, 0.44, -0.5), V(0.3, 0.32, 1.44), C(206, 212, 222), MM),
		P(V(0, 0.44, -1.28), V(0.28, 0.22, 0.22), C(70, 76, 84), MM, SC, V(0, 90, 0)),
		P(V(0, 0.62, -1.08), V(0.07, 0.08, 0.1), C(255, 92, 54), MN) },
	Shotgun = {
		P(V(0, -0.05, 0.58), V(0.26, 0.44, 1.1), C(124, 78, 46), MW, nil, V(10, 0, 0)),
		P(V(0, 0.24, -0.22), V(0.3, 0.36, 1.05), C(54, 56, 62), MM),
		P(V(0, 0.36, -1.48), V(1.8, 0.16, 0.16), C(68, 72, 80), MM, SC, V(0, 90, 0)),
		P(V(0, 0.2, -1.3), V(1.45, 0.14, 0.14), C(88, 92, 100), MM, SC, V(0, 90, 0)),
		P(V(0, 0.18, -1.16), V(0.28, 0.26, 0.72), C(148, 94, 52), MW) },
	SubmachineGun = {
		P(V(0, -0.08, 0.08), V(0.22, 0.62, 0.28), C(42, 46, 52), nil, nil, V(14, 0, 0)),
		P(V(0, 0.28, -0.4), V(0.3, 0.38, 1.25), C(52, 56, 64), MM),
		P(V(0, -0.22, -0.68), V(0.18, 0.92, 0.22), C(36, 40, 46), MM, nil, V(-10, 0, 0)),
		P(V(0, 0.3, -1.2), V(0.55, 0.16, 0.16), C(82, 88, 96), MM, SC, V(0, 90, 0)),
		P(V(0, 0.54, -0.48), V(0.16, 0.16, 0.32), C(32, 36, 42)),
		P(V(0, 0.54, -0.62), V(0.08, 0.08, 0.06), C(255, 58, 58), MN) },
	RpgLauncher = {
		P(V(0, 0.34, -0.45), V(3.1, 0.42, 0.42), C(88, 108, 68), MM, SC, V(0, 90, 0)),
		P(V(0, 0.34, 1.15), V(0.45, 0.54, 0.54), C(62, 72, 52), MM, SC, V(0, 90, 0)),
		P(V(0, 0.34, -0.35), V(0.9, 0.48, 0.48), C(140, 92, 52), MW, SC, V(0, 90, 0)),
		P(V(0, -0.05, 0), V(0.2, 0.56, 0.24), C(44, 46, 50), nil, nil, V(12, 0, 0)),
		P(V(0, 0.34, -2.22), V(0.75, 0.62, 0.62), C(74, 96, 58), MM, SB),
		P(V(0, 0.34, -2.56), V(0.28, 0.28, 0.28), C(225, 62, 44), MM, SB) },
	FragGrenade = {
		P(V(0, 0.14, -0.08), V(0.56, 0.68, 0.56), C(76, 118, 68), MM, SB),
		P(V(0, 0.14, -0.08), V(0.12, 0.6, 0.6), C(46, 68, 42), MM, SC, V(0, 0, 90)),
		P(V(0, 0.5, -0.08), V(0.22, 0.24, 0.24), C(196, 166, 78), MM, SC, V(0, 0, 90)),
		P(V(0.24, 0.26, -0.08), V(0.08, 0.5, 0.16), C(196, 166, 78), MM, nil, V(0, 0, -18)),
		P(V(-0.18, 0.54, -0.08), V(0.18, 0.18, 0.06), C(210, 214, 220), MM) },
	StickyBomb = {
		P(V(0, 0.14, -0.14), V(0.68, 0.36, 0.92), C(46, 50, 58), MM),
		P(V(0, 0.14, -0.14), V(0.72, 0.38, 0.14), C(228, 178, 42)),
		P(V(0, 0.34, -0.14), V(0.42, 0.08, 0.52), C(28, 32, 36), MM),
		P(V(0.14, 0.4, -0.24), V(0.16, 0.12, 0.16), C(255, 42, 42), MN, SB, nil, "BlinkLed") },
	OilThrower = {
		P(V(0, 0.26, -0.32), V(1.3, 0.48, 0.48), C(42, 38, 48), MM, SC, V(0, 90, 0)),
		P(V(0, 0.58, -0.18), V(0.65, 0.38, 0.38), C(26, 20, 34), MG, SC, V(0, 0, 90)),
		P(V(0, 0.26, -1.24), V(0.62, 0.22, 0.22), C(172, 140, 68), MM, SC, V(0, 90, 0)),
		P(V(0, 0.26, -1.62), V(0.24, 0.46, 0.46), C(142, 114, 56), MM, SC, V(0, 90, 0)) },
	Flamethrower = {
		P(V(0, 0.3, -0.2), V(1.35, 0.52, 0.52), C(236, 98, 32), MM, SC, V(0, 90, 0)),
		P(V(-0.14, 0.3, -1.35), V(1.25, 0.14, 0.14), C(62, 66, 74), MM, SC, V(0, 90, 0)),
		P(V(0.14, 0.3, -1.35), V(1.25, 0.14, 0.14), C(62, 66, 74), MM, SC, V(0, 90, 0)),
		P(V(0, 0.3, -1.96), V(0.46, 0.26, 0.26), C(196, 152, 58), MM),
		P(V(0, 0.3, -2.18), V(0.22, 0.22, 0.22), C(255, 138, 32), MN, SB, nil, "GlowTip") },
	FreezeRay = {
		P(V(0, 0.28, -0.45), V(0.42, 0.44, 1.55), C(222, 232, 242), MM),
		P(V(0, 0.28, -0.95), V(0.14, 0.56, 0.56), C(88, 232, 255), MN, SC, V(0, 90, 0)),
		P(V(0, 0.28, -1.32), V(0.14, 0.52, 0.52), C(88, 232, 255), MN, SC, V(0, 90, 0)),
		P(V(0, 0.28, -1.68), V(0.14, 0.46, 0.46), C(88, 232, 255), MN, SC, V(0, 90, 0)),
		P(V(0, 0.28, -1.94), V(0.26, 0.62, 0.62), C(172, 242, 255), MI, SC, V(0, 90, 0), "GlowTip") },
	SizeRay = {
		P(V(0, 0.28, -0.4), V(0.42, 0.42, 1.4), C(224, 218, 236), MM),
		P(V(0, 0.52, -0.42), V(0.32, 0.26, 0.58), C(176, 86, 255), MN),
		P(V(0, 0.28, -1.28), V(0.14, 0.78, 0.78), C(168, 82, 255), MN, SC, V(0, 90, 0)),
		P(V(0, 0.28, -1.66), V(0.12, 0.52, 0.52), C(228, 132, 255), MN, SC, V(0, 90, 0), "GlowTip") },
	GravityGun = {
		P(V(0, 0.28, -0.42), V(0.54, 0.52, 1.42), C(234, 138, 34), MM),
		P(V(0, 0.28, -1.26), V(0.44, 0.44, 0.44), C(255, 198, 62), MN, SB, nil, "GlowTip"),
		P(V(0, 0.62, -1.48), V(0.14, 0.14, 0.72), C(62, 66, 74), MM, nil, V(-18, 0, 0)),
		P(V(-0.34, 0.12, -1.48), V(0.14, 0.14, 0.72), C(62, 66, 74), MM, nil, V(12, 16, 0)),
		P(V(0.34, 0.12, -1.48), V(0.14, 0.14, 0.72), C(62, 66, 74), MM, nil, V(12, -16, 0)) },
	VacuumCannon = {
		P(V(0, 0.3, -0.36), V(1.38, 0.66, 0.66), C(198, 206, 214), MM, SC, V(0, 90, 0)),
		P(V(0, 0.3, -1.3), V(0.6, 0.94, 0.94), C(54, 196, 166), MM, SC, V(0, 90, 0)),
		P(V(0, 0.3, -1.64), V(0.14, 1.06, 1.06), C(78, 246, 208), MN, SC, V(0, 90, 0), "GlowTip"),
		P(V(0, 0.72, -0.32), V(0.34, 0.28, 0.56), C(62, 70, 80), MM) },
	BlackHoleCannon = {
		P(V(0, 0.3, -0.45), V(0.58, 0.56, 1.56), C(24, 22, 32), MM),
		P(V(0, 0.3, -1.42), V(0.12, 0.92, 0.92), C(92, 42, 196), MN, SC, V(0, 90, 0)),
		P(V(0, 0.3, -1.42), V(0.46, 0.46, 0.46), C(164, 72, 255), MN, nil, nil, "SpinCore"),
		P(V(-0.36, 0.3, -1.36), V(0.12, 0.14, 0.78), C(36, 32, 48), MM),
		P(V(0.36, 0.3, -1.36), V(0.12, 0.14, 0.78), C(36, 32, 48), MM) },
	TetherRope = {
		P(V(0, 0.24, -0.34), V(0.32, 0.36, 1.12), C(242, 194, 42), MM),
		P(V(0, 0.32, -0.3), V(0.46, 0.38, 0.38), C(68, 226, 255), MN, SC),
		P(V(0, 0.24, -1.04), V(0.44, 0.12, 0.38), C(196, 202, 210), MM),
		P(V(0, -0.06, 0.04), V(0.22, 0.56, 0.26), C(38, 42, 48), nil, nil, V(14, 0, 0)) },
	Balloon = {
		P(V(0, 0.04, -0.08), V(0.42, 0.16, 0.16), C(172, 178, 186), MM, SC, V(0, 0, 90)),
		P(V(0, 0.54, -0.08), V(0.7, 0.06, 0.06), C(240, 244, 248), nil, SC, V(0, 0, 90)),
		P(V(0, 1.38, -0.08), V(1.05, 1.24, 1.05), C(68, 224, 255), nil, SB) },
	MiniRocket = {
		P(V(0, 0.22, -0.38), V(1.15, 0.36, 0.36), C(246, 102, 38), MM, SC, V(0, 90, 0)),
		P(V(0, 0.22, -0.38), V(0.2, 0.38, 0.38), C(245, 245, 248), nil, SC, V(0, 90, 0)),
		P(V(0, 0.22, -1.02), V(0.36, 0.36, 0.36), C(212, 218, 226), MM, SB),
		P(V(0, 0.42, 0.08), V(0.08, 0.32, 0.32), C(222, 56, 42), MM),
		P(V(0, 0.22, 0.22), V(0.18, 0.22, 0.22), C(255, 196, 56), MN, SC, V(0, 90, 0)) },
	Magnet = {
		P(V(0, 0.14, -0.12), V(0.86, 0.24, 0.24), C(88, 114, 168), MM),
		P(V(-0.32, 0.14, -0.58), V(0.22, 0.24, 0.78), C(226, 62, 62), MM),
		P(V(0.32, 0.14, -0.58), V(0.22, 0.24, 0.78), C(68, 148, 255), MM),
		P(V(-0.32, 0.14, -1.0), V(0.24, 0.26, 0.14), C(255, 96, 96), MN),
		P(V(0.32, 0.14, -1.0), V(0.24, 0.26, 0.14), C(102, 186, 255), MN) },
}

local animated: { [Player]: AnimEntry } = {}
local hbConn: RBXScriptConnection? = nil

local function ensureAnimLoop()
	if hbConn then return end
	hbConn = RunService.Heartbeat:Connect(function(dt: number)
		local anyActive = false
		for plr, e in animated do
			if not plr.Parent or not e.Model.Parent then
				animated[plr] = nil
			else
				anyActive = true; e.Phase += dt
				if e.BlinkPart then
					local lit = (math.floor(e.Phase * 3.0) % 2) == 0
					e.BlinkPart.Color = if lit then C(255, 42, 42) else C(92, 18, 18)
					e.BlinkPart.Material = if lit then MN else Enum.Material.SmoothPlastic
					if e.BlinkLight then e.BlinkLight.Enabled = lit end
				end
				if e.SpinWeld and e.SpinBase then
					e.SpinWeld.C0 = e.SpinBase * CFrame.Angles(e.Phase * 3.2, e.Phase * 4.8, 0)
				end
			end
		end
		if not anyActive and hbConn then hbConn:Disconnect(); hbConn = nil end
	end)
end

local function makePart(spec: PartSpec, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = spec.tag or "Part", spec.s, spec.c
	p.Material, p.Shape = spec.m or Enum.Material.SmoothPlastic, spec.sh or Enum.PartType.Block
	p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = false, true, false, false, false
	p.TopSurface, p.BottomSurface, p.CFrame, p.Parent = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, cf, parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = a, b, b
end

function WeaponModelFactory.ClearModel(player: Player)
	animated[player] = nil
	local existing = if player.Character then player.Character:FindFirstChild(MODEL_NAME) else nil
	if existing then existing:Destroy() end
end

function WeaponModelFactory.EquipModel(player: Player, toyId: string): Model?
	WeaponModelFactory.ClearModel(player)
	local char = player.Character
	local hand = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) else nil
	if not char or not hand or not hand:IsA("BasePart") then return nil end

	local gripCF = hand.CFrame * CFrame.new(0, if hand.Name == "Right Arm" then -0.95 else -0.18, -0.18)

	local specInfo = require(game.ReplicatedStorage.Shared.GameConfig).Toys.Catalog[toyId]
	if specInfo and (specInfo.Category == "Guns" or specInfo.Category == "Experimental") then
		local length = if hand.Name == "Right Arm" then .95 else .12
		gripCF = hand.CFrame * CFrame.new(0,-length,0) * CFrame.Angles(-math.pi/2,0,0)
	end
	local customModel = CustomAssetLoader.CloneWeaponVisual(toyId)
	if customModel and customModel.PrimaryPart then
		customModel.Name = MODEL_NAME
		customModel:SetAttribute("WeaponId", toyId)
		customModel:SetAttribute("IsCustomAsset", true)
		customModel:PivotTo(gripCF)
		weld(hand, customModel.PrimaryPart)
		customModel.Parent = char
		return customModel
	end

	local specs = BLUEPRINTS[toyId]
	if not specs then return nil end

	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	model:SetAttribute("WeaponId", toyId)

	local handle = makePart(P(V(0, 0, 0), V(0.2, 0.2, 0.2), C(0, 0, 0), nil, nil, nil, "Handle"), gripCF, model)
	handle.Transparency = 1
	model.PrimaryPart = handle

	local animEntry: AnimEntry? = nil
	for _, spec in specs do
		local rot = if spec.r then CFrame.Angles(math.rad(spec.r.X), math.rad(spec.r.Y), math.rad(spec.r.Z)) else CFrame.identity
		local localCF = CFrame.new(spec.p) * rot
		local part = makePart(spec, gripCF * localCF, model)
		if spec.tag == "SpinCore" then
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0, w.Parent = handle, part, localCF, part
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness, pl.Parent = spec.c, 6, 1.8, part
			animEntry = { Model = model, SpinWeld = w, SpinBase = localCF, Phase = 0 }
		else
			weld(handle, part)
			if spec.tag == "BlinkLed" or spec.tag == "GlowTip" then
				local pl = Instance.new("PointLight")
				pl.Color, pl.Range, pl.Brightness, pl.Parent = spec.c, 5, 1.5, part
				if spec.tag == "BlinkLed" then animEntry = { Model = model, BlinkPart = part, BlinkLight = pl, Phase = 0 } end
			end
		end
	end

	weld(hand, handle)
	model.Parent = char
	if animEntry then animated[player] = animEntry; ensureAnimLoop() end
	return model
end

Players.PlayerRemoving:Connect(function(plr: Player) animated[plr] = nil end)

return WeaponModelFactory
