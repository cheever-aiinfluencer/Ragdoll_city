--!strict
-- Phase C: Armored 2-Player Co-Op Mega-Vault (dual floor pads) & Friend Crew Multiplier (+15%..+45%).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10) :: ModuleScript)

export type CoopGatesDeps = {
	ProfileService: any,
	ProgressionAndCrates: any?,
	PlayerFlexService: any?,
	AnalyticsTracker: any?,
}

local CoopGatesService = {}
local deps: CoopGatesDeps = { ProfileService = nil }
local initialized = false
local padA: BasePart?, padB: BasePart?, vaultDoor: BasePart?, statusLabel: TextLabel? = nil, nil, nil, nil
local closedDoorCF = CFrame.new()
local cooldownUntil = 0
local friendCounts: { [Player]: number } = {}
local lastOnPad: { [Player]: boolean } = {}

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Color, p.Material = color, mat
	p.Anchored, p.CanCollide = true, if collide ~= nil then collide else true
	p.Parent = parent
	return p
end

local function buildMegaVault()
	local old = workspace:FindFirstChild("CoopMegaVault")
	if old then old:Destroy() end
	local model = Instance.new("Model")
	model.Name = "CoopMegaVault"

	local origin = WorldAnchors.CoopMegaVault
	local baseCf = CFrame.new(origin.X, WorldAnchors.Y.SidewalkTop + 0.35, origin.Z) * CFrame.Angles(0, math.rad(-90), 0)

	local base = makePart(model, "VaultBase", Vector3.new(16, 0.7, 14), baseCf * CFrame.new(0, -0.15, 0), Color3.fromRGB(28, 34, 44), Enum.Material.Metal)
	model.PrimaryPart = base
	makePart(model, "VaultBody", Vector3.new(14, 9.5, 8.5), baseCf * CFrame.new(0, 5.0, 2.6), Color3.fromRGB(36, 42, 54), Enum.Material.Metal)
	makePart(model, "VaultTrim", Vector3.new(14.4, 0.4, 8.9), baseCf * CFrame.new(0, 9.9, 2.6), Color3.fromRGB(246, 192, 66), Enum.Material.Neon, false)

	local door = makePart(model, "VaultDoor", Vector3.new(8.2, 7.6, 0.8), baseCf * CFrame.new(0, 4.1, -1.8), Color3.fromRGB(54, 62, 76), Enum.Material.DiamondPlate)
	vaultDoor, closedDoorCF = door, door.CFrame
	makePart(model, "GoldStash", Vector3.new(6.4, 2.2, 4.2), baseCf * CFrame.new(0, 1.4, 2.4), Color3.fromRGB(246, 194, 66), Enum.Material.Neon, false)

	-- Overhead sign
	local signPart = makePart(model, "VaultSign", Vector3.new(13.5, 2.6, 0.5), baseCf * CFrame.new(0, 11.4, -1.6), Color3.fromRGB(16, 20, 28), Enum.Material.Metal, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face, sg.SizingMode, sg.PixelsPerStud, sg.LightInfluence, sg.MaxDistance = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 50, 0, 180
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel, bg.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(16, 20, 28), 0, sg
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = Color3.fromRGB(246, 192, 66), 3, bg
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency, lbl.Font, lbl.TextScaled = UDim2.fromScale(0.96, 0.88), 1, Enum.Font.GothamBlack, true
	lbl.Position = UDim2.fromScale(0.02, 0.06)
	lbl.TextColor3 = Color3.fromRGB(246, 192, 66)
	lbl.Text = "2-PLAYER CO-OP MEGA-VAULT (+$450 EACH)"
	lbl.Parent = bg
	sg.Parent = signPart
	statusLabel = lbl

	-- Dual pressure pads cleanly elevated above base slab
	padA = makePart(model, "CoopPadA", Vector3.new(4.2, 0.28, 4.2), baseCf * CFrame.new(-3.6, 0.34, -4.6), Color3.fromRGB(34, 232, 210), Enum.Material.Neon, true)
	padB = makePart(model, "CoopPadB", Vector3.new(4.2, 0.28, 4.2), baseCf * CFrame.new(3.6, 0.34, -4.6), Color3.fromRGB(34, 232, 210), Enum.Material.Neon, true)
	model.Parent = workspace
end

local function isStandingNearPad(player: Player, pad: BasePart?): boolean
	if not pad or not player.Character then return false end
	local hrp = player.Character:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then return false end
	local dx, dz = hrp.Position.X - pad.Position.X, hrp.Position.Z - pad.Position.Z
	return (dx * dx + dz * dz) <= 13 and math.abs(hrp.Position.Y - pad.Position.Y) <= 6.5
end

local function recomputeFriendCounts()
	local list = Players:GetPlayers()
	for _, p in list do
		local count = 0
		for _, other in list do
			if other ~= p then
				local ok, isFriend = pcall(function() return p:IsFriendsWith(other.UserId) end)
				if ok and isFriend then count += 1 end
			end
		end
		friendCounts[p] = count
		local mult = CoopGatesService.GetFriendCashMultiplier(p)
		p:SetAttribute("FriendCrewCount", count)
		p:SetAttribute("FriendCrewMult", mult)
	end
end

function CoopGatesService.GetFriendCount(player: Player): number
	return friendCounts[player] or 0
end

function CoopGatesService.GetFriendCashMultiplier(player: Player): number
	local count = friendCounts[player] or 0
	local cfg = GameConfig.Retention.Coop
	return 1 + math.min(cfg.MaxFriendBonus, count * cfg.FriendBonusPerFriend)
end

local function sendGateStatus(player: Player, onPad: boolean, playersOnPads: number)
	local rem = math.max(0, math.ceil(cooldownUntil - os.clock()))
	local status: Types.CoopGateStatus = {
		GateId = "CoopMegaVault",
		Title = "2-PLAYER CO-OP MEGA-VAULT",
		PlayersOnPad = playersOnPads,
		RequiredPlayers = 2,
		OnPad = onPad,
		RewardText = string.format("+$%d Cash + %d XP EACH!", GameConfig.Retention.Coop.MegaVaultPayout, GameConfig.Retention.Coop.MegaVaultXp),
		CooldownRemainingSec = rem,
		FriendCrewCount = CoopGatesService.GetFriendCount(player),
		FriendCrewMult = CoopGatesService.GetFriendCashMultiplier(player),
	}
	Remotes.get(Remotes.Names.CoopGateStateEvent):FireClient(player, status)
end

local function openMegaVault(playerA: Player, playerB: Player)
	local cfg = GameConfig.Retention.Coop
	cooldownUntil = os.clock() + cfg.MegaVaultCooldownSec
	if vaultDoor and vaultDoor.Parent then
		vaultDoor.CanCollide = false
		TweenService:Create(vaultDoor, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = closedDoorCF * CFrame.new(0, 7.2, 0),
		}):Play()
		task.delay(8, function()
			if vaultDoor and vaultDoor.Parent then
				vaultDoor.CanCollide = true
				TweenService:Create(vaultDoor, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), {
					CFrame = closedDoorCF,
				}):Play()
			end
		end)
	end

	for _, p in { playerA, playerB } do
		if p.Parent then
			local mult = CoopGatesService.GetFriendCashMultiplier(p)
			local payout = math.floor(cfg.MegaVaultPayout * mult)
			if deps.ProgressionAndCrates and type(deps.ProgressionAndCrates.AwardCash) == "function" then
				deps.ProgressionAndCrates.AwardCash(p, payout, WorldAnchors.CoopMegaVault + Vector3.new(0, 4, 0), "2P MEGA-VAULT!")
			elseif deps.ProfileService then
				deps.ProfileService.AddCash(p, payout)
			end
			if deps.PlayerFlexService then
				deps.PlayerFlexService.AwardStreetXp(p, cfg.MegaVaultXp)
			end
			if deps.ProfileService then
				deps.ProfileService.UnlockTrophy(p, "CoopVaultCracker")
			end
			Remotes.get(Remotes.Names.CrateRevealEvent):FireClient(p, {
				Source = "2-PLAYER MEGA-VAULT",
				Rarity = "Rare",
				RewardTitle = string.format("+$%d CO-OP SCORE!", payout),
				RewardSubtitle = string.format("Dynamic Duo Trophy + %d Street XP!", cfg.MegaVaultXp),
				ReelLabels = { "$250 Stack", "$350 Vault", "$450 Co-Op", string.format("+$%d CO-OP SCORE!", payout) },
				WinningIndex = 4,
			})
			if deps.AnalyticsTracker and type(deps.AnalyticsTracker.LogRetentionEvent) == "function" then
				deps.AnalyticsTracker.LogRetentionEvent(p, "Retention_CoopVaultOpened", payout)
			end
		end
	end
