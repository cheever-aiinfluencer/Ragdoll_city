--!strict
-- Server-authoritative stunt recap, throttled crowd cheers, NPC celebrations & one-tap solo/co-op rematch.
-- Rewards stay strictly unchanged (no bonus cash on rematch accept/retry).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)

export type StuntSummary = {
	Title: string, Kind: "Chain" | "Ramp" | "AirPark" | "Clipboard",
	Steps: number, Pos: Vector3?, RetryCF: CFrame?, RewardCash: number?,
}
export type RematchDeps = { GetPartyMemberUserIds: ((Player) -> { number })?, Celebrate: ((Vector3, Player?, number?) -> number)? }
type RecentStunt = { At: number, Pos: Vector3, RetryCF: CFrame }
type RematchOffer = {
	Id: string, Title: string, RetryCF: CFrame, Participants: { number },
	Ready: { [number]: boolean }, ExpiresAt: number, Launched: boolean, IsCoop: boolean,
}

local RECAP_TTL, OFFER_TTL, CHEER_COOLDOWN = 6.0, 12.0, 4.0
local COOP_PAIR_WINDOW, COOP_PAIR_RANGE, ACTION_RATE_LIMIT = 10.0, 95.0, 0.8

local StuntRematchService = {}
local depsRef: RematchDeps = {}
local activeOfferByUid: { [number]: RematchOffer }, offersById: { [string]: RematchOffer } = {}, {}
local recentByUid: { [number]: RecentStunt } = {}
local lastCheerAt: { [number]: number }, lastActionAt: { [number]: number }, boundPlayers: { [Player]: boolean } = {}, {}, {}
local offerSeq, recapSeq, cheerSeq, initialized = 0, 0, 0, false

local function serverNow(): number return workspace:GetServerTimeNow() end
local function isSolo(p: Player): boolean return p:GetAttribute("CityMode") == "Solo" or p:GetAttribute("SoloSandbox") == true end
local function lobbyKey(p: Player): string local c = p:GetAttribute("LobbyCode"); return if type(c) == "string" then c else "" end
local function getRoot(p: Player): BasePart?
	local ch = p.Character; local r = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	return if r and r:IsA("BasePart") then r else nil
end
local function canParticipate(p: Player?): boolean
	if not p or p.Parent ~= Players then return false end
	local ch = p.Character; local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	if not hum or hum.Health <= 0 or not getRoot(p) or ch:GetAttribute("IsRagdolled") == true or ch:GetAttribute("GrabbedByUserId") ~= nil then return false end
	local duel = p:GetAttribute("DuelUntil")
	return not (type(duel) == "number" and duel > serverNow())
end
local function safeLookCF(root: BasePart?, fallbackPos: Vector3): CFrame
	if not root then return CFrame.new(fallbackPos) end
	local lv = root.CFrame.LookVector; local flat = Vector3.new(lv.X, 0, lv.Z)
	return CFrame.lookAt(root.Position, root.Position + (if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)))
end
local function clearRematchAttrs(p: Player)
	if p.Parent ~= Players then return end
	p:SetAttribute("StuntRematchId", nil); p:SetAttribute("StuntRematchLabel", nil); p:SetAttribute("StuntRematchUntil", nil); p:SetAttribute("StuntRematchReady", nil)
end
local function clearAllAttrs(p: Player)
	clearRematchAttrs(p)
	if p.Parent == Players then p:SetAttribute("StuntRecapTitle", nil); p:SetAttribute("StuntRecapMeta", nil); p:SetAttribute("StuntRecapUntil", nil) end
end
local function countReady(offer: RematchOffer): number
	local n = 0; for _, uid in offer.Participants do if offer.Ready[uid] then n += 1 end end; return n
end
local function syncOffer(offer: RematchOffer)
	local readyN, totalN = countReady(offer), #offer.Participants
	for _, uid in offer.Participants do
		local p = Players:GetPlayerByUserId(uid)
		if p and p.Parent == Players and activeOfferByUid[uid] == offer then
			local isR = offer.Ready[uid] == true
			local label = if not offer.IsCoop then "RETRY STUNT"
				elseif isR then string.format("WAITING %d/%d", readyN, totalN)
				elseif readyN > 0 then string.format("JOIN REMATCH %d/%d", readyN, totalN)
				else "CO-OP REMATCH"
			p:SetAttribute("StuntRematchId", offer.Id); p:SetAttribute("StuntRematchLabel", label)
			p:SetAttribute("StuntRematchUntil", offer.ExpiresAt); p:SetAttribute("StuntRematchReady", isR)
		end
	end
end
local function destroyOffer(offer: RematchOffer, reason: string?)
	if offersById[offer.Id] ~= offer then return end
	offersById[offer.Id] = nil
	for _, uid in offer.Participants do
		if activeOfferByUid[uid] == offer then
			activeOfferByUid[uid] = nil
			local p = Players:GetPlayerByUserId(uid)
			if p then
				clearRematchAttrs(p)
				if reason and reason ~= "" and p.Parent == Players then Remotes.get(Remotes.Names.ToastEvent):FireClient(p, reason, "Info") end
			end
		end
	end
