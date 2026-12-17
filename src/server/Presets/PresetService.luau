--!strict
-- Server-authoritative contraption preset persistence (Slots 1-5) and TrapStateSync broadcasting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[PresetService] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))

local PresetsFolder = script.Parent :: Instance
local StarterBlueprints = require(PresetsFolder:WaitForChild("StarterBlueprints", 10))
local PresetValidator = require(PresetsFolder:WaitForChild("PresetValidator", 10))

export type PresetDeps = {
	ProfileService: any,
	ContraptionService: any,
	OnStuntEvent: ((Player?, string, any?) -> ())?,
}

local PresetService = {}

local MAX_SLOTS: number = GameConfig.Limits.MaxPresetSlots
local MAX_PARTS: number = GameConfig.Limits.MaxContraptionParts
local RATE_LIMIT_SEC = 0.8

local deps: PresetDeps = { ProfileService = nil, ContraptionService = nil }
local initialized = false
local presetsByPlayer: { [Player]: { [number]: Types.ContraptionPreset } } = {}
local lastActionAt: { [Player]: number } = {}

local function sendToast(player: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, msg, accent)
end

local function checkRate(player: Player): boolean
	local now = os.clock()
	if now - (lastActionAt[player] or 0) < RATE_LIMIT_SEC then return false end
	lastActionAt[player] = now
	return true
end

local function serializeSlots(slots: { [number]: Types.ContraptionPreset }): { Types.ContraptionPreset }
	local out: { Types.ContraptionPreset } = {}
	for slot = 1, MAX_SLOTS do
		local preset = slots[slot]
		if preset then table.insert(out, StarterBlueprints.ClonePreset(preset)) end
	end
	return out
end

local function persistSlots(player: Player, slots: { [number]: Types.ContraptionPreset })
	if deps.ProfileService and deps.ProfileService.SetSavedPresets then
		deps.ProfileService.SetSavedPresets(player, serializeSlots(slots))
	end
end

local function ensurePlayerSlots(player: Player): { [number]: Types.ContraptionPreset }
	local cached = presetsByPlayer[player]
	if cached then return cached end
	local slots: { [number]: Types.ContraptionPreset } = {}
	local ps = deps.ProfileService
	if ps then
		if ps.GetProfile and ps.LoadProfile and not ps.GetProfile(player) then ps.LoadProfile(player) end
		local rawList = if ps.GetSavedPresets then ps.GetSavedPresets(player) else nil
		if typeof(rawList) == "table" then
			for key, rawPreset in rawList :: { [any]: any } do
				local parsed = PresetValidator.SanitizePreset(rawPreset, tonumber(key))
				if parsed then slots[parsed.Slot] = parsed end
			end
		end
	end
	if next(slots) == nil then
		for _, starter in StarterBlueprints.GetDefaults() do slots[starter.Slot] = starter end
		persistSlots(player, slots)
	end
	if player.Parent then presetsByPlayer[player] = slots end
	return slots
end

local function getActiveTrapCount(player: Player): number
	local cs = deps.ContraptionService
	if not cs then return 0 end
	if cs.GetPlayerTrapCount then return cs.GetPlayerTrapCount(player) end
	if cs.GetActiveCount then return cs.GetActiveCount(player) end
	return 0
end

local function capturePlayerTraps(player: Player): ("Lab" | "Street", { Types.TrapPlacement })
	local cs = deps.ContraptionService
	if not cs or not cs.ExportPlayerPlacements then return "Street", {} end
	local rawParts, rawZone = cs.ExportPlayerPlacements(player)
	local parts: { Types.TrapPlacement } = {}
	if typeof(rawParts) == "table" then
		for _, item in rawParts :: { any } do
			if #parts >= MAX_PARTS then break end
			local clean = PresetValidator.SanitizePlacement(item)
			if clean then table.insert(parts, clean) end
		end
	end
	return PresetValidator.SanitizeZone(rawZone), parts
end

local function spawnPresetInWorld(player: Player, preset: Types.ContraptionPreset): number
	local cs = deps.ContraptionService
	if not cs or not cs.LoadPlacements then return 0 end
	local cloned = StarterBlueprints.ClonePreset(preset)
	local count = cs.LoadPlacements(player, cloned.Zone, cloned.Parts)
	return if typeof(count) == "number" then count else 0
end

function PresetService.GetPresetSummaries(player: Player): { Types.PresetSummary }
	local slots = ensurePlayerSlots(player)
	local summaries: { Types.PresetSummary } = {}
	for slot = 1, MAX_SLOTS do
		local preset = slots[slot]
		if preset then
			table.insert(summaries, { Slot = preset.Slot, Name = preset.Name, Count = #preset.Parts, Zone = preset.Zone })
		end
	end
	return summaries
end

function PresetService.SyncPlayer(player: Player)
	if not player.Parent then return end
	local summaries = PresetService.GetPresetSummaries(player)
	Remotes.get(Remotes.Names.TrapStateSync):FireClient(player, getActiveTrapCount(player), MAX_PARTS, summaries)
end

function PresetService.OnPlayerAdded(player: Player)
	ensurePlayerSlots(player)
	PresetService.SyncPlayer(player)
end

function PresetService.OnPlayerRemoving(player: Player)
	presetsByPlayer[player] = nil
	lastActionAt[player] = nil
end

function PresetService.Init(d: PresetDeps)
	deps = d
	if initialized then return end
	initialized = true
	require(PresetsFolder:WaitForChild("Showcase"))(presetsByPlayer, deps.ProfileService, sendToast)

	Remotes.get(Remotes.Names.RequestSavePreset).OnServerEvent:Connect(function(player: Player, rawSlot: any, rawName: any)
		if not checkRate(player) or not PresetValidator.IsValidSlot(rawSlot) then return end
		local slot = rawSlot :: number
		local zone, parts = capturePlayerTraps(player)
		if #parts == 0 then sendToast(player, "Place at least 1 trap before saving!", "Alert"); return end
		local name = PresetValidator.SanitizeName(rawName, slot)
		local slots = ensurePlayerSlots(player)
		slots[slot] = { Slot = slot, Name = name, Zone = zone, Parts = parts }
		persistSlots(player, slots)
		sendToast(player, "Saved preset to Slot " .. tostring(slot), "Reward")
		if deps.OnStuntEvent then deps.OnStuntEvent(player, "PresetSaved", { Slot = slot, Name = name, Count = #parts, Zone = zone }) end
		PresetService.SyncPlayer(player)
	end)

	Remotes.get(Remotes.Names.RequestLoadPreset).OnServerEvent:Connect(function(player: Player, rawSlot: any)
		if not checkRate(player) or not PresetValidator.IsValidSlot(rawSlot) then return end
		local slot = rawSlot :: number
		local preset = ensurePlayerSlots(player)[slot]
		if not preset then sendToast(player, "Slot " .. tostring(slot) .. " is empty", "Alert"); return end
		local spawned = spawnPresetInWorld(player, preset)
		sendToast(player, string.format("Loaded preset: %s (%d parts)", preset.Name, spawned), "Reward")
		if deps.OnStuntEvent then deps.OnStuntEvent(player, "PresetLoaded", { Slot = slot, Name = preset.Name, Count = spawned, Zone = preset.Zone }) end
		PresetService.SyncPlayer(player)
	end)
end

return PresetService
