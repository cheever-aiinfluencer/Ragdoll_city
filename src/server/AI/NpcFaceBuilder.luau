--!strict
-- Resolves the 12-state classic Roblox FaceCatalog once at startup and swaps Head.face.Texture by live NPC state.
-- Never assigns raw catalog Face AssetIds as Decal.Texture; always extracts real Decal textures or custom overrides.

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FaceCatalog = require(Shared:WaitForChild("FaceCatalog") :: ModuleScript)

local HIT_GRIMACE_SEC, HIT_REFRESH_DELAY = 0.85, 0.90
local WATCHED_ATTRS = { "Mood", "IsRagdolled", "GrabbedByUserId", "IsKnockedOut", "IsGiantBoss", "BreachEntity", "FracturedCount" }

local NpcFaceBuilder = {}
local cacheReady, dizzyNeedsTint = false, false
local resolvedTextures: { [string]: string } = {}
local catalogTexCache: { [number]: string? } = {}
local trackedModels: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function cleanTexture(tex: any): string?
	if typeof(tex) ~= "string" then return nil end
	local t = string.match(tex, "^%s*(.-)%s*$")
	if not t or t == "" then return nil end
	if string.find(t, "rbxassetid://", 1, true) == 1 or string.find(t, "rbxasset://", 1, true) == 1
		or string.find(t, "http://", 1, true) == 1 or string.find(t, "https://", 1, true) == 1 then return t end
	return nil
end

local function extractViaLoadAsset(catalogId: number): string?
	local ok, container = pcall(InsertService.LoadAsset, InsertService, catalogId)
	if not ok or typeof(container) ~= "Instance" then return nil end
	local decal = container:FindFirstChildWhichIsA("Decal", true)
	local tex = if decal then cleanTexture(decal.Texture) else nil
	container:Destroy()
	return tex
end

local function extractViaDescription(catalogId: number): string?
	local ok, model = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.Face = catalogId
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then return nil end
	local head = model:FindFirstChild("Head")
	local face = if head then head:FindFirstChild("face") else nil
	local raw = if face and face:IsA("Decal") then cleanTexture(face.Texture) else nil
	local tex = if raw and raw ~= FaceCatalog.DEFAULT_SMILE then raw else nil
	model:Destroy()
	return tex
end

local function resolveCatalogFace(catalogId: number): string?
	local cached = catalogTexCache[catalogId]
	if cached ~= nil then return if cached ~= "" then cached else nil end
	local tex = extractViaLoadAsset(catalogId) or extractViaDescription(catalogId)
	catalogTexCache[catalogId] = tex or ""
	return tex
end

local function resolveEntry(entry: FaceCatalog.FaceEntry): (string, boolean)
	local override = FaceCatalog.GetCustomOverride(entry.CustomOverrideKey)
	if override then return override, true end
	if entry.DirectTexture and entry.DirectTexture ~= "" then
		return entry.DirectTexture, true
	end
	local tex = resolveCatalogFace(entry.CatalogId)
	if tex then return tex, true end
	if entry.FallbackIds then
		for _, fallbackId in entry.FallbackIds do
			local fb = resolveCatalogFace(fallbackId)
			if fb then return fb, true end
		end
	end
	return FaceCatalog.DEFAULT_SMILE, false
end

local function refreshTrackedModels()
	for model in trackedModels do
		if model.Parent then
			NpcFaceBuilder.SetFaceMood(model, model:GetAttribute("Mood") :: string?)
		else
			trackedModels[model] = nil
		end
	end
end

local function ensureCache()
	if cacheReady then return end
	cacheReady = true

	-- Seed immediate overrides / direct textures synchronously so NPCs spawn with zero network stall.
	for key, entry in FaceCatalog.Entries do
		local override = FaceCatalog.GetCustomOverride(entry.CustomOverrideKey)
		if override then
			resolvedTextures[key] = override
		elseif entry.DirectTexture and entry.DirectTexture ~= "" then
			resolvedTextures[key] = entry.DirectTexture
		else
			task.spawn(function()
				local tex, ok = resolveEntry(entry)
				resolvedTextures[key] = tex
				if key == "Dizzy" then dizzyNeedsTint = not ok end
				refreshTrackedModels()
			end)
		end
	end
end

function NpcFaceBuilder.Preload()
	ensureCache()
end

local function getTextureForKey(key: string): string
	ensureCache()
	local entry = (FaceCatalog.Entries :: { [string]: FaceCatalog.FaceEntry })[key]
	if entry then
		local override = FaceCatalog.GetCustomOverride(entry.CustomOverrideKey)
		if override then return override end
	end
	return resolvedTextures[key] or resolvedTextures.ClassicSmile or FaceCatalog.DEFAULT_SMILE
end

local function getOrCreateFaceDecal(head: BasePart): Decal
	local existing = head:FindFirstChild("face")
	if existing and existing:IsA("Decal") then
		existing.Face = Enum.NormalId.Front
		return existing
	end
	local decal = Instance.new("Decal")
	decal.Name, decal.Face, decal.Texture = "face", Enum.NormalId.Front, getTextureForKey("ClassicSmile")
	decal.Parent = head
	return decal
end

local function resolveDefaultKey(model: Model): string
	local stored = model:GetAttribute("DefaultFaceKey")
	if typeof(stored) == "string" and stored ~= "" then return stored end
	local key = FaceCatalog.GetDefaultKeyForNpc(
		model:GetAttribute("Archetype") :: string?,
		model:GetAttribute("Zone") :: string?,
		model:GetAttribute("IsSwat") == true,
		model:GetAttribute("IsGiantBoss") == true or model:GetAttribute("BreachEntity") == "GiantTitan"
	)
	model:SetAttribute("DefaultFaceKey", key)
	return key
