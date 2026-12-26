--!strict
-- Server-authoritative toy shop unlocks, escalating progression, 3D equip, and Supply Crates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[ProgressionAndCrates] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local DataFolder = script.Parent :: Instance
local SupplyCrateBuilder = require(DataFolder:WaitForChild("SupplyCrateBuilder", 10) :: ModuleScript)
local WeaponModelFactory = require(((DataFolder.Parent :: Instance):WaitForChild("Toys", 10) :: Instance):WaitForChild("WeaponModelFactory", 10) :: ModuleScript)

type ToyCatalogEntry = { Name: string, Category: string, Kind: string, Cost: number, Cooldown: number, Range: number }
type TrialState = { ToyId: string, ExpiresAt: number, Previous: string? }
export type NextUnlockInfo = { Id: string, Name: string, Cost: number, Cash: number, ProgressRatio: number }
export type PlayerToyState = { UnlockedToys: { string }, EquippedToy: string?, TrialToy: string?, TrialRemainingSec: number?, NextUnlock: NextUnlockInfo? }
export type ProgressionDeps = { ProfileService: any, StuntClipboard: any?, OnProfileChanged: ((Player) -> ())? }

local ProgressionAndCrates = {}

local CATALOG: { [string]: ToyCatalogEntry } = GameConfig.Toys.Catalog :: any
local TOY_ORDER: { string } = GameConfig.Toys.Order
local CRATE_INTERVAL_SEC, CRATE_TRIAL_SEC = GameConfig.Toys.CrateIntervalSec, GameConfig.Toys.CrateTrialSec
local CRATE_BONUS_CASH, CRATE_CLAIM_RANGE, STARTER_CRATE_DELAY, HIGH_TIER_COST = 120, 18, 45, 150

local STARTER_TOYS: { string } = {}
for _, id in TOY_ORDER do
	if CATALOG[id] and CATALOG[id].Cost <= 0 then table.insert(STARTER_TOYS, id) end
end

local deps: ProgressionDeps = { ProfileService = nil }
local initialized = false
local equippedByPlayer: { [Player]: string? } = {}
local trialsByPlayer: { [Player]: TrialState } = {}
local lastActionAt: { [Player]: number } = {}
local charConns: { [Player]: { RBXScriptConnection } } = {}

local function sendToast(player: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, msg, accent)
end
local function checkRate(player: Player, cooldown: number): boolean
	local now = os.clock()
	if now - (lastActionAt[player] or 0) < cooldown then return false end
	lastActionAt[player] = now; return true
end
local function ensureProfile(player: Player): Types.PlayerProfileV1?
	return if deps.ProfileService then (deps.ProfileService.GetProfile(player) or deps.ProfileService.LoadProfile(player)) else nil
end
local function isOwned(player: Player, toyId: string): boolean
	return (CATALOG[toyId] ~= nil and CATALOG[toyId].Cost <= 0) or (deps.ProfileService ~= nil and deps.ProfileService.IsToyUnlocked(player, toyId) == true)
end
local function getStuntState(player: Player): any
	return if deps.StuntClipboard and deps.StuntClipboard.GetPlayerState then deps.StuntClipboard.GetPlayerState(player) else nil
end
local function syncStuntCashToProfile(player: Player)
	local profile, sState = if deps.ProfileService then deps.ProfileService.GetProfile(player) else nil, getStuntState(player)
	if profile and sState and typeof(sState.Cash) == "number" and sState.Cash > profile.Cash then deps.ProfileService.SetCash(player, sState.Cash) end
end
local function getSyncedCash(player: Player): number
	local profile, sState = ensureProfile(player), getStuntState(player)
	local pCash = if profile then profile.Cash else 0
	return math.max(pCash, if sState and typeof(sState.Cash) == "number" then sState.Cash else pCash)
end
local function setSyncedCash(player: Player, amount: number)
	local clean = math.max(0, math.floor(amount))
	if deps.ProfileService then deps.ProfileService.SetCash(player, clean) end
	local sState = getStuntState(player)
	if sState then sState.Cash = clean; if deps.StuntClipboard and deps.StuntClipboard.SyncPlayer then deps.StuntClipboard.SyncPlayer(player) end end
end
local function notifyChanged(player: Player) if deps.OnProfileChanged then deps.OnProfileChanged(player) end end
local function equipVisual(player: Player, toyId: string?)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:IsA("VehicleSeat") and not (toyId and CATALOG[toyId] and CATALOG[toyId].Category == "Guns") then
		toyId = "Pistol9mm"
	end
	if toyId and toyId ~= "" then WeaponModelFactory.EquipModel(player, toyId) else WeaponModelFactory.ClearModel(player) end
