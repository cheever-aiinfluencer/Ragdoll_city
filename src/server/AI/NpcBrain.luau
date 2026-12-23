--!strict
-- Single throttled Heartbeat AI state machine for Hothead, Coward, Medic, and Cop NPCs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local NpcAppearanceBuilder = require((script.Parent :: Instance):WaitForChild("NpcAppearanceBuilder") :: ModuleScript)
local NpcAnimator = require((script.Parent :: Instance):WaitForChild("NpcAnimator") :: ModuleScript)
local CityLife = require(script.Parent.CityLife)
local NpcGunfire = require((script.Parent :: Instance):WaitForChild("NpcGunfire") :: ModuleScript)
local ShotResponse = require((script.Parent :: Instance):WaitForChild("ShotResponse") :: ModuleScript)
local Navigation = require(script.Parent.NpcNavigation)
local MedicRescue = require(script.Parent.MedicRescue)
local Pursuit = require(script.Parent.NpcPursuit)
local Bounties = require(script.Parent.Parent:WaitForChild("Vehicles"):WaitForChild("Bounties") :: ModuleScript)

export type NpcBrainDeps = {
	DummySpawner: { [string]: any }?, RagdollRig: { [string]: any }?, LimbDamage: { [string]: any }?,
	OnBark: ((npc: Model, category: Types.VoiceCategory, overrideText: string?) -> ())?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
}

type StreetGoal = { Pos: Vector3, LookAt: Vector3 }
type BrainRecord = {
	Model: Model, Archetype: Types.NpcArchetype, State: Types.NpcMood, HomeDistrict: string, Brave: boolean,
	StrollSpeed: number, JogSpeed: number, PanicSpeed: number,
	GoalPos: Vector3?, GoalLookAt: Vector3?, GoalIndex: number, GoalDeadline: number, IdleUntil: number,
	Target: Instance?, ThreatOrigin: Vector3?, StateUntil: number, NextActionTime: number,
}

