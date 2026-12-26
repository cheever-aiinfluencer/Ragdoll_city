--!strict
-- Builds stylized drivable vehicles with snappy GTA Plane LinearVelocity + drift + ramp launch physics.

local Players, ReplicatedStorage, RunService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local VehicleDetailBuilder = require((script.Parent :: Instance):WaitForChild("VehicleDetailBuilder") :: ModuleScript)
local ServerRoot = (script.Parent :: Instance).Parent :: Instance
local WorldFolder = ServerRoot:WaitForChild("World")
local CustomAssetLoader = require(WorldFolder:WaitForChild("CustomAssetLoader") :: ModuleScript)
CustomAssetLoader.EnsureFolders()

type VehicleSpec = {
	Name: string, VisualId: Types.VehicleId, Size: Vector3, Body: Color3, Cabin: Color3, Accent: Color3,
	CabSize: Vector3, CabOff: Vector3, Siren: boolean, Spoiler: boolean, Accel: number, Turn: number,
	BodyMaterial: Enum.Material, BodyReflectance: number,
}
type VehicleRecord = {
	Model: Model, Id: string, Chassis: Part, Seat: VehicleSeat, Size: Vector3,
	LV: LinearVelocity, AV: AngularVelocity, SirenL: Part?, SirenR: Part?,
	StrobeA: Color3, StrobeB: Color3, SmokeL: ParticleEmitter, SmokeR: ParticleEmitter,
	RayParams: RaycastParams, Wheels: { Part }, Braking: boolean, Speed: number, VelXZ: Vector3, WasAirborne: boolean, Drifting: boolean,
	Conn: RBXScriptConnection?,
}

local MUSCLE_COLORS: { Color3 } = { Color3.fromRGB(138, 22, 26), Color3.fromRGB(168, 64, 20) }
local SEDAN_COLORS: { Color3 } = { Color3.fromRGB(158, 165, 174), Color3.fromRGB(34, 48, 72) }
local LOWRIDER_COLORS: { Color3 } = { Color3.fromRGB(92, 34, 146), Color3.fromRGB(28, 118, 112) }
local SUPERCAR_COLORS: { Color3 } = { Color3.fromRGB(204, 24, 38), Color3.fromRGB(238, 240, 246) }