end
local function getActiveTrial(player: Player): TrialState?
	local trial = trialsByPlayer[player]
	if not trial or os.clock() >= trial.ExpiresAt then return nil end
	return trial
end
local function computeNextUnlock(player: Player, cash: number): NextUnlockInfo?
	for _, id in TOY_ORDER do
		local e = CATALOG[id]
		if e and e.Cost > 0 and not isOwned(player, id) then
			return { Id = id, Name = e.Name, Cost = e.Cost, Cash = cash, ProgressRatio = math.clamp(cash / e.Cost, 0, 1) }
		end
	end
	return nil
end
local function pickTrialToy(player: Player): string?
	local highTier, anyLocked: { string } = {}, {}
	for _, id in TOY_ORDER do
		local e = CATALOG[id]
		if e and not isOwned(player, id) then table.insert(anyLocked, id); if e.Cost >= HIGH_TIER_COST then table.insert(highTier, id) end end
	end
	local pool = if #highTier > 0 then highTier else anyLocked
	return if #pool > 0 then pool[math.random(1, #pool)] else nil
end

local function grantTrial(player: Player, trialToy: string?, source: string)
	if trialToy then
		local entry = CATALOG[trialToy]
		local prior = trialsByPlayer[player]
		local previous = equippedByPlayer[player]
		if prior and previous == prior.ToyId then previous = prior.Previous end
		trialsByPlayer[player] = { ToyId = trialToy, ExpiresAt = os.clock() + CRATE_TRIAL_SEC, Previous = previous }
		equippedByPlayer[player] = trialToy; equipVisual(player, trialToy)
		sendToast(player, string.format("%s: %s (%ds Trial)!", source, entry.Name, CRATE_TRIAL_SEC), "Reward")
	else
		setSyncedCash(player, getSyncedCash(player) + CRATE_BONUS_CASH)
		sendToast(player, string.format("%s Bonus: +$%d Cash!", source, CRATE_BONUS_CASH), "Reward")
	end
	notifyChanged(player)
end

function ProgressionAndCrates.GrantGiftTrial(player: Player): boolean
	if getActiveTrial(player) then
		sendToast(player, "Finish your current trial, then claim your gift!", "Info")
		return false
	end
	local toy = pickTrialToy(player)
	grantTrial(player, if toy and CATALOG[toy].Cost >= HIGH_TIER_COST then toy else nil, "Session Gift")
	return true
end

local function findNearbyPartner(player: Player, origin: Vector3): Player?
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			local hrp = other.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") and (hrp.Position - origin).Magnitude <= 22 then
				return other
			end
		end
	end
	return nil
end

local function claimCrate(player: Player, crateId: string)
	local starter = player:GetAttribute("StarterCrateId") == crateId
	local isHeavyCoop, cratePos = SupplyCrateBuilder.GetCrateInfo(crateId)
	if not SupplyCrateBuilder.Consume(player, crateId, CRATE_CLAIM_RANGE) then return end
	ensureProfile(player)

	local partner = if isHeavyCoop and cratePos then findNearbyPartner(player, cratePos) else nil
	local roll = math.random(1, 100)
	local rarity: "Common" | "Rare" | "Mythic" = if roll <= 5 then "Mythic" elseif roll <= 30 then "Rare" else "Common"
	if partner and rarity == "Common" then rarity = "Rare" end

	local trialToy = if starter and not isOwned(player, "GravityGun") then "GravityGun" else pickTrialToy(player)
	if starter then player:SetAttribute("StarterCrateId", nil) end

	local sourceLabel = if isHeavyCoop then (if partner then "2P TITAN CO-OP CRATE" else "TITAN CRATE") else "SUPPLY CRATE"
	local cashBonus = if rarity == "Mythic" then 360 elseif rarity == "Rare" then 200 else CRATE_BONUS_CASH
	if partner then cashBonus = math.floor(cashBonus * 1.5) end

	local rewardTitle = if trialToy and CATALOG[trialToy] then CATALOG[trialToy].Name .. " Trial" else string.format("+$%d Jackpot", cashBonus)
	local rewardSub = if trialToy then string.format("%ds Trial + $%d Bonus!", CRATE_TRIAL_SEC, math.floor(cashBonus * 0.5)) else "Instant Cash Drop!"

	local reelLabels = { "$120 Cash", "Gravity Gun", "RPG Launcher", "$200 Rare Stack", "Black Hole Cannon", "$360 Mythic Drop", rewardTitle }
	Remotes.get(Remotes.Names.CrateRevealEvent):FireClient(player, {
		Source = sourceLabel,
		Rarity = rarity,
		RewardTitle = rewardTitle,
		RewardSubtitle = rewardSub,
		ReelLabels = reelLabels,
		WinningIndex = #reelLabels,
	})

	grantTrial(player, trialToy, sourceLabel)
	if trialToy then
		setSyncedCash(player, getSyncedCash(player) + math.floor(cashBonus * 0.5))
	elseif cashBonus > CRATE_BONUS_CASH then
		setSyncedCash(player, getSyncedCash(player) + (cashBonus - CRATE_BONUS_CASH))
	end
	if deps.ProfileService and type(deps.ProfileService.AddStreetXp) == "function" then
		deps.ProfileService.AddStreetXp(player, if rarity == "Mythic" then 35 elseif rarity == "Rare" then 20 else 12)
	end

	if partner then
		setSyncedCash(partner, getSyncedCash(partner) + cashBonus)
		sendToast(partner, string.format("CO-OP TITAN CRATE w/ %s: +$%d!", player.DisplayName, cashBonus), "Reward")
		if deps.ProfileService and type(deps.ProfileService.UnlockTrophy) == "function" then
			deps.ProfileService.UnlockTrophy(player, "CoopTitanSlayer")
			deps.ProfileService.UnlockTrophy(partner, "CoopTitanSlayer")
		end
	end
	notifyChanged(player)
