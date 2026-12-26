--!strict
-- Ambient GTA street traffic, Road Rage bail-out AI, high-speed dummy impacts, and vehicle spawning.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)
local DefaultVehicleFactory = require(script.Parent:WaitForChild("VehicleFactory") :: ModuleScript)
local ServerAI = ((script.Parent :: Instance).Parent :: Instance):WaitForChild("AI")
local NpcRigBuilder = require(ServerAI:WaitForChild("NpcRigBuilder") :: ModuleScript)
local NpcAppearanceBuilder = require(ServerAI:WaitForChild("NpcAppearanceBuilder") :: ModuleScript)

export type TrafficDeps = {
	DummySpawner: { [string]: any }?, NpcBrain: { [string]: any }?, ProvocationService: { [string]: any }?,
	RagdollRig: { [string]: any }?, LimbDamage: { [string]: any }?, VehicleFactory: { [string]: any }?,
	WantedService: { [string]: any }?, OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
}
type SavedPartPhys = { Collide: boolean, Massless: boolean }
type TrafficRec = {
	Model: Model, Chassis: Part, Seat: VehicleSeat?, LV: LinearVelocity?, AV: AngularVelocity?,
	Driver: Model?, DriverHum: Humanoid?, SavedPhys: { [BasePart]: SavedPartPhys }, PromptConn: RBXScriptConnection?,
	Waypoint: number?, Warned: boolean?, LaneDir: number, TargetZ: number, BlockedSec: number, LastHitCount: number, LastVel: Vector3,
	SpawnedAt: number, GraceUntil: number, DriveActive: boolean, DesiredLV: Vector2, DesiredAV: Vector3,
	RayParams: RaycastParams, RayDriver: Model?,
}

local Coastal = require(script.Parent.CoastalTraffic)
local MAX_DETACHED_DRIVERS = 4
local VALID_VEHICLES: { [string]: boolean } = {
	MuscleCar = true,
	PoliceCruiser = true,
	SwatVan = true,
	CitySedan = true,
	Lowrider = true,
	SuperCar = true,
	ArmoredSUV = true,
}
local TRAFFIC_LANE_MIN_X = WorldAnchors.Vehicles.LaneMinX
local TRAFFIC_LANE_MAX_X = WorldAnchors.Vehicles.LaneMaxX
local TRAFFIC_SPAWN_Y = WorldAnchors.Y.RoadTop + 1.15

type ParkedCarSpec = { Id: Types.VehicleId, CF: CFrame, Label: string }
local PARKED_CITY_CARS: { ParkedCarSpec } = {
	{ Id = "CitySedan", CF = CFrame.new(62, 1.40, 323) * CFrame.Angles(0, -math.pi/2, 0), Label = "HarborClinic" },
	{ Id = "Lowrider", CF = CFrame.new(-62, 1.35, 323) * CFrame.Angles(0, -math.pi/2, 0), Label = "AirPark" },
	{ Id = "MuscleCar", CF = CFrame.new(64, 1.45, 12.4) * CFrame.Angles(0, math.rad(-90), 0), Label = "MainStreetEast" },
	{ Id = "CitySedan", CF = CFrame.new(-180, 1.40, -238) * CFrame.Angles(0, math.rad(90), 0), Label = "Uptown247Mart" },
	{ Id = "SuperCar", CF = CFrame.new(-206, 1.30, 330) * CFrame.Angles(0, math.rad(180), 0), Label = "SkylineSafehouse" },
	{ Id = "Lowrider", CF = CFrame.new(446, 1.35, 62) * CFrame.Angles(0, math.rad(0), 0), Label = "EastDocks" },
	{ Id = "PoliceCruiser", CF = CFrame.new(-446, 1.45, -70) * CFrame.Angles(0, math.rad(-90), 0), Label = "WestPrecinct" },
	{ Id = "ArmoredSUV", CF = CFrame.new(244, 1.55, -238) * CFrame.Angles(0, math.rad(-90), 0), Label = "PayNSprayGarage" },
}
local RAGE_LINES: { string } = {
	"HEY! MY BUMPER! YOU'RE DONE!", "BLOCK MY LANE?! KNUCKLES UP!",
	"WHO GAVE YOU A LICENSE?! STEP OUT!", "THAT PAINT WAS FRESH! GET OVER HERE!",
}

local TrafficAndRoadRage = {}
local deps: TrafficDeps = {}
local trafficMap: { [Model]: TrafficRec } = {}
local detachedDrivers: { Model } = {}
local impactHooked: { [Model]: boolean } = {}
local dummyHitCd: { [Model]: number } = {}
local spawnCd: { [Player]: number } = {}
local _heartbeatConn: RBXScriptConnection? = nil
local _preSimConn: RBXScriptConnection? = nil
local _folderConn: RBXScriptConnection? = nil
local trafficRunning, spawnAcc, laneToggle, driverSeq, initialized, parkedCarsSpawned = false, 0, 0, 0, false, false