end

function CoopGatesService.Init(serviceDeps: CoopGatesDeps)
	if initialized then return end
	initialized = true
	deps = serviceDeps
	buildMegaVault()

	Players.PlayerAdded:Connect(function(p: Player)
		task.defer(function()
			recomputeFriendCounts()
			if p.Parent then sendGateStatus(p, false, 0) end
		end)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		friendCounts[p] = nil
		lastOnPad[p] = nil
		task.defer(recomputeFriendCounts)
	end)
	Remotes.get(Remotes.Names.RequestCoopGateSync).OnServerEvent:Connect(function(p: Player)
		sendGateStatus(p, lastOnPad[p] == true, 0)
	end)
	task.defer(recomputeFriendCounts)

	task.spawn(function()
		while true do
			task.wait(0.35)
			local onA: Player?, onB: Player? = nil, nil
			for _, p in Players:GetPlayers() do
				if not onA and isStandingNearPad(p, padA) then
					onA = p
				elseif not onB and isStandingNearPad(p, padB) then
					onB = p
				end
			end
			local count = (if onA then 1 else 0) + (if onB then 1 else 0)
			local ready = os.clock() >= cooldownUntil

			if padA and padA.Parent then
				padA.Color = if onA then Color3.fromRGB(58, 228, 154) elseif ready then Color3.fromRGB(34, 232, 210) else Color3.fromRGB(92, 102, 118)
			end
			if padB and padB.Parent then
				padB.Color = if onB then Color3.fromRGB(58, 228, 154) elseif ready then Color3.fromRGB(34, 232, 210) else Color3.fromRGB(92, 102, 118)
			end
			if statusLabel and statusLabel.Parent then
				if not ready then
					statusLabel.Text = string.format("MEGA-VAULT RESTOCKING: %ds", math.max(1, math.ceil(cooldownUntil - os.clock())))
				elseif count == 1 then
					statusLabel.Text = "1/2 READY — BRING A FRIEND FOR +$450 EACH!"
				else
					statusLabel.Text = "2-PLAYER CO-OP MEGA-VAULT (+$450 EACH)"
				end
			end

			if ready and onA and onB and onA ~= onB then
				openMegaVault(onA, onB)
			end

			for _, p in Players:GetPlayers() do
				local nowOn = (p == onA) or (p == onB)
				if nowOn or lastOnPad[p] == true then
					lastOnPad[p] = nowOn
					sendGateStatus(p, nowOn, count)
				end
			end
		end
	end)
end

return CoopGatesService