local SPECS: { [string]: VehicleSpec } = {
	MuscleCar = {
		Name = "Muscle Car", VisualId = "MuscleCar", Size = Vector3.new(7.4, 2.2, 14.4), Body = Color3.fromRGB(138, 22, 26), Cabin = Color3.fromRGB(138, 22, 26), Accent = Color3.fromRGB(28, 30, 34),
		CabSize = Vector3.new(6.1, 2.35, 5.7), CabOff = Vector3.new(0, 2.18, 0.9), Siren = false, Spoiler = true, Accel = 36, Turn = 1.90, BodyMaterial = Enum.Material.Metal, BodyReflectance = 0.24,
	},
	PoliceCruiser = {
		Name = "Police Cruiser", VisualId = "PoliceCruiser", Size = Vector3.new(7.4, 2.2, 14.8), Body = Color3.fromRGB(20, 22, 26), Cabin = Color3.fromRGB(234, 237, 240), Accent = Color3.fromRGB(20, 24, 32),
		CabSize = Vector3.new(6.3, 2.45, 6.4), CabOff = Vector3.new(0, 2.24, 0.3), Siren = true, Spoiler = false, Accel = 34, Turn = 1.85, BodyMaterial = Enum.Material.SmoothPlastic, BodyReflectance = 0.20,
	},
	SwatVan = {
		Name = "SWAT Van", VisualId = "SwatVan", Size = Vector3.new(8.2, 2.4, 16.8), Body = Color3.fromRGB(36, 40, 46), Cabin = Color3.fromRGB(32, 36, 42), Accent = Color3.fromRGB(52, 58, 68),
		CabSize = Vector3.new(7.8, 3.6, 12.2), CabOff = Vector3.new(0, 2.85, 1.8), Siren = true, Spoiler = false, Accel = 26, Turn = 1.50, BodyMaterial = Enum.Material.SmoothPlastic, BodyReflectance = 0.06,
	},
	CitySedan = {
		Name = "City Sedan", VisualId = "CitySedan", Size = Vector3.new(7.0, 2.05, 13.6), Body = Color3.fromRGB(158, 165, 174), Cabin = Color3.fromRGB(158, 165, 174), Accent = Color3.fromRGB(196, 202, 210),
		CabSize = Vector3.new(5.9, 2.35, 6.2), CabOff = Vector3.new(0, 2.16, 0.35), Siren = false, Spoiler = false, Accel = 30, Turn = 1.80, BodyMaterial = Enum.Material.Metal, BodyReflectance = 0.22,
	},
	Lowrider = {
		Name = "Lowrider", VisualId = "CitySedan", Size = Vector3.new(7.3, 1.95, 14.6), Body = Color3.fromRGB(92, 34, 146), Cabin = Color3.fromRGB(238, 224, 196), Accent = Color3.fromRGB(218, 182, 74),
		CabSize = Vector3.new(6.0, 2.25, 6.0), CabOff = Vector3.new(0, 2.08, 0.55), Siren = false, Spoiler = false, Accel = 32, Turn = 1.85, BodyMaterial = Enum.Material.Metal, BodyReflectance = 0.30,
	},
	SuperCar = {
		Name = "Super Car", VisualId = "SuperCar", Size = Vector3.new(7.6, 1.78, 14.8), Body = Color3.fromRGB(204, 24, 38), Cabin = Color3.fromRGB(22, 24, 28), Accent = Color3.fromRGB(24, 26, 30),
		CabSize = Vector3.new(5.6, 1.95, 5.4), CabOff = Vector3.new(0, 1.88, 0.55), Siren = false, Spoiler = true, Accel = 44, Turn = 2.05, BodyMaterial = Enum.Material.Metal, BodyReflectance = 0.34,
	},
	ArmoredSUV = {
		Name = "Armored SUV", VisualId = "ArmoredSUV", Size = Vector3.new(7.8, 2.35, 15.6), Body = Color3.fromRGB(38, 42, 48), Cabin = Color3.fromRGB(34, 38, 44), Accent = Color3.fromRGB(20, 22, 26),
		CabSize = Vector3.new(7.0, 2.85, 9.4), CabOff = Vector3.new(0, 2.52, 1.25), Siren = false, Spoiler = false, Accel = 31, Turn = 1.65, BodyMaterial = Enum.Material.SmoothPlastic, BodyReflectance = 0.06,
	},
}

local DIM_A, DIM_B = Color3.fromRGB(28, 44, 82), Color3.fromRGB(82, 34, 26)
local WHEEL_PHYS_ROLLING = PhysicalProperties.new(2.4, 0.01, 0.0, 100, 100)
local WHEEL_PHYS_BRAKING = PhysicalProperties.new(2.4, 0.65, 0.0, 12, 100)
local VehicleFactory = {}
local vehiclesFolder: Folder?, heartbeatConn: RBXScriptConnection? = nil, nil
local activeList: { VehicleRecord }, activeByModel: { [Model]: VehicleRecord } = {}, {}
local spawnSeq, sirenPhase = 0, 0

local function getFolder(): Folder
	if vehiclesFolder and vehiclesFolder.Parent then return vehiclesFolder end
	local found = workspace:FindFirstChild("Vehicles")
	if found and found:IsA("Folder") then vehiclesFolder = found; return found end
	local f = Instance.new("Folder"); f.Name, f.Parent = "Vehicles", workspace; vehiclesFolder = f; return f
end

local function isPlayerSeated(seat: VehicleSeat): boolean
	local occ = seat.Occupant
	return occ ~= nil and occ.Parent ~= nil and Players:GetPlayerFromCharacter(occ.Parent) ~= nil
end

local function createSmokeEmitter(chassis: Part, name: string, offset: Vector3): ParticleEmitter
	local att = Instance.new("Attachment"); att.Name, att.Position, att.Parent = name, offset, chassis
	local pe = Instance.new("ParticleEmitter"); pe.Name = "TireSmoke"
	pe.Color = ColorSequence.new(Color3.fromRGB(242, 244, 248), Color3.fromRGB(185, 192, 200))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.4, 2.2), NumberSequenceKeypoint.new(1, 3.6) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.30), NumberSequenceKeypoint.new(0.65, 0.68), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime, pe.Rate, pe.Speed, pe.Drag = NumberRange.new(0.42, 0.80), 30, NumberRange.new(2, 6), 4.5
	pe.SpreadAngle, pe.RotSpeed, pe.LockedToPart, pe.Enabled, pe.Parent = Vector2.new(36, 36), NumberRange.new(-90, 90), false, false, att
	return pe
