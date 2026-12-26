--!strict
-- Server-authoritative enterable storefront & City Bank Vault robbery service.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[StoreRobberyService] Missing ReplicatedStorage.Shared")
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)

export type RobberyDeps = {
	ProgressionAndCrates: { [string]: any }?,
	ProfileService: { [string]: any }?,
	WantedEscalationService: { [string]: any }?,
	SpeechEvent: any?,
	OnRobberyComplete: ((player: Player, storeName: string, payout: number) -> ())?,
}
export type RegisterInfo = { StoreName: string, Position: Vector3, Payout: number, IsVault: boolean, Part: BasePart }

local MAX_ROB_DIST, PLAYER_RATE_LIMIT_SEC, ALARM_DURATION_SEC, WITNESS_RADIUS = 16, 2.0, 10.0, 80
local ALARM_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"

local StoreRobberyService = {}
local depsRef: RobberyDeps = {}
local initialized = false
local boundRegisters: { [BasePart]: boolean } = {}
local nextReadyAt: { [BasePart]: number } = {}
local promptTokens: { [BasePart]: number } = {}
local alarmTokens: { [BasePart]: number } = {}
local lastRobByUserId: { [number]: number } = {}

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum or hum.Health <= 0 then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

local function findStoreBeacon(regPart: BasePart): BasePart
	if regPart.Parent then
		for _, child in regPart.Parent:GetChildren() do
			if child:IsA("BasePart") and child:GetAttribute("AlarmBeacon") == true then return child end
		end
	end
	return regPart
end

local function triggerAlarm(regPart: BasePart)
	local beacon = findStoreBeacon(regPart)
	local token = (alarmTokens[beacon] or 0) + 1
	alarmTokens[beacon] = token
	local oldSound = beacon:FindFirstChild("RobberyAlarmSiren")
	if oldSound and oldSound:IsA("Sound") then oldSound:Destroy() end

	local light = beacon:FindFirstChild("AlarmLight")
	if not (light and light:IsA("PointLight")) then
		local created = Instance.new("PointLight")
		created.Name, created.Color, created.Range, created.Parent = "AlarmLight", Color3.fromRGB(255, 32, 32), 34, beacon
		light = created
	end
	local alarmLight = light :: PointLight
	alarmLight.Enabled = true

	local siren = Instance.new("Sound")
	siren.Name, siren.SoundId, siren.Looped, siren.Volume, siren.PlaybackSpeed = "RobberyAlarmSiren", ALARM_SOUND_ID, true, 0.7, 1.25
	siren.RollOffMode, siren.RollOffMinDistance, siren.RollOffMaxDistance, siren.Parent = Enum.RollOffMode.InverseTapered, 10, 75, beacon
	siren:Play()

	task.spawn(function()
		local high = true
		for _ = 1, math.floor(ALARM_DURATION_SEC / 0.25) do
			if alarmTokens[beacon] ~= token or not beacon.Parent then return end
			high = not high
			alarmLight.Brightness = if high then 3.8 else 0.4
			if beacon:GetAttribute("AlarmBeacon") == true then
				beacon.Color = if high then Color3.fromRGB(255, 36, 36) else Color3.fromRGB(110, 22, 22)
			end
			if siren.Parent then siren.PlaybackSpeed = if high then 1.75 else 1.25 end
			task.wait(0.25)
		end
	end)

	task.delay(ALARM_DURATION_SEC, function()
		if alarmTokens[beacon] ~= token then return end
		if siren.Parent then siren:Stop(); siren:Destroy() end
		if alarmLight.Parent then alarmLight.Brightness = 0; alarmLight.Enabled = false end
		if beacon.Parent and beacon:GetAttribute("AlarmBeacon") == true then beacon.Color = Color3.fromRGB(110, 22, 22) end
	end)
end

