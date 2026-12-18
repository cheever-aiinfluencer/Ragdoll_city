--!strict
-- Bold, Debris-capped client Weapon & Toy VFX/SFX spawner (Flamethrower, Freeze Ray, Gravity Gun, Explosions).
local Debris, Players = game:GetService("Debris"), game:GetService("Players")
local TweenService, Workspace = game:GetService("TweenService"), game:GetService("Workspace")
local FOLDER_NAME, MAX_FX_PARTS = "ClientToyFx", 56
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local rgb, v2, v3, nr, ns, cs = Color3.fromRGB, Vector2.new, Vector3.new, NumberRange.new, NumberSequence.new, ColorSequence.new
local ToyFxSpawner = {}
local fxFolder: Folder? = nil
local function mk(cls: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(cls)
	for k, v in props do inst[k] = v end
	if parent then inst.Parent = parent end
	return inst
end
local function getFolder(): Folder
	if fxFolder and fxFolder.Parent then return fxFolder end
	local ex = Workspace:FindFirstChild(FOLDER_NAME)
	local f = if ex and ex:IsA("Folder") then ex else mk("Folder", { Name = FOLDER_NAME }, Workspace)
	fxFolder = f; return f
end

function ToyFxSpawner.makePart(shape: Enum.PartType, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, trans: number, life: number): Part?
	local folder = getFolder(); if #folder:GetChildren() >= MAX_FX_PARTS then return nil end
	local p: Part = mk("Part", { Shape = shape, Size = size, CFrame = cf, Color = col, Material = mat, Transparency = trans, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, folder)
	Debris:AddItem(p, life); return p
end
local function tween(inst: Instance?, dur: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	if inst then TweenService:Create(inst, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play() end
end
local function playSfx(parent: Instance?, id: string, vol: number, spd: number, maxD: number)
	if not parent then return end
	local s: Sound = mk("Sound", { SoundId = id, Volume = math.clamp(vol, 0.05, 0.9), PlaybackSpeed = spd, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 12, RollOffMaxDistance = maxD }, parent)
	s.Ended:Once(function() if s.Parent then s:Destroy() end end); pcall(function() s:Play() end)
end
local function emitBurst(parent: Instance?, col: ColorSequence, count: number, spd: NumberRange, sz: NumberSequence, life: NumberRange, glow: number, spread: Vector2, face: Enum.NormalId?, accel: Vector3?)
	if not parent then return end
	local e: ParticleEmitter = mk("ParticleEmitter", { Texture = SPARK_TEX, Color = col, LightEmission = glow, Speed = spd, SpreadAngle = spread, Size = sz, Lifetime = life, Rate = 0, EmissionDirection = face or Enum.NormalId.Top, Acceleration = accel or Vector3.zero, Drag = if glow == 0 then 2.8 else 0.5 }, parent)
	e:Emit(count)
end

function ToyFxSpawner.spawnBeamPair(aPos: Vector3, bPos: Vector3, coreCol: ColorSequence, glowCol: ColorSequence, wCore: number, wGlow: number, life: number, texSpd: number): (Part?, Part?)
	local pA = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(0.2, 0.2, 0.2), CFrame.new(aPos), Color3.new(1, 1, 1), Enum.Material.Neon, 1, life)
	local pB = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(0.2, 0.2, 0.2), CFrame.new(bPos), Color3.new(1, 1, 1), Enum.Material.Neon, 1, life)
	if not pA or not pB then return pA, pB end
	local a0, a1 = mk("Attachment", {}, pA), mk("Attachment", {}, pB)
	mk("Beam", { Attachment0 = a0, Attachment1 = a1, Color = coreCol, Width0 = wCore, Width1 = wCore * 1.35, LightEmission = 1, LightInfluence = 0, Brightness = 3.5, FaceCamera = true, Segments = 10 }, pA)
	local b2: Beam = mk("Beam", { Attachment0 = a0, Attachment1 = a1, Color = glowCol, Width0 = wGlow, Width1 = wGlow * 1.45, LightEmission = 1, LightInfluence = 0, Brightness = 2.4, FaceCamera = true, Segments = 10 }, pA)
	if texSpd > 0 then b2.Texture, b2.TextureLength, b2.TextureSpeed = SPARK_TEX, 2.8, texSpd end
	return pA, pB
end

function ToyFxSpawner.spawnRing(pos: Vector3, r0: number, r1: number, col: Color3, dur: number, cf: CFrame?)
	local ring = ToyFxSpawner.makePart(Enum.PartType.Cylinder, v3(0.28, r0, r0), cf or (CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))), col, Enum.Material.Neon, 0.1, dur + 0.08)
	tween(ring, dur, { Size = v3(0.1, r1, r1), Transparency = 1 })
