--!strict
-- Handles 1-click server-authoritative resets for "Street", "Lab", or "All" with rate limiting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local StuntRampsAndTrees = require((script.Parent :: Instance):WaitForChild("StuntRampsAndTrees") :: ModuleScript)

local WorldResetService = {}

type Deps = {
	CityBlockBuilder: any?,
	WorkshopLabBuilder: any?,
	LabHazardController: any?,
	DummySpawner: any?,
	GrabService: any?,
}

local VALID_SCOPES: { [string]: boolean } = {
	Street = true,
	Lab = true,
	All = true,
}

local RESET_COOLDOWN_SEC = 1.5

local deps: Deps? = nil
local lastResetByPlayer: { [number]: number } = {}

local function isInScope(inst: Instance, scope: string): boolean
	if scope == "All" then
		return true
	end
	local zone = inst:GetAttribute("PropZone")
	if zone == scope then
		return true
	end
	local pos: Vector3? = nil
	if inst:IsA("BasePart") then
		pos = inst.Position
	elseif inst:IsA("Model") and inst.PrimaryPart then
		pos = inst.PrimaryPart.Position
	end
	if not pos then
		return false
	end
	local inLab = WorldAnchors.isInsideLab(pos)
	return (scope == "Lab" and inLab) or (scope == "Street" and not inLab)
end

local function clearStrayDebris(scope: string)
	local debrisFolder = workspace:FindFirstChild("Debris")
	if debrisFolder then
		for _, child in debrisFolder:GetChildren() do
			if isInScope(child, scope) then
				child:Destroy()
			end
		end
	end
	for _, child in workspace:GetChildren() do
		if (child:GetAttribute("IsDebris") == true or child:GetAttribute("Broken") == true) and isInScope(child, scope) then
			child:Destroy()
		end
	end
end

local function releaseGrabs(player: Player?)
	local d = deps
	if not d or not d.GrabService then
		return
	end
	if d.GrabService.ReleaseAll then
		d.GrabService.ReleaseAll()
	elseif d.GrabService.ForceReleaseAll then
		d.GrabService.ForceReleaseAll()
	elseif player and d.GrabService.Release then
		d.GrabService.Release(player)
	end
end

local function refreshDummies(scope: string)
	local d = deps
	if not d or not d.DummySpawner then
		return
	end
	local spawner = d.DummySpawner
	if spawner.ResetZone then
		if scope == "All" then
			spawner.ResetZone("Street")
			spawner.ResetZone("Lab")
		else
			spawner.ResetZone(scope)
		end
	elseif spawner.RespawnZone then
		if scope == "All" then
			spawner.RespawnZone("Street")
			spawner.RespawnZone("Lab")
		else
			spawner.RespawnZone(scope)
		end
	elseif scope == "All" and spawner.RespawnAll then
		spawner.RespawnAll()
	end
end

function WorldResetService.ResetScope(scope: string, player: Player?)
	if not VALID_SCOPES[scope] then
		return
	end
	local d = deps
	if not d then
		return
	end

	releaseGrabs(player)
	clearStrayDebris(scope)

	if scope == "Street" or scope == "All" then
		if d.CityBlockBuilder then
			d.CityBlockBuilder.RebuildDestructibles()
		end
		StuntRampsAndTrees.ResetTrees()
	end

	if scope == "Lab" or scope == "All" then
		if d.LabHazardController then
			d.LabHazardController.ResetHazards()
		end
		if d.WorkshopLabBuilder then
			d.WorkshopLabBuilder.ToggleBayDoor(false)
		end
	end

	refreshDummies(scope)

	if player and player.Parent == Players then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "World reset: " .. scope, "Info")
	end
end

function WorldResetService.Init(initDeps: Deps)
	deps = initDeps
	Players.PlayerRemoving:Connect(function(player: Player)
		lastResetByPlayer[player.UserId] = nil
	end)

	Remotes.get(Remotes.Names.RequestWorldReset).OnServerEvent:Connect(function(player: Player, scope: unknown)
		if typeof(scope) ~= "string" or not VALID_SCOPES[scope] then
			return
		end
		local now = os.clock()
		local prev = lastResetByPlayer[player.UserId] or 0
		if now - prev < RESET_COOLDOWN_SEC then
			return
		end
		lastResetByPlayer[player.UserId] = now
		WorldResetService.ResetScope(scope, player)
	end)
end

return WorldResetService
