--!strict
-- Versioned v1 DataStore profile service with graceful Studio in-memory fallback.
-- Uses UpdateAsync, RTBF-safe keys (player_<UserId>), periodic autosave, and BindToClose flush.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[ProfileService] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Types = require(Shared:WaitForChild("Types", 10))
local DataFolder = script.Parent :: Instance
local ProfileSchema = require(DataFolder:WaitForChild("ProfileSchema", 10))

local ProfileService = {}

local TOY_ORDER: { string } = GameConfig.Toys.Order
local AUTOSAVE_SEC: number = GameConfig.DataStore.AutosaveIntervalSec
local MAX_RETRIES = 3

local initialized, inMemoryOnly, isShuttingDown = false, false, false
local dataStore: DataStore? = nil
local profiles: { [Player]: Types.PlayerProfileV1 } = {}
local dirtyFlags: { [Player]: boolean } = {}
local savingFlags: { [Player]: boolean } = {}
local memoryStore: { [string]: Types.PlayerProfileV1 } = {}

local function getKey(player: Player): string
	return "player_" .. tostring(player.UserId)
end

local function isStudioApiBlocked(err: any): boolean
	if not RunService:IsStudio() then return false end
	local msg = string.lower(tostring(err))
	return string.find(msg, "api services", 1, true) ~= nil
		or string.find(msg, "studio access", 1, true) ~= nil
		or string.find(msg, "502", 1, true) ~= nil
		or string.find(msg, "403", 1, true) ~= nil
end

function ProfileService.Init()
	if initialized then return end
	initialized = true
	if RunService:IsStudio() and game.PlaceId == 0 then
		inMemoryOnly = true
	else
		local base: string = GameConfig.DataStore.StoreName
		local storeName = if RunService:IsStudio() then base .. "_Studio" else base
		local ok, res = pcall(function() return DataStoreService:GetDataStore(storeName) end)
		if ok and res then dataStore = res else inMemoryOnly = true end
	end

	task.spawn(function()
		while not isShuttingDown do
			task.wait(AUTOSAVE_SEC)
			if isShuttingDown then break end
			for _, player in Players:GetPlayers() do
				if dirtyFlags[player] and profiles[player] then ProfileService.SaveProfile(player) end
			end
		end
	end)

	game:BindToClose(function()
		isShuttingDown = true
		if inMemoryOnly or not dataStore then return end
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function() ProfileService.SaveProfile(player); pending -= 1 end)
		end
		local deadline = os.clock() + 8
		while pending > 0 and os.clock() < deadline do task.wait(0.1) end
	end)
end

function ProfileService.LoadProfile(player: Player): Types.PlayerProfileV1
	if profiles[player] then return profiles[player] end
	local key = getKey(player)
	local loadedRaw: any = nil
	local readOK = inMemoryOnly or not dataStore
	if inMemoryOnly or not dataStore then
		loadedRaw = memoryStore[key]
	else
		local ds = dataStore
		for attempt = 1, 2 do
			local ok, res = pcall(function() return ds:GetAsync(key) end)
			if ok then loadedRaw = res; readOK = true; break end
			if isStudioApiBlocked(res) then inMemoryOnly = true; loadedRaw = memoryStore[key]; readOK = true; break end
			if attempt < 2 then task.wait(0.5) end
		end
	end
	if profiles[player] then return profiles[player] end
	local profile = ProfileSchema.Reconcile(loadedRaw)
	if player.Parent then player:SetAttribute("CityNewVisitor", readOK and loadedRaw == nil) end
	if player.Parent then profiles[player] = profile; dirtyFlags[player] = false end
	return profile
end

function ProfileService.GetProfile(player: Player): Types.PlayerProfileV1?
	return profiles[player]
end