end
local function scorchDummies(origin: Vector3, unit: Vector3)
	local dummies = Workspace:FindFirstChild("Dummies"); if not dummies then return end
	for _, d in dummies:GetChildren() do
		if not d:IsA("Model") then continue end
		local root = d.PrimaryPart or d:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end
		local delta = root.Position - origin
		if delta.Magnitude <= 35 and (delta.Magnitude < 6 or delta.Unit:Dot(unit) >= 0.56) then
			local tok = (tonumber(d:GetAttribute("_ScorchToken")) or 0) + 1; d:SetAttribute("_ScorchToken", tok)
			local parts: { BasePart } = {}
			for _, p in d:GetDescendants() do
				if p:IsA("BasePart") and p.Transparency < 0.9 and p.Name ~= "HumanoidRootPart" and p.Name ~= "ClientIceShell" and p.Name ~= "FreezeBlock" and p.Name ~= "XRayBone" then
					if p:GetAttribute("_OrigColor") == nil then p:SetAttribute("_OrigColor", p.Color) end
					local orig = p:GetAttribute("_OrigColor")
					if typeof(orig) == "Color3" then p.Color = orig:Lerp(rgb(22, 20, 22), 0.8); table.insert(parts, p) end
				end
			end
			task.delay(2.5, function()
				if not d.Parent or d:GetAttribute("_ScorchToken") ~= tok then return end
				for _, p in parts do local o = p:GetAttribute("_OrigColor"); if p.Parent and typeof(o) == "Color3" then p.Color = o; p:SetAttribute("_OrigColor", nil) end end
			end)
		end
	end
end
local function encaseFrozenDummy(hitPos: Vector3, allowProx: boolean)
	local dummies = Workspace:FindFirstChild("Dummies"); if not dummies then return end
	local best: Model?, bestD = nil, if allowProx then 8.5 else 6.0
	for _, d in dummies:GetChildren() do
		if not d:IsA("Model") then continue end
		local t = d:FindFirstChild("Torso") or d:FindFirstChild("UpperTorso") or d.PrimaryPart or d:FindFirstChild("HumanoidRootPart")
		if t and t:IsA("BasePart") then local dist = (t.Position - hitPos).Magnitude; if dist < bestD and (d:GetAttribute("IsFrozen") == true or (allowProx and dist < 4.8)) then best, bestD = d, dist end end
	end
	if not best or best:FindFirstChild("ClientIceShell") then return end
	local target = best; local torso = target:FindFirstChild("Torso") or target:FindFirstChild("UpperTorso") or target.PrimaryPart or target:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then return end
	local shell: Part = mk("Part", { Name = "ClientIceShell", Size = v3(4.1, 6.0, 3.2), CFrame = torso.CFrame, Material = Enum.Material.Glass, Transparency = 0.42, Color = rgb(115, 235, 255), CanCollide = false, CanQuery = false, CanTouch = false, Massless = true, CastShadow = false }, target)
	mk("WeldConstraint", { Part0 = torso, Part1 = shell }, shell); mk("PointLight", { Color = rgb(115, 235, 255), Brightness = 2.2, Range = 14 }, shell)
	emitBurst(shell, cs(rgb(220, 252, 255), rgb(95, 225, 255)), 16, nr(3, 9), ns(0.8, 0), nr(0.35, 0.7), 0.9, v2(180, 180))
	local conn: RBXScriptConnection? = nil
	conn = target:GetAttributeChangedSignal("IsFrozen"):Connect(function() if target:GetAttribute("IsFrozen") ~= true then if conn then conn:Disconnect(); conn = nil end; if shell.Parent then shell:Destroy() end end end)
	Debris:AddItem(shell, 8.2); task.delay(8.25, function() if conn then conn:Disconnect(); conn = nil end end)
