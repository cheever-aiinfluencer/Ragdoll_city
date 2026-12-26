--!strict
-- Server-synced HUD controller: Cash/Wanted/SlowMo, Unlock Goal Pill, 3-slot Stunt Clipboard, Reset/Clean toggles, Toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local HudPanels = require(script.Parent:WaitForChild("HudPanels"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

export type HudDeps = {
	SlowMoAndVfx: {
		SetCleanMode: ((enabled: boolean) -> ())?, SetVfxMode: ((mode: Types.VfxMode) -> ())?,
		SetXRayEnabled: ((enabled: boolean) -> ())?, IsXRayEnabled: (() -> boolean)?,
	}?,
	InputBinder: any?,
}


local HudController = {}
local deps: HudDeps = {}
local initialized, cleanModeEnabled, xrayEnabled = false, GameConfig.Maturity.DefaultVfxMode == "CleanXRay", false
local Feedback = require(script.Parent.HudFeedback)
local ReceiptQueue = require(script.Parent.ReceiptQueue)
local connections: { RBXScriptConnection } = {}
local screenGui: ScreenGui? = nil
local topLeft: HudPanels.TopLeftRefs?, topRight: HudPanels.TopRightRefs? = nil, nil
local enqueue: ((string, string) -> ())? = nil

local function formatMoney(amount: number): string
	local r = math.max(0, math.floor(amount))
	return if r >= 1000 then string.format("$%d,%03d", math.floor(r / 1000), r % 1000) else string.format("$%d", r)
end

local function getSpawnLocation(): "Lab" | "Street"
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") and WorldAnchors.isInsideLab(hrp.Position) then "Lab" else "Street"
end

local function openArsenalShop()
	local clientRoot = if script.Parent then script.Parent.Parent else nil
	local slice2Ui = if clientRoot then clientRoot:FindFirstChild("Slice2UI") else nil
	local shopMod = if slice2Ui then slice2Ui:FindFirstChild("ToybarAndShopUi") else nil
	if shopMod and shopMod:IsA("ModuleScript") then
		local ok, shop = pcall(require, shopMod)
		if ok and typeof(shop) == "table" and typeof(shop.OpenShop) == "function" then shop.OpenShop() end
	end
end

local function setReadyStroke(stroke: UIStroke, active: boolean)
	stroke.Color = UiTheme.Colors.AccentGold
	stroke.Thickness, stroke.Transparency = if active then 2 else 1.5, if active then 0.05 else 0.35
end

local function applyUnlockGoal(ug: HudPanels.UnlockGoalRefs, snapshot: Types.HudSnapshot)
	local nextUnlock = (snapshot :: any).NextUnlock
	local barTi = TweenInfo.new(if Feedback.motion() then 0.28 else 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if typeof(nextUnlock) == "table" and typeof(nextUnlock.Name) == "string" and typeof(nextUnlock.Cost) == "number" then
		local curCash = if typeof(nextUnlock.Cash) == "number" then nextUnlock.Cash else snapshot.Cash
		local cost = math.max(1, nextUnlock.Cost)
		local ready = curCash >= cost
		TweenService:Create(ug.BarFill, barTi, { Size = UDim2.fromScale(math.clamp(curCash / cost, 0, 1), 1) }):Play()
		ug.CostLabel.Text = string.format("%s / %s", formatMoney(curCash), formatMoney(cost))
		if ready then
			ug.Title.Text, ug.Title.TextColor3 = "🏆 READY! Click to Buy", UiTheme.Colors.CashGreen
			ug.CostLabel.TextColor3 = UiTheme.Colors.AccentGold
			setReadyStroke(ug.Stroke, true)
		else
			ug.Title.Text, ug.Title.TextColor3 = "🏆 Unlock: " .. nextUnlock.Name, UiTheme.Colors.AccentGold
			ug.CostLabel.TextColor3 = UiTheme.Colors.TextMuted
			setReadyStroke(ug.Stroke, false)
		end
	else
		ug.Title.Text, ug.Title.TextColor3 = "🏆 ALL 21 WEAPONS UNLOCKED!", UiTheme.Colors.AccentGold
		ug.CostLabel.Text, ug.CostLabel.TextColor3 = "MAXED", UiTheme.Colors.AccentGold
		TweenService:Create(ug.BarFill, barTi, { Size = UDim2.fromScale(1, 1) }):Play()
		setReadyStroke(ug.Stroke, false)
		ug.Stroke.Transparency = 0.15
	end
end

function HudController.SetSlowMoIndicator(active: boolean)
	if topLeft then topLeft.SlowMoBadge.Visible = active end
end

function HudController.ShowToast(message: string, accent: "Info" | "Reward" | "Alert")
	if enqueue then enqueue(message, accent) end
end

local function applyWantedStars(stars: number)
	if not topLeft then return end
	local count = math.clamp(math.floor(stars or 0), 0, 5)
	local active = count > 0 or (Players.LocalPlayer:GetAttribute("WantedHeat") or 0) > 0
	local tlRoot = if screenGui then screenGui:FindFirstChild("TopLeftStatus") else nil
	local tray = if tlRoot then tlRoot:FindFirstChild("WantedTray") else nil
	if tray and tray:IsA("Frame") then
		tray.Visible = active
	end
	for i, star in topLeft.StarLabels do
		Feedback.star(star, i <= count)
		star.TextColor3 = if i <= count then UiTheme.Colors.AccentRed else UiTheme.Colors.StarDim
	end
	for i, starImg in topLeft.StarImages do
		local lit = i <= count
		Feedback.star(starImg, lit)
		starImg.ImageColor3 = if lit then UiTheme.Colors.AccentRed else Color3.fromRGB(72, 84, 102)
		starImg.ImageTransparency = if lit then 0 else 0.42
	end
end

function HudController.ApplySnapshot(snapshot: Types.HudSnapshot)
	if topLeft then
		Feedback.cash(topLeft.CashLabel, snapshot.Cash, formatMoney)
		topLeft.DummyCountLabel.Text = string.format("Dummies: %d", snapshot.ActiveDummyCount)
		topLeft.SlowMoBadge.Visible = snapshot.SlowMoActive
		applyWantedStars(snapshot.WantedStars)
	end
	if topRight then
		applyUnlockGoal(topRight.UnlockGoal, snapshot)
		if topRight.PrestigeGoal then
			local pg = topRight.PrestigeGoal
			local pTitle = snapshot.PrestigeGoalTitle or "👑 KINGPIN: Rank 8 Crown"
			local pProg = snapshot.PrestigeGoalProgress or (snapshot.StreetRank or 1)
			local pMax = math.max(1, snapshot.PrestigeGoalMax or 8)
			pg.Title.Text = pTitle
			pg.CostLabel.Text = string.format("%d / %d", pProg, pMax)
			pg.BarFill.Size = UDim2.fromScale(math.clamp(pProg / pMax, 0, 1), 1)
		end
		for i, row in topRight.StuntRows do
			local entry = snapshot.Stunts[i]
			if entry then
				row.Title.Text, row.Progress.Text, row.Reward.Text = entry.Title, string.format("%d/%d", entry.Progress, entry.Goal), string.format("+$%d", entry.RewardCash)
				row.BarFill.Size = UDim2.fromScale(if entry.Goal > 0 then math.clamp(entry.Progress / entry.Goal, 0, 1) else 0, 1)
			else
				row.Title.Text, row.Progress.Text, row.Reward.Text, row.BarFill.Size = "Waiting for stunts...", "", "", UDim2.fromScale(0, 1)
			end
		end
	end
end

function HudController.Init(hudDeps: HudDeps?)
	if initialized then return end
	initialized, deps = true, hudDeps or {}
	local player = Players.LocalPlayer
	if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "RagdollHud", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, player:WaitForChild("PlayerGui")
	screenGui = gui

	if deps.SlowMoAndVfx and deps.SlowMoAndVfx.IsXRayEnabled then xrayEnabled = deps.SlowMoAndVfx.IsXRayEnabled() end

	topLeft = HudPanels.buildTopLeft(gui, connections)
	topRight = HudPanels.buildTopRight(gui, connections, cleanModeEnabled, xrayEnabled)
	require(script.Parent.HudLayout).bind(gui,connections)
	HudPanels.buildBottomDock(gui, connections, function(archetype: Types.NpcArchetype)
		Remotes.get(Remotes.Names.RequestSpawnDummy):FireServer(archetype, getSpawnLocation())
	end)
	local notices = Instance.new("ScreenGui")
	notices.Name, notices.DisplayOrder, notices.ResetOnSpawn = "CityReceipts", 100, false
	notices.ScreenInsets, notices.Parent = Enum.ScreenInsets.CoreUISafeInsets, gui.Parent
	gui.Destroying:Once(function() notices:Destroy() end)
	enqueue = ReceiptQueue(HudPanels.buildToast(notices, connections))

	if topRight then
		local tr = topRight
		table.insert(connections, tr.UnlockGoal.Button.Activated:Connect(openArsenalShop))
		if tr.ResetStreetBtn then
			table.insert(connections, tr.ResetStreetBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestWorldReset):FireServer("Street") end))
		end
		if tr.ResetLabBtn then
			table.insert(connections, tr.ResetLabBtn.Activated:Connect(function() Remotes.get(Remotes.Names.RequestWorldReset):FireServer("Lab") end))
		end
		if tr.CleanBtn then
			local cleanBtn = tr.CleanBtn
			table.insert(connections, cleanBtn.Activated:Connect(function()
				cleanModeEnabled = not cleanModeEnabled
				cleanBtn.Text = if cleanModeEnabled then "Clean: ON" else "Clean: OFF"
				cleanBtn.BackgroundColor3 = if cleanModeEnabled then UiTheme.Colors.CashGreen else UiTheme.Colors.AccentBlue
				if deps.SlowMoAndVfx then
					if deps.SlowMoAndVfx.SetCleanMode then deps.SlowMoAndVfx.SetCleanMode(cleanModeEnabled)
					elseif deps.SlowMoAndVfx.SetVfxMode then deps.SlowMoAndVfx.SetVfxMode(if cleanModeEnabled then "CleanXRay" else "MildBlood") end
				end
			end))
		end
	end

	table.insert(connections, Remotes.get(Remotes.Names.HudStateSync).OnClientEvent:Connect(HudController.ApplySnapshot))
	table.insert(connections, Remotes.get(Remotes.Names.WantedSyncEvent).OnClientEvent:Connect(function(stars: number)
		applyWantedStars(stars)
	end))
	table.insert(connections, Remotes.get(Remotes.Names.ToastEvent).OnClientEvent:Connect(HudController.ShowToast))
	table.insert(connections, Remotes.get(Remotes.Names.SlowMoChanged).OnClientEvent:Connect(HudController.SetSlowMoIndicator))
end

function HudController.Destroy()
	enqueue = nil
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	topLeft, topRight, initialized = nil, nil, false
end

return HudController
