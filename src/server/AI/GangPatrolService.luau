--!strict
-- Spawns 2 rival street gangs (Crimson Vipers & Violet Kings) with faction Lowriders,
-- welded streetwear gear, turf defense aggro, and autonomous rival physics brawls.

local Players, ReplicatedStorage = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

export type GangPatrolDeps = {
	DummySpawner: any?, NpcBrain: any?, ProvocationService: any?,
	VehicleFactory: any?, SandboxRulesService: any?, RagdollRig: any?, LimbDamage: any?,
}
type GangSpec = {
	Id: string, Name: string, PillText: string, Color: Color3, TextColor: Color3, CarColor: Color3,
	CarCF: CFrame, Spawns: { CFrame }, DefenseLines: { string }, RivalLines: { string },
}
type MemberRec = {
	Model: Model, Gang: GangSpec, LastHealth: number, LastHitAt: number,
	WasRagdolled: boolean, WasFighting: boolean, NextBarkAt: number, NextShoveAt: number, NextAlertAt: number,
}

local TICK_SEC, STARTUP_DELAY_SEC, ALERT_RADIUS, RIVAL_RADIUS, BRAWL_RANGE = 0.8, 1.5, 36, 26, 8.5
local BARK_CD, SHOVE_CD, ALERT_CD = 4.2, 1.5, 3.0
local SHADE_LENS, SHADE_FRAME, GOLD_CHAIN = Color3.fromRGB(16, 18, 22), Color3.fromRGB(22, 24, 28), Color3.fromRGB(238, 192, 54)
local CAR_BODY_PARTS = { BodyShell = true, Hood = true, TrunkDeck = true }

-- Spread rival gang turf out across East Docks & West Industrial with 1 scout each on East/West Main
local GANGS: { GangSpec } = {
	{ Id = "CrimsonVipers", Name = "CRIMSON VIPERS", PillText = "VIPERS", Color = Color3.fromRGB(205, 28, 42), TextColor = Color3.fromRGB(255, 118, 128), CarColor = Color3.fromRGB(168, 24, 34),
		CarCF = CFrame.new(395, 2.4, 72) * CFrame.Angles(0, math.rad(180), 0),
		Spawns = {
			CFrame.new(408, 3.0, 66) * CFrame.Angles(0, math.rad(90), 0),
			CFrame.new(410, 3.0, 78) * CFrame.Angles(0, math.rad(110), 0),
			CFrame.new(124, 3.0, 23) * CFrame.Angles(0, math.rad(90), 0),
		},
		DefenseLines = { "Wrong block, fool!", "Vipers, roll out!", "You just stepped on Vipers turf!" },
		RivalLines = { "Kings on OUR block?! Get 'em!", "Violet Kings are cooked!", "Vipers run the East Docks!" } },
	{ Id = "VioletKings", Name = "VIOLET KINGS", PillText = "KINGS", Color = Color3.fromRGB(132, 46, 214), TextColor = Color3.fromRGB(206, 152, 255), CarColor = Color3.fromRGB(108, 36, 178),
		CarCF = CFrame.new(-395, 2.4, 120) * CFrame.Angles(0, math.rad(0), 0),
		Spawns = {
			CFrame.new(-408, 3.0, 114) * CFrame.Angles(0, math.rad(-90), 0),
			CFrame.new(-410, 3.0, 126) * CFrame.Angles(0, math.rad(-110), 0),
			CFrame.new(-124, 3.0, 23) * CFrame.Angles(0, math.rad(-90), 0),
		},
		DefenseLines = { "Step off Kings turf!", "Kings, jump this fool!", "Wrong block, fool!" },
		RivalLines = { "Vipers on OUR block?! Get 'em!", "Crimson Vipers are cooked!", "Kings run West Industrial!" } },
}

local GangPatrolService = {}
local depsRef: GangPatrolDeps, members: { MemberRec }, vehicles: { Model } = {}, {}, {}
local spawnGen, loopRunning = 0, false

local function getRoot(model: Model?): BasePart?
	local p = if model and model.Parent then (model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("UpperTorso")) else nil
	return if p and p:IsA("BasePart") then p else nil
end
local function isRagdolled(model: Model): boolean return model:GetAttribute("IsRagdolled") == true or model:GetAttribute("Ragdolled") == true end