end
local function fxFlame(pos: Vector3, u: Vector3)
	local noz = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(1.6, 1.6, 1.6), CFrame.lookAt(pos, pos + u), rgb(255, 240, 140), Enum.Material.Neon, 0.15, 0.75)
	ToyFxSpawner.spawnBeamPair(pos, pos + u * 20, cs(rgb(255, 252, 210), rgb(255, 130, 24)), cs(rgb(255, 165, 32), rgb(225, 42, 12)), 0.7, 2.2, 0.36, 7)
	if noz then
		mk("PointLight", { Color = rgb(255, 140, 36), Brightness = 3.4, Range = 24 }, noz)
		local fc = cs({ ColorSequenceKeypoint.new(0, rgb(255, 252, 210)), ColorSequenceKeypoint.new(0.35, rgb(255, 154, 34)), ColorSequenceKeypoint.new(1, rgb(215, 38, 12)) })
		emitBurst(noz, fc, 28, nr(28, 46), ns({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.55, 3.8), NumberSequenceKeypoint.new(1, 0.4) }), nr(0.32, 0.58), 1, v2(19, 19), Enum.NormalId.Front)
		emitBurst(noz, cs(rgb(255, 224, 96), rgb(255, 92, 20)), 16, nr(14, 30), ns(0.45, 0), nr(0.45, 0.85), 1, v2(28, 28), Enum.NormalId.Front, v3(0, 20, 0))
		tween(noz, 0.35, { Size = v3(3.6, 3.6, 3.6), Transparency = 1 }); playSfx(noz, "rbxasset://sounds/action_falling.ogg", 0.55, 1.45, 75)
	end
	for i = 1, 3 do
		local c = if i == 1 then rgb(255, 236, 120) elseif i == 2 then rgb(255, 134, 28) else rgb(235, 62, 16)
		local orb = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(1.5 + i * 0.7, 1.5 + i * 0.7, 1.5 + i * 0.7), CFrame.new(pos + u * (i * 3.8)), c, Enum.Material.Neon, 0.12, 0.55)
		tween(orb, 0.44, { CFrame = CFrame.new(pos + u * (i * 7.8 + 4)), Size = v3(4.4 + i * 1.8, 4.4 + i * 1.8, 4.4 + i * 1.8), Transparency = 1 })
	end
	scorchDummies(pos, u)
end
local function fxFreeze(pos: Vector3, u: Vector3, extra: any?)
	local endP = if typeof(extra) == "Vector3" then extra else pos + u * 42
	local _, pB = ToyFxSpawner.spawnBeamPair(pos, endP, cs(rgb(235, 254, 255), rgb(130, 240, 255)), cs(rgb(95, 228, 255), rgb(48, 175, 255)), 0.3, 1.05, 0.55, 5)
	if pB then
		mk("PointLight", { Color = rgb(115, 235, 255), Brightness = 3.0, Range = 20 }, pB)
		emitBurst(pB, cs(rgb(230, 254, 255), rgb(95, 224, 255)), 22, nr(8, 22), ns(0.85, 0), nr(0.3, 0.65), 1, v2(180, 180))
		playSfx(pB, "rbxasset://sounds/impact_water.mp3", 0.55, 1.95, 75)
	end
	ToyFxSpawner.spawnRing(endP, 1.2, 8.5, rgb(115, 235, 255), 0.42)
	if typeof(extra) == "Vector3" then encaseFrozenDummy(endP, true); task.delay(0.08, function() encaseFrozenDummy(endP, false) end) end
end
local function fxShatter(pos: Vector3)
	local dummies = Workspace:FindFirstChild("Dummies")
	if dummies then for _, d in dummies:GetChildren() do local sh = d:FindFirstChild("ClientIceShell"); if sh and sh:IsA("BasePart") and (sh.Position - pos).Magnitude < 12 then sh:Destroy() end end end
	local fl = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(2.6, 2.6, 2.6), CFrame.new(pos), rgb(150, 244, 255), Enum.Material.Neon, 0.15, 0.8)
	if fl then
		mk("PointLight", { Color = rgb(130, 240, 255), Brightness = 3.5, Range = 22 }, fl)
		emitBurst(fl, cs(rgb(235, 254, 255), rgb(92, 220, 255)), 28, nr(12, 32), ns(0.75, 0), nr(0.35, 0.75), 1, v2(180, 180), nil, v3(0, -18, 0))
		playSfx(fl, "rbxasset://sounds/impact_water.mp3", 0.72, 2.35, 85); tween(fl, 0.42, { Size = v3(11, 11, 11), Transparency = 1 })
	end
	for i = 1, 7 do
		local a = (i / 7) * math.pi * 2; local out = v3(math.cos(a), 0.55 + (i % 2) * 0.25, math.sin(a)).Unit
		local sh = ToyFxSpawner.makePart(Enum.PartType.Block, v3(0.55, 1.35, 0.45), CFrame.new(pos) * CFrame.Angles(a, a * 0.7, 0.5), rgb(145, 240, 255), Enum.Material.Ice, 0.15, 0.85)
		tween(sh, 0.72, { CFrame = CFrame.new(pos + out * 9.5) * CFrame.Angles(a * 2.5, a * 1.4, 2.1), Size = v3(0.1, 0.15, 0.1), Transparency = 1 })
	end