local AI_TICK_SEC, FLEE_SEC, COMBAT_SEC, MELEE_CD = 0.2, 6.0, 14.0, 1.35
local COP_RANGE = 6.5
local LIMBS: { Types.LimbId } = { "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local DISTRICT_GOALS: { [string]: { StreetGoal } } = {
	MainStreet = {
		-- Spread across West, Central & East Main Street sidewalks (clear of South Avenue X[-20, 20])
		{ Pos = Vector3.new(-136, 2, 26.5), LookAt = Vector3.new(-136, 2, 38) },
		{ Pos = Vector3.new(-108, 2, 26.5), LookAt = Vector3.new(-108, 2, 38) },
		{ Pos = Vector3.new(-74, 2, 26.5), LookAt = Vector3.new(-74, 2, 38) },
		{ Pos = Vector3.new(-42, 2, 26.5), LookAt = Vector3.new(-42, 2, 38) },
		{ Pos = Vector3.new(42, 2, 26.5), LookAt = Vector3.new(42, 2, 38) },
		{ Pos = Vector3.new(74, 2, 26.5), LookAt = Vector3.new(74, 2, 38) },
		{ Pos = Vector3.new(108, 2, 26.5), LookAt = Vector3.new(108, 2, 38) },
		{ Pos = Vector3.new(136, 2, 26.5), LookAt = Vector3.new(136, 2, 38) },
		-- North storefronts & Lab frontage
		{ Pos = Vector3.new(-136, 2, -26.5), LookAt = Vector3.new(-136, 2, -38) },
		{ Pos = Vector3.new(-104, 2, -26.5), LookAt = Vector3.new(-104, 2, -38) },
		{ Pos = Vector3.new(-64, 2, -26.5), LookAt = Vector3.new(-64, 2, -38) },
		{ Pos = Vector3.new(64, 2, -26.5), LookAt = Vector3.new(64, 2, -38) },
		{ Pos = Vector3.new(104, 2, -26.5), LookAt = Vector3.new(104, 2, -38) },
		{ Pos = Vector3.new(136, 2, -26.5), LookAt = Vector3.new(136, 2, -38) },
		-- Benches, curbs & outer crosswalk corners
		{ Pos = Vector3.new(-122, 2, 19.5), LookAt = Vector3.new(-122, 2, 0) },
		{ Pos = Vector3.new(-56, 2, 19.5), LookAt = Vector3.new(-56, 2, 0) },
		{ Pos = Vector3.new(56, 2, 19.5), LookAt = Vector3.new(56, 2, 0) },
		{ Pos = Vector3.new(122, 2, 19.5), LookAt = Vector3.new(122, 2, 0) },
		{ Pos = Vector3.new(-122, 2, -19.5), LookAt = Vector3.new(-122, 2, 0) },
		{ Pos = Vector3.new(-52, 2, -19.5), LookAt = Vector3.new(-52, 2, 0) },
		{ Pos = Vector3.new(52, 2, -19.5), LookAt = Vector3.new(52, 2, 0) },
		{ Pos = Vector3.new(122, 2, -19.5), LookAt = Vector3.new(122, 2, 0) },
	},
	Suburban = {
		{ Pos = Vector3.new(-17, 2, 52), LookAt = Vector3.new(0, 2, 52) },
		{ Pos = Vector3.new(17, 2, 68), LookAt = Vector3.new(0, 2, 68) },
		{ Pos = Vector3.new(-17, 2, 96), LookAt = Vector3.new(0, 2, 104) },
		{ Pos = Vector3.new(17, 2, 122), LookAt = Vector3.new(0, 2, 136) },
		{ Pos = Vector3.new(-36, 2, 146), LookAt = Vector3.new(0, 2, 166) },
		{ Pos = Vector3.new(-36, 2, 178), LookAt = Vector3.new(-54, 2, 173) },
		{ Pos = Vector3.new(36, 2, 146), LookAt = Vector3.new(0, 2, 166) },
		{ Pos = Vector3.new(36, 2, 178), LookAt = Vector3.new(54, 2, 173) },
		{ Pos = Vector3.new(-14, 2, 198), LookAt = Vector3.new(0, 2, 212) },
		{ Pos = Vector3.new(24, 2, 198), LookAt = Vector3.new(0, 2, 166) },
		{ Pos = Vector3.new(-46, 2, 204), LookAt = Vector3.new(-58, 2, 206) },
		{ Pos = Vector3.new(46, 2, 204), LookAt = Vector3.new(58, 2, 206) },
	},
	Construction = {
		{ Pos = Vector3.new(-156, 2, 22), LookAt = Vector3.new(-208, 2, -6) },
		{ Pos = Vector3.new(-156, 2, -22), LookAt = Vector3.new(-208, 2, -6) },
		{ Pos = Vector3.new(-188, 2, 14), LookAt = Vector3.new(-208, 2, -6) },
		{ Pos = Vector3.new(-188, 2, -24), LookAt = Vector3.new(-208, 2, -6) },
		{ Pos = Vector3.new(-234, 2, 16), LookAt = Vector3.new(-208, 2, -6) },
		{ Pos = Vector3.new(-236, 2, -28), LookAt = Vector3.new(-232, 2, -18) },
		{ Pos = Vector3.new(-218, 2, 26), LookAt = Vector3.new(-220, 2, 34) },
		{ Pos = Vector3.new(-244, 2, 22), LookAt = Vector3.new(-258, 2, 24) },
	},
	Overpass = {
		{ Pos = Vector3.new(156, 2, -22), LookAt = Vector3.new(184, 14, 0) },
		{ Pos = Vector3.new(156, 2, 22), LookAt = Vector3.new(184, 14, 0) },
		{ Pos = Vector3.new(192, 2, -22), LookAt = Vector3.new(192, 2, 0) },
		{ Pos = Vector3.new(192, 2, 22), LookAt = Vector3.new(192, 2, 0) },
		{ Pos = Vector3.new(236, 2, -22), LookAt = Vector3.new(236, 2, 0) },
		{ Pos = Vector3.new(236, 2, 22), LookAt = Vector3.new(236, 2, 0) },
		{ Pos = Vector3.new(262, 2, -22), LookAt = Vector3.new(236, 2, 0) },
		{ Pos = Vector3.new(262, 2, 22), LookAt = Vector3.new(236, 2, 0) },
	},
	OverpassDeck = {
		{ Pos = Vector3.new(184, 15, -6), LookAt = Vector3.new(207, 15, 0) },
		{ Pos = Vector3.new(198, 15, 6), LookAt = Vector3.new(207, 15, 0) },
		{ Pos = Vector3.new(186, 15, 7), LookAt = Vector3.new(195, 15, -2) },
		{ Pos = Vector3.new(200, 15, -7), LookAt = Vector3.new(195, 15, -2) },
	},
	NorthBlvd = {
		{ Pos = Vector3.new(-280, 2, -210), LookAt = Vector3.new(-240, 2, -210) },
		{ Pos = Vector3.new(-196, 2, -228), LookAt = Vector3.new(-180, 2, -242) },
		{ Pos = Vector3.new(-140, 2, -196), LookAt = Vector3.new(-140, 2, -220) },
		{ Pos = Vector3.new(-54, 2, -196), LookAt = Vector3.new(0, 2, -196) },
		{ Pos = Vector3.new(54, 2, -196), LookAt = Vector3.new(0, 2, -196) },
		{ Pos = Vector3.new(152, 2, -210), LookAt = Vector3.new(200, 2, -210) },
		{ Pos = Vector3.new(228, 2, -226), LookAt = Vector3.new(244, 2, -238) },
		{ Pos = Vector3.new(296, 2, -206), LookAt = Vector3.new(260, 2, -206) },
	},
	SouthBlvd = {
		{ Pos = Vector3.new(-284, 2, 286), LookAt = Vector3.new(-220, 2, 286) },
		{ Pos = Vector3.new(-218, 2, 316), LookAt = Vector3.new(-206, 2, 330) },
		{ Pos = Vector3.new(-136, 2, 272), LookAt = Vector3.new(-136, 2, 296) },
		{ Pos = Vector3.new(-46, 2, 264), LookAt = Vector3.new(0, 2, 264) },
		{ Pos = Vector3.new(46, 2, 264), LookAt = Vector3.new(0, 2, 264) },
		{ Pos = Vector3.new(146, 2, 272), LookAt = Vector3.new(146, 2, 296) },
		{ Pos = Vector3.new(236, 2, 294), LookAt = Vector3.new(200, 2, 294) },
		{ Pos = Vector3.new(304, 2, 268), LookAt = Vector3.new(260, 2, 268) },
	},
	Harbor = {
		{Pos=Vector3.new(-72,4,363),LookAt=Vector3.new(-72,4,387)},
		{Pos=Vector3.new(-30,4,363),LookAt=Vector3.new(-30,4,347)},
		{Pos=Vector3.new(17,4,363),LookAt=Vector3.new(17,4,385)},
		{Pos=Vector3.new(62,4,363),LookAt=Vector3.new(62,4,387)},
	},
	EastDocks = {
		{ Pos = Vector3.new(334, 2, -96), LookAt = Vector3.new(380, 2, -96) },
		{ Pos = Vector3.new(364, 2, -22), LookAt = Vector3.new(410, 2, -22) },
		{ Pos = Vector3.new(374, 2, 36), LookAt = Vector3.new(415, 2, 52) },
		{ Pos = Vector3.new(412, 2, 68), LookAt = Vector3.new(395, 2, 72) },
		{ Pos = Vector3.new(436, 2, 48), LookAt = Vector3.new(446, 2, 62) },
		{ Pos = Vector3.new(432, 2, 114), LookAt = Vector3.new(395, 2, 114) },
		{ Pos = Vector3.new(358, 2, 148), LookAt = Vector3.new(395, 2, 148) },
		{ Pos = Vector3.new(414, 2, -62), LookAt = Vector3.new(440, 2, -62) },
	},
	WestPrecinct = {
		{ Pos = Vector3.new(-336, 2, -96), LookAt = Vector3.new(-380, 2, -96) },
		{ Pos = Vector3.new(-428, 2, -74), LookAt = Vector3.new(-446, 2, -70) },
		{ Pos = Vector3.new(-386, 2, -22), LookAt = Vector3.new(-420, 2, -22) },
		{ Pos = Vector3.new(-356, 2, 42), LookAt = Vector3.new(-400, 2, 42) },
		{ Pos = Vector3.new(-412, 2, 118), LookAt = Vector3.new(-395, 2, 120) },
		{ Pos = Vector3.new(-434, 2, 152), LookAt = Vector3.new(-395, 2, 142) },
		{ Pos = Vector3.new(-352, 2, 142), LookAt = Vector3.new(-395, 2, 120) },
		{ Pos = Vector3.new(-416, 2, -124), LookAt = Vector3.new(-440, 2, -90) },
	},
}

