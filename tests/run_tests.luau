--!strict
-- Standalone Lune Unit Test Suite for Ragdoll Project (Slices 1–4).
-- Run with: lune run tests/run_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local passed = 0
local failed = 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("[PASS] " .. name)
	else
		failed += 1
		print("[FAIL] " .. name .. " -> " .. tostring(err))
	end
end

local function assertEq(actual: any, expected: any, msg: string?)
	if actual ~= expected then
		error(string.format("%s (expected %s, got %s)", msg or "Assertion failed", tostring(expected), tostring(actual)), 2)
	end
end

-- Build a lightweight Roblox-compatible environment for requiring pure src/shared & server logic modules
local sharedFolder = roblox.Instance.new("Folder")
sharedFolder.Name = "Shared"

local function loadModuleFromPath(filePath: string, customEnv: { [string]: any }?): any
	local src = fs.readFile(filePath)
	local env: { [string]: any } = {
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Vector2 = roblox.Vector2,
		Enum = roblox.Enum,
		Instance = roblox.Instance,
		math = math,
		table = table,
		string = string,
		utf8 = utf8,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		typeof = typeof,
		type = type,
		tostring = tostring,
		tonumber = tonumber,
		select = select,
		pcall = pcall,
		xpcall = xpcall,
		error = error,
		assert = assert,
		print = print,
		warn = warn,
		os = os,
	}
	if customEnv then
		for k, v in customEnv do
			env[k] = v
		end
	end
	local fn, compileErr = loadstring(src, "@" .. filePath)
	if not fn then
		error("Compile error in " .. filePath .. ": " .. tostring(compileErr))
	end
	setfenv(fn, env)
	return fn()
end

-- Shim require() + script.Parent + ReplicatedStorage.Shared for pure-logic modules
local moduleCache: { [string]: any } = {}
local function makeEnv(selfName: string): { [string]: any }
	local fakeServices: { [string]: any } = {}
	local fakeShared = {}
	function fakeShared:WaitForChild(name: string)
		return name
	end
	fakeServices.ReplicatedStorage = {
		WaitForChild = function(_self: any, name: string)
			if name == "Shared" then return fakeShared end
			return name
		end,
	}
	local fakeGame = {
		GetService = function(_self: any, svc: string)
			return fakeServices[svc] or {}
		end,
	}
	local fakeScript = {
		Name = selfName,
		Parent = fakeShared,
	}
	local function fakeRequire(target: any): any
		if type(target) == "string" and moduleCache[target] ~= nil then
			return moduleCache[target]
		end
		error("Unexpected require target in unit test: " .. tostring(target))
	end
	return {
		game = fakeGame,
		script = fakeScript,
		require = fakeRequire,
	}
end

moduleCache.Types = loadModuleFromPath("src/shared/Types.luau", makeEnv("Types"))
moduleCache.CustomAssetIds = loadModuleFromPath("src/shared/CustomAssetIds.luau", makeEnv("CustomAssetIds"))
moduleCache.GameConfig = loadModuleFromPath("src/shared/GameConfig.luau", makeEnv("GameConfig"))
moduleCache.WorldAnchors = loadModuleFromPath("src/shared/WorldAnchors.luau", makeEnv("WorldAnchors"))
moduleCache.AlchemyCatalog = loadModuleFromPath("src/shared/AlchemyCatalog.luau", makeEnv("AlchemyCatalog"))
moduleCache.ProfileSchema = loadModuleFromPath("src/server/Data/ProfileSchema.luau", makeEnv("ProfileSchema"))
moduleCache.PresetValidator = loadModuleFromPath("src/server/Presets/PresetValidator.luau", makeEnv("PresetValidator"))
moduleCache.StarterBlueprints = loadModuleFromPath("src/server/Presets/StarterBlueprints.luau", makeEnv("StarterBlueprints"))

local CustomAssetIds = moduleCache.CustomAssetIds
local GameConfig = moduleCache.GameConfig
local WorldAnchors = moduleCache.WorldAnchors
local AlchemyCatalog = moduleCache.AlchemyCatalog
local ProfileSchema = moduleCache.ProfileSchema
local PresetValidator = moduleCache.PresetValidator
local StarterBlueprints = moduleCache.StarterBlueprints

-- 1. Slice 1 WorldAnchors & Z-fighting elevation invariants
test("WorldAnchors elevation layers maintain >= 0.2 stud separation", function()
	local Y = WorldAnchors.Y
	assert(Y.RoadTop - Y.BaseplateTop >= 0.2, "RoadTop too close to BaseplateTop")
	assert(Y.SidewalkTop - Y.RoadTop >= 0.2, "SidewalkTop too close to RoadTop")
	assert(Y.HazardPadTop - Y.LabFloorTop >= 0.2, "HazardPadTop too close to LabFloorTop")
	assert(Y.ControlDeckTop - Y.LabFloorTop >= 5.0, "ControlDeckTop should be elevated")
end)

test("WorldAnchors.isInsideLab accurately classifies Lab vs Street", function()
	assertEq(WorldAnchors.isInsideLab(WorldAnchors.Lab.TestChamberCenter), true, "TestChamberCenter should be inside Lab")
	assertEq(WorldAnchors.isInsideLab(WorldAnchors.Alchemy.MixerStationPos), true, "MixerStationPos should be inside Lab")
	assertEq(WorldAnchors.isInsideLab(WorldAnchors.Alchemy.ProstheticsBenchPos), true, "ProstheticsBenchPos should be inside Lab")
	assertEq(WorldAnchors.isInsideLab(WorldAnchors.Street.Center), false, "Street center should be outside Lab")
	assertEq(WorldAnchors.isInsideLab(WorldAnchors.PlayerSpawn.Position), false, "PlayerSpawn should be outside Lab")
end)