end
local function fxGravity(pos: Vector3, u: Vector3)
	local muz = pos - u * 18
	local char = if Players.LocalPlayer then Players.LocalPlayer.Character else nil
	local hand = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) else nil
	if hand and hand:IsA("BasePart") then local d = pos - hand.Position; if d.Magnitude > 1.5 and d.Magnitude <= 72 and d.Unit:Dot(u) > 0.35 then muz = hand.Position end end
	local _, pB = ToyFxSpawner.spawnBeamPair(muz, pos, cs(rgb(220, 252, 255), rgb(115, 228, 255)), cs(rgb(178, 92, 255), rgb(72, 224, 255)), 0.35, 1.15, 0.48, 6)
	ToyFxSpawner.spawnRing(muz, 1.2, 6.2, rgb(88, 230, 255), 0.34, CFrame.lookAt(muz, muz + u) * CFrame.Angles(0, math.rad(90), 0))
	ToyFxSpawner.spawnRing(pos, 1.8, 14.5, rgb(178, 96, 255), 0.45, CFrame.lookAt(pos, pos + u) * CFrame.Angles(0, math.rad(90), 0))
	if pB then
		mk("PointLight", { Color = rgb(150, 120, 255), Brightness = 3.2, Range = 22 }, pB)
		emitBurst(pB, cs(rgb(185, 110, 255), rgb(82, 232, 255)), 20, nr(10, 26), ns(0.75, 0), nr(0.25, 0.55), 1, v2(180, 180))
		playSfx(pB, "rbxasset://sounds/volume_slider.ogg", 0.68, 0.62, 80)
	end
end
local function fxBoom(pos: Vector3, isInf: boolean)
	local sc = if isInf then 1.35 else 1.0
	local fire = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(3.2, 3.2, 3.2), CFrame.new(pos), rgb(255, 244, 150), Enum.Material.Neon, 0.04, 1.15)
	if fire then
		mk("PointLight", { Color = rgb(255, 162, 48), Brightness = 4.5, Range = 34 * sc }, fire)
		emitBurst(fire, cs(rgb(36, 36, 42), rgb(78, 78, 84)), 22, nr(8, 20), ns(2.6 * sc, 6.8 * sc), nr(0.6, 1.15), 0, v2(180, 180), nil, v3(0, 9, 0))
		emitBurst(fire, cs(rgb(255, 238, 118), rgb(255, 92, 22)), 28, nr(18, 44), ns(0.95, 0), nr(0.35, 0.85), 1, v2(180, 180), nil, v3(0, -14, 0))
		playSfx(fire, "rbxasset://sounds/impact_explosion_03.mp3", 0.85, if isInf then 0.84 else 1.04, 120)
		tween(fire, 0.62, { Size = v3(18 * sc, 18 * sc, 18 * sc), Color = rgb(255, 76, 16), Transparency = 1 })
	end
	ToyFxSpawner.spawnRing(pos, 2.4, 24 * sc, rgb(255, 178, 56), 0.58)
end

