--!strict
-- Server-authoritative Developer Product fulfillment with DataStore receipt idempotency (Slice 6).

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[DevProductService] Missing ReplicatedStorage.Shared")

local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))

export type DevProductDeps = {
	AwardCash: ((Player, number, string?, boolean?) -> ())?,
	UnlockToy: ((Player, string) -> ())?,
	SaveProfile: ((Player) -> boolean)?,
	TriggerServerBreach: ((Player) -> boolean)?,
	IsBreachActive: (() -> boolean)?,
	OnPurchaseAnalytics: ((Player, number, string) -> ())?,
}

local DevProductService = {}

local PRODUCTS: { [string]: MonetizationConfig.DevProductDef } = MonetizationConfig.DevProducts :: any
local PROMPT_COOLDOWN_SEC = 1.0

local initialized, inMemoryOnly = false, false
local receiptStore: DataStore? = nil
local deps: DevProductDeps = {}
local memoryReceipts: { [string]: boolean } = {}
local grantedCache: { [string]: boolean } = {}
local inFlight: { [string]: boolean } = {}
local promptCooldowns: { [Player]: number } = {}

local function sendToast(player: Player, message: string, accent: "Info" | "Reward" | "Alert")
	if player.Parent then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, message, accent) end
end

local function isStudioApiBlocked(err: any): boolean
	if not RunService:IsStudio() then return false end
	local msg = string.lower(tostring(err))
	return string.find(msg, "api services", 1, true) ~= nil
		or string.find(msg, "studio access", 1, true) ~= nil
		or string.find(msg, "502", 1, true) ~= nil
		or string.find(msg, "403", 1, true) ~= nil
end

local function claimMemoryReceipt(key: string): "Claimed" | "AlreadyGranted"
	if memoryReceipts[key] then
		grantedCache[key] = true
		return "AlreadyGranted"
	end
	memoryReceipts[key] = true
	grantedCache[key] = true
	return "Claimed"
end

local function claimReceipt(key: string): "Claimed" | "AlreadyGranted" | "Failed"
	if grantedCache[key] then return "AlreadyGranted" end
	if inMemoryOnly or not receiptStore then return claimMemoryReceipt(key) end

	local ds = receiptStore
	local alreadyGranted = false
	local ok, err = pcall(function()
		ds:UpdateAsync(key, function(oldVal: any): any
			if oldVal == true then alreadyGranted = true; return nil end
			return true
		end)
	end)
	if ok then
		grantedCache[key] = true
		return if alreadyGranted then "AlreadyGranted" else "Claimed"
	end
	if isStudioApiBlocked(err) then
		inMemoryOnly = true
		return claimMemoryReceipt(key)
	end
	return "Failed"
end

local function rollbackReceipt(key: string)
	grantedCache[key] = nil
	memoryReceipts[key] = nil
	if not inMemoryOnly and receiptStore then
		local ds = receiptStore
		pcall(function() ds:UpdateAsync(key, function(): any return false end) end)
	end
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	local product = MonetizationConfig.FindProductById(receiptInfo.ProductId)
	if not player or not product then return Enum.ProductPurchaseDecision.NotProcessedYet end

	local purchaseId = tostring(receiptInfo.PurchaseId)
	if inFlight[purchaseId] then return Enum.ProductPurchaseDecision.NotProcessedYet end
	inFlight[purchaseId] = true

	local key = "rcpt_" .. purchaseId
	if product.Kind == "ServerBreach" and deps.IsBreachActive and deps.IsBreachActive() then
		inFlight[purchaseId] = nil
		sendToast(player, "A Chaos Breach is already running! Your purchase will complete once it finishes.", "Info")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local claimState = claimReceipt(key)
	if claimState ~= "Claimed" then
		inFlight[purchaseId] = nil
		return if claimState == "AlreadyGranted"
			then Enum.ProductPurchaseDecision.PurchaseGranted
			else Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local decision = Enum.ProductPurchaseDecision.NotProcessedYet
	if product.Kind == "CashBundle" then
		local amount = product.CashAmount or 0
		if amount > 0 and deps.AwardCash then
			deps.AwardCash(player, amount, product.Name, true)
			if deps.SaveProfile then pcall(deps.SaveProfile, player) end
			if deps.OnPurchaseAnalytics then deps.OnPurchaseAnalytics(player, product.PriceRobux, product.Key) end
			decision = Enum.ProductPurchaseDecision.PurchaseGranted
		else
			rollbackReceipt(key)
		end
	elseif product.Kind == "StarterPack" then
		local amount = product.CashAmount or 0
		if amount > 0 and deps.AwardCash then
			deps.AwardCash(player, amount, product.Name, true)
		end
		if product.UnlockToyId and deps.UnlockToy then
			deps.UnlockToy(player, product.UnlockToyId)
		end
		if deps.SaveProfile then pcall(deps.SaveProfile, player) end
		if deps.OnPurchaseAnalytics then deps.OnPurchaseAnalytics(player, product.PriceRobux, product.Key) end
		sendToast(player, "Starter Pack unlocked! +$300 Cash & Mini Rocket ready.", "Reward")
		decision = Enum.ProductPurchaseDecision.PurchaseGranted
	elseif product.Kind == "ServerBreach" then
		local okTrig, res = false, false
		if deps.TriggerServerBreach then okTrig, res = pcall(deps.TriggerServerBreach, player) end
		if okTrig and res == true then
			sendToast(player, string.format("%s activated! City Chaos Breach incoming!", product.Name), "Reward")
			if deps.OnPurchaseAnalytics then deps.OnPurchaseAnalytics(player, product.PriceRobux, product.Key) end
			decision = Enum.ProductPurchaseDecision.PurchaseGranted
		else
			rollbackReceipt(key)
			sendToast(player, "A Chaos Breach is already running! Wait for it to finish.", "Info")
		end
	end

	inFlight[purchaseId] = nil
	return decision
end

function DevProductService.OnPlayerRemoving(player: Player)
	promptCooldowns[player] = nil
end

function DevProductService.Init(serviceDeps: DevProductDeps?)
	if initialized then return end
	initialized = true
	deps = serviceDeps or {}

	if RunService:IsStudio() and game.PlaceId == 0 then
		inMemoryOnly = true
	else
		local base: string = MonetizationConfig.ReceiptStoreName
		local storeName = if RunService:IsStudio() then base .. "_Studio" else base
		local ok, res = pcall(function() return DataStoreService:GetDataStore(storeName) end)
		if ok and res then receiptStore = res else inMemoryOnly = true end
	end

	MarketplaceService.ProcessReceipt = processReceipt

	Remotes.get(Remotes.Names.RequestPromptProduct).OnServerEvent:Connect(function(player: Player, productKey: any)
		local now = os.clock()
		if now - (promptCooldowns[player] or 0) < PROMPT_COOLDOWN_SEC then return end
		promptCooldowns[player] = now

		if typeof(productKey) ~= "string" then return end
		local def = PRODUCTS[productKey]
		if not def then return end

		if def.ProductId <= 0 then
			sendToast(player, string.format("%s (placeholder ID) — publish Dev Product in Creator Dashboard to enable purchases!", def.Name), "Info")
			return
		end
		if def.Kind == "ServerBreach" and deps.IsBreachActive and deps.IsBreachActive() then
			sendToast(player, "A Chaos Breach is already running! Wait for it to finish.", "Info")
			return
		end
		pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, def.ProductId)
	end)
end

return DevProductService