end

local function onRequestBuyToy(player: Player, toyId: unknown)
	if not checkRate(player, 0.25) or typeof(toyId) ~= "string" then return end
	local entry = CATALOG[toyId]
	if not entry or not ensureProfile(player) then return end
	if isOwned(player, toyId) then
		equippedByPlayer[player] = toyId; equipVisual(player, toyId)
		sendToast(player, entry.Name .. " is already unlocked!", "Info"); notifyChanged(player); return
	end
	local cash = getSyncedCash(player)
	if cash < entry.Cost then sendToast(player, string.format("Need $%d for %s!", entry.Cost, entry.Name), "Alert"); return end
	setSyncedCash(player, cash - entry.Cost)
	deps.ProfileService.UnlockToy(player, toyId)
	local trial = trialsByPlayer[player]
	if trial and trial.ToyId == toyId then trialsByPlayer[player] = nil end
	equippedByPlayer[player] = toyId; equipVisual(player, toyId)
	require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 6, "FirstWeaponUnlocked")
	local advanced = require(script.Parent.StarterOnboardingService).NotifyEvent(player, "UnlockWeapon", entry.Cost)
	if not advanced then sendToast(player, "Unlocked & Equipped " .. entry.Name .. "!", "Reward") end
	notifyChanged(player)
end

local function onRequestEquipToy(player: Player, toyId: unknown)
	if not checkRate(player, 0.12) then return end
	if toyId == nil or toyId == "" then equippedByPlayer[player] = nil; equipVisual(player, nil); notifyChanged(player); return end
	if typeof(toyId) ~= "string" or not CATALOG[toyId] then return end
	if not ProgressionAndCrates.CanUseToy(player, toyId) then sendToast(player, "Unlock this weapon first!", "Alert"); return end
	equippedByPlayer[player] = toyId; equipVisual(player, toyId)
	notifyChanged(player)
end

function ProgressionAndCrates.AwardCash(player: Player, amount: number, worldPos: Vector3?, label: string?)
	local clean = math.floor(amount)
	if not player.Parent or clean <= 0 then return end
	setSyncedCash(player, getSyncedCash(player) + clean)
	require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 3, "FirstCashEarned")
	if worldPos then Remotes.get(Remotes.Names.CashBurstEvent):FireAllClients(worldPos, clean, label) end
	notifyChanged(player)
end

function ProgressionAndCrates.SpawnSupplyCrate(): Model?
	if SupplyCrateBuilder.GetActiveCount() >= GameConfig.Limits.MaxSupplyCrates then return nil end
	return SupplyCrateBuilder.Spawn(claimCrate)
end

function ProgressionAndCrates.CanUseToy(player: Player, toyId: string): boolean
	if isOwned(player, toyId) then return true end
	local trial = getActiveTrial(player)
	return trial ~= nil and trial.ToyId == toyId
end

function ProgressionAndCrates.GetPlayerToyState(player: Player): PlayerToyState
	local seen: { [string]: boolean }, unlocked: { string } = {}, {}
	local rawList: { string } = if deps.ProfileService then deps.ProfileService.GetUnlockedToyList(player) else {}
	for _, id in STARTER_TOYS do seen[id] = true; table.insert(unlocked, id) end
	for _, id in rawList do if not seen[id] then seen[id] = true; table.insert(unlocked, id) end end
	local trial = getActiveTrial(player)
	return {
		UnlockedToys = unlocked, EquippedToy = equippedByPlayer[player],
		TrialToy = if trial then trial.ToyId else nil,
		TrialRemainingSec = if trial then math.max(1, math.ceil(trial.ExpiresAt - os.clock())) else nil,
		NextUnlock = computeNextUnlock(player, getSyncedCash(player)),
	}
