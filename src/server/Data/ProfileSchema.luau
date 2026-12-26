--!strict
-- Serializable v1 player profile template, reconciliation, and DataStore value sanitizer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[ProfileSchema] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Types = require(Shared:WaitForChild("Types", 10))

local ProfileSchema = {}

local SCHEMA_VERSION: number = GameConfig.DataStore.SchemaVersion
local STARTER_TOYS: { [string]: boolean } = {
	TetherRope = true,
	Balloon = true,
}

function ProfileSchema.IsFinite(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function ProfileSchema.IsValidString(v: any): boolean
	return typeof(v) == "string" and utf8.len(v) ~= nil
end

function ProfileSchema.SanitizeValue(value: any, depth: number): any
	if depth > 6 then return nil end
	local t = typeof(value)
	if t == "boolean" then return value end
	if t == "number" then return if ProfileSchema.IsFinite(value) then value else nil end
	if t == "string" then return if ProfileSchema.IsValidString(value) then value else nil end
	if t ~= "table" then return nil end

	local out: { [any]: any } = {}
	local count = 0
	for k, v in value :: { [any]: any } do
		count += 1
		if count > 128 then break end
		if ProfileSchema.IsValidString(k) or (ProfileSchema.IsFinite(k) and k >= 1 and k == math.floor(k)) then
			local cleanV = ProfileSchema.SanitizeValue(v, depth + 1)
			if cleanV ~= nil then out[k] = cleanV end
		end
	end
	return out
end

local function copyBoolSet(src: any, dst: { [string]: boolean })
	if typeof(src) ~= "table" then return end
	for k, v in src :: { [any]: any } do
		if ProfileSchema.IsValidString(k) and v == true then
			dst[k] = true
		end
	end
end

function ProfileSchema.CreateDefaultDailyRewards(): Types.DailyRewardData
	return {
		Streak = 0,
		LastClaimEpoch = 0,
		GraceUsed = false,
		TotalClaims = 0,
		LifetimeStreak = 0,
		BestStreak = 0,
		ShieldsAvailable = 1,
		RecoveryQuestActive = false,
	}
end

function ProfileSchema.SanitizeDailyRewards(raw: any): Types.DailyRewardData
	local out = ProfileSchema.CreateDefaultDailyRewards()
	if typeof(raw) ~= "table" then return out end
	local tbl = raw :: { [string]: any }
	if ProfileSchema.IsFinite(tbl.Streak) and tbl.Streak >= 0 then
		out.Streak = math.clamp(math.floor(tbl.Streak), 0, 7)
	end
	if ProfileSchema.IsFinite(tbl.LastClaimEpoch) and tbl.LastClaimEpoch >= 0 then
		out.LastClaimEpoch = math.floor(tbl.LastClaimEpoch)
	end
	out.GraceUsed = tbl.GraceUsed == true
	if ProfileSchema.IsFinite(tbl.TotalClaims) and tbl.TotalClaims >= 0 then
		out.TotalClaims = math.floor(tbl.TotalClaims)
	end
	if ProfileSchema.IsFinite(tbl.LifetimeStreak) and tbl.LifetimeStreak >= 0 then
		out.LifetimeStreak = math.floor(tbl.LifetimeStreak)
	else
		out.LifetimeStreak = out.Streak
	end
	if ProfileSchema.IsFinite(tbl.BestStreak) and tbl.BestStreak >= 0 then
		out.BestStreak = math.max(math.floor(tbl.BestStreak), out.LifetimeStreak :: number)
	else
		out.BestStreak = out.LifetimeStreak
	end
	if ProfileSchema.IsFinite(tbl.ShieldsAvailable) and tbl.ShieldsAvailable >= 0 then
		out.ShieldsAvailable = math.clamp(math.floor(tbl.ShieldsAvailable), 0, 3)
	else
		out.ShieldsAvailable = if out.GraceUsed then 0 else 1
	end
	out.RecoveryQuestActive = tbl.RecoveryQuestActive == true
	return out
end

local function sanitizeHex(raw: any, fallback: string): string
	if typeof(raw) ~= "string" then return fallback end
	local clean = string.upper(string.gsub(raw, "[^%x]", ""))
	return if #clean == 6 then clean else fallback
end

local function sanitizeShortText(raw: any, fallback: string, maxLen: number): string
	if not ProfileSchema.IsValidString(raw) then return fallback end
	local s = string.gsub(raw :: string, "[%c]", "")
	s = string.match(s, "^%s*(.-)%s*$") or ""
	if #s == 0 then return fallback end
	if #s > maxLen then s = string.sub(s, 1, maxLen) end
	return s
end

function ProfileSchema.CreateDefaultHqPlot(): Types.HqPlotData
	return {
		ThemeId = "NeonStreet",
		AccentHex = "22E8D2",
		SignText = "STREET HQ",
		SidekickName = "ROOKIE BOT",
		SidekickArchetype = "Hothead",
		SidekickColorHex = "22E8D2",
		PlacedItems = {
			{ ItemId = "CarTurntable", SlotIndex = 1, YawDeg = 0 },
			{ ItemId = "TrophyCase", SlotIndex = 2, YawDeg = 0 },
		},
		UnlockedItems = { CarTurntable = true, TrophyCase = true },
	}
end

function ProfileSchema.SanitizeHqPlot(raw: any): Types.HqPlotData
	local out = ProfileSchema.CreateDefaultHqPlot()
	if typeof(raw) ~= "table" then return out end
	local tbl = raw :: { [string]: any }
	local themes = GameConfig.Retention.HqThemes.Catalog :: { [string]: any }
	local items = GameConfig.Retention.HqItems.Catalog :: { [string]: any }
	if typeof(tbl.ThemeId) == "string" and themes[tbl.ThemeId] then
		out.ThemeId = tbl.ThemeId :: Types.HqThemeId
	end
	out.AccentHex = sanitizeHex(tbl.AccentHex, out.AccentHex)
	out.SignText = sanitizeShortText(tbl.SignText, out.SignText, 24)
	out.SidekickName = sanitizeShortText(tbl.SidekickName, out.SidekickName, 18)
	if tbl.SidekickArchetype == "Coward" or tbl.SidekickArchetype == "Hothead" or tbl.SidekickArchetype == "Medic" or tbl.SidekickArchetype == "Cop" then
		out.SidekickArchetype = tbl.SidekickArchetype
	end
	out.SidekickColorHex = sanitizeHex(tbl.SidekickColorHex, out.SidekickColorHex)
	if typeof(tbl.UnlockedItems) == "table" then
		for k, v in tbl.UnlockedItems :: { [any]: any } do
			if typeof(k) == "string" and v == true and items[k] then
				out.UnlockedItems[k] = true
			end
		end
	end
	if typeof(tbl.PlacedItems) == "table" then
		local cleanPlaced: { Types.HqPlacedItem } = {}
		local usedSlots: { [number]: boolean } = {}
		for _, entry in tbl.PlacedItems :: { any } do
			if typeof(entry) == "table" and typeof(entry.ItemId) == "string" and items[entry.ItemId] and out.UnlockedItems[entry.ItemId] then
				local slot = if ProfileSchema.IsFinite(entry.SlotIndex) then math.clamp(math.floor(entry.SlotIndex), 1, 6) else 1
				if not usedSlots[slot] and #cleanPlaced < 6 then
					usedSlots[slot] = true
					local yaw = if ProfileSchema.IsFinite(entry.YawDeg) then math.floor(entry.YawDeg) % 360 else 0
					table.insert(cleanPlaced, { ItemId = entry.ItemId :: Types.HqItemId, SlotIndex = slot, YawDeg = yaw })
				end
			end
		end
		if #cleanPlaced > 0 then
			out.PlacedItems = cleanPlaced
		end
	end
	return out
end

function ProfileSchema.CreateDefaultVehicleStyle(): Types.VehicleStyleData
	return {
		PrimaryHex = "22E8D2",
		AccentHex = "F6C042",
		UnderglowHex = "22E8D2",
		PlateText = "RAGDOLL",
	}
end

function ProfileSchema.SanitizeVehicleStyle(raw: any): Types.VehicleStyleData
	local out = ProfileSchema.CreateDefaultVehicleStyle()
	if typeof(raw) ~= "table" then return out end
	local tbl = raw :: { [string]: any }
	out.PrimaryHex = sanitizeHex(tbl.PrimaryHex, out.PrimaryHex)
	out.AccentHex = sanitizeHex(tbl.AccentHex, out.AccentHex)
	out.UnderglowHex = sanitizeHex(tbl.UnderglowHex, out.UnderglowHex)
	out.PlateText = string.upper(sanitizeShortText(tbl.PlateText, out.PlateText, 8))
	return out
end

function ProfileSchema.CreateDefaultIncubator(): Types.IncubatorData
	return { Active = false, StartedEpoch = 0, ReadyEpoch = 0, RecipeId = "" }
end

function ProfileSchema.SanitizeIncubator(raw: any): Types.IncubatorData
	local out = ProfileSchema.CreateDefaultIncubator()
	if typeof(raw) ~= "table" then return out end
	local tbl = raw :: { [string]: any }
	out.Active = tbl.Active == true
	if ProfileSchema.IsFinite(tbl.StartedEpoch) and tbl.StartedEpoch >= 0 then out.StartedEpoch = math.floor(tbl.StartedEpoch) end
	if ProfileSchema.IsFinite(tbl.ReadyEpoch) and tbl.ReadyEpoch >= 0 then out.ReadyEpoch = math.floor(tbl.ReadyEpoch) end
	if ProfileSchema.IsValidString(tbl.RecipeId) then out.RecipeId = string.sub(tbl.RecipeId, 1, 32) end
	return out
end

function ProfileSchema.CreateDefault(): Types.PlayerProfileV1
	local unlocked: { [string]: boolean } = table.clone(STARTER_TOYS)
	local firstMission = GameConfig.Missions.Order[1] or "M1_GetawayWheels"
	return {
		SchemaVersion = SCHEMA_VERSION,
		Cash = 0,
		Xp = 0,
		UnlockedToys = unlocked,
		SavedPresets = {},
		DiscoveredMutations = {},
		EquippedProsthetics = {},
		DailyRewards = ProfileSchema.CreateDefaultDailyRewards(),
		CompletedMissions = {},
		ActiveMissionId = firstMission,
		MissionProgress = 0,
		OwnedVehicles = { CitySedan = true },
		UnlockedPerks = {},
		ArmorLevel = 0,
		StreetRank = 1,
		StreetXp = 0,
		HqPlot = ProfileSchema.CreateDefaultHqPlot(),
		VehicleStyle = ProfileSchema.CreateDefaultVehicleStyle(),
		UnlockedTrophies = {},
		Incubator = ProfileSchema.CreateDefaultIncubator(),
	}
end

function ProfileSchema.Reconcile(raw: any): Types.PlayerProfileV1
	local profile = ProfileSchema.CreateDefault()
	if typeof(raw) ~= "table" then return profile end
	local tbl = raw :: { [string]: any }

	if ProfileSchema.IsFinite(tbl.Cash) and tbl.Cash >= 0 then
		profile.Cash = math.floor(tbl.Cash)
	end
	if ProfileSchema.IsFinite(tbl.Xp) and tbl.Xp >= 0 then
		profile.Xp = math.floor(tbl.Xp)
	end
	copyBoolSet(tbl.UnlockedToys, profile.UnlockedToys)
	copyBoolSet(tbl.DiscoveredMutations, profile.DiscoveredMutations)

	if typeof(tbl.SavedPresets) == "table" then
		local clean = ProfileSchema.SanitizeValue(tbl.SavedPresets, 1)
		if typeof(clean) == "table" then
			profile.SavedPresets = clean :: { any }
		end
	end
	if typeof(tbl.EquippedProsthetics) == "table" then
		for k, v in tbl.EquippedProsthetics :: { [any]: any } do
			if ProfileSchema.IsValidString(k) and ProfileSchema.IsValidString(v) and v ~= "" then
				profile.EquippedProsthetics[k] = v
			end
		end
	end
	profile.DailyRewards = ProfileSchema.SanitizeDailyRewards(tbl.DailyRewards)

	-- Additive Phase 2 Mission & Unlock fields (100% backward-compatible with legacy v1 saves)
	local completed: { [string]: boolean } = profile.CompletedMissions :: { [string]: boolean }
	if typeof(tbl.CompletedMissions) == "table" then
		for k, v in tbl.CompletedMissions :: { [any]: any } do
			if ProfileSchema.IsValidString(k) and v == true and GameConfig.Missions.Catalog[k] ~= nil then
				completed[k] = true
			end
		end
	end
	local ownedVeh: { [string]: boolean } = profile.OwnedVehicles :: { [string]: boolean }
	if typeof(tbl.OwnedVehicles) == "table" then
		for k, v in tbl.OwnedVehicles :: { [any]: any } do
			if ProfileSchema.IsValidString(k) and v == true and GameConfig.GarageVehicles.Catalog[k] ~= nil then
				ownedVeh[k] = true
			end
		end
	end
	ownedVeh.CitySedan = true

	local perks: { [string]: boolean } = profile.UnlockedPerks :: { [string]: boolean }
	copyBoolSet(tbl.UnlockedPerks, perks)

	if ProfileSchema.IsFinite(tbl.ArmorLevel) and tbl.ArmorLevel >= 0 then
		profile.ArmorLevel = math.clamp(math.floor(tbl.ArmorLevel), 0, 2)
	end
	if ProfileSchema.IsFinite(tbl.MissionProgress) and tbl.MissionProgress >= 0 then
		profile.MissionProgress = math.clamp(math.floor(tbl.MissionProgress), 0, 999)
	end

	-- Reconcile ActiveMissionId to first uncompleted mission if saved value is invalid or already done
	local savedActive = tbl.ActiveMissionId
	if ProfileSchema.IsValidString(savedActive) and GameConfig.Missions.Catalog[savedActive] ~= nil and not completed[savedActive] then
		profile.ActiveMissionId = savedActive
	else
		local nextId = ""
		for _, mid in GameConfig.Missions.Order do
			if not completed[mid] then
				nextId = mid
				break
			end
		end
		profile.ActiveMissionId = nextId
		if nextId == "" then
			profile.MissionProgress = 0
		end
	end

	-- Additive Retention fields (StreetRank, StreetXp, HqPlot, VehicleStyle, UnlockedTrophies, Incubator)
	if ProfileSchema.IsFinite(tbl.StreetXp) and tbl.StreetXp >= 0 then
		profile.StreetXp = math.floor(tbl.StreetXp)
	end
	local computedRank = 1
	for _, r in GameConfig.Retention.Ranks do
		if (profile.StreetXp or 0) >= r.MinXp then computedRank = r.Level end
	end
	if ProfileSchema.IsFinite(tbl.StreetRank) and tbl.StreetRank >= 1 then
		profile.StreetRank = math.max(computedRank, math.clamp(math.floor(tbl.StreetRank), 1, #GameConfig.Retention.Ranks))
	else
		profile.StreetRank = computedRank
	end
	profile.HqPlot = ProfileSchema.SanitizeHqPlot(tbl.HqPlot)
	profile.VehicleStyle = ProfileSchema.SanitizeVehicleStyle(tbl.VehicleStyle)
	profile.Incubator = ProfileSchema.SanitizeIncubator(tbl.Incubator)
	local trophies = profile.UnlockedTrophies :: { [string]: boolean }
	if typeof(tbl.UnlockedTrophies) == "table" then
		local tCatalog = GameConfig.Retention.Trophies.Catalog :: { [string]: any }
		for k, v in tbl.UnlockedTrophies :: { [any]: any } do
			if typeof(k) == "string" and v == true and tCatalog[k] then
				trophies[k] = true
			end
		end
	end

	profile.SchemaVersion = SCHEMA_VERSION
	return profile
end

return ProfileSchema