end
local function findCoopPartners(player: Player, pos: Vector3, now: number): { number }
	local out: { number } = { player.UserId }
	if isSolo(player) then return out end
	local myLobby, seen = lobbyKey(player), { [player.UserId] = true }
	local function tryAdd(uid: number)
		if seen[uid] or #out >= 4 then return end
		local other = Players:GetPlayerByUserId(uid)
		if other and not isSolo(other) and lobbyKey(other) == myLobby and canParticipate(other) then seen[uid] = true; table.insert(out, uid) end
	end
	if depsRef.GetPartyMemberUserIds then for _, uid in depsRef.GetPartyMemberUserIds(player) do tryAdd(uid) end end
	if #out < 2 then
		for uid, rec in recentByUid do
			if not seen[uid] and (now - rec.At) <= COOP_PAIR_WINDOW and (rec.Pos - pos).Magnitude <= COOP_PAIR_RANGE then tryAdd(uid) end
		end
	end
	return out
end
local function stagePlayerAt(p: Player, targetCF: CFrame)
	local ch = p.Character; local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil; local root = getRoot(p)
	if not ch or not hum or not root then return end
	local seat = hum.SeatPart
	if seat and seat:IsA("VehicleSeat") then
		local veh = seat:FindFirstAncestorOfClass("Model")
		local ownerUid = if veh then veh:GetAttribute("OwnerUserId") else nil
		if veh and veh:GetAttribute("VehicleId") and (ownerUid == nil or ownerUid == p.UserId) then
			for _, part in veh:GetDescendants() do if part:IsA("BasePart") then part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end end
			veh:PivotTo(targetCF + Vector3.new(0, 1.2, 0)); return
		end
	end
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	ch:PivotTo(targetCF + Vector3.new(0, 1.5, 0))
end
local function launchOffer(offer: RematchOffer)
	if offer.Launched then return end
	local eligible: { Player }, baseLobby: string? = {}, nil
	for _, uid in offer.Participants do
		local p = Players:GetPlayerByUserId(uid)
		if (not offer.IsCoop or offer.Ready[uid]) and canParticipate(p) and p then
			if offer.IsCoop then
				if isSolo(p) then continue end
				local lk = lobbyKey(p); if baseLobby == nil then baseLobby = lk elseif lk ~= baseLobby then continue end
			end
			table.insert(eligible, p)
		end
	end
	if offer.IsCoop and #eligible < 2 then destroyOffer(offer, "Co-op rematch cancelled (need 2 ready players)."); return
	elseif #eligible < 1 then destroyOffer(offer, nil); return end
	offer.Launched = true
	local now, n = serverNow(), #eligible
	for i, p in eligible do
		stagePlayerAt(p, offer.RetryCF * CFrame.new((i - (n + 1) * 0.5) * 6.5, 0, 0))
		p:SetAttribute("StuntRecapTitle", if offer.IsCoop then "CO-OP REMATCH • GO!" else "STUNT RETRY • GO!")
		p:SetAttribute("StuntRecapMeta", if offer.IsCoop then string.format("%d players staged • %s", n, offer.Title) else offer.Title)
		p:SetAttribute("StuntRecapUntil", now + 3.2)
	end
	destroyOffer(offer, nil)
end
local function bindPlayer(p: Player)
	if boundPlayers[p] then return end
	boundPlayers[p] = true
	local function onCancel() StuntRematchService.CancelForPlayer(p, nil) end
	p:GetAttributeChangedSignal("CityMode"):Connect(onCancel)
	p:GetAttributeChangedSignal("LobbyCode"):Connect(onCancel)
	p:GetAttributeChangedSignal("DuelUntil"):Connect(function() local d = p:GetAttribute("DuelUntil"); if type(d) == "number" and d > serverNow() then onCancel() end end)
	p.CharacterAdded:Connect(onCancel)
end

