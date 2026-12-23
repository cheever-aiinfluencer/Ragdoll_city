--!strict
-- The first obstruction must be a consenting player. Skip NPC rewards and rig logic.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Melee = require(Shared.GameConfig).Melee
local Remotes = require(Shared.Remotes)
local Lobby = require(script.Parent.Parent.Data.MultiplayerLobbyService)

return function(player: Player, char: Model, hrp: BasePart, aim: Vector3, range: number, shove: boolean): boolean
	if not player:GetAttribute("PvPEnabled") then return false end
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(hrp.Position, aim * range, ray)
	if not hit then return false end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if not model then return false end
	local victim = Players:GetPlayerFromCharacter(model)
	if not victim or not Lobby.CanDamagePlayer(player, victim) then return false end
	local body = model:FindFirstChildOfClass("Humanoid")
	local root = body and body.RootPart
	if not body or body.Health <= 0 or body.Sit or not root or (root.Position - hrp.Position).Magnitude > range + 1 then return true end
	if model:FindFirstChildOfClass("ForceField") then return true end
	local untilTime=workspace:GetServerTimeNow()+5
	player:SetAttribute("DuelUntil",untilTime)
	victim:SetAttribute("DuelUntil",untilTime)
	body:TakeDamage(if shove then 8 else Melee.PunchDamage)
	local Bounties = require(script.Parent.Parent.Vehicles.Bounties)
	if body.Health <= 0 then
		Bounties.claim(player, victim, "Duel")
	else
		Bounties.recordAssist(player, victim, "Combat")
	end
	if shove and not root.Anchored then
		root:ApplyImpulse((aim + Vector3.yAxis * 0.2) * root.AssemblyMass * Melee.ShoveImpulse)
	end
	Remotes.get(Remotes.Names.VfxImpactEvent):FireAllClients({
		Position = hit.Position, Normal = hit.Normal, Intensity = 0.55, BoneBroken = false,
	})
	return true
end
