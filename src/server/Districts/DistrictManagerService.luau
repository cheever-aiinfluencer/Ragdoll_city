--!strict
-- Slice 5: Server-authoritative manager for Expanded City Districts (build, reset, teleport, and chaos actions).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))

local HighwayOverpassBuilder = require(script.Parent:WaitForChild("HighwayOverpassBuilder"))
local ConstructionSiteBuilder = require(script.Parent:WaitForChild("ConstructionSiteBuilder"))
local SuburbanCulDeSacBuilder = require(script.Parent:WaitForChild("SuburbanCulDeSacBuilder"))

export type DistrictDeps = {
	OnChaosAdded: ((amount: number, reason: string, player: Player?) -> ())?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
	RagdollRig: any?,
}

type DistrictHandle = { Root: Folder, TriggerAction: (player: Player?) -> number }
type BuilderFn = (parent: Folder, onPromptAction: ((player: Player?) -> ())?) -> DistrictHandle

local DistrictManagerService = {}

local BUILDERS: { [string]: BuilderFn } = {
	HighwayOverpass = HighwayOverpassBuilder.Build,
	ConstructionSite = ConstructionSiteBuilder.Build,
	SuburbanCulDeSac = SuburbanCulDeSacBuilder.Build,
}

local TELEPORT_DESTS: { [string]: CFrame } = {
	MainStreet = WorldAnchors.Districts.MainStreetTeleport,
	AirPark = WorldAnchors.CityLife.AirPark,
	HarborHeights = CFrame.lookAt(Vector3.new(0, 4.2, 363), Vector3.new(0, 4.2, 373)),
	HighwayOverpass = WorldAnchors.Districts.HighwayOverpass.Teleport,
	ConstructionSite = WorldAnchors.Districts.ConstructionSite.Teleport,
	SuburbanCulDeSac = WorldAnchors.Districts.SuburbanCulDeSac.Teleport,
}

local ACTION_ORIGINS: { [string]: Vector3 } = {
	HighwayOverpass = Vector3.new(162, WorldAnchors.Districts.HighwayOverpass.DeckY + 1, 0),
	ConstructionSite = WorldAnchors.Districts.ConstructionSite.TowerCenter + Vector3.new(0, 8, 0),
	SuburbanCulDeSac = WorldAnchors.Districts.SuburbanCulDeSac.Center + Vector3.new(0, 3, 0),
}

local ACTION_COOLDOWN_SEC = 1.2

local deps: DistrictDeps = {}
local districtsFolder: Folder? = nil
local handles: { [string]: DistrictHandle } = {}
local lastResetByPlayer: { [number]: number } = {}
local lastTeleportByPlayer: { [number]: number } = {}
local lastActionByPlayer: { [number]: number } = {}
local remotesBound = false

local function sendToast(player: Player?, msg: string, kind: string)
	local toastRemote = Remotes.get(Remotes.Names.ToastEvent)
	if player and player.Parent == Players then
		toastRemote:FireClient(player, msg, kind)
	elseif not player then
		toastRemote:FireAllClients(msg, kind)
	end
end

local function knockNearbyDummies(origin: Vector3, radius: number)
	local rig = deps.RagdollRig
	if not rig then return end
	local containers: { Instance } = { workspace }
	local df = workspace:FindFirstChild("Dummies")
	if df then table.insert(containers, df) end
	for _, container in containers do
		for _, child in container:GetChildren() do
			if child:IsA("Model") and not Players:GetPlayerFromCharacter(child) then
				local hum = child:FindFirstChildOfClass("Humanoid")
				local hrp = child:FindFirstChild("HumanoidRootPart")
				if hum and hum.Health > 0 and hrp and hrp:IsA("BasePart") then
					local offset = hrp.Position - origin
					if offset.Magnitude <= radius then
						local dir = if offset.Magnitude > 0.1 then offset.Unit else Vector3.new(0, 1, 0)
						local impulse = dir * 68 + Vector3.new(0, 52, 0)
						if rig.EnterRagdoll then
							rig.EnterRagdoll(child, 3.6, impulse, hrp)
						elseif rig.SetRagdolled then
							rig.SetRagdolled(child, true, 3.6)
							hrp:ApplyImpulse(impulse * math.clamp(hrp.AssemblyMass, 1, 14))
						end
					end
				end
			end
		end
	end
end

local function buildOne(districtId: string)
	local builder = BUILDERS[districtId]
	if not builder then return end
	local root = DistrictManagerService.GetDistrictsFolder()
	local existing = handles[districtId]
	if existing and existing.Root.Parent then existing.Root:Destroy() end
	local stale = root:FindFirstChild(districtId)
	if stale then stale:Destroy() end
	handles[districtId] = builder(root, function(plr: Player?)
		DistrictManagerService.TriggerDistrictAction(districtId, plr)
	end)
end

