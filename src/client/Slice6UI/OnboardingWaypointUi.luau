--!strict
-- Pass B 7-Step Starter Mission HUD card + glowing floating 3D distance waypoint pin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme") :: ModuleScript)

local C = UiTheme.Colors
local OnboardingWaypointUi = {}

local initialized = false
local connections: { RBXScriptConnection } = {}
local screenGui: ScreenGui? = nil
local cardFrame: Frame? = nil
local titleLbl: TextLabel? = nil
local hintLbl: TextLabel? = nil
local distLbl: TextLabel? = nil
local pin: TextLabel? = nil
local Modal = require(script.Parent.Parent.UI.ModalManager)
local activeTargetPos: Vector3? = nil
local isMissionVisible = false

local function getPlayerPos(): Vector3?
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") then hrp.Position else nil
end

local function updateVisibility()
	if cardFrame then cardFrame.Visible = isMissionVisible end
	if pin then pin.Visible = false end
end

local stepId = ""
local lastHintText, lastDistText, lastPinText = "", "", ""
local lastPinX, lastPinY, lastPinVis = -1, -1, false
local hintElapsed = 0.15

local function applySnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local s = snapshot :: Types.OnboardingSnapshot
	isMissionVisible = s.Active == true and not s.Skipped and not s.Completed
	stepId = s.StepId or ""
	hintElapsed = 0.15
	lastDistText = ""
	if distLbl then distLbl.Text = "" end
	activeTargetPos = if typeof(s.TargetPos) == "Vector3" then s.TargetPos else nil

	if titleLbl then titleLbl.Text = s.StepTitle or "" end
	if hintLbl then lastHintText = s.StepHint or ""; hintLbl.Text = lastHintText end

	updateVisibility()
end

local function onRenderStep(dt: number)
	if not isMissionVisible then return end
	hintElapsed += dt
	local updateInfo = hintElapsed >= 0.15
	if not updateInfo and not lastPinVis then return end
	local pos = getPlayerPos()
	if updateInfo then
		hintElapsed = 0
		local pref = UserInputService.PreferredInput
		local keyboard = pref == Enum.PreferredInput.KeyboardAndMouse
		if hintLbl then
			local nextHint: string? = nil
			if stepId == "StreetWelcome" then
				local pad = pref == Enum.PreferredInput.Gamepad
				nextHint = if keyboard then "Face an NPC • Press E" elseif pad then "Face an NPC • Press Y" else "Face an NPC • Tap TAUNT"
			elseif stepId == "RobRegister" and pos then
				local inside = pos.Z < -31 and pos.Z > -52 and math.abs(pos.X + 50) < 14
				activeTargetPos = if inside then Vector3.new(-50,4.43,-43.5) else Vector3.new(-50,4.25,-31)
				nextHint = if inside then (if keyboard then "Hold E at the register" else "Hold the register prompt") else (if keyboard then "Open the door with E" else "Use the door prompt")
			elseif stepId == "UnlockWeapon" then
				nextHint = if keyboard then "Arsenal [B] • Buy an item" else "Arsenal • Buy an item"
			elseif stepId == "CallCar" then
				nextHint = if keyboard then "Arsenal [B] → + CAR" else "Arsenal → + CAR"
			elseif stepId == "LaunchRamp" then
				nextHint = "Yellow ramp or lab entry"
			elseif stepId == "TriggerHazard" and pos and Players.LocalPlayer:GetAttribute("CityIntroStep")==5 then
				local inside = math.abs(pos.X)<32 and pos.Z < -31 and pos.Z > -85
				activeTargetPos = if inside then Vector3.new(-16,15.5,-72.5) else Vector3.new(-24.5,4,-32)
				nextHint = if inside then "Upstairs • Pull a lever" else "Use LAB ENTRY on the left"
			elseif stepId == "MixSyringe" then
				nextHint = if keyboard then "Mixer [L] • Pick 2–3 serums" else "World → Lab • Pick 2–3 serums"
			end
			if nextHint and nextHint ~= lastHintText then
				lastHintText = nextHint
				hintLbl.Text = nextHint
			end
		end
	end
	if not activeTargetPos then
		if pin and lastPinVis then lastPinVis = false; pin.Visible = false end
		return
	end
	local target = activeTargetPos
	if not pos then return end
	local studs = math.floor((target - pos).Magnitude + 0.5)
	if updateInfo and distLbl then
		local txt = string.format("%d studs", studs)
		if txt ~= lastDistText then lastDistText = txt; distLbl.Text = txt end
	end
	local camera = workspace.CurrentCamera
	if not pin or not camera or not screenGui then return end
	local point, visible = camera:WorldToScreenPoint(target + Vector3.new(0, 3, 0))
	local w = screenGui.AbsoluteSize.X
	local show = visible and studs > 9 and not Modal.IsAnyOpen() and point.X > 68 and point.X < w - 68
		and point.Y > 0 and point.Y < screenGui.AbsoluteSize.Y - 65
	if show ~= lastPinVis then
		lastPinVis = show
		pin.Visible = show
	end
	if show then
		-- Keep the marker below the wallet/tasks strip and outside the two dock columns.
		local compact = screenGui.AbsoluteSize.Y < 480
		local x = math.round(if compact then math.clamp(point.X, math.min(206, w/2), math.max(w/2, w-246)) else point.X)
		local y = math.round(if compact then math.max(point.Y, 100) else point.Y)
		if x ~= lastPinX or y ~= lastPinY then
			lastPinX, lastPinY = x, y
			pin.Position = UDim2.fromOffset(x, y)
		end
		local pinTxt = if stepId == "RobRegister" then (if target.Z == -31 then "Burger Blitz ▼" else "Register ▼") elseif stepId == "EnterBioLab" or target.Z == -32 then "Lab Entry ▼" else "Objective ▼"
		if pinTxt ~= lastPinText then
			lastPinText = pinTxt
			pin.Text = pinTxt
		end
	end
