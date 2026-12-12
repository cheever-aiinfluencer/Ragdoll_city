--!strict
-- Executes active server physics & entities for the 4 Slice 5 City Chaos Breaches.

local Debris, Players, ReplicatedStorage = game:GetService("Debris"), game:GetService("Players"), game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[BreachEventsRunner] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Types = require(Shared:WaitForChild("Types", 10))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10))

export type RunnerDeps = {
	DummySpawner: { SpawnDummy: (arch: string, pos: any, zone: string?) -> Model?, DespawnDummy: (m: Model) -> (), GetActiveDummies: () -> { Model } }?,
	RagdollRig: { EnterRagdoll: (m: Model, dur: number?) -> () }?,
	LimbDamage: { ApplyLimbDamage: (m: Model, limb: string, dmg: number, imp: Vector3?, attacker: Player?) -> () }?,
	NpcBrain: { TriggerAggro: (npc: Model, target: Instance) -> (), AlertNearby: (origin: Vector3, r: number, t: string, inst: Instance?) -> () }?,
	ProvocationService: { EmitBark: (npc: Model, cat: string, text: string?) -> () }?,
	BroadcastFx: (eventKind: string, payload: { [string]: any }) -> (),
}

local ZERO_G_BARKS = { "MY FEET! WHERE'S THE FLOOR?!", "WHO TURNED OFF GRAVITY?!", "I'M FLOATING AWAY!! HELP!", "AAAAH I CAN SEE MY HOUSE!" }
local SWARM_BARKS = { "SWARM TIME! GET 'EM!", "CHAOS MOB ON MAIN STREET!", "TOO MANY OF US! RUN!", "EVERYBODY SCRAMBLE!!" }
local BreachEventsRunner = {}

