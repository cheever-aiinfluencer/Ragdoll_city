--!strict
-- Pass B 7-Step Starter Mission HUD card + glowing floating 3D distance waypoint pin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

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
local waypointPart: Part? = nil
local waypointGui: BillboardGui? = nil
local beaconTitleLbl: TextLabel? = nil
local beaconDistLbl: TextLabel? = nil
local activeTargetPos: Vector3? = nil
local isMissionVisible = false

local function getPlayerPos(): Vector3?
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") then hrp.Position else nil
end

local function createWaypointBeacon(): (Part, BillboardGui, TextLabel, TextLabel)
	local existing = workspace:FindFirstChild("OnboardingWaypointAnchor")
	if existing then existing:Destroy() end

	local anchor = Instance.new("Part")
	anchor.Name = "OnboardingWaypointAnchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Anchored, anchor.Transparency = true, 1
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = false, false, false, false

	local bb = Instance.new("BillboardGui")
	bb.Name = "OnboardingWaypointBillboard"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(196, 68)
	bb.StudsOffset = Vector3.new(0, 1.4, 0)
	bb.MaxDistance = 1200
	bb.Enabled = false
	bb.Parent = anchor

	local pill = UiTheme.makePanel(bb, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 0), C.PanelBg, 0.14, 10)
	UiTheme.addStroke(pill, C.AccentGold, 1.5, 0.15)
	UiTheme.addPadding(pill, 8, 4)

	local bTitle = UiTheme.makeLabel(pill, "1/7 Rob a Store Register", 11, true, C.AccentGold)
	bTitle.Size, bTitle.TextXAlignment, bTitle.TextTruncate = UDim2.new(1, 0, 0, 15), Enum.TextXAlignment.Center, Enum.TextTruncate.AtEnd

	local bDist = UiTheme.makeLabel(pill, "0 studs", 11, true, C.SlowMoCyan)
	bDist.Position, bDist.Size, bDist.TextXAlignment = UDim2.fromOffset(0, 15), UDim2.new(1, 0, 0, 14), Enum.TextXAlignment.Center

	local diamond = UiTheme.makePanel(bb, UDim2.fromOffset(16, 16), UDim2.new(0.5, 0, 0, 52), C.SlowMoCyan, 0.05, 3)
	diamond.AnchorPoint, diamond.Rotation = Vector2.new(0.5, 0.5), 45
	UiTheme.addStroke(diamond, C.AccentGold, 2, 0.05)

	return anchor, bb, bTitle, bDist
end

local function updateVisibility()
	if cardFrame then cardFrame.Visible = isMissionVisible end
	if waypointPart and waypointGui then
		if isMissionVisible and activeTargetPos then
			waypointPart.Position = activeTargetPos
			waypointPart.Parent = workspace
			waypointGui.Enabled = true
		else
			waypointGui.Enabled = false
			waypointPart.Parent = nil
		end
	end
end

local function applySnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local s = snapshot :: Types.OnboardingSnapshot
	isMissionVisible = s.Active == true and not s.Skipped and not s.Completed
	activeTargetPos = if typeof(s.TargetPos) == "Vector3" then s.TargetPos else nil

	if titleLbl then titleLbl.Text = s.StepTitle or "" end
	if hintLbl then hintLbl.Text = s.StepHint or "" end
	if beaconTitleLbl then beaconTitleLbl.Text = s.StepTitle or "" end
	updateVisibility()
end

local function onRenderStep()
	if not isMissionVisible or not activeTargetPos then return end
	local target = activeTargetPos
	if waypointPart then
		local bob = math.sin(os.clock() * 3.2) * 0.45
		waypointPart.Position = Vector3.new(target.X, target.Y + bob, target.Z)
	end
	local playerPos = getPlayerPos()
	if not playerPos then return end
	local studs = math.floor((target - playerPos).Magnitude + 0.5)
	if distLbl then distLbl.Text = string.format("%dm", studs) end
	if beaconDistLbl then beaconDistLbl.Text = string.format("%d studs", studs) end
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
	UiTheme.attachResponsiveScale(anchor, connections)

	local card = UiTheme.makePanel(anchor, UDim2.fromOffset(256, 60), UDim2.fromOffset(0, 0), C.PanelBg, 0.1, 10)
	card.AnchorPoint = Vector2.new(1, 0)
	card.Name, card.Visible = "OnboardingMissionCard", false
	UiTheme.addStroke(card, C.SlowMoCyan, 1.5, 0.2)
	UiTheme.addPadding(card, 10, 7)
	cardFrame = card

	local accentBar = UiTheme.makePanel(card, UDim2.new(0, 3, 1, 0), UDim2.fromOffset(0, 0), C.AccentGold, 0, 2)
	accentBar.Name = "AccentBar"

	local tLbl = UiTheme.makeLabel(card, "1/7 Rob a Store Register · +$500", 11, true, C.AccentGold)
	tLbl.Position, tLbl.Size, tLbl.TextTruncate = UDim2.fromOffset(8, 0), UDim2.new(1, -56, 0, 18), Enum.TextTruncate.AtEnd
	titleLbl = tLbl

	local hLbl = UiTheme.makeLabel(card, "Hold [E] at Burger Blitz Register", 10, false, C.TextMuted)
	hLbl.Position, hLbl.Size, hLbl.TextTruncate = UDim2.fromOffset(8, 19), UDim2.new(1, -56, 0, 15), Enum.TextTruncate.AtEnd
	hintLbl = hLbl

	local dLbl = UiTheme.makeLabel(card, "0m", 11, true, C.SlowMoCyan)
	dLbl.Position, dLbl.Size = UDim2.fromOffset(8, 36), UDim2.fromOffset(96, 15)
	distLbl = dLbl

	local skipBtn = UiTheme.makeButton(card, "Skip", C.PanelLight, UDim2.fromOffset(44, 24), 10, 6)
	skipBtn.AnchorPoint, skipBtn.Position = Vector2.new(1, 1), UDim2.fromScale(1, 1)
	skipBtn.TextColor3 = C.TextMuted
	table.insert(connections, skipBtn.Activated:Connect(function()
		Remotes.get(Remotes.Names.RequestOnboardingAction):FireServer("Skip")
	end))

	local part, bb, bTitle, bDist = createWaypointBeacon()
	waypointPart, waypointGui, beaconTitleLbl, beaconDistLbl = part, bb, bTitle, bDist

	table.insert(connections, Remotes.get(Remotes.Names.OnboardingStateSync).OnClientEvent:Connect(applySnapshot))
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStep))
	Remotes.get(Remotes.Names.RequestOnboardingAction):FireServer("Sync")
end

function OnboardingWaypointUi.Destroy()
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	if waypointPart then waypointPart:Destroy(); waypointPart = nil end
	cardFrame, titleLbl, hintLbl, distLbl, waypointGui, beaconTitleLbl, beaconDistLbl = nil, nil, nil, nil, nil, nil, nil
	activeTargetPos, isMissionVisible, initialized = nil, false, false
end

return OnboardingWaypointUi
