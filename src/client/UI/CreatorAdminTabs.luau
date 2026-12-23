--!strict
-- Tab body builders (Events & World, Players & Testing, Spawner & Chaos) for the Creator Admin Panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local C = UiTheme.Colors
local CreatorAdminTabs = {}

local function fireAdmin(action: string, payload: { [string]: any }?)
	Remotes.get(Remotes.Names.RequestCityLive):FireServer("Admin:" .. action, payload or {})
end

local function makeSectionHeader(parent: Instance, text: string, y: number): TextLabel
	local lbl = UiTheme.makeLabel(parent, text, 10, true, C.SlowMoCyan)
	lbl.Size, lbl.Position, lbl.ZIndex = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, y), 4
	return lbl
end

local function makeActionBtn(parent: Instance, text: string, accent: Color3, size: UDim2, pos: UDim2?, onClick: () -> ()): TextButton
	local btn = UiTheme.makeButton(parent, text, C.PanelLight, size, 11, 8)
	if pos then btn.Position = pos end
	btn.BackgroundTransparency, btn.ClipsDescendants, btn.ZIndex = 0.22, true, 5
	btn.TextScaled = true
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize, tc.MaxTextSize, tc.Parent = 8, 11, btn
	UiTheme.addStroke(btn, accent, 1.3, 0.28)
	local bar = UiTheme.makePanel(btn, UDim2.new(1, -10, 0, 2), UDim2.fromOffset(5, 2), accent, 0.1, 1)
	bar.ZIndex = 6
	btn.Activated:Connect(function()
		UiTheme.spawnRipple(btn, accent)
		onClick()
	end)
	return btn
end

local function makeRowGrid(parent: Instance, y: number, h: number, cols: number, gap: number): Frame
	local row = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, h), UDim2.fromOffset(0, y), nil, 1)
	row.ZIndex = 4
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.new(1 / cols, -(math.ceil(gap * (cols - 1) / cols) + 1), 0, h)
	g.CellPadding = UDim2.fromOffset(gap, gap)
	g.SortOrder, g.Parent = Enum.SortOrder.LayoutOrder, row
	return row
end

function CreatorAdminTabs.buildEventsTab(parent: Frame): Frame
	local tab = UiTheme.makePanel(parent, UDim2.fromScale(1, 1), nil, nil, 1)
	tab.Name, tab.ZIndex = "Tab_Events", 4

	makeSectionHeader(tab, "CHAOS BREACHES & LIVE EVENTS", 0)
	local breachRow = makeRowGrid(tab, 20, 34, 4, 6)
	makeActionBtn(breachRow, "ZERO-G", C.SlowMoCyan, UDim2.new(), nil, function() fireAdmin("TriggerBreach", { BreachId = "ZeroGOutage" }) end)
	makeActionBtn(breachRow, "METEOR", C.AccentOrange, UDim2.new(), nil, function() fireAdmin("TriggerBreach", { BreachId = "MeteorStrike" }) end)
	makeActionBtn(breachRow, "GIANT BOSS", C.AccentRed, UDim2.new(), nil, function() fireAdmin("TriggerBreach", { BreachId = "GiantMutantBreach" }) end)
	makeActionBtn(breachRow, "SWARM", C.AccentPurple, UDim2.new(), nil, function() fireAdmin("TriggerBreach", { BreachId = "SwarmOutbreak" }) end)

	local ctrlRow = makeRowGrid(tab, 60, 32, 2, 6)
	makeActionBtn(ctrlRow, "STOP ACTIVE BREACH", C.AccentRed, UDim2.new(), nil, function() fireAdmin("StopBreach") end)
	makeActionBtn(ctrlRow, "MONEY RAIN (+$50 ALL)", C.CashGreen, UDim2.new(), nil, function() fireAdmin("MoneyRain") end)

	makeSectionHeader(tab, "SERVER ANNOUNCEMENT", 102)
	local box = Instance.new("TextBox")
	box.Size, box.Position = UDim2.new(1, -104, 0, 34), UDim2.fromOffset(0, 122)
	box.BackgroundColor3, box.BackgroundTransparency = C.PanelLight, 0.2
	box.Font, box.TextSize, box.TextColor3 = Enum.Font.GothamMedium, 12, C.TextMain
	box.PlaceholderText, box.PlaceholderColor3 = "Type server banner message...", C.TextMuted
	box.Text, box.ClearTextOnFocus, box.TextXAlignment = "", false, Enum.TextXAlignment.Left
	box.ZIndex, box.Parent = 5, tab
	UiTheme.addCorner(box, 8); UiTheme.addStroke(box, C.SlowMoCyan, 1.2, 0.45); UiTheme.addPadding(box, 10, 0)
	makeActionBtn(tab, "BROADCAST", C.SlowMoCyan, UDim2.fromOffset(96, 34), UDim2.new(1, -96, 0, 122), function()
		if box.Text ~= "" then fireAdmin("Announce", { Text = box.Text }); box.Text = "" end
	end)

	makeSectionHeader(tab, "GRAVITY & NPC HOSTILITY", 166)
	local gravRow = makeRowGrid(tab, 186, 32, 3, 6)
	makeActionBtn(gravRow, "MOON 35%", C.SlowMoCyan, UDim2.new(), nil, function() fireAdmin("SetGravity", { Percent = 35 }) end)
	makeActionBtn(gravRow, "NORMAL 100%", C.CashGreen, UDim2.new(), nil, function() fireAdmin("SetGravity", { Percent = 100 }) end)
	makeActionBtn(gravRow, "HEAVY 140%", C.AccentOrange, UDim2.new(), nil, function() fireAdmin("SetGravity", { Percent = 140 }) end)

	local hostRow = makeRowGrid(tab, 224, 30, 4, 6)
	for _, mode in { "Peaceful", "Normal", "Aggressive", "Riot" } do
		local col = if mode == "Riot" then C.AccentRed elseif mode == "Aggressive" then C.AccentOrange elseif mode == "Peaceful" then C.CashGreen else C.AccentBlue
		makeActionBtn(hostRow, string.upper(mode), col, UDim2.new(), nil, function() fireAdmin("SetHostility", { Mode = mode }) end)
	end

	local resetRow = makeRowGrid(tab, 262, 32, 3, 6)
	makeActionBtn(resetRow, "RESET STREET", C.AccentGold, UDim2.new(), nil, function() fireAdmin("ResetWorld", { Scope = "Street" }) end)
	makeActionBtn(resetRow, "RESET LAB", C.AccentPurple, UDim2.new(), nil, function() fireAdmin("ResetWorld", { Scope = "Lab" }) end)
	makeActionBtn(resetRow, "RESET ALL", C.AccentRed, UDim2.new(), nil, function() fireAdmin("ResetWorld", { Scope = "All" }) end)
	return tab