local function getFactory(): { [string]: any } return deps.VehicleFactory or DefaultVehicleFactory end

local function nearestPlayer(pos: Vector3, maxDist: number): Player?
	local best: Player?, bestD = nil, maxDist
	for _, p in Players:GetPlayers() do
		local root = if p.Character then p.Character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			local d = (root.Position - pos).Magnitude
			if d < bestD then best, bestD = p, d end
		end
	end
	return best
end

local function driverPlayer(v: Model): Player?
	local seat = v:FindFirstChild("DriverSeat")
	if seat and seat:IsA("VehicleSeat") and seat.Occupant and seat.Occupant.Parent then return Players:GetPlayerFromCharacter(seat.Occupant.Parent) end
	local uid = tonumber(v:GetAttribute("OwnerUserId")) or 0
	return if uid > 0 then Players:GetPlayerByUserId(uid) else nil
end

local function spotClear(pos: Vector3, radius: number, ignore: Model?): boolean
	for _, v in getFactory().GetActiveVehicles() do
		if v ~= ignore and v.PrimaryPart and (v.PrimaryPart.Position - pos).Magnitude < radius then return false end
	end
	return true
end

local function getDummiesFolder(): Folder
	local existing = workspace:FindFirstChild("Dummies")
	if existing and existing:IsA("Folder") then return existing end
	local f = Instance.new("Folder")
	f.Name, f.Parent = "Dummies", workspace
	return f
end

local function destroyDriverModel(driver: Model?)
	if not driver then return end
	local idx = table.find(detachedDrivers, driver)
	if idx then table.remove(detachedDrivers, idx) end
	if deps.NpcBrain and type(deps.NpcBrain.UnregisterNpc) == "function" then
		deps.NpcBrain.UnregisterNpc(driver)
	end
	if driver.Parent then driver:Destroy() end
end

local function trackDetachedDriver(driver: Model)
	for i = #detachedDrivers, 1, -1 do
		if not detachedDrivers[i].Parent then table.remove(detachedDrivers, i) end
	end
	if table.find(detachedDrivers, driver) then return end
	while #detachedDrivers >= MAX_DETACHED_DRIVERS do
		destroyDriverModel(table.remove(detachedDrivers, 1))
	end
	table.insert(detachedDrivers, driver)
end

local function restoreDriverPhysics(driver: Model, savedPhys: { [BasePart]: SavedPartPhys }?)
	local isRagdolled = driver:GetAttribute("IsRagdolled") == true
	local root = driver.PrimaryPart or driver:FindFirstChild("HumanoidRootPart")
	for _, desc in driver:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("IsDecorative") == true then
				desc.CanCollide, desc.Massless = false, true
			elseif isRagdolled then
				desc.Massless = false
				desc.CanCollide = (desc ~= root)
			elseif savedPhys and savedPhys[desc] then
				desc.CanCollide = savedPhys[desc].Collide
				desc.Massless = savedPhys[desc].Massless
			else
				desc.Massless = false
				desc.CanCollide = (desc.Name == "UpperTorso" or desc.Name == "LowerTorso" or desc.Name == "Head")
			end
		end
	end
	if root and root:IsA("BasePart") then
		pcall(function() root:SetNetworkOwner(nil) end)
	end
end

local function detachSeatedDriver(rec: TrafficRec, targetCF: CFrame?): Model?
	local driver = rec.Driver
	local savedPhys = rec.SavedPhys
	rec.Driver, rec.DriverHum = nil, nil
	if rec.Seat then
		local sw = rec.Seat:FindFirstChild("SeatWeld")
		if sw then sw:Destroy() end
	end
	if not driver or not driver.Parent then return nil end

	driver:SetAttribute("IsTrafficDriver", false)
	local hum = driver:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Sit = false
		hum.Jump = false
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	end
	restoreDriverPhysics(driver, savedPhys)
	if targetCF then
		driver:PivotTo(targetCF)
		local root = driver.PrimaryPart or driver:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end
	if deps.NpcBrain and type(deps.NpcBrain.RegisterNpc) == "function" then
		deps.NpcBrain.RegisterNpc(driver, "Hothead")
	end
	trackDetachedDriver(driver)
	return driver
end

