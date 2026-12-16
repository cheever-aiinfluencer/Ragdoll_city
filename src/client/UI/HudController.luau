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
local initialized, cleanModeEnabled, xrayEnabled, unlockPulseActive = false, GameConfig.Maturity.DefaultVfxMode == "CleanXRay", false, false
local toastSeq = 0
local connections: { RBXScriptConnection } = {}
local screenGui: ScreenGui?, unlockPulseTween: Tween? = nil, nil
local topLeft: HudPanels.TopLeftRefs?, topRight: HudPanels.TopRightRefs? = nil, nil
local toastFrame: Frame?, toastLabel: TextLabel? = nil, nil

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

local function setUnlockPulse(stroke: UIStroke, active: boolean)
	if active == unlockPulseActive then return end
	unlockPulseActive = active
	if unlockPulseTween then unlockPulseTween:Cancel(); unlockPulseTween = nil end
	stroke.Color = UiTheme.Colors.AccentGold
	if active then
		stroke.Thickness, stroke.Transparency = 1.6, 0.05
		local tw = TweenService:Create(stroke, TweenInfo.new(0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Thickness = 2.6, Transparency = 0.45,
		})
		unlockPulseTween = tw; tw:Play()
	else
		stroke.Thickness, stroke.Transparency = 1.5, 0.35
	end
end

local function applyUnlockGoal(ug: HudPanels.UnlockGoalRefs, snapshot: Types.HudSnapshot)
	local nextUnlock = (snapshot :: any).NextUnlock
	local barTi = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if typeof(nextUnlock) == "table" and typeof(nextUnlock.Name) == "string" and typeof(nextUnlock.Cost) == "number" then
		local curCash = if typeof(nextUnlock.Cash) == "number" then nextUnlock.Cash else snapshot.Cash
		local cost = math.max(1, nextUnlock.Cost)
		local ready = curCash >= cost
		TweenService:Create(ug.BarFill, barTi, { Size = UDim2.fromScale(math.clamp(curCash / cost, 0, 1), 1) }):Play()
		ug.CostLabel.Text = string.format("%s / %s", formatMoney(curCash), formatMoney(cost))
		if ready then
			ug.Title.Text, ug.Title.TextColor3 = "🏆 READY! Click to Buy", UiTheme.Colors.CashGreen
			ug.CostLabel.TextColor3 = UiTheme.Colors.AccentGold
			setUnlockPulse(ug.Stroke, true)
		else
			ug.Title.Text, ug.Title.TextColor3 = "🏆 Unlock: " .. nextUnlock.Name, UiTheme.Colors.AccentGold
			ug.CostLabel.TextColor3 = UiTheme.Colors.TextMuted
			setUnlockPulse(ug.Stroke, false)
		end
	else
		ug.Title.Text, ug.Title.TextColor3 = "🏆 ALL 21 WEAPONS UNLOCKED!", UiTheme.Colors.AccentGold
		ug.CostLabel.Text, ug.CostLabel.TextColor3 = "MAXED", UiTheme.Colors.AccentGold
		TweenService:Create(ug.BarFill, barTi, { Size = UDim2.fromScale(1, 1) }):Play()
		setUnlockPulse(ug.Stroke, false)
		ug.Stroke.Transparency = 0.15
	end
end

function HudController.SetSlowMoIndicator(active: boolean)
	if topLeft then topLeft.SlowMoBadge.Visible = active end
end

function HudController.ShowToast(message: string, accent: "Info" | "Reward" | "Alert")
	if not (toastFrame and toastLabel) then return end
	toastSeq += 1
	local mySeq = toastSeq
	toastFrame.BackgroundColor3 = if accent == "Reward" then UiTheme.Colors.ToastReward elseif accent == "Alert" then UiTheme.Colors.ToastAlert else UiTheme.Colors.ToastInfo
	toastLabel.Text, toastFrame.Position, toastFrame.Visible = message, UDim2.new(0.5, 0, 0, -44), true
	local character = Players.LocalPlayer.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local seated = hum and hum.SeatPart ~= nil
	local destination = if seated then UDim2.new(.5,0,1,-62) else UDim2.new(.5,0,0,58)
	if seated then toastFrame.Position = UDim2.new(.5,0,1,4) end
	TweenService:Create(toastFrame, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = destination }):Play()
	task.delay(2.8, function()
		if toastSeq ~= mySeq or not toastFrame then return end
		local hideTween = TweenService:Create(toastFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = if seated then UDim2.new(.5,0,1,4) else UDim2.new(.5,0,0,-48) })
		hideTween:Play()
		hideTween.Completed:Once(function() if toastSeq == mySeq and toastFrame then toastFrame.Visible = false end end)
	end)
end

local function applyWantedStars(stars: number)
	if not topLeft then return end
	local count = math.clamp(math.floor(stars or 0), 0, 5)
	local wallet = topLeft.CashLabel.Parent
	local status = wallet and wallet.Parent
	if status and status:IsA("Frame") then
		status.Size = UDim2.fromOffset(158, if count > 0 then 64 else 42)
		local row = status:FindFirstChild("WantedRow")
		if row and row:IsA("Frame") then row.Visible = count > 0 end
	end
	for i, star in topLeft.StarLabels do
		star.TextColor3 = if i <= count then UiTheme.Colors.StarLit else UiTheme.Colors.StarDim
	end
	for i, starImg in topLeft.StarImages do
		local lit = i <= count
		starImg.ImageColor3 = if lit then Color3.new(1, 1, 1) else UiTheme.Colors.StarDim
		starImg.ImageTransparency = if lit then 0 else 0.55
	end
end

function HudController.ApplySnapshot(snapshot: Types.HudSnapshot)
	if topLeft then
		topLeft.CashLabel.Text = formatMoney(snapshot.Cash)
		topLeft.DummyCountLabel.Text = string.format("Dummies: %d", snapshot.ActiveDummyCount)
		topLeft.SlowMoBadge.Visible = snapshot.SlowMoActive
		applyWantedStars(snapshot.WantedStars)
	end
	if topRight then
		applyUnlockGoal(topRight.UnlockGoal, snapshot)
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
	toastFrame, toastLabel = HudPanels.buildToast(notices, connections)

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
	if unlockPulseTween then unlockPulseTween:Cancel(); unlockPulseTween = nil end
	unlockPulseActive = false
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	topLeft, topRight, toastFrame, toastLabel, initialized = nil, nil, nil, nil, false
end

return HudController
