--!strict
-- Server-authoritative Serum Mixer: validates 2–3 serum combos, mutates dummies, tracks Codex & milestones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[SerumMixerService] Missing ReplicatedStorage.Shared")
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10))

local AlchemyFolder = script.Parent :: Instance
local MixerStationBuilder = require(AlchemyFolder:WaitForChild("MixerStationBuilder", 10))
local MutationEffectsRunner = require(AlchemyFolder:WaitForChild("MutationEffectsRunner", 10))

export type SerumMixerDeps = {
	DummySpawner: { [string]: any }?, RagdollRig: { [string]: any }?, LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?, ProvocationService: { [string]: any }?, ProfileService: { [string]: any }?,
	StuntClipboard: { [string]: any }?, OnStuntEvent: ((Player?, string, { [string]: any }?) -> ())?,
}

local MIX_COOLDOWN_SEC = 0.8
local VALID_MODES: { [string]: boolean } = { NearestLab = true, SpawnLab = true, SpawnStreet = true }
local OFFICIAL_BY_ID: { [string]: Types.MutationRecipe } = {}
for _, r in AlchemyCatalog.Recipes do OFFICIAL_BY_ID[r.Id] = r end

local SerumMixerService = {}
local depsRef: SerumMixerDeps = {}
local initialized, spawnToggle = false, 0
local mixCooldowns: { [Player]: number } = {}
local localDiscovered: { [Player]: { [string]: boolean } } = {}

local function getPlayerDiscovered(player: Player): { [string]: boolean }
	local set = localDiscovered[player]
	if not set then set = {}; localDiscovered[player] = set end
	if depsRef.ProfileService and type(depsRef.ProfileService.GetProfile) == "function" then
		local prof = depsRef.ProfileService.GetProfile(player)
		if prof and type(prof.DiscoveredMutations) == "table" then
			for id, ok in prof.DiscoveredMutations do
				if ok == true and OFFICIAL_BY_ID[id] then set[id] = true end
			end
		end
	end
	return set
end

local function buildCodexPayload(player: Player): ({ string }, { number })
	local set = getPlayerDiscovered(player)
	local ids: { string }, milestones: { number } = {}, {}
	for _, r in AlchemyCatalog.Recipes do
		if set[r.Id] then table.insert(ids, r.Id) end
	end
	for _, m in AlchemyCatalog.Milestones do
		if #ids >= m.Count then table.insert(milestones, m.Count) end
	end
	return ids, milestones
end

local function validateIngredients(raw: unknown): { Types.SerumId }?
	if type(raw) ~= "table" then return nil end
	local seen: { [string]: boolean }, clean: { Types.SerumId } = {}, {}
	for _, item in raw :: { any } do
		if type(item) ~= "string" or not AlchemyCatalog.Serums[item :: Types.SerumId] then return nil end
		if not seen[item] then seen[item] = true; table.insert(clean, item :: Types.SerumId) end
	end
	if #clean < 2 or #clean > 3 then return nil end
	table.sort(clean)
	return clean
end

local function synthesizeBlendRecipe(ingredients: { Types.SerumId }): Types.MutationRecipe
	local has: { [string]: boolean }, names: { string } = {}, {}
	local rSum, gSum, bSum, pitchSum, scaleSum = 0, 0, 0, 0, 0
	for _, id in ingredients do
		has[id] = true
		local def = AlchemyCatalog.Serums[id]
		table.insert(names, def.Name)
		rSum += def.Color.R; gSum += def.Color.G; bSum += def.Color.B
		pitchSum += def.VoicePitch; scaleSum += def.Scale
	end
	local n = #ingredients
	local tag = if has.Fire and has.Helium then "BlimpPop"
		elseif has.Fire and has.Bouncy then "FireBounce"
		elseif has.Helium and has.Bouncy then "FloatBounce"
		elseif has.Fire and has.Cryo then "SteamBlast"
		elseif has.Aggressive then "HyperBrawl"
		elseif has.Magnet then "MagnetPull"
		elseif has.Fire then "FireAura"
		elseif has.Cryo then "FrostAura"
		elseif has.Bouncy then "SuperBounce"
		elseif has.Helium then "Float"
		else "CustomBlend"
	return {
		Id = "Blend_" .. table.concat(ingredients, "_"),
		Name = table.concat(names, "-") .. " Blend",
		Ingredients = ingredients,
		Hint = "Experimental custom mix",
		Color = Color3.new(math.clamp(rSum / n, 0, 1), math.clamp(gSum / n, 0, 1), math.clamp(bSum / n, 0, 1)),
		VoicePitch = if has.Helium then 1.85 elseif has.Giant and not has.Tiny then 0.62 elseif has.Tiny and not has.Giant then 1.58 else pitchSum / n,
		Scale = if has.Giant and has.Tiny then 1.0 elseif has.Giant then 1.75 elseif has.Tiny then 0.55 else scaleSum / n,
		RewardCash = 0,
		EffectTag = tag,
	}
end

local function spawnFreshDummy(zone: string, spawnCF: CFrame?): Model?
	if not depsRef.DummySpawner or type(depsRef.DummySpawner.SpawnDummy) ~= "function" then return nil end
	spawnToggle += 1
	return depsRef.DummySpawner.SpawnDummy(if spawnToggle % 2 == 1 then "Hothead" else "Coward", spawnCF, zone)
end

