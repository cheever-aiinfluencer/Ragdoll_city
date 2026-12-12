--!strict
-- Executes the 5 Workshop Bio-Lab hazard physics, ragdoll, damage, and VFX cycles cleanly.

local Debris, Players, ReplicatedStorage = game:GetService("Debris"), game:GetService("Players"), game:GetService("ReplicatedStorage")
local RunService, TweenService = game:GetService("RunService"), game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig, WorldAnchors = require(Shared:WaitForChild("GameConfig")), require(Shared:WaitForChild("WorldAnchors"))

local LabHazardEffects = {}
export type EffectCtx = { RagdollRig: any?, LimbDamage: any?, NpcBrain: any?, GetEpoch: () -> number, OnDone: (hazardId: string) -> () }
type FloatEntry = { part: BasePart, vf: VectorForce, att: Attachment, phase: number }
type PlayerBoost = { char: Model, hrp: BasePart, hum: Humanoid, vf: VectorForce, att: Attachment, usePower: boolean, origJump: number }

local activeAttachments: { Instance }, playerBoosts: { [Player]: PlayerBoost } = {}, {}
local zeroGConn: RBXScriptConnection?, windConn: RBXScriptConnection? = nil, nil

local function isInLabOrPit(pos: Vector3): boolean return WorldAnchors.isInsideLab(pos) or (math.abs(pos.X) <= 7 and pos.Z >= -57 and pos.Z <= -43 and pos.Y >= -16 and pos.Y <= 2) end
local function getRoot(m: Model): BasePart? local r = m:FindFirstChild("HumanoidRootPart"); return if r and r:IsA("BasePart") then r else nil end
local function partMass(p: BasePart): number return if p.Anchored or (p.Massless and p.AssemblyRootPart ~= p) then 0 else p:GetMass() end
local function randVec(rx: number, yMin: number, ySpan: number, rz: number): Vector3 return Vector3.new((math.random() - 0.5) * rx, yMin + math.random() * ySpan, (math.random() - 0.5) * rz) end
local function isCharPart(p: BasePart): boolean
	local cur: Instance? = p.Parent
	while cur and cur ~= workspace do
		if cur:IsA("Model") and (cur:FindFirstChildOfClass("Humanoid") ~= nil or Players:GetPlayerFromCharacter(cur) ~= nil) then return true end
		cur = cur.Parent
	end
	return false
end
local function makeWorldVF(p: BasePart, attName: string, vfName: string, force: Vector3): (Attachment, VectorForce)
	local att, vf = Instance.new("Attachment"), Instance.new("VectorForce")
	att.Name, att.Parent = attName, p; vf.Name, vf.Attachment0, vf.RelativeTo, vf.ApplyAtCenterOfMass, vf.Force, vf.Parent = vfName, att, Enum.ActuatorRelativeTo.World, true, force, p
	return att, vf
end
function LabHazardEffects.GetLabDummies(): { Model }
	local out: { Model }, seen: { [Model]: boolean } = {}, {}
	local function scan(c: Instance?)
		if not c then return end
		for _, ch in c:GetChildren() do
			if ch:IsA("Model") and not seen[ch] and not Players:GetPlayerFromCharacter(ch) then
				local r = getRoot(ch); if r and ch:FindFirstChildOfClass("Humanoid") and isInLabOrPit(r.Position) then seen[ch] = true; table.insert(out, ch) end
			end
		end
	end
	scan(workspace:FindFirstChild("Dummies")); scan(workspace); return out
end

local function ragdoll(ctx: EffectCtx, d: Model, dur: number) if ctx.RagdollRig then if ctx.RagdollRig.SetRagdolled then ctx.RagdollRig.SetRagdolled(d, true, dur) elseif ctx.RagdollRig.Ragdoll then ctx.RagdollRig.Ragdoll(d, dur) end end end
local function damage(ctx: EffectCtx, d: Model, limb: string, amt: number, force: number, pos: Vector3) if ctx.LimbDamage then if ctx.LimbDamage.ApplyDamage then ctx.LimbDamage.ApplyDamage(d, limb, amt, force, pos) elseif ctx.LimbDamage.DamageLimb then ctx.LimbDamage.DamageLimb(d, limb, amt) end end end
local function clearPlayerBoost(p: Player)
	local b = playerBoosts[p]; if not b then return end
	playerBoosts[p] = nil
	if b.vf.Parent then b.vf:Destroy() end; if b.att.Parent then b.att:Destroy() end
	if b.hum.Parent then if b.usePower then b.hum.JumpPower = b.origJump else b.hum.JumpHeight = b.origJump end end
