--!strict
-- Strict validation & DataStore-safe sanitization helpers for contraption presets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[PresetValidator] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Types = require(Shared:WaitForChild("Types", 10))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10))

local PresetValidator = {}

local MAX_SLOTS: number = GameConfig.Limits.MaxPresetSlots
local MAX_PARTS: number = GameConfig.Limits.MaxContraptionParts
local TRAP_CATALOG: { [string]: any } = GameConfig.Contraptions.Catalog :: any
local MAX_NAME_LEN = 24
local MAX_OFFSET_XZ = 100
local MIN_OFFSET_Y = -4
local MAX_OFFSET_Y = 30

function PresetValidator.IsFinite(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function PresetValidator.IsValidSlot(v: any): boolean
	return PresetValidator.IsFinite(v) and v == math.floor(v) and v >= 1 and v <= MAX_SLOTS
end

function PresetValidator.IsValidPartId(v: any): boolean
	return typeof(v) == "string" and TRAP_CATALOG[v] ~= nil
end

local function roundQuarter(n: number): number
	return math.floor(n * 4 + 0.5) / 4
end

function PresetValidator.SanitizeName(rawName: any, slot: number): string
	local fallback = "Preset " .. tostring(slot)
	if typeof(rawName) ~= "string" or utf8.len(rawName) == nil then return fallback end
	local cleaned = string.gsub(rawName, "[%c]+", " ")
	cleaned = string.gsub(cleaned, "^%s+", "")
	cleaned = string.gsub(cleaned, "%s+$", "")
	if cleaned == "" then return fallback end
	local len = utf8.len(cleaned)
	if len and len > MAX_NAME_LEN then
		local cutoff = utf8.offset(cleaned, MAX_NAME_LEN + 1)
		cleaned = if cutoff then string.sub(cleaned, 1, cutoff - 1) else string.sub(cleaned, 1, MAX_NAME_LEN)
	end
	if cleaned == "" or utf8.len(cleaned) == nil then return fallback end
	return cleaned
end

function PresetValidator.SanitizeZone(rawZone: any): "Lab" | "Street"
	return if rawZone == "Lab" then "Lab" else "Street"
end

function PresetValidator.SanitizePlacement(raw: any): Types.TrapPlacement?
	if typeof(raw) ~= "table" then return nil end
	local partId = raw.PartId
	if not PresetValidator.IsValidPartId(partId) then return nil end
	local ox, oy, oz, yaw = raw.OffsetX, raw.OffsetY, raw.OffsetZ, raw.YawDeg
	if not (PresetValidator.IsFinite(ox) and PresetValidator.IsFinite(oy) and PresetValidator.IsFinite(oz) and PresetValidator.IsFinite(yaw)) then
		return nil
	end
	if math.abs(ox) > MAX_OFFSET_XZ or math.abs(oz) > MAX_OFFSET_XZ or oy < MIN_OFFSET_Y or oy > MAX_OFFSET_Y then
		return nil
	end
	return {
		PartId = partId :: Types.TrapPartId,
		OffsetX = roundQuarter(ox),
		OffsetY = roundQuarter(oy),
		OffsetZ = roundQuarter(oz),
		YawDeg = math.floor(yaw + 0.5) % 360,
	}
end

function PresetValidator.SanitizePreset(raw: any, fallbackSlot: number?): Types.ContraptionPreset?
	if typeof(raw) ~= "table" then return nil end
	local slotCandidate = if raw.Slot ~= nil then raw.Slot else fallbackSlot
	if not PresetValidator.IsValidSlot(slotCandidate) then return nil end
	if typeof(raw.Parts) ~= "table" then return nil end
	local parts: { Types.TrapPlacement } = {}
	for _, rawPart in raw.Parts :: { any } do
		if #parts >= MAX_PARTS then break end
		local clean = PresetValidator.SanitizePlacement(rawPart)
		if clean then table.insert(parts, clean) end
	end
	if #parts == 0 then return nil end
	local slot = slotCandidate :: number
	return {
		Slot = slot,
		Name = PresetValidator.SanitizeName(raw.Name, slot),
		Zone = PresetValidator.SanitizeZone(raw.Zone),
		Parts = parts,
	}
end

function PresetValidator.ClampWorldPosition(pos: Vector3): Vector3
	local bMin, bMax = WorldAnchors.Contraptions.BoundsMin, WorldAnchors.Contraptions.BoundsMax
	return Vector3.new(
		math.clamp(pos.X, bMin.X, bMax.X),
		math.clamp(pos.Y, bMin.Y, bMax.Y),
		math.clamp(pos.Z, bMin.Z, bMax.Z)
	)
end

return PresetValidator
