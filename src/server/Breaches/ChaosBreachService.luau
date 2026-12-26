--!strict
-- Server-authoritative Chaos Meter (0..100), Breach lifecycle & Rare Blueprint Crate drops.

local Players, ReplicatedStorage = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[ChaosBreachService] Missing ReplicatedStorage.Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig", 10))
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10))
local BreachEventsRunner = require((script.Parent :: Instance):WaitForChild("BreachEventsRunner", 10))
local serverRoot = (script.Parent :: Instance).Parent
local BioLabAssetPlacer: any = nil
if serverRoot then
	local worldFolder = serverRoot:FindFirstChild("World")
	local placerMod = if worldFolder then worldFolder:FindFirstChild("BioLabAssetPlacer") else nil
	if placerMod and placerMod:IsA("ModuleScript") then
		local ok, mod = pcall(require, placerMod)
		if ok then
			BioLabAssetPlacer = mod
		end
	end
end

export type BreachServiceDeps = {
	DummySpawner: any?, RagdollRig: any?, LimbDamage: any?, NpcBrain: any?, ProvocationService: any?,
	AwardCash: ((player: Player, amount: number, reason: string) -> ())?,
	StuntClipboard: { AwardCash: ((player: Player, amount: number, reason: string) -> ())? }?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
	HasInstantBreach: ((player: Player) -> boolean)?,
	OnBreachStarted: ((player: Player?, breachId: Types.BreachId) -> ())?,
}

local RARE_BLUEPRINTS = {
	"Turbo Catapult Rig", "Zero-G Slam Arena", "Mega Domino Tower", "Orbital Launch Pad",
	"Titan Shockwave Piston", "Hyper-Vortex Funnel", "Meteor Pinball Alley", "Quantum Ragdoll Cannon",
}
local TRIGGER_CD, CLAIM_CD, CLAIM_DIST, MANUAL_CHAOS_MIN = 1.5, 0.6, 22, 25

local Clock = require(script.Parent.BreachClock)
local ChaosBreachService = {}
local depsRef: BreachServiceDeps = {}
local initialized, crateClaimed = false, false
local chaosMeter, breachEndTime, rotationIdx, dropIdx, breachToken = 0, 0, 0, 0, 0
local activeBreach: Types.BreachId?, activeCleanup: (() -> ())?, activeTicker: thread?, activeCrate: Model?, hostUserId: number? = nil, nil, nil, nil, nil
local blueprintsByPlayer: { [Player]: number }, triggerCooldowns: { [Player]: number }, claimCooldowns: { [Player]: number } = {}, {}, {}

local function isValidBreachId(raw: unknown): boolean
	return type(raw) == "string" and (GameConfig.Breaches.Catalog :: { [string]: any })[raw] ~= nil
end

local function isHost(p: Player): boolean
	return (game.CreatorId ~= 0 and p.UserId == game.CreatorId)
		or (game.PrivateServerOwnerId ~= 0 and p.UserId == game.PrivateServerOwnerId)
		or (hostUserId ~= nil and p.UserId == hostUserId) or #Players:GetPlayers() <= 1
end

local function broadcastFx(kind: string, payload: { [string]: any })
	Remotes.get(Remotes.Names.BreachFxEvent):FireAllClients(kind, payload)
end

local function syncAll()
	local r = Remotes.get(Remotes.Names.BreachStateSync)
	for _, p in Players:GetPlayers() do r:FireClient(p, ChaosBreachService.GetSnapshot(p)) end
end

local function destroyCrate()
	if activeCrate and activeCrate.Parent then activeCrate:Destroy() end
	activeCrate, crateClaimed = nil, false
end

