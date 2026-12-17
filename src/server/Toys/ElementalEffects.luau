--!strict
-- Systemic elemental weapon effects: OilThrower puddles/slips, Flamethrower + OilInferno combo, FreezeRay encase/shatter.
local Debris = game:GetService("Debris")
local Util = require(script.Parent:WaitForChild("ToyPhysicsUtil") :: ModuleScript)

type FreezeRecord = { Ice: BasePart, Conn: RBXScriptConnection?, Token: number }
local MAX_OIL_PUDDLES, OIL_LIFE, FREEZE_LIFE = 10, 16, 8
local OIL_RADIUS = 5.6
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local ElementalEffects = {}
local function combo(player: Player, label: string)
	if player.Parent then Remotes.get(Remotes.Names.ToastEvent):FireClient(player,"Combo x2 • "..label,"Reward") end
end
local oilPuddles: { BasePart } = {}
local frozenMap: { [Model]: FreezeRecord } = {}
local freezeSeq = 0
local function clearFreeze(dummy: Model)
	local rec = frozenMap[dummy]
	if not rec then return end
	frozenMap[dummy] = nil
	if rec.Conn then rec.Conn:Disconnect() end
	if rec.Ice.Parent then rec.Ice:Destroy() end
	if dummy.Parent then dummy:SetAttribute("IsFrozen", false) end
end
local function shatterDummy(deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (), dummy: Model, hitPart: BasePart?, attacker: Player?)
	if not frozenMap[dummy] then return end
	local root = hitPart or Util.GetRoot(dummy)
	local pos = if root then root.Position else dummy:GetPivot().Position
	clearFreeze(dummy)
	local burst = Vector3.new(math.random(-10, 10), 22, math.random(-10, 10)).Unit * 62
	Util.EnterRagdoll(deps, dummy, 4.8, burst, root)
	Util.ApplyDamage(deps, dummy, root or "Torso", 65, burst, attacker)
	Util.ApplyDamage(deps, dummy, "Torso", 30, nil, attacker)
	fireFx("IceShatter", pos, nil, nil)
	if deps.OnStuntEvent then deps.OnStuntEvent(attacker, "IceShatter", { Position = pos }) end
end

function ElementalEffects.ShatterMelee(deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (), d:Model, part:BasePart, player:Player)
	if not frozenMap[d] then return end
	shatterDummy(deps, fireFx, d, part, player)
	combo(player,"Ice shatter!")
end

function ElementalEffects.UseOilThrower(
	deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (),
	folder: Folder, player: Player, origin: Vector3, dir: Vector3, range: number
)
	local hit = Util.RaycastAim(player, origin, dir, range, { folder })
	local splashPos = if hit then hit.Position else origin + dir * math.min(range, 24)
	local gHit = Util.RaycastAim(player, splashPos + Vector3.new(0, 2, 0), -Vector3.yAxis, 26, { folder })
	local gPos = if gHit then gHit.Position else Vector3.new(splashPos.X, 0.2, splashPos.Z)

	for i = #oilPuddles, 1, -1 do if not oilPuddles[i].Parent then table.remove(oilPuddles, i) end end
	while #oilPuddles >= MAX_OIL_PUDDLES do
		local old = table.remove(oilPuddles, 1)
		if old and old.Parent then old:Destroy() end
	end

	local cf = CFrame.new(gPos.X, gPos.Y + 0.22, gPos.Z) * CFrame.Angles(0, 0, math.rad(90))
	local puddle = Util.MakePart("OilPuddle", Enum.PartType.Cylinder, Vector3.new(0.22, 11, 11), Color3.fromRGB(16, 18, 22), Enum.Material.Glass, cf, folder)
	puddle.Anchored, puddle.CanQuery, puddle.Reflectance, puddle.Transparency = true, false, 0.35, 0.08
	puddle:SetAttribute("IsOilPuddle", true)
	Debris:AddItem(puddle, OIL_LIFE)
	table.insert(oilPuddles, puddle)

	local now = os.clock()
	Util.ForEachDummyNear(gPos, 7, function(d, r)
		d:SetAttribute("IsOiled", true)
		d:SetAttribute("OiledUntil", now + 18)
		Util.EnterRagdoll(deps, d, 2.8, (dir + Vector3.new(0, 0.2, 0)).Unit * 28, r)
	end)
	fireFx("OilSplash", gPos, dir, nil)
