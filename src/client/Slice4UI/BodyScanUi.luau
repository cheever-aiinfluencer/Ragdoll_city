--!strict
-- Live Combat-Friendly Doctor Monitor ([H]):
-- Stays non-blocking so you can shoot, punch, grab, and test weapons freely while watching live Blood %,
-- Limb HP, Broken Bones, and bolting on Quick Prosthetics! Auto-tracks ragdolls you hit or lock with [J].

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local PhysicsFolder = script.Parent.Parent:WaitForChild("Physics")
local AutoAimController = require(PhysicsFolder:WaitForChild("AutoAimController") :: ModuleScript)
local UiTheme = require(UIFolder:WaitForChild("UiTheme"))

export type BodyScanUiDeps = { BindKeys: boolean?, OnDoctorModeChanged: ((boolean) -> ())? }

local C = UiTheme.Colors
local REFRESH_MIN_SEC = 0.35
local LIMB_ORDER: { Types.LimbId } = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local PROS_LIST: { { Id: Types.ProstheticId, Label: string, Slot: Types.ProstheticSlot } } = {
	{ Id = "SpringLegs", Label = "Spring Legs", Slot = "Legs" },
	{ Id = "JetpackArm", Label = "Jetpack Arm", Slot = "Arms" },
	{ Id = "MagnetHead", Label = "Magnet Head", Slot = "Head" },
	{ Id = "WreckingArm", Label = "Wreck Arm", Slot = "Arms" },
	{ Id = "ThrusterPack", Label = "Thruster", Slot = "Back" },
}

local BodyScanUi = {}
local initialized, doctorModeActive = false, false
local lastRequestAt = 0
local selectedDummy: Model? = nil
local depsRef: BodyScanUiDeps = {}
local connections: { RBXScriptConnection } = {}
local guiRef: ScreenGui?, dockBtn: TextButton? = nil, nil
local sheetFrame: Frame?, bloodFill: Frame? = nil, nil
local headerLbl: TextLabel?, statusBadge: TextLabel?, bloodLbl: TextLabel?, injuredLbl: TextLabel?, brokenLbl: TextLabel? = nil, nil, nil, nil, nil
local limbCells: { [string]: { Fill: Frame, Text: TextLabel } } = {}
local prosButtons: { [string]: { Btn: TextButton, Label: string, Slot: string } } = {}

local function constrainText(obj: TextLabel | TextButton, minSz: number, maxSz: number)
	obj.TextScaled, obj.TextTruncate = true, Enum.TextTruncate.AtEnd
	local tc = Instance.new("UITextSizeConstraint"); tc.MinTextSize, tc.MaxTextSize, tc.Parent = minSz, maxSz, obj
end

local function findNearestDummy(maxDist: number): Model?
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local origin = if hrp and hrp:IsA("BasePart") then hrp.Position else Vector3.zero
	local dummies = workspace:FindFirstChild("Dummies")
	if not dummies then return nil end
	local best: Model?, bestDist = nil, maxDist
	for _, ch in dummies:GetChildren() do
		if ch:IsA("Model") and ch:GetAttribute("IsDummy") == true then
			local root = ch.PrimaryPart or ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
			if root and root:IsA("BasePart") then
				local d = (root.Position - origin).Magnitude
				if d < bestDist then best, bestDist = ch, d end
			end
		end
	end
	return best
end

local function findDummyNearPos(pos: Vector3, maxDist: number): Model?
	local dummies = workspace:FindFirstChild("Dummies")
	if not dummies then return nil end
	local best: Model?, bestDist = nil, maxDist
	for _, ch in dummies:GetChildren() do
		if ch:IsA("Model") and ch:GetAttribute("IsDummy") == true then
			local root = ch.PrimaryPart or ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
			if root and root:IsA("BasePart") then
				local d = (root.Position - pos).Magnitude
				if d < bestDist then best, bestDist = ch, d end
			end
		end
	end
	return best
end

local function requestScan(dummy: Model?, force: boolean?)
	if not doctorModeActive or not dummy or not dummy.Parent then return end
	local now = os.clock()
	if not force and dummy == selectedDummy and (now - lastRequestAt) < REFRESH_MIN_SEC then return end
	selectedDummy = dummy
	lastRequestAt = now
	Remotes.get(Remotes.Names.RequestBodyScan):FireServer(dummy)
end

