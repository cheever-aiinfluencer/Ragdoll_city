--!strict
-- Server-authoritative bounty trap attribution while preserving Passive HP & physics protections.
local Players = game:GetService("Players")

local ServerRoot = script.Parent.Parent :: Instance
local Bounties = require(ServerRoot:WaitForChild("Vehicles"):WaitForChild("Bounties") :: ModuleScript)
local Lobby = require(ServerRoot:WaitForChild("Data"):WaitForChild("MultiplayerLobbyService") :: ModuleScript)

local TrapBountyAttribution = {}

function TrapBountyAttribution.GetOwner(uid: number): Player?
	return if type(uid) == "number" and uid ~= 0 then Players:GetPlayerByUserId(uid) else nil
end

function TrapBountyAttribution.CollectActiveBountyPlayers(out: { any })
	for _, plr in Players:GetPlayers() do
		if not Bounties.isActive(plr) then continue end
		local char = plr.Character
		if not char or char:FindFirstChildOfClass("ForceField") ~= nil then continue end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and not hum.Sit and hrp and hrp:IsA("BasePart") and not hrp.Anchored then
			table.insert(out, { Root = hrp, Player = plr })
		end
	end
end

function TrapBountyAttribution.RecordVehicleHit(ownerUserId: number, vehicle: Model): boolean
	local owner = TrapBountyAttribution.GetOwner(ownerUserId)
	if not owner then return false end
	return Bounties.recordVehicleAssist(owner, vehicle, "Trap")
end

-- Only active bounty targets are eligible. Mutual PvP players take trap impulse/damage; Passive players take 0 HP damage & 0 body fling.
function TrapBountyAttribution.StrikePlayer(
	deps: { [string]: any }?,
	ownerUserId: number,
	victim: Player,
	root: BasePart,
	vel: Vector3,
	dmg: number
): boolean
	local owner = TrapBountyAttribution.GetOwner(ownerUserId)
	if not owner or owner == victim then return false end
	if not Bounties.isActive(victim) then return false end
	local char = victim.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum or hum.Health <= 0 or char:FindFirstChildOfClass("ForceField") ~= nil then return false end
	if not Bounties.recordAssist(owner, victim, "Trap") then return false end

	if Lobby.CanDamagePlayer(owner, victim) then
		local untilTime = workspace:GetServerTimeNow() + 5
		owner:SetAttribute("DuelUntil", untilTime)
		victim:SetAttribute("DuelUntil", untilTime)
		if vel.Magnitude > 0 and not root.Anchored then
			root.AssemblyLinearVelocity = vel
		end
		if dmg > 0 then
			local dealt = dmg
			local armor = char:GetAttribute("BodyArmor")
			if typeof(armor) == "number" and armor > 0 then
				local absorbed = math.min(armor, dealt)
				char:SetAttribute("BodyArmor", math.max(0, armor - absorbed))
				dealt -= absorbed
			end
			if dealt > 0 then hum:TakeDamage(dealt) end
			if hum.Health <= 0 then Bounties.claim(owner, victim, "Assist") end
		end
	else
		-- Passive protection preserved: zero HP damage and zero body knockback; alert nearby police to the trapped suspect.
		local nb = if deps then deps.NpcBrain else nil
		if nb and type(nb.AlertNearby) == "function" then
			nb.AlertNearby(root.Position, 48, "Explosion", char)
		end
	end
	return true
end

return TrapBountyAttribution
