--!strict
-- Phase D: Unified Silhouette Collection Book service (Weapons, Mutations, Vehicles, Trophies).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog", 10) :: ModuleScript)
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)

local CollectionBookService = {}
local profileServiceRef: any = nil
local initialized = false
local rateLimit: { [Player]: number } = {}

function CollectionBookService.BuildSnapshot(player: Player): Types.CollectionBookSnapshot
	local profile = if profileServiceRef then profileServiceRef.GetProfile(player) else nil
	local unlockedToys = if profile then profile.UnlockedToys else {}
	local discovered = if profile then profile.DiscoveredMutations else {}
	local ownedVeh = if profile and profile.OwnedVehicles then profile.OwnedVehicles else { CitySedan = true }
	local trophies = if profile and profile.UnlockedTrophies then profile.UnlockedTrophies else {}

	local entries: { Types.CollectionBookEntry } = {}
	local counts: { [string]: { Unlocked: number, Total: number } } = {
		Weapons = { Unlocked = 0, Total = 0 },
		Mutations = { Unlocked = 0, Total = 0 },
		Vehicles = { Unlocked = 0, Total = 0 },
		Trophies = { Unlocked = 0, Total = 0 },
	}
	local totalUnlocked, totalEntries = 0, 0

	local function push(entry: Types.CollectionBookEntry)
		table.insert(entries, entry)
		totalEntries += 1
		counts[entry.Category].Total += 1
		if entry.Unlocked then
			totalUnlocked += 1
			counts[entry.Category].Unlocked += 1
		end
	end

	-- 1. Weapons & Gadgets
	for _, toyId in GameConfig.Toys.Order do
		local def = (GameConfig.Toys.Catalog :: { [string]: any })[toyId]
		if def then
			local owned = def.Cost <= 0 or unlockedToys[toyId] == true
			local rarity: "Common" | "Rare" | "Mythic" = if def.Cost >= 500 then "Mythic" elseif def.Cost >= 150 then "Rare" else "Common"
			push({
				Id = toyId,
				Name = def.Name,
				Category = "Weapons",
				Unlocked = owned,
				Hint = if owned then "Owned in Arsenal [B]" else string.format("Buy in Arsenal ($%d) or roll in Crates", def.Cost),
				Rarity = rarity,
			})
		end
	end

	-- 2. Bio-Lab Mutations
	for _, recipe in AlchemyCatalog.Recipes do
		local found = discovered[recipe.Id] == true
		local rarity: "Common" | "Rare" | "Mythic" = if #recipe.Ingredients >= 3 then "Mythic" elseif recipe.RewardCash >= 120 then "Rare" else "Common"
		push({
			Id = recipe.Id,
			Name = recipe.Name,
			Category = "Mutations",
			Unlocked = found,
			Hint = if found then "Discovered in Bio-Lab" else (recipe.Hint or "Mix serums in Bio-Lab or 20h Incubator"),
			Rarity = rarity,
		})
	end

	-- 3. Garage Vehicles
	for _, vid in GameConfig.GarageVehicles.Order do
		local def = (GameConfig.GarageVehicles.Catalog :: { [string]: any })[vid]
		if def then
			local owned = ownedVeh[vid] == true
			local rarity: "Common" | "Rare" | "Mythic" = if vid == "SuperCar" or vid == "ArmoredSUV" then "Mythic" elseif vid == "Lowrider" then "Rare" else "Common"
			push({
				Id = vid,
				Name = def.Name,
				Category = "Vehicles",
				Unlocked = owned,
				Hint = if owned then "Unlocked in Personal Garage" else "Complete GTA City Missions to unlock",
				Rarity = rarity,
			})
		end
	end

	-- 4. Street Trophies
	for _, tid in GameConfig.Retention.Trophies.Order do
		local def = (GameConfig.Retention.Trophies.Catalog :: { [string]: any })[tid]
		if def then
			local owned = trophies[tid] == true
			push({
				Id = tid,
				Name = def.Name,
				Category = "Trophies",
				Unlocked = owned,
				Hint = def.Hint,
				Rarity = def.Rarity,
			})
		end
	end

	return {
		Entries = entries,
		TotalUnlocked = totalUnlocked,
		TotalEntries = totalEntries,
		CategoryCounts = counts,
	}
end

function CollectionBookService.SyncPlayer(player: Player)
	if not player.Parent then return end
	Remotes.get(Remotes.Names.CollectionBookSync):FireClient(player, CollectionBookService.BuildSnapshot(player))
end

function CollectionBookService.Init(profileService: any)
	if initialized then return end
	initialized = true
	profileServiceRef = profileService
	Remotes.get(Remotes.Names.RequestCollectionSync).OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (rateLimit[player] or 0) < 0.35 then return end
		rateLimit[player] = now
		CollectionBookService.SyncPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(p: Player) rateLimit[p] = nil end)
end

return CollectionBookService