function ProfileService.SaveProfile(player: Player): boolean
	local profile = profiles[player]
	if not profile or savingFlags[player] then return false end
	savingFlags[player] = true
	local key = getKey(player)
	local snapshot = ProfileSchema.Reconcile(profile)

	if inMemoryOnly or not dataStore then
		memoryStore[key] = snapshot; dirtyFlags[player] = false; savingFlags[player] = nil
		return true
	end

	local ds, saved = dataStore, false
	for attempt = 1, MAX_RETRIES do
		if not isShuttingDown then
			local okB, budget = pcall(function()
				return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
			end)
			if okB and typeof(budget) == "number" and budget < 1 then task.wait(1) end
		end
		local ok, err = pcall(function()
			ds:UpdateAsync(key, function(_oldData: any): any return snapshot end)
		end)
		if ok then saved = true; dirtyFlags[player] = false; break end
		if isStudioApiBlocked(err) then
			inMemoryOnly = true; memoryStore[key] = snapshot; dirtyFlags[player] = false; saved = true; break
		end
		if attempt < MAX_RETRIES and not isShuttingDown then task.wait(0.5 * attempt) end
	end
	savingFlags[player] = nil
	return saved
end

function ProfileService.OnPlayerRemoving(player: Player)
	if profiles[player] then ProfileService.SaveProfile(player) end
	profiles[player] = nil; dirtyFlags[player] = nil; savingFlags[player] = nil
end

function ProfileService.SetCash(player: Player, amount: number)
	local p = profiles[player]
	if p and ProfileSchema.IsFinite(amount) then p.Cash = math.max(0, math.floor(amount)); dirtyFlags[player] = true end
end

function ProfileService.AddCash(player: Player, delta: number): number
	local p = profiles[player]
	if not p then return 0 end
	if ProfileSchema.IsFinite(delta) then
		local previous = p.Cash
		p.Cash = math.max(0, math.floor(p.Cash + delta))
		dirtyFlags[player] = true
		if p.Cash > previous then require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 3, "FirstCashEarned") end
	end
	return p.Cash
end

function ProfileService.AddXp(player: Player, delta: number): number
	local p = profiles[player]
	if not p then return 0 end
	if ProfileSchema.IsFinite(delta) and delta > 0 then
		p.Xp = math.max(0, math.floor(p.Xp + delta))
		dirtyFlags[player] = true
	end
	return p.Xp
end

function ProfileService.UnlockPerk(player: Player, perkKey: string): boolean
	local p = profiles[player]
	if not p or not ProfileSchema.IsValidString(perkKey) or perkKey == "" then return false end
	local perks = p.UnlockedPerks or {}
	p.UnlockedPerks = perks
	if perks[perkKey] then return false end
	perks[perkKey] = true
	dirtyFlags[player] = true
	return true
end

function ProfileService.UnlockToy(player: Player, toyId: string)
	local p = profiles[player]
	if p and ProfileSchema.IsValidString(toyId) and toyId ~= "" and not p.UnlockedToys[toyId] then p.UnlockedToys[toyId] = true; dirtyFlags[player] = true end
end

function ProfileService.IsToyUnlocked(player: Player, toyId: string): boolean
	local p = profiles[player]
	return p ~= nil and p.UnlockedToys[toyId] == true
end

function ProfileService.GetUnlockedToyList(player: Player): { string }
	local p = profiles[player]
	if not p then return { "TetherRope", "Balloon" } end
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, toyId in TOY_ORDER do
		if p.UnlockedToys[toyId] then table.insert(list, toyId); seen[toyId] = true end
	end
	for toyId, unlocked in p.UnlockedToys do
		if unlocked and not seen[toyId] then table.insert(list, toyId) end
	end
	return list
end

function ProfileService.GetSavedPresets(player: Player): { any }
	local p = profiles[player]
	return if p then p.SavedPresets else {}
end

function ProfileService.SetSavedPresets(player: Player, presets: { any })
	local p = profiles[player]
	if not p or typeof(presets) ~= "table" then return end
	local clean = ProfileSchema.SanitizeValue(presets, 1)
	if typeof(clean) == "table" then p.SavedPresets = clean :: { any }; dirtyFlags[player] = true end
end

function ProfileService.UnlockMutation(player: Player, id: string)
	local p = profiles[player]
	if p and ProfileSchema.IsValidString(id) and id ~= "" and not p.DiscoveredMutations[id] then
		p.DiscoveredMutations[id] = true; dirtyFlags[player] = true
	end
end

function ProfileService.SetProsthetic(player: Player, slot: string, id: string?)
	local p = profiles[player]
	if not p or not ProfileSchema.IsValidString(slot) or slot == "" then return end
	if id == nil or id == "" then p.EquippedProsthetics[slot] = nil
	elseif ProfileSchema.IsValidString(id) then p.EquippedProsthetics[slot] = id else return end
	dirtyFlags[player] = true