local DISTRICT_CENTERS: { { Name: string, Center: Vector3 } } = {
	{ Name = "MainStreet", Center = Vector3.new(0, 2, 0) },
	{ Name = "Suburban", Center = Vector3.new(0, 2, 156) },
	{ Name = "Construction", Center = Vector3.new(-208, 2, 0) },
	{ Name = "Overpass", Center = Vector3.new(208, 2, 0) },
	{ Name = "NorthBlvd", Center = Vector3.new(0, 2, -212) },
	{ Name = "SouthBlvd", Center = Vector3.new(0, 2, 286) },
	{ Name = "Harbor", Center = Vector3.new(0, 4, 363) },
	{ Name = "EastDocks", Center = Vector3.new(396, 2, 46) },
	{ Name = "WestPrecinct", Center = Vector3.new(-396, 2, 24) },
}

local SPREAD_DISTRICTS: { string } = {
	"NorthBlvd", "SouthBlvd", "EastDocks", "WestPrecinct", "Suburban", "Construction", "Overpass",
}

local NpcBrain, depsRef: NpcBrainDeps, brains: { [Model]: BrainRecord } = {}, {}, {}
local bayDoorOpen, accumulator, heartbeatConn: RBXScriptConnection? = false, 0, nil

local function getRoot(inst: Instance?): BasePart?
	if not inst or not inst.Parent then return nil end
	if inst:IsA("Player") then
		inst = inst.Character
		if not inst or not inst.Parent then return nil end
	end
	if inst:IsA("BasePart") then return inst end
	if not inst:IsA("Model") then return nil end
	local p = inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChild("UpperTorso") or inst:FindFirstChild("Torso")
	return if p and p:IsA("BasePart") then p else nil
end

local function isRagdolled(model: Model): boolean
	return model:GetAttribute("IsRagdolled") == true
		or (depsRef.RagdollRig ~= nil and type(depsRef.RagdollRig.IsRagdolled) == "function" and depsRef.RagdollRig.IsRagdolled(model) == true)
end

local function isBurning(model: Model): boolean
	if model:GetAttribute("OnFire") == true or model:GetAttribute("IsBurning") == true then return true end
	for _, d in model:GetDescendants() do
		if d:IsA("Fire") and d.Enabled then return true end
	end
	return false
end

local function isPolice(rec: BrainRecord): boolean
	return rec.Archetype == "Cop"
		or rec.Model:GetAttribute("IsSwat") == true
		or rec.Model:GetAttribute("IsJuggernaut") == true
end

local function isGang(model: Model): boolean
	return model:GetAttribute("IsGangMember") == true
end

local function setState(rec: BrainRecord, state: Types.NpcMood, duration: number?)
	if rec.State ~= state then
		Navigation.Cancel(rec.Model)
		if state ~= "Chasing" and state ~= "Fighting" then Pursuit.Cancel(rec.Model) end
		if state ~= "Reviving" then MedicRescue.Cancel(rec.Model) end
	end
	rec.State, rec.StateUntil = state, if duration then os.clock() + duration else 0
	rec.Model:SetAttribute("Mood", state)
	NpcAppearanceBuilder.SetFaceMood(rec.Model, state)
	local hum = rec.Model:FindFirstChildOfClass("Humanoid")
	if hum then
		local speed = if state == "Panicking" then rec.PanicSpeed
			elseif state == "Chasing" or state == "Fighting" or state == "Reviving" then rec.JogSpeed
			else rec.StrollSpeed
		local damage = depsRef.LimbDamage
		if not damage or not damage.SetMovementSpeed or not damage.SetMovementSpeed(rec.Model, speed) then hum.WalkSpeed = speed end
	end
end

local function nearestDistrictForPos(p: Vector3): string
	local bestName = "MainStreet"
	local bestDist = math.huge
	for _, entry in DISTRICT_CENTERS do
		local dx = p.X - entry.Center.X
		local dz = p.Z - entry.Center.Z
		local d = dx * dx + dz * dz
		if d < bestDist then
			bestDist = d
			bestName = entry.Name
		end
	end
	return bestName
end