end

function OnboardingWaypointUi.Init()
	if initialized then return end
	initialized = true
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end)
	local player = Players.LocalPlayer
	if not player then return end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "Slice6OnboardingGui", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 14
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	local anchor = UiTheme.makePanel(gui, UDim2.fromOffset(0, 0), UDim2.new(1, -12, 0, 10), nil, 1)
	anchor.Name, anchor.ClipsDescendants = "OnboardingCardAnchor", false
	UiTheme.attachResponsiveScale(anchor, connections, 0.72)

	local card = UiTheme.makePanel(anchor, UDim2.fromOffset(274, 68), UDim2.fromOffset(0, 0), C.PanelBg, 0.16, 10)
	card.AnchorPoint = Vector2.new(1, 0)
	card.Name, card.Visible = "OnboardingMissionCard", false
	UiTheme.applyGlass(card, C.AccentGold, { CornerRadius = 10, StrokeThickness = 1.3, Transparency = 0.2, SheenPeriod = 6.4 })
	UiTheme.addPadding(card, 10, 7)
	cardFrame = card

	local accentBar = UiTheme.makePanel(card, UDim2.new(0, 3, 1, -4), UDim2.fromOffset(0, 2), C.AccentGold, 0, 2)
	accentBar.Name, accentBar.ZIndex = "AccentBar", 4

	local tLbl = UiTheme.makeLabel(card, "1/7  Burger Blitz", 13, true, C.AccentGold)
	tLbl.Font, tLbl.Position, tLbl.Size, tLbl.TextTruncate, tLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(9, 0), UDim2.new(1, -62, 0, 17), Enum.TextTruncate.AtEnd, 4
	titleLbl = tLbl

	local hLbl = UiTheme.makeLabel(card, "Hold [E] at Burger Blitz Register", 11, false, C.TextMain)
	hLbl.Position, hLbl.Size, hLbl.TextTruncate, hLbl.ZIndex = UDim2.fromOffset(9, 19), UDim2.new(1, -64, 0, 16), Enum.TextTruncate.AtEnd, 4
	hintLbl = hLbl

	local dLbl = UiTheme.makeLabel(card, "", 10, true, C.SlowMoCyan)
	dLbl.Position, dLbl.Size, dLbl.ZIndex = UDim2.fromOffset(9, 38), UDim2.fromOffset(100, 14), 4
	distLbl = dLbl

	local skipBtn = UiTheme.makeButton(card, "SKIP", C.SteelDark, UDim2.fromOffset(48, 34), 10, 7)
	skipBtn.AnchorPoint, skipBtn.Position, skipBtn.ZIndex = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), 5
	skipBtn.TextColor3, skipBtn.BackgroundTransparency = C.TextMuted, 0.22
	table.insert(connections, skipBtn.Activated:Connect(function()
		Remotes.get(Remotes.Names.RequestOnboardingAction):FireServer("Skip")
	end))

	local marker = UiTheme.makeLabel(gui,"",14,true,C.PanelBg)
	marker.Name,marker.Visible = "ObjectivePin",false
	marker.Size,marker.AnchorPoint = UDim2.fromOffset(116,29),Vector2.new(.5,1)
	marker.BackgroundColor3,marker.BackgroundTransparency,marker.TextXAlignment = C.AccentGold,0,Enum.TextXAlignment.Center
	UiTheme.addCorner(marker,8)
	UiTheme.addStroke(marker,C.PanelBg,2,0)
	pin = marker

	table.insert(connections, Remotes.get(Remotes.Names.OnboardingStateSync).OnClientEvent:Connect(applySnapshot))
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStep))
	Remotes.get(Remotes.Names.RequestOnboardingAction):FireServer("Sync")
end

function OnboardingWaypointUi.Destroy()
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	cardFrame, titleLbl, hintLbl, distLbl, pin = nil, nil, nil, nil, nil
	activeTargetPos, isMissionVisible, initialized = nil, false, false
	lastHintText, lastDistText, lastPinText, lastPinX, lastPinY, lastPinVis, hintElapsed = "", "", "", -1, -1, false, 0.15
end

return OnboardingWaypointUi
