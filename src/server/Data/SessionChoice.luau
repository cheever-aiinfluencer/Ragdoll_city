--!strict
-- A lobby code groups people on this server. Solo needs an actual reserved instance.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Teleport = game:GetService("TeleportService")
local Session = {}
local pending: { [Player]: TeleportOptions } = {}

local function failed(player: Player, options: TeleportOptions)
	if pending[player] ~= options then return end
	pending[player] = nil
	player:SetAttribute("CityModeError", "Solo unavailable. Retry or play in this city.")
end

function Session.init()
	Teleport.TeleportInitFailed:Connect(function(player, _, _, placeId)
		local request = pending[player]
		if request and placeId == game.PlaceId then failed(player, request) end
	end)
	Players.PlayerRemoving:Connect(function(player) pending[player] = nil end)
end

function Session.arrive(player: Player)
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		local join = player:GetJoinData()
		local data = join.TeleportData
		if join.SourcePlaceId == game.PlaceId and type(data) == "table" and data.SoloUser == player.UserId then
			player:SetAttribute("CityMode", "Solo")
		end
	end
end

local function solo(player: Player)
	if RunService:IsStudio() then
		if #Players:GetPlayers() == 1 then
			player:SetAttribute("CityMode", "Solo")
		else
			player:SetAttribute("CityModeError", "Solo preview requires a one-player Studio test.")
		end
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({ SoloUser = player.UserId })
	pending[player] = options
	task.delay(30, failed, player, options)
	local ok = pcall(function()
		Teleport:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then failed(player, options) end
end

function Session.handle(player: Player, action: string, state: any, apply: (Player, any) -> (), sync: (Player) -> ())
	if action == "Sync" then return false end
	local mode = player:GetAttribute("CityMode")
	if mode then
		return mode == "Solo" or action == "PlaySolo" or action == "PlayPvP" or action == "PlayPassive"
	end
	if pending[player] then return true end
	player:SetAttribute("CityModeError", nil)
	if action == "PlaySolo" then
		solo(player)
	elseif action == "PlayPvP" or action == "PlayPassive" then
		state.PvPEnabled = action == "PlayPvP"
		if state.PvPEnabled then state.SafeShieldUntil, state.ShieldNotifiedExpired = 0, true end
		apply(player, state)
		player:SetAttribute("CityMode", if state.PvPEnabled then "PvP" else "Passive")
		sync(player)
	end
	return true
end

return Session
