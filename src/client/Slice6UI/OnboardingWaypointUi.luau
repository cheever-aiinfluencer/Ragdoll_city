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
local Anchors = require(Shared.WorldAnchors)
local Route = require(script.Parent.StarterRoute)
local Toys = require(script.Parent.Parent.Slice2UI.ToybarAndShopUi)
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
local missionTarget: Vector3? = nil
local destination = ""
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
	missionTarget = if typeof(s.TargetPos) == "Vector3" then s.TargetPos else nil
	activeTargetPos, lastPinVis = missionTarget, false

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
		if hintLbl and pos then
			local nextHint
			nextHint, activeTargetPos, destination = Route.resolve(
				stepId, pos, missionTarget, keyboard, pref == Enum.PreferredInput.Gamepad,
				Players.LocalPlayer:GetAttribute("CityNewVisitor") == true,
				Toys.GetEquippedToy() == "GravityGun",
				Anchors.isInsideLab(pos), Anchors.Y.ControlDeckTop
			)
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
	local camera = workspace.CurrentCamera
	if not pin or not camera or not screenGui then return end
	if updateInfo and distLbl then
		local txt = Route.distance(target - pos, camera.CFrame.LookVector)
		if txt ~= lastDistText then lastDistText = txt; distLbl.Text = txt end
	end
	local point, visible = camera:WorldToScreenPoint(target + Vector3.new(0, 3, 0))
	local w = screenGui.AbsoluteSize.X
	local show = visible and studs > 9 and not Modal.IsAnyOpen() and point.X > 68 and point.X < w - 68
		and point.Y > 0 and point.Y < screenGui.AbsoluteSize.Y - 65
	if show ~= lastPinVis then
		lastPinVis = show
		pin.Visible = show
	end
	if show then
		-- Reserve the receipt strip above the marker on short screens.
		local compact = screenGui.AbsoluteSize.Y < 480
		local x = math.round(if compact then math.clamp(point.X, math.min(206, w/2), math.max(w/2, w-246)) else point.X)
		-- In portrait the left rail extends below the compact receipt strip.
		local portrait = w < 550 and screenGui.AbsoluteSize.Y > w
		local minY = if portrait then (if x < 222 then 250 else 177) elseif compact then 118 else 0
		local y = math.round(math.max(point.Y, minY))
		if x ~= lastPinX or y ~= lastPinY then
			lastPinX, lastPinY = x, y
			pin.Position = UDim2.fromOffset(x, y)
		end
		local pinTxt = destination .. " ▼"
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

	local hLbl = UiTheme.makeLabel(card, "", 12, true, C.TextMain)
	hLbl.Position, hLbl.Size, hLbl.TextTruncate, hLbl.ZIndex = UDim2.fromOffset(9, 19), UDim2.new(1, -64, 0, 16), Enum.TextTruncate.AtEnd, 4
	hintLbl = hLbl

	local dLbl = UiTheme.makeLabel(card, "", 12, true, C.SlowMoCyan)
	dLbl.Position, dLbl.Size, dLbl.ZIndex = UDim2.fromOffset(9, 38), UDim2.fromOffset(180, 16), 4
	distLbl = dLbl

	local skipBtn = UiTheme.makeButton(card, "SKIP", C.SteelDark, UDim2.fromOffset(48, 34), 10, 7)
	skipBtn.AnchorPoint, skipBtn.Position, skipBtn.ZIndex = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), 5
	skipBtn.TextColor3, skipBtn.BackgroundTransparency = C.TextMuted, 0.22
	local showExperiment, preview = require(script.Parent.NextExperiment)(card, tLbl, hLbl, dLbl, skipBtn)
	table.insert(connections, skipBtn.Activated:Connect(function()
		if not isMissionVisible then
			preview()
			return
		end
		Remotes.get(Remotes.Names.RequestOnboardingAction):FireServer("Skip")
	end))

	local marker = UiTheme.makeLabel(gui,"",14,true,C.PanelBg)
	marker.Name,marker.Visible = "ObjectivePin",false
	marker.Size,marker.AnchorPoint = UDim2.fromOffset(116,29),Vector2.new(.5,1)
	marker.BackgroundColor3,marker.BackgroundTransparency,marker.TextXAlignment = C.AccentGold,0,Enum.TextXAlignment.Center
	UiTheme.addCorner(marker,8)
	UiTheme.addStroke(marker,C.PanelBg,2,0)
	pin = marker

	local offered = false
	table.insert(connections, Remotes.get(Remotes.Names.OnboardingStateSync).OnClientEvent:Connect(function(s)
		if offered then return end
		local finished = isMissionVisible and stepId == "ReleaseBayDoor" and type(s) == "table" and s.Completed
		applySnapshot(s)
		if finished and player:GetAttribute("CityNewVisitor") == true then
			offered = true
			showExperiment()
		end
	end))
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
