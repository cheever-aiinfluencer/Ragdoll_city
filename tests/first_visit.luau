-- Standalone: lune run tests/first_visit.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local function loadSource(path, env)
	local fn = assert(loadstring(fs.readFile("src/" .. path .. ".luau"), path))
	return setfenv(fn, setmetatable(env, { __index = getfenv() }))()
end

local drive = loadSource("server/Vehicles/StarterDrive", { Vector3 = V })
local route = loadSource("client/Slice6UI/StarterRoute", { Vector3 = V })
local normal = CF.new(32, 1.5, 12.4) * CF.Angles(0, -math.pi / 2, 0)
local attrs = { CityNewVisitor = true, CityIntroStep = 4 }
local visitor = { GetAttribute = function(_, key) return attrs[key] end }
local start = drive(visitor, {}, normal)
local lip = start:PointToObjectSpace(V.new(-77, 0.2, 12.4))
assert(math.abs(lip.X) < 0.01 and lip.Z < -30, "Need a straight run to Main West")
local other = { PrimaryPart = { Position = V.new(-90, 2, 12) } }
assert(drive(visitor, { other }, normal) == normal, "Blocked runway")
attrs.CityNewVisitor = false
assert(drive(visitor, {}, normal) == normal, "Returning visitor")
attrs.CityNewVisitor, attrs.CityIntroStep = true, 0
assert(drive(visitor, {}, normal) == normal, "Skipped or completed")
print("[PASS] Guided car alignment, occupied lane and ordinary calls")

local function hint(pos, gravity, keyboard, pad)
	return route.resolve("RobRegister", pos, nil, keyboard, pad, true, gravity, false, 10.6)
end
local outside = V.new(-24, 3, 22)
assert(hint(outside, true, true, false):find("Click"))
assert(hint(outside, true, false, true):find("RT"))
assert(hint(outside, true, false, false):find("FIRE"))
assert(hint(outside, false, true, false):find("Walk in"))
assert(hint(V.new(-50, 3, -29), true, true, false):find("Walk in"))
assert(hint(V.new(-50, 3, -40), true, true, false):find("Hold E"))
print("[PASS] Trial hints yield to entrance and register")

local function lab(pos, inside)
	local _, _, marker = route.resolve("TriggerHazard", pos, V.new(-16, 15, -72.5), true, false, true, false, inside, 10.6)
	return marker
end
assert(lab(outside, false) == "Lab Entry")
assert(lab(V.new(-25, 3.6, -42), true) == "Ramp up")
assert(lab(V.new(-28, 13.6, -73), true) == "Zero-G")
assert(route.distance(V.zAxis * 9, -V.zAxis) == "↓  9 studs")
assert(route.distance(V.xAxis * 11, -V.zAxis) == "→  11 studs")
print("[PASS] Lab approach, deck and camera-relative directions")

local trigger = { Position = V.zero, Parent = true }
local player = { Character = { PrimaryPart = { Position = V.new(0, 0, 7) } } }
local second = { Character = { PrimaryPart = { Position = V.new(0, 0, -2) } } }
local t = 0
local door = loadSource("server/World/AutomaticEntrance", {
	game = { GetService = function()
		return { GetPlayers = function()
			if t == 0 then return { player } end
			if t == 5 then return { second } end
			return {}
		end }
	end },
	os = { clock = function() return t end },
	task = { wait = function()
		t += 1
		if t == 12 then trigger.Parent = nil end
	end },
})
door(trigger, function(open) assert(open == (t < 11), "Wrong door state at " .. t) end, 6)
assert(t == 12)
print("[PASS] Two visitors, renewed close delay and cleanup")