local function createSeatedDriver(vehicle: Model, chassis: Part, seat: VehicleSeat): (Model?, Humanoid?, { [BasePart]: SavedPartPhys })
	local saved: { [BasePart]: SavedPartPhys } = {}
	local folder = getDummiesFolder()
	if #folder:GetChildren() >= GameConfig.Limits.MaxActiveDummies then
		if #detachedDrivers > 0 then
			destroyDriverModel(table.remove(detachedDrivers, 1))
		end
		if #folder:GetChildren() >= GameConfig.Limits.MaxActiveDummies then
			return nil, nil, saved
		end
	end

	driverSeq += 1
	local driverId = string.format("TrafficDriver_%d", driverSeq)
	local driver = NpcRigBuilder.BuildR15Rig(driverId, "Driver", 14, seat.CFrame * CFrame.new(0, 1.5, 0))
	NpcAppearanceBuilder.Apply(driver, "Hothead", "Street", driverSeq)
	driver:SetAttribute("DummyId", driverId)
	driver:SetAttribute("IsDummy", true)
	driver:SetAttribute("IsTrafficDriver", true)
	driver:SetAttribute("Archetype", "Hothead")
	driver:SetAttribute("Zone", "Street")
	driver:SetAttribute("Grabbable", true)
	driver:SetAttribute("Mood", "Stroll")
	driver.Parent = folder

	if deps.RagdollRig then
		local setupFn = deps.RagdollRig.SetupCharacter or deps.RagdollRig.SetupRig
		if type(setupFn) == "function" then setupFn(driver) end
	end
	if deps.LimbDamage and type(deps.LimbDamage.RegisterDummy) == "function" then
		deps.LimbDamage.RegisterDummy(driver)
	end

	for _, desc in driver:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("IsDecorative") ~= true then
				saved[desc] = { Collide = desc.CanCollide, Massless = desc.Massless }
			end
			desc.CanCollide = false
			desc.Massless = true
		end
	end

	local hum = driver:FindFirstChildOfClass("Humanoid")
	if not hum then
		driver:Destroy()
		return nil, nil, saved
	end

	hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	seat:Sit(hum)
	vehicle:SetAttribute("IsTraffic", true)
	pcall(function() chassis:SetNetworkOwner(nil) end)
	task.defer(function()
		local rec = trafficMap[vehicle]
		if rec and rec.Driver == driver and vehicle.Parent and seat.Occupant == hum then
			vehicle:SetAttribute("IsTraffic", true)
			pcall(function() chassis:SetNetworkOwner(nil) end)
		end
	end)
	return driver, hum, saved
end

local function stopTrafficRec(vehicle: Model, rec: TrafficRec?)
	trafficMap[vehicle] = nil
	Coastal.brake(vehicle,false)
	if rec then
		rec.DriveActive = false
		if rec.PromptConn then rec.PromptConn:Disconnect(); rec.PromptConn = nil end
		if rec.LV then rec.LV.Enabled, rec.LV.PlaneVelocity = false, Vector2.zero end
		if rec.AV then rec.AV.Enabled, rec.AV.AngularVelocity = false, Vector3.zero end
	end
end

local function hookImpact(vehicle: Model)
	if impactHooked[vehicle] or not vehicle.Parent then return end
	local chassis = vehicle.PrimaryPart or vehicle:FindFirstChild("Chassis")
	if not chassis or not chassis:IsA("BasePart") then return end
	impactHooked[vehicle] = true
	local conn: RBXScriptConnection? = nil
	conn = chassis.Touched:Connect(function(hit: BasePart)
		if not vehicle.Parent then if conn then conn:Disconnect() end; return end
		local vel = chassis.AssemblyLinearVelocity
		local spd = vel.Magnitude
		if spd < 18 then return end
		local model = hit:FindFirstAncestorOfClass("Model")
		if not model or model:GetAttribute("IsDummy") ~= true then return end
		local rec = trafficMap[vehicle]
		if model:GetAttribute("IsTrafficDriver") == true or (rec and rec.Driver == model) then return end
		local now = os.clock()
		if now - (dummyHitCd[model] or 0) < 1.1 then return end
		dummyHitCd[model] = now

		local dir = if spd > 0.1 then vel.Unit else chassis.CFrame.LookVector
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local hDir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(1, 0, 0)
		local imp = (hDir * 0.8 + Vector3.new(0, 0.55, 0)).Unit * math.clamp(spd * 1.45, 38, 108)
		local dmg, drv = math.clamp(spd * 0.75, 22, 65), driverPlayer(vehicle)
		if deps.RagdollRig and type(deps.RagdollRig.EnterRagdoll) == "function" then deps.RagdollRig.EnterRagdoll(model, 3.2, imp, hit) end
		if deps.LimbDamage and type(deps.LimbDamage.ApplyLimbDamage) == "function" then deps.LimbDamage.ApplyLimbDamage(model, hit, dmg, imp, drv) end
		if deps.ProvocationService and type(deps.ProvocationService.EmitBark) == "function" then deps.ProvocationService.EmitBark(model, "CarDodge", nil) end
		if deps.NpcBrain and type(deps.NpcBrain.AlertNearby) == "function" then deps.NpcBrain.AlertNearby(hit.Position, 28, "RagdollHit", drv, model) end
		if deps.OnStuntEvent then deps.OnStuntEvent(drv, "VehicleHit", { Vehicle = vehicle, Dummy = model, Speed = spd }) end
		if drv and deps.WantedService and type(deps.WantedService.AddHeat) == "function" then deps.WantedService.AddHeat(drv, 15, "Vehicular Chaos") end
	end)
	vehicle.Destroying:Connect(function()
		impactHooked[vehicle] = nil
		local rec = trafficMap[vehicle]
		stopTrafficRec(vehicle, rec)
		if rec and rec.Driver and rec.Driver.Parent and rec.Driver:GetAttribute("IsTrafficDriver") == true then
			destroyDriverModel(rec.Driver)
		end
		if conn then conn:Disconnect(); conn = nil end
	end)
