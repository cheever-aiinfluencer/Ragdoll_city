--!strict
-- One ordered ladder per connection. Only the server writes the start and index.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Server = script.Parent.Parent
local Remotes = require(Shared.Remotes)
local Catalog = require(Shared.AlchemyCatalog)
local Profile = require(Server.Data.ProfileService)
local Progression = require(Server.Data.ProgressionAndCrates)
local Clipboard = require(script.Parent.StuntClipboard)
local Breaches = require(Server.Breaches.ChaosBreachService)

local SessionGifts = {}
local minutes = { 2, 5, 10, 20, 30, 60 }
local cash = { 75, 0, 200, 350, 0, 1000 }
local nextAttempt: { [Player]: number } = {}

local function kingpin(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 8)
	if not root or not root.Parent or root:FindFirstChild("KingpinTrail") then return end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-0.45, -1, 0), Vector3.new(0.45, -1, 0)
	a.Parent, b.Parent = root, root
	local trail = Instance.new("Trail")
	trail.Name = "KingpinTrail"
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime, trail.LightEmission = 0.38, 0.85
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 245, 142), Color3.fromRGB(255, 154, 35))
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = root
end

local function award(player: Player, index: number, factory: any): boolean
	local profile = Profile.GetProfile(player)
	if not profile or not Clipboard.GetPlayerState(player) then return false end
	local reason = "Session gift"
	if index == 2 then
		return Progression.GrantGiftTrial(player)
	elseif index == 3 then
		reason = "Codex complete!"
		for _, recipe in Catalog.Recipes do
			if not profile.DiscoveredMutations[recipe.Id] then
				reason = "Lab hint • " .. recipe.Hint
				break
			end
		end
	elseif index == 4 then
		if not factory.DeliverGift(player) then
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "No room for your car. Retry on the street!", "Info")
			return false
		end
		reason = "SuperCar delivered!"
	elseif index == 5 then
		if Breaches.TriggerBreach(nil, player) then return true end
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Claim again when this breach ends!", "Info")
		return false
	elseif index == 6 then
		player:SetAttribute("Kingpin", true)
		player.CharacterAdded:Connect(kingpin)
		if player.Character then task.spawn(kingpin, player.Character) end
		reason = "Kingpin trail earned!"
	end
	if player.Parent ~= Players then return false end
	Profile.AddCash(player, cash[index])
	Clipboard.AwardCash(player, cash[index], reason, true)
	return true
end

local function start(player: Player)
	player:SetAttribute("SessionStarted", workspace:GetServerTimeNow())
	player:SetAttribute("GiftIndex", 1)
	nextAttempt[player] = 0
end

function SessionGifts.init(factory: any)
	Players.PlayerAdded:Connect(start)
	Players.PlayerRemoving:Connect(function(player) nextAttempt[player] = nil end)
	for _, player in Players:GetPlayers() do start(player) end
	Remotes.get(Remotes.Names.ClaimSessionGift).OnServerEvent:Connect(function(player: Player)
		if os.clock() < (nextAttempt[player] or math.huge) then return end
		local index = player:GetAttribute("GiftIndex")
		local due = minutes[index]
		if not due or workspace:GetServerTimeNow() - player:GetAttribute("SessionStarted") < due * 60 then return end
		nextAttempt[player] = math.huge
		local ok, success = pcall(award, player, index, factory)
		if not nextAttempt[player] then return end
		if not ok then
			warn("[SessionGifts] Award interrupted", player.UserId, index, success)
			return -- fail closed if a side effect was already applied
		end
		if success then player:SetAttribute("GiftIndex", index + 1) end
		nextAttempt[player] = os.clock() + 0.75
	end)
end

return SessionGifts