local function emitWitnessPanic(origin: Vector3, isVault: boolean)
	local dummiesFolder = workspace:FindFirstChild("Dummies")
	if not dummiesFolder then return end
	local nearest: Model?, bestDist = nil, WITNESS_RADIUS
	for _, child in dummiesFolder:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("IsDummy") == true then
			local hum = child:FindFirstChildOfClass("Humanoid")
			local root = child.PrimaryPart or child:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root and root:IsA("BasePart") then
				local d = (root.Position - origin).Magnitude
				if d < bestDist then bestDist, nearest = d, child end
			end
		end
	end
	if not nearest then return end
	local line = if isVault then "BANK ALARM! CALL SWAT!" else "HE'S ROBBING THE REGISTER!"
	local pitchAttr = nearest:GetAttribute("VoicePitchMult")
	local payload = {
		DummyId = tostring(nearest:GetAttribute("DummyId") or nearest.Name),
		Archetype = tostring(nearest:GetAttribute("Archetype") or "Coward"),
		Category = "Panic",
		Text = line,
		UseTTS = true,
		PitchScale = if typeof(pitchAttr) == "number" then pitchAttr else nil,
	}
	if typeof(depsRef.SpeechEvent) == "function" then
		depsRef.SpeechEvent(nearest, "Panic", line)
	elseif typeof(depsRef.SpeechEvent) == "Instance" and depsRef.SpeechEvent:IsA("RemoteEvent") then
		depsRef.SpeechEvent:FireAllClients(payload)
	else
		Remotes.get(Remotes.Names.NpcVoiceEvent):FireAllClients(payload)
	end
end

local function awardRobberyCash(player: Player, payout: number, pos: Vector3, storeName: string)
	if depsRef.ProgressionAndCrates and type(depsRef.ProgressionAndCrates.AwardCash) == "function" then
		depsRef.ProgressionAndCrates.AwardCash(player, payout, pos, storeName)
	elseif depsRef.ProfileService and type(depsRef.ProfileService.AddCash) == "function" then
		depsRef.ProfileService.AddCash(player, payout)
	end
end

