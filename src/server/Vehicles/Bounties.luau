--!strict
-- A single award per uninterrupted three-star run. No client claim remote.
local Players = game:GetService("Players")
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Bounties = {}
local active: { [Player]: number } = {}
local function public(p: Player): boolean
	return p.Parent == Players
		and game.PrivateServerId == ""
		and (p:GetAttribute("LobbyCode") or "") == ""
		and p:GetAttribute("SoloSandbox") ~= true
end
local function eligible(p: Player): boolean
	if not public(p) then
		return false
	end
	for _, other in Players:GetPlayers() do
		if other ~= p and public(other) then
			return true
		end
	end
	return false
end
local function mark(p: Player, deadline: number?)
	active[p] = deadline
	p:SetAttribute("BountyUntil", deadline or 0)
end
local function pay(p: Player, label: string)
	require(script.Parent.Parent.Data.ProgressionAndCrates).AwardCash(p, 250, nil, label)
	Remotes.get(Remotes.Names.ToastEvent):FireClient(p, label .. " +$250", "Reward")
end
function Bounties.update(p: Player, stars: number)
	if stars < 3 or not eligible(p) then
		if active[p] then
			mark(p, nil)
		end
		return
	end
	local now = workspace:GetServerTimeNow()
	local deadline = active[p]
	if deadline == 0 then
		return
	end
	if not deadline then
		mark(p, now + 60)
		for _, other in Players:GetPlayers() do
			if public(other) then
				Remotes.get(Remotes.Names.ToastEvent)
					:FireClient(other, "MOST WANTED • " .. p.DisplayName .. " • $250", "Alert")
			end
		end
	elseif deadline <= now then
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		mark(p, 0)
		if hum and hum.Health > 0 then
			pay(p, "Bounty survived")
		end
	end
end
function Bounties.claim(hunter: Player, victim: Player, source: string): boolean
	if hunter == victim or not public(hunter) or not public(victim) then
		return false
	end
	if (active[victim] or 0) <= workspace:GetServerTimeNow() then
		return false
	end
	if source == "Duel" then
		if not require(script.Parent.Parent.Data.MultiplayerLobbyService).CanDamagePlayer(hunter, victim) then
			return false
		end
	elseif source ~= "Assist" then
		return false
	end
	mark(victim, 0)
	pay(hunter, "Bounty captured")
	return true
end
Players.PlayerRemoving:Connect(function(p)
	active[p] = nil
end)
return Bounties
