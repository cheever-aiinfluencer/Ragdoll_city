--!strict
-- Server-authoritative 1-5 Wanted Star escalation, SWAT/Juggernaut/Chopper response, and 2Hz minimap sync.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local DefaultVehicleFactory = require(script.Parent:WaitForChild("VehicleFactory") :: ModuleScript)
local NpcGunfire = require(script.Parent.Parent:WaitForChild("AI"):WaitForChild("NpcGunfire") :: ModuleScript)

export type WantedDeps = {
	DummySpawner: { [string]: any }?, NpcBrain: { [string]: any }?, VehicleFactory: { [string]: any }?,
	OnWantedChanged: ((player: Player, stars: number, heat: number) -> ())?,
}
type HeliState = { Model: Model, Rotor: Part, Beam: Part, Cockpit: Part, Tail: Part, Beacon: Part, Angle: number, NextShotAt: number }
type WantedState = { Heat: number, Stars: number, LastCrimeAt: number, PeakTier: number, Cops: { Model }, Vehicles: { Model }, Heli: HeliState? }

local MAX_HEAT, MAX_COPS, SYNC_INTERVAL = 540, 5, 0.5
local WantedEscalationService = {}
local deps: WantedDeps = {}
local states: { [Player]: WantedState } = {}
local _heartbeatConn: RBXScriptConnection? = nil
local tickAcc, initialized = 0, false

local function getFactory(): { [string]: any } return deps.VehicleFactory or DefaultVehicleFactory end
local function threatLabel(stars: number): string return GameConfig.Wanted.ThreatLabels[stars] or "CLEAR" end
local function computeStars(heat: number): number
	local s = 0
	for i = 1, 5 do if heat >= GameConfig.Wanted.StarThresholds[i + 1] then s = i end end
	return s
end

local Bounties = require(script.Parent.Bounties)
local function publishHeat(plr:Player, st:WantedState)
	plr:SetAttribute("WantedHeat", math.floor(st.Heat))
	plr:SetAttribute("WantedStars", st.Stars)
	plr:SetAttribute("WantedNext", GameConfig.Wanted.StarThresholds[st.Stars + 2] or MAX_HEAT)
	Bounties.update(plr, st.Stars)
end

local function syncWanted(plr: Player, st: WantedState)
	if not plr.Parent then return end
	publishHeat(plr, st)
	Remotes.get(Remotes.Names.WantedSyncEvent):FireClient(plr, st.Stars, math.floor(st.Heat + 0.5), threatLabel(st.Stars))
	if deps.OnWantedChanged then deps.OnWantedChanged(plr, st.Stars, st.Heat) end
end

local function ensureState(plr: Player): WantedState
	local st = states[plr]; if st then return st end
	local fresh: WantedState = { Heat = 0, Stars = 0, LastCrimeAt = 0, PeakTier = 0, Cops = {}, Vehicles = {}, Heli = nil }
	states[plr] = fresh; return fresh
end
local function destroyHeli(st: WantedState) if st.Heli then if st.Heli.Model.Parent then st.Heli.Model:Destroy() end; st.Heli = nil end end

local function cleanupUnits(st: WantedState, full: boolean)
	destroyHeli(st); if not full then return end
	for i = #st.Vehicles, 1, -1 do
		local v = st.Vehicles[i]; v:SetAttribute("SirenActive",false); local seat = v:FindFirstChild("DriverSeat")
		if v.Parent and not (seat and seat:IsA("VehicleSeat") and seat.Occupant ~= nil) then getFactory().DestroyVehicle(v) end
		table.remove(st.Vehicles, i)
	end
	for i = #st.Cops, 1, -1 do
		local c = st.Cops[i]
		if c.Parent and c:GetAttribute("IsSwat") == true and deps.DummySpawner and type(deps.DummySpawner.DespawnDummy) == "function" then deps.DummySpawner.DespawnDummy(c) end
		table.remove(st.Cops, i)
	end
	st.PeakTier = 0
end

local function weldArmor(model: Model, anchor: BasePart, name: string, sz: Vector3, col: Color3, rel: CFrame, mat: Enum.Material)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material, p.CanCollide, p.Massless, p.CanTouch, p.CanQuery = name, sz, col, mat, false, true, false, false
	p:SetAttribute("IsDecorative", true)
	p:SetAttribute("NpcGear", true)
	p.CFrame, p.Parent = anchor.CFrame * rel, model
	local w = Instance.new("WeldConstraint"); w.Part0, w.Part1, w.Parent = anchor, p, p
