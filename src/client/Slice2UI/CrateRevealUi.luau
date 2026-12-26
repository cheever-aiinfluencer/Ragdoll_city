--!strict
-- Phase A: Machined Steel & Glass Supply Crate anticipation reveal reel (2.2s spin -> burst win card).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme") :: ModuleScript)
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets") :: ModuleScript)

local C = UiTheme.Colors
local RARITY_COLORS: { [string]: Color3 } = {
	Common = C.SlowMoCyan,
	Rare = C.AccentGold,
	Mythic = C.AccentPink,
}

local CrateRevealUi = {}
local initialized = false
local screenGui: ScreenGui? = nil
local cardFrame: Frame? = nil
local activeToken = 0
local conns: { RBXScriptConnection } = {}

local function playTick(pitch: number, vol: number)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = vol
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	game:GetService("Debris"):AddItem(s, 0.5)
end

local function showReveal(payload: Types.CrateRevealPayload)
	local card = cardFrame
	if not card then return end
	activeToken += 1
	local myToken = activeToken
	local rarityColor = RARITY_COLORS[payload.Rarity] or C.AccentGold

	local sourceLbl = card:FindFirstChild("SourceLbl") :: TextLabel?
	local rarityPill = card:FindFirstChild("RarityPill") :: Frame?
	local rarityLbl = if rarityPill then rarityPill:FindFirstChildWhichIsA("TextLabel") else nil
	local reelLbl = card:FindFirstChild("ReelBox") and (card:FindFirstChild("ReelBox") :: Frame):FindFirstChild("ReelLbl") :: TextLabel?
	local subLbl = card:FindFirstChild("SubLbl") :: TextLabel?
	local stroke = card:FindFirstChildOfClass("UIStroke")

	if sourceLbl then sourceLbl.Text = string.upper(payload.Source or "SUPPLY CRATE") .. "  //  DECRYPTING..." end
	if rarityLbl then rarityLbl.Text = "ROLLING..." end
	if subLbl then subLbl.Text = "Checking drop odds..." end
	if stroke then stroke.Color = C.SlowMoCyan end

	card.Visible = true
	local scale = card:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 0.84
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	local labels = if typeof(payload.ReelLabels) == "table" and #payload.ReelLabels > 0
		then payload.ReelLabels
		else { "$120 Cash", "Gravity Gun", "Mythic Drop", payload.RewardTitle }

	-- 2.0s decelerating anticipation ticks
	local steps = 14
	task.spawn(function()
		for i = 1, steps do
			if activeToken ~= myToken or not card.Parent then return end
			local pick = labels[((i - 1) % #labels) + 1]
			if reelLbl then
				reelLbl.Text = pick
				reelLbl.TextColor3 = if i % 3 == 0 then C.AccentGold else C.TextMain
			end
			playTick(0.9 + (i / steps) * 0.65, 0.22)
			local delaySec = 0.06 + (i / steps) * (i / steps) * 0.20
			task.wait(delaySec)
		end
		if activeToken ~= myToken or not card.Parent then return end

		if sourceLbl then sourceLbl.Text = string.upper(payload.Source or "SUPPLY CRATE") .. "  //  UNLOCKED!" end
		if rarityLbl then
			rarityLbl.Text = string.upper(payload.Rarity) .. " DROP"
			rarityLbl.TextColor3 = rarityColor
		end
		if reelLbl then
			reelLbl.Text = payload.RewardTitle
			reelLbl.TextColor3 = rarityColor
		end
		if subLbl then
			subLbl.Text = payload.RewardSubtitle
			subLbl.TextColor3 = C.TextMain
		end
		if stroke then stroke.Color = rarityColor end
		if scale then
			scale.Scale = 1.1
			TweenService:Create(scale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		playTick(if payload.Rarity == "Mythic" then 1.85 elseif payload.Rarity == "Rare" then 1.55 else 1.28, 0.45)

		task.delay(2.4, function()
			if activeToken == myToken and card.Parent then
				card.Visible = false
			end
		end)
	end)
end

function CrateRevealUi.Init()
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end
	local pg = player:WaitForChild("PlayerGui", 10)
	if not pg then return end

	local gui = Instance.new("ScreenGui")
	gui.Name = "CrateRevealGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 85
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg
	screenGui = gui

	local card = UiTheme.makePanel(gui, UDim2.fromOffset(420, 152), UDim2.fromScale(0.5, 0.24), C.PanelBg, 0.08, 12)
	card.Name = "CrateRevealCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Visible = false
	UiTheme.applyGlass(card, C.AccentGold, { CornerRadius = 12, StrokeThickness = 1.8, Transparency = 0.1, CornerBolts = true })
	UiTheme.addPadding(card, 14, 10)
	local sc = Instance.new("UIScale")
	sc.Parent = card

	local sourceLbl = UiTheme.makeLabel(card, "SUPPLY CRATE", 11, true, C.TextMuted)
	sourceLbl.Name = "SourceLbl"
	sourceLbl.Size = UDim2.new(1, -110, 0, 18)
	sourceLbl.ZIndex = 5

	local pill = SteelWidgets.makeBadgePill(card, "ROLLING", C.AccentGold, UDim2.fromOffset(102, 20), UDim2.fromScale(1, 0), 6)
	pill.Name = "RarityPill"
	pill.AnchorPoint = Vector2.new(1, 0)

	local reelBox = SteelWidgets.makeGlassCard(card, UDim2.new(1, 0, 0, 56), UDim2.fromOffset(0, 28), C.SlowMoCyan, 8)
	reelBox.Name = "ReelBox"
	reelBox.ZIndex = 5
	local reelLbl = UiTheme.makeLabel(reelBox, "...", 22, true, C.TextMain)
	reelLbl.Name = "ReelLbl"
	reelLbl.Font = Enum.Font.GothamBlack
	reelLbl.Size = UDim2.fromScale(1, 1)
	reelLbl.TextXAlignment = Enum.TextXAlignment.Center
	reelLbl.TextTruncate = Enum.TextTruncate.AtEnd
	reelLbl.ZIndex = 6

	local subLbl = UiTheme.makeLabel(card, "", 12, true, C.TextMuted)
	subLbl.Name = "SubLbl"
	subLbl.Position = UDim2.fromOffset(0, 96)
	subLbl.Size = UDim2.new(1, 0, 0, 28)
	subLbl.TextXAlignment = Enum.TextXAlignment.Center
	subLbl.ZIndex = 5

	cardFrame = card
	table.insert(conns, Remotes.get(Remotes.Names.CrateRevealEvent).OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" then
			showReveal(payload :: Types.CrateRevealPayload)
		end
	end))
end

function CrateRevealUi.Destroy()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	cardFrame, initialized = nil, false
end

return CrateRevealUi