end

local function setDriftVisuals(rec: VehicleRecord, active: boolean)
	if rec.SmokeL.Enabled ~= active then rec.SmokeL.Enabled = active end
	if rec.SmokeR.Enabled ~= active then rec.SmokeR.Enabled = active end
	if rec.Drifting ~= active then rec.Drifting = active; rec.Model:SetAttribute("Drifting", active) end
end

local function setWheelBraking(rec: VehicleRecord, braking: boolean)
	if rec.Braking == braking then return end
	rec.Braking = braking
	local phys = if braking then WHEEL_PHYS_BRAKING else WHEEL_PHYS_ROLLING
	for _, wp in rec.Wheels do
		if wp.Parent then wp.CustomPhysicalProperties = phys end
	end
end

local function evictOldest()
	local pick: VehicleRecord? = nil
	for _, r in activeList do if not isPlayerSeated(r.Seat) and r.Model:GetAttribute("IsTraffic") == true then pick = r; break end end
	if not pick then
		for _, r in activeList do
			if not isPlayerSeated(r.Seat) and r.Model:GetAttribute("IsParkedCityCar") ~= true and r.Model:GetAttribute("IsGangVehicle") ~= true then
				pick = r; break
			end
		end
	end
	if not pick then for _, r in activeList do if not isPlayerSeated(r.Seat) then pick = r; break end end end
	if pick or activeList[1] then VehicleFactory.DestroyVehicle((pick or activeList[1]).Model) end
end

local function attachCustomVehicleLights(model: Model, chassis: Part, spec: VehicleSpec): { SirenL: Part?, SirenR: Part?, StrobeColorA: Color3?, StrobeColorB: Color3? }
	local hasSpotLight = false
	local sirenL: Part? = nil
	local sirenR: Part? = nil
	for _, desc in model:GetDescendants() do
		if desc:IsA("SpotLight") then
			hasSpotLight = true
		elseif desc:IsA("Part") then
			if desc.Name == "SirenLeft" then sirenL = desc
			elseif desc.Name == "SirenRight" then sirenR = desc end
		end
	end
	if not hasSpotLight then
		local hW, hL = spec.Size.X * 0.5, spec.Size.Z * 0.5
		for _, sx in { -1, 1 } do
			local emitter = Instance.new("Part")
			emitter.Name = if sx < 0 then "HeadlightEmitterL" else "HeadlightEmitterR"
			emitter.Size = Vector3.new(0.4, 0.3, 0.2)
			emitter.Transparency, emitter.Anchored, emitter.CanCollide, emitter.Massless, emitter.CanQuery, emitter.CanTouch = 1, false, false, true, false, false
			emitter.CFrame = chassis.CFrame * CFrame.new(sx * (hW - 1.06), 0.46, -hL + 0.15)
			emitter.Parent = model
			local w = Instance.new("WeldConstraint"); w.Part0, w.Part1, w.Parent = chassis, emitter, emitter
			local spot = Instance.new("SpotLight")
			spot.Color, spot.Brightness, spot.Range, spot.Angle = Color3.fromRGB(255, 246, 224), 1.15, 26, 50
			spot.Face, spot.Shadows, spot.Parent = Enum.NormalId.Front, false, emitter
		end
	end
	if spec.Siren and (not sirenL or not sirenR) then
		local barY = spec.CabOff.Y + spec.CabSize.Y * 0.5 + 0.24
		local barZ = if spec.VisualId == "SwatVan" then spec.CabOff.Z - 4.8 else spec.CabOff.Z - 0.25
		local function makeStrobe(name: string, xOff: number, col: Color3): Part
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = name, Vector3.new(1.5, 0.22, 0.68), col, Enum.Material.Neon
			p.Anchored, p.CanCollide, p.Massless, p.CanQuery, p.CanTouch = false, false, true, false, false
			p.CFrame, p.Parent = chassis.CFrame * CFrame.new(xOff, barY, barZ), model
			local w = Instance.new("WeldConstraint"); w.Part0, w.Part1, w.Parent = chassis, p, p
			return p
		end
		if not sirenL then sirenL = makeStrobe("SirenLeft", -1.26, Color3.fromRGB(36, 128, 255)) end
		if not sirenR then sirenR = makeStrobe("SirenRight", 1.26, Color3.fromRGB(232, 34, 34)) end
	end
	return {
		SirenL = sirenL,
		SirenR = sirenR,
		StrobeColorA = Color3.fromRGB(36, 128, 255),
		StrobeColorB = Color3.fromRGB(232, 34, 34),
	}