local function handleRobbery(player: Player, regPart: BasePart, prompt: ProximityPrompt)
	if not player.Parent or not regPart.Parent then return end
	local hrp = getCharacterRoot(player)
	if not hrp or (hrp.Position - regPart.Position).Magnitude > MAX_ROB_DIST then return end

	local now = os.clock()
	if now - (lastRobByUserId[player.UserId] or 0) < PLAYER_RATE_LIMIT_SEC then return end
	local readyAt = nextReadyAt[regPart] or 0
	if now < readyAt then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, string.format("Empty! Restocking in %ds.", math.max(1, math.ceil(readyAt - now))), "Info")
		return
	end

	local storeName = tostring(regPart:GetAttribute("StoreName") or "Store Register")
	local rawPayout, rawCd = regPart:GetAttribute("Payout"), regPart:GetAttribute("CooldownSec")
	local basePayout = if typeof(rawPayout) == "number" and rawPayout > 0 then math.floor(rawPayout) else 120
	local cooldownSec = if typeof(rawCd) == "number" and rawCd > 0 then rawCd else 45
	local isVault, pos = regPart:GetAttribute("IsVault") == true, regPart.Position

	lastRobByUserId[player.UserId] = now
	nextReadyAt[regPart] = now + cooldownSec
	local pToken = (promptTokens[regPart] or 0) + 1
	promptTokens[regPart] = pToken
	prompt.ActionText = "Cracking..."

	-- Phase A: 1.2s anticipation dial ticks before weighted jackpot reveal (75% / 20% / 5%)
	local tickSfx = Instance.new("Sound")
	tickSfx.SoundId, tickSfx.Volume, tickSfx.RollOffMaxDistance, tickSfx.Parent = ALARM_SOUND_ID, 0.4, 40, regPart
	for step = 1, 3 do
		if not player.Parent or not regPart.Parent then tickSfx:Destroy(); return end
		tickSfx.PlaybackSpeed = 0.85 + step * 0.25
		tickSfx:Play()
		task.wait(0.38)
	end
	tickSfx:Destroy()

	prompt.ActionText = "Empty (Restocking)"
	task.delay(cooldownSec, function()
		if promptTokens[regPart] == pToken and prompt.Parent then
			prompt.ActionText = if isVault then "Crack Bank Vault" else "Rob Register"
		end
	end)

	local roll = math.random(1, 100)
	local mult, tierName = 1.0, "STANDARD"
	local rarity: "Common" | "Rare" | "Mythic" = "Common"
	if roll <= 5 then
		mult, tierName, rarity = 3.0, "MYTHIC JACKPOT", "Mythic"
	elseif roll <= 25 then
		mult, tierName, rarity = 1.75, "RARE STACK", "Rare"
	end
	local payout = math.floor(basePayout * mult)

	awardRobberyCash(player, payout, pos, if rarity == "Common" then storeName else string.format("%s (%s!)", storeName, tierName))
	if rarity ~= "Common" then
		Remotes.get(Remotes.Names.CrateRevealEvent):FireClient(player, {
			Source = storeName,
			Rarity = rarity,
			RewardTitle = string.format("+$%d %s!", payout, tierName),
			RewardSubtitle = if rarity == "Mythic" then "5% Vault Jackpot Hit!" else "20% Bonus Cash Bundle!",
			ReelLabels = { string.format("$%d", basePayout), string.format("$%d Stack", math.floor(basePayout * 1.75)), string.format("$%d JACKPOT", math.floor(basePayout * 3)), string.format("+$%d %s!", payout, tierName) },
			WinningIndex = 4,
		})
		if depsRef.ProfileService and type(depsRef.ProfileService.UnlockTrophy) == "function" then
			depsRef.ProfileService.UnlockTrophy(player, "BankHeistKing")
		end
	end
	if depsRef.ProfileService and type(depsRef.ProfileService.AddStreetXp) == "function" then
		depsRef.ProfileService.AddStreetXp(player, if isVault then 28 else 14)
	end

	require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 4, "FirstRegisterRobbed")
	Remotes.get(Remotes.Names.RobberyEvent):FireAllClients(player.Name, storeName, payout, pos)
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, string.format("%s robbed! +$%d Cash!", storeName, payout), "Reward")
	triggerAlarm(regPart)
	if isVault then task.spawn(require(script.Parent.Briefcase), pos) end
	task.spawn(require(script.Parent.Parent.AI.CityLife).react,"Robbery",pos,player)

	if depsRef.WantedEscalationService and type(depsRef.WantedEscalationService.AddHeat) == "function" then
		depsRef.WantedEscalationService.AddHeat(player, if isVault then 110 else 28, storeName .. " Robbery")
	end
	emitWitnessPanic(pos, isVault)
	if depsRef.OnRobberyComplete then depsRef.OnRobberyComplete(player, storeName, payout) end
end

local function bindRegister(inst: Instance)
	if not inst:IsA("BasePart") or inst:GetAttribute("RobbableRegister") ~= true or boundRegisters[inst] then return end
	local prompt = inst:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then return end
	boundRegisters[inst] = true
	prompt.Triggered:Connect(function(player: Player) handleRobbery(player, inst, prompt) end)
	inst.Destroying:Connect(function()
		boundRegisters[inst] = nil; nextReadyAt[inst] = nil; promptTokens[inst] = nil
	end)
end

function StoreRobberyService.GetRegisterPositions(): { RegisterInfo }
	local out: { RegisterInfo } = {}
	for part in boundRegisters do
		if part.Parent then
			local rawPayout = part:GetAttribute("Payout")
			table.insert(out, {
				StoreName = tostring(part:GetAttribute("StoreName") or "Store"),
				Position = part.Position,
				Payout = if typeof(rawPayout) == "number" then rawPayout else 120,
				IsVault = part:GetAttribute("IsVault") == true,
				Part = part,
			})
		end
	end
	return out
end

function StoreRobberyService.Init(deps: RobberyDeps?)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	for _, desc in workspace:GetDescendants() do bindRegister(desc) end
	workspace.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BasePart") and desc:GetAttribute("RobbableRegister") == true then
			task.defer(bindRegister, desc)
		elseif desc:IsA("ProximityPrompt") and desc.Parent and desc.Parent:GetAttribute("RobbableRegister") == true then
			task.defer(bindRegister, desc.Parent)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player) lastRobByUserId[player.UserId] = nil end)
end

return StoreRobberyService
