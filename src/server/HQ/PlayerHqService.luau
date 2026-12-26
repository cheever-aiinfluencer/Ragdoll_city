--!strict
-- Phase B: Server-authoritative Public Street HQ ownership, customization, TextService filtering & saved Vehicle Style.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local HqPadBuilder = require(script.Parent:WaitForChild("HqPadBuilder", 10) :: ModuleScript)

export type HqDeps = {
	ProfileService: any,
	StuntClipboard: any?,
	AnalyticsTracker: any?,
	OnProfileUpdated: ((Player) -> ())?,
}

local PlayerHqService = {}
local deps: HqDeps = { ProfileService = nil }
local initialized = false
local plotModels: { Model } = {}
local plotOwners: { [number]: Player } = {}
local playerPlot: { [Player]: number } = {}
local rateLimit: { [Player]: number } = {}

local function filterPlayerText(player: Player, raw: string, fallback: string, maxLen: number): string
	local trimmed = string.match(string.gsub(raw, "[%c]", ""), "^%s*(.-)%s*$") or ""
	if #trimmed == 0 then return fallback end
	if #trimmed > maxLen then trimmed = string.sub(trimmed, 1, maxLen) end
	local ok, res = pcall(function()
		local filterResult = TextService:FilterStringAsync(trimmed, player.UserId)
		return filterResult:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(res) == "string" and #res > 0 then
		return string.sub(res, 1, maxLen)
	end
	return trimmed
end

local function countTrophies(profile: Types.PlayerProfileV1?): number
	local n = 0
	if profile and profile.UnlockedTrophies then
		for _, v in profile.UnlockedTrophies do
			if v then n += 1 end
		end
	end
	return n
end

local function rebuildPlot(plotIdx: number)
	local model = plotModels[plotIdx]
	if not model then return end
	local owner = plotOwners[plotIdx]
	if not owner or not owner.Parent then
		HqPadBuilder.ApplyOwnerState(model, nil, 1, nil, nil, 0)
		return
	end
	local profile = deps.ProfileService.GetProfile(owner)
	local data = deps.ProfileService.GetHqPlot(owner)
	local vStyle = deps.ProfileService.GetVehicleStyle(owner)
	local rank = if profile and profile.StreetRank then profile.StreetRank else 1
	HqPadBuilder.ApplyOwnerState(model, owner.DisplayName, rank, data, vStyle, countTrophies(profile))
end

function PlayerHqService.SyncPlayer(player: Player)
	if not player.Parent or not deps.ProfileService then return end
	local profile = deps.ProfileService.GetProfile(player)
	local rank, title, xp, nextXp = deps.ProfileService.GetStreetRankInfo(player)
	local snap: Types.HqSnapshot = {
		PlotIndex = playerPlot[player],
		Data = deps.ProfileService.GetHqPlot(player),
		VehicleStyle = deps.ProfileService.GetVehicleStyle(player),
		StreetRank = rank,
		StreetRankTitle = title,
		StreetXp = xp,
		NextRankXp = nextXp,
		UnlockedTrophies = if profile and profile.UnlockedTrophies then table.clone(profile.UnlockedTrophies) else {},
	}
	Remotes.get(Remotes.Names.HqStateSync):FireClient(player, snap)
end

local function claimPlot(player: Player, targetIdx: number?): boolean
	local chosen = targetIdx
	if chosen and (plotOwners[chosen] ~= nil and plotOwners[chosen] ~= player) then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "That Street HQ lot is already owned!", "Alert")
		return false
	end
	if not chosen then
		for i = 1, #plotModels do
			if plotOwners[i] == nil then chosen = i; break end
		end
	end
	if not chosen or not plotModels[chosen] then return false end
	local prev = playerPlot[player]
	if prev and prev ~= chosen then
		plotOwners[prev] = nil
		rebuildPlot(prev)
	end
	plotOwners[chosen] = player
	playerPlot[player] = chosen
	deps.ProfileService.UnlockTrophy(player, "FirstHqClaim")
	rebuildPlot(chosen)
	PlayerHqService.SyncPlayer(player)
	if deps.AnalyticsTracker and type(deps.AnalyticsTracker.LogRetentionEvent) == "function" then
		deps.AnalyticsTracker.LogRetentionEvent(player, "Retention_HqClaimed", chosen)
	end
	return true
end