end

function ProfileService.GetDailyRewards(player: Player): Types.DailyRewardData
	local p = profiles[player]
	return ProfileSchema.SanitizeDailyRewards(if p then p.DailyRewards else nil)
end

function ProfileService.SetDailyRewards(player: Player, data: Types.DailyRewardData)
	local p = profiles[player]
	if not p or typeof(data) ~= "table" then return end
	p.DailyRewards = ProfileSchema.SanitizeDailyRewards(data)
	dirtyFlags[player] = true
end

function ProfileService.GetStreetRankInfo(player: Player): (number, string, number, number)
	local p = profiles[player]
	local xp = if p and typeof(p.StreetXp) == "number" then p.StreetXp else 0
	local ranks = GameConfig.Retention.Ranks
	local cur = ranks[1]
	local nextXp = ranks[2].MinXp
	for i, r in ranks do
		if xp >= r.MinXp then
			cur = r
			nextXp = if ranks[i + 1] then ranks[i + 1].MinXp else r.MinXp
		end
	end
	return cur.Level, cur.Title, xp, nextXp
end

function ProfileService.AddStreetXp(player: Player, delta: number): (number, boolean, string, string)
	local p = profiles[player]
	if not p or not ProfileSchema.IsFinite(delta) or delta <= 0 then
		local lvl, title = ProfileService.GetStreetRankInfo(player)
		return lvl, false, title, ""
	end
	local prevRank = p.StreetRank or 1
	p.StreetXp = math.floor((p.StreetXp or 0) + delta)
	local ranks = GameConfig.Retention.Ranks
	local newEntry = ranks[1]
	for _, r in ranks do
		if (p.StreetXp :: number) >= r.MinXp then newEntry = r end
	end
	p.StreetRank = math.max(prevRank, newEntry.Level)
	dirtyFlags[player] = true
	player:SetAttribute("StreetRank", p.StreetRank)
	player:SetAttribute("StreetXp", p.StreetXp)
	player:SetAttribute("StreetRankTitle", newEntry.Title)
	local rankedUp = (p.StreetRank :: number) > prevRank
	return p.StreetRank :: number, rankedUp, newEntry.Title, newEntry.Unlock
end

function ProfileService.UnlockTrophy(player: Player, trophyId: string): boolean
	local p = profiles[player]
	local tCatalog = GameConfig.Retention.Trophies.Catalog :: { [string]: any }
	if not p or not tCatalog[trophyId] then return false end
	local set = p.UnlockedTrophies or {}
	p.UnlockedTrophies = set
	if set[trophyId] then return false end
	set[trophyId] = true
	dirtyFlags[player] = true
	return true
end

function ProfileService.GetHqPlot(player: Player): Types.HqPlotData
	local p = profiles[player]
	return ProfileSchema.SanitizeHqPlot(if p then p.HqPlot else nil)
end

function ProfileService.SetHqPlot(player: Player, data: Types.HqPlotData)
	local p = profiles[player]
	if not p then return end
	p.HqPlot = ProfileSchema.SanitizeHqPlot(data)
	dirtyFlags[player] = true
end

function ProfileService.GetVehicleStyle(player: Player): Types.VehicleStyleData
	local p = profiles[player]
	return ProfileSchema.SanitizeVehicleStyle(if p then p.VehicleStyle else nil)
end

function ProfileService.SetVehicleStyle(player: Player, style: Types.VehicleStyleData)
	local p = profiles[player]
	if not p then return end
	p.VehicleStyle = ProfileSchema.SanitizeVehicleStyle(style)
	dirtyFlags[player] = true
end

function ProfileService.GetIncubator(player: Player): Types.IncubatorData
	local p = profiles[player]
	return ProfileSchema.SanitizeIncubator(if p then p.Incubator else nil)
end

function ProfileService.SetIncubator(player: Player, data: Types.IncubatorData)
	local p = profiles[player]
	if not p then return end
	p.Incubator = ProfileSchema.SanitizeIncubator(data)
	dirtyFlags[player] = true
end

return ProfileService