local calls, timer = {}, nil
local labUi = {
	HasDiscovered = function(id) return id == "SkyHopper" end,
	Preview = function(recipe) table.insert(calls, recipe.Id) end,
}
local catalog = loadSource("shared/AlchemyCatalog", {
	Color3 = roblox.Color3, require = function() return {} end,
	script = { Parent = { WaitForChild = function() return "Types" end } },
})
local ui = { ModalManager = { IsAnyOpen = function() return false end }, UiTheme = { Colors = {} } }
local offer = loadSource("client/Slice6UI/NextExperiment", {
	game = { GetService = function() return { Shared = { AlchemyCatalog = catalog, Types = {} } } end },
	script = { Parent = { Parent = { UI = ui, Slice4UI = { AlchemyCodexUi = labUi } } } },
	require = function(m) return m end,
	task = { delay = function(_, fn) timer = fn end },
})
local card, title = { Parent = true }, {}
local show, activate = offer(card, title, {}, {}, {})
show()
assert(title.Text == "Try Thermal Shock" and card.Visible and #calls == 0)
activate()
activate()
assert(not card.Visible and #calls == 1 and calls[1] == "ThermalShock")
show()
timer()
activate()
assert(not card.Visible and #calls == 1)
print("[PASS] Known recipe skipped, no auto-injection, one preview and expiry")

-- Use both real award functions. Stand in for persistence, the HUD and unrelated event handlers.
local players = {}
local driver = { Parent = players }
local profile, session = { Cash = 670 }, { Cash = 670 }
local writes, bursts, recaps = 0, 0, 0
local function folder(fields)
	fields.WaitForChild = function(self, name) return self[name] end
	return fields
end
local root = folder({
	Analytics = { AnalyticsTracker = { LogOnboardingStep = function() end } },
	Combat = { StuntClipboard = { RecordEvent = function(_, event, data)
		assert(event == "VehicleRamp" and data.RewardCash == 25)
		recaps += 1
	end } },
	Toys = folder({ WeaponModelFactory = {} }),
})
root.Data = folder({ Parent = root, SupplyCrateBuilder = {}, StarterOnboardingService = { NotifyEvent = function() end } })
local remote = {
	OnServerEvent = { Connect = function() end },
	FireClient = function(_, recipient, _, amount)
		assert(recipient == driver and (amount == 25 or amount == 15))
		bursts += 1
	end,
}
local services = {
	Players = players,
	ReplicatedStorage = folder({ Shared = folder({
		Types = {}, WorldAnchors = {}, GameConfig = { Toys = { Catalog = {}, Order = {} } },
		Remotes = { Names = {}, get = function() return remote end },
	}) }),
}
local function serverModule(name, parent)
	return loadSource("server/" .. name, {
		script = { Parent = parent },
		game = { GetService = function(_, service) return services[service] or {} end },
		require = function(mod) return mod end,
		task = { spawn = function() end },
	})
end
root.Data.SupplyCrateBuilder.InitFolder = function() end
local progression = serverModule("Data/ProgressionAndCrates", root.Data)
root.Data.ProgressionAndCrates = progression
progression.Init({
	ProfileService = {
		GetProfile = function() return profile end,
		SetCash = function(_, value) profile.Cash = value; writes += 1 end,
	},
	StuntClipboard = {
		GetPlayerState = function() return session end,
		SyncPlayer = function() assert(profile.Cash == session.Cash) end,
	},
})
local ramps = serverModule("World/StuntRampsAndTrees", folder({ Parent = root, WorldPartUtil = {} }))
ramps.AwardDriverCash(driver, V.zero, 25, "Jump")
assert(writes == 1 and profile.Cash == 695 and session.Cash == 695 and bursts == 1 and recaps == 1)
ramps.AwardDriverCash(driver, V.zero, 15, "Tree", true)
assert(writes == 2 and profile.Cash == 710 and session.Cash == 710 and bursts == 2 and recaps == 1)
ramps.AwardDriverCash(nil, V.zero, 25, "Jump")
assert(writes == 2 and bursts == 2 and recaps == 1)
print("[PASS] One credit and one private burst per jump/tree, no driver no award")