function DistrictManagerService.GetDistrictsFolder(): Folder
	if districtsFolder and districtsFolder.Parent then return districtsFolder end
	local existing = workspace:FindFirstChild("CityDistricts")
	if existing and existing:IsA("Folder") then
		districtsFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "CityDistricts", workspace
	districtsFolder = folder
	return folder
end

function DistrictManagerService.ResetDistrict(districtId: string, player: Player?)
	if not BUILDERS[districtId] then return end
	buildOne(districtId)
	local entry = (GameConfig.Districts.Catalog :: { [string]: any })[districtId]
	sendToast(player, "Reset " .. (if entry then entry.Name else districtId) .. "!", "Info")
end

function DistrictManagerService.ResetAllDistricts(player: Player?)
	for _, districtId in GameConfig.Districts.Order do buildOne(districtId) end
	sendToast(player, "All city districts reset!", "Info")
end

function DistrictManagerService.TriggerDistrictAction(districtId: string, player: Player?)
	local handle = handles[districtId]
	if not handle then return end
	local score = handle.TriggerAction(player)
	if score <= 0 then
		if player then sendToast(player, "Already triggered — reset district to go again!", "Info") end
		return
	end
	local origin = ACTION_ORIGINS[districtId]
	if origin then knockNearbyDummies(origin, 64) end
	if deps.OnChaosAdded then deps.OnChaosAdded(score, districtId, player) end
	if deps.OnStuntEvent then deps.OnStuntEvent(player, "DistrictAction", { DistrictId = districtId, Score = score }) end
	local entry = (GameConfig.Districts.Catalog :: { [string]: any })[districtId]
	sendToast(player, string.format("%s triggered! +%d Chaos", if entry then entry.ActionLabel else districtId, score), "Success")
end

local function handleTeleport(player: Player, districtId: unknown)
	if typeof(districtId) ~= "string" then return end
	local targetCf = TELEPORT_DESTS[districtId]
	if not targetCf then return end
	local now = os.clock()
	if now - (lastTeleportByPlayer[player.UserId] or 0) < GameConfig.Districts.TeleportCooldownSec then return end
	lastTeleportByPlayer[player.UserId] = now

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then return end

	if hum.SeatPart then sendToast(player, "Exit your vehicle to travel.", "Info"); return end
	hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	char:PivotTo(targetCf)
	if districtId == "AirPark" then
		player:SetAttribute("SkyStart", nil)
		player:SetAttribute("SkyGates", nil)
		player:SetAttribute("SkyArrival", workspace:GetServerTimeNow())
		sendToast(player, "Air Park • Bounce through the rings in order", "Info")
		return
	end
	local entry = (GameConfig.Districts.Catalog :: { [string]: any })[districtId]
	local label = if districtId == "MainStreet" then "Main Street" elseif districtId == "HarborHeights" then "Harbor Heights" elseif entry then entry.Name else districtId
	sendToast(player, "Arrived at " .. label, "Info")
end

function DistrictManagerService.Init(initDeps: DistrictDeps?)
	if initDeps then deps = initDeps end
	local existing = workspace:FindFirstChild("CityDistricts")
	if existing then existing:Destroy() end
	districtsFolder = nil
	table.clear(handles)
	DistrictManagerService.GetDistrictsFolder()
	for _, districtId in GameConfig.Districts.Order do buildOne(districtId) end
	if remotesBound then return end
	remotesBound = true

	Players.PlayerRemoving:Connect(function(player: Player)
		lastResetByPlayer[player.UserId] = nil
		lastTeleportByPlayer[player.UserId] = nil
		lastActionByPlayer[player.UserId] = nil
	end)

	Remotes.get(Remotes.Names.RequestResetDistrict).OnServerEvent:Connect(function(player: Player, districtId: unknown)
		if typeof(districtId) ~= "string" or (districtId ~= "All" and not BUILDERS[districtId]) then return end
		local now = os.clock()
		if now - (lastResetByPlayer[player.UserId] or 0) < GameConfig.Districts.ResetCooldownSec then return end
		lastResetByPlayer[player.UserId] = now
		if districtId == "All" then DistrictManagerService.ResetAllDistricts(player) else DistrictManagerService.ResetDistrict(districtId, player) end
	end)

	Remotes.get(Remotes.Names.RequestTeleportDistrict).OnServerEvent:Connect(handleTeleport)

	Remotes.get(Remotes.Names.RequestTriggerDistrictAction).OnServerEvent:Connect(function(player: Player, districtId: unknown)
		if typeof(districtId) ~= "string" or not BUILDERS[districtId] then return end
		local now = os.clock()
		if now - (lastActionByPlayer[player.UserId] or 0) < ACTION_COOLDOWN_SEC then return end
		lastActionByPlayer[player.UserId] = now
		DistrictManagerService.TriggerDistrictAction(districtId, player)
	end)
end

return DistrictManagerService