end
function LabHazardEffects.ClearAttachments()
	if zeroGConn then zeroGConn:Disconnect(); zeroGConn = nil end
	for _, inst in activeAttachments do if inst.Parent then inst:Destroy() end end
	table.clear(activeAttachments); for p in playerBoosts do clearPlayerBoost(p) end
end
function LabHazardEffects.StopWind() if windConn then windConn:Disconnect(); windConn = nil end end

local function attachFloatPart(p: BasePart, phase: number, floats: { FloatEntry }, seen: { [BasePart]: boolean }): boolean
	local m = if seen[p] then 0 else partMass(p); if m <= 0 then return false end
	seen[p] = true; local att, vf = makeWorldVF(p, "LabZeroGAtt", "LabZeroGForce", Vector3.new(0, m * workspace.Gravity, 0))
	table.insert(activeAttachments, vf); table.insert(activeAttachments, att); table.insert(floats, { part = p, vf = vf, att = att, phase = phase })
	return true
end

local function syncZeroGPlayers(g: number)
	local active: { [Player]: boolean } = {}
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hrp, hum = if char then getRoot(char) else nil, if char then char:FindFirstChildOfClass("Humanoid") else nil
		if char and hrp and hum and hum.Health > 0 and WorldAnchors.isInsideLab(hrp.Position) then
			active[p] = true; local b = playerBoosts[p]
			if b and (b.char ~= char or not b.vf.Parent) then clearPlayerBoost(p); b = nil end
			if not b then
				local att, vf = makeWorldVF(hrp, "LabZeroGPlayerAtt", "LabZeroGPlayerVF", Vector3.new(0, hrp.AssemblyMass * g * 0.75, 0))
				local usePower = hum.UseJumpPower; local origJump = if usePower then hum.JumpPower else hum.JumpHeight
				if usePower then hum.JumpPower = origJump * 1.08 else hum.JumpHeight = origJump * 1.08 end
				playerBoosts[p] = { char = char, hrp = hrp, hum = hum, vf = vf, att = att, usePower = usePower, origJump = origJump }
			else b.vf.Force = Vector3.new(0, hrp.AssemblyMass * g * 0.75, 0) end
		end
	end
	for p in playerBoosts do if not active[p] or p.Parent ~= Players then clearPlayerBoost(p) end end
end

local function stepFloatEntry(e: FloatEntry, t: number, dt: number, g: number)
	local p = e.part; local m = partMass(p)
	if m <= 0 then e.vf.Force = Vector3.zero; return end
	local pos, vel = p.Position, p.AssemblyLinearVelocity
	if p.AssemblyRootPart == p and not p:GetAttribute("GrabbedByUserId") then
		if math.abs(vel.Y) > 12 then vel = Vector3.new(vel.X, math.clamp(vel.Y, -12, 12), vel.Z); p.AssemblyLinearVelocity = vel end
		local ang = p.AssemblyAngularVelocity; if ang.Magnitude > 2.2 then p.AssemblyAngularVelocity = ang * math.max(0, 1 - 1.5 * dt) end
	end
	local ax, ay, az = -vel.X * 0.6 + math.sin(t * 0.7 + e.phase) * 0.55, g - vel.Y * 0.95 + math.sin(t * 0.9 + e.phase) * 0.75, -vel.Z * 0.6 + math.cos(t * 0.7 + e.phase) * 0.55
	if pos.Y < 8.0 then ay += math.min(28, (8.0 - pos.Y) * 4.8) + (if pos.Y < 6.2 and vel.Y < 0 then -vel.Y * 2.5 else 0)
	elseif pos.Y > 16.0 then ay -= math.min(28, (pos.Y - 16.0) * 4.8) + (if pos.Y > 18.8 and vel.Y > 0 then vel.Y * 2.5 else 0) end
	if pos.X > 26 then ax -= math.min(22, (pos.X - 26) * 4.0) elseif pos.X < -26 then ax += math.min(22, (-26 - pos.X) * 4.0) end
	if pos.Z > -35 then az -= math.min(22, (pos.Z + 35) * 4.0) elseif pos.Z < -79 then az += math.min(22, (-79 - pos.Z) * 4.0) end
	e.vf.Force = Vector3.new(m * ax, m * ay, m * az)
end