-- 2. Slice 2 GameConfig Toybox & ProfileSchema v1 DataStore invariants
test("GameConfig.Toys.Order matches Catalog keys with starter free toys", function()
	assert(#GameConfig.Toys.Order == 21, "Expected 21 toys in Order")
	for _, id in GameConfig.Toys.Order do
		local entry = GameConfig.Toys.Catalog[id]
		assert(entry ~= nil, "Missing Catalog entry for " .. id)
		assert(entry.Cooldown > 0 and entry.Range > 0, "Invalid stats for " .. id)
	end
	assertEq(GameConfig.Toys.Catalog.TetherRope.Cost, 0, "TetherRope should be free starter")
	assertEq(GameConfig.Toys.Catalog.BaseballBat.Cost, 0, "BaseballBat should be free starter")
	assertEq(GameConfig.Toys.Catalog.Pistol9mm.Cost, 0, "Pistol9mm should be free starter")
	assertEq(GameConfig.Toys.Catalog.Balloon.Cost, 0, "Balloon should be free starter")
end)

test("ProfileSchema creates clean v1 defaults and sanitizes unsafe values", function()
	local def = ProfileSchema.CreateDefault()
	assertEq(def.SchemaVersion, 1)
	assertEq(def.Cash, 0)
	assertEq(def.UnlockedToys.TetherRope, true)
	assertEq(def.UnlockedToys.Balloon, true)
	assertEq(def.ActiveMissionId, "M1_GetawayWheels")
	assertEq(def.OwnedVehicles.CitySedan, true)
	assertEq(def.ArmorLevel, 0)

	local dirty = {
		Cash = 0 / 0, -- NaN
		Xp = math.huge,
		UnlockedToys = { TetherRope = true, MiniRocket = true },
		CompletedMissions = { M1_GetawayWheels = true, FakeMission = true },
		OwnedVehicles = { SuperCar = true, FakeCar = true },
		ArmorLevel = 99,
		MissionProgress = -5,
		BadFn = function() end,
	}
	local clean = ProfileSchema.Reconcile(dirty)
	assertEq(clean.SchemaVersion, 1)
	assert(clean.Cash == clean.Cash and clean.Cash >= 0, "NaN Cash must sanitize to valid number")
	assertEq(clean.UnlockedToys.MiniRocket, true)
	assertEq(clean.UnlockedToys.Balloon, true, "Starter toy must always be preserved")
	assertEq(clean.CompletedMissions.M1_GetawayWheels, true)
	assertEq(clean.CompletedMissions.FakeMission, nil, "Unknown mission must be rejected")
	assertEq(clean.ActiveMissionId, "M2_CornerStickup", "ActiveMissionId should advance past completed M1")
	assertEq(clean.OwnedVehicles.CitySedan, true, "Starter vehicle must always be preserved")
	assertEq(clean.OwnedVehicles.SuperCar, true)
	assertEq(clean.OwnedVehicles.FakeCar, nil, "Unknown vehicle must be rejected")
	assertEq(clean.ArmorLevel, 2, "ArmorLevel must clamp to max 2")
	assertEq(clean.MissionProgress, 0, "Negative progress must sanitize to 0")
end)

test("GameConfig.Missions and GarageVehicles are valid and complete", function()
	assertEq(#GameConfig.Missions.Order, 6, "Expected 6 GTA missions")
	for _, mid in GameConfig.Missions.Order do
		local m = GameConfig.Missions.Catalog[mid]
		assert(m ~= nil, "Missing mission catalog entry: " .. mid)
		assert(m.Goal >= 1 and m.RewardCash > 0, "Invalid mission goal/reward: " .. mid)
		for _, vid in m.UnlockVehicles do
			assert(GameConfig.GarageVehicles.Catalog[vid] ~= nil, "Unknown unlock vehicle: " .. vid)
		end
	end
end)

-- 3. Slice 3 PresetValidator & StarterBlueprints invariants
test("StarterBlueprints produce valid, catalog-backed Lab & Street presets", function()
	local defaults = StarterBlueprints.GetDefaults()
	assertEq(#defaults, 2, "Expected 2 starter blueprints")
	assertEq(defaults[1].Zone, "Lab")
	assertEq(defaults[2].Zone, "Street")
	for _, preset in defaults do
		local sanitized = PresetValidator.SanitizePreset(preset, preset.Slot)
		assert(sanitized ~= nil, "Starter blueprint failed sanitization: " .. preset.Name)
		assertEq(#sanitized.Parts, #preset.Parts, "All starter blueprint parts must survive validation")
		for _, p in sanitized.Parts do
			assert(GameConfig.Contraptions.Catalog[p.PartId] ~= nil, "Unknown trap part: " .. p.PartId)
		end
	end
end)

test("PresetValidator rejects invalid slots, NaN offsets, and control chars", function()
	assertEq(PresetValidator.IsValidSlot(1), true)
	assertEq(PresetValidator.IsValidSlot(5), true)
	assertEq(PresetValidator.IsValidSlot(0), false)
	assertEq(PresetValidator.IsValidSlot(6), false)
	assertEq(PresetValidator.IsValidSlot(2.5), false)
	assertEq(PresetValidator.SanitizePlacement({ PartId = "SpringLauncher", OffsetX = 0 / 0, OffsetY = 0, OffsetZ = 0, YawDeg = 0 }), nil)
	assertEq(PresetValidator.SanitizePlacement({ PartId = "NotATrap", OffsetX = 0, OffsetY = 0, OffsetZ = 0, YawDeg = 0 }), nil)
	local name = PresetValidator.SanitizeName("  My\nTrap\tName  ", 3)
	assert(not string.find(name, "\n"), "Control chars must be stripped")
end)

-- 4. Slice 4 AlchemyCatalog (8 Serums, 22 Recipes, 5 Prosthetics) invariants
test("AlchemyCatalog has 8 serums, 22 unique recipes, and order-independent resolution", function()
	assertEq(#AlchemyCatalog.SerumOrder, 8, "Expected 8 base serums")
	assertEq(#AlchemyCatalog.Recipes, 22, "Expected 22 compound mutations")
	assertEq(#AlchemyCatalog.ProstheticOrder, 5, "Expected 5 cybernetic prosthetics")

	local seenIds: { [string]: boolean } = {}
	for _, r in AlchemyCatalog.Recipes do
		assert(not seenIds[r.Id], "Duplicate recipe Id: " .. r.Id)
		seenIds[r.Id] = true
		-- Verify reverse ingredient order resolves to exact same recipe
		local rev = {}
		for i = #r.Ingredients, 1, -1 do table.insert(rev, r.Ingredients[i]) end
		local resolved = AlchemyCatalog.ResolveRecipe(rev)
		assert(resolved ~= nil and resolved.Id == r.Id, "Failed reverse resolve for " .. r.Id)
	end

	-- Verify Squeaky Kaiju pitch shift & Apex Kaiju 3-serum blend
	local kaiju = AlchemyCatalog.ResolveRecipe({ "Helium", "Giant" })
	assert(kaiju ~= nil and kaiju.Id == "SqueakyKaiju" and kaiju.VoicePitch > 1.5, "SqueakyKaiju pitch check failed")
	local apex = AlchemyCatalog.ResolveRecipe({ "Fire", "Aggressive", "Giant" })
	assert(apex ~= nil and apex.Id == "ApexKaiju" and apex.Scale >= 2.0, "ApexKaiju 3-serum check failed")
end)

-- 5. CustomAssetIds icon registry & fallback invariants
test("CustomAssetIds covers all weapons, vehicles, and HUD icons with clean fallback normalization", function()
	for _, toyId in GameConfig.Toys.Order do
		local raw = CustomAssetIds.Weapons[toyId]
		assert(raw ~= nil, "Missing CustomAssetIds.Weapons slot for " .. toyId)
		local resolved = CustomAssetIds.GetIcon("Weapons", toyId)
		if raw == "" then
			assertEq(resolved, nil, "Empty slot must return nil fallback: " .. toyId)
		else
			assert(resolved ~= nil and string.sub(resolved, 1, 13) == "rbxassetid://", "Populated slot must resolve to rbxassetid://: " .. toyId)
		end
	end
	for _, vid in GameConfig.GarageVehicles.Order do
		assert(CustomAssetIds.Vehicles[vid] ~= nil, "Missing CustomAssetIds.Vehicles slot for " .. vid)
	end
	for _, extraVeh in { "PoliceCruiser", "SwatVan" } do
		assert(CustomAssetIds.Vehicles[extraVeh] ~= nil, "Missing police vehicle slot: " .. extraVeh)
	end
	for _, hudKey in {
		"Cash", "WantedStar", "Armor", "GarageKey", "Safehouse", "BurnerPhone",
		"Mission", "PoliceBadge", "SpawnRagdoll", "SlowMoClock", "ArsenalBag", "DoctorMedkit",
		"LabFlask", "CitySkyline", "SandboxSliders", "BuildWrench", "ShopCart", "DailyGift", "Multiplayer",
	} do
		assert(CustomAssetIds.HudIcons[hudKey] ~= nil, "Missing CustomAssetIds.HudIcons slot: " .. hudKey)
	end

	-- Verify numeric auto-prefix, whitespace trim, rbxassetid pass-through, and Safehouse/Apartment alias
	local origRope = CustomAssetIds.Weapons.TetherRope
	CustomAssetIds.Weapons.TetherRope = " 123456789 "
	assertEq(CustomAssetIds.GetIcon("Weapons", "TetherRope"), "rbxassetid://123456789")
	CustomAssetIds.Weapons.TetherRope = "rbxassetid://987654321"
	assertEq(CustomAssetIds.GetIcon("Weapons", "TetherRope"), "rbxassetid://987654321")
	CustomAssetIds.Weapons.TetherRope = "   "
	assertEq(CustomAssetIds.GetIcon("Weapons", "TetherRope"), nil)
	CustomAssetIds.Weapons.TetherRope = origRope

	local origSafe = CustomAssetIds.HudIcons.Safehouse
	local origApt = CustomAssetIds.HudIcons.Apartment
	CustomAssetIds.HudIcons.Safehouse = ""
	CustomAssetIds.HudIcons.Apartment = "555666"
	assertEq(CustomAssetIds.GetIcon("HudIcons", "Safehouse"), "rbxassetid://555666", "Safehouse should alias Apartment")
	CustomAssetIds.HudIcons.Apartment = ""
	assertEq(CustomAssetIds.GetIcon("HudIcons", "Safehouse"), nil)
	CustomAssetIds.HudIcons.Safehouse = origSafe
	CustomAssetIds.HudIcons.Apartment = origApt
end)

test("City onboarding deduplicates out-of-order events and cancels stale session timers", function()
	local funnel, events, timers = {}, {}, {}
	local player = { Parent = true }
	local services = {
		RunService = { IsStudio = function() return false end },
		AnalyticsService = {
			LogCustomEvent = function(_, _, name, value)
				table.insert(events, {name, value})
			end,
			LogOnboardingFunnelStepEvent = function(_, _, step, name)
				table.insert(funnel, {step, name})
			end,
		},
	}
	local tracker = loadModuleFromPath("src/server/Analytics/AnalyticsTracker.luau", {
		game = { GetService = function(_, name) return services[name] end },
		task = {
			delay = function(seconds, callback)
				timers[seconds] = callback
				return callback
			end,
			cancel = function() end,
		},
	})
	tracker.OnPlayerAdded(player)
	tracker.OnPlayerAdded(player)
	local steps = {"Joined", "FirstNpcInteraction", "FirstCashEarned", "FirstRegisterRobbed",
		"ArsenalOpened", "FirstWeaponUnlocked", "FirstVehicleDriven", "FirstStuntOrRamp", "EnteredBioLab", "FirstSerumMixed"}
	for i = 10, 3, -1 do
		tracker.LogOnboardingStep(player, i, steps[i])
		tracker.LogOnboardingStep(player, i, steps[i])
	end
	tracker.LogOnboardingStep(player, 2, "Wrong")
	assertEq(#funnel, 1)
	assertEq(#events, 9)
	tracker.LogOnboardingStep(player, 2, steps[2])
	assertEq(#funnel, 10)
	for i, step in steps do
		assertEq(funnel[i][1], i)
		assertEq(funnel[i][2], step)
	end
	for _, seconds in {30, 90, 180, 300, 600, 1800} do
		timers[seconds]()
		timers[seconds]()
		assertEq(events[#events][2], seconds)
	end
	assertEq(#events, 16)
	assertEq(events[15][1], "Onboarding_10min")
	assertEq(events[16][1], "Onboarding_30min")
	tracker.OnPlayerRemoving(player)
	tracker.OnPlayerAdded(player)
	local stale = timers[600]
	tracker.OnPlayerRemoving(player)
	local n = #events
	stale()
	assertEq(#events, n)
	assertEq(#funnel, 11)
end)

test("Session routing, reserved arrivals and five-second mutual duel lock", function()
	local now = 100
	local gameMock = { PrivateServerId = "", PrivateServerOwnerId = 0, PlaceId = 42 }
	local player = { UserId = 7 }
	function player:GetAttribute(k) return self[k] end
	function player:SetAttribute(k,v) self[k] = v end
	function player:GetAttributeChangedSignal()
		return { Once = function(_,fn) self.route = fn end }
	end
	function player:GetJoinData() return {SourcePlaceId=42,TeleportData={SoloUser=7}} end
	function gameMock:GetService() return self end
	function gameMock:IsStudio() return true end
	function gameMock:GetPlayers() return {player} end
	local session = loadModuleFromPath("src/server/Data/SessionChoice.luau", {
		game=gameMock, workspace={GetServerTimeNow=function() return now end},
	})
	local state = {PvPEnabled=false,SafeShieldUntil=280}
	local function noop() end
	local function switch(action) return session.handle(player,action,state,noop,noop) end
	session.arrive(player)
	player.CityNewVisitor=true
	player.route()
	assertEq(player.CityMode,"Passive")
	assertEq(state.SafeShieldUntil,280)
	switch("PlayPvP")
	assertEq(state.PvPEnabled,true)
	player.DuelUntil=105
	now=104.99
	for _,action in {"PlaySolo","PlayPassive","TogglePvP","CreatePrivateLobby"} do
		assertEq(switch(action),true)
		assertEq(player.CityMode,"PvP")
	end
	now=105
	switch("PlayPassive")
	assertEq(state.PvPEnabled,false)
	switch("PlaySolo")
	assertEq(player.CityMode,"Solo")
	switch("PlayPvP")
	assertEq(player.CityMode,"PvP")
	player.CityMode=nil
	player.CityNewVisitor=false
	session.arrive(player)
	assertEq(player.CityMode,nil)
	gameMock.PrivateServerId="reserved"
	player.CityNewVisitor=true
	session.arrive(player)
	assertEq(player.CityMode,"Solo")
end)

test("Fresh visitor route, repeat protection and returning profile", function()
	local env = makeEnv("StarterOnboardingService")
	local shared = env.script.Parent
	shared.GameConfig = "GameConfig"
	local signal = {Connect = function() end}
	local remote = {FireClient = function() end, OnServerEvent = signal}
	moduleCache.Remotes = {Names = {}, get = function() return remote end}
	local players = {PlayerAdded=signal, PlayerRemoving=signal, GetPlayers=function() return {} end}
	local svc = env.game.GetService
	env.game.GetService = function(self, key)
		if key == "Players" then return players end
		return svc(self,key)
	end
	env.task = {spawn=function() end, delay=function() end}
	local service = loadModuleFromPath("src/server/Data/StarterOnboardingService.luau",env)
	moduleCache.Remotes = nil
	local awards = 0
	service.Init({AwardCash=function(_, amount) awards += amount end})
	local function visitor(id, fresh)
		local attr = {CityNewVisitor=fresh}
		return {UserId=id,Parent=true,GetAttribute=function(_,k) return attr[k] end,
			SetAttribute=function(_,k,v) attr[k]=v end}
	end
	local new = visitor(1,true)
	local function advance(id,nextId,expected)
		assertEq(service.GetSnapshot(new).StepId,id)
		assert(service.NotifyEvent(new,id))
		service.NotifyEvent(new,id)
		assertEq(service.GetSnapshot(new).StepId,nextId)
		assertEq(awards,expected)
	end
	advance("StreetWelcome","UnlockWeapon",60)
	advance("UnlockWeapon","RobRegister",80)
	advance("RobRegister","CallCar",160)
	advance("CallCar","LaunchRamp",260)
	advance("LaunchRamp","TriggerHazard",260)
	advance("TriggerHazard","MixSyringe",385)
	advance("MixSyringe","ReleaseBayDoor",535)
	assert(service.NotifyEvent(new,"ReleaseBayDoor"))
	assert(service.GetSnapshot(new).Completed)
	assertEq(awards,785)
	local returning = visitor(2,false)
	assertEq(service.GetSnapshot(returning).StepId,"RobRegister")
	service.NotifyEvent(returning,"StreetWelcome")
	assertEq(awards,785)
end)

test("City detail requires sustained pressure and restores shadows after recovery", function()
	local step
	local layer = { Enabled = true, Cover = 0.4, Parent = true, IsA = function(_, class) return class == "Clouds" end }
	local services = {
		RunService = { RenderStepped = { Connect = function(_, callback) step = callback end } },
		Stats = { RenderGPUFrameTime = 0.040 },
		Lighting = { GlobalShadows = true },
	}
	local world = {
		Terrain = { FindFirstChild = function() return layer end },
		CurrentCamera = { CFrame = roblox.CFrame.Angles(-0.25, 0, 0) },
		FindFirstChild = function() return nil end,
	}
	local start = loadModuleFromPath("src/client/Physics/CityDetail.luau", {
		game = { GetService = function(_, name) return services[name] end },
		workspace = world,
	})
	local limited = false
	start(function(value) limited = value end)
	local function frames(count, dt)
		for _ = 1, count do step(dt) end
	end
	frames(40, 0.05)
	assertEq(limited, false)
	assertEq(layer.Cover, 0.4)
	frames(180, 0.05)
	assertEq(limited, true)
	assertEq(services.Lighting.GlobalShadows, false)
	assertEq(layer.Enabled, false)
	world.CurrentCamera.CFrame = roblox.CFrame.Angles(0.3, 0, 0)
	frames(20, 0.05)
	assertEq(layer.Enabled, true)
	assertEq(layer.Cover, 0.4)
	world.CurrentCamera.CFrame = roblox.CFrame.Angles(-0.25, 0, 0)
	frames(40, 0.05)
	assertEq(layer.Enabled, false)
	services.Stats.RenderGPUFrameTime = 0.010
	frames(1050, 1/60)
	assertEq(limited, false)
	assertEq(services.Lighting.GlobalShadows, true)
	assertEq(layer.Enabled, true)
	assertEq(layer.Cover, 0.4)
end)

test("Effect budgets release expired parts and evict the oldest live part", function()
	local scheduled = {}
	local debris = { AddItem = function(_, obj, lifetime) scheduled[obj] = lifetime end }
	local track = loadModuleFromPath("src/client/Physics/EffectBudget.luau", {
		game = { GetService = function() return debris end },
	})
	local live = {}
	local function add()
		local callback
		local part = { Parent = true, Destroying = { Once = function(_, fn) callback = fn end } }
		function part:Destroy()
			self.Parent = false
			callback()
		end
		track(live, 2, part, 1.25)
		assertEq(scheduled[part], 1.25)
		return part
	end
	local a, b = add(), add()
	b:Destroy()
	assertEq(#live, 1)
	local c = add()
	assertEq(a.Parent, true)
	local d = add()
	assertEq(a.Parent, false)
	assertEq(live[1], c)
	assertEq(live[2], d)
	c:Destroy()
	d:Destroy()
	assertEq(#live, 0)
end)

test("IdleScreenGuiCuller disables idle modal ScreenGuis and re-enables synchronously when any child becomes visible", function()
	local function makeSignal()
		local listeners = {}
		local sig = {}
		function sig:Connect(fn)
			table.insert(listeners, fn)
			return { Disconnect = function() local i = table.find(listeners, fn); if i then table.remove(listeners, i) end end }
		end
		function sig:Once(fn)
			local conn
			conn = sig:Connect(function(...) conn:Disconnect(); fn(...) end)
			return conn
		end
		function sig:Fire(...)
			for _, fn in table.clone(listeners) do fn(...) end
		end
		return sig
	end
	local function makeChild(name, visible)
		local visSig = makeSignal()
		local obj = { Name = name, Visible = visible }
		function obj:IsA(cls) return cls == "GuiObject" or cls == "Frame" end
		function obj:GetPropertyChangedSignal(prop) assertEq(prop, "Visible"); return visSig end
		function obj:SetVisible(v) self.Visible = v; visSig:Fire() end
		return obj
	end
	local function makeGui(name, children)
		local added, removed, destroying = makeSignal(), makeSignal(), makeSignal()
		local gui = { Name = name, Enabled = true, Parent = true, ChildAdded = added, ChildRemoved = removed, Destroying = destroying }
		function gui:IsA(cls) return cls == "ScreenGui" end
		function gui:GetChildren() return children end
		function gui:AddChild(ch) table.insert(children, ch); added:Fire(ch) end
		function gui:RemoveChild(ch) local i = table.find(children, ch); if i then table.remove(children, i); removed:Fire(ch) end end
		return gui
	end
	local modalChild = makeChild("ModalFrame", false)
	local modalGui = makeGui("RagdollBuildUi", { modalChild })
	local arsenalChild = makeChild("ArsenalModal", false)
	local arsenalGui = makeGui("RagdollArsenalModalGui", { arsenalChild })
	local chaosChild = makeChild("CityChaosDrawer", false)
	local chaosGui = makeGui("CityChaosDrawerGui", { chaosChild })
	local toyboxChild = makeChild("QuickSlotBar", false)
	local toyboxGui = makeGui("RagdollToyboxUi", { toyboxChild })
	local cityChild = makeChild("CityToggleAnchor", false)
	local cityGui = makeGui("CityChaosGui", { cityChild })
	local hudChild = makeChild("Status", false)
	local hudGui = makeGui("RagdollHud", { hudChild })
	local pgAdded, pgRemoved = makeSignal(), makeSignal()
	local pgChildren = { modalGui, arsenalGui, chaosGui, toyboxGui, cityGui, hudGui }
	local playerGui = {
		ChildAdded = pgAdded,
		ChildRemoved = pgRemoved,
		GetChildren = function() return pgChildren end,
	}
	local culler = loadModuleFromPath("src/client/UI/IdleScreenGuiCuller.luau", {
		game = { GetService = function() return { LocalPlayer = { WaitForChild = function() return playerGui end } } end },
	})
	local cleanup = culler.Init(playerGui)
	assertEq(modalGui.Enabled, false)
	assertEq(arsenalGui.Enabled, false)
	assertEq(chaosGui.Enabled, false)
	assertEq(toyboxGui.Enabled, true) -- persistent HUD ScreenGuis must remain untouched
	assertEq(cityGui.Enabled, true)
	assertEq(hudGui.Enabled, true) -- non-allowlisted ScreenGui must never be touched
	modalChild:SetVisible(true)
	assertEq(modalGui.Enabled, true)
	modalChild:SetVisible(false)
	assertEq(modalGui.Enabled, false)
	arsenalChild:SetVisible(true)
	assertEq(arsenalGui.Enabled, true)
	arsenalChild:SetVisible(false)
	assertEq(arsenalGui.Enabled, false)
	chaosChild:SetVisible(true)
	assertEq(chaosGui.Enabled, true)
	chaosChild:SetVisible(false)
	assertEq(chaosGui.Enabled, false)
	toyboxChild:SetVisible(true)
	toyboxChild:SetVisible(false)
	assertEq(toyboxGui.Enabled, true)
	cityChild:SetVisible(true)
	cityChild:SetVisible(false)
	assertEq(cityGui.Enabled, true)
	local lateChild = makeChild("LateFrame", false)
	local lateGui = makeGui("GunSight", { lateChild })
	table.insert(pgChildren, lateGui)
	pgAdded:Fire(lateGui)
	assertEq(lateGui.Enabled, false)
	lateChild:SetVisible(true)
	assertEq(lateGui.Enabled, true)
	cleanup()
end)

test("WorldLightAndSignCuller culls distant lights with hysteresis, preserves externally disabled lights, and caps unlimited SurfaceGui MaxDistance", function()
	local function makeSignal()
		local listeners = {}
		local sig = {}
		function sig:Connect(fn)
			table.insert(listeners, fn)
			return { Disconnect = function() local i = table.find(listeners, fn); if i then table.remove(listeners, i) end end }
		end
		function sig:Once(fn)
			local conn
			conn = sig:Connect(function(...) conn:Disconnect(); fn(...) end)
			return conn
		end
		function sig:Fire(...)
			for _, fn in table.clone(listeners) do fn(...) end
		end
		return sig
	end
	local world = {}
	local function makePart(pos)
		return { Position = pos, Parent = world, IsA = function(_, c) return c == "BasePart" end }
	end
	local function makeLight(pos, enabled, range)
		local l = { Enabled = enabled, Range = range, Parent = makePart(pos), Destroying = makeSignal() }
		function l:IsA(c) return c == "Light" or c == "PointLight" end
		return l
	end
	local function makeSign(maxDist)
		local s = { MaxDistance = maxDist, Parent = makePart(roblox.Vector3.new(0, 0, 0)) }
		function s:IsA(c) return c == "SurfaceGui" end
		return s
	end
	local nearLight = makeLight(roblox.Vector3.new(20, 0, 0), true, 20)
	local farLight = makeLight(roblox.Vector3.new(200, 0, 0), true, 20)
	local offLight = makeLight(roblox.Vector3.new(200, 0, 0), false, 20)
	local infSign = makeSign(0)
	local closeSign = makeSign(80)
	local descAdded, hb = makeSignal(), makeSignal()
	world.CurrentCamera = { CFrame = roblox.CFrame.new(0, 0, 0) }
	world.DescendantAdded = descAdded
	world.GetDescendants = function() return { nearLight, farLight, offLight, infSign, closeSign } end
	local players = { GetPlayerFromCharacter = function() return nil end }
	local runSvc = { Heartbeat = hb }
	local culler = loadModuleFromPath("src/client/Physics/WorldLightAndSignCuller.luau", {
		game = { GetService = function(_, n) if n == "Players" then return players else return runSvc end end },
		workspace = world,
	})
	local cleanup, stepAt = culler.Init({ Workspace = world, RunService = runSvc, Players = players })
	assertEq(infSign.MaxDistance, 240)
	assertEq(closeSign.MaxDistance, 80)
	stepAt(roblox.Vector3.new(0, 0, 0))
	assertEq(nearLight.Enabled, true)
	assertEq(farLight.Enabled, false)
	assertEq(offLight.Enabled, false)
	-- Move into hysteresis deadband (105 studs from 200 -> dist = 95? Check 96 studs: onDist=95, offDist=115)
	stepAt(roblox.Vector3.new(104, 0, 0))
	assertEq(farLight.Enabled, false)
	assertEq(offLight.Enabled, false)
	-- Move inside onDist (dist = 80 < 95) -> our culled light re-enables, externally off light stays off
	stepAt(roblox.Vector3.new(120, 0, 0))
	assertEq(farLight.Enabled, true)
	assertEq(offLight.Enabled, false)
	cleanup()
end)

test("WorldAnchors vehicle lanes clear Main Street ramps, HighwayApproach ramp, and South curb", function()
	local V = WorldAnchors.Vehicles
	local sedanHalfW = 3.5
	local rampInnerZ = 12.4 - 4.0 -- StuntRamp_MainEast/MainWest at ±12.4, RAMP_W = 8.0
	assert(math.abs(V.EastboundZ) + sedanHalfW < rampInnerZ, "Eastbound traffic overlaps MainWest ramp")
	assert(math.abs(V.WestboundZ) + sedanHalfW < rampInnerZ, "Westbound traffic overlaps MainEast ramp")
	assert(V.LaneMaxX <= 112, "Eastbound wrap X too close to StuntRamp_HighwayApproach at X=120")
	local spawnPos = V.PlayerVehicleSpawn.Position
	assert(spawnPos.Y <= 1.8 and spawnPos.Y >= 1.2, "PlayerVehicleSpawn Y should sit near wheel resting height")
	assert(spawnPos.Z - 3.8 > V.EastboundZ + sedanHalfW, "PlayerVehicleSpawn overlaps Eastbound traffic lane")
	assert(spawnPos.Z + 3.8 < 16.575, "PlayerVehicleSpawn clips SouthCurbLip")
end)

test("AutoAimController gates vehicle locks to explosive/gadget tools and locks without continuous pulsing", function()
	local function makeSig()
		local fns = {}
		return {
			Connect = function(_, fn)
				table.insert(fns, fn)
				return { Disconnect = function() end }
			end,
			Fire = function(_, ...)
				for _, fn in fns do fn(...) end
			end,
		}
	end
	local preRender = makeSig()
	local playerGui = roblox.Instance.new("Folder")
	playerGui.Name = "PlayerGui"
	local hrp = {
		Position = roblox.Vector3.new(0, 3, 0),
		IsA = function(_, c) return c == "BasePart" end,
	}
	local hum = { SeatPart = nil, Sit = false }
	local char = {
		FindFirstChild = function(_, n) return if n == "HumanoidRootPart" then hrp else nil end,
		FindFirstChildOfClass = function(_, c) return if c == "Humanoid" then hum else nil end,
	}
	local attrs: { [string]: any } = { AutoAimEnabled = true }
	local localPlr = {
		Character = char,
		WaitForChild = function(_, n) assertEq(n, "PlayerGui"); return playerGui end,
		GetAttribute = function(_, k) return attrs[k] end,
		SetAttribute = function(_, k, v) attrs[k] = v end,
		GetAttributeChangedSignal = function() return makeSig() end,
	}
	local function makeCar(name: string, pos: any)
		local car: any = { Name = name, Parent = true }
		local chassis: any = {
			Name = "Chassis", Position = pos, Parent = car,
			IsA = function(_, c) return c == "BasePart" end,
			IsDescendantOf = function(_, a) return a == car end,
		}
		car.PrimaryPart = chassis
		function car:IsA(c) return c == "Model" end
		function car:GetAttribute() return nil end
		function car:IsDescendantOf() return false end
		function car:FindFirstChild(n) return if n == "Chassis" then chassis else nil end
		function car:FindFirstChildWhichIsA() return chassis end
		return car
	end
	local nearCar = makeCar("NearSedan", roblox.Vector3.new(0, 3, -20))
	local farCar = makeCar("FarSedan", roblox.Vector3.new(0, 3, -55))
	local vehiclesList = { nearCar }
	local vehiclesFolder = { GetChildren = function() return vehiclesList end }
	local cam = {
		ViewportSize = roblox.Vector2.new(1280, 720),
		GetRenderCFrame = function() return roblox.CFrame.lookAt(roblox.Vector3.new(0, 4.5, 0), roblox.Vector3.new(0, 3, -20)) end,
		WorldToViewportPoint = function() return roblox.Vector3.new(640, 360, 20), true end,
	}
	local world = {
		CurrentCamera = cam,
		FindFirstChild = function(_, n) return if n == "Vehicles" then vehiclesFolder else nil end,
		GetDescendants = function() return {} end,
		DescendantAdded = makeSig(),
		DescendantRemoving = makeSig(),
		Raycast = function() return nil end,
	}
	local svcs = {
		Players = { LocalPlayer = localPlr, GetPlayerFromCharacter = function() return nil end },
		RunService = { PreRender = preRender },
		Workspace = world,
	}
	local stubs: { [string]: any } = {
		PresentationView = {
			blocked = function() return false end,
			allowMotion = function() return true end,
			overAvatar = function() return false end,
		},
		CameraDirector = { setTool = function() end },
		GunAim = { set = function() end, active = function() return false end },
	}
	local aim = loadModuleFromPath("src/client/Physics/AutoAimController.luau", {
		game = { GetService = function(_, n) return svcs[n] end },
		script = { Parent = { PresentationView = "PresentationView", CameraDirector = "CameraDirector", GunAim = "GunAim" } },
		require = function(k) return stubs[k] end,
		RaycastParams = { new = function() return {} end },
		task = { defer = function(fn) fn() end },
	})
	aim.Init()
	-- Unarmed and TetherRope must never auto-lock onto cars
	preRender:Fire(0.1)
	assertEq(aim.GetLockedTarget(), nil, "Unarmed must not auto-lock vehicles")
	aim.SetToolContext("TetherRope", 62)
	preRender:Fire(0.1)
	assertEq(aim.GetLockedTarget(), nil, "TetherRope must not auto-lock vehicles")
	-- StickyBomb locks onto near car (20 <= 42) and settles without continuous pulsing
	aim.SetToolContext("StickyBomb", 58)
	preRender:Fire(0.1)
	local locked = aim.GetLockedTarget()
	assert(locked ~= nil and locked.Kind == "Vehicle" and locked.Model == nearCar, "StickyBomb should lock near car")
	for _ = 1, 20 do preRender:Fire(0.05) end
	local gui = playerGui:FindFirstChild("AutoAimReticleGui")
	local root = gui and gui:FindFirstChild("ReticleRoot")
	assert(root ~= nil, "ReticleRoot should exist")
	assertEq(#root:GetChildren(), 1, "Outer bracket bars must be hidden; only CenterDot should exist")
	assert(root:FindFirstChild("CenterDot") ~= nil, "CenterDot should exist")
	local settledSize = root.Size
	for _ = 1, 10 do
		preRender:Fire(0.05)
		assertEq(root.Size, settledSize, "Locked reticle must not continuously pulse")
	end
	-- Switching away from vehicle-targeting tool clears vehicle lock immediately
	aim.SetToolContext("TetherRope", 62)
	assertEq(aim.GetLockedTarget(), nil, "Switching to TetherRope must clear vehicle lock immediately")
	-- Far car (> 42 studs) must not lock even with StickyBomb
	vehiclesList = { farCar }
	aim.SetToolContext("StickyBomb", 58)
	preRender:Fire(0.1)
	assertEq(aim.GetLockedTarget(), nil, "Vehicles beyond 42 studs must not auto-lock")
	aim.Destroy()
end)

test("MannequinRigSetup strips clutter, aligns HumanoidRootPart, builds 15 R15 Motor6Ds, and enforces white UHD 620 settings", function()
	local manifest = loadModuleFromPath("src/server/AI/MannequinTemplateManifest.luau", makeEnv("MannequinTemplateManifest"))
	local setupEnv = makeEnv("MannequinRigSetup")
	moduleCache.MannequinTemplateManifest = manifest
	setupEnv.script = { Name = "MannequinRigSetup", Parent = { WaitForChild = function(_, n) return n end } }
	local setup = loadModuleFromPath("src/server/AI/MannequinRigSetup.luau", setupEnv)
	moduleCache.MannequinTemplateManifest = nil

	-- Build a dirty WhiteMannequinTemplate fixture matching the raw Studio import (slumped limbs, DragDetector, R6 Humanoid, leftover RagdollConstraints)
	local tmpl = roblox.Instance.new("Model")
	tmpl.Name = "WhiteMannequinTemplate"
	local drag = roblox.Instance.new("DragDetector")
	drag.Parent = tmpl
	local bc = roblox.Instance.new("BodyColors")
	bc.Parent = tmpl
	local hum = roblox.Instance.new("Humanoid")
	hum.RigType = roblox.Enum.HumanoidRigType.R6
	hum.HipHeight = 0
	hum.AutomaticScalingEnabled = true
	hum.Parent = tmpl

	local rawHrp = roblox.Instance.new("Part")
	rawHrp.Name = "HumanoidRootPart"
	rawHrp.Size = roblox.Vector3.new(4, 1, 2)
	rawHrp.Transparency = 0
	rawHrp.CanCollide = true
	rawHrp.Anchored = true
	rawHrp.CFrame = roblox.CFrame.new(0, 1.5, 0)
	rawHrp.Parent = tmpl

	for idx, limb in manifest.LIMBS do
		local p = roblox.Instance.new("Part")
		p.Name = limb.Name
		p.Size = limb.Size
		p.Color = roblox.Color3.fromRGB(127, 127, 127)
		p.Material = roblox.Enum.Material.Plastic
		p.CastShadow = true
		p.Anchored = true
		p.CFrame = roblox.CFrame.new(274.9 + idx * 0.1, 2.3, 178.5) * roblox.CFrame.Angles(0.15, -0.1, 0.05)
		for _, attSpec in limb.Attachments do
			local att = roblox.Instance.new("Attachment")
			att.Name = attSpec.Name
			att.CFrame = roblox.CFrame.new(attSpec.Pos)
			att.Parent = p
		end
		local leftover = roblox.Instance.new("BallSocketConstraint")
		leftover.Name = "RagdollConstraint" .. limb.Name
		leftover.Parent = p
		p.Parent = tmpl
	end
	tmpl.PrimaryPart = tmpl:FindFirstChild("UpperTorso")

	assertEq(setup.ConfigureTemplate(tmpl), true, "ConfigureTemplate should succeed")
	-- Run a second time to verify idempotency (no duplicate joints)
	assertEq(setup.ConfigureTemplate(tmpl), true, "Second ConfigureTemplate pass should remain idempotent")

	local hrp = tmpl:FindFirstChild("HumanoidRootPart")
	assert(hrp ~= nil and tmpl.PrimaryPart == hrp, "PrimaryPart must be HumanoidRootPart")
	assertEq(hrp.Size, roblox.Vector3.new(2, 2, 1), "HRP size must be (2, 2, 1)")
	assertEq(hrp.Transparency, 1, "HRP Transparency must be 1")
	assertEq(hrp.CanCollide, false, "HRP CanCollide must be false")
	assertEq(hrp.Anchored, false, "HRP Anchored must be false")
	assertEq(hrp.CastShadow, false, "HRP CastShadow must be false")
	assert(hrp:FindFirstChild("RootRigAttachment") ~= nil, "HRP must have RootRigAttachment")

	assertEq(hum.RigType, roblox.Enum.HumanoidRigType.R15, "Humanoid must be R15")
	assertEq(hum.AutomaticScalingEnabled, false, "AutomaticScalingEnabled must be false")
	assertEq(hum.BreakJointsOnDeath, false, "BreakJointsOnDeath must be false")
	assert(hum.HipHeight > 1.85 and hum.HipHeight < 2.1, "HipHeight should match mannequin legs (~1.97), got " .. tostring(hum.HipHeight))

	local motors: { [string]: any } = {}
	local motorCount = 0
	for _, desc in tmpl:GetDescendants() do
		assert(not desc:IsA("DragDetector"), "DragDetector must be removed")
		assert(not desc:IsA("BodyColors"), "BodyColors must be removed")
		assert(not desc:IsA("BallSocketConstraint"), "Leftover BallSocketConstraint must be removed")
		if desc:IsA("Motor6D") then
			motorCount += 1
			motors[desc.Name] = desc
		elseif desc:IsA("BasePart") and desc ~= hrp then
			assertEq(desc.Material, roblox.Enum.Material.SmoothPlastic, desc.Name .. " must be SmoothPlastic")
			assertEq(desc.Color, roblox.Color3.fromRGB(245, 245, 245), desc.Name .. " must be pure white (245,245,245)")
			assertEq(desc.CastShadow, false, desc.Name .. " CastShadow must be false")
			assertEq(desc.Anchored, false, desc.Name .. " Anchored must be false")
		end
	end
	assertEq(motorCount, 15, "Expected exactly 15 R15 Motor6D joints")
	for _, spec in manifest.R15_JOINTS do
		local m = motors[spec.Name]
		assert(m ~= nil, "Missing R15 Motor6D: " .. spec.Name)
		assertEq(m.Part0.Name, spec.Part0, spec.Name .. " Part0 mismatch")
		assertEq(m.Part1.Name, spec.Part1, spec.Name .. " Part1 mismatch")
		assertEq(m.Parent.Name, spec.Part1, spec.Name .. " must be parented to Part1")
		assertEq(m.Enabled, true, spec.Name .. " must be enabled")
	end
end)

test("RagdollHandler pre-builds disabled BallSocketConstraints, toggles stumble without allocating, and handles death ragdoll", function()
	local function makeSig()
		local fns = {}
		local s = {}
		function s:Connect(fn)
			table.insert(fns, fn)
			return { Disconnect = function() local i = table.find(fns, fn); if i then table.remove(fns, i) end end }
		end
		return s
	end
	local created = {}
	local function makeInst(cls)
		local o = { ClassName = cls, Enabled = true, Parent = nil, Name = "", CFrame = roblox.CFrame.new() }
		function o:IsA(c) return c == cls end
		function o:Destroy() self.Parent = nil end
		table.insert(created, o)
		return o
	end
	local disabledStates = {}
	local lastState = nil
	local netOwnerCalls = 0
	local function makePart(name, canCollide)
		local p = {
			Name = name, CanCollide = canCollide, CanTouch = true, CanQuery = true, Anchored = false,
			AssemblyMass = 2, AssemblyLinearVelocity = roblox.Vector3.zero, AssemblyAngularVelocity = roblox.Vector3.zero,
			CFrame = roblox.CFrame.new(), Position = roblox.Vector3.zero, Transparency = 0,
			CustomPhysicalProperties = nil,
		}
		function p:IsA(c) return c == "BasePart" or c == "Part" end
		function p:GetAttribute() return nil end
		function p:IsDescendantOf() return true end
		function p:SetNetworkOwner(v) assertEq(v, nil); netOwnerCalls += 1 end
		function p:ApplyImpulse() end
		function p:ApplyImpulseAtPosition() end
		function p:FindFirstChild(childName)
			for _, o in created do
				if o.Parent == p and o.Name == childName then return o end
			end
			return nil
		end
		return p
	end
	local hrp = makePart("HumanoidRootPart", false)
	local upper = makePart("UpperTorso", true)
	local lLeg = makePart("LeftUpperLeg", false)
	local rLeg = makePart("RightUpperLeg", false)
	local motor = {
		ClassName = "Motor6D", Name = "LeftHip", Part0 = upper, Part1 = lLeg,
		C0 = roblox.CFrame.new(), C1 = roblox.CFrame.new(), Enabled = true, Parent = lLeg,
	}
	function motor:IsA(c) return c == "Motor6D" end
	local hum = {
		RigType = roblox.Enum.HumanoidRigType.R15, BreakJointsOnDeath = true,
		PlatformStand = false, AutoRotate = true, Health = 100, Died = makeSig(),
	}
	function hum:IsA(c) return c == "Humanoid" end
	function hum:SetStateEnabled(st, val) disabledStates[tostring(st)] = val end
	function hum:ChangeState(st) lastState = st end
	local attrs = {}
	local model = {
		Parent = true, PrimaryPart = hrp, Destroying = makeSig(),
		FindFirstChildOfClass = function(_, c) return if c == "Humanoid" then hum else nil end,
		FindFirstChild = function(_, nm)
			if nm == "HumanoidRootPart" then return hrp
			elseif nm == "UpperTorso" then return upper
			elseif nm == "LeftUpperLeg" then return lLeg
			elseif nm == "RightUpperLeg" then return rLeg end
			return nil
		end,
		GetDescendants = function() return { hrp, upper, lLeg, rLeg, motor } end,
		GetAttribute = function(_, k) return attrs[k] end,
		SetAttribute = function(_, k, v) attrs[k] = v end,
	}
	local handler = loadModuleFromPath("src/shared/RagdollHandler.luau", {
		game = {
			GetService = function(_, nm)
				if nm == "Players" then return { GetPlayerFromCharacter = function() return nil end } end
				return { WaitForChild = function() return { WaitForChild = function() return {} end } end }
			end,
		},
		require = function() return { Grab = { MaxThrowSpeed = 125 }, Ragdoll = { RecoveryDelaySec = 2.6, MaxRagdollDurationSec = 7.0 } } end,
		Instance = { new = makeInst },
		PhysicalProperties = { new = function(...) return { ... } end },
		task = { delay = function() end, wait = function() end },
	})
	assertEq(handler.PreSetup(model), true)
	local preCount = #created
	-- Cross-cache idempotency: a second module instance calling PreSetup reuses existing constraints.
	local handler2 = loadModuleFromPath("src/shared/RagdollHandler.luau", {
		game = {
			GetService = function(_, nm)
				if nm == "Players" then return { GetPlayerFromCharacter = function() return nil end } end
				return { WaitForChild = function() return { WaitForChild = function() return {} end } end }
			end,
		},
		require = function() return { Grab = { MaxThrowSpeed = 125 }, Ragdoll = { RecoveryDelaySec = 2.6, MaxRagdollDurationSec = 7.0 } } end,
		Instance = { new = makeInst },
		PhysicalProperties = { new = function(...) return { ... } end },
		task = { delay = function() end, wait = function() end },
	})
	assertEq(handler2.PreSetup(model), true)
	assertEq(#created, preCount)
	local sockets = 0
	for _, o in created do
		if o.ClassName == "BallSocketConstraint" then
			sockets += 1
			assertEq(o.Enabled, false)
			assertEq(o.LimitsEnabled, true)
			assertEq(o.UpperAngle, 45)
			assertEq(o.TwistLimitsEnabled, true)
		elseif o.ClassName == "NoCollisionConstraint" then
			assertEq(o.Enabled, false)
		end
	end
	assertEq(sockets, 1)
	assertEq(disabledStates[tostring(roblox.Enum.HumanoidStateType.Swimming)], false)
	assertEq(disabledStates[tostring(roblox.Enum.HumanoidStateType.Climbing)], false)
	assertEq(disabledStates[tostring(roblox.Enum.HumanoidStateType.Seated)], false)
	assertEq(disabledStates[tostring(roblox.Enum.HumanoidStateType.FallingDown)], false)
	assert(netOwnerCalls >= 1)

	handler.ApplyHitReaction(model, lLeg, roblox.Vector3.new(0, 0, -1), 16, 0.6)
	assertEq(#created, preCount) -- zero runtime constraint allocations!
	assertEq(motor.Enabled, false)
	assertEq(attrs.IsRagdolled, true)
	assertEq(lLeg.CanCollide, true)
	assertEq(lLeg.CanTouch, false)
	for _, o in created do
		if o.ClassName == "BallSocketConstraint" or o.ClassName == "NoCollisionConstraint" then
			assertEq(o.Enabled, true)
		end
	end

	handler.ExitRagdoll(model)
	assertEq(motor.Enabled, true)
	assertEq(attrs.IsRagdolled, false)
	assertEq(hrp.CanCollide, false)
	assertEq(lastState, roblox.Enum.HumanoidStateType.GettingUp)
	for _, o in created do
		if o.ClassName == "BallSocketConstraint" or o.ClassName == "NoCollisionConstraint" then
			assertEq(o.Enabled, false)
		end
	end

	handler.TriggerDeathRagdoll(model, roblox.Vector3.new(0, 0, -1), lLeg)
	assertEq(attrs.IsDeadRagdoll, true)
	assertEq(lLeg.CanCollide, true)
	assertEq(lLeg.CanTouch, false)
	assertEq(lLeg.CanQuery, false)
	assert(lLeg.AssemblyLinearVelocity.Z < -10)
	handler.Cleanup(model)
end)

test("NpcFaceBuilder preloads catalog faces without blocking startup and refreshes attached decals on completion", function()
	local spawnedTasks: { () -> () } = {}
	local loadCalls = 0
	local fakeCatalog = {
		DEFAULT_SMILE = "rbxasset://textures/face.png",
		AllKeys = { "ClassicSmile", "SeriousScar" },
		Entries = {
			ClassicSmile = { Key = "ClassicSmile", Label = "Smile", CatalogId = 332842, DirectTexture = "rbxasset://textures/face.png" },
			SeriousScar = { Key = "SeriousScar", Label = "Scar", CatalogId = 255827175 },
		},
		GetCustomOverride = function() return nil end,
		GetDefaultKeyForNpc = function() return "SeriousScar" end,
	}
	local svcs = {
		InsertService = {
			LoadAsset = function(_, id)
				loadCalls += 1
				local container = roblox.Instance.new("Model")
				local d = roblox.Instance.new("Decal")
				d.Texture = "rbxassetid://" .. tostring(id + 1)
				d.Parent = container
				return container
			end,
		},
		Players = { CreateHumanoidModelFromDescription = function() return nil end },
		ReplicatedStorage = {
			WaitForChild = function()
				return { WaitForChild = function() return "FaceCatalog" end }
			end,
		},
	}
	local function makeSig()
		return { Connect = function() return { Disconnect = function() end } end }
	end
	local fb = loadModuleFromPath("src/server/AI/NpcFaceBuilder.luau", {
		game = { GetService = function(_, n) return svcs[n] end },
		require = function() return fakeCatalog end,
		setmetatable = setmetatable,
		task = {
			spawn = function(fn) table.insert(spawnedTasks, fn) end,
			delay = function() end,
		},
	})

	-- Preload queues async fetches without blocking (0 LoadAsset calls yet)
	fb.Preload()
	assertEq(#spawnedTasks, 1, "Only non-DirectTexture entry should queue an async task")
	assertEq(loadCalls, 0, "Preload must not block synchronously on LoadAsset")

	local decalObj: any = nil
	local headAttrs: { [string]: any } = {}
	local head: any = {
		Name = "Head",
		IsA = function(_, c) return c == "BasePart" or c == "Part" end,
		FindFirstChild = function(_, nm) return if decalObj and decalObj.Name == nm then decalObj else nil end,
	}
	local npcAttrs: { [string]: any } = {}
	local npc: any = {
		Name = "TestNpc",
		Parent = true,
		Destroying = makeSig(),
		FindFirstChild = function(_, nm) return if nm == "Head" then head else nil end,
		FindFirstChildOfClass = function() return nil end,
		GetAttribute = function(_, k) return npcAttrs[k] end,
		SetAttribute = function(_, k, v) npcAttrs[k] = v end,
		GetAttributeChangedSignal = function() return makeSig() end,
	}
	local origNew = roblox.Instance.new
	fb = loadModuleFromPath("src/server/AI/NpcFaceBuilder.luau", {
		game = { GetService = function(_, n) return svcs[n] end },
		require = function() return fakeCatalog end,
		setmetatable = setmetatable,
		Instance = {
			new = function(cls)
				if cls == "Decal" then
					local d: any = {
						Name = "Decal", Face = roblox.Enum.NormalId.Front, Texture = "", Color3 = roblox.Color3.new(1, 1, 1),
						Parent = nil, Destroying = makeSig(),
						IsA = function(_, c) return c == "Decal" end,
						GetAttribute = function(_, k) return headAttrs[k] end,
						SetAttribute = function(_, k, v) headAttrs[k] = v end,
					}
					decalObj = d
					return d
				end
				return origNew(cls)
			end,
		},
		task = {
			spawn = function(fn) table.insert(spawnedTasks, fn) end,
			delay = function() end,
		},
	})
	table.clear(spawnedTasks)
	loadCalls = 0
	fb.Preload()
	assertEq(#spawnedTasks, 1, "Only non-DirectTexture entry should queue an async task")
	assertEq(loadCalls, 0, "Preload must not block synchronously on LoadAsset")

	fb.AttachFace(npc, head, "Calm", "Hothead", "Street", false, false)
	assert(decalObj ~= nil, "Face decal should attach immediately")
	assertEq(decalObj.Texture, fakeCatalog.DEFAULT_SMILE, "Should display default smile immediately while loading")

	-- Run queued background fetch and confirm live NPC decal refreshes automatically
	for _, fn in spawnedTasks do fn() end
	assertEq(loadCalls, 1, "Background task should resolve catalog face once")
	assertEq(decalObj.Texture, "rbxassetid://255827176", "Attached NPC face should update automatically once resolved")
end)

-- 6. Module size & syntax guardrails across entire src/
test("All src/ feature modules compile cleanly in Luau and avoid leading-paren ambiguity", function()
	local count = 0
	local function scan(dir: string)
		for _, entry in fs.readDir(dir) do
			local full = dir .. "/" .. entry
			if fs.isDir(full) then
				scan(full)
			elseif string.sub(entry, -5) == ".luau" then
				count += 1
				local content = fs.readFile(full)
				-- Check syntax compiles cleanly
				local fn, err = loadstring(content, "@" .. full)
				if not fn then
					error("Syntax error in " .. full .. ": " .. tostring(err))
				end
			end
		end
	end
	scan("src")
	assert(count >= 70, "Expected at least 70 .luau files in src/, found " .. tostring(count))
end)

test("Vehicle shot aim corrects replication offset and rejects malformed points", function()
	local aim=loadModuleFromPath("src/server/Toys/VehicleShotAim.luau")
	local server=roblox.Vector3.new(-51,403,-12)
	local target=roblox.Vector3.new(0,403,0)
	local direction=aim.Direction(server,target)
	assert(direction and (server+direction*(target-server).Magnitude-target).Magnitude<0.001)
	assert(aim.Direction(server,server)==nil)
	assert(aim.Direction(server,"bad")==nil)
	assert(aim.Direction(server,roblox.Vector3.new(0/0,0,0))==nil)
	assert(aim.Direction(server,roblox.Vector3.new(math.huge,0,0))==nil)
end)
require("./npc_behavior")(test,loadModuleFromPath,roblox,assertEq)
require("./npc_voice_behavior")(test,loadModuleFromPath,roblox,assertEq)
require("./multiplayer_bounties")(test,loadModuleFromPath,roblox,assertEq)
require("./stunts_rematch")(test,loadModuleFromPath,roblox,assertEq)
require("./fighter_combat")(test,loadModuleFromPath,roblox,assertEq)
require("./creator_admin")(test,loadModuleFromPath,roblox,assertEq)
require("./weapon_wheel")(test,loadModuleFromPath,roblox,assertEq)
print(string.format("\n=== LUNE TEST SUMMARY: %d passed, %d failed ===", passed, failed))
if failed > 0 then
	process.exit(1)
end