end

function ProgressionAndCrates.OnPlayerAdded(player: Player)
	local profile = ensureProfile(player)
	if player:GetAttribute("CityNewVisitor") and not player:GetAttribute("StarterDropQueued") then
		player:SetAttribute("StarterDropQueued",true)
		task.spawn(function()
			while player.Parent and not player:GetAttribute("CityMode") do task.wait(0.25) end
			if not player.Parent then return end
			-- One drop per visitor. Fast buyers get to experiment on the way to Burger Blitz.
			local deadline = os.clock() + STARTER_CRATE_DELAY
			while player.Parent and os.clock() < deadline do
				if (player:GetAttribute("CityIntroStep") or 0) >= 3 then break end
				task.wait(0.25)
			end
			require(script.Parent.StarterDrop)(player, SupplyCrateBuilder, claimCrate)
		end)
	end
	if deps.ProfileService then
		for _, id in STARTER_TOYS do
			if not deps.ProfileService.IsToyUnlocked(player, id) then deps.ProfileService.UnlockToy(player, id) end
		end
	end
	if not equippedByPlayer[player] then equippedByPlayer[player] = "TetherRope" end
	local sState = getStuntState(player)
	if profile and sState and typeof(sState.Cash) == "number" and profile.Cash > sState.Cash then
		sState.Cash = profile.Cash
		if deps.StuntClipboard and deps.StuntClipboard.SyncPlayer then deps.StuntClipboard.SyncPlayer(player) end
	end
	if charConns[player] then for _, c in charConns[player] do c:Disconnect() end end
	local function restoreSelection(character: Model)
		local hum = character:WaitForChild("Humanoid", 8)
		if not hum or not hum:IsA("Humanoid") then return end
		local limb = if hum.RigType == Enum.HumanoidRigType.R15 then "RightHand" else "Right Arm"
		if not character:WaitForChild(limb, 8) or player.Character ~= character or not charConns[player] or hum.Health <= 0 then return end
		hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
			if player.Character == character and hum.Health > 0 then equipVisual(player, equippedByPlayer[player]) end
		end)
		equipVisual(player, equippedByPlayer[player])
		notifyChanged(player)
	end
	charConns[player] = {
		player.CharacterAdded:Connect(restoreSelection),
		player.CharacterRemoving:Connect(function() WeaponModelFactory.ClearModel(player) end),
	}
	if player.Character then task.defer(restoreSelection, player.Character) end
	notifyChanged(player)
end

function ProgressionAndCrates.OnPlayerRemoving(player: Player)
	syncStuntCashToProfile(player); WeaponModelFactory.ClearModel(player)
	if charConns[player] then for _, c in charConns[player] do c:Disconnect() end; charConns[player] = nil end
	equippedByPlayer[player] = nil; trialsByPlayer[player] = nil; lastActionAt[player] = nil
end

function ProgressionAndCrates.Init(serviceDeps: ProgressionDeps)
	if initialized then return end
	initialized = true; deps = serviceDeps
	SupplyCrateBuilder.InitFolder()
	Remotes.get(Remotes.Names.RequestBuyToy).OnServerEvent:Connect(onRequestBuyToy)
	Remotes.get(Remotes.Names.RequestEquipToy).OnServerEvent:Connect(onRequestEquipToy)
	Remotes.get(Remotes.Names.RequestClaimCrate).OnServerEvent:Connect(function(p: Player, id: unknown)
		if checkRate(p, 0.25) and typeof(id) == "string" then claimCrate(p, id) end
	end)

	task.spawn(function() while true do task.wait(CRATE_INTERVAL_SEC); ProgressionAndCrates.SpawnSupplyCrate() end end)
	task.spawn(function()
		local syncTick = 0
		while true do
			task.wait(1); syncTick += 1
			local now = os.clock()
			for player, trial in trialsByPlayer do
				if now >= trial.ExpiresAt then
					trialsByPlayer[player] = nil
					if equippedByPlayer[player] == trial.ToyId and not ProgressionAndCrates.CanUseToy(player, trial.ToyId) then
						local prior = trial.Previous
						equippedByPlayer[player] = if prior and isOwned(player,prior) then prior else "TetherRope"
						equipVisual(player,equippedByPlayer[player])
					end
					if player.Parent then sendToast(player, "Toy trial ended!", "Info"); notifyChanged(player) end
				end
			end
			if syncTick % 5 == 0 then for _, p in Players:GetPlayers() do syncStuntCashToProfile(p) end end
		end
	end)
end

return ProgressionAndCrates