function LabHazardEffects.RunZeroG(node: any, ctx: EffectCtx, epoch: number)
	LabHazardEffects.ClearAttachments()
	for _, coil: BasePart in node.Coils do coil.Color = Color3.fromRGB(70, 245, 255) end
	local floats: { FloatEntry }, seenParts: { [BasePart]: boolean }, seenDummies: { [Model]: boolean } = {}, {}, {}
	local propPhases: { [BasePart]: number }, propCount = {}, 0
	local labC, labSz = WorldAnchors.Lab.Center, WorldAnchors.Lab.Size
	local labCF, overlap = CFrame.new(labC.X, labC.Y + labSz.Y * 0.5, labC.Z), OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = {}
	for _, n in { "WorkshopLab", "CityBlock", "Dummies" } do local f = workspace:FindFirstChild(n); if f then table.insert(excl, f) end end
	overlap.FilterDescendantsInstances = excl
	local function captureTargets(remSec: number)
		for _, dummy in LabHazardEffects.GetLabDummies() do
			local hum = dummy:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then ragdoll(ctx, dummy, math.min(6.5, remSec + 1.2)) end
			if not seenDummies[dummy] then
				seenDummies[dummy] = true
				local phase, drift, spin = math.random() * math.pi * 2, randVec(3.2, 2.8, 1.8, 3.2), randVec(2.4, -1.2, 2.4, 2.4)
				local nudged: { [BasePart]: boolean }, grabbed = {}, dummy:GetAttribute("IsGrabbed") == true
				for _, d in dummy:GetDescendants() do
					if d:IsA("BasePart") and attachFloatPart(d, phase, floats, seenParts) and not grabbed then
						local r = d.AssemblyRootPart or d; if not nudged[r] then nudged[r] = true; r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = drift, spin * 0.65 end
					end
				end
			end
		end
		for _, p in workspace:GetPartBoundsInBox(labCF, labSz, overlap) do
			if propCount >= 28 then break end
			if not seenParts[p] and not p.Anchored and not p:IsGrounded() and not isCharPart(p) then
				local r = p.AssemblyRootPart or p
				local isNew, phase = propPhases[r] == nil, propPhases[r] or (math.random() * math.pi * 2); propPhases[r] = phase
				if attachFloatPart(p, phase, floats, seenParts) then
					propCount += 1
					if isNew and not r:GetAttribute("GrabbedByUserId") then r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = randVec(3.2, 2.8, 1.8, 3.2), randVec(2.2, -1.1, 2.2, 2.2) end
				end
			end
		end
	end
	local startT = os.clock(); local endT, nextRefresh = startT + GameConfig.LabHazards.ZeroGDurationSec, startT + 2.4
	captureTargets(GameConfig.LabHazards.ZeroGDurationSec); syncZeroGPlayers(workspace.Gravity)
	zeroGConn = RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		if epoch ~= ctx.GetEpoch() or now >= endT then
			LabHazardEffects.ClearAttachments()
			if epoch == ctx.GetEpoch() then for _, coil: BasePart in node.Coils do coil.Color = Color3.fromRGB(48, 120, 150) end; ctx.OnDone("ZeroG") end
			return
		end
		if now >= nextRefresh and endT - now > 0.4 then nextRefresh = now + 2.4; captureTargets(endT - now) end
		local step, g, t = math.min(dt, 0.05), workspace.Gravity, now - startT; syncZeroGPlayers(g)
		for i = #floats, 1, -1 do
			local e = floats[i]
			if not e.part.Parent or not e.vf.Parent then if e.vf.Parent then e.vf:Destroy() end; if e.att.Parent then e.att:Destroy() end; table.remove(floats, i)
			else stepFloatEntry(e, t, step, g) end
		end
	end)
end

function LabHazardEffects.RunDropPit(node: any, ctx: EffectCtx, epoch: number)
	node.HatchL.CanCollide, node.HatchR.CanCollide = false, false
	TweenService:Create(node.HatchL, TweenInfo.new(0.35), { CFrame = node.ClosedL * CFrame.new(-5.8, -0.5, 0) }):Play(); TweenService:Create(node.HatchR, TweenInfo.new(0.35), { CFrame = node.ClosedR * CFrame.new(5.8, -0.5, 0) }):Play()
	for _, d in LabHazardEffects.GetLabDummies() do local r = getRoot(d); if r and (r.Position - node.Center).Magnitude <= 9.5 then ragdoll(ctx, d, 3.2); r:ApplyImpulse(Vector3.new(0, -18, 0) * r.AssemblyMass) end end
	task.delay(GameConfig.LabHazards.DropPitOpenSec, function()
		if epoch ~= ctx.GetEpoch() then return end
		for _, d in LabHazardEffects.GetLabDummies() do local r = getRoot(d); if r and r.Position.Y < 0 then r:ApplyImpulse(Vector3.new(math.random(-6, 6), 88, math.random(-6, 6)) * r.AssemblyMass) end end
		TweenService:Create(node.HatchL, TweenInfo.new(0.45), { CFrame = node.ClosedL }):Play(); TweenService:Create(node.HatchR, TweenInfo.new(0.45), { CFrame = node.ClosedR }):Play()
		task.delay(0.45, function() if epoch == ctx.GetEpoch() then node.HatchL.CanCollide, node.HatchR.CanCollide = true, true; ctx.OnDone("DropPit") end end)
	end)