end

local function resolveFaceKey(model: Model, mood: string?): string
	local hum = model:FindFirstChildOfClass("Humanoid")
	local isDowned = (hum ~= nil and hum.Health <= 0) or model:GetAttribute("IsKnockedOut") == true
		or mood == "Downed" or mood == "KO" or mood == "Dizzy"
	if model:GetAttribute("IsGiantBoss") == true or model:GetAttribute("BreachEntity") == "GiantTitan" then
		return if isDowned then "Dizzy" else "GiantBoss"
	end
	if isDowned then return "Dizzy" end

	local now = os.clock()
	local lastHitAt = model:GetAttribute("LastHitAt")
	local recentHit = typeof(lastHitAt) == "number" and (now - lastHitAt) <= HIT_GRIMACE_SEC
	local fracCount = model:GetAttribute("FracturedCount")
	local recentFracture = typeof(fracCount) == "number" and fracCount > 0 and typeof(lastHitAt) == "number" and (now - lastHitAt) <= 1.15
	if mood == "Hit" or recentHit or recentFracture then return "Clenched" end

	if model:GetAttribute("GrabbedByUserId") ~= nil or mood == "Grabbed"
		or model:GetAttribute("IsRagdolled") == true or mood == "Ragdolled" then
		return "Shocked"
	end
	local dazedUntil = model:GetAttribute("SerumDazedUntil")
	if mood == "SerumDazed" or (typeof(dazedUntil) == "number" and dazedUntil > now) then return "Drool" end
	if mood == "Panicking" then return "Aghast" end
	if mood == "Fighting" or mood == "Chasing" or mood == "Annoyed" or mood == "Angry" then return "Grr" end
	return resolveDefaultKey(model)
end

function NpcFaceBuilder.GetResolvedTextures(): { [string]: string }
	ensureCache()
	local out: { [string]: string } = {}
	for _, key in FaceCatalog.AllKeys do out[key] = getTextureForKey(key) end
	return out
end

function NpcFaceBuilder.SetFaceMood(model: Model, mood: string?)
	ensureCache()
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local face = getOrCreateFaceDecal(head)
	local key = resolveFaceKey(model, mood)
	local targetTex = getTextureForKey(key)
	local targetColor = if key == "Dizzy" and dizzyNeedsTint then Color3.fromRGB(120, 120, 130) else Color3.new(1, 1, 1)
	if face.Texture ~= targetTex then face.Texture = targetTex end
	if face.Color3 ~= targetColor then face.Color3 = targetColor end
end

function NpcFaceBuilder.AttachFace(
	model: Model, head: BasePart, defaultMood: string?,
	archetype: (string | number)?, zone: string?, isSwat: boolean?, isGiantBoss: boolean?
)
	ensureCache()
	local archStr = if typeof(archetype) == "string" then archetype else (model:GetAttribute("Archetype") :: string?)
	local zoneStr = zone or (model:GetAttribute("Zone") :: string?)
	local swatFlag = if isSwat ~= nil then isSwat else (model:GetAttribute("IsSwat") == true)
	local bossFlag = if isGiantBoss ~= nil then isGiantBoss
		else (model:GetAttribute("IsGiantBoss") == true or model:GetAttribute("BreachEntity") == "GiantTitan")
	model:SetAttribute("DefaultFaceKey", FaceCatalog.GetDefaultKeyForNpc(archStr, zoneStr, swatFlag, bossFlag))

	trackedModels[model] = true
	local face = getOrCreateFaceDecal(head)
	NpcFaceBuilder.SetFaceMood(model, defaultMood or (model:GetAttribute("Mood") :: string?))
	if face:GetAttribute("MoodHooked") == true then return end
	face:SetAttribute("MoodHooked", true)

	local conns: { RBXScriptConnection }, cleaned = {}, false
	local function refresh()
		if not cleaned and model.Parent then NpcFaceBuilder.SetFaceMood(model, model:GetAttribute("Mood") :: string?) end
	end
	for _, attr in WATCHED_ATTRS do
		table.insert(conns, model:GetAttributeChangedSignal(attr):Connect(refresh))
	end
	table.insert(conns, model:GetAttributeChangedSignal("LastHitAt"):Connect(function()
		refresh()
		local stamp = model:GetAttribute("LastHitAt")
		task.delay(HIT_REFRESH_DELAY, function()
			if not cleaned and model.Parent and model:GetAttribute("LastHitAt") == stamp then refresh() end
		end)
	end))
	table.insert(conns, model:GetAttributeChangedSignal("SerumDazedUntil"):Connect(function()
		refresh()
		local untilTs = model:GetAttribute("SerumDazedUntil")
		if typeof(untilTs) == "number" and untilTs > os.clock() then
			task.delay((untilTs - os.clock()) + 0.08, function()
				if not cleaned and model.Parent then refresh() end
			end)
		end
	end))
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then table.insert(conns, hum.Died:Connect(function() if not cleaned then NpcFaceBuilder.SetFaceMood(model, "Downed") end end)) end
	local function disconnectAll()
		if cleaned then return end
		cleaned = true
		trackedModels[model] = nil
		for _, c in conns do c:Disconnect() end
		table.clear(conns)
	end
	table.insert(conns, face.Destroying:Connect(disconnectAll))
	table.insert(conns, model.Destroying:Connect(disconnectAll))
end

return NpcFaceBuilder
