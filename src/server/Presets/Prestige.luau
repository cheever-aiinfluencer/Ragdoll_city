-- Read-only, character-bound titles. Never grant progress here.
local players = game:GetService("Players")
local recipes = require(game.ReplicatedStorage.Shared.AlchemyCatalog).Recipes

local function complete(profile)
	if not profile or not profile.DiscoveredMutations then
		return false
	end
	for _, recipe in recipes do
		if not profile.DiscoveredMutations[recipe.Id] then
			return false
		end
	end
	return true
end

local function refresh(player, profiles)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local king = player:GetAttribute("Kingpin") == true
	local master = profiles and profiles.GetProfile and complete(profiles.GetProfile(player))
	local badge = head:FindFirstChild("CityPrestige")
	if not king and not master then
		if badge then
			badge:Destroy()
		end
		return
	end
	if not badge then
		badge = Instance.new("BillboardGui")
		badge.Name, badge.MaxDistance = "CityPrestige", 55
		badge.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		local label = Instance.new("TextLabel")
		label.Name, label.Size = "Title", UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(20, 27, 46)
		label.BackgroundTransparency = 0.16
		label.Font, label.TextSize = Enum.Font.GothamBlack, 12
		Instance.new("UICorner", label).CornerRadius = UDim.new(0.5, 0)
		label.Parent, badge.Parent = badge, head
	end
	badge.Size = UDim2.fromOffset(if king and master then 202 elseif master then 132 else 88, 21)
	badge.Title.Text = if king and master
		then "KINGPIN   •   CODEX MASTER"
		elseif king then "KINGPIN"
		else "CODEX MASTER"
	badge.Title.TextColor3 = if king then Color3.fromRGB(255, 212, 83) else Color3.fromRGB(100, 255, 236)
end

return function(profiles)
	task.spawn(function()
		while task.wait(4) do
			for _, player in players:GetPlayers() do
				refresh(player, profiles)
			end
		end
	end)
end