local function getRoot(m: Model?): BasePart?
	local p = if m and m.Parent then (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")) else nil
	return if p and p:IsA("BasePart") then p else nil
end
local function randVec(rx: number, yMin: number, ySpan: number, rz: number): Vector3
	return Vector3.new((math.random() - 0.5) * rx, yMin + math.random() * ySpan, (math.random() - 0.5) * rz)
end
local function spawnAt(deps: RunnerDeps, arch: string, pos: Vector3): Model?
	local m = if deps.DummySpawner then deps.DummySpawner.SpawnDummy(arch, nil, "Street") else nil
	if m and m.Parent then m:PivotTo(CFrame.new(pos)) end
	return m
end
local function despawn(deps: RunnerDeps, m: Model?)
	if m and m.Parent then if deps.DummySpawner then deps.DummySpawner.DespawnDummy(m) else m:Destroy() end end
end
local function addHL(parent: Instance, fill: Color3, out: Color3, tr: number): Highlight
	local hl = Instance.new("Highlight"); hl.FillColor, hl.OutlineColor, hl.FillTransparency, hl.Parent = fill, out, tr, parent; return hl
end
local function aggroNearest(deps: RunnerDeps, npc: Model, origin: Vector3)
	if not deps.NpcBrain then return end
	local best: Instance?, bestD = nil, 90
	for _, p in Players:GetPlayers() do
		local r = getRoot(p.Character); if r and (r.Position - origin).Magnitude < bestD then best, bestD = p, (r.Position - origin).Magnitude end
	end
	if not best then
		local folder = workspace:FindFirstChild("Dummies")
		for _, c in (if folder then folder:GetChildren() else {} :: { Instance }) do
			local r = if c:IsA("Model") and c ~= npc and c:GetAttribute("IsDummy") == true then getRoot(c) else nil
			if r and (r.Position - origin).Magnitude < bestD then best, bestD = c, (r.Position - origin).Magnitude end
		end
	end
	if best then deps.NpcBrain.TriggerAggro(npc, best) end
end

local function blastDummies(deps: RunnerDeps, origin: Vector3, rad: number, force: number, up: number, dmg: number, dur: number, exclude: Model?)
	if not deps.DummySpawner then return end
	for _, d in deps.DummySpawner.GetActiveDummies() do
		local r = if d ~= exclude then getRoot(d) else nil
		if r and (r.Position - origin).Magnitude <= rad then
			local delta = r.Position - origin
			local imp = (if delta.Magnitude > 0.1 then delta.Unit else Vector3.new(0, 1, 0)) * force + Vector3.new(0, up, 0)
			if deps.RagdollRig then deps.RagdollRig.EnterRagdoll(d, dur) end
			if deps.LimbDamage then deps.LimbDamage.ApplyLimbDamage(d, "Torso", dmg, imp, nil) end
			r.AssemblyLinearVelocity = imp
		end
	end
end

local function pushProps(origin: Vector3, rad: number, velFn: (BasePart) -> Vector3, maxParts: number)
	local params = OverlapParams.new(); params.MaxParts = maxParts * 2
	local moved = 0
	for _, part in workspace:GetPartBoundsInRadius(origin, rad, params) do
		if moved >= maxParts then break end
		if not part.Anchored and part:GetAttribute("BreachMeteor") ~= true then
			local anc = part:FindFirstAncestorOfClass("Model")
			if not (anc and (anc:GetAttribute("IsDummy") == true or Players:GetPlayerFromCharacter(anc) ~= nil)) then
				part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = velFn(part), randVec(10, -5, 10, 10)
				moved += 1
			end
		end
	end
end

local function runZeroGOutage(deps: RunnerDeps): () -> ()
	local active, savedG = true, workspace.Gravity
	workspace.Gravity = 10
	local forces: { Instance } = {}
	local function floatPart(part: BasePart, liftMult: number)
		local att = Instance.new("Attachment")
		att.Name, att.Parent = "StreetZeroGAtt", part
		local vf = Instance.new("VectorForce")
		vf.Name, vf.Attachment0, vf.RelativeTo, vf.ApplyAtCenterOfMass = "StreetZeroGForce", att, Enum.ActuatorRelativeTo.World, true
		vf.Force = Vector3.new(0, part.AssemblyMass * workspace.Gravity * liftMult, 0)
		vf.Parent = part
		table.insert(forces, att); table.insert(forces, vf)
	end
	local barked = 0
	for _, d in (if deps.DummySpawner then deps.DummySpawner.GetActiveDummies() else {} :: { Model }) do
		local r = getRoot(d)
		if r then
			floatPart(r, 0.96)
			r.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 4, 3.2 + math.random() * 2.2, (math.random() - 0.5) * 4)
			r.AssemblyAngularVelocity = Vector3.new((math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.4, (math.random() - 0.5) * 1.2)
			if barked < 2 and deps.ProvocationService then
				barked += 1; deps.ProvocationService.EmitBark(d, "Panic", ZERO_G_BARKS[math.random(1, #ZERO_G_BARKS)])
			end
		end
	end
	pushProps(WorldAnchors.Street.Center, 95, function() return Vector3.new((math.random() - 0.5) * 3, 2.8 + math.random() * 2, (math.random() - 0.5) * 3) end, 18)
	return function()
		if not active then return end
		active = false
		for _, inst in forces do if inst.Parent then inst:Destroy() end end
		table.clear(forces)
		workspace.Gravity = savedG
	end
end
local function runGiantMutantBreach(deps: RunnerDeps): () -> ()
	local active, titanPos = true, Vector3.new(0, 5, -14)
	local titan, hl: Highlight? = spawnAt(deps, "Hothead", titanPos), nil
	if titan then
		titan.Name = "GiantTitan"; titan:SetAttribute("BreachEntity", "GiantTitan"); titan:SetAttribute("IsGiantBoss", true); titan:SetAttribute("VoicePitchMult", 0.62)
		pcall(function() titan:ScaleTo(2.3) end); titan:PivotTo(CFrame.new(0, 7.0, -14))
		for _, d in titan:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.Color = Color3.fromRGB(168, 68, 255); if d.Name == "Torso" or d.Name == "Head" then d.Material = Enum.Material.Neon end
			end
		end
		local hum = titan:FindFirstChildOfClass("Humanoid"); if hum then hum.MaxHealth, hum.Health, hum.WalkSpeed, hum.DisplayName = 480, 480, 14, "GIANT TITAN" end
		hl = addHL(titan, Color3.fromRGB(172, 62, 255), Color3.fromRGB(120, 255, 165), 0.45)
		if deps.ProvocationService then deps.ProvocationService.EmitBark(titan, "FightStart", "TITAN LOOSE ON MAIN STREET! SMASH EVERYTHING!") end
		aggroNearest(deps, titan, titanPos); deps.BroadcastFx("TitanShockwave", { Position = titanPos, Radius = 24 })
	end
	local loop = task.spawn(function()
		while active and titan and titan.Parent do
			task.wait(3.8)
			local tRoot = if active then getRoot(titan) else nil; if not tRoot then break end
			local o = tRoot.Position
			deps.BroadcastFx("TitanShockwave", { Position = o, Radius = 24 })
			blastDummies(deps, o, 24, 58, 36, 26, 3.0, titan)
			pushProps(o, 22, function(p) local d = p.Position - o; return (if d.Magnitude > 0.1 then d.Unit else Vector3.new(0, 1, 0)) * 52 + Vector3.new(0, 32, 0) end, 16)
			if deps.NpcBrain and titan then deps.NpcBrain.AlertNearby(o, 48, "Explosion", titan); aggroNearest(deps, titan, o) end
		end
	end)
	return function() if active then active = false; pcall(task.cancel, loop); if hl and hl.Parent then hl:Destroy() end; despawn(deps, titan) end end
end

local function runSwarmOutbreak(deps: RunnerDeps): () -> ()
	local active, spawned, cap, anchors = true, {} :: { Model }, GameConfig.Limits.MaxActiveDummies + 4, WorldAnchors.DummySpawns.Street
	for i = 1, 5 do
		if deps.DummySpawner and #deps.DummySpawner.GetActiveDummies() >= cap then break end
		local pos = anchors[(i - 1) % #anchors + 1] + randVec(10, 0.5, 0, 8)
		local m = spawnAt(deps, if i % 2 == 1 then "Hothead" else "Coward", pos)
		if m then
			m:SetAttribute("BreachEntity", "SwarmMob"); table.insert(spawned, m)
			local hum = m:FindFirstChildOfClass("Humanoid"); if hum then hum.WalkSpeed = 24 end
			addHL(m, Color3.fromRGB(255, 165, 35), Color3.fromRGB(255, 235, 110), 0.65)
			if deps.ProvocationService then deps.ProvocationService.EmitBark(m, "FightStart", SWARM_BARKS[(i - 1) % #SWARM_BARKS + 1]) end
			aggroNearest(deps, m, pos); if deps.NpcBrain then deps.NpcBrain.AlertNearby(pos, 60, "Brawl", m) end
		end
	end
	local loop = task.spawn(function()
		while active do
			task.wait(2.5); if not active then break end
			for _, m in spawned do
				local r = getRoot(m)
				if r then
					local hum = m:FindFirstChildOfClass("Humanoid"); if hum then hum.WalkSpeed = 24 end
					if math.random() < 0.6 then aggroNearest(deps, m, r.Position) end
					if deps.ProvocationService and math.random() < 0.45 then deps.ProvocationService.EmitBark(m, "Provoke", SWARM_BARKS[math.random(1, #SWARM_BARKS)]) end
				end
			end
		end
	end)
	return function() if active then active = false; pcall(task.cancel, loop); for _, m in spawned do despawn(deps, m) end; table.clear(spawned) end end
end

local function runMeteorStrike(deps: RunnerDeps): () -> ()
	local active, meteors, delays = true, {} :: { BasePart }, {} :: { thread }
	local loop = task.spawn(function()
		while active do
			local players, targetPos = Players:GetPlayers(), randVec(120, 0.5, 0, 36)
			if #players > 0 and math.random() < 0.65 then
				local r = getRoot(players[math.random(1, #players)].Character)
				if r then targetPos = Vector3.new(r.Position.X + (math.random() - 0.5) * 34, math.max(0.5, r.Position.Y - 2.5), r.Position.Z + (math.random() - 0.5) * 34) end
			elseif math.random() < 0.4 then
				local pts = WorldAnchors.Districts.BreachDropPoints; targetPos = pts[math.random(1, #pts)] + randVec(24, 0, 0, 24)
			end
			deps.BroadcastFx("MeteorWarn", { Position = targetPos, Radius = 14 })
			table.insert(delays, task.delay(1.4, function()
				if not active then return end
				for i = #meteors, 1, -1 do if not meteors[i].Parent then table.remove(meteors, i) end end
				if #meteors >= GameConfig.Breaches.MaxActiveMeteors then return end
				local spawnPos, rock = targetPos + randVec(10, 65, 0, 10), Instance.new("Part")
				rock.Name, rock.Shape, rock.Size, rock.Material, rock.Color, rock.Position = "BreachMeteor", Enum.PartType.Ball, Vector3.new(6.4, 6.4, 6.4), Enum.Material.Neon, Color3.fromRGB(255, 92, 32), spawnPos
				rock:SetAttribute("BreachMeteor", true)
				local f = Instance.new("Fire"); f.Size, f.Heat, f.Parent = 9, 14, rock
				local l = Instance.new("PointLight"); l.Color, l.Brightness, l.Range, l.Parent = Color3.fromRGB(255, 115, 40), 3, 28, rock
				rock.Parent = workspace; rock.AssemblyLinearVelocity = (targetPos - spawnPos).Unit * 115; table.insert(meteors, rock); Debris:AddItem(rock, 5)
				local hit, conn: RBXScriptConnection? = false, nil
				local function onHit(pos: Vector3)
					if hit or not active then return end
					hit = true; if conn then conn:Disconnect() end
					deps.BroadcastFx("MeteorImpact", { Position = pos, Radius = 18 })
					if rock.Parent then rock.Material, rock.Color = Enum.Material.Slate, Color3.fromRGB(58, 36, 30) end
					blastDummies(deps, pos, 18, 68, 44, 42, 3.6, nil)
					if deps.NpcBrain then deps.NpcBrain.AlertNearby(pos, 50, "Explosion", nil) end
				end
				conn = rock.Touched:Connect(function(o: BasePart) if o:GetAttribute("BreachMeteor") ~= true then onHit(rock.Position) end end)
				task.delay(0.75, function() onHit(targetPos) end)
			end))
			task.wait(2.8)
		end
	end)
	return function()
		if not active then return end
		active = false; pcall(task.cancel, loop)
		for _, t in delays do pcall(task.cancel, t) end; table.clear(delays)
		for _, rock in meteors do if rock.Parent then rock:Destroy() end end; table.clear(meteors)
	end
end

local RUNNERS: { [Types.BreachId]: (RunnerDeps) -> () -> () } = { ZeroGOutage = runZeroGOutage, GiantMutantBreach = runGiantMutantBreach, SwarmOutbreak = runSwarmOutbreak, MeteorStrike = runMeteorStrike }
function BreachEventsRunner.StartBreach(breachId: Types.BreachId, deps: RunnerDeps): () -> ()
	local fn = RUNNERS[breachId]; return if fn then fn(deps) else function() end
end
return BreachEventsRunner
