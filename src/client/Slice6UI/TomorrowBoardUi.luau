--!strict
-- Phase E: Machined Steel & Glass Tomorrow Events & 20h Incubator Modal ([U] key / Left-Rail EVENTS DockTile).

local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomAssetIds = require(Shared:WaitForChild("CustomAssetIds") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local ModalManager = require(UIFolder:WaitForChild("ModalManager") :: ModuleScript)
local UiTheme = require(UIFolder:WaitForChild("UiTheme") :: ModuleScript)
local SteelWidgets = require(UIFolder:WaitForChild("SteelWidgets") :: ModuleScript)
local Shell = require(script.Parent:WaitForChild("CityDrawer") :: ModuleScript)

local C = UiTheme.Colors
local TomorrowBoardUi = {}
local initialized, isOpen = false, false
local latestSnap: Types.TomorrowBoardSnapshot? = nil
local conns: { RBXScriptConnection } = {}
local modalGui: ScreenGui?, toggleGui: ScreenGui?, drawer: Frame? = nil, nil, nil
local todayTitle: TextLabel?, todayBonus: TextLabel?, tomTitle: TextLabel?, tomBonus: TextLabel?, countdownLbl: TextLabel? = nil, nil, nil, nil, nil
local incStatusLbl: TextLabel?, incBtn: TextButton? = nil, nil

local function formatClock(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%02dh %02dm %02ds", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
end

local function refreshView()
	local snap = latestSnap
	if not snap then return end
	if todayTitle then todayTitle.Text = "LIVE TODAY: " .. snap.TodayTitle end
	if todayBonus then todayBonus.Text = snap.TodayBonusText end
	if tomTitle then tomTitle.Text = "TOMORROW: " .. snap.TomorrowTitle end
	if tomBonus then tomBonus.Text = snap.TomorrowBonusText end
	if countdownLbl then countdownLbl.Text = "RESETS IN " .. formatClock(snap.SecondsUntilReset) end
	if incStatusLbl and incBtn then
		if snap.IncubatorReady then
			incStatusLbl.Text = "READY TO HATCH: " .. snap.IncubatorRecipeName .. " (+$350 + Trophy!)"
			incStatusLbl.TextColor3 = C.CashGreen
			incBtn.Text = "HATCH RARE SERUM"
			incBtn.BackgroundColor3 = C.CashGreen
			incBtn.TextColor3 = C.SteelDark
		elseif snap.Incubator.Active then
			incStatusLbl.Text = string.format("BREWING: %s  •  Ready in %s", snap.IncubatorRecipeName, formatClock(snap.IncubatorRemainingSec))
			incStatusLbl.TextColor3 = C.SlowMoCyan
			incBtn.Text = "BREWING..."
			incBtn.BackgroundColor3 = C.PanelLight
			incBtn.TextColor3 = C.TextMain
		else
			incStatusLbl.Text = "Insert a mystery catalyst to hatch an undiscovered Rare Serum in 20 hours!"
			incStatusLbl.TextColor3 = C.TextMuted
			incBtn.Text = "START 20H INCUBATOR"
			incBtn.BackgroundColor3 = C.AccentGold
			incBtn.TextColor3 = C.SteelDark
		end
	end
end

local function setOpen(open: boolean)
	isOpen = open
	if drawer then drawer.Visible = open end
	if open then
		Remotes.get(Remotes.Names.RequestTomorrowAction):FireServer("Sync")
		refreshView()
	end
end

function TomorrowBoardUi.Toggle()
	if isOpen then ModalManager.Close("TomorrowBoard") else ModalManager.Open("TomorrowBoard"); setOpen(true) end
end

function TomorrowBoardUi.Init()
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end
	local pg = player:WaitForChild("PlayerGui", 10)
	if not pg then return end

	-- Left-Rail Dock Tile
	local tGui = Instance.new("ScreenGui")
	tGui.Name, tGui.ResetOnSpawn, tGui.ScreenInsets = "EventsDockTileGui", false, Enum.ScreenInsets.CoreUISafeInsets
	tGui.Parent = pg
	toggleGui = tGui
	local anchor = Instance.new("Frame")
	anchor.Name, anchor.BackgroundTransparency, anchor.Size = "EventsToggleAnchor", 1, UDim2.fromOffset(66, 66)
	anchor.Parent = tGui
	Instance.new("UIScale").Parent = anchor
	local tileBtn = UiTheme.makeIconTile(anchor, "EventsToggleBtn", CustomAssetIds.GetIcon("HudIcons", "DailyGift"), C.AccentGold, 66, "F4", "Tomorrow Events", "EVENTS")
	table.insert(conns, tileBtn.Activated:Connect(TomorrowBoardUi.Toggle))

	local mGui = Instance.new("ScreenGui")
	mGui.Name, mGui.ResetOnSpawn, mGui.DisplayOrder = "TomorrowBoardGui", false, 54
	mGui.ScreenInsets, mGui.ZIndexBehavior, mGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, pg
	modalGui = mGui

	local d = Shell.build(mGui, conns, "TomorrowBoardModal", "TOMORROW EVENTS & 20H INCUBATOR", C.AccentGold, 410, function()
		ModalManager.Close("TomorrowBoard")
	end)
	drawer = d

	-- Today card
	local todayCard = SteelWidgets.makeGlassCard(d, UDim2.new(1, 0, 0, 72), UDim2.fromOffset(0, 56), C.CashGreen, 10)
	todayCard.ZIndex = 5
	UiTheme.addPadding(todayCard, 12, 8)
	local tT = UiTheme.makeLabel(todayCard, "LIVE TODAY: Loading...", 15, true, C.CashGreen)
	tT.Font, tT.Size, tT.ZIndex = Enum.Font.GothamBlack, UDim2.new(1, 0, 0, 24), 6
	local tB = UiTheme.makeLabel(todayCard, "", 12, false, C.TextMain)
	tB.Position, tB.Size, tB.ZIndex = UDim2.fromOffset(0, 28), UDim2.new(1, 0, 0, 24), 6
	todayTitle, todayBonus = tT, tB

	-- Tomorrow card
	local tomCard = SteelWidgets.makeGlassCard(d, UDim2.new(1, 0, 0, 96), UDim2.fromOffset(0, 138), C.AccentGold, 10)
	tomCard.ZIndex = 5
	UiTheme.addPadding(tomCard, 12, 8)
	local tmT = UiTheme.makeLabel(tomCard, "TOMORROW: Loading...", 15, true, C.AccentGold)
	tmT.Font, tmT.Size, tmT.ZIndex = Enum.Font.GothamBlack, UDim2.new(1, 0, 0, 24), 6
	local tmB = UiTheme.makeLabel(tomCard, "", 12, false, C.TextMain)
	tmB.Position, tmB.Size, tmB.ZIndex = UDim2.fromOffset(0, 28), UDim2.new(1, 0, 0, 22), 6
	local cdLbl = UiTheme.makeLabel(tomCard, "RESETS IN 00h 00m 00s", 13, true, C.SlowMoCyan)
	cdLbl.Position, cdLbl.Size, cdLbl.ZIndex = UDim2.fromOffset(0, 54), UDim2.new(1, -170, 0, 22), 6
	local notifyBtn = UiTheme.makeButton(tomCard, "NOTIFY ME", C.SlowMoCyan, UDim2.fromOffset(152, 30), 11, 8)
	notifyBtn.AnchorPoint, notifyBtn.Position = Vector2.new(1, 1), UDim2.fromScale(1, 1)
	notifyBtn.TextColor3, notifyBtn.ZIndex = C.SteelDark, 6
	table.insert(conns, notifyBtn.Activated:Connect(function()
		pcall(function()
			if ExperienceNotificationService:CanPromptOptInAsync() then
				ExperienceNotificationService:PromptOptIn()
			end
		end)
	end))
	tomTitle, tomBonus, countdownLbl = tmT, tmB, cdLbl

	-- 20-Hour Bio-Lab Incubator Card
	local incCard = SteelWidgets.makeGlassCard(d, UDim2.new(1, 0, 0, 134), UDim2.fromOffset(0, 244), C.AccentPurple, 10)
	incCard.ZIndex = 5
	UiTheme.addPadding(incCard, 12, 10)
	local incHead = UiTheme.makeLabel(incCard, "20-HOUR BIO-LAB RARE SERUM INCUBATOR", 14, true, C.AccentPurple)
	incHead.Font, incHead.Size, incHead.ZIndex = Enum.Font.GothamBlack, UDim2.new(1, 0, 0, 22), 6
	local incStat = UiTheme.makeLabel(incCard, "Syncing Incubator...", 12, false, C.TextMuted)
	incStat.Position, incStat.Size, incStat.TextWrapped, incStat.ZIndex = UDim2.fromOffset(0, 28), UDim2.new(1, 0, 0, 42), true, 6
	local iBtn = UiTheme.makeButton(incCard, "START 20H INCUBATOR", C.AccentGold, UDim2.new(1, 0, 0, 38), 13, 9)
	iBtn.Position, iBtn.TextColor3, iBtn.ZIndex = UDim2.new(0, 0, 1, -38), C.SteelDark, 6
	table.insert(conns, iBtn.Activated:Connect(function()
		local snap = latestSnap
		if not snap then return end
		if snap.IncubatorReady then
			Remotes.get(Remotes.Names.RequestTomorrowAction):FireServer("ClaimIncubator")
		elseif not snap.Incubator.Active then
			Remotes.get(Remotes.Names.RequestTomorrowAction):FireServer("StartIncubator")
		end
	end))
	incStatusLbl, incBtn = incStat, iBtn

	ModalManager.Register("TomorrowBoard", {
		IsOpen = function() return isOpen end,
		Close = function() setOpen(false) end,
	})

	table.insert(conns, Remotes.get(Remotes.Names.TomorrowBoardSync).OnClientEvent:Connect(function(snap: any)
		if typeof(snap) == "table" then
			latestSnap = snap :: Types.TomorrowBoardSnapshot
			if isOpen then refreshView() end
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if not gp and input.KeyCode == Enum.KeyCode.F4 then
			TomorrowBoardUi.Toggle()
		end
	end))
end

function TomorrowBoardUi.Destroy()
	ModalManager.Unregister("TomorrowBoard")
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if modalGui then modalGui:Destroy(); modalGui = nil end
	if toggleGui then toggleGui:Destroy(); toggleGui = nil end
	drawer, initialized, isOpen = nil, false, false
end

return TomorrowBoardUi