end

local function ejectDriverOnCrash(vehicle: Model, rec: TrafficRec, vel: Vector3, dv: number, instigator: Player?)
	if vehicle:GetAttribute("RoadRageTriggered") == true then return end
	vehicle:SetAttribute("RoadRageTriggered", true)
	vehicle:SetAttribute("IsTraffic", false)
	stopTrafficRec(vehicle, rec)

	local chassis = rec.Chassis
	if not chassis.Parent then return end
	local fwd = chassis.CFrame.LookVector
	local ejectPos = chassis.Position + Vector3.new(0, 4.4, 0) + fwd * 3.0
	ejectPos = Vector3.new(ejectPos.X, math.max(ejectPos.Y, WorldAnchors.Y.RoadTop + 4.5), ejectPos.Z)
	local driver = detachSeatedDriver(rec, CFrame.new(ejectPos))
	if not driver then return end

	local baseVel = if rec.LastVel.Magnitude > 8 then rec.LastVel elseif vel.Magnitude > 4 then vel else fwd
	local flat = Vector3.new(baseVel.X, 0, baseVel.Z)
	local hDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(rec.LaneDir, 0, 0)
	local ejectImpulse = (hDir * 0.72 + Vector3.new(0, 0.69, 0)).Unit * math.clamp(48 + dv * 0.65, 58, 98)
	local root = driver.PrimaryPart or driver:FindFirstChild("HumanoidRootPart")
	if deps.RagdollRig and type(deps.RagdollRig.EnterRagdoll) == "function" then
		deps.RagdollRig.EnterRagdoll(driver, 4.2, ejectImpulse, if root and root:IsA("BasePart") then root else nil)
	end
	if deps.ProvocationService and type(deps.ProvocationService.EmitBark) == "function" then
		deps.ProvocationService.EmitBark(driver, "CarDodge", nil)
	end
	if deps.OnStuntEvent then
		deps.OnStuntEvent(instigator or nearestPlayer(chassis.Position, 50), "DriverEject", { Vehicle = vehicle, Driver = driver })
	end
end

