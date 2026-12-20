--!strict
-- Shared server physics, targeting, and safe dependency helpers for Toys modules.

local Players = game:GetService("Players")

export type ToyDeps = {
	RagdollRig: { [string]: any }?,
	LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
	CanUseToy: ((Player, string) -> boolean)?,
}

local ToyPhysicsUtil = {}

function ToyPhysicsUtil.GetFolder(name: string): Folder
	local existing = workspace:FindFirstChild(name)
	if existing and existing:IsA("Folder") then return existing end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = workspace
	return f
end

function ToyPhysicsUtil.FindTagged(inst: Instance?, attr: string): Model?
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur:GetAttribute(attr) == true then return cur end
		cur = cur.Parent
	end
	return nil
end

function ToyPhysicsUtil.GetRoot(model: Model): BasePart?
	local r = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
	return if r and r:IsA("BasePart") then r else nil
end

function ToyPhysicsUtil.GetDummies(): { Model }
	local out: { Model } = {}
	local folder = workspace:FindFirstChild("Dummies")
	if not folder then return out end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then table.insert(out, child) end
	end
	return out
end

function ToyPhysicsUtil.ForEachDummyNear(pos: Vector3, radius: number, fn: (Model, BasePart, Vector3) -> ())
	for _, d in ToyPhysicsUtil.GetDummies() do
		local root = ToyPhysicsUtil.GetRoot(d)
		if root and not root.Anchored then
			local delta = root.Position - pos
			if delta.Magnitude <= radius then fn(d, root, delta) end
		end
	end
end

function ToyPhysicsUtil.ValidateAim(player: Player, origin: unknown, dir: unknown): (Vector3?, Vector3?)
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then return nil, nil end
	if not (origin.Magnitude < math.huge and dir.Magnitude >= 0.001 and dir.Magnitude < math.huge) then return nil, nil end
	local char = player.Character
	local root = if char then (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")) else nil
	if not char or not root or not root:IsA("BasePart") then return nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil,nil end
	local safeOrigin = root.Position + Vector3.yAxis * 1.5
	return safeOrigin, dir.Unit
end

function ToyPhysicsUtil.AimParams(player: Player, ignore: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl = table.clone(ignore)
	local char = player.Character
	if char then
		table.insert(excl,char)
		local hum = char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		local car = if seat and seat:IsA("VehicleSeat") and seat.Occupant == hum then ToyPhysicsUtil.FindTagged(seat,"IsVehicle") else nil
		if car then table.insert(excl,car) end
	end
	params.FilterDescendantsInstances = excl
	return params
end

function ToyPhysicsUtil.RaycastAim(player: Player, origin: Vector3, unitDir: Vector3, range: number, ignore: { Instance }): RaycastResult?
	return workspace:Raycast(origin, unitDir * range, ToyPhysicsUtil.AimParams(player, ignore))
end

function ToyPhysicsUtil.FindAimDummy(origin: Vector3, unitDir: Vector3, range: number, minDot: number?): (Model?, BasePart?)
	local dotLimit = minDot or 0.92
	local best: Model?, bestRoot: BasePart?, bestDist = nil, nil, range
	for _, d in ToyPhysicsUtil.GetDummies() do
		local r = ToyPhysicsUtil.GetRoot(d)
		if r then
			local delta = r.Position - origin
			local dist = delta.Magnitude
			if dist > 0.5 and dist <= bestDist and delta.Unit:Dot(unitDir) >= dotLimit then
				best, bestRoot, bestDist = d, r, dist
			end
		end
	end
	return best, bestRoot
end

function ToyPhysicsUtil.MakePart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, mat: Enum.Material, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.Color, p.Material = name, shape, size, color, mat
	p.CanCollide, p.CFrame, p.Parent = false, cf, parent
	return p
end

function ToyPhysicsUtil.MakeAtt(name: string, parent: Instance, pos: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	if pos then a.Position = pos end
	a.Parent = parent
	return a
end

function ToyPhysicsUtil.WeldTo(part: BasePart, target: BasePart)
	if target.Anchored then part.Anchored = true; return end
	part.Anchored = false
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = target, part, part
end

function ToyPhysicsUtil.MakeRope(att0: Attachment, att1: Attachment, len: number, thick: number, color: BrickColor, parent: Instance): RopeConstraint
	local r = Instance.new("RopeConstraint")
	r.Attachment0, r.Attachment1, r.Length = att0, att1, len
	r.Visible, r.Thickness, r.Color, r.Parent = true, thick, color, parent
	return r
end

function ToyPhysicsUtil.MakeForce(att: Attachment, force: Vector3, relTo: Enum.ActuatorRelativeTo, atCom: boolean, parent: Instance): VectorForce
	local vf = Instance.new("VectorForce")
	vf.Attachment0, vf.Force, vf.RelativeTo, vf.ApplyAtCenterOfMass, vf.Parent = att, force, relTo, atCom, parent
	return vf
end

function ToyPhysicsUtil.IsLooseProp(part: BasePart): boolean
	if part.Anchored or part.AssemblyMass >= 65 then return false end
	if ToyPhysicsUtil.FindTagged(part, "IsDummy") then return false end
	if part.Parent and Players:GetPlayerFromCharacter(part.Parent) then return false end
	return true
end

function ToyPhysicsUtil.EnterRagdoll(deps: ToyDeps, dummy: Model, dur: number, imp: Vector3?, part: BasePart?, hitPos: Vector3?)
	local rig = deps.RagdollRig
	if rig and type(rig.EnterRagdoll) == "function" then rig.EnterRagdoll(dummy, dur, imp, part, hitPos) end
end

function ToyPhysicsUtil.ApplyDamage(deps: ToyDeps, dummy: Model, partOrLimb: BasePart | string, dmg: number, imp: Vector3?, attacker: Player?)
	local ld = deps.LimbDamage
	if ld and type(ld.ApplyLimbDamage) == "function" then ld.ApplyLimbDamage(dummy, partOrLimb, dmg, imp, attacker) end
end

function ToyPhysicsUtil.AlertNearby(deps: ToyDeps, pos: Vector3, radius: number, kind: string, instigator: Instance?, victim: Model?)
	local nb = deps.NpcBrain
	if nb and type(nb.AlertNearby) == "function" then nb.AlertNearby(pos, radius, kind, instigator, victim) end
end

function ToyPhysicsUtil.RadialDummyBlast(deps: ToyDeps, pos: Vector3, radius: number, speed: number, dmg: number, dur: number, player: Player?): number
	local hits = 0
	ToyPhysicsUtil.ForEachDummyNear(pos, radius, function(d, root, delta)
		hits += 1
		local outUnit = if delta.Magnitude > 0.1 then delta.Unit else Vector3.yAxis
		local blast = (outUnit + Vector3.new(0, 0.6, 0)).Unit * speed
		ToyPhysicsUtil.EnterRagdoll(deps, d, dur, blast, root)
		d:SetAttribute("_PendingHitKind", "Explosion")
		d:SetAttribute("_PendingHitPos", root.Position - outUnit * 0.45)
		d:SetAttribute("_PendingHitNormal", -outUnit)
		ToyPhysicsUtil.ApplyDamage(deps, d, "Torso", dmg, blast, player)
	end)
	return hits
end

return ToyPhysicsUtil