end

local function stepDrivers(dt: number)
	sirenPhase += dt
	local flashA = math.floor(sirenPhase * 4.5) % 2 == 0
	for i = #activeList, 1, -1 do
		local rec = activeList[i]
		if not rec.Model.Parent or not rec.Chassis.Parent then activeByModel[rec.Model] = nil; table.remove(activeList, i); continue end
		local playerDriving = isPlayerSeated(rec.Seat)
		if rec.SirenL and rec.SirenR then
			local lit = playerDriving or rec.Model:GetAttribute("SirenActive") == true
			rec.SirenL.Color = if lit and flashA then rec.StrobeA else DIM_A
			rec.SirenR.Color = if lit and not flashA then rec.StrobeB else DIM_B
		end
		if rec.Model:GetAttribute("IsGrabbed") == true then
			setWheelBraking(rec, false)
			rec.Speed, rec.VelXZ, rec.LV.Enabled, rec.AV.Enabled = 0, Vector3.zero, false, false; setDriftVisuals(rec, false); continue
		end
		if playerDriving then
			-- Client network owner drives LV/AV at 60fps with zero lag (VehicleDriveClient.luau);
			-- server still runs sirens above and guards against runaway speed.
			setWheelBraking(rec, false)
			setDriftVisuals(rec, rec.Model:GetAttribute("Drifting") == true)
		else
			-- CRITICAL REGRESSION GUARD: never touch PlaneVelocity/LV/AV or IsTraffic for NPC TrafficDriver cars.
			setDriftVisuals(rec, false)
			if rec.Model:GetAttribute("IsTraffic") == true then
				setWheelBraking(rec, false)
			elseif rec.Seat.Occupant == nil then
				setWheelBraking(rec, true)
				rec.Speed, rec.VelXZ = 0, Vector3.zero
				if rec.LV.Enabled then rec.LV.Enabled, rec.LV.PlaneVelocity = false, Vector2.zero end
				if rec.AV.Enabled then rec.AV.Enabled, rec.AV.AngularVelocity = false, Vector3.zero end
			end
		end
	end
end

function VehicleFactory.DestroyVehicle(model: Model)
	local rec = activeByModel[model]
	if rec then
		activeByModel[model] = nil
		local idx = table.find(activeList, rec); if idx then table.remove(activeList, idx) end
		if rec.Conn then rec.Conn:Disconnect(); rec.Conn = nil end
	end
	if model.Parent then model:Destroy() end
end