end

function CreatorAdminTabs.buildPlayersTab(parent: Frame, conns: { RBXScriptConnection }): Frame
	local tab = UiTheme.makePanel(parent, UDim2.fromScale(1, 1), nil, nil, 1)
	tab.Name, tab.Visible, tab.ZIndex = "Tab_Players", false, 4
	local localPlayer = Players.LocalPlayer
	local selectedUserId = if localPlayer then localPlayer.UserId else 0

	local targetLbl = makeSectionHeader(tab, "TARGET PLAYER", 0)
	local pStrip = Instance.new("ScrollingFrame")
	pStrip.Size, pStrip.Position = UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 20)
	pStrip.BackgroundTransparency, pStrip.BorderSizePixel = 1, 0
	pStrip.ScrollingDirection, pStrip.ScrollBarThickness = Enum.ScrollingDirection.X, 3
	pStrip.CanvasSize, pStrip.AutomaticCanvasSize, pStrip.ZIndex, pStrip.Parent = UDim2.new(), Enum.AutomaticSize.X, 5, tab
	local sLay = Instance.new("UIListLayout"); sLay.FillDirection, sLay.Padding, sLay.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 6), pStrip

	local function rebuildPlayers()
		for _, ch in pStrip:GetChildren() do if ch:IsA("TextButton") then ch:Destroy() end end
		local found = false
		for _, plr in Players:GetPlayers() do
			if plr.UserId == selectedUserId then found = true end
		end
		if not found and localPlayer then selectedUserId = localPlayer.UserId end
		for _, plr in Players:GetPlayers() do
			local isSel = plr.UserId == selectedUserId
			local label = if plr == localPlayer then plr.Name .. " (YOU)" else plr.Name
			local b = UiTheme.makeButton(pStrip, label, if isSel then C.SlowMoCyan else C.PanelLight, UDim2.fromOffset(128, 32), 11, 8)
			b.TextColor3 = if isSel then C.PanelBg else C.TextMain
			b.TextTruncate, b.ZIndex = Enum.TextTruncate.AtEnd, 6
			UiTheme.addStroke(b, if isSel then C.SlowMoCyan else C.PanelStroke, 1.3, 0.25)
			b.Activated:Connect(function() selectedUserId = plr.UserId; rebuildPlayers() end)
			if isSel then targetLbl.Text = "TARGET PLAYER: " .. string.upper(label) end
		end
	end
	table.insert(conns, Players.PlayerAdded:Connect(rebuildPlayers))
	table.insert(conns, Players.PlayerRemoving:Connect(function() task.defer(rebuildPlayers) end))
	rebuildPlayers()

	makeSectionHeader(tab, "ECONOMY & FIGHTER PROGRESSION (TESTING)", 68)
	local econRow = makeRowGrid(tab, 88, 36, 4, 6)
	makeActionBtn(econRow, "+$1,000", C.CashGreen, UDim2.new(), nil, function() fireAdmin("GiveCash", { TargetUserId = selectedUserId, Amount = 1000 }) end)
	makeActionBtn(econRow, "+$10,000", C.CashGreen, UDim2.new(), nil, function() fireAdmin("GiveCash", { TargetUserId = selectedUserId, Amount = 10000 }) end)
	makeActionBtn(econRow, "+100 XP", C.AccentGold, UDim2.new(), nil, function() fireAdmin("GiveXp", { TargetUserId = selectedUserId, Amount = 100 }) end)
	makeActionBtn(econRow, "+500 XP", C.AccentGold, UDim2.new(), nil, function() fireAdmin("GiveXp", { TargetUserId = selectedUserId, Amount = 500 }) end)

	local unlockRow = makeRowGrid(tab, 132, 36, 1, 6)
	makeActionBtn(unlockRow, "UNLOCK ALL 21 WEAPONS & ALL 4 FIGHTER SPECIAL MOVES", C.AccentPurple, UDim2.new(), nil, function()
		fireAdmin("UnlockAll", { TargetUserId = selectedUserId })
	end)

	makeSectionHeader(tab, "PLAYER UTILITIES & MODERATION", 180)
	local utilRow = makeRowGrid(tab, 200, 36, 3, 6)
	makeActionBtn(utilRow, "HEAL + ARMOR", C.AccentMint, UDim2.new(), nil, function() fireAdmin("HealPlayer", { TargetUserId = selectedUserId }) end)
	makeActionBtn(utilRow, "CLEAR WANTED", C.SlowMoCyan, UDim2.new(), nil, function() fireAdmin("ClearWanted", { TargetUserId = selectedUserId }) end)
	makeActionBtn(utilRow, "KICK TARGET", C.AccentRed, UDim2.new(), nil, function() fireAdmin("KickPlayer", { TargetUserId = selectedUserId }) end)

	local tpRow = makeRowGrid(tab, 244, 36, 2, 6)
	makeActionBtn(tpRow, "BRING PLAYER TO ME", C.AccentBlue, UDim2.new(), nil, function() fireAdmin("BringPlayer", { TargetUserId = selectedUserId }) end)
	makeActionBtn(tpRow, "TELEPORT TO PLAYER", C.AccentBlue, UDim2.new(), nil, function() fireAdmin("GotoPlayer", { TargetUserId = selectedUserId }) end)
	return tab
