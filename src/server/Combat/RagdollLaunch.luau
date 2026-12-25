--!strict
-- Limb velocity distribution and target selection shared by KO and tether launches.
local Workspace = game:GetService("Workspace")
local Launch = {}
local function getTorso(m: Model): BasePart?
	local p = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
	return if p and p:IsA("BasePart") then p else nil
end

local function isDummyRagdolled(m: Model): boolean
	return m:GetAttribute("IsRagdolled") == true or m:GetAttribute("IsKnockedOut") == true or m:GetAttribute("IsCrawling") == true
end

local function computeSpin(spinKind: string?, spinSpeed: number?, dir: Vector3): (Vector3?, Vector3, Vector3)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	local fwd = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local right = fwd:Cross(Vector3.yAxis)
	if right.Magnitude < 0.05 then right = Vector3.xAxis else right = right.Unit end
	if not spinKind or spinKind == "None" then return nil, fwd, right end
	local spd = math.clamp(spinSpeed or 24, 6, 48)
	if spinKind == "Backflip" then return right * spd, fwd, right
	elseif spinKind == "Cartwheel" then return fwd * spd + Vector3.yAxis * (spd * 0.25), fwd, right
	elseif spinKind == "Corkscrew" then return Vector3.yAxis * spd + right * (spd * 0.45), fwd, right
	else return right * spd + fwd * (spd * 0.65) + Vector3.yAxis * (spd * 0.5), fwd, right end
end

-- Applies coherent linear + tangential spin velocity across ALL 15 BallSocketConstraint limbs + outward limb splay.
local function launchWholeRagdoll(dummy: Model, baseVel: Vector3?, angVel: Vector3?, fwd: Vector3, right: Vector3)
	local torso = getTorso(dummy)
	if not torso or torso.Anchored then return end
	local center = torso.Position
	local parts: { BasePart } = {}
	if type((dummy :: any).GetDescendants) == "function" then
		for _, d in dummy:GetDescendants() do
			if d:IsA("BasePart") and not d.Anchored then table.insert(parts, d) end
		end
	end
	if #parts == 0 then table.insert(parts, torso) end
	for _, p in parts do
		local v = if baseVel then baseVel else p.AssemblyLinearVelocity
		if angVel then
			v += angVel:Cross(p.Position - center)
			p.AssemblyAngularVelocity = angVel
		end
		if p.Name == "Head" then v += fwd * 5 + Vector3.new(0, 5, 0)
		elseif p.Name == "LeftFoot" or p.Name == "RightFoot" or p.Name == "Left Leg" or p.Name == "Right Leg" then v -= fwd * 7
		elseif p.Name == "LeftHand" or p.Name == "RightHand" or p.Name == "Left Arm" or p.Name == "Right Arm" then v += right * 6 + Vector3.new(0, 4, 0) end
		p.AssemblyLinearVelocity = v
	end
end

local function findRagdolledTarget(hrp: BasePart, lookDir: Vector3, maxRange: number, recent: { Model: Model, Until: number }?): Model?
	if recent and os.clock() <= recent.Until and recent.Model.Parent and isDummyRagdolled(recent.Model) then
		local t = getTorso(recent.Model)
		if t and (t.Position - hrp.Position).Magnitude <= 75 then return recent.Model end
	end
	local dFolder = Workspace:FindFirstChild("Dummies")
	if not dFolder then return nil end
	local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
	local aim = if flatLook.Magnitude > 0.05 then flatLook.Unit else hrp.CFrame.LookVector
	local best: Model?, bestScore = nil, -math.huge
	for _, m in dFolder:GetChildren() do
		if not m:IsA("Model") or not isDummyRagdolled(m) then continue end
		local mHum = m:FindFirstChildOfClass("Humanoid")
		if mHum and mHum.SeatPart ~= nil then continue end
		local t = getTorso(m)
		if not t then continue end
		local delta = t.Position - hrp.Position
		local dist = delta.Magnitude
		if dist > maxRange or dist < 1.0 then continue end
		local dot = Vector3.new(delta.X, 0, delta.Z).Unit:Dot(aim)
		if dot < -0.2 and dist > 12 then continue end
		local score = dot * 32 - dist * 0.7 + (if t.Position.Y > hrp.Position.Y + 0.5 then 14 else 0)
		if score > bestScore then best, bestScore = m, score end
	end
	return best
end

Launch.getTorso = getTorso
Launch.spin = computeSpin
Launch.whole = launchWholeRagdoll
Launch.findTarget = findRagdolledTarget
return Launch
