--!strict
-- Single $250 award per uninterrupted 3+ star run. No client claim remote.
-- Server-authoritative attribution for Duel, Police Assist, and Player-owned Trap Assist.
local Players = game:GetService("Players")
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

export type AssistKind = "Trap" | "Police" | "Combat"
type AssistRecord = { Kind: AssistKind, At: number, Character: Model? }
type PoliceHitRecord = { At: number, Character: Model? }

local BOUNTY_REWARD, BOUNTY_DURATION_SEC, ASSIST_WINDOW_SEC, POLICE_HIT_WINDOW_SEC = 250, 60, 12, 8

local Bounties = {}
local active: { [Player]: number } = {}
local contribs: { [Player]: { [Player]: AssistRecord } } = {}
local policeHits: { [Player]: PoliceHitRecord } = {}
local boundPlayers: { [Player]: boolean } = {}

local function public(p: Player): boolean
	return p.Parent == Players and game.PrivateServerId == "" and (p:GetAttribute("LobbyCode") or "") == ""
		and p:GetAttribute("SoloSandbox") ~= true and p:GetAttribute("CityMode") ~= "Solo"
end

local function eligible(p: Player): boolean
	if not public(p) then return false end
	for _, other in Players:GetPlayers() do
		if other ~= p and public(other) then return true end
	end
	return false
end

local function clearAttribution(p: Player) contribs[p] = nil; policeHits[p] = nil end

local function clearHunterContributions(hunter: Player)
	for victim, bucket in contribs do
		if bucket[hunter] then
			bucket[hunter] = nil
			if next(bucket) == nil then contribs[victim] = nil end
		end
	end
end

local function mark(p: Player, deadline: number?)
	active[p] = deadline
	p:SetAttribute("BountyUntil", deadline or 0)
end

local function pay(p: Player, label: string)
	require(script.Parent.Parent.Data.ProgressionAndCrates).AwardCash(p, BOUNTY_REWARD, nil, label)
	Remotes.get(Remotes.Names.ToastEvent):FireClient(p, label .. " +$250", "Reward")
end

local function isLivingCharacter(p: Player): (Model?, Humanoid?)
	local char = p.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum or hum.Health <= 0 then return nil, nil end
	return char, hum
end

local function isValidAssistRecord(hunter: Player, victim: Player, rec: AssistRecord?, now: number, filterKind: AssistKind?): boolean
	if not rec or hunter == victim or not public(hunter) or not public(victim) then return false end
	if filterKind and rec.Kind ~= filterKind then return false end
	if rec.At > now + 0.05 or (now - rec.At) > ASSIST_WINDOW_SEC then return false end
	if rec.Character and victim.Character and rec.Character ~= victim.Character then return false end
	return true
end

local function isRecentPoliceHit(victim: Player, now: number): boolean
	local hit = policeHits[victim]
	if not hit or hit.At > now + 0.05 or (now - hit.At) > POLICE_HIT_WINDOW_SEC then return false end
	if hit.Character and victim.Character and hit.Character ~= victim.Character then return false end
	return true
end

local function pruneIneligibleActive()
	local toClear: { Player } = {}
	for victim in active do if not eligible(victim) then table.insert(toClear, victim) end end
	for _, victim in toClear do mark(victim, nil); clearAttribution(victim) end
end

local function bindPlayer(p: Player)
	if boundPlayers[p] then return end
	boundPlayers[p] = true
	local raw = p :: any
	if type(raw.GetAttributeChangedSignal) == "function" then
		for _, attr in { "LobbyCode", "CityMode", "SoloSandbox" } do
			local sig = raw:GetAttributeChangedSignal(attr)
			if sig and type(sig.Connect) == "function" then sig:Connect(function() Bounties.onPlayerModeChanged(p) end) end
		end
	end
	if raw.CharacterAdded and type(raw.CharacterAdded.Connect) == "function" then
		raw.CharacterAdded:Connect(function() Bounties.onCharacterReset(p) end)
	end
end

function Bounties.isActive(victim: Player): boolean
	return public(victim) and (active[victim] or 0) > workspace:GetServerTimeNow()
end

function Bounties.update(p: Player, stars: number)
	bindPlayer(p)
	if stars < 3 or not eligible(p) then
		if active[p] ~= nil then mark(p, nil) end
		clearAttribution(p)
		return
	end
	local now = workspace:GetServerTimeNow()
	local deadline = active[p]
	if deadline == 0 then return end
	if not deadline then
		clearAttribution(p)
		mark(p, now + BOUNTY_DURATION_SEC)
		for _, other in Players:GetPlayers() do
			if public(other) then
				Remotes.get(Remotes.Names.ToastEvent):FireClient(other, "MOST WANTED • " .. p.DisplayName .. " • $250", "Alert")
			end
		end
	elseif deadline <= now then
		local _, hum = isLivingCharacter(p)
		mark(p, 0); clearAttribution(p)
		if hum then pay(p, "Bounty survived") end
	end