local function makePart(name: string, size: Vector3, mat: Enum.Material, col: Color3, cf: CFrame, collide: boolean, trans: number, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Anchored, p.CanCollide = name, size, true, collide
	p.Material, p.Color, p.Transparency, p.CFrame, p.Parent = mat, col, trans, cf, parent
	return p
end

local function tryClaimCrate(player: Player): boolean
	if not activeCrate or not activeCrate.Parent or crateClaimed then return false end
	local primary = activeCrate.PrimaryPart
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	if not primary or not root or not root:IsA("BasePart") or (root.Position - primary.Position).Magnitude > CLAIM_DIST then return false end

	crateClaimed = true
	local cratePos = primary.Position
	destroyCrate()
	local unlocked = (blueprintsByPlayer[player] or 0) + 1
	blueprintsByPlayer[player] = unlocked
	local bpName, cash = RARE_BLUEPRINTS[(unlocked - 1) % #RARE_BLUEPRINTS + 1], GameConfig.Breaches.RareCrateCash

	if depsRef.AwardCash then depsRef.AwardCash(player, cash, "Rare Blueprint: " .. bpName)
	elseif depsRef.StuntClipboard and depsRef.StuntClipboard.AwardCash then depsRef.StuntClipboard.AwardCash(player, cash, "Rare Blueprint: " .. bpName) end
	if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "BlueprintCrateClaimed", { Blueprint = bpName, Count = unlocked }) end

	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, string.format("RARE BLUEPRINT UNLOCKED: %s (+$%d)!", bpName, cash), "Reward")
	broadcastFx("BlueprintClaimed", { Position = cratePos, PlayerName = player.Name, Blueprint = bpName })
	syncAll()
	return true
end

