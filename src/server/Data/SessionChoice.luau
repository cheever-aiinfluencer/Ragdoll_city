--!strict
-- A lobby code groups people on this server. Solo needs an actual reserved instance.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Teleport = game:GetService("TeleportService")
local Session = {}
local pending: { [Player]: TeleportOptions } = {}

local function failed(player: Player, options: TeleportOptions)
	if pending[player] ~= options then
		return
	end
	pending[player] = nil
	player:SetAttribute("CityModeError", "Transfer failed. Try again.")
end

function Session.init()
	Teleport.TeleportInitFailed:Connect(function(player, _, _, placeId)
		local request = pending[player]
		if request and placeId == game.PlaceId then
			failed(player, request)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
	end)
end

function Session.arrive(player: Player)
	if player:GetAttribute("CityMode") then
		return
	end
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		local join = player:GetJoinData()
		local data = join.TeleportData
		if join.SourcePlaceId == game.PlaceId and type(data) == "table" and data.SoloUser == player.UserId then
			player:SetAttribute("CityMode", "Solo")
			return
		end
	end
	local function route()
		if player:GetAttribute("CityNewVisitor") == true and not player:GetAttribute("CityMode") then
			player:SetAttribute("CityMode", "Passive")
		end
	end
	if player:GetAttribute("CityNewVisitor") == nil then
		player:GetAttributeChangedSignal("CityNewVisitor"):Once(route)
	else
		route()
	end
end

local function transfer(player: Player, reserve: boolean)
	if RunService:IsStudio() then
		if #Players:GetPlayers() == 1 then
			player:SetAttribute("CityMode", "Solo")
		else
			player:SetAttribute("CityModeError", "Solo preview requires a one-player Studio test.")
		end
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = reserve
	if reserve then
		options:SetTeleportData({ SoloUser = player.UserId })
	end
	pending[player] = options
	task.delay(30, failed, player, options)
	local ok = pcall(function()
		Teleport:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		failed(player, options)
	end
end

function Session.handle(player: Player, action: string, state: any, apply: (Player, any) -> (), sync: (Player) -> ())
	if action == "Sync" then
		return false
	end
	local mode = player:GetAttribute("CityMode")
	if pending[player] then
		return true
	end
	player:SetAttribute("CityModeError", nil)
	local remaining = (player:GetAttribute("DuelUntil") or 0) - workspace:GetServerTimeNow()
	if remaining > 0 then
		player:SetAttribute("CityModeError", "Duel active • wait " .. math.ceil(remaining) .. "s")
		return true
	end
	if action == "PlaySolo" then
		if mode ~= "Solo" then
			transfer(player, true)
			if player:GetAttribute("CityMode") == "Solo" then
				state.PvPEnabled = false
				apply(player, state)
				sync(player)
			end
		end
	elseif action == "PlayPvP" or action == "PlayPassive" then
		if mode == "Solo" and not RunService:IsStudio() then
			-- Always require fresh consent before disabling a shield on a new server.
			transfer(player, false)
			return true
		end
		state.PvPEnabled = action == "PlayPvP"
		if state.PvPEnabled then
			state.SafeShieldUntil, state.ShieldNotifiedExpired = 0, true
		end
		apply(player, state)
		player:SetAttribute("CityMode", if state.PvPEnabled then "PvP" else "Passive")
		sync(player)
	else
		return not mode or mode == "Solo"
	end
	return true
end

return Session