function TrafficAndRoadRage.TriggerRoadRage(vehicle: Model, instigator: Player?)
	if not vehicle or not vehicle.Parent or vehicle:GetAttribute("RoadRageTriggered") == true then return end
	vehicle:SetAttribute("RoadRageTriggered", true); vehicle:SetAttribute("IsTraffic", false)
	local rec = trafficMap[vehicle]
	stopTrafficRec(vehicle, rec)

	local chassis = vehicle.PrimaryPart or vehicle:FindFirstChild("Chassis")
	if not chassis or not chassis:IsA("BasePart") then return end
	local raw = chassis.Position - chassis.CFrame.RightVector * 5.5
	local exitPos = Vector3.new(raw.X, math.max(chassis.Position.Y + 1.5, WorldAnchors.Y.RoadTop + 3.0), raw.Z)
	local driver: Model? = if rec then detachSeatedDriver(rec, CFrame.new(exitPos)) else nil
	if not driver and deps.DummySpawner and type(deps.DummySpawner.SpawnDummy) == "function" then
		driver = deps.DummySpawner.SpawnDummy("Hothead", CFrame.new(exitPos), "Street")
	end
	local targetPlr = instigator or nearestPlayer(chassis.Position, 50)
	if driver then
		local line = RAGE_LINES[math.random(1, #RAGE_LINES)]
		if deps.ProvocationService and type(deps.ProvocationService.EmitBark) == "function" then deps.ProvocationService.EmitBark(driver, "FightStart", line)
		else
			local payload: Types.VoiceLinePayload = { DummyId = tostring(driver:GetAttribute("DummyId") or driver.Name), Archetype = "Hothead", Category = "FightStart", Text = line, UseTTS = true }
			Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients(payload)
		end
		if targetPlr and targetPlr.Character and deps.NpcBrain and type(deps.NpcBrain.TriggerAggro) == "function" then deps.NpcBrain.TriggerAggro(driver, targetPlr.Character) end
	end
	if deps.OnStuntEvent then deps.OnStuntEvent(targetPlr, "RoadRage", { Vehicle = vehicle, Driver = driver }) end
end

local function spawnParkedCityCars()
	if parkedCarsSpawned then return end
	parkedCarsSpawned = true
	local factory = getFactory()
	for _, spec in PARKED_CITY_CARS do
		if not spotClear(spec.CF.Position, 12, nil) then continue end
		local car: Model = factory.SpawnVehicle(spec.Id, spec.CF, false)
		car:SetAttribute("IsParkedCityCar", true)
		car:SetAttribute("ParkedSpot", spec.Label)
		hookImpact(car)
	end
end

local function spawnTrafficCar()
	local factory = getFactory()
	if #factory.GetActiveVehicles() >= GameConfig.Limits.MaxActiveVehicles then return end
	local coastal = true
	local n = 0
	for _,entry in trafficMap do
		n += 1
		if entry.Waypoint then coastal=false end
	end
	if n >= GameConfig.Vehicles.TrafficTargetCount then return end
	laneToggle = (laneToggle + 1) % 2
	local dir = if laneToggle == 0 then 1 else -1
	local laneZ = if dir == 1 then WorldAnchors.Vehicles.EastboundZ else WorldAnchors.Vehicles.WestboundZ
	local pos = Vector3.new(if dir == 1 then TRAFFIC_LANE_MIN_X + 6 else TRAFFIC_LANE_MAX_X - 4, TRAFFIC_SPAWN_Y, laneZ)
	if coastal then pos = Vector3.new(0, TRAFFIC_SPAWN_Y, 303) end
	if not spotClear(pos, 22, nil) then return end
	local model: Model = factory.SpawnVehicle("CitySedan", if coastal then CFrame.lookAlong(pos, -Vector3.xAxis) else CFrame.new(pos) * CFrame.Angles(0, if dir == 1 then math.rad(-90) else math.rad(90), 0), true)
	local chassis = model.PrimaryPart
	if not chassis or not chassis:IsA("Part") then return end
	hookImpact(model)
	local lv = chassis:FindFirstChild("DriveVelocity")
	local av = chassis:FindFirstChild("DriveTurn")
	local seatInst = model:FindFirstChild("DriverSeat")
	local seat = if seatInst and seatInst:IsA("VehicleSeat") then seatInst else nil
	local now = os.clock()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	rp.FilterDescendantsInstances = { model }
	local rec: TrafficRec = {
		Model = model, Chassis = chassis, Seat = seat,
		LV = if lv and lv:IsA("LinearVelocity") then lv else nil,
		AV = if av and av:IsA("AngularVelocity") then av else nil,
		Driver = nil, DriverHum = nil, SavedPhys = {}, PromptConn = nil,
		LaneDir = dir, TargetZ = laneZ, BlockedSec = 0,
		LastHitCount = tonumber(model:GetAttribute("HitCount")) or 0, LastVel = Vector3.zero,
		SpawnedAt = now, GraceUntil = now + 1.0,
		DriveActive = true, DesiredLV = Vector2.new(dir * GameConfig.Vehicles.TrafficSpeed, 0), DesiredAV = Vector3.zero,
		RayParams = rp, RayDriver = nil,
	}
	if coastal then
		rec.Waypoint=1
		rec.DesiredLV=Vector2.new(-GameConfig.Vehicles.TrafficSpeed,0)
		model:SetAttribute("CoastalLoop",true)
	end
	trafficMap[model] = rec

	if seat then
		local driver, driverHum, savedPhys = createSeatedDriver(model, chassis, seat)
		rec.Driver, rec.DriverHum, rec.SavedPhys = driver, driverHum, savedPhys
		local prompt = seat:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			rec.PromptConn = prompt.Triggered:Connect(function(plr: Player)
				if trafficMap[model] ~= rec or not rec.Driver then return end
				local plrHum = if plr.Character then plr.Character:FindFirstChildOfClass("Humanoid") else nil
				if not plrHum or plrHum.Health <= 0 or plrHum.Sit then return end
				TrafficAndRoadRage.TriggerRoadRage(model, plr)
				task.defer(function()
					if seat.Parent and plrHum.Parent and plrHum.Health > 0 and not plrHum.Sit and not seat.Occupant then
						seat:Sit(plrHum)
					end
				end)
			end)
		end
	end
end

local function applyTrafficDrive()
	for model, rec in trafficMap do
		if not rec.DriveActive or not model.Parent or not rec.Chassis.Parent then continue end
		if model:GetAttribute("IsGrabbed") == true then continue end
		local occ = if rec.Seat then rec.Seat.Occupant else nil
		if occ and occ.Parent and Players:GetPlayerFromCharacter(occ.Parent) then continue end
		local mass = math.max(rec.Chassis.AssemblyMass, 12)
		if rec.LV then
			rec.LV.Enabled = true
			rec.LV.MaxForce = mass * 115
			rec.LV.PlaneVelocity = rec.DesiredLV
		end
		if rec.AV then
			rec.AV.Enabled = true
			rec.AV.MaxTorque = mass * 120
			rec.AV.AngularVelocity = rec.DesiredAV
		end
	end
end

local function stepTraffic(dt: number)
	local now = os.clock()
	for model, rec in trafficMap do
		if not model.Parent or not rec.Chassis.Parent then
			stopTrafficRec(model, rec)
			if rec.Driver and rec.Driver.Parent and rec.Driver:GetAttribute("IsTrafficDriver") == true then
				destroyDriverModel(rec.Driver)
			end
			continue
		end

		local occ = if rec.Seat then rec.Seat.Occupant else nil
		local occPlayer = if occ and occ.Parent then Players:GetPlayerFromCharacter(occ.Parent) else nil
		if occPlayer then
			TrafficAndRoadRage.TriggerRoadRage(model, occPlayer)
			continue
		end

		if rec.Driver then
			local driverPulled = not rec.Driver.Parent
				or rec.Driver:GetAttribute("IsGrabbed") == true
				or rec.Driver:GetAttribute("IsRagdolled") == true
				or (rec.DriverHum ~= nil and rec.DriverHum.Health <= 0)
				or (now - rec.SpawnedAt > 0.65 and rec.Seat ~= nil and occ ~= rec.DriverHum)
			if driverPulled then
				model:SetAttribute("IsTraffic", false)
				stopTrafficRec(model, rec)
				detachSeatedDriver(rec, nil)
				continue
			end
			if occ == rec.DriverHum and model:GetAttribute("IsTraffic") ~= true then
				model:SetAttribute("IsTraffic", true)
			end
		elseif model:GetAttribute("IsTraffic") ~= true then
			stopTrafficRec(model, rec)
			continue
		end

		local vel, hits = rec.Chassis.AssemblyLinearVelocity, tonumber(model:GetAttribute("HitCount")) or 0
		local dv = (vel - rec.LastVel).Magnitude
		local inGrace = now < rec.GraceUntil
		local severeCrash = (not inGrace) and (dv > 36 or math.abs(vel.Y) > 18 or rec.Chassis.CFrame.UpVector.Y < 0.45)
		local kicked = hits > rec.LastHitCount or model:GetAttribute("IsGrabbed") == true
			or ((not inGrace) and (dv > 24 or rec.Chassis.CFrame.UpVector.Y < 0.65))
		rec.LastHitCount, rec.LastVel = hits, vel

		if severeCrash then
			ejectDriverOnCrash(model, rec, vel, dv, nearestPlayer(rec.Chassis.Position, 50))
			continue
		elseif kicked then
			TrafficAndRoadRage.TriggerRoadRage(model, nearestPlayer(rec.Chassis.Position, 45))
			continue
		end

		local pos = rec.Chassis.Position
		if not rec.Waypoint and ((rec.LaneDir == 1 and pos.X >= TRAFFIC_LANE_MAX_X) or (rec.LaneDir == -1 and pos.X <= TRAFFIC_LANE_MIN_X)) then
			local wrapPos = Vector3.new(if rec.LaneDir == 1 then TRAFFIC_LANE_MIN_X + 4 else TRAFFIC_LANE_MAX_X - 4, TRAFFIC_SPAWN_Y, rec.TargetZ)
			if spotClear(wrapPos, 20, model) then
				rec.Chassis.AssemblyLinearVelocity = Vector3.zero
				rec.Chassis.AssemblyAngularVelocity = Vector3.zero
				model:PivotTo(CFrame.new(wrapPos) * CFrame.Angles(0, if rec.LaneDir == 1 then math.rad(-90) else math.rad(90), 0))
				rec.BlockedSec, rec.Warned, rec.LastVel, rec.GraceUntil = 0, false, Vector3.zero, now + 0.85
			end
			continue
		end
		local rp = rec.RayParams
		if rec.RayDriver ~= rec.Driver then
			rec.RayDriver = rec.Driver
			local excl: { Instance } = { model }
			if rec.Driver then table.insert(excl, rec.Driver) end
			rp.FilterDescendantsInstances = excl
		end
		local direction = Vector3.new(rec.LaneDir,0,0)
		if rec.Waypoint then rec.Waypoint,direction=Coastal.advance(rec.Waypoint,pos) end
		local hitRes = workspace:Raycast(pos + Vector3.new(0, 0.5, 0), direction*15, rp)
		local blocked = hitRes ~= nil and hitRes.Position.Y > WorldAnchors.Y.RoadTop + 0.5
		local fwdSpeed = vel.X * direction.X + vel.Z * direction.Z
		local stalled = (not inGrace) and (not blocked) and (fwdSpeed < 3.5)
		if rec.Waypoint and rec.BlockedSec >= 5 and (blocked or stalled) then
			local restart = Vector3.new(0, TRAFFIC_SPAWN_Y, 303)
			if not nearestPlayer(pos, 55) and not nearestPlayer(restart, 55) and spotClear(restart, 20, model) then
				rec.Chassis.AssemblyLinearVelocity = Vector3.zero
				rec.Chassis.AssemblyAngularVelocity = Vector3.zero
				model:PivotTo(CFrame.lookAlong(restart, -Vector3.xAxis))
				rec.Waypoint, rec.LastVel, rec.GraceUntil = 1, Vector3.zero, now + 0.85
				rec.DesiredLV, rec.DesiredAV = Vector2.zero, Vector3.zero
				rec.BlockedSec, rec.Warned = 0, false
				continue
			end
			rec.BlockedSec = 0
		end
		Coastal.brake(model,blocked)
		if blocked and not inGrace then
			rec.BlockedSec += dt
			local blockerPlr = nearestPlayer(pos, 26)
			if not rec.Warned and blockerPlr and rec.BlockedSec >= GameConfig.Vehicles.RoadRageBlockSec - 0.8 then
				rec.Warned = true
				Coastal.warnDriver(model, rec.Driver)
			end
			if rec.BlockedSec >= GameConfig.Vehicles.RoadRageBlockSec then
				if blockerPlr then
					TrafficAndRoadRage.TriggerRoadRage(model, blockerPlr)
					continue
				elseif not rec.Waypoint and rec.BlockedSec >= 5.0 and nearestPlayer(pos, 55) == nil then
					local wrapPos = Vector3.new(if rec.LaneDir == 1 then TRAFFIC_LANE_MIN_X + 4 else TRAFFIC_LANE_MAX_X - 4, TRAFFIC_SPAWN_Y, rec.TargetZ)
					if spotClear(wrapPos, 20, model) then
						rec.Chassis.AssemblyLinearVelocity = Vector3.zero
						rec.Chassis.AssemblyAngularVelocity = Vector3.zero
						model:PivotTo(CFrame.new(wrapPos) * CFrame.Angles(0, if rec.LaneDir == 1 then math.rad(-90) else math.rad(90), 0))
						rec.BlockedSec, rec.Warned, rec.LastVel, rec.GraceUntil = 0, false, Vector3.zero, now + 0.85
						continue
					end
					rec.BlockedSec = 0
				end
			end
		elseif stalled then
			rec.BlockedSec += dt
			if not rec.Waypoint and rec.BlockedSec >= 5.0 and nearestPlayer(pos, 55) == nil then
				local wrapPos = Vector3.new(if rec.LaneDir == 1 then TRAFFIC_LANE_MIN_X + 4 else TRAFFIC_LANE_MAX_X - 4, TRAFFIC_SPAWN_Y, rec.TargetZ)
				if spotClear(wrapPos, 20, model) then
					rec.Chassis.AssemblyLinearVelocity = Vector3.zero
					rec.Chassis.AssemblyAngularVelocity = Vector3.zero
					model:PivotTo(CFrame.new(wrapPos) * CFrame.Angles(0, if rec.LaneDir == 1 then math.rad(-90) else math.rad(90), 0))
					rec.BlockedSec, rec.Warned, rec.LastVel, rec.GraceUntil = 0, false, Vector3.zero, now + 0.85
					continue
				end
				rec.BlockedSec = 0
			end
		else
			rec.BlockedSec = math.max(0, rec.BlockedSec - dt * 1.5)
			if rec.BlockedSec == 0 then rec.Warned = false end
		end

		local spd = if blocked then 0 else GameConfig.Vehicles.TrafficSpeed
		if rec.Waypoint then
			rec.DesiredLV = Vector2.new(direction.X, direction.Z) * spd
		else
			local fwdRatio = if blocked then 0 else math.clamp(math.abs(vel.X) / 12, 0.25, 1)
			local zCorr = math.clamp((rec.TargetZ - pos.Z) * 1.8, -4.5, 4.5) * fwdRatio
			rec.DesiredLV = Vector2.new(rec.LaneDir * spd, zCorr)
		end
		local l = rec.Chassis.CFrame.LookVector
		local f = Vector3.new(l.X, 0, l.Z)
		local cur = if f.Magnitude > 0.01 then f.Unit else Vector3.new(rec.LaneDir, 0, 0)
		local yawErr = math.atan2(cur:Cross(direction).Y, cur:Dot(direction))
		local tiltAxis = rec.Chassis.CFrame.UpVector:Cross(Vector3.yAxis)
		rec.DesiredAV = Vector3.new(
			math.clamp(tiltAxis.X * 6.5, -3.5, 3.5),
			math.clamp(yawErr * 4.0, -2.5, 2.5),
			math.clamp(tiltAxis.Z * 6.5, -3.5, 3.5)
		)
		rec.DriveActive = true
	end
	if trafficRunning then spawnAcc += dt; if spawnAcc >= 1.5 then spawnAcc = 0; spawnTrafficCar() end end
end

function TrafficAndRoadRage.SpawnParkedCityCars()
	spawnParkedCityCars()
end
function TrafficAndRoadRage.StartTraffic()
	spawnParkedCityCars()
	trafficRunning, spawnAcc = true, 1.5
end
function TrafficAndRoadRage.StopAndClear()
	trafficRunning = false
	parkedCarsSpawned = false
	for model, rec in trafficMap do
		if rec.PromptConn then rec.PromptConn:Disconnect(); rec.PromptConn = nil end
		if rec.Driver and rec.Driver.Parent and rec.Driver:GetAttribute("IsTrafficDriver") == true then
			destroyDriverModel(rec.Driver)
		end
		trafficMap[model] = nil
	end
	for i = #detachedDrivers, 1, -1 do
		destroyDriverModel(detachedDrivers[i])
	end
	table.clear(detachedDrivers)
	table.clear(trafficMap)
	table.clear(dummyHitCd)
	getFactory().ClearAll()
end
function TrafficAndRoadRage.GetVehicleCount(): number return #getFactory().GetActiveVehicles() end

function TrafficAndRoadRage.Init(initDeps: TrafficDeps?)
	deps = initDeps or {}
	if initialized then return end
	initialized = true
	local vf = workspace:FindFirstChild("Vehicles")
	if not vf then local f = Instance.new("Folder"); f.Name, f.Parent = "Vehicles", workspace; vf = f end
	if vf then
		for _, c in vf:GetChildren() do if c:IsA("Model") then hookImpact(c) end end
		_folderConn = vf.ChildAdded:Connect(function(c: Instance) if c:IsA("Model") then task.defer(hookImpact, c) end end)
	end
	Remotes.get(Remotes.Names.RequestSpawnVehicle).OnServerEvent:Connect(function(plr: Player, vId: unknown)
		if type(vId) ~= "string" or not VALID_VEHICLES[vId] then return end
		local now = os.clock(); if now - (spawnCd[plr] or 0) < GameConfig.Vehicles.SpawnCooldownSec then return end
		spawnCd[plr] = now
		local cf = require(script.Parent.StarterDrive)(plr, getFactory().GetActiveVehicles(), WorldAnchors.Vehicles.PlayerVehicleSpawn)
		if not spotClear(cf.Position, 11, nil) then cf = cf * CFrame.new(0, 0, -16) end
		local car: Model = getFactory().SpawnVehicle(vId :: Types.VehicleId, cf, false)
		car:SetAttribute("OwnerUserId", plr.UserId); hookImpact(car)
		car:SetAttribute("CalledAt", workspace:GetServerTimeNow())
		Remotes.get(Remotes.Names.ToastEvent):FireClient(plr, "Spawned " .. vId .. "!", "Info")
		require(script.Parent.Parent.Data.StarterOnboardingService).NotifyEvent(plr, "CallCar")
	end)
	Players.PlayerRemoving:Connect(function(p: Player) spawnCd[p] = nil end)
	_preSimConn = RunService.PreSimulation:Connect(applyTrafficDrive)
	_heartbeatConn = RunService.Heartbeat:Connect(stepTraffic)
	spawnParkedCityCars()
end

return TrafficAndRoadRage