end

local function styleArmored(cop: Model, jugg: boolean)
	cop:SetAttribute("IsSwat", true); if jugg then cop:SetAttribute("IsJuggernaut", true) end
	if deps.DummySpawner and type(deps.DummySpawner.ApplySwatGear) == "function" then
		deps.DummySpawner.ApplySwatGear(cop, jugg)
	else
		local dark = if jugg then Color3.fromRGB(20, 22, 26) else Color3.fromRGB(26, 28, 34)
		local torso = cop:FindFirstChild("UpperTorso") or cop:FindFirstChild("Torso")
		local head = cop:FindFirstChild("Head")
		if torso and torso:IsA("BasePart") then
			weldArmor(cop, torso, "PlateCarrier", torso.Size + Vector3.new(0.18, 0.04, 0.26), dark, CFrame.new(), Enum.Material.SmoothPlastic)
		end
		if head and head:IsA("BasePart") then
			weldArmor(cop, head, "BallisticHelm", Vector3.new(head.Size.X * 1.16, head.Size.Y * 0.62, head.Size.Z * 1.16), dark, CFrame.new(0, head.Size.Y * 0.28, 0), Enum.Material.SmoothPlastic)
			weldArmor(cop, head, "TacticalVisor", Vector3.new(head.Size.X * 0.96, 0.24, 0.22), if jugg then Color3.fromRGB(255, 58, 42) else Color3.fromRGB(58, 178, 255), CFrame.new(0, 0.06, -head.Size.Z * 0.52), Enum.Material.Neon)
		end
	end
	local hum = cop:FindFirstChildOfClass("Humanoid")
	if hum then hum.MaxHealth = if jugg then 360 else 180; hum.Health = hum.MaxHealth; hum.DisplayName = if jugg then "JUGGERNAUT" else "SWAT" end
	if jugg then pcall(function() cop:ScaleTo(1.42) end) end
end

local function pickNearbyRoadCF(plr: Player, sideOffset: number): CFrame
	local char = plr.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local pPos = if root and root:IsA("BasePart") then root.Position else WorldAnchors.Street.Center
	local xDir = if pPos.X >= 0 then -1 else 1
	local sx = math.clamp(pPos.X + xDir * 62, -430, 430)
	local sz = math.clamp(pPos.Z + sideOffset, -230, 320)
	local spawnPos = Vector3.new(sx, WorldAnchors.Y.RoadTop + 2.6, sz)
	return CFrame.lookAt(spawnPos, Vector3.new(pPos.X, spawnPos.Y, pPos.Z))
end

local function spawnCop(plr: Player, st: WantedState, cf: CFrame?, tier: "Cop" | "Swat" | "Juggernaut")
	for i = #st.Cops, 1, -1 do if not st.Cops[i].Parent then table.remove(st.Cops, i) end end
	if #st.Cops >= MAX_COPS or not deps.DummySpawner or type(deps.DummySpawner.SpawnDummy) ~= "function" then return end
	local cop: Model? = deps.DummySpawner.SpawnDummy("Cop", cf, "Street")
	if not cop then return end
	if tier ~= "Cop" then styleArmored(cop, tier == "Juggernaut") end
	table.insert(st.Cops, cop)
	if plr.Character and deps.NpcBrain and type(deps.NpcBrain.TriggerAggro) == "function" then deps.NpcBrain.TriggerAggro(cop, plr.Character) end
end

local function spawnUnitVehicle(st: WantedState, vId: Types.VehicleId, cf: CFrame)
	for i = #st.Vehicles, 1, -1 do if not st.Vehicles[i].Parent then table.remove(st.Vehicles, i) end end
	if #st.Vehicles >= 3 then return end
	local v: Model = getFactory().SpawnVehicle(vId, cf, false)
	v:SetAttribute("SirenActive", true); table.insert(st.Vehicles, v)
end