local function lockCrosshairOrNearest()
	local target = AutoAimController.GetLockedDummy() or findNearestDummy(90)
	if target then
		requestScan(target, true)
	elseif headerLbl then
		headerLbl.Text = "AIM OR HIT ANY RAGDOLL"
	end
end

local function refreshChrome()
	if dockBtn then
		dockBtn.BackgroundColor3 = if doctorModeActive then C.CashGreen else Color3.fromRGB(20, 44, 48)
		dockBtn.TextColor3 = if doctorModeActive then C.PanelBg else C.TextMain
	end
	if sheetFrame then sheetFrame.Visible = doctorModeActive end
end

local function renderScan(scan: Types.BodyScanResult)
	if headerLbl then
		local mut = if scan.MutationName and scan.MutationName ~= "" then " · " .. scan.MutationName else ""
		headerLbl.Text = string.upper(scan.Archetype) .. " (" .. scan.Mood .. ")" .. mut
	end
	local alive = scan.Alive ~= false
	if statusBadge then
		statusBadge.Text = if alive then "ALIVE" else "DEAD / KO"
		statusBadge.BackgroundColor3 = if alive then C.CashGreen else C.AccentRed
		statusBadge.TextColor3 = if alive then C.PanelBg else C.TextMain
	end
	local blood = math.clamp(math.floor((scan.BloodPercent or 100) + 0.5), 0, 100)
	if bloodFill then
		bloodFill.Size = UDim2.fromScale(blood / 100, 1)
		bloodFill.BackgroundColor3 = if blood > 55 then C.AccentRed elseif blood > 25 then C.AccentOrange else Color3.fromRGB(160, 26, 40)
	end
	if bloodLbl then bloodLbl.Text = "Blood Left: " .. tostring(blood) .. "%" end
	local inj, brk = scan.InjuredLimbs or {}, scan.BrokenBones or {}
	if injuredLbl then injuredLbl.Text = "Injured: " .. if #inj > 0 then table.concat(inj, ", ") else "None" end
	if brokenLbl then brokenLbl.Text = "Broken Bones: " .. if #brk > 0 then table.concat(brk, ", ") else "None" end
	for _, limb in LIMB_ORDER do
		local cell = limbCells[limb]
		if cell then
			local hp = math.clamp(math.floor((scan.LimbHP[limb] or 100) + 0.5), 0, 100)
			local isFrac = scan.Fractured[limb] == true
			cell.Fill.Size = UDim2.fromScale(hp / 100, 1)
			cell.Fill.BackgroundColor3 = if isFrac or hp <= 35 then C.AccentRed elseif hp < 75 then C.AccentGold else C.CashGreen
			cell.Text.Text = limb .. ": " .. tostring(hp) .. (if isFrac then " [FX]" else "")
		end
	end
	local installed = scan.Prosthetics or {}
	for id, info in prosButtons do
		local active = installed[info.Slot] == id
		info.Btn.Text = if active then ("✓ " .. info.Label) else info.Label
		info.Btn.BackgroundColor3 = if active then Color3.fromRGB(22, 92, 56) else C.PanelLight
	end
end

function BodyScanUi.IsDoctorMode(): boolean return doctorModeActive end

function BodyScanUi.SetDoctorMode(active: boolean)
	doctorModeActive = active
	local lp = Players.LocalPlayer
	if lp then lp:SetAttribute("DoctorModeActive", active) end
	refreshChrome()
	if active then lockCrosshairOrNearest() else selectedDummy = nil end
	if depsRef.OnDoctorModeChanged then depsRef.OnDoctorModeChanged(doctorModeActive) end
end

