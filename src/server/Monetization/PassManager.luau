--!strict
-- Ethical Game Pass ownership cache, purchase prompts, and server perk helpers (Slice 6).

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[PassManager] Missing ReplicatedStorage.Shared")

local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))

export type PassDeps = {
	OnPassGranted: ((Player, string) -> ())?,
	UnlockAllToys: ((Player) -> ())?,
	OnPurchaseAnalytics: ((Player, number, string) -> ())?,
	OnFirstPurchase: ((Player, number, string) -> ())?,
}

local PassManager = {}

local PASS_ORDER: { string } = MonetizationConfig.PassOrder
local PASSES: { [string]: MonetizationConfig.GamePassDef } = MonetizationConfig.Passes :: any
local BASE_BUDGET: number = GameConfig.Limits.MaxContraptionParts
local EXTRA_BUDGET_BONUS: number = MonetizationConfig.ExtraContraptionBudgetBonus
local VIP_MULTIPLIER: number = MonetizationConfig.VipCashMultiplier
local PROMPT_COOLDOWN_SEC, SYNC_COOLDOWN_SEC = 1.0, 0.5

local initialized = false
local deps: PassDeps = {}
local ownershipCache: { [number]: { [string]: boolean } } = {}
local promptCooldowns: { [Player]: number } = {}
local syncCooldowns: { [Player]: number } = {}

local function sendToast(player: Player, message: string, accent: "Info" | "Reward" | "Alert")
	if player.Parent then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, message, accent) end
end

local function ensureUserCache(userId: number): { [string]: boolean }
	local cache = ownershipCache[userId]
	if not cache then
		cache = {}
		ownershipCache[userId] = cache
	end
	return cache
end

local function resolvePassOwnership(userId: number, passKey: string): boolean
	local cache = ensureUserCache(userId)
	if cache[passKey] ~= nil then return cache[passKey] end

	local def = PASSES[passKey]
	if not def or def.PassId <= 0 then
		cache[passKey] = false
		return false
	end

	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, def.PassId)
	local owned = ok and owns == true
	cache[passKey] = owned
	return owned
end

function PassManager.OwnsPass(player: Player, passKey: string): boolean
	if typeof(passKey) ~= "string" or not PASSES[passKey] then return false end
	return resolvePassOwnership(player.UserId, passKey)
end

function PassManager.GetCashMultiplier(player: Player): number
	return if PassManager.OwnsPass(player, "VipLab2x") then VIP_MULTIPLIER else 1
end

function PassManager.GetContraptionBudget(player: Player): number
	return if PassManager.OwnsPass(player, "ExtraBudget") then BASE_BUDGET + EXTRA_BUDGET_BONUS else BASE_BUDGET
end

function PassManager.HasDirectorPowers(player: Player): boolean
	return PassManager.OwnsPass(player, "DirectorPowers")
end

function PassManager.GetSnapshot(player: Player): Types.MonetizationSnapshot
	local ownedMap: { [string]: boolean } = {}
	for _, passKey in PASS_ORDER do
		ownedMap[passKey] = PassManager.OwnsPass(player, passKey)
	end
	return {
		OwnedPasses = ownedMap,
		CashMultiplier = PassManager.GetCashMultiplier(player),
		ContraptionBudget = PassManager.GetContraptionBudget(player),
		DirectorPowers = PassManager.HasDirectorPowers(player),
	}
end

function PassManager.SyncPlayer(player: Player)
	if not player.Parent then return end
	Remotes.get(Remotes.Names.MonetizationStateSync):FireClient(player, PassManager.GetSnapshot(player))
end

function PassManager.OnPlayerAdded(player: Player)
	local userId = player.UserId
	ensureUserCache(userId)
	for _, passKey in PASS_ORDER do
		resolvePassOwnership(userId, passKey)
		if not player.Parent then return end
	end
	if PassManager.OwnsPass(player, "ChaosArsenal") and deps.UnlockAllToys then
		deps.UnlockAllToys(player)
	end
	PassManager.SyncPlayer(player)
end

function PassManager.OnPlayerRemoving(player: Player)
	ownershipCache[player.UserId] = nil
	promptCooldowns[player] = nil
	syncCooldowns[player] = nil
end

local function handlePassPurchased(player: Player, passId: number, wasPurchased: boolean)
	if not wasPurchased or not player.Parent then return end
	local def = MonetizationConfig.FindPassById(passId)
	if not def then return end

	ensureUserCache(player.UserId)[def.Key] = true
	if def.Key == "ChaosArsenal" and deps.UnlockAllToys then deps.UnlockAllToys(player) end
	if deps.OnPassGranted then deps.OnPassGranted(player, def.Key) end

	PassManager.SyncPlayer(player)
	sendToast(player, string.format("Unlocked %s! Perks are now active!", def.Name), "Reward")

	if deps.OnPurchaseAnalytics then
		deps.OnPurchaseAnalytics(player, def.PriceRobux, def.Key)
	elseif deps.OnFirstPurchase then
		deps.OnFirstPurchase(player, def.PriceRobux, def.Key)
	end
end

function PassManager.Init(serviceDeps: PassDeps?)
	if initialized then return end
	initialized = true
	deps = serviceDeps or {}

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(handlePassPurchased)

	Remotes.get(Remotes.Names.RequestPromptPass).OnServerEvent:Connect(function(player: Player, passKey: any)
		local now = os.clock()
		if now - (promptCooldowns[player] or 0) < PROMPT_COOLDOWN_SEC then return end
		promptCooldowns[player] = now

		if typeof(passKey) ~= "string" then return end
		local def = PASSES[passKey]
		if not def then return end

		if PassManager.OwnsPass(player, passKey) then
			sendToast(player, string.format("You already own %s!", def.Name), "Info")
			PassManager.SyncPlayer(player)
			return
		end
		if def.PassId <= 0 then
			sendToast(player, string.format("%s (placeholder ID) — publish Pass in Creator Dashboard to enable purchases!", def.Name), "Info")
			return
		end
		pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, def.PassId)
	end)

	Remotes.get(Remotes.Names.RequestMonetizationSync).OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (syncCooldowns[player] or 0) < SYNC_COOLDOWN_SEC then return end
		syncCooldowns[player] = now
		PassManager.SyncPlayer(player)
	end)
end

return PassManager