end

function LabHazardEffects.RunCrusher(node: any, ctx: EffectCtx, epoch: number)
	local slamRodH, ti = (WorldAnchors.Y.LabFloorTop + 25.0) - 3.85, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(node.Head, ti, { CFrame = CFrame.new(node.Center.X, 2.35, node.Center.Z) }):Play(); TweenService:Create(node.Rod, ti, { Size = Vector3.new(2.4, slamRodH, 2.4), CFrame = CFrame.new(node.Center.X, 3.85 + slamRodH * 0.5, node.Center.Z) }):Play()
	task.delay(0.3, function()
		if epoch ~= ctx.GetEpoch() then return end
		for _, d in LabHazardEffects.GetLabDummies() do
			local r = getRoot(d)
			if r and (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(node.Center.X, 0, node.Center.Z)).Magnitude <= 7.5 then
				ragdoll(ctx, d, 4.0); damage(ctx, d, "Torso", 65, 85, r.Position); damage(ctx, d, "Head", 45, 75, r.Position)
				local away = r.Position - node.Center; r:ApplyImpulse(((if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)) * 45 + Vector3.new(0, 28, 0)) * r.AssemblyMass)
			end
		end
		if ctx.NpcBrain and ctx.NpcBrain.AlertNearby then ctx.NpcBrain.AlertNearby(node.Center, 34, "Hazard") end
	end)
	task.delay(GameConfig.LabHazards.CrusherCycleSec * 0.55, function()
		if epoch ~= ctx.GetEpoch() then return end
		TweenService:Create(node.Head, TweenInfo.new(1.1), { CFrame = node.RestHeadCF }):Play(); TweenService:Create(node.Rod, TweenInfo.new(1.1), { Size = Vector3.new(2.4, 7.6, 2.4), CFrame = node.RestRodCF }):Play()
		task.delay(1.15, function() if epoch == ctx.GetEpoch() then ctx.OnDone("Crusher") end end)
	end)
end

function LabHazardEffects.RunWindTunnel(node: any, ctx: EffectCtx, epoch: number)
	node.Emitter.Enabled = true; LabHazardEffects.StopWind()
	local endTime = os.clock() + GameConfig.LabHazards.WindDurationSec
	windConn = RunService.Heartbeat:Connect(function(dt: number)
		if epoch ~= ctx.GetEpoch() or os.clock() >= endTime then LabHazardEffects.StopWind(); node.Emitter.Enabled = false; ctx.OnDone("WindTunnel"); return end
		node.Blade.CFrame *= CFrame.Angles(dt * 18, 0, 0)
		for _, d in LabHazardEffects.GetLabDummies() do local r = getRoot(d); if r and math.abs(r.Position.Z - node.Origin.Z) <= 10 then ragdoll(ctx, d, 2.0); r:ApplyImpulse(node.Direction * GameConfig.LabHazards.WindForce * r.AssemblyMass * dt * 1.4) end end
	end)
end

function LabHazardEffects.RunFireHazard(node: any, ctx: EffectCtx, epoch: number)
	node.Fire.Enabled, node.Light.Enabled = true, true
	if ctx.NpcBrain and ctx.NpcBrain.AlertNearby then ctx.NpcBrain.AlertNearby(node.Center, 38, "Fire") end
	task.spawn(function()
		for _ = 1, math.max(1, math.floor(GameConfig.LabHazards.FireDurationSec / 0.7)) do
			if epoch ~= ctx.GetEpoch() then return end
			for _, d in LabHazardEffects.GetLabDummies() do
				local r = getRoot(d)
				if r and (r.Position - node.Center).Magnitude <= 8.5 then
					damage(ctx, d, "Torso", 18, 30, r.Position); ragdoll(ctx, d, 1.8)
					if not r:FindFirstChild("LabBurnVfx") then local burn = Instance.new("Fire"); burn.Name, burn.Size, burn.Parent = "LabBurnVfx", 4, r; Debris:AddItem(burn, 3.5) end
				end
			end; task.wait(0.7)
		end
		if epoch == ctx.GetEpoch() then node.Fire.Enabled, node.Light.Enabled = false, false; ctx.OnDone("FireHazard") end
	end)
end

return LabHazardEffects