local function weldGear(model: Model, anchor: BasePart, name: string, size: Vector3, color: Color3, relCF: CFrame, mat: Enum.Material?, trans: number?, refl: number?)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material, p.Transparency = name, size, color, mat or Enum.Material.SmoothPlastic, trans or 0
	if refl then p.Reflectance = refl end
	p.Anchored, p.CanCollide, p.Massless, p.CanQuery, p.CanTouch = false, false, true, false, false
	p.CastShadow, p.TopSurface, p.BottomSurface = (trans or 0) < 0.7 and math.max(size.X, size.Y, size.Z) >= 3 and size.X * size.Y * size.Z >= 6, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p:SetAttribute("IsDecorative", true); p:SetAttribute("NpcGear", true); p:SetAttribute("GangGear", true)
	p.CFrame, p.Parent = anchor.CFrame * relCF, model
	local w = Instance.new("WeldConstraint"); w.Part0, w.Part1, w.Parent = anchor, p, p
end

local function dressGangMember(model: Model, gang: GangSpec)
	-- Strip default Hothead decorative gear only; NEVER touch Head, Neck Motor6D, Face, or R15 limbs.
	for _, d in model:GetDescendants() do if d:IsA("BasePart") and d:GetAttribute("NpcGear") == true then d:Destroy() end end
	local head, upper = model:FindFirstChild("Head"), model:FindFirstChild("UpperTorso")
	if head and head:IsA("BasePart") then
		local hs = head.Size
		weldGear(model, head, "GangBandana", Vector3.new(hs.X * 0.99, hs.Y * 0.15, hs.Z * 0.99), gang.Color, CFrame.new(0, hs.Y * 0.36 + 0.12, 0), Enum.Material.Fabric)
		weldGear(model, head, "GangKnot", Vector3.new(0.16, 0.14, 0.12), gang.Color, CFrame.new(0, hs.Y * 0.34 + 0.12, hs.Z * 0.51), Enum.Material.Fabric)
		for _, sx in { -1, 1 } do
			weldGear(model, head, "GangTail" .. sx, Vector3.new(0.08, 0.30, 0.05), gang.Color, CFrame.new(sx * 0.09, hs.Y * 0.18 + 0.12, hs.Z * 0.53) * CFrame.Angles(math.rad(16), 0, sx * math.rad(18)), Enum.Material.Fabric)
			weldGear(model, head, "GangLens" .. sx, Vector3.new(hs.X * 0.30, hs.Y * 0.17, 0.04), SHADE_LENS, CFrame.new(sx * hs.X * 0.21, hs.Y * 0.04, -hs.Z * 0.535), Enum.Material.Glass, 0.22, 0.35)
			weldGear(model, head, "GangRim" .. sx, Vector3.new(hs.X * 0.32, 0.03, 0.045), SHADE_FRAME, CFrame.new(sx * hs.X * 0.21, hs.Y * 0.12, -hs.Z * 0.535))
		end
		weldGear(model, head, "GangBridge", Vector3.new(hs.X * 0.14, 0.035, 0.045), SHADE_FRAME, CFrame.new(0, hs.Y * 0.07, -hs.Z * 0.535))
		local bb = Instance.new("BillboardGui")
		bb.Name, bb.Adornee, bb.MaxDistance, bb.AlwaysOnTop, bb.LightInfluence = "GangTag", head, 42, false, 0
		bb.Size, bb.StudsOffset = UDim2.fromOffset(108, 18), Vector3.new(0, 1.55, 0)
		local pill = Instance.new("Frame")
		pill.Size, pill.BackgroundColor3, pill.BackgroundTransparency, pill.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(16, 18, 24), 0.16, 0
		local cr = Instance.new("UICorner"); cr.CornerRadius, cr.Parent = UDim.new(1, 0), pill
		local st = Instance.new("UIStroke"); st.Color, st.Thickness, st.Parent = gang.Color, 1.6, pill
		local lbl = Instance.new("TextLabel")
		lbl.Size, lbl.BackgroundTransparency, lbl.Text, lbl.Font, lbl.TextSize, lbl.TextColor3, lbl.Parent = UDim2.fromScale(1, 1), 1, gang.PillText, Enum.Font.GothamBlack, 11, gang.TextColor, pill
		pill.Parent, bb.Parent = bb, head
	end
	if upper and upper:IsA("BasePart") then
		local ts = upper.Size
		for _, sx in { -1, 1 } do weldGear(model, upper, "GoldChain" .. sx, Vector3.new(0.075, ts.Y * 0.42, 0.055), GOLD_CHAIN, CFrame.new(sx * ts.X * 0.13, ts.Y * 0.18, -ts.Z * 0.52) * CFrame.Angles(0, 0, sx * math.rad(-26)), Enum.Material.Metal, 0, 0.44) end
		weldGear(model, upper, "GoldPendant", Vector3.new(0.20, 0.22, 0.065), GOLD_CHAIN, CFrame.new(0, 0, -ts.Z * 0.53), Enum.Material.Metal, 0, 0.48)
		weldGear(model, upper, "GoldGem", Vector3.new(0.10, 0.10, 0.075), gang.Color, CFrame.new(0, 0, -ts.Z * 0.535), nil, 0, 0.25)
	end
	model:SetAttribute("IsGangMember", true); model:SetAttribute("GangId", gang.Id)
	model:SetAttribute("GangName", gang.Name)
	local r = getRoot(model)
	local turfDistrict = if r and r.Position.X >= 300 then "EastDocks" elseif r and r.Position.X <= -300 then "WestPrecinct" else "MainStreet"
	model:SetAttribute("HomeDistrict", turfDistrict)