local function classifyDistrict(model: Model): string
	if model:GetAttribute("Zone") == "Lab" then return "Lab" end
	local r = getRoot(model)
	if not r then return "MainStreet" end
	local p = r.Position
	if p.X >= 300 then return "EastDocks" end
	if p.X <= -300 then return "WestPrecinct" end
	if p.Z>=330 then return "Harbor" end
	if p.Z <= -130 then return "NorthBlvd" end
	if p.Z >= 230 then return "SouthBlvd" end
	if p.X >= 140 then return if p.Y >= 10 then "OverpassDeck" else "Overpass" end
	if p.X <= -140 then return "Construction" end
	if p.Z >= 48 then return "Suburban" end
	if math.abs(p.X) <= 140 and p.Z >= -44 and p.Z < 48 then return "MainStreet" end
	return nearestDistrictForPos(p)
end

local function pickHomeDistrict(model: Model): string
	local base = classifyDistrict(model)
	if base ~= "MainStreet" or model:GetAttribute("IsGangMember") == true then
		return base
	end
	local counts: { [string]: number } = { MainStreet = 0 }
	for _, dName in SPREAD_DISTRICTS do
		counts[dName] = 0
	end
	for other, oRec in brains do
		if other.Parent and counts[oRec.HomeDistrict] ~= nil then
			counts[oRec.HomeDistrict] += 1
		end
	end
	-- Keep Main Street lively without crowding player spawn; spread overflow street NPCs across the 3x city
	if counts.MainStreet < 4 then
		return "MainStreet"
	end
	local bestDistrict = SPREAD_DISTRICTS[1]
	local bestCount = math.huge
	for _, dName in SPREAD_DISTRICTS do
		local c = counts[dName] or 0
		if c < bestCount then
			bestCount = c
			bestDistrict = dName
		end
	end
	return bestDistrict
end