end
local function triggerOilInferno(deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (), folder: Folder, player: Player, boomPos: Vector3)
	local chain = {}
	for i = #oilPuddles, 1, -1 do
		local p = oilPuddles[i]
		if not p.Parent or (p.Position - boomPos).Magnitude <= 18 then
			if p.Parent then table.insert(chain,p.Position); p:Destroy() end
			table.remove(oilPuddles, i)
		end
	end
	local hits = 0
	Util.ForEachDummyNear(boomPos, 24, function(d, r, delta)
		hits += 1
		d:SetAttribute("IsOiled", false)
		local blast = ((if delta.Magnitude > 0.1 then delta.Unit else Vector3.yAxis) + Vector3.new(0, 0.65, 0)).Unit * 105
		Util.EnterRagdoll(deps, d, 5.5, blast, r)
		Util.ApplyDamage(deps, d, "Torso", 55, blast, player)
		Util.ApplyDamage(deps, d, "Head", 25, nil, player)
	end)
	local params = OverlapParams.new()
	params.MaxParts, params.FilterType, params.FilterDescendantsInstances = 24, Enum.RaycastFilterType.Exclude, { folder }
	for _, part in workspace:GetPartBoundsInRadius(boomPos, 22, params) do
		if not part.Anchored and not Util.FindTagged(part, "IsDummy") then
			local delta = part.Position - boomPos
			local push = ((if delta.Magnitude > 0.1 then delta.Unit else Vector3.yAxis) + Vector3.new(0, 0.6, 0)).Unit
			local mult = if Util.FindTagged(part, "IsVehicle") then 48 else 60
			part:ApplyImpulse(push * math.clamp(part.AssemblyMass * mult, 80, 9500))
		end
	end
	Util.AlertNearby(deps, boomPos, 52, "Explosion", player)
	fireFx("OilInferno", boomPos, nil, chain)
	require(script.Parent.Parent.AI.CityLife).react("Explosion",boomPos,player)
	combo(player,"Oil flash!")
	if deps.OnStuntEvent then deps.OnStuntEvent(player, "OilFireCombo", { Position = boomPos, HitCount = hits }) end
end

function ElementalEffects.Ignite(deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (), folder:Folder, player:Player, pos:Vector3, radius:number)
	require(script.Parent.Parent.AI.CityLife).react("Explosion",pos,player)
	for _,p in oilPuddles do
		if p.Parent and (p.Position-pos).Magnitude<=radius then triggerOilInferno(deps,fireFx,folder,player,p.Position);return end
	end
	for _,d in Util.GetDummies() do
		local body=Util.GetRoot(d)
		if body and d:GetAttribute("IsOiled") and (body.Position-pos).Magnitude<=radius then triggerOilInferno(deps,fireFx,folder,player,body.Position);return end
	end
end

function ElementalEffects.UseFlamethrower(
	deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (),
	folder: Folder, player: Player, origin: Vector3, dir: Vector3, range: number
)
	fireFx("FlameJet", origin, dir, nil)
	Util.AlertNearby(deps, origin + dir * 12, 34, "Fire", player)
	local infernoPos: Vector3? = nil
	for _, p in oilPuddles do
		if p.Parent then
			local delta = p.Position - origin
			if delta.Magnitude <= range + 5 and (delta.Magnitude < 6 or delta.Unit:Dot(dir) >= 0.55) then
				infernoPos = p.Position; break
			end
		end
	end
	for _, d in Util.GetDummies() do
		local r = Util.GetRoot(d)
		if r then
			local delta = r.Position - origin
			if delta.Magnitude <= range and (delta.Magnitude < 6 or delta.Unit:Dot(dir) >= 0.62) then
				if d:GetAttribute("IsOiled") == true and not infernoPos then infernoPos = r.Position end
				local f = Instance.new("Fire"); f.Size, f.Heat, f.Parent = 5, 10, r
				Debris:AddItem(f, 4)
				Util.ApplyDamage(deps, d, "Torso", 14, dir * 18, player)
			end
		end
	end
	if infernoPos then triggerOilInferno(deps, fireFx, folder, player, infernoPos) end