local function spendCash(player: Player, cost: number): boolean
	if cost <= 0 then return true end
	local profile = deps.ProfileService.GetProfile(player)
	local sState = if deps.StuntClipboard and deps.StuntClipboard.GetPlayerState then deps.StuntClipboard.GetPlayerState(player) else nil
	local cash = math.max(if profile then profile.Cash else 0, if sState and type(sState.Cash) == "number" then sState.Cash else 0)
	if cash < cost then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, string.format("Need $%d cash!", cost), "Alert")
		return false
	end
	local nextCash = cash - cost
	deps.ProfileService.SetCash(player, nextCash)
	if sState then
		sState.Cash = nextCash
		if deps.StuntClipboard and deps.StuntClipboard.SyncPlayer then deps.StuntClipboard.SyncPlayer(player) end
	end
	return true
end

local function handleHqAction(player: Player, action: unknown, payload: unknown)
	if typeof(action) ~= "string" or not player.Parent then return end
	local now = os.clock()
	if action ~= "Sync" and now - (rateLimit[player] or 0) < 0.2 then return end
	rateLimit[player] = now
	if action == "Sync" then
		PlayerHqService.SyncPlayer(player)
		return
	end
	local tbl = if typeof(payload) == "table" then payload :: { [string]: any } else {}
	local data = deps.ProfileService.GetHqPlot(player)
	local changed = false

	if action == "ClaimPad" and typeof(tbl.PlotIndex) == "number" then
		claimPlot(player, math.floor(tbl.PlotIndex))
		return
	elseif action == "Teleport" then
		local idx = playerPlot[player]
		local model = if idx then plotModels[idx] else nil
		local slab = if model then model.PrimaryPart else nil
		if slab and player.Character then
			player.Character:PivotTo(slab.CFrame * CFrame.new(0, 4.5, -5))
		end
		return
	elseif action == "SetTheme" and typeof(tbl.ThemeId) == "string" then
		local theme = (GameConfig.Retention.HqThemes.Catalog :: { [string]: any })[tbl.ThemeId]
		if theme then
			local cost = if data.ThemeId == tbl.ThemeId then 0 else theme.Cost
			if spendCash(player, cost) then
				data.ThemeId = tbl.ThemeId :: Types.HqThemeId
				data.AccentHex = theme.AccentHex
				changed = true
			end
		end
	elseif action == "SetAccent" and typeof(tbl.AccentHex) == "string" then
		data.AccentHex = tbl.AccentHex
		changed = true
	elseif action == "SetSignText" and typeof(tbl.Text) == "string" then
		data.SignText = filterPlayerText(player, tbl.Text, "STREET HQ", 24)
		changed = true
	elseif action == "SetSidekick" then
		if typeof(tbl.Name) == "string" then data.SidekickName = filterPlayerText(player, tbl.Name, "ROOKIE BOT", 18) end
		if tbl.Archetype == "Hothead" or tbl.Archetype == "Coward" or tbl.Archetype == "Medic" or tbl.Archetype == "Cop" then
			data.SidekickArchetype = tbl.Archetype
		end
		if typeof(tbl.ColorHex) == "string" then data.SidekickColorHex = tbl.ColorHex end
		changed = true
	elseif action == "PlaceItem" and typeof(tbl.ItemId) == "string" then
		local itemDef = (GameConfig.Retention.HqItems.Catalog :: { [string]: any })[tbl.ItemId]
		local slot = if typeof(tbl.SlotIndex) == "number" then math.clamp(math.floor(tbl.SlotIndex), 1, 6) else 1
		if itemDef then
			if not data.UnlockedItems[tbl.ItemId] then
				if not spendCash(player, itemDef.Cost) then return end
				data.UnlockedItems[tbl.ItemId] = true
			end
			local nextList: { Types.HqPlacedItem } = {}
			for _, existing in data.PlacedItems do
				if existing.SlotIndex ~= slot and existing.ItemId ~= tbl.ItemId then
					table.insert(nextList, existing)
				end
			end
			local yaw = if typeof(tbl.YawDeg) == "number" then math.floor(tbl.YawDeg) % 360 else 0
			table.insert(nextList, { ItemId = tbl.ItemId :: Types.HqItemId, SlotIndex = slot, YawDeg = yaw })
			data.PlacedItems = nextList
			changed = true
		end
	end

	if changed then
		deps.ProfileService.SetHqPlot(player, data)
		if playerPlot[player] then rebuildPlot(playerPlot[player]) end
		PlayerHqService.SyncPlayer(player)
		if deps.OnProfileUpdated then deps.OnProfileUpdated(player) end
		if deps.AnalyticsTracker and type(deps.AnalyticsTracker.LogRetentionEvent) == "function" then
			deps.AnalyticsTracker.LogRetentionEvent(player, "Retention_HqCustomized", 1)
		end
	end
