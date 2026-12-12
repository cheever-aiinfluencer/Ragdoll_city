--!strict
-- Server-authoritative handlers for expanded city landmarks:
-- Pay-n-Spray Garage (respray car + clear Wanted Stars), Safehouse Rest (heal + clear stars), and Armor Locker (+100 Tactical Armor).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

export type LandmarkDeps = {
	ProfileService: { [string]: any }?,
	WantedEscalationService: { [string]: any }?,
	StuntClipboard: { [string]: any }?,
}

local PAY_N_SPRAY_COST = 150
local COOLDOWN_SEC = 2.0
local PAINT_PALETTE: { Color3 } = {
	Color3.fromRGB(218, 42, 48),
	Color3.fromRGB(36, 128, 232),
	Color3.fromRGB(242, 184, 34),
	Color3.fromRGB(48, 196, 114),
	Color3.fromRGB(142, 64, 224),
	Color3.fromRGB(238, 240, 244),
	Color3.fromRGB(24, 28, 34),
	Color3.fromRGB(242, 108, 34),
}

local LandmarkActionsService = {}
local depsRef: LandmarkDeps = {}
local boundParts: { [BasePart]: boolean } = {}
local playerCooldowns: { [Player]: number } = {}
local initialized = false

local function toast(player: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	if player.Parent then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, msg, accent)
	end
end