function ToyFxSpawner.spawn(kind: string, pos: Vector3, dir: Vector3?, extra: any?)
	if typeof(pos) ~= "Vector3" then return end
	local u = if typeof(dir) == "Vector3" and dir.Magnitude > 0.01 then dir.Unit else v3(0, 0, -1)
	if kind == "GunShot" and dir and type(extra) == "table" then
		local shooter = game.Players:GetPlayerByUserId(extra.OwnerUserId)
		local weapon = shooter and shooter.Character and shooter.Character:FindFirstChild("EquippedWeaponModel")
		if shooter == game.Players.LocalPlayer then require(script.Parent.Parent.Physics.GunAim).kick() end
		local tip = pos
		if weapon and weapon:IsA("Model") and weapon.PrimaryPart then
			local lengths = {Pistol9mm=1, HeavyPistol45=1.33, Shotgun=2.4, SubmachineGun=1.6, RpgLauncher=2}
			tip = weapon.PrimaryPart.CFrame:PointToWorldSpace(v3(0,.36,-(lengths[extra.ToyId] or 1)))
		end
		local gold = Color3.fromRGB(255,195,61)
		ToyFxSpawner.makePart(Enum.PartType.Ball,v3(.34,.34,.34),CFrame.new(tip),gold,Enum.Material.Neon,.08,.055)
		if (dir-tip).Magnitude > .1 then
			ToyFxSpawner.spawnBeamPair(tip,dir,ColorSequence.new(Color3.new(1,1,.82)),ColorSequence.new(gold),.032,.09,.085,0)
		end
	elseif kind == "FlameJet" or kind == "FlameCone" then fxFlame(pos, u)
	elseif kind == "FreezeBeam" then fxFreeze(pos, u, extra)
	elseif kind == "IceShatter" then fxShatter(pos)
	elseif kind == "GravityBlast" then fxGravity(pos, u)
	elseif kind == "OilInferno" then
		fxBoom(pos,true)
		if typeof(extra)=="table" then
			for i,center in extra do
				if i>5 then break end
				task.delay(i*0.07,function()
					ToyFxSpawner.spawnRing(center,1,13,rgb(255,164,42),0.34)
					local flash = ToyFxSpawner.makePart(Enum.PartType.Ball,v3(4,1,4),CFrame.new(center),rgb(255,218,83),Enum.Material.Neon,0.12,0.4)
					tween(flash,0.34,{Size=v3(9,12,9),Transparency=1})
				end)
			end
		end
	elseif kind == "RocketBoom" or kind == "Explosion" then fxBoom(pos,false)
	elseif kind == "SizeBeam" or kind == "SizePulse" then
		local tP = if type(extra) == "table" and typeof(extra.TargetPos) == "Vector3" then extra.TargetPos else pos + u * 36
		local isGrow = extra == "Grow" or extra == true or (type(extra) == "table" and type(extra.Scale) == "number" and extra.Scale > 1)
		local col = if isGrow then rgb(86, 245, 132) else rgb(245, 86, 210)
		local _, pB = ToyFxSpawner.spawnBeamPair(pos, tP, cs(Color3.new(1, 1, 1), col), cs(col), 0.24, 0.75, 0.4, 4)
		ToyFxSpawner.spawnRing(tP, 1.4, 10.5, col, 0.45); playSfx(pB, "rbxasset://sounds/volume_slider.ogg", 0.5, 1.35, 70)
	elseif kind == "OilSplash" then
		local p = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(1, 1, 1), CFrame.new(pos), rgb(20, 22, 26), Enum.Material.Glass, 1, 0.7)
		emitBurst(p, cs(rgb(16, 18, 24), rgb(48, 52, 62)), 18, nr(6, 16), ns(0.8, 0.2), nr(0.3, 0.6), 0, v2(140, 140), nil, v3(0, -24, 0)); playSfx(p, "rbxasset://sounds/impact_water.mp3", 0.55, 0.72, 65)
	elseif kind == "VacuumPulse" then
		local ring = ToyFxSpawner.makePart(Enum.PartType.Cylinder, v3(0.25, 16, 16), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), rgb(92, 224, 255), Enum.Material.Neon, 0.65, 0.6)
		tween(ring, 0.48, { Size = v3(0.35, 1.2, 1.2), Transparency = 0.05 }, Enum.EasingStyle.Sine)
		playSfx(ring, "rbxasset://sounds/action_swim.mp3", 0.55, 1.25, 75)
	elseif kind == "BalloonPop" then
		local col = if typeof(extra) == "Color3" then extra else rgb(255, 96, 148)
		ToyFxSpawner.spawnRing(pos, 1.0, 7.5, col, 0.35)
	else ToyFxSpawner.spawnRing(pos, 1.2, 8.5, rgb(96, 214, 255), 0.45) end
end

function ToyFxSpawner.cleanup() if fxFolder then fxFolder:Destroy(); fxFolder = nil end end
return ToyFxSpawner