end

local function handleVehicleStyle(player: Player, rawStyle: unknown)
	if typeof(rawStyle) ~= "table" or not player.Parent then return end
	local tbl = rawStyle :: { [string]: any }
	local cur = deps.ProfileService.GetVehicleStyle(player)
	if typeof(tbl.PrimaryHex) == "string" then cur.PrimaryHex = tbl.PrimaryHex end
	if typeof(tbl.AccentHex) == "string" then cur.AccentHex = tbl.AccentHex end
	if typeof(tbl.UnderglowHex) == "string" then cur.UnderglowHex = tbl.UnderglowHex end
	if typeof(tbl.PlateText) == "string" then cur.PlateText = string.upper(filterPlayerText(player, tbl.PlateText, "RAGDOLL", 8)) end
	deps.ProfileService.SetVehicleStyle(player, cur)
	if playerPlot[player] then rebuildPlot(playerPlot[player]) end
	PlayerHqService.SyncPlayer(player)
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Custom Ride Style Saved!", "Reward")
end

function PlayerHqService.ApplyVehicleStyle(player: Player, vehicleModel: Model)
	if not deps.ProfileService or not vehicleModel then return end
	local style = deps.ProfileService.GetVehicleStyle(player)
	local okP, primaryCol = pcall(Color3.fromHex, style.PrimaryHex)
	local okG, glowCol = pcall(Color3.fromHex, style.UnderglowHex)
	local bodyCol = if okP then primaryCol else Color3.fromRGB(34, 232, 210)
	local underCol = if okG then glowCol else bodyCol

	for _, desc in vehicleModel:GetDescendants() do
		if desc:IsA("BasePart") then
			local low = string.lower(desc.Name)
			if string.find(low, "body", 1, true) or string.find(low, "hood", 1, true) or string.find(low, "roof", 1, true) or string.find(low, "door", 1, true) then
				desc.Color = bodyCol
			end
		end
	end

	local chassis = vehicleModel.PrimaryPart or vehicleModel:FindFirstChildWhichIsA("BasePart")
	if chassis and chassis:IsA("BasePart") then
		local oldLight = chassis:FindFirstChild("CustomUnderglow")
		if oldLight then oldLight:Destroy() end
		local light = Instance.new("PointLight")
		light.Name = "CustomUnderglow"
		light.Color, light.Brightness, light.Range = underCol, 2.2, 16
		light.Parent = chassis
	end
end

function PlayerHqService.RefreshPlayerPlot(player: Player)
	if playerPlot[player] then rebuildPlot(playerPlot[player]) end
	PlayerHqService.SyncPlayer(player)
end

function PlayerHqService.OnPlayerAdded(player: Player)
	task.defer(function()
		if not player.Parent then return end
		claimPlot(player, nil)
	end)
end

function PlayerHqService.OnPlayerRemoving(player: Player)
	local idx = playerPlot[player]
	if idx then
		plotOwners[idx] = nil
		playerPlot[player] = nil
		rebuildPlot(idx)
	end
	rateLimit[player] = nil
end

function PlayerHqService.Init(serviceDeps: HqDeps)
	if initialized then return end
	initialized = true
	deps = serviceDeps
	plotModels = HqPadBuilder.BuildAll(function(player: Player, plotIdx: number)
		if plotOwners[plotIdx] == nil then
			claimPlot(player, plotIdx)
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Claimed Street HQ #" .. tostring(plotIdx) .. "! Press [H] to customize!", "Reward")
		elseif plotOwners[plotIdx] == player then
			PlayerHqService.SyncPlayer(player)
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Press [H] anytime to edit your Street HQ & Custom Ride!", "Info")
		else
			local owner = plotOwners[plotIdx]
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, (if owner then owner.DisplayName else "Someone") .. "'s Street HQ!", "Info")
		end
	end)
	Remotes.get(Remotes.Names.RequestHqAction).OnServerEvent:Connect(handleHqAction)
	Remotes.get(Remotes.Names.RequestVehicleStyle).OnServerEvent:Connect(handleVehicleStyle)
	Players.PlayerAdded:Connect(PlayerHqService.OnPlayerAdded)
	Players.PlayerRemoving:Connect(PlayerHqService.OnPlayerRemoving)
	for _, p in Players:GetPlayers() do PlayerHqService.OnPlayerAdded(p) end
end

return PlayerHqService