end

function CreatorAdminTabs.buildSpawnerTab(parent: Frame): Frame
	local tab = UiTheme.makePanel(parent, UDim2.fromScale(1, 1), nil, nil, 1)
	tab.Name, tab.Visible, tab.ZIndex = "Tab_Spawner", false, 4

	makeSectionHeader(tab, "SPAWN VEHICLES AHEAD", 0)
	local vRow1 = makeRowGrid(tab, 20, 36, 4, 6)
	for _, spec in { { "SuperCar", "SUPERCAR", C.AccentRed }, { "MuscleCar", "MUSCLE", C.AccentOrange }, { "Lowrider", "LOWRIDER", C.AccentPurple }, { "ArmoredSUV", "ARMORED SUV", C.SlowMoCyan } } do
		makeActionBtn(vRow1, spec[2] :: string, spec[3] :: Color3, UDim2.new(), nil, function() fireAdmin("SpawnVehicle", { VehicleId = spec[1] }) end)
	end
	local vRow2 = makeRowGrid(tab, 64, 36, 3, 6)
	for _, spec in { { "CitySedan", "CITY SEDAN", C.AccentBlue }, { "PoliceCruiser", "POLICE CRUISER", C.SlowMoCyan }, { "SwatVan", "SWAT VAN", C.AccentGold } } do
		makeActionBtn(vRow2, spec[2] :: string, spec[3] :: Color3, UDim2.new(), nil, function() fireAdmin("SpawnVehicle", { VehicleId = spec[1] }) end)
	end

	makeSectionHeader(tab, "SPAWN TALKING MANNEQUIN NPCS", 114)
	local npcRow = makeRowGrid(tab, 134, 38, 4, 6)
	for _, spec in { { "Hothead", "+ HOTHEAD", C.AccentOrange }, { "Coward", "+ COWARD", C.AccentGold }, { "Medic", "+ MEDIC", C.CashGreen }, { "Cop", "+ COP", C.AccentBlue } } do
		makeActionBtn(npcRow, spec[2] :: string, spec[3] :: Color3, UDim2.new(), nil, function() fireAdmin("SpawnNpc", { Archetype = spec[1] }) end)
	end

	makeSectionHeader(tab, "INSTANT RAGDOLL CHAOS", 186)
	local chaosRow = makeRowGrid(tab, 206, 42, 2, 8)
	makeActionBtn(chaosRow, "RAGDOLL ALL NPCS", C.AccentPink, UDim2.new(), nil, function() fireAdmin("RagdollAllNpcs") end)
	makeActionBtn(chaosRow, "RECOVER & HEAL ALL NPCS", C.AccentMint, UDim2.new(), nil, function() fireAdmin("ClearRagdolls") end)
	return tab
end

return CreatorAdminTabs
