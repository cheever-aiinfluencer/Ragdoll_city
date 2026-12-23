--!strict
-- Pass B Multiplayer Lobby Service: Public/Private 6-char code rooms, Passive-default PvP & 3-min Safe Shield.

local Session = require(script.Parent.SessionChoice)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

export type LobbyDeps = { PartyCoopService: any? }
type PlayerLobbyState = {
	LobbyMode: "Public" | "Private", LobbyCode: string?, PvPEnabled: boolean,
	SafeShieldUntil: number, ShieldNotifiedExpired: boolean,
}
type PrivateLobby = { Code: string, HostUserId: number, Members: { number } }

local CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local CODE_LENGTH, MAX_LOBBY_MEMBERS, SAFE_SHIELD_SEC, RATE_LIMIT_SEC = 6, 4, 180, 0.35

local MultiplayerLobbyService = {}
local depsRef: LobbyDeps = {}
local playerStates: { [number]: PlayerLobbyState } = {}
local privateLobbies: { [string]: PrivateLobby } = {}
local rateLimits: { [Player]: number } = {}
local rng = Random.new()
local initialized = false
local function toast(p: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(p, msg, accent)
end
local function toastLobby(lobby: PrivateLobby, msg: string, accent: "Info" | "Reward" | "Alert")
	for _, uid in lobby.Members do local p = Players:GetPlayerByUserId(uid); if p then toast(p, msg, accent) end end
end
local function getShieldRemaining(state: PlayerLobbyState): number
	if state.SafeShieldUntil <= 0 then return 0 end
	local rem = math.ceil(state.SafeShieldUntil - os.clock())
	return if rem > 0 then rem else 0
end
local function applyAttributes(player: Player, state: PlayerLobbyState)
	player:SetAttribute("PvPEnabled", state.PvPEnabled)
	player:SetAttribute("PvPSafeShield", getShieldRemaining(state) > 0)
	player:SetAttribute("LobbyCode", state.LobbyCode or "")
end
local function ensureState(player: Player): PlayerLobbyState
	local state = playerStates[player.UserId]
	if state then return state end
	local created: PlayerLobbyState = {
		LobbyMode = "Public", LobbyCode = nil, PvPEnabled = false,
		SafeShieldUntil = os.clock() + SAFE_SHIELD_SEC, ShieldNotifiedExpired = false,
	}
	playerStates[player.UserId] = created; applyAttributes(player, created)
	return created
end

function MultiplayerLobbyService.GetSnapshot(player: Player): Types.LobbyStateSnapshot
	local state = ensureState(player)
	local names: { string }, isHost = {}, false
	local lobby = if state.LobbyCode then privateLobbies[state.LobbyCode] else nil
	if lobby then
		isHost = lobby.HostUserId == player.UserId
		for _, uid in lobby.Members do
			local m = Players:GetPlayerByUserId(uid)
			table.insert(names, if m then m.Name else "Player")
		end
	else
		table.insert(names, player.Name)
	end
	return {
		LobbyMode = state.LobbyMode, LobbyCode = state.LobbyCode, MemberNames = names,
		IsHost = isHost, PvPEnabled = state.PvPEnabled, SafeShieldRemainingSec = getShieldRemaining(state),
	}
end

local function syncPlayer(player: Player)
	if player.Parent then Remotes.get(Remotes.Names.LobbyStateSync):FireClient(player, MultiplayerLobbyService.GetSnapshot(player)) end
end
local function syncLobbyMembers(lobby: PrivateLobby)
	for _, uid in lobby.Members do local m = Players:GetPlayerByUserId(uid); if m then syncPlayer(m) end end
end

local function generateUniqueCode(): string
	local n = #CODE_ALPHABET
	for _ = 1, 32 do
		local chars = table.create(CODE_LENGTH)
		for i = 1, CODE_LENGTH do
			local idx = rng:NextInteger(1, n)
			chars[i] = string.sub(CODE_ALPHABET, idx, idx)
		end
		local code = table.concat(chars)
		if not privateLobbies[code] then return code end
	end
	return string.format("LB%04d", rng:NextInteger(1000, 9999))
end

local function leavePrivateLobby(player: Player, silent: boolean?)
	local state = playerStates[player.UserId]
	if not state or not state.LobbyCode then return end
	local code = state.LobbyCode
	state.LobbyMode, state.LobbyCode = "Public", nil
	applyAttributes(player, state)

	local lobby = privateLobbies[code]
	if not lobby then return end
	local idx = table.find(lobby.Members, player.UserId)
	if idx then table.remove(lobby.Members, idx) end
	if #lobby.Members == 0 then privateLobbies[code] = nil; return end
	if lobby.HostUserId == player.UserId then
		lobby.HostUserId = lobby.Members[1]
		local newHost = Players:GetPlayerByUserId(lobby.HostUserId)
		if newHost and not silent then toast(newHost, "You are now Host of Private Lobby " .. code .. ".", "Info") end
	end
	if not silent then toastLobby(lobby, string.format("%s left Private Lobby %s.", player.Name, code), "Info") end
	syncLobbyMembers(lobby)
end

local function sanitizeCode(raw: unknown): string?
	if type(raw) ~= "string" or #raw == 0 or #raw > 32 or utf8.len(raw) == nil then return nil end
	local cleaned = string.upper((string.gsub(raw, "[%s%-]+", "")))
	return if #cleaned == CODE_LENGTH and string.match(cleaned, "^[A-Z0-9]+$") ~= nil then cleaned else nil
end

local function handleLobbyAction(player: Player, action: unknown, payload: unknown)
	if type(action) ~= "string" or (payload ~= nil and type(payload) ~= "table") then return end
	local now = os.clock()
	if action ~= "Sync" then
		if now - (rateLimits[player] or 0) < RATE_LIMIT_SEC then return end
		rateLimits[player] = now
	end
	local state = ensureState(player)
	if Session.handle(player, action, state, applyAttributes, syncPlayer) then return end
	local data = (if type(payload) == "table" then payload else {}) :: { [string]: any }

	if action == "Sync" then
		syncPlayer(player)
	elseif action == "PublicServer" then
		leavePrivateLobby(player, false)
		state.LobbyMode, state.LobbyCode = "Public", nil
		applyAttributes(player, state); toast(player, "Switched to Public Server mode.", "Info"); syncPlayer(player)
	elseif action == "CreatePrivateLobby" then
		leavePrivateLobby(player, true)
		local code = generateUniqueCode()
		privateLobbies[code] = { Code = code, HostUserId = player.UserId, Members = { player.UserId } }
		state.LobbyMode, state.LobbyCode = "Private", code
		applyAttributes(player, state)
		if depsRef.PartyCoopService and type(depsRef.PartyCoopService.OnPrivateLobbyCreated) == "function" then
			pcall(depsRef.PartyCoopService.OnPrivateLobbyCreated, player, code)
		end
		toast(player, "Private Lobby created! Code: " .. code, "Reward"); syncPlayer(player)
	elseif action == "JoinLobbyCode" then
		local code = sanitizeCode(data.Code)
		if not code then toast(player, "Enter a valid 6-character lobby code.", "Info"); return end
		local target = privateLobbies[code]
		if not target then toast(player, "Lobby code not found on this server.", "Info"); return end
		if state.LobbyCode == code then toast(player, "You are already in Private Lobby " .. code .. ".", "Info"); return end
		if #target.Members >= MAX_LOBBY_MEMBERS then toast(player, "Private Lobby " .. code .. " is full (max 4).", "Info"); return end
		leavePrivateLobby(player, true)
		table.insert(target.Members, player.UserId)
		state.LobbyMode, state.LobbyCode = "Private", code
		applyAttributes(player, state)
		toastLobby(target, string.format("%s joined Private Lobby %s! (%d/%d)", player.Name, code, #target.Members, MAX_LOBBY_MEMBERS), "Reward")
		syncLobbyMembers(target)
	elseif action == "TogglePvP" then
		if state.PvPEnabled then
			state.PvPEnabled = false; applyAttributes(player, state)
			toast(player, "PvP OFF — Passive Mode enabled.", "Info")
		else
			local hadShield = getShieldRemaining(state) > 0
			state.PvPEnabled = true
			if hadShield then state.SafeShieldUntil, state.ShieldNotifiedExpired = 0, true end
			applyAttributes(player, state)
			toast(player, if hadShield then "PvP ON — Safe Shield opted out." else "PvP ON — You can duel other PvP players.", "Alert")
		end
		player:SetAttribute("CityMode", if state.PvPEnabled then "PvP" else "Passive")
		syncPlayer(player)
	end
end

function MultiplayerLobbyService.CanDamagePlayer(attacker: Player, victim: Player): boolean
	if attacker == victim or attacker.Parent ~= Players or victim.Parent ~= Players then return false end
	local aState, vState = playerStates[attacker.UserId], playerStates[victim.UserId]
	if not aState or not vState or not aState.PvPEnabled or not vState.PvPEnabled then return false end
	if getShieldRemaining(aState) > 0 or getShieldRemaining(vState) > 0 then return false end
	return aState.LobbyCode == vState.LobbyCode
end

function MultiplayerLobbyService.OnPlayerAdded(player: Player)
	Session.arrive(player)
	ensureState(player); task.defer(syncPlayer, player)
end
function MultiplayerLobbyService.OnPlayerRemoving(player: Player)
	rateLimits[player] = nil; leavePrivateLobby(player, false); playerStates[player.UserId] = nil
end

function MultiplayerLobbyService.Init(deps: LobbyDeps?)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	Session.init()
	Remotes.get(Remotes.Names.RequestLobbyAction).OnServerEvent:Connect(handleLobbyAction)
	Players.PlayerAdded:Connect(MultiplayerLobbyService.OnPlayerAdded)
	Players.PlayerRemoving:Connect(MultiplayerLobbyService.OnPlayerRemoving)
	for _, p in Players:GetPlayers() do MultiplayerLobbyService.OnPlayerAdded(p) end
	task.spawn(function()
		while task.wait(1) do
			for _, player in Players:GetPlayers() do
				local state = playerStates[player.UserId]
				if not state then continue end
				if getShieldRemaining(state) > 0 then
					syncPlayer(player)
				elseif not state.ShieldNotifiedExpired and state.SafeShieldUntil > 0 then
					state.SafeShieldUntil, state.ShieldNotifiedExpired = 0, true
					applyAttributes(player, state); syncPlayer(player)
					toast(player, "3-min PvP Safe Shield expired (Passive Mode still active).", "Info")
				end
			end
		end
	end)
end
return MultiplayerLobbyService