local function buildChopper(plr: Player): HeliState
	local m = Instance.new("Model"); m.Name = "PoliceChopper_" .. tostring(plr.UserId)
	local function mk(n: string, sz: Vector3, col: Color3, mat: Enum.Material, tr: number): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Parent = n, sz, col, mat, tr, true, false, false, false, m
		return p
	end
	local body = mk("ChopperBody", Vector3.new(5.4, 4.0, 11.2), Color3.fromRGB(22, 24, 30), Enum.Material.SmoothPlastic, 0)
	local ck, tail = mk("Cockpit", Vector3.new(4.8, 2.2, 3.6), Color3.fromRGB(24, 30, 38), Enum.Material.Glass, 0.35), mk("TailBoom", Vector3.new(1.4, 1.4, 9.5), Color3.fromRGB(22, 24, 30), Enum.Material.SmoothPlastic, 0)
	ck.Reflectance = 0.38
	local bc, rotor = mk("Beacon", Vector3.new(2.2, 0.5, 0.8), Color3.fromRGB(54, 148, 255), Enum.Material.Neon, 0), mk("MainRotor", Vector3.new(18, 0.28, 1.1), Color3.fromRGB(36, 40, 48), Enum.Material.Metal, 0)
	local beam = mk("SpotlightBeam", Vector3.new(2.8, 2.8, 30), Color3.fromRGB(255, 250, 200), Enum.Material.Neon, 0.78)
	local spot = Instance.new("SpotLight"); spot.Brightness, spot.Range, spot.Angle, spot.Face, spot.Parent = 5, 62, 42, Enum.NormalId.Bottom, body
	m.PrimaryPart, m.Parent = body, workspace
	return { Model = m, Rotor = rotor, Beam = beam, Cockpit = ck, Tail = tail, Beacon = bc, Angle = 0, NextShotAt = os.clock() + 2.5 }
end

local function escalateTo(plr: Player, st: WantedState, stars: number)
	if stars <= st.PeakTier then return end
	local toast = Remotes.get(Remotes.Names.ToastEvent)
	for tier = st.PeakTier + 1, stars do
		if tier == 1 then
			spawnCop(plr, st, pickNearbyRoadCF(plr, 6) * CFrame.new(0, 1.2, 0), "Cop")
			toast:FireClient(plr, "★ WANTED: Patrol Cop responding!", "Alert")
		elseif tier == 2 then
			local cf = pickNearbyRoadCF(plr, -6)
			spawnUnitVehicle(st, "PoliceCruiser", cf)
			spawnCop(plr, st, cf * CFrame.new(5.5, 1.5, 0), "Cop")
			spawnCop(plr, st, cf * CFrame.new(-5.5, 1.5, 0), "Cop")
			toast:FireClient(plr, "★★ POLICE CRUISER DEPLOYED!", "Alert")
		elseif tier == 3 then
			local cf = pickNearbyRoadCF(plr, 6)
			spawnUnitVehicle(st, "SwatVan", cf)
			spawnCop(plr, st, cf * CFrame.new(-5.8, 1.5, -2), "Swat")
			spawnCop(plr, st, cf * CFrame.new(5.8, 1.5, 2), "Swat")
			toast:FireClient(plr, "★★★ SWAT VAN DEPLOYED! Take cover!", "Alert")
		elseif tier == 4 then
			if not st.Heli then st.Heli = buildChopper(plr) end
			spawnCop(plr, st, pickNearbyRoadCF(plr, -4) * CFrame.new(0, 1.5, 0), "Swat")
			toast:FireClient(plr, "★★★★ POLICE CHOPPER OVERHEAD! Watch the spotlight!", "Alert")
		elseif tier == 5 then
			local cf = pickNearbyRoadCF(plr, 0)
			spawnUnitVehicle(st, "SwatVan", cf)
			spawnCop(plr, st, cf * CFrame.new(-6, 2.2, 2), "Juggernaut")
			spawnCop(plr, st, cf * CFrame.new(6, 1.5, -2), "Swat")
			toast:FireClient(plr, "★★★★★ HEAVY JUGGERNAUT DEPLOYED!", "Alert")
		end
	end
	st.PeakTier = stars
end