end

local function emitGangBark(rec: MemberRec, lines: { string }, now: number)
	if now < rec.NextBarkAt or #lines == 0 then return end
	rec.NextBarkAt = now + BARK_CD
	local text = lines[math.random(1, #lines)]
	if depsRef.ProvocationService and type(depsRef.ProvocationService.EmitBark) == "function" then
		depsRef.ProvocationService.EmitBark(rec.Model, "FightStart", text); return
	end
	local payload: Types.VoiceLinePayload = { DummyId = tostring(rec.Model:GetAttribute("DummyId") or rec.Model.Name), Archetype = "Hothead", Category = "FightStart", Text = text, UseTTS = true }
	Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients(payload)
end

local function canFight(): boolean
	local sr = depsRef.SandboxRulesService
	local st = if sr and type(sr.GetState) == "function" then sr.GetState() else nil
	return (not st or st.Hostility ~= "Peaceful") and workspace:GetAttribute("SandboxHostility") ~= "Peaceful"
end
local function resolveAttackerChar(model: Model, origin: Vector3): Model?
	local uid = model:GetAttribute("LastAttackerUserId") or model:GetAttribute("GrabbedByUserId")
	local byId = if typeof(uid) == "number" then Players:GetPlayerByUserId(uid) else nil
	if byId and byId.Character then return byId.Character end
	local best: Model?, bestD = nil, 48
	for _, plr in Players:GetPlayers() do
		local r = getRoot(plr.Character)
		if plr.Character and r and (r.Position - origin).Magnitude < bestD then best, bestD = plr.Character, (r.Position - origin).Magnitude end
	end
	return best
end

local function shoveRival(attacker: MemberRec, victim: MemberRec, aRoot: BasePart, vRoot: BasePart, now: number)
	if now < attacker.NextShoveAt then return end
	attacker.NextShoveAt = now + SHOVE_CD
	victim.Model:SetAttribute("LastGangBrawlAt", now)
	emitGangBark(attacker, attacker.Gang.RivalLines, now)
	local diff = vRoot.Position - aRoot.Position
	local dir = if diff.Magnitude > 0.1 then diff.Unit else aRoot.CFrame.LookVector
	local imp = (dir + Vector3.new(0, 0.4, 0)).Unit * GameConfig.Melee.ShoveImpulse
	if depsRef.LimbDamage and type(depsRef.LimbDamage.ApplyLimbDamage) == "function" then depsRef.LimbDamage.ApplyLimbDamage(victim.Model, "Torso", 18, imp)
	elseif depsRef.RagdollRig and type(depsRef.RagdollRig.EnterRagdoll) == "function" then depsRef.RagdollRig.EnterRagdoll(victim.Model, 2.2, imp * math.clamp(vRoot.AssemblyMass, 1, 20)) end
	if not vRoot.Anchored then vRoot:ApplyImpulse(imp * math.clamp(vRoot.AssemblyMass, 1, 22)) end
	if depsRef.NpcBrain and type(depsRef.NpcBrain.TriggerAggro) == "function" then depsRef.NpcBrain.TriggerAggro(attacker.Model, victim.Model) end
end

local function stepGangLoop()
	local now = os.clock()
	for i = #members, 1, -1 do if not members[i].Model.Parent then table.remove(members, i) end end
	if not canFight() then return end
	for _, rec in members do
		local root, hum = getRoot(rec.Model), rec.Model:FindFirstChildOfClass("Humanoid")
		if not root or not hum then continue end
		local rag, hitAt, fighting = isRagdolled(rec.Model), tonumber(rec.Model:GetAttribute("LastHitAt")) or 0, rec.Model:GetAttribute("Mood") == "Fighting"
		local brawlHit = (now - (tonumber(rec.Model:GetAttribute("LastGangBrawlAt")) or -99)) < 2.0
		local explicit = rec.Model:GetAttribute("LastAttackerUserId") ~= nil or rec.Model:GetAttribute("GrabbedByUserId") ~= nil
		local hurt = hum.Health < rec.LastHealth - 0.5 or hitAt > rec.LastHitAt or (rag and not rec.WasRagdolled) or (fighting and not rec.WasFighting)
		rec.LastHealth, rec.LastHitAt, rec.WasRagdolled, rec.WasFighting = hum.Health, math.max(rec.LastHitAt, hitAt), rag, fighting
		if hurt and now >= rec.NextAlertAt and (explicit or not brawlHit) then
			local attacker = resolveAttackerChar(rec.Model, root.Position)
			if attacker then
				rec.NextAlertAt = now + ALERT_CD
				local barked = false
				for _, ally in members do
					local aRoot = getRoot(ally.Model)
					if ally.Gang.Id ~= rec.Gang.Id or not aRoot or isRagdolled(ally.Model) or (aRoot.Position - root.Position).Magnitude > ALERT_RADIUS then continue end
					if not barked then emitGangBark(ally, ally.Gang.DefenseLines, now); barked = true end
					if depsRef.NpcBrain and type(depsRef.NpcBrain.TriggerAggro) == "function" then depsRef.NpcBrain.TriggerAggro(ally.Model, attacker) end
				end
			end
		end
	end
	for _, a in members do
		local aRoot, aHum = getRoot(a.Model), a.Model:FindFirstChildOfClass("Humanoid")
		if not aRoot or not aHum or aHum.Health <= 0 or isRagdolled(a.Model) then continue end
		local best: MemberRec?, bestRoot: BasePart?, bestD = nil, nil, RIVAL_RADIUS
		for _, b in members do
			local bRoot = if b.Gang.Id ~= a.Gang.Id then getRoot(b.Model) else nil
			local d = if bRoot then (bRoot.Position - aRoot.Position).Magnitude else math.huge
			if d < bestD then best, bestRoot, bestD = b, bRoot, d end
		end
		if best and bestRoot then
			emitGangBark(a, a.Gang.RivalLines, now)
			if bestD <= BRAWL_RANGE then shoveRival(a, best, aRoot, bestRoot, now) else aHum:MoveTo(bestRoot.Position) end
		end
	end
end

local function spawnAllGangs(gen: number)
	local spawner = depsRef.DummySpawner
	if gen ~= spawnGen or not spawner or type(spawner.SpawnDummy) ~= "function" then return end
	for _, gang in GANGS do
		if depsRef.VehicleFactory and type(depsRef.VehicleFactory.SpawnVehicle) == "function" then
			local car = depsRef.VehicleFactory.SpawnVehicle("Lowrider", gang.CarCF, false)
			if car and car:IsA("Model") then
				for _, d in car:GetDescendants() do if d:IsA("BasePart") and CAR_BODY_PARTS[d.Name] then d.Color = gang.CarColor end end
				car:SetAttribute("IsGangVehicle", true); car:SetAttribute("GangId", gang.Id); car:SetAttribute("GangName", gang.Name)
				table.insert(vehicles, car)
			end
		end
		for index, cf in gang.Spawns do
			if type(spawner.GetActiveDummies) == "function" and #spawner.GetActiveDummies() >= GameConfig.Limits.MaxActiveDummies then break end
			local npc = spawner.SpawnDummy("Hothead", cf, "Street")
			if npc and npc:IsA("Model") then
				dressGangMember(npc, gang)
				npc:SetAttribute("GangLeader", index == 1)
				local hum = npc:FindFirstChildOfClass("Humanoid")
				table.insert(members, { Model = npc, Gang = gang, LastHealth = if hum then hum.Health else 100, LastHitAt = 0, WasRagdolled = false, WasFighting = false, NextBarkAt = 0, NextShoveAt = 0, NextAlertAt = 0 })
			end
		end
	end
end

function GangPatrolService.ClearAll()
	spawnGen += 1
	local ds, vf = depsRef.DummySpawner, depsRef.VehicleFactory
	for i = #members, 1, -1 do
		local m = members[i].Model
		if m.Parent then if ds and type(ds.DespawnDummy) == "function" then ds.DespawnDummy(m) else m:Destroy() end end
	end
	for i = #vehicles, 1, -1 do
		local v = vehicles[i]
		if v.Parent then if vf and type(vf.DestroyVehicle) == "function" then vf.DestroyVehicle(v) else v:Destroy() end end
	end
	table.clear(members); table.clear(vehicles)
end
function GangPatrolService.Init(deps: GangPatrolDeps?)
	depsRef = deps or {}
	spawnGen += 1; local gen = spawnGen
	task.delay(STARTUP_DELAY_SEC, function() spawnAllGangs(gen) end)
	if not loopRunning then
		loopRunning = true
		task.spawn(function() while loopRunning do task.wait(TICK_SEC); if #members > 0 then stepGangLoop() end end end)
	end
end
return GangPatrolService