local function resprayVehicle(vehicle: Model)
	local newColor = PAINT_PALETTE[math.random(1, #PAINT_PALETTE)]
	local paintNames: { [string]: boolean } = {
		BodyShell = true, Hood = true, TrunkDeck = true, FenderFL = true, FenderFR = true, FenderRL = true, FenderRR = true, RoofPanel = true,
	}
	for _, desc in vehicle:GetDescendants() do
		if desc:IsA("BasePart") and paintNames[desc.Name] then
			desc.Color = newColor
		end
	end
end

local function findSeatedVehicle(player: Player): Model?
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local seat = if hum then hum.SeatPart else nil
	if seat and seat:IsA("VehicleSeat") then
		local model = seat:FindFirstAncestorOfClass("Model")
		if model and model:GetAttribute("IsVehicle") == true then return model end
	end
	return nil
end

local function attachArmorVest(char: Model)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then return end
	local old = char:FindFirstChild("PlayerBodyArmorVest")
	if old then old:Destroy() end
	local vest = Instance.new("Part")
	vest.Name = "PlayerBodyArmorVest"
	vest.Size = torso.Size + Vector3.new(0.24, 0.08, 0.30)
	vest.Color, vest.Material = Color3.fromRGB(28, 34, 46), Enum.Material.SmoothPlastic
	vest.Anchored, vest.CanCollide, vest.Massless, vest.CanQuery, vest.CanTouch = false, false, true, false, false
	vest.CFrame = torso.CFrame
	vest.Parent = char
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = torso, vest, vest

	local trim = Instance.new("Part")
	trim.Name = "ArmorStripe"
	trim.Size = Vector3.new(vest.Size.X * 0.72, 0.16, vest.Size.Z + 0.04)
	trim.Color, trim.Material = Color3.fromRGB(58, 178, 255), Enum.Material.Neon
	trim.Anchored, trim.CanCollide, trim.Massless, trim.CanQuery, trim.CanTouch = false, false, true, false, false
	trim.CFrame = torso.CFrame * CFrame.new(0, 0.25, 0)
	trim.Parent = vest
	local w2 = Instance.new("WeldConstraint")
	w2.Part0, w2.Part1, w2.Parent = vest, trim, trim
end

local function handlePayNSpray(player: Player)
	local wantedSvc = depsRef.WantedEscalationService
	local profSvc = depsRef.ProfileService
	local stars = if wantedSvc and type(wantedSvc.GetStars) == "function" then wantedSvc.GetStars(player) else 0
	local veh = findSeatedVehicle(player)

	if stars > 0 then
		local cash = 0
		if profSvc and type(profSvc.GetProfile) == "function" then
			local prof = profSvc.GetProfile(player)
			cash = if prof then (prof.Cash or 0) else 0
		end
		if cash < PAY_N_SPRAY_COST then
			toast(player, string.format("Need $%d to respray & wipe stars!", PAY_N_SPRAY_COST), "Alert")
			return
		end
		if profSvc and type(profSvc.AddCash) == "function" then
			profSvc.AddCash(player, -PAY_N_SPRAY_COST)
			if depsRef.StuntClipboard and type(depsRef.StuntClipboard.SyncPlayer) == "function" then
				depsRef.StuntClipboard.SyncPlayer(player)
			end
		end
		if wantedSvc and type(wantedSvc.ClearWanted) == "function" then
			wantedSvc.ClearWanted(player)
		end
		if veh then resprayVehicle(veh) end
		toast(player, "PAY-N-SPRAY COMPLETE! Wanted stars cleared (-$150)!", "Reward")
	elseif veh then
		resprayVehicle(veh)
		toast(player, "Fresh Pay-n-Spray paint job applied!", "Info")
	else
		toast(player, "Drive a car here or arrive with Wanted Stars to wipe them!", "Info")
	end
end

local function handleSafehouseRest(player: Player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and hum.Health > 0 then
		hum.Health = hum.MaxHealth
	end
	if char then
		local maxArmor = char:GetAttribute("MaxBodyArmor")
		if typeof(maxArmor) == "number" and maxArmor > 0 then
			char:SetAttribute("BodyArmor", maxArmor)
		end
	end
	local wantedSvc = depsRef.WantedEscalationService
	local hadStars = wantedSvc and type(wantedSvc.GetStars) == "function" and wantedSvc.GetStars(player) > 0
	if hadStars and wantedSvc and type(wantedSvc.ClearWanted) == "function" then
		wantedSvc.ClearWanted(player)
		toast(player, "SAFEHOUSE HIDEOUT! Health & Armor restored, cops called off!", "Reward")
	else
		toast(player, "Rested at Skyline Safehouse — full Health & Armor!", "Reward")
	end
end

local function handleArmorLocker(player: Player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum or hum.Health <= 0 then return end
	local curMax = char:GetAttribute("MaxBodyArmor")
	local targetMax = math.max(if typeof(curMax) == "number" then curMax else 0, 100)
	char:SetAttribute("MaxBodyArmor", targetMax)
	char:SetAttribute("BodyArmor", targetMax)
	attachArmorVest(char)
	toast(player, string.format("KEVLAR BODY ARMOR EQUIPPED! +%d Armor Shield!", targetMax), "Reward")
end

local function dispatchAction(player: Player, action: string)
	if not player or not player.Parent then return end
	local now = os.clock()
	if now - (playerCooldowns[player] or 0) < COOLDOWN_SEC then return end
	playerCooldowns[player] = now
	if action == "PayNSpray" then
		handlePayNSpray(player)
	elseif action == "SafehouseRest" then
		handleSafehouseRest(player)
	elseif action == "ArmorLocker" then
		handleArmorLocker(player)
	end
end

local function bindLandmarkPart(part: BasePart)
	if boundParts[part] then return end
	local action = part:GetAttribute("LandmarkAction")
	if type(action) ~= "string" then return end
	boundParts[part] = true

	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(player: Player)
			dispatchAction(player, action)
		end)
	end
	if action == "PayNSpray" then
		part.Touched:Connect(function(hit: BasePart)
			local model = hit:FindFirstAncestorOfClass("Model")
			if not model then return end
			local plr = Players:GetPlayerFromCharacter(model)
			if not plr and model:GetAttribute("IsVehicle") == true then
				local seat = model:FindFirstChild("DriverSeat")
				if seat and seat:IsA("VehicleSeat") and seat.Occupant and seat.Occupant.Parent then
					plr = Players:GetPlayerFromCharacter(seat.Occupant.Parent)
				end
			end
			if plr then
				local wantedSvc = depsRef.WantedEscalationService
				if wantedSvc and type(wantedSvc.GetStars) == "function" and wantedSvc.GetStars(plr) > 0 then
					dispatchAction(plr, "PayNSpray")
				end
			end
		end)
	end
end

function LandmarkActionsService.Init(deps: LandmarkDeps?)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	for _, desc in workspace:GetDescendants() do
		if desc:IsA("BasePart") and desc:GetAttribute("LandmarkAction") ~= nil then
			bindLandmarkPart(desc)
		end
	end
	workspace.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BasePart") and desc:GetAttribute("LandmarkAction") ~= nil then
			task.defer(bindLandmarkPart, desc)
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player) playerCooldowns[p] = nil end)
end

return LandmarkActionsService