local function pickTargetDummy(player: Player, targetMode: string, explicitTarget: unknown): Model?
	if targetMode == "SpawnStreet" then
		local jitter = Vector3.new((math.random() - 0.5) * 4, 0, (math.random() - 0.5) * 3)
		return spawnFreshDummy("Street", CFrame.new(WorldAnchors.Alchemy.StreetUnleashPos + jitter))
	elseif targetMode == "SpawnLab" then
		return spawnFreshDummy("Lab", nil)
	end
	if typeof(explicitTarget) == "Instance" and explicitTarget:IsA("Model") and explicitTarget.Parent and explicitTarget:GetAttribute("IsDummy") == true then
		return explicitTarget
	end
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local refPos = if root and root:IsA("BasePart") and WorldAnchors.isInsideLab(root.Position)
		then root.Position
		else WorldAnchors.Alchemy.MixerStationPos
	local folder = workspace:FindFirstChild("Dummies")
	local best: Model?, bestDist = nil, math.huge
	if folder then
		for _, c in folder:GetChildren() do
			if c:IsA("Model") and c:GetAttribute("IsDummy") == true then
				local p = c.PrimaryPart or c:FindFirstChild("HumanoidRootPart")
				if p and p:IsA("BasePart") and (c:GetAttribute("Zone") == "Lab" or WorldAnchors.isInsideLab(p.Position)) then
					local d = (p.Position - refPos).Magnitude
					if d < bestDist then best, bestDist = c, d end
				end
			end
		end
	end
	return best or spawnFreshDummy("Lab", nil)
end

local function awardCash(player: Player, amount: number, reason: string)
	if amount > 0 and depsRef.StuntClipboard and type(depsRef.StuntClipboard.AwardCash) == "function" then
		depsRef.StuntClipboard.AwardCash(player, amount, reason)
	end
end

local function handleMixRequest(player: Player, rawIngredients: unknown, rawTargetMode: unknown, explicitTarget: unknown)
	local now = os.clock()
	if now - (mixCooldowns[player] or 0) < MIX_COOLDOWN_SEC then return end
	local ingredients = validateIngredients(rawIngredients)
	if not ingredients or type(rawTargetMode) ~= "string" or not VALID_MODES[rawTargetMode] then return end
	mixCooldowns[player] = now

	local official = AlchemyCatalog.ResolveRecipe(ingredients)
	local recipe = official or synthesizeBlendRecipe(ingredients)
	local target = pickTargetDummy(player, rawTargetMode, explicitTarget)
	if not target then return end

	MutationEffectsRunner.ApplyMutation(target, recipe, player)
	MixerStationBuilder.FlashVat(recipe.Color)

	local toastRemote = Remotes.get(Remotes.Names.ToastEvent)
	if official then
		local discovered = getPlayerDiscovered(player)
		if not discovered[official.Id] then
			discovered[official.Id] = true
			if depsRef.ProfileService and type(depsRef.ProfileService.UnlockMutation) == "function" then
				depsRef.ProfileService.UnlockMutation(player, official.Id)
			end
			awardCash(player, official.RewardCash, "Discovered " .. official.Name .. "!")
			local count = 0
			for _ in discovered do count += 1 end
			for _, m in AlchemyCatalog.Milestones do
				if count == m.Count then
					awardCash(player, m.RewardCash, m.Title)
					toastRemote:FireClient(player, string.format("CODEX MILESTONE: %s (%d/%d) +$%d!", m.Title, count, #AlchemyCatalog.Recipes, m.RewardCash), "Reward")
				end
			end
		else
			toastRemote:FireClient(player, "Injected " .. official.Name .. "!", "Info")
		end
		SerumMixerService.SyncPlayer(player, official.Id)
	else
		toastRemote:FireClient(player, "Experimental Blend: " .. recipe.Name .. "!", "Info")
		SerumMixerService.SyncPlayer(player, nil)
	end

	if depsRef.OnStuntEvent then
		depsRef.OnStuntEvent(player, "SerumMutated", { RecipeId = recipe.Id, TargetMode = rawTargetMode, Official = official ~= nil })
	end
end

function SerumMixerService.SyncPlayer(player: Player, recentId: string?)
	if not player.Parent then return end
	local discoveredIds, milestones = buildCodexPayload(player)
	Remotes.get(Remotes.Names.AlchemyCodexSync):FireClient(player, discoveredIds, #AlchemyCatalog.Recipes, recentId, milestones)
end

function SerumMixerService.OnPlayerAdded(player: Player)
	getPlayerDiscovered(player)
	SerumMixerService.SyncPlayer(player, nil)
end

function SerumMixerService.OnPlayerRemoving(player: Player)
	mixCooldowns[player] = nil
	localDiscovered[player] = nil
end

function SerumMixerService.Init(deps: SerumMixerDeps?)
	if deps then depsRef = deps end
	MutationEffectsRunner.Init({ RagdollRig = depsRef.RagdollRig, LimbDamage = depsRef.LimbDamage, NpcBrain = depsRef.NpcBrain, ProvocationService = depsRef.ProvocationService })
	if initialized then return end
	initialized = true
	local _, prompt = MixerStationBuilder.Build()
	prompt.Triggered:Connect(function(player: Player) SerumMixerService.SyncPlayer(player, nil) end)
	Remotes.get(Remotes.Names.RequestMixSerum).OnServerEvent:Connect(handleMixRequest)
end

return SerumMixerService
