--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Chat = game:GetService("TextChatService")
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Breach = require(script.Parent.Parent.Breaches.ChaosBreachService)
local Economy = require(script.Parent.Parent.Data.ProgressionAndCrates)
local Board = require(script.Parent.SaturdayBoard)
local Live = {}
local modes = { boss = "GiantMutantBreach", zero = "ZeroGOutage", meteor = "MeteorStrike" }
local initialized = false
local cooldown = 0
local lastRain = -math.huge
function Live.canRun(p: Player): (boolean, string)
	if p.Parent ~= Players then
		return false, "Disconnected"
	end
	if Run:IsStudio() and #Players:GetPlayers() == 1 then
		return true, "Solo Studio preview"
	end
	if game.CreatorType ~= Enum.CreatorType.User or game.CreatorId <= 0 or game.CreatorId ~= p.UserId then
		return false, "Creator only"
	end
	if Run:IsStudio() then
		return true, "Creator Studio preview"
	end
	local open = Board.window(os.time())
	return open, "Saturday 18:00 to 19:00 UTC"
end
function Live.run(p: Player, key: string): (boolean, string)
	local allowed, reason = Live.canRun(p)
	if not allowed then
		return false, reason
	end
	if os.clock() < cooldown then
		return false, "Please wait 30 seconds between events"
	end
	local mode = modes[key]
	if not mode and key ~= "rain" and key ~= "banner" then
		return false, "/citylive rain | boss | zero | meteor | banner"
	end
	if key == "rain" and os.time() - lastRain < 3600 then
		return false, "Money rain already awarded this hour"
	end
	cooldown = os.clock() + 30
	if mode then
		if not Breach.TriggerBreach(mode, p) then
			cooldown = 0
			return false, "Wait until the current city event ends"
		end
	elseif key == "rain" then
		lastRain = os.time()
		for _, player in Players:GetPlayers() do
			local pos = if player.Character then player.Character:GetPivot().Position + Vector3.yAxis * 7 else nil
			Economy.AwardCash(player, 50, pos, "Money Rain")
		end
		Remotes.get(Remotes.Names.ToastEvent):FireAllClients("MONEY RAIN • +$50", "Reward")
	else
		Remotes.get(Remotes.Names.ToastEvent):FireAllClients("CITY LIVE • Meet on Main Street!", "Alert")
	end
	return true, "Started"
end
function Live.Init()
	if initialized then
		return
	end
	initialized = true
	Board.start()
	local command = Instance.new("TextChatCommand")
	command.Name, command.PrimaryAlias, command.AutocompleteVisible = "CityLive", "/citylive", false
	command.Triggered:Connect(function(source, text)
		local p = Players:GetPlayerByUserId(source.UserId)
		if not p then
			return
		end
		local key = string.lower(text):match("^/citylive%s+(%a+)%s*$") or ""
		local ok, msg = Live.run(p, key)
		if not ok then
			Remotes.get(Remotes.Names.ToastEvent):FireClient(p, msg, "Info")
		end
	end)
	command.Parent = Chat
	local function grantConsole(player: Player)
		local preview = Run:IsStudio() and #Players:GetPlayers() == 1
		local creator = game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
		player:SetAttribute("CityLiveConsole", preview or creator)
	end
	Players.PlayerAdded:Connect(grantConsole)
	for _, player in Players:GetPlayers() do grantConsole(player) end
	Remotes.get(Remotes.Names.RequestCityLive).OnServerEvent:Connect(function(player, action, payload)
		if type(action) ~= "string" then return end
		if string.sub(action, 1, 6) == "Admin:" and #action <= 36 then
			require(script.Parent.CreatorAdminService).HandleRequest(player, string.sub(action, 7), payload)
			return
		end
		if #action > 8 or not Live.canRun(player) then return end
		local ok, message = Live.run(player, action)
		if not ok then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, message, "Info") end
	end)
end
return Live