end

function Bounties.recordAssist(hunter: Player?, victim: Player?, kind: AssistKind): boolean
	if not hunter or not victim or hunter == victim then return false end
	if kind ~= "Trap" and kind ~= "Police" and kind ~= "Combat" then return false end
	if not public(hunter) or not public(victim) then return false end
	if (active[victim] or 0) <= workspace:GetServerTimeNow() then return false end
	local char, hum = isLivingCharacter(victim)
	if not char or not hum or char:FindFirstChildOfClass("ForceField") ~= nil then return false end
	bindPlayer(hunter); bindPlayer(victim)
	local bucket = contribs[victim]
	if not bucket then bucket = {}; contribs[victim] = bucket end
	bucket[hunter] = { Kind = kind, At = workspace:GetServerTimeNow(), Character = char }
	return true
end

function Bounties.recordVehicleAssist(hunter: Player?, vehicle: Model?, kind: AssistKind): boolean
	if not hunter or not vehicle then return false end
	local seat = vehicle:FindFirstChild("DriverSeat")
	if not seat or not seat:IsA("VehicleSeat") or not seat.Occupant or not seat.Occupant.Parent then return false end
	local victim = Players:GetPlayerFromCharacter(seat.Occupant.Parent)
	return if victim then Bounties.recordAssist(hunter, victim, kind) else false
end

function Bounties.claim(hunter: Player, victim: Player, source: string): boolean
	if not hunter or not victim or hunter == victim or not public(hunter) or not public(victim) then return false end
	local now = workspace:GetServerTimeNow()
	if (active[victim] or 0) <= now then return false end
	if source == "Duel" then
		if not require(script.Parent.Parent.Data.MultiplayerLobbyService).CanDamagePlayer(hunter, victim) then return false end
	elseif source == "Assist" then
		local bucket = contribs[victim]
		if not isValidAssistRecord(hunter, victim, if bucket then bucket[hunter] else nil, now, nil) then return false end
	else
		return false
	end
	mark(victim, 0); clearAttribution(victim)
	pay(hunter, "Bounty captured")
	return true
end

function Bounties.resolveAssist(victim: Player, filterKind: AssistKind?): boolean
	local now = workspace:GetServerTimeNow()
	if not victim or not public(victim) or (active[victim] or 0) <= now then return false end
	local bucket = contribs[victim]
	if not bucket then return false end
	local bestHunter: Player?, bestAt = nil, -math.huge
	for hunter, rec in bucket do
		if isValidAssistRecord(hunter, victim, rec, now, filterKind) then
			if rec.At > bestAt or (rec.At == bestAt and bestHunter ~= nil and hunter.UserId < bestHunter.UserId) then
				bestHunter, bestAt = hunter, rec.At
			end
		end
	end
	return if bestHunter then Bounties.claim(bestHunter, victim, "Assist") else false
end

function Bounties.recordPoliceHit(victim: Player?, lethal: boolean?): boolean
	local now = workspace:GetServerTimeNow()
	if not victim or not public(victim) or (active[victim] or 0) <= now then return false end
	policeHits[victim] = { At = now, Character = victim.Character }
	local hum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	if lethal == true or (hum ~= nil and hum.Health <= 0) then
		local paid = Bounties.resolveAssist(victim, nil)
		if not paid then mark(victim, 0); clearAttribution(victim) end
		return paid
	end
	return false
end

function Bounties.onVictimDied(victim: Player): boolean
	local now = workspace:GetServerTimeNow()
	local paid = false
	if (active[victim] or 0) > now then
		paid = Bounties.resolveAssist(victim, if isRecentPoliceHit(victim, now) then nil else "Trap")
		if not paid then mark(victim, 0) end
	end
	clearAttribution(victim)
	return paid
end

function Bounties.onCharacterReset(victim: Player) clearAttribution(victim) end

function Bounties.onPlayerModeChanged(p: Player)
	if not public(p) then
		clearHunterContributions(p)
		if active[p] ~= nil then mark(p, nil) end
		clearAttribution(p)
	end
	pruneIneligibleActive()
end

function Bounties.onPlayerRemoving(p: Player)
	boundPlayers[p] = nil; active[p] = nil
	clearAttribution(p); clearHunterContributions(p)
	pruneIneligibleActive()
end

local playersAny = Players :: any
if playersAny.PlayerAdded and type(playersAny.PlayerAdded.Connect) == "function" then playersAny.PlayerAdded:Connect(bindPlayer) end
for _, existing in Players:GetPlayers() do bindPlayer(existing) end
Players.PlayerRemoving:Connect(Bounties.onPlayerRemoving)
return Bounties