local function pickStreetGoal(rec: BrainRecord, root: BasePart, now: number)
	-- Keep elevated overpass deck NPCs safely on the deck unless they drop down to street level
	if rec.HomeDistrict == "OverpassDeck" and root.Position.Y < 9 then
		rec.HomeDistrict = "Overpass"
		rec.Model:SetAttribute("HomeDistrict", "Overpass")
	end

	-- 22% chance to walk up near another standing/strolling NPC in the same district and face them
	if rec.HomeDistrict ~= "OverpassDeck" and math.random() < 0.22 then
		local peers: { BasePart } = {}
		for other, oRec in brains do
			if other ~= rec.Model and other.Parent and oRec.HomeDistrict == rec.HomeDistrict
				and (oRec.State == "Idle" or oRec.State == "Stroll") and not isRagdolled(other)
			then
				local oRoot = getRoot(other)
				if oRoot and (oRoot.Position - root.Position).Magnitude <= 55 and (oRoot.Position - root.Position).Magnitude >= 8 then
					table.insert(peers, oRoot)
				end
			end
		end
		if #peers > 0 then
			local peerRoot = peers[math.random(1, #peers)]
			local angle = math.random() * math.pi * 2
			local standPos = peerRoot.Position + Vector3.new(math.cos(angle) * 4.8, 0, math.sin(angle) * 4.8)
			rec.GoalPos, rec.GoalLookAt, rec.GoalDeadline = standPos, peerRoot.Position, now + 20
			return
		end
	end

	local pool = DISTRICT_GOALS[rec.HomeDistrict] or DISTRICT_GOALS.MainStreet
	local nearby: {number} = {}
	local chosenIdx, nearest = 1, math.huge
	for idx, point in pool do
		local distance=(point.Pos-root.Position).Magnitude
		if distance<nearest then chosenIdx,nearest=idx,distance end
		if idx~=rec.GoalIndex and distance>=10 and distance<=75 then table.insert(nearby,idx) end
	end
	if #nearby>0 then chosenIdx=nearby[math.random(#nearby)] end
	rec.GoalIndex = chosenIdx
	local g = pool[chosenIdx]
	local jitter = Vector3.new((math.random() - 0.5) * 3.0, 0, (math.random() - 0.5) * 2.0)
	rec.GoalPos, rec.GoalLookAt, rec.GoalDeadline = g.Pos + jitter, g.LookAt, now + 22
end

local function faceLookAt(root: BasePart, lookAt: Vector3?)
	if not lookAt then return end
	local flat = Vector3.new(lookAt.X - root.Position.X, 0, lookAt.Z - root.Position.Z)
	if flat.Magnitude < 0.2 then return end
	local targetCf = CFrame.lookAt(root.Position, root.Position + flat.Unit)
	root.CFrame = root.CFrame:Lerp(targetCf, 0.35)
end

local function stepStroll(rec: BrainRecord, root: BasePart, hum: Humanoid, now: number)
	local inLab = rec.Model:GetAttribute("Zone") == "Lab"
	if inLab and (bayDoorOpen or workspace:GetAttribute("BayDoorOpen") == true) then
		local exitPos = WorldAnchors.Lab.ReleaseExitTarget
		if (root.Position - exitPos).Magnitude < 6 then
			rec.Model:SetAttribute("Zone", "Street")
			rec.HomeDistrict = "MainStreet"
			rec.Model:SetAttribute("HomeDistrict", "MainStreet")
			rec.GoalPos = nil
		else
			Navigation.MoveTo(rec.Model, hum, exitPos, now)
		end
		return
	end

	if rec.State == "Idle" then
		if now < rec.IdleUntil then
			hum:MoveTo(root.Position)
			if root.AssemblyLinearVelocity.Magnitude < 1.2 then
				faceLookAt(root, rec.GoalLookAt)
			end
			return
		end
		rec.GoalPos = nil
		setState(rec, "Stroll")
	end

	if not rec.GoalPos or now > rec.GoalDeadline then
		if inLab then
			local pts = WorldAnchors.DummySpawns.Lab
			rec.GoalIndex = math.random(1, #pts)
			rec.GoalPos = pts[rec.GoalIndex] + Vector3.new((math.random() - 0.5) * 3, 0, (math.random() - 0.5) * 3)
			rec.GoalLookAt = WorldAnchors.Lab.TestChamberCenter
			rec.GoalDeadline = now + 14
		else
			pickStreetGoal(rec, root, now)
		end
	end

	local goal = rec.GoalPos :: Vector3
	local flatDist = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Magnitude
	if flatDist < 3.8 then
		hum:MoveTo(root.Position)
		rec.IdleUntil = now + (2.5 + math.random() * 4.0)
		setState(rec, "Idle")
		return
	end
	if not Navigation.MoveTo(rec.Model, hum, goal, now) then
		rec.GoalPos=nil; rec.IdleUntil=now+1+math.random()*2; setState(rec,"Idle")
	end
end

local function stepCombat(rec: BrainRecord, root: BasePart, hum: Humanoid, now: number)
	local target, tRoot = rec.Target, getRoot(rec.Target)
	if not target or not tRoot or not target.Parent or (rec.StateUntil > 0 and now > rec.StateUntil) then
		rec.Target = nil; setState(rec, "Stroll"); return
	end
	local tHum = target:FindFirstChildOfClass("Humanoid")
	if tHum and tHum.Health <= 0 then
		rec.Target = nil; setState(rec, "Stroll"); return
	end
	if target:GetAttribute("IsKnockedOut") == true then
		rec.Target = nil; setState(rec, "Stroll"); return
	end

	local offset = tRoot.Position - root.Position
	if not target:IsA("Model") then rec.Target=nil; setState(rec,"Stroll"); return end
	local pursuitGoal, visible = Pursuit.Observe(rec.Model, target, root, tRoot, now)
	if not pursuitGoal then rec.Target=nil; setState(rec,"Stroll"); return end
	if not visible then Navigation.MoveTo(rec.Model,hum,pursuitGoal,now); return end
	local dist = offset.Magnitude
	local range = if rec.Archetype == "Cop" then COP_RANGE else GameConfig.Melee.PunchRangeStuds

	-- Armed NPCs (Cops, SWAT, Juggernauts, Gang members) open fire at medium/long range with cover-respecting raycasts.
	local gunProf = if Pursuit.CanFire(rec.Model,target,now) then NpcGunfire.GetProfile(rec.Model) else nil
	if gunProf and dist > range + 2 and dist <= gunProf.Range and target:IsA("Model") then
		local muzzleOrigin = root.Position + Vector3.new(0, 1.1, 0)
		local hasLos = NpcGunfire.HasLineOfSight(muzzleOrigin, target, tRoot, { rec.Model })
		if hasLos then
			local holdRange = math.min(gunProf.Range * 0.72, 46)
			if dist <= holdRange then
				Navigation.Cancel(rec.Model)
				hum:MoveTo(root.Position)
				local flatLook = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
				if (flatLook - root.Position).Magnitude > 0.2 then
					root.CFrame = CFrame.lookAt(root.Position, flatLook)
				end
			else
				Navigation.MoveTo(rec.Model, hum, tRoot.Position, now)
			end
			if now >= rec.NextActionTime then
				local onDummyHit = function(hitDummy: Model, _hitPart: BasePart, dmg: number, impulse: Vector3)
					if depsRef.LimbDamage and type(depsRef.LimbDamage.ApplyLimbDamage) == "function" then
						depsRef.LimbDamage.ApplyLimbDamage(hitDummy, LIMBS[math.random(1, #LIMBS)], dmg, tRoot.Position)
					end
					local hrp = hitDummy:FindFirstChild("HumanoidRootPart")
					if hrp and hrp:IsA("BasePart") then hrp:ApplyImpulse(impulse * hrp.AssemblyMass * 0.35) end
				end
				local cd = NpcGunfire.FireBurst(rec.Model, root, target, tRoot, onDummyHit)
				rec.NextActionTime = now + cd
				if depsRef.OnBark and math.random() < 0.28 then
					depsRef.OnBark(rec.Model, if rec.Archetype == "Cop" then "Cop" else "FightStart", nil)
				end
			end
			return
		end
	end

	if dist > range then Navigation.MoveTo(rec.Model, hum, tRoot.Position, now); return end
	Navigation.Cancel(rec.Model); hum:MoveTo(root.Position)
	if now < rec.NextActionTime then return end
	rec.NextActionTime = now + MELEE_CD

	local dir = if dist > 0.1 then offset.Unit else root.CFrame.LookVector
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	local baseDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else dir
	local speedVec = (baseDir + Vector3.new(0, 0.18, 0)).Unit * GameConfig.Melee.PunchImpulse
	local imp = speedVec * tRoot.AssemblyMass
	local isDummy = target:IsA("Model") and target:GetAttribute("IsDummy") == true
	if isPolice(rec) then
		if depsRef.OnBark then depsRef.OnBark(rec.Model, "Cop", nil) end
		if isDummy then
			if depsRef.RagdollRig and type(depsRef.RagdollRig.EnterRagdoll) == "function" then
				depsRef.RagdollRig.EnterRagdoll(target, 3.5, speedVec, tRoot, tRoot.Position)
			end
			local tb = brains[target :: Model]
			if tb then tb.Target = nil; setState(tb, "Ragdolled", 3.5) end
			if depsRef.OnStuntEvent then depsRef.OnStuntEvent(Players:GetPlayers()[1], "CopArrestNpc", { Cop = rec.Model, Suspect = target }) end
			rec.Target = nil; setState(rec, "Stroll"); return
		else
			local meleeDmg = if rec.Model:GetAttribute("IsJuggernaut") == true then 22
				elseif rec.Model:GetAttribute("IsSwat") == true then 18
				else 13
			if tHum and tHum.Health > 0 then
				local hitPlayer = Players:GetPlayerFromCharacter(target :: Model)
				local armor = target:GetAttribute("BodyArmor")
				if typeof(armor) == "number" and armor > 0 then
					local absorbed = math.min(armor, meleeDmg)
					target:SetAttribute("BodyArmor", math.max(0, armor - absorbed))
					meleeDmg -= absorbed
				end
				if meleeDmg > 0 then tHum:TakeDamage(meleeDmg) end
				if hitPlayer then Bounties.recordPoliceHit(hitPlayer, tHum.Health <= 0) end
			end
			tRoot:ApplyImpulse(imp * 0.45)
		end
		return
	end
	if depsRef.OnBark then depsRef.OnBark(rec.Model, "FightStart", nil) end
	if isDummy then
		if depsRef.LimbDamage and type(depsRef.LimbDamage.ApplyLimbDamage) == "function" then
			depsRef.LimbDamage.ApplyLimbDamage(target, LIMBS[math.random(1, #LIMBS)], GameConfig.Melee.PunchDamage, speedVec * 0.5)
		end
		tRoot:ApplyImpulse(imp * 0.55)
	else
		if tHum and tHum.Health > 0 then
			local dmg = 14
			local armor = target:GetAttribute("BodyArmor")
			if typeof(armor) == "number" and armor > 0 then
				local absorbed = math.min(armor, dmg)
				target:SetAttribute("BodyArmor", math.max(0, armor - absorbed))
				dmg -= absorbed
			end
			if dmg > 0 then tHum:TakeDamage(dmg) end
		end
		tRoot:ApplyImpulse(imp * 0.4)
	end
end

local function syncTransient(rec: BrainRecord, active: boolean, state: Types.NpcMood): boolean
	if active then
		if rec.State ~= state then setState(rec, state) else NpcAppearanceBuilder.SetFaceMood(rec.Model, state) end
		return true
	end
	if rec.State == state then setState(rec, "Stroll") end
	return false
end

local function getHostility(): string
	local v = workspace:GetAttribute("SandboxHostility")
	return if typeof(v) == "string" then v else "Normal"
end

local function isGangFriendlyFire(): boolean
	return workspace:GetAttribute("SandboxGangFriendlyFire") == true
end

local function tickAll(now: number)
	CityLife.update(now)
	local hostility = getHostility()
	local friendlyFire = isGangFriendlyFire()
	for model, rec in brains do
		if not model.Parent then NpcBrain.UnregisterNpc(model); continue end
		local root, hum = getRoot(model), model:FindFirstChildOfClass("Humanoid")
		if not root or not hum then continue end
		if model:GetAttribute("CityGreeter") then continue end
		local ragdolled = isRagdolled(model)
		NpcAnimator.Update(model, ragdolled)
		if syncTransient(rec, hum.Health <= 0 or model:GetAttribute("IsKnockedOut") == true, "Downed") then continue end
		if syncTransient(rec, model:GetAttribute("GrabbedByUserId") ~= nil, "Grabbed") then continue end
		if syncTransient(rec, ragdolled, "Ragdolled") then continue end
		if model:GetAttribute("IsFrozen") then Navigation.Cancel(model); MedicRescue.Cancel(model); hum:MoveTo(root.Position); continue end
		local dazedUntil = model:GetAttribute("SerumDazedUntil")
		if syncTransient(rec, typeof(dazedUntil) == "number" and dazedUntil > now, "SerumDazed") then hum:MoveTo(root.Position); continue end
		if (rec.State=="Idle" or rec.State=="Stroll") and (tonumber(model:GetAttribute("BeingStabilizedUntil")) or 0) > now then
			Navigation.Cancel(model); hum:MoveTo(root.Position); continue
		end
		if rec.Archetype=="Medic" and (rec.State=="Idle" or rec.State=="Stroll" or rec.State=="Reviving") then
			if MedicRescue.Step(model,root,hum,now,depsRef) then
				if rec.State~="Reviving" then setState(rec,"Reviving") end
				continue
			elseif rec.State=="Reviving" then setState(rec,"Stroll") end
		end
		if (rec.State=="Idle" or rec.State=="Stroll") and CityLife.step(model,root,hum,now,faceLookAt) then continue end
		if hostility == "Peaceful" and (rec.State == "Fighting" or rec.State == "Chasing") then
			rec.Target = nil; setState(rec, "Stroll")
		elseif (hostility == "Aggressive" or hostility == "Riot") and rec.State ~= "Fighting" and rec.State ~= "Chasing" and rec.State ~= "Panicking" and now >= rec.NextActionTime then
			local nearestPlr: Model? = nil
			local bestD = if hostility == "Riot" then 42 else 28
			for _, p in Players:GetPlayers() do
				local ch = p.Character
				local pr = getRoot(ch)
				if ch and pr then
					local d = (pr.Position - root.Position).Magnitude
					if d < bestD then nearestPlr, bestD = ch, d end
				end
			end
			if hostility == "Riot" then
				local rival: Model?, rivalD = nil, 24
				for other, oRec in brains do
					if other ~= model and other.Parent and not isRagdolled(other) then
						if friendlyFire or oRec.Archetype ~= rec.Archetype then
							local oRoot = getRoot(other)
							local d = if oRoot then (oRoot.Position - root.Position).Magnitude else math.huge
							if d < rivalD then rival, rivalD = other, d end
						end
					end
				end
				local chosen: Instance? = if rival and (not nearestPlr or rivalD < bestD) then rival else nearestPlr
				if chosen then rec.Target = chosen; setState(rec, "Fighting", COMBAT_SEC) end
			elseif nearestPlr and (isPolice(rec) or isGang(model) or rec.Brave) then
				rec.Target = nearestPlr; setState(rec, if isPolice(rec) then "Chasing" else "Fighting", COMBAT_SEC)
			end
		end
		if rec.State == "Panicking" then
			if now > rec.StateUntil then
				rec.ThreatOrigin = nil; setState(rec, "Stroll")
			else
				local away = root.Position - (rec.ThreatOrigin or Vector3.zero)
				local dir = if away.Magnitude > 0.5 then away.Unit else root.CFrame.LookVector
				Navigation.MoveTo(model, hum, root.Position + Vector3.new(dir.X, 0, dir.Z) * 18, now)
			end
		elseif rec.State == "Fighting" or rec.State == "Chasing" then
			stepCombat(rec, root, hum, now)
		else
			stepStroll(rec, root, hum, now)
		end
	end
end

function NpcBrain.RegisterNpc(model: Model, archetype: string)
	local strollSpeed = 4.5 + math.random() * 1.5
	local jogSpeed = 12.0 + math.random() * 2.0
	local panicSpeed = 16.0 + math.random() * 1.0
	local startIdle = math.random() < 0.45
	local homeDistrict = pickHomeDistrict(model)
	local pool = DISTRICT_GOALS[homeDistrict] or DISTRICT_GOALS.MainStreet
	local rec: BrainRecord = {
		Model = model, Archetype = archetype :: Types.NpcArchetype,
		State = if startIdle then "Idle" else "Stroll", HomeDistrict = homeDistrict,
		Brave = archetype == "Hothead",
		StrollSpeed = strollSpeed, JogSpeed = jogSpeed, PanicSpeed = panicSpeed,
		GoalPos = nil, GoalLookAt = nil, GoalIndex = math.random(1, #pool), GoalDeadline = 0,
		IdleUntil = if startIdle then os.clock() + 1.5 + math.random() * 3.0 else 0,
		Target = nil, ThreatOrigin = nil, StateUntil = 0, NextActionTime = 0,
	}
	brains[model] = rec
	model:SetAttribute("HomeDistrict", homeDistrict)
	model:SetAttribute("StrollSpeed", strollSpeed)
	model:SetAttribute("Mood", rec.State)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local damage = depsRef.LimbDamage
	if hum and (not damage or not damage.SetMovementSpeed or not damage.SetMovementSpeed(model, strollSpeed)) then
		hum.WalkSpeed = strollSpeed
	end
	NpcAnimator.Attach(model)
end

function NpcBrain.UnregisterNpc(model: Model)
	Navigation.Cancel(model); MedicRescue.Cancel(model); Pursuit.Cancel(model)
	NpcAnimator.Detach(model)
	brains[model] = nil
end

function NpcBrain.TriggerAggro(npc: Model, target: Instance)
	if getHostility() == "Peaceful" then return end
	local rec = brains[npc]
	local hum=npc:FindFirstChildOfClass("Humanoid")
	if not rec or not hum or hum.Health<=0 or isRagdolled(npc) or npc:GetAttribute("IsKnockedOut") or npc:GetAttribute("IsFrozen") then return end
	if not isGangFriendlyFire() and target:IsA("Model") and target:GetAttribute("IsDummy") == true then
		if isPolice(rec) and (target:GetAttribute("Archetype") == "Cop" or target:GetAttribute("IsSwat") == true or target:GetAttribute("IsJuggernaut") == true) then
			return
		end
		local myGang, tGang = npc:GetAttribute("GangId"), target:GetAttribute("GangId")
		if myGang ~= nil and myGang == tGang then return end
	end
	if isPolice(rec) then
		rec.Target = target
		setState(rec, "Chasing", COMBAT_SEC)
	elseif isGang(npc) or rec.Brave then
		rec.Target = target
		setState(rec, "Fighting", COMBAT_SEC)
	else
		local tRoot = getRoot(target)
		rec.Target = nil
		rec.ThreatOrigin = if tRoot then tRoot.Position else Vector3.zero
		setState(rec, "Panicking", FLEE_SEC)
	end
end

function NpcBrain.AlertNearby(origin: Vector3, radius: number, threatType: string, instigator: Instance?, victim: Model?)
	if threatType=="Fight" or threatType=="Assault" or threatType=="Brawl" then CityLife.react("Brawl",origin,nil)
	elseif threatType=="Explosion" then CityLife.react("Explosion",origin,nil) end
	local isCrime = threatType == "Fight" or threatType == "Assault" or threatType == "RagdollHit"
		or threatType == "Fire" or threatType == "Explosion" or threatType == "GunShot"
	local resolvedInstigator: Instance? = if instigator and instigator:IsA("Player") then instigator.Character else instigator
	local actor = resolvedInstigator
	local gunshot = threatType == "GunShot"
	if gunshot and actor and ShotResponse.isRepeat(actor, origin, victim) then return end
	local shooterRoot = if gunshot and actor then getRoot(actor) else nil
	local danger = if shooterRoot then shooterRoot.Position else origin
	local effectiveRadius = if threatType == "Explosion" or threatType == "GunShot" then math.min(radius, 42) else math.min(radius, 26)

	-- Count patrol cops & bystander citizen defenders already fighting this actor so crowds never dogpile the player.
	local activePatrolCops, activeDefenders = 0, 0
	if actor then
		for model, rec in brains do
			if rec.Target == actor and model.Parent and model ~= victim and not isRagdolled(model) then
				if isPolice(rec) and model:GetAttribute("IsSwat") ~= true and model:GetAttribute("IsJuggernaut") ~= true then
					activePatrolCops += 1
				elseif not isPolice(rec) and not isGang(model) and rec.State == "Fighting" then
					activeDefenders += 1
				end
			end
		end
	end

	type WitnessEntry = { Model: Model, Rec: BrainRecord, Dist: number }
	local candidates: { WitnessEntry } = {}
	for model, rec in brains do
		if model == actor or not model.Parent or model:GetAttribute("IsFrozen") or model:GetAttribute("IsKnockedOut") then continue end
		local role=model:GetAttribute("CityRole")
		if role=="Burger" or role=="Donuts" or role=="Pawn" then continue end
		local root = getRoot(model)
		if not root then continue end
		local dist = (root.Position - origin).Magnitude
		-- One capped response for witnesses near either end of a shot.
		if shooterRoot then dist = math.min(dist, (root.Position - danger).Magnitude) end
		if dist <= effectiveRadius or (victim ~= nil and model == victim) then
			if isPolice(rec) and actor and (gunshot or threatType=="Explosion") then model:SetAttribute("ArmedResponseUntil",os.clock()+COMBAT_SEC) end
			table.insert(candidates, { Model = model, Rec = rec, Dist = dist })
		end
	end
	table.sort(candidates, function(a: WitnessEntry, b: WitnessEntry): boolean return a.Dist < b.Dist end)

	local bestVictim: Model?, bestVictimD = nil, math.huge
	local bestWitness: Model?, bestWitnessD = nil, math.huge
	local bestCop: Model?, bestCopD = nil, math.huge
	local copsRecruited, defendersRecruited, bystandersFled = 0, 0, 0

	for _, entry in candidates do
		local model, rec, dist = entry.Model, entry.Rec, entry.Dist
		local ragdolled = isRagdolled(model)
		local isVictim = (victim ~= nil and model == victim)
			or (threatType == "Fire" and (isBurning(model) or dist <= 6.5))
			or ((threatType == "Explosion" or threatType == "Assault" or threatType == "RagdollHit") and dist <= 5.5)

		if isVictim then
			if not ragdolled then
				if isPolice(rec) and isCrime and actor then
					rec.Target = actor
					setState(rec, "Chasing", COMBAT_SEC)
				elseif (isGang(model) or rec.Brave) and isCrime and actor then
					rec.Target = actor
					setState(rec, "Fighting", COMBAT_SEC)
				else
					rec.Target = nil
					rec.ThreatOrigin = danger
					setState(rec, "Panicking", FLEE_SEC)
				end
			end
			if dist < bestVictimD then bestVictim, bestVictimD = model, dist end
			continue
		end
		if ragdolled then continue end

		-- Cap bystander reactions: up to 2 nearby patrol Cops (<= 38 studs on gunfire/crimes), 1 nearby citizen defender (<= 14 studs), 2 fleeing citizens (<= 18 studs).
		if isPolice(rec) and isCrime and actor then
			if rec.Target==actor then rec.StateUntil=os.clock()+COMBAT_SEC end
			local isSpecial = model:GetAttribute("IsSwat") == true or model:GetAttribute("IsJuggernaut") == true
			local copDistLimit = if threatType == "GunShot" or threatType == "Explosion" then 40 else 28
			if isSpecial or (activePatrolCops + copsRecruited < 2 and dist <= copDistLimit) then
				if rec.State ~= "Chasing" or rec.Target ~= actor then
					rec.Target = actor
					setState(rec, "Chasing", COMBAT_SEC)
					if not isSpecial then copsRecruited += 1 end
					if actor:IsA("Model") and actor:GetAttribute("IsDummy") == true and depsRef.OnStuntEvent then
						depsRef.OnStuntEvent(Players:GetPlayers()[1], "CopVsNpc", { Cop = model, Target = actor })
					end
				end
				if dist < bestCopD then bestCop, bestCopD = model, dist end
			end
		elseif not gunshot and not isPolice(rec) and not isGang(model) and rec.Brave and isCrime and actor and activeDefenders + defendersRecruited < 1 and dist <= 14 then
			if rec.State ~= "Fighting" or rec.Target ~= actor then
				rec.Target = actor
				setState(rec, "Fighting", COMBAT_SEC)
				defendersRecruited += 1
			end
			if dist < bestWitnessD then bestWitness, bestWitnessD = model, dist end
		elseif ((not isPolice(rec) and not isGang(model)) or threatType == "Explosion" or threatType == "Fire") and dist <= 18 and bystandersFled < 2 then
			rec.ThreatOrigin = danger
			rec.StateUntil=os.clock()+FLEE_SEC
			if rec.State ~= "Panicking" then
				setState(rec, "Panicking", FLEE_SEC)
				bystandersFled += 1
			end
			if dist < bestWitnessD then bestWitness, bestWitnessD = model, dist end
		end
	end

	-- Staggered crowd barks (max 3 speakers per chaos event: Victim 0.0s, Witness +0.6s, Cop +1.2s)
	local onBark = depsRef.OnBark
	if not onBark then return end
	if bestVictim then
		onBark(bestVictim, if threatType == "Fire" then "Fire" else "Pain", nil)
	end
	if bestWitness then
		local witnessModel = bestWitness
		task.delay(0.6, function()
			if witnessModel.Parent and brains[witnessModel] and not isRagdolled(witnessModel)
				and not witnessModel:GetAttribute("IsFrozen") and not witnessModel:GetAttribute("IsKnockedOut") then
				onBark(witnessModel, "Witness", if gunshot then ShotResponse.warning(actor, victim) else nil)
			end
		end)
	end
	if bestCop then
		local copModel = bestCop
		task.delay(1.2, function()
			if copModel.Parent and brains[copModel] and not isRagdolled(copModel)
				and not copModel:GetAttribute("IsFrozen") and not copModel:GetAttribute("IsKnockedOut") then
				onBark(copModel, "Cop", nil)
			end
		end)
	end
end

function NpcBrain.GetNpcState(model: Model): string return if brains[model] then brains[model].State else "Idle" end
function NpcBrain.SetBayDoorOpen(isOpen: boolean) bayDoorOpen = isOpen end
function NpcBrain.Init(deps: NpcBrainDeps?)
	depsRef = deps or {}
	CityLife.init(depsRef,NpcBrain.TriggerAggro)
	if heartbeatConn then return end
	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < AI_TICK_SEC then return end
		accumulator = 0; tickAll(os.clock())
	end)
end

return NpcBrain