function VehicleFactory.SpawnVehicle(vehicleId: Types.VehicleId | string, spawnCF: CFrame, isTraffic: boolean?): Model
	if not heartbeatConn then heartbeatConn = RunService.Heartbeat:Connect(stepDrivers) end
	local id: string = if SPECS[vehicleId] then vehicleId else "CitySedan"
	while #activeList >= GameConfig.Limits.MaxActiveVehicles do evictOldest() end
	local spec = SPECS[id]
	local bCol = if id == "CitySedan" then SEDAN_COLORS[math.random(1, #SEDAN_COLORS)] elseif id == "MuscleCar" then MUSCLE_COLORS[math.random(1, #MUSCLE_COLORS)] elseif id == "Lowrider" then LOWRIDER_COLORS[math.random(1, #LOWRIDER_COLORS)] elseif id == "SuperCar" then SUPERCAR_COLORS[math.random(1, #SUPERCAR_COLORS)] else spec.Body
	local cCol = if id == "CitySedan" or id == "MuscleCar" then bCol else spec.Cabin
	spawnSeq += 1
	local model = Instance.new("Model"); model.Name = string.format("%s_%d", id, spawnSeq)
	local chassis = Instance.new("Part")
	chassis.Name, chassis.Size, chassis.Transparency, chassis.CanCollide, chassis.CanTouch = "Chassis", spec.Size, 1, false, true
	chassis.Material, chassis.CFrame, chassis.CustomPhysicalProperties, chassis.Parent = Enum.Material.SmoothPlastic, spawnCF, PhysicalProperties.new(1.8, 0.02, 0.0, 1, 1), model
	-- Raised upper hull collider (0.88 stud ground clearance) + 4 smooth spherical wheel colliders so cars roll effortlessly over curbs & ragdolls
	local hull = Instance.new("Part")
	hull.Name, hull.Transparency, hull.CanCollide, hull.CanQuery, hull.CanTouch, hull.Massless = "UpperHullCollider", 1, true, false, false, true
	hull.Size = Vector3.new(spec.Size.X - 0.25, spec.Size.Y * 0.68, spec.Size.Z - 0.65)
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.04, 0.0, 1, 1)
	hull.CFrame, hull.Parent = chassis.CFrame * CFrame.new(0, 0.56, 0), model
	local hw = Instance.new("WeldConstraint"); hw.Part0, hw.Part1, hw.Parent = chassis, hull, hull
	local isHeavy = spec.VisualId == "SwatVan" or spec.VisualId == "ArmoredSUV"
	local wR = if isHeavy then 1.04 else 0.84
	local axleZ = if isHeavy then spec.Size.Z * 0.5 - 3.0 else spec.Size.Z * 0.5 - 2.55
	local initialBraking = isTraffic ~= true
	local wPhys = if initialBraking then WHEEL_PHYS_BRAKING else WHEEL_PHYS_ROLLING
	local wheels: { Part } = {}
	local wheelTrackX = math.max(spec.Size.X * 0.5 - wR - 0.15, 1.45)
	local wIdx = 0
	for _, sz in { -1, 1 } do
		for _, sx in { -1, 1 } do
			wIdx += 1
			local wp = Instance.new("Part")
			wp.Name, wp.Shape, wp.Transparency, wp.CanCollide, wp.CanQuery, wp.CanTouch = "WheelCollider_" .. wIdx, Enum.PartType.Ball, 1, true, false, false
			wp.Size, wp.CustomPhysicalProperties = Vector3.new(wR * 2, wR * 2, wR * 2), wPhys
			wp.CFrame, wp.Parent = chassis.CFrame * CFrame.new(sx * wheelTrackX, -spec.Size.Y * 0.5 + wR, sz * axleZ), model
			local ww = Instance.new("WeldConstraint"); ww.Part0, ww.Part1, ww.Parent = chassis, wp, wp
			table.insert(wheels, wp)
		end
	end
	local visuals: { SirenL: Part?, SirenR: Part?, StrobeColorA: Color3?, StrobeColorB: Color3? }
	if CustomAssetLoader.MountCustomVehicleBody(model, chassis, id, spec.Size) then
		model:SetAttribute("IsCustomAsset", true)
		-- Fit physics wheels & upper hull strictly inside visual custom body bounds (zero invisible curb overhang!)
		local bodyMdl = model:FindFirstChild("CustomVehicleBody")
		if bodyMdl and bodyMdl:IsA("Model") then
			local _, visSz = bodyMdl:GetBoundingBox()
			hull.Size = Vector3.new(math.max(visSz.X - 0.4, 3.6), spec.Size.Y * 0.62, math.max(visSz.Z - 0.85, 8.0))
			hull.CFrame = chassis.CFrame * CFrame.new(0, 0.62, 0)
			local slotNames = { "Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR" }
			for i, slotName in slotNames do
				local visW = bodyMdl:FindFirstChild(slotName, true)
				local physW = wheels[i]
				if visW and visW:IsA("BasePart") and physW then
					local loc = chassis.CFrame:PointToObjectSpace(visW.Position)
					local sx = if loc.X < 0 then -1 else 1
					local outerX = math.abs(loc.X) + visW.Size.X * 0.5
					local centerX = sx * math.max(outerX - wR, 1.35)
					physW.CFrame = chassis.CFrame * CFrame.new(centerX, -spec.Size.Y * 0.5 + wR, loc.Z)
				end
			end
		end
		visuals = attachCustomVehicleLights(model, chassis, spec)
	else
		visuals = VehicleDetailBuilder.BuildVisuals(model, chassis, spec.VisualId, {
			Size = spec.Size, Accent = spec.Accent, CabSize = spec.CabSize, CabOff = spec.CabOff,
			Siren = spec.Siren, Spoiler = spec.Spoiler, BodyMaterial = spec.BodyMaterial, BodyReflectance = spec.BodyReflectance,
		}, bCol, cCol)
	end
	local seat = Instance.new("VehicleSeat")
	seat.Name, seat.Size, seat.Transparency, seat.CanCollide, seat.Massless = "DriverSeat", Vector3.new(2.2, 0.4, 2.2), 1, false, true
	-- Keep shadows on wheels and body panels, skip colliders, recessed details, and small moving trim.
	for _,piece in model:GetDescendants() do
		if piece:IsA("BasePart") and (piece.Transparency >= 0.95 or piece.Size.Magnitude < 2.5 or piece.Material == Enum.Material.Neon
			or piece.Name == "InteriorDash" or string.find(piece.Name, "RimWell", 1, true) ~= nil or string.find(piece.Name, "ArchLip", 1, true) ~= nil) then
			piece.CastShadow = false
		end
	end
	if visuals.SirenL then visuals.SirenL.CastShadow=false end
	if visuals.SirenR then visuals.SirenR.CastShadow=false end
	seat.HeadsUpDisplay, seat.Torque, seat.MaxSpeed = false, 0, (GameConfig.Vehicles.MaxSpeedByType :: { [string]: number })[id] or 64
	local seatY = if id == "SwatVan" then 0.2 elseif id == "ArmoredSUV" then -0.15 else -0.65
	seat.CFrame, seat.Parent = chassis.CFrame * CFrame.new(0, seatY, spec.CabOff.Z - 0.35), model
	local sw = Instance.new("WeldConstraint"); sw.Part0, sw.Part1, sw.Parent = chassis, seat, seat
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.HoldDuration, prompt.RequiresLineOfSight, prompt.Parent = "Drive", spec.Name, 11, 0, false, seat
	prompt.Triggered:Connect(function(plr: Player)
		local hum = if plr.Character then plr.Character:FindFirstChildOfClass("Humanoid") else nil
		if hum and hum.Health > 0 and not hum.Sit and not seat.Occupant then seat:Sit(hum) end
	end)
	local att = Instance.new("Attachment"); att.Name, att.Parent = "DriveAttachment", chassis
	local lv = Instance.new("LinearVelocity")
	lv.Name, lv.Attachment0, lv.VelocityConstraintMode, lv.RelativeTo = "DriveVelocity", att, Enum.VelocityConstraintMode.Plane, Enum.ActuatorRelativeTo.World
	lv.PrimaryTangentAxis, lv.SecondaryTangentAxis, lv.Enabled, lv.Parent = Vector3.xAxis, Vector3.zAxis, false, chassis
	local av = Instance.new("AngularVelocity")
	av.Name, av.Attachment0, av.RelativeTo, av.Enabled, av.Parent = "DriveTurn", att, Enum.ActuatorRelativeTo.World, false, chassis
	local rX, rY, rZ = spec.Size.X * 0.46, -spec.Size.Y * 0.5 + 0.35, spec.Size.Z * 0.5 - 2.55
	local smokeL, smokeR = createSmokeEmitter(chassis, "RearSmokeL", Vector3.new(-rX, rY, rZ)), createSmokeEmitter(chassis, "RearSmokeR", Vector3.new(rX, rY, rZ))
	local rayParams = RaycastParams.new(); rayParams.FilterType, rayParams.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { model }
	model.PrimaryPart = chassis
	model:SetAttribute("IsVehicle", true); model:SetAttribute("VehicleId", id); model:SetAttribute("VehicleType", id)
	model:SetAttribute("IsTraffic", isTraffic == true); model:SetAttribute("Grabbable", true); model:SetAttribute("Drifting", false)
	model:SetAttribute("OwnerUserId", 0); model:SetAttribute("HitCount", 0); model:SetAttribute("SirenActive", false)
	model:SetAttribute("DriveMaxSpeed", (GameConfig.Vehicles.MaxSpeedByType :: { [string]: number })[id] or 64)
	model:SetAttribute("DriveAccel", spec.Accel); model:SetAttribute("DriveTurn", spec.Turn)
	model.Parent = getFolder()
	pcall(function() chassis:SetNetworkOwner(nil) end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		-- The Drive prompt consumes E before the seated exit action can receive it.
		prompt.Enabled = seat.Occupant == nil
		local occ = seat.Occupant
		local r = activeByModel[model]
		if occ and occ.Parent then
			local plr = Players:GetPlayerFromCharacter(occ.Parent)
			if plr then
				model:SetAttribute("IsTraffic", false); model:SetAttribute("OwnerUserId", plr.UserId)
				if r then setWheelBraking(r, false) end
				pcall(function() chassis:SetNetworkOwner(plr) end)
				if chassis.CFrame.UpVector.Y < 0.55 then
					local l = chassis.CFrame.LookVector
					chassis.CFrame = CFrame.new(chassis.Position + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, math.atan2(-l.X, -l.Z), 0)
				end
			end
		else
			if r and model:GetAttribute("IsTraffic") ~= true and model:GetAttribute("IsGrabbed") ~= true then
				setWheelBraking(r, true)
			end
			pcall(function() chassis:SetNetworkOwner(nil) end)
		end
	end)
	local rec: VehicleRecord = {
		Model = model, Id = id, Chassis = chassis, Seat = seat, Size = spec.Size, LV = lv, AV = av,
		SirenL = visuals.SirenL, SirenR = visuals.SirenR, SmokeL = smokeL, SmokeR = smokeR, RayParams = rayParams,
		Wheels = wheels, Braking = initialBraking,
		StrobeA = visuals.StrobeColorA or Color3.fromRGB(40, 140, 255), StrobeB = visuals.StrobeColorB or Color3.fromRGB(255, 52, 52),
		Speed = 0, VelXZ = Vector3.zero, WasAirborne = false, Drifting = false,
		Conn = model.Destroying:Connect(function() VehicleFactory.DestroyVehicle(model) end),
	}
	table.insert(activeList, rec); activeByModel[model] = rec
	return model
end

-- One session delivery. The permanent garage unlock still belongs to Mission 6.
function VehicleFactory.DeliverGift(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then return false end
	if #activeList >= GameConfig.Limits.MaxActiveVehicles then
		local available = false
		for _, rec in activeList do
			if not isPlayerSeated(rec.Seat) then available = true; break end
		end
		if not available then return false end
	end

	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local forward = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	local bounds = OverlapParams.new()
	bounds.RespectCanCollide = true
	bounds.MaxParts = 1
	for _, angle in { 0, 90, -90, 180, 45, -45, 135, -135 } do
		local offset = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(forward) * 18
		local hit = workspace:Raycast(root.Position + offset + Vector3.yAxis * 5, -Vector3.yAxis * 16, ray)
		if not hit or hit.Normal.Y < 0.96 or not hit.Instance.Anchored then continue end
		if math.abs(hit.Position.Y - (root.Position.Y - 3)) > 4 then continue end
		local cf = CFrame.lookAlong(hit.Position + Vector3.yAxis * 3.2, forward)
		if #workspace:GetPartBoundsInBox(cf, Vector3.new(9, 5.5, 16), bounds) > 0 then continue end
		local model = VehicleFactory.SpawnVehicle("SuperCar", cf, false)
		model:SetAttribute("PersonalOwnerUserId", player.UserId)
		model:SetAttribute("OwnerUserId", player.UserId)
		model:SetAttribute("CalledAt", workspace:GetServerTimeNow())
		return true
	end
	return false
end

function VehicleFactory.GetActiveVehicles(): { Model }
	local out: { Model } = {}; for _, r in activeList do if r.Model.Parent then table.insert(out, r.Model) end end; return out
end

function VehicleFactory.ClearAll()
	for i = #activeList, 1, -1 do VehicleFactory.DestroyVehicle(activeList[i].Model) end
end

return VehicleFactory