local function broadcastMinimap()
	local blips: { Types.MinimapBlip } = {
		{ Id = "Lab_Main", Kind = "Lab", X = WorldAnchors.Lab.Center.X, Z = WorldAnchors.Lab.Center.Z },
		{ Id = "PayNSpray", Kind = "Lab", X = WorldAnchors.Landmarks.PayNSpray.X, Z = WorldAnchors.Landmarks.PayNSpray.Z },
		{ Id = "Safehouse", Kind = "Crate", X = WorldAnchors.Landmarks.Safehouse.X, Z = WorldAnchors.Landmarks.Safehouse.Z },
	}
	local df = workspace:FindFirstChild("Dummies")
	if df then
		for _, d in df:GetChildren() do
			if d:IsA("Model") and d:GetAttribute("Archetype") == "Cop" and d.PrimaryPart then
				local p = d.PrimaryPart.Position
				local k: "Cop" | "Swat" = if d:GetAttribute("IsSwat") == true then "Swat" else "Cop"
				table.insert(blips, { Id = tostring(d:GetAttribute("DummyId") or d.Name), Kind = k, X = p.X, Z = p.Z })
			end
		end
	end
	for _, v in getFactory().GetActiveVehicles() do
		local p = if v.PrimaryPart then v.PrimaryPart.Position else v:GetPivot().Position
		table.insert(blips, { Id = v.Name, Kind = "Vehicle", X = p.X, Z = p.Z })
	end
	local cf = workspace:FindFirstChild("SupplyCrates")
	if cf then
		for _, c in cf:GetChildren() do
			local p = if c:IsA("BasePart") then c.Position elseif c:IsA("Model") then c:GetPivot().Position else nil
			if p then table.insert(blips, { Id = tostring(c:GetAttribute("CrateId") or c.Name), Kind = "Crate", X = p.X, Z = p.Z }) end
		end
	end
	Remotes.get(Remotes.Names.MinimapSyncEvent):FireAllClients(blips)
end

local function stepHeartbeat(dt: number)
	for plr, st in states do
		local h = st.Heli
		if h and h.Model.Parent and h.Model.PrimaryPart then
			h.Angle += dt * 0.72
			local root = if plr.Character then plr.Character:FindFirstChild("HumanoidRootPart") else nil
			local focus = if root and root:IsA("BasePart") then root.Position else WorldAnchors.Street.Center
			local hPos = Vector3.new(focus.X + math.cos(h.Angle) * 28, WorldAnchors.Vehicles.HeliPatrolY, focus.Z + math.sin(h.Angle) * 28)
			local hCF = CFrame.lookAt(hPos, Vector3.new(focus.X + math.cos(h.Angle + 0.25) * 28, WorldAnchors.Vehicles.HeliPatrolY, focus.Z + math.sin(h.Angle + 0.25) * 28))
			h.Model.PrimaryPart.CFrame, h.Cockpit.CFrame, h.Tail.CFrame = hCF, hCF * CFrame.new(0, 0.2, -4.4), hCF * CFrame.new(0, 0.5, 9.2)
			h.Beacon.CFrame, h.Beacon.Color = hCF * CFrame.new(0, 2.1, -1.2), if math.floor(h.Angle * 6) % 2 == 0 then Color3.fromRGB(54, 148, 255) else Color3.fromRGB(255, 52, 52)
			h.Rotor.CFrame = hCF * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, h.Angle * 22, 0)
			local sweep, belly = focus + Vector3.new(math.sin(h.Angle * 2.3) * 6, 0, math.cos(h.Angle * 1.9) * 6), hPos - Vector3.new(0, 2.0, 0)
			local dist = math.max((sweep - belly).Magnitude, 4)
			h.Beam.Size, h.Beam.CFrame = Vector3.new(2.8, 2.8, dist), CFrame.lookAt(belly, sweep) * CFrame.new(0, 0, -dist * 0.5)
			if plr.Character and root and root:IsA("BasePart") and os.clock() >= h.NextShotAt then
				h.NextShotAt = os.clock() + 2.8
				NpcGunfire.FireChopperBurst(h.Model, belly, plr.Character, root)
			end
		end
	end
	tickAcc += dt; if tickAcc < SYNC_INTERVAL then return end
	local stepDt = tickAcc; tickAcc = 0; local now = os.clock()
	for plr, st in states do
		if st.Heat > 0 and now - st.LastCrimeAt >= GameConfig.Wanted.HeatDecayDelaySec then
			local mult = 1.0
			local copInPursuit = false
			local root = if plr.Character then plr.Character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local copNear = false
				local function checkCopDist(c: Instance)
					if not c:IsA("Model") or not c.Parent then return end
					local hum = c:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health <= 0 then return end
					local cRoot = c.PrimaryPart or c:FindFirstChild("HumanoidRootPart")
					if not (cRoot and cRoot:IsA("BasePart")) then return end
					local d = (cRoot.Position - root.Position).Magnitude
					if d < 50 then
						copInPursuit = true
						copNear = true
					elseif d < 85 then
						copNear = true
					end
				end
				for _, c in st.Cops do checkCopDist(c) end
				if not copInPursuit then
					local df = workspace:FindFirstChild("Dummies")
					if df then
						for _, d in df:GetChildren() do
							if d:GetAttribute("Archetype") == "Cop" then
								checkCopDist(d)
								if copInPursuit then break end
							end
						end
					end
				end
				if not copNear then mult = 2.0 end
			end
			if not copInPursuit then
				st.Heat = math.max(0, st.Heat - GameConfig.Wanted.HeatDecayPerSec * mult * stepDt)
				local ns = computeStars(st.Heat)
				if ns ~= st.Stars then
					st.Stars = ns
					if ns < 4 then destroyHeli(st) end
					if ns == 0 then cleanupUnits(st, true) end
					syncWanted(plr, st)
				end
			end
		end
		publishHeat(plr, st)
	end
	broadcastMinimap()
