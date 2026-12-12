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

	profile.SchemaVersion = SCHEMA_VERSION
	return profile
end

return ProfileSchema