end

function ElementalEffects.UseFreezeRay(
	deps: Util.ToyDeps, fireFx: (string, Vector3, Vector3?, any?) -> (),
	folder: Folder, player: Player, origin: Vector3, dir: Vector3, range: number
)
	local hit = Util.RaycastAim(player, origin, dir, range, { folder })
	local dummy = if hit then Util.FindTagged(hit.Instance, "IsDummy") else nil
	local targetPart: BasePart? = if hit and hit.Instance:IsA("BasePart") then hit.Instance else nil
	if not dummy then dummy, targetPart = Util.FindAimDummy(origin, dir, range) end
	fireFx("FreezeBeam", origin, dir, if hit then hit.Position elseif targetPart then targetPart.Position else origin + dir * range)
	if not dummy then return end
	if dummy:GetAttribute("IsFrozen") == true then shatterDummy(deps, fireFx, dummy, targetPart, player); return end

	local torso = (dummy:FindFirstChild("Torso") or Util.GetRoot(dummy)) :: BasePart?
	if not torso then return end
	local ice = Util.MakePart("FreezeBlock", Enum.PartType.Block, Vector3.new(3.6, 5.6, 2.8), Color3.fromRGB(115, 225, 255), Enum.Material.Ice, torso.CFrame, folder)
	ice.Transparency, ice.CanCollide = 0.42, true
	ice.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.01, 0.25, 100, 1)
	Util.WeldTo(ice, torso)

	freezeSeq += 1
	local token, createdAt = freezeSeq, os.clock()
	local conn = ice.Touched:Connect(function(other: BasePart)
		if os.clock() - createdAt < 0.35 or other:IsDescendantOf(dummy) then return end
		local rel = (ice.AssemblyLinearVelocity - other.AssemblyLinearVelocity).Magnitude
		if ice.AssemblyLinearVelocity.Magnitude > 38 or rel > 38 then shatterDummy(deps, fireFx, dummy, torso, player) end
	end)
	frozenMap[dummy] = { Ice = ice, Conn = conn, Token = token }
	dummy:SetAttribute("IsFrozen", true)
	Util.EnterRagdoll(deps, dummy, 7.0, dir * 36, torso)
	Debris:AddItem(ice, FREEZE_LIFE + 0.5)
	task.delay(FREEZE_LIFE, function()
		local rec = frozenMap[dummy]
		if rec and rec.Token == token then clearFreeze(dummy) end
	end)
end

function ElementalEffects.StepOilSlips(deps: Util.ToyDeps)
	local now = os.clock()
	for d in frozenMap do if not d.Parent then clearFreeze(d) end end
	for i = #oilPuddles, 1, -1 do if not oilPuddles[i].Parent then table.remove(oilPuddles, i) end end
	for _, d in Util.GetDummies() do
		local untilT = d:GetAttribute("OiledUntil") :: number?
		if untilT and now > untilT then d:SetAttribute("IsOiled", false); d:SetAttribute("OiledUntil", nil) end
		if #oilPuddles == 0 or d:GetAttribute("IsRagdolled") == true then continue end
		local r = Util.GetRoot(d)
		if not r then continue end
		for _, p in oilPuddles do
			local dPos = r.Position - p.Position
			if math.abs(dPos.Y) < 4 and Vector2.new(dPos.X, dPos.Z).Magnitude <= OIL_RADIUS then
				d:SetAttribute("IsOiled", true)
				d:SetAttribute("OiledUntil", now + 18)
				Util.EnterRagdoll(deps, d, 2.8, r.CFrame.LookVector * 30 + Vector3.new(0, 8, 0), r)
				break
			end
		end
	end
end

function ElementalEffects.ClearAll()
	for _, p in oilPuddles do if p.Parent then p:Destroy() end end
	table.clear(oilPuddles)
	for d in frozenMap do clearFreeze(d) end
end

return ElementalEffects
