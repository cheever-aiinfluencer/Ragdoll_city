--!strict
-- Phase B: Public visible Street Rank Flex (overhead rank pill, Lv.2 Neon Cuffs, Lv.5 Chrome Glow, Lv.8 Floating Kingpin Crown).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)

local PlayerFlexService = {}
local profileServiceRef: any = nil
local initialized = false
local charConns: { [Player]: RBXScriptConnection } = {}

local function rankColor(rank: number): Color3
	if rank >= 10 then return Color3.fromRGB(255, 214, 68)
	elseif rank >= 8 then return Color3.fromRGB(248, 148, 62)
	elseif rank >= 5 then return Color3.fromRGB(168, 122, 255)
	elseif rank >= 2 then return Color3.fromRGB(34, 232, 210)
	end
	return Color3.fromRGB(160, 178, 202)
end

local function attachAccessoryPart(parent: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.Size = name, size
	if shape then p.Shape = shape end
	p.Color, p.Material = color, mat
	p.Anchored, p.CanCollide, p.Massless, p.CanQuery, p.CanTouch = false, false, true, false, false
	p.CFrame = parent.CFrame * offset
	p.Parent = parent
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = parent, p, p
	return p
end

function PlayerFlexService.ApplyCharacterFlex(player: Player, char: Model)
	if not profileServiceRef or not char.Parent then return end
	local rank, title = profileServiceRef.GetStreetRankInfo(player)
	local col = rankColor(rank)

	-- Clean previous flex elements
	for _, oldName in { "StreetRankBillboard", "FlexNeonCuffL", "FlexNeonCuffR", "FlexKingpinCrown", "FlexLegendHalo" } do
		local found = char:FindFirstChild(oldName, true)
		if found then found:Destroy() end
	end

	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local bb = Instance.new("BillboardGui")
		bb.Name = "StreetRankBillboard"
		bb.Size = UDim2.fromOffset(180, 26)
		bb.StudsOffset = Vector3.new(0, 2.35, 0)
		bb.MaxDistance = 75
		bb.AlwaysOnTop = false
		bb.Parent = head

		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
		pill.BackgroundTransparency = 0.22
		pill.BorderSizePixel = 0
		pill.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = pill
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness, stroke.Transparency = col, 1.3, 0.25
		stroke.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 11
		lbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35)
		lbl.Text = string.format("LV.%d  •  %s", rank, string.upper(title))
		lbl.Parent = pill

		-- Rank 8+ (10-Hour Prestige Flex): Floating Kingpin Crown
		if rank >= 8 then
			local crown = attachAccessoryPart(head, "FlexKingpinCrown", Vector3.new(1.25, 0.42, 1.25), CFrame.new(0, 1.15, 0), Color3.fromRGB(246, 194, 66), Enum.Material.Neon)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Brightness, pl.Range, pl.Parent = Color3.fromRGB(246, 194, 66), 1.4, 10, crown
		end
		-- Rank 10+: Golden Legend Halo
		if rank >= 10 then
			local halo = attachAccessoryPart(head, "FlexLegendHalo", Vector3.new(0.16, 2.1, 2.1), CFrame.new(0, 1.65, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 224, 96), Enum.Material.Neon, Enum.PartType.Cylinder)
			halo.Transparency = 0.25
		end
	end

	-- Rank 2+ (Instant Minute-3 First Flex): Glowing Neon Cuffs on arms
	if rank >= 2 then
		local lArm = char:FindFirstChild("LeftLowerArm") or char:FindFirstChild("Left Arm")
		local rArm = char:FindFirstChild("RightLowerArm") or char:FindFirstChild("Right Arm")
		if lArm and lArm:IsA("BasePart") then
			attachAccessoryPart(lArm, "FlexNeonCuffL", Vector3.new(lArm.Size.X + 0.14, 0.22, lArm.Size.Z + 0.14), CFrame.new(0, -lArm.Size.Y * 0.25, 0), col, Enum.Material.Neon)
		end
		if rArm and rArm:IsA("BasePart") then
			attachAccessoryPart(rArm, "FlexNeonCuffR", Vector3.new(rArm.Size.X + 0.14, 0.22, rArm.Size.Z + 0.14), CFrame.new(0, -rArm.Size.Y * 0.25, 0), col, Enum.Material.Neon)
		end
	end
end

function PlayerFlexService.AwardStreetXp(player: Player, amount: number, onRankUp: ((Player, number) -> ())?)
	if not profileServiceRef or not player.Parent or amount <= 0 then return end
	local newRank, rankedUp, title, unlockText = profileServiceRef.AddStreetXp(player, amount)
	if rankedUp then
		if newRank >= 8 then
			profileServiceRef.UnlockTrophy(player, "KingpinRank8")
		end
		if player.Character then
			PlayerFlexService.ApplyCharacterFlex(player, player.Character)
		end
		Remotes.get(Remotes.Names.RankUpEvent):FireClient(player, newRank, title, unlockText)
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, string.format("RANK UP! LV.%d %s — %s!", newRank, string.upper(title), unlockText), "Reward")
		if onRankUp then onRankUp(player, newRank) end
	end
end

function PlayerFlexService.OnPlayerAdded(player: Player)
	if charConns[player] then charConns[player]:Disconnect() end
	charConns[player] = player.CharacterAdded:Connect(function(char: Model)
		task.defer(function()
			if char.Parent and player.Parent then
				PlayerFlexService.ApplyCharacterFlex(player, char)
			end
		end)
	end)
	if player.Character then
		task.defer(PlayerFlexService.ApplyCharacterFlex, player, player.Character)
	end
end

function PlayerFlexService.Init(profileService: any)
	if initialized then return end
	initialized = true
	profileServiceRef = profileService
	Players.PlayerAdded:Connect(PlayerFlexService.OnPlayerAdded)
	Players.PlayerRemoving:Connect(function(p: Player)
		if charConns[p] then charConns[p]:Disconnect(); charConns[p] = nil end
	end)
	for _, p in Players:GetPlayers() do PlayerFlexService.OnPlayerAdded(p) end
end

return PlayerFlexService