function BodyScanUi.Init(deps: BodyScanUiDeps?)
	if initialized then return end
	initialized, depsRef = true, deps or {}
	local player = Players.LocalPlayer; if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "Slice4DoctorGui", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 17
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	gui.Parent = playerGui; guiRef = gui
	-- Doctor Mode is toggled via SANDBOX [G] or [H] hotkey (no separate left-dock button).
	dockBtn = nil

	local sheet = UiTheme.makePanel(gui, UDim2.fromOffset(320, 386), UDim2.new(1, -14, 0.56, 0), C.PanelBg, 0.08, 12)
	sheet.Name, sheet.AnchorPoint, sheet.Visible = "DoctorSheet", Vector2.new(1, 0.5), false
	UiTheme.addStroke(sheet, C.CashGreen, 1.8, 0.2); UiTheme.addPadding(sheet, 10, 10)
	UiTheme.attachResponsiveScale(sheet, connections); sheetFrame = sheet

	local hLbl = UiTheme.makeLabel(sheet, "DOCTOR MONITOR", 13, true, C.SlowMoCyan)
	hLbl.Size = UDim2.new(1, -150, 0, 22); constrainText(hLbl, 10, 13); headerLbl = hLbl
	local lockBtn = UiTheme.makeButton(sheet, "LOCK [J]", C.PanelLight, UDim2.fromOffset(58, 22), 10, 6)
	lockBtn.Position = UDim2.new(1, -148, 0, 0); constrainText(lockBtn, 8, 10)
	table.insert(connections, lockBtn.Activated:Connect(lockCrosshairOrNearest))
	local sBadge = UiTheme.makeLabel(sheet, "ALIVE", 11, true, C.PanelBg)
	sBadge.BackgroundTransparency, sBadge.BackgroundColor3 = 0, C.CashGreen
	sBadge.Size, sBadge.Position, sBadge.TextXAlignment = UDim2.fromOffset(58, 22), UDim2.new(1, -86, 0, 0), Enum.TextXAlignment.Center
	UiTheme.addCorner(sBadge, 6); constrainText(sBadge, 9, 10); statusBadge = sBadge
	local closeBtn = UiTheme.makeButton(sheet, "X", C.AccentRed, UDim2.fromOffset(22, 22), 11, 6)
	closeBtn.Position = UDim2.new(1, -22, 0, 0)
	table.insert(connections, closeBtn.Activated:Connect(function() BodyScanUi.SetDoctorMode(false) end))

	local tipLbl = UiTheme.makeLabel(sheet, "Shoot or punch any ragdoll to track live damage · [J] Lock Aim", 9, false, C.TextMuted)
	tipLbl.Size, tipLbl.Position = UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 24); constrainText(tipLbl, 8, 10)

	local bLbl = UiTheme.makeLabel(sheet, "Blood Left: 100%", 11, true, C.TextMain)
	bLbl.Size, bLbl.Position = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 42); bloodLbl = bLbl
	local bTrack = UiTheme.makePanel(sheet, UDim2.new(1, 0, 0, 10), UDim2.fromOffset(0, 60), C.PillBg, 0, 5)
	bloodFill = UiTheme.makePanel(bTrack, UDim2.fromScale(1, 1), nil, C.AccentRed, 0, 5)

	local iLbl = UiTheme.makeLabel(sheet, "Injured: None", 11, false, C.AccentGold)
	iLbl.Size, iLbl.Position = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 76); constrainText(iLbl, 9, 11); injuredLbl = iLbl
	local brLbl = UiTheme.makeLabel(sheet, "Broken Bones: None", 11, true, C.AccentRed)
	brLbl.Size, brLbl.Position = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 94); constrainText(brLbl, 9, 11); brokenLbl = brLbl

	local grid = UiTheme.makePanel(sheet, UDim2.new(1, 0, 0, 106), UDim2.fromOffset(0, 116), nil, 1)
	local gl = Instance.new("UIGridLayout"); gl.CellSize, gl.CellPadding, gl.Parent = UDim2.new(0.5, -4, 0, 31), UDim2.fromOffset(6, 6), grid
	for _, limb in LIMB_ORDER do
		local cell = UiTheme.makePanel(grid, UDim2.new(), nil, C.PanelLight, 0.3, 6); UiTheme.addPadding(cell, 6, 3)
		local txt = UiTheme.makeLabel(cell, limb .. ": 100", 10, true, C.TextMain); txt.Size = UDim2.new(1, 0, 0, 13); constrainText(txt, 8, 10)
		local tr = UiTheme.makePanel(cell, UDim2.new(1, 0, 0, 7), UDim2.fromOffset(0, 16), C.PillBg, 0, 4)
		limbCells[limb] = { Fill = UiTheme.makePanel(tr, UDim2.fromScale(1, 1), nil, C.CashGreen, 0, 4), Text = txt }
	end

	local healBtn = UiTheme.makeButton(sheet, "HEAL", C.CashGreen, UDim2.new(0.5, -4, 0, 30), 12, 8)
	healBtn.Position, healBtn.TextColor3 = UDim2.fromOffset(0, 230), C.PanelBg
	local revBtn = UiTheme.makeButton(sheet, "REVIVE", C.AccentBlue, UDim2.new(0.5, -4, 0, 30), 12, 8)
	revBtn.Position = UDim2.new(0.5, 4, 0, 230)
	local function fireDoc(act: string)
		local target = if selectedDummy and selectedDummy.Parent then selectedDummy else (AutoAimController.GetLockedDummy() or findNearestDummy(90))
		if target then selectedDummy = target; Remotes.get(Remotes.Names.RequestDoctorAction):FireServer(act, target) end
	end
	table.insert(connections, healBtn.Activated:Connect(function() fireDoc("Heal") end))
	table.insert(connections, revBtn.Activated:Connect(function() fireDoc("Revive") end))

	local pHdr = UiTheme.makeLabel(sheet, "QUICK PROSTHETICS (BOLT ON + DEMO)", 10, true, C.TextMuted)
	pHdr.Size, pHdr.Position = UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 268)
	local pGrid = UiTheme.makePanel(sheet, UDim2.new(1, 0, 0, 72), UDim2.fromOffset(0, 286), nil, 1)
	local pLay = Instance.new("UIGridLayout"); pLay.CellSize, pLay.CellPadding, pLay.Parent = UDim2.new(1 / 3, -4, 0, 30), UDim2.fromOffset(5, 5), pGrid
	for _, spec in PROS_LIST do
		local cat = AlchemyCatalog.Prosthetics[spec.Id]
		local pBtn = UiTheme.makeButton(pGrid, spec.Label, C.PanelLight, UDim2.new(), 10, 6); constrainText(pBtn, 8, 10)
		local ps = pBtn:FindFirstChildOfClass("UIStroke"); if ps and cat then ps.Color, ps.Transparency = cat.Color, 0.3 end
		prosButtons[spec.Id] = { Btn = pBtn, Label = spec.Label, Slot = spec.Slot }
		table.insert(connections, pBtn.Activated:Connect(function()
			local target = if selectedDummy and selectedDummy.Parent then selectedDummy else (AutoAimController.GetLockedDummy() or findNearestDummy(90))
			if target then selectedDummy = target; Remotes.get(Remotes.Names.RequestInstallProsthetic):FireServer(spec.Id, target) end
		end))
	end

	table.insert(connections, UserInputService.InputBegan:Connect(function(inp: InputObject, gp: boolean)
		if gp or inp.UserInputType ~= Enum.UserInputType.Keyboard or UserInputService:GetFocusedTextBox() ~= nil then return end
		if inp.KeyCode == Enum.KeyCode.H and depsRef.BindKeys ~= false then BodyScanUi.SetDoctorMode(not doctorModeActive)
		elseif inp.KeyCode == Enum.KeyCode.J and doctorModeActive then lockCrosshairOrNearest() end
	end))

	-- Live auto-track on every impact while Doctor Monitor is ON (no blocking clicks!)
	table.insert(connections, Remotes.get(Remotes.Names.VfxImpactEvent).OnClientEvent:Connect(function(p: any)
		if not doctorModeActive or typeof(p) ~= "table" then return end
		local target: Model? = if typeof(p.TargetModel) == "Instance" and p.TargetModel:IsA("Model") and p.TargetModel:GetAttribute("IsDummy") == true then p.TargetModel
			elseif typeof(p.Position) == "Vector3" then findDummyNearPos(p.Position, 10) else nil
		if target then requestScan(target, target ~= selectedDummy) end
	end))

	table.insert(connections, Remotes.get(Remotes.Names.BodyScanSync).OnClientEvent:Connect(function(scan: any)
		if typeof(scan) ~= "table" or not doctorModeActive then return end
		local typed = scan :: Types.BodyScanResult
		if selectedDummy and selectedDummy.Parent and tostring(selectedDummy:GetAttribute("DummyId") or selectedDummy.Name) ~= typed.DummyId then return end
		renderScan(typed)
	end))
	refreshChrome()
end

function BodyScanUi.Destroy()
	for _, c in connections do c:Disconnect() end
	table.clear(connections); table.clear(limbCells); table.clear(prosButtons)
	if dockBtn and dockBtn.Parent then dockBtn:Destroy() end
	if guiRef then guiRef:Destroy(); guiRef = nil end
	dockBtn, sheetFrame, bloodFill, headerLbl, statusBadge, bloodLbl, injuredLbl, brokenLbl = nil, nil, nil, nil, nil, nil, nil, nil
	initialized, doctorModeActive, selectedDummy = false, false, nil
end

return BodyScanUi