local function spawnRareBlueprintCrate()
	destroyCrate()
	local old = workspace:FindFirstChild("RareBlueprintCrate"); if old then old:Destroy() end
	local pts = WorldAnchors.Districts.BreachDropPoints
	dropIdx = (dropIdx % #pts) + 1
	local pos = pts[dropIdx] + Vector3.new(0, 1.4, 0)

	local crate = Instance.new("Model"); crate.Name = "RareBlueprintCrate"
	local usedCustomCrate = false
	local body = makePart("CrateBody", Vector3.new(4.0, 3.2, 4.0), Enum.Material.Metal, Color3.fromRGB(48, 52, 60), CFrame.new(pos), true, 0, crate)
	if BioLabAssetPlacer and type(BioLabAssetPlacer.Place) == "function" then
		local visual = BioLabAssetPlacer.Place("SM_BiohazardCrate", CFrame.new(pos - Vector3.new(0, 1.6, 0)), crate, {
			Name = "BiohazardCrateVisual",
			CanCollide = false,
			GlowColor = Color3.fromRGB(255, 206, 98),
		})
		if visual then
			usedCustomCrate = true
			body.Transparency = 1
		end
	end
	if not usedCustomCrate then
		makePart("VioletTrim", Vector3.new(4.2, 0.55, 4.2), Enum.Material.Metal, Color3.fromRGB(196, 154, 58), CFrame.new(pos), false, 0, crate)
	end
	makePart("Beacon", Vector3.new(0.45, 28, 0.45), Enum.Material.Neon, Color3.fromRGB(218, 178, 84), CFrame.new(pos + Vector3.new(0, 14, 0)), false, 0.72, crate)

	local lt = Instance.new("PointLight"); lt.Color, lt.Brightness, lt.Range, lt.Parent = Color3.fromRGB(255, 206, 98), 2.2, 20, body
	local hl = Instance.new("Highlight"); hl.FillColor, hl.OutlineColor, hl.FillTransparency, hl.Parent = Color3.fromRGB(218, 178, 84), Color3.fromRGB(255, 224, 120), 0.78, crate

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.HoldDuration, prompt.RequiresLineOfSight, prompt.Parent = "CLAIM BLUEPRINT", "Rare Blueprint Crate", 16, 0.2, false, body
	prompt.Triggered:Connect(function(p: Player) tryClaimCrate(p) end)

	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop, bb.MaxDistance, bb.Size, bb.StudsOffset, bb.Parent = false, 60, UDim2.fromOffset(162, 34), Vector3.new(0, 3.2, 0), body
	local pill = Instance.new("Frame")
	pill.Size, pill.BackgroundColor3, pill.BackgroundTransparency, pill.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(16, 20, 26), 0.16, bb
	local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(1, 0), pill
	local stroke = Instance.new("UIStroke"); stroke.Color, stroke.Transparency, stroke.Thickness, stroke.Parent = Color3.fromRGB(218, 178, 84), 0.4, 1.2, pill
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency, lbl.TextColor3, lbl.Font, lbl.TextSize, lbl.Parent = UDim2.fromScale(1, 1), 1, Color3.fromRGB(246, 214, 118), Enum.Font.GothamBold, 12, pill
	lbl.Text = string.format("RARE CRATE (+$%d)", GameConfig.Breaches.RareCrateCash)

	crate.PrimaryPart, crate.Parent, activeCrate, crateClaimed = body, workspace, crate, false
	broadcastFx("CrateDropped", { Position = pos })
	Remotes.get(Remotes.Names.ToastEvent):FireAllClients("RARE BLUEPRINT CRATE DROPPED! Claim it for +$" .. tostring(GameConfig.Breaches.RareCrateCash) .. "!", "Reward")
end

local function endActiveBreach(dropCrate: boolean)
	if not activeBreach then return end
	local endedId = activeBreach
	breachToken += 1
	activeBreach, breachEndTime, chaosMeter = nil, 0, 0
	if activeTicker then local t = activeTicker; activeTicker = nil; if t ~= coroutine.running() then pcall(task.cancel, t) end end
	if activeCleanup then local fn = activeCleanup; activeCleanup = nil; pcall(fn) end
	Clock.reset(rotationIdx)
	broadcastFx("BreachEnded", { BreachId = endedId })
	if dropCrate then spawnRareBlueprintCrate() end
	syncAll()
end

function ChaosBreachService.GetSnapshot(player: Player?): Types.BreachStateSnapshot
	return {
		ChaosMeter = math.floor(chaosMeter + 0.5),
		NextBreachInSec = Clock.remaining(),
		ActiveBreach = activeBreach,
		TimeRemainingSec = if activeBreach then math.max(0, math.ceil(breachEndTime - os.clock())) else 0,
		CrateActive = activeCrate ~= nil and activeCrate.Parent ~= nil and not crateClaimed,
		RareBlueprintsUnlocked = if player then (blueprintsByPlayer[player] or 0) else 0,
	}
end

function ChaosBreachService.StopActiveBreach()
	if activeBreach then endActiveBreach(true) end
end

local warningPending = false

function ChaosBreachService.TriggerBreach(breachId: Types.BreachId?, _player: Player?): boolean
	if activeBreach ~= nil or warningPending then return false end
	local chosen: Types.BreachId
	local order = GameConfig.Breaches.Order
	if breachId ~= nil then
		if not isValidBreachId(breachId) then return false end
		chosen = breachId
		local idx = table.find(order, chosen); if idx then rotationIdx = idx end
	else
		rotationIdx = (rotationIdx % #order) + 1; chosen = order[rotationIdx] :: Types.BreachId
	end
	Clock.pause()
	local def = (GameConfig.Breaches.Catalog :: { [string]: any })[chosen]

	local function launchNow()
		warningPending = false
		if activeBreach ~= nil then return end
		breachToken += 1; local myToken = breachToken
		activeBreach, chaosMeter, breachEndTime = chosen, GameConfig.Breaches.ChaosThreshold, os.clock() + GameConfig.Breaches.DurationSec
		activeCleanup = BreachEventsRunner.StartBreach(chosen, {
			DummySpawner = depsRef.DummySpawner, RagdollRig = depsRef.RagdollRig, LimbDamage = depsRef.LimbDamage,
			NpcBrain = depsRef.NpcBrain, ProvocationService = depsRef.ProvocationService, BroadcastFx = broadcastFx,
		})
		broadcastFx("BreachStarted", { BreachId = chosen, Name = def.Name, Duration = GameConfig.Breaches.DurationSec })
		if depsRef.OnBreachStarted then depsRef.OnBreachStarted(_player, chosen) end
		Remotes.get(Remotes.Names.ToastEvent):FireAllClients(string.format("CHAOS BREACH: %s — %s", def.Name, def.Subtitle), "Warning")
		syncAll()
		activeTicker = task.spawn(function()
			while breachToken == myToken and activeBreach == chosen do
				task.wait(1)
				if breachToken ~= myToken then break end
				if os.clock() >= breachEndTime then endActiveBreach(true); break end
				syncAll()
			end
		end)
	end

	-- Manual trigger gets a crisp 6s dramatic telegraph (automatic BreachClock already gave 10s warning)
	if _player ~= nil then
		warningPending = true
		broadcastFx("BreachWarning", { BreachId = chosen, Name = def.Name, Duration = 6 })
		Remotes.get(Remotes.Names.ToastEvent):FireAllClients(string.format("INCOMING BREACH: %s in 6s!", def.Name), "Warning")
		task.delay(6, launchNow)
	else
		launchNow()
	end
	return true
end

function ChaosBreachService.AddChaos(amount: number, _reason: string?, player: Player?)
	if type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge or amount <= 0 or activeBreach ~= nil then return end
	Clock.accelerate(amount)
	local prev = math.floor(chaosMeter)
	local maxChaos = GameConfig.Breaches.ChaosThreshold
	chaosMeter = math.clamp(chaosMeter + amount, 0, maxChaos)
	if prev < maxChaos and chaosMeter >= maxChaos then
		if player then
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Chaos Meter FULL! Open CITY [C] to trigger an event anytime.", "Info")
		end
		syncAll()
	elseif math.floor(chaosMeter) ~= prev then
		syncAll()
	end
end

function ChaosBreachService.Init(deps: BreachServiceDeps)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	Clock.start(function() ChaosBreachService.TriggerBreach(nil, nil) end)
	local function onJoin(p: Player)
		if hostUserId == nil then hostUserId = p.UserId end
		Remotes.get(Remotes.Names.BreachStateSync):FireClient(p, ChaosBreachService.GetSnapshot(p))
	end
	Players.PlayerAdded:Connect(onJoin); for _, p in Players:GetPlayers() do onJoin(p) end
	Players.PlayerRemoving:Connect(function(p: Player)
		blueprintsByPlayer[p] = nil; triggerCooldowns[p] = nil; claimCooldowns[p] = nil
		if hostUserId == p.UserId then
			hostUserId = nil
			for _, other in Players:GetPlayers() do if other ~= p then hostUserId = other.UserId; break end end
		end
	end)
	Remotes.get(Remotes.Names.RequestTriggerBreach).OnServerEvent:Connect(function(p: Player, rawId: unknown)
		local now = os.clock()
		if now - (triggerCooldowns[p] or 0) < TRIGGER_CD or (rawId ~= nil and not isValidBreachId(rawId)) then return end
		triggerCooldowns[p] = now
		if activeBreach ~= nil then Remotes.get(Remotes.Names.ToastEvent):FireClient(p, "A Chaos Breach is already active!", "Info"); return end
		local canInstant = isHost(p) or (depsRef.HasInstantBreach ~= nil and depsRef.HasInstantBreach(p))
		if chaosMeter < MANUAL_CHAOS_MIN and not canInstant then Remotes.get(Remotes.Names.ToastEvent):FireClient(p, "Need 25% Chaos Meter (or Director Powers) to trigger a Breach!", "Info"); return end
		ChaosBreachService.TriggerBreach(rawId :: Types.BreachId?, p)
	end)
	Remotes.get(Remotes.Names.RequestClaimBlueprintCrate).OnServerEvent:Connect(function(p: Player)
		local now = os.clock(); if now - (claimCooldowns[p] or 0) < CLAIM_CD then return end
		claimCooldowns[p] = now; tryClaimCrate(p)
	end)
end

function ChaosBreachService.SetHooks(hooks: { HasInstantBreach: ((Player) -> boolean)?, OnBreachStarted: ((Player?, Types.BreachId) -> ())? })
	if hooks.HasInstantBreach then depsRef.HasInstantBreach = hooks.HasInstantBreach end
	if hooks.OnBreachStarted then depsRef.OnBreachStarted = hooks.OnBreachStarted end
end

return ChaosBreachService