function StuntRematchService.OnStuntCompleted(player: Player?, summary: StuntSummary)
	if not player or not canParticipate(player) then return end
	bindPlayer(player)
	local now, srvNow, root = os.clock(), serverNow(), getRoot(player)
	local pos = summary.Pos or (if root then root.Position else Vector3.new(0, 4, 0))
	local retryCF = summary.RetryCF or safeLookCF(root, pos)
	local steps, title = math.max(1, math.floor(summary.Steps or 1)), string.sub(summary.Title, 1, 44)
	recentByUid[player.UserId] = { At = now, Pos = pos, RetryCF = retryCF }
	local participants = findCoopPartners(player, pos, now)
	local isCoop, tier = #participants >= 2, if #participants >= 2 or steps >= 4 then 3 elseif steps >= 2 then 2 else 1
	local cheerCount = 0
	if now - (lastCheerAt[player.UserId] or -99) >= CHEER_COOLDOWN then
		lastCheerAt[player.UserId] = now; cheerSeq += 1
		if depsRef.Celebrate then cheerCount = depsRef.Celebrate(pos, player, tier) end
		for _, uid in participants do local p = Players:GetPlayerByUserId(uid); if p and p.Parent == Players then p:SetAttribute("StuntCheerTier", tier); p:SetAttribute("StuntCheerSeq", cheerSeq) end end
	end
	local metaParts: { string } = {}
	if steps >= 2 then table.insert(metaParts, string.format("%d-step chain", steps)) end
	if type(summary.RewardCash) == "number" and summary.RewardCash > 0 then table.insert(metaParts, string.format("+$%d", math.floor(summary.RewardCash))) end
	if isCoop then table.insert(metaParts, string.format("Co-op (%d)", #participants)) elseif cheerCount > 0 then table.insert(metaParts, string.format("%d cheering", cheerCount)) end
	local meta = if #metaParts > 0 then table.concat(metaParts, " • ") else "Stunt cleared"
	if activeOfferByUid[player.UserId] then destroyOffer(activeOfferByUid[player.UserId], nil) end
	offerSeq += 1; recapSeq += 1
	local offerId = "Rematch_" .. tostring(offerSeq)
	local offer: RematchOffer = { Id = offerId, Title = title, RetryCF = retryCF, Participants = participants, Ready = {}, ExpiresAt = srvNow + OFFER_TTL, Launched = false, IsCoop = isCoop }
	offersById[offerId] = offer
	for _, uid in participants do
		if activeOfferByUid[uid] and activeOfferByUid[uid] ~= offer then destroyOffer(activeOfferByUid[uid], nil) end
		activeOfferByUid[uid] = offer
		local p = Players:GetPlayerByUserId(uid)
		if p and p.Parent == Players then
			p:SetAttribute("StuntRecapTitle", title); p:SetAttribute("StuntRecapMeta", meta)
			p:SetAttribute("StuntRecapUntil", srvNow + (if isCoop then OFFER_TTL else RECAP_TTL)); p:SetAttribute("StuntRecapToken", recapSeq)
		end
	end
	syncOffer(offer)
	task.delay(OFFER_TTL + 0.1, function() if offersById[offerId] == offer and not offer.Launched then destroyOffer(offer, nil) end end)
end

function StuntRematchService.HandleAction(player: Player, action: string, payload: { [string]: any }?)
	if player.Parent ~= Players then return end
	local now = os.clock(); if now - (lastActionAt[player.UserId] or -99) < ACTION_RATE_LIMIT then return end
	lastActionAt[player.UserId] = now
	local offer = activeOfferByUid[player.UserId]
	if not offer or offersById[offer.Id] ~= offer or offer.Launched then clearRematchAttrs(player); return end
	local reqId = if payload and type(payload.OfferId) == "string" then payload.OfferId else nil
	if reqId and reqId ~= "" and reqId ~= offer.Id then return end
	if serverNow() >= offer.ExpiresAt then destroyOffer(offer, nil); return end
	if action == "CancelStuntRematch" then StuntRematchService.CancelForPlayer(player, if offer.IsCoop then player.Name .. " cancelled the stunt rematch." else nil); return end
	if action ~= "TriggerStuntRematch" then return end
	if not canParticipate(player) then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Finish combat or stand up before retrying!", "Info"); return end
	offer.Ready[player.UserId] = true
	if not offer.IsCoop or countReady(offer) >= 2 then launchOffer(offer) else syncOffer(offer) end
end
function StuntRematchService.CancelForPlayer(player: Player, notice: string?)
	local offer = activeOfferByUid[player.UserId]
	if not offer then clearRematchAttrs(player); return end
	if not offer.IsCoop or #offer.Participants <= 2 then destroyOffer(offer, notice); return end
	local idx = table.find(offer.Participants, player.UserId); if idx then table.remove(offer.Participants, idx) end
	offer.Ready[player.UserId] = nil; activeOfferByUid[player.UserId] = nil; clearRematchAttrs(player)
	if #offer.Participants < 2 then destroyOffer(offer, notice) else syncOffer(offer) end
end
function StuntRematchService.ClearPlayer(player: Player)
	StuntRematchService.CancelForPlayer(player, nil)
	recentByUid[player.UserId], lastCheerAt[player.UserId], lastActionAt[player.UserId] = nil, nil, nil
	clearAllAttrs(player)
end
function StuntRematchService.Init(deps: RematchDeps?)
	if deps then depsRef = deps end
	if initialized then return end
	initialized = true
	for _, p in Players:GetPlayers() do bindPlayer(p) end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(p: Player) boundPlayers[p] = nil; StuntRematchService.ClearPlayer(p) end)
end

return StuntRematchService