end

function WantedEscalationService.AddHeat(player: Player, amount: number, reason: string?)
	if not player or not player.Parent or amount <= 0 then return end
	if workspace:GetAttribute("SandboxWantedEnabled") == false then return end
	local st = ensureState(player)
	st.Heat = math.clamp(st.Heat + amount, 0, MAX_HEAT); st.LastCrimeAt = os.clock()
	local ns = computeStars(st.Heat); local changed = ns ~= st.Stars; local prevPeak = st.PeakTier; st.Stars = ns
	if ns > 0 then escalateTo(player, st, ns) end
	syncWanted(player, st)
	if changed and ns > 0 and ns <= prevPeak then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, string.format("%d★ WANTED: %s%s", ns, threatLabel(ns), if reason then " (" .. reason .. ")" else ""), "Alert") end
end

local function hookPlayerDeath(plr: Player)
	local function bindChar(char: Model)
		Bounties.onCharacterReset(plr)
		local hum = char:WaitForChild("Humanoid", 5)
		if hum and hum:IsA("Humanoid") then
			hum.Died:Once(function()
				-- Let the confirmed duel KO resolve its bounty before resolving assists and clearing the heat.
				task.defer(function()
				Bounties.onVictimDied(plr)
				local st = states[plr]
				if st and st.Stars > 0 then
					WantedEscalationService.ClearWanted(plr)
					Remotes.get(Remotes.Names.ToastEvent):FireClient(plr, "WASTED! Wanted level cleared.", "Alert")
				end
				end)
			end)
		end
	end
	if plr.Character then task.spawn(bindChar, plr.Character) end
	plr.CharacterAdded:Connect(bindChar)
end

function WantedEscalationService.LowerTwoStars(player: Player)
	local st = states[player]
	if not st then return end
	local tier = math.max(0, st.Stars-2)
	st.Heat = if tier==0 then 0 else GameConfig.Wanted.StarThresholds[tier+1]
	st.Stars = tier
	cleanupUnits(st,true)
	if tier>0 then escalateTo(player,st,tier) end
	syncWanted(player,st)
end

function WantedEscalationService.ClearWanted(player: Player) local st = states[player]; if not st then return end; st.Heat, st.Stars = 0, 0; cleanupUnits(st, true); syncWanted(player, st) end
function WantedEscalationService.GetStars(player: Player): number local st = states[player]; return if st then st.Stars else 0 end
function WantedEscalationService.OnPlayerRemoving(player: Player) local st = states[player]; if st then cleanupUnits(st, true); states[player] = nil end end

function WantedEscalationService.Init(initDeps: WantedDeps?)
	deps = initDeps or {}; if initialized then return end; initialized = true
	for _, p in Players:GetPlayers() do syncWanted(p, ensureState(p)); hookPlayerDeath(p) end
	Players.PlayerAdded:Connect(function(p: Player) syncWanted(p, ensureState(p)); hookPlayerDeath(p) end)
	Players.PlayerRemoving:Connect(WantedEscalationService.OnPlayerRemoving)
	_heartbeatConn = RunService.Heartbeat:Connect(stepHeartbeat)
end

return WantedEscalationService
