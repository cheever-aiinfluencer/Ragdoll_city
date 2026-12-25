--!strict
-- Pass B Top-Bar MULTIPLAYER Modal: Public Server, 6-char Private Lobby, Join by Code, Safe Shield & PvP Toggle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme") :: ModuleScript)
local ModalManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ModalManager") :: ModuleScript)

local MODAL_ID = "Multiplayer"
local C = UiTheme.Colors
local MultiplayerLobbyUi = {}

local initialized, modalOpen = false, false
local connections: { RBXScriptConnection } = {}
local screenGui: ScreenGui? = nil
local topBtn: TextButton?, modalFrame: Frame?, publicBtn: TextButton?, privateBtn: TextButton? = nil, nil, nil, nil
local codeBannerBox: TextBox?, membersLbl: TextLabel?, codeBox: TextBox? = nil, nil, nil
local shieldBadge: Frame?, shieldLbl: TextLabel?, pvpBtn: TextButton? = nil, nil, nil

local function constrainText(obj: GuiObject, minSize: number, maxSize: number)
	if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
		obj.TextScaled = true
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize, c.MaxTextSize, c.Parent = minSize, maxSize, obj
	end
end

local function styleStroke(gui: GuiObject, color: Color3, thickness: number, transparency: number)
	local s = gui:FindFirstChildOfClass("UIStroke")
	if s then s.Color, s.Thickness, s.Transparency = color, thickness, transparency end
end

local function formatClock(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function fireAction(action: string, payload: { [string]: any }?)
	Remotes.get(Remotes.Names.RequestLobbyAction):FireServer(action, payload)
end

local function refreshOpenState()
	if modalFrame then modalFrame.Visible = modalOpen end
	if topBtn then
		topBtn.BackgroundColor3 = if modalOpen then C.AccentBlue else C.PanelBg
		topBtn.TextColor3 = if modalOpen then C.PanelBg else C.TextMain
	end
end

local function closeLocal()
	modalOpen = false; refreshOpenState()
end

function MultiplayerLobbyUi.SetOpen(open: boolean)
	if open and game.Players.LocalPlayer:GetAttribute("CityMode")=="Solo" then
		require(script.Parent.Parent.UI.HudController).ShowToast("Solo sandbox • Rejoin to play public", "Info")
		return
	end
	if open then
		if modalOpen then return end
		modalOpen = true; refreshOpenState(); ModalManager.Open(MODAL_ID)
	elseif modalOpen then
		ModalManager.Close(MODAL_ID)
	else
		closeLocal()
	end
end

local function applySnapshot(snapshot: any)
	if typeof(snapshot) ~= "table" then return end
	local s = snapshot :: Types.LobbyStateSnapshot
	local isPrivate = s.LobbyMode == "Private" and type(s.LobbyCode) == "string" and #s.LobbyCode > 0

	if publicBtn then
		publicBtn.BackgroundColor3 = if not isPrivate then C.AccentBlue else C.PanelLight
		publicBtn.TextColor3 = if not isPrivate then C.PanelBg else C.TextMain
		styleStroke(publicBtn, if not isPrivate then C.SlowMoCyan else C.PanelStroke, 1.4, 0.2)
	end
	if privateBtn then
		privateBtn.BackgroundColor3 = if isPrivate then C.AccentPurple else C.PanelLight
		privateBtn.TextColor3 = C.TextMain
		styleStroke(privateBtn, if isPrivate then C.AccentPurple else C.PanelStroke, 1.4, 0.2)
	end
	if codeBannerBox then
		codeBannerBox.Text = if isPrivate then ("LOBBY CODE: " .. (s.LobbyCode :: string)) else "PUBLIC SERVER"
		codeBannerBox.TextColor3 = if isPrivate then C.AccentGold else C.SlowMoCyan
	end
	if membersLbl then
		local names = s.MemberNames or {}
		if isPrivate then
			local roleTag = if s.IsHost then " · You are Host" else ""
			membersLbl.Text = string.format("Members (%d/4%s): %s", #names, roleTag, table.concat(names, ", "))
		else
			membersLbl.Text = "Open Public Server · Switch to a Private Lobby anytime to play with friends"
		end
	end
	if shieldBadge and shieldLbl then
		local rem = math.max(0, math.floor(s.SafeShieldRemainingSec or 0))
		if rem > 0 then
			shieldLbl.Text, shieldLbl.TextColor3 = "SAFE SHIELD: " .. formatClock(rem), C.SlowMoCyan
			shieldBadge.BackgroundColor3 = Color3.fromRGB(18, 40, 56)
			styleStroke(shieldBadge, C.SlowMoCyan, 1.3, 0.2)
		else
			shieldLbl.Text, shieldLbl.TextColor3 = "SAFE SHIELD EXPIRED", C.TextMuted
			shieldBadge.BackgroundColor3 = C.PanelLight
			styleStroke(shieldBadge, C.PanelStroke, 1.1, 0.35)
		end
	end
	if pvpBtn then
		if s.PvPEnabled then
			pvpBtn.Text, pvpBtn.BackgroundColor3, pvpBtn.TextColor3 = "PvP: ON", C.AccentRed, C.TextMain
			styleStroke(pvpBtn, C.AccentOrange, 1.4, 0.15)
		else
			pvpBtn.Text, pvpBtn.BackgroundColor3, pvpBtn.TextColor3 = "PvP: OFF (Passive)", C.ToastReward, C.TextMain
			styleStroke(pvpBtn, C.CashGreen, 1.4, 0.15)
		end
	end
end

local function submitJoinCode()
	if not codeBox then return end
	local raw = string.upper((string.gsub(codeBox.Text, "[%s%-]+", "")))
	codeBox.Text = raw
	fireAction("JoinLobbyCode", { Code = raw })
end

function MultiplayerLobbyUi.Init(_deps: any?)
	if initialized then return end
	initialized = true
	local player = Players.LocalPlayer
	if not player then return end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "Slice6LobbyGui", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 17
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	-- Opened from CITY [C] -> LOBBY tab (no redundant top-bar pill).
	topBtn = nil

	local modal = UiTheme.makePanel(gui, UDim2.fromOffset(472, 412), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.1, 14)
	modal.Name, modal.AnchorPoint, modal.Visible, modal.SelectionGroup = "LobbyModal", Vector2.new(0.5, 0.5), false, true
	UiTheme.applyGlass(modal, C.SlowMoCyan, {
		CornerRadius = 14,
		StrokeThickness = 1.5,
		Transparency = 0.12,
		SheenPeriod = 6.2,
		TintBottom = false,
		CornerBolts = true,
	})
	UiTheme.addPadding(modal, 12, 12)
	modalFrame = modal

	local scale = Instance.new("UIScale")
	scale.Parent = modal
	local function fitModal()
		local vp = gui.AbsoluteSize
		if vp.X < 1 or vp.Y < 1 then return end
		local ratio = math.clamp(math.min((vp.X - 24) / 472, (vp.Y - 20) / 412), 0.52, 1.08)
		scale.Scale = ratio
		scale:SetAttribute("ResponsiveScale", ratio)
	end
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitModal))
	fitModal()

	-- Machined header strip
	local header = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 0), C.SteelDark, 0.22, 10)
	header.ZIndex = 4
	UiTheme.addStroke(header, C.PanelStroke, 1, 0.45)
	UiTheme.makePanel(header, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), C.SlowMoCyan, 0, 2).ZIndex = 5

	local titleLbl = UiTheme.makeLabel(header, "MULTIPLAYER LOBBY", 15, true, C.TextMain)
	titleLbl.Font, titleLbl.Position, titleLbl.Size, titleLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(16, 4), UDim2.new(1, -138, 0, 19), 5
	constrainText(titleLbl, 11, 15)
	local sub = UiTheme.makeLabel(header, "Public city or 6-char private squad code", 10, false, C.SlowMoCyan)
	sub.Position, sub.Size, sub.ZIndex = UDim2.fromOffset(16, 24), UDim2.new(1, -138, 0, 14), 5
	constrainText(sub, 8, 10)

	local backBtn = UiTheme.makeButton(header, "← WORLD", C.PanelLight, UDim2.fromOffset(74, 30), 11, 7)
	backBtn.AnchorPoint, backBtn.Position, backBtn.ZIndex = Vector2.new(1, 0.5), UDim2.new(1, -44, 0.5, 0), 6
	table.insert(connections, backBtn.Activated:Connect(function()
		MultiplayerLobbyUi.SetOpen(false)
		local clientRoot = if script.Parent then script.Parent.Parent else nil
		local slice5 = if clientRoot then clientRoot:FindFirstChild("Slice5UI") else nil
		local cityMod = if slice5 then slice5:FindFirstChild("CityChaosUi") else nil
		if cityMod and cityMod:IsA("ModuleScript") then
			local ok, cityUi = pcall(require, cityMod)
			if ok and typeof(cityUi) == "table" and typeof(cityUi.SetOpen) == "function" then cityUi.SetOpen(true) end
		end
	end))

	local closeBtn = UiTheme.makeButton(header, "×", Color3.fromRGB(48, 32, 40), UDim2.fromOffset(32, 32), 20, 8)
	closeBtn.AnchorPoint, closeBtn.Position, closeBtn.TextColor3, closeBtn.ZIndex = Vector2.new(1, 0.5), UDim2.new(1, -6, 0.5, 0), C.AccentRed, 6
	local cStroke = closeBtn:FindFirstChildOfClass("UIStroke")
	if cStroke then cStroke.Color, cStroke.Transparency = C.AccentRed, 0.35 end
	table.insert(connections, closeBtn.Activated:Connect(function() MultiplayerLobbyUi.SetOpen(false) end))

	local modeRow = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 52), C.SteelDark, 0.22, 9)
	modeRow.ZIndex = 4; UiTheme.addPadding(modeRow, 3, 3)
	local pubBtn = UiTheme.makeButton(modeRow, "PUBLIC SERVER", C.SlowMoCyan, UDim2.new(0.5, -3, 1, 0), 12, 7)
	local privBtn = UiTheme.makeButton(modeRow, "CREATE PRIVATE LOBBY", C.PanelLight, UDim2.new(0.5, -3, 1, 0), 12, 7)
	privBtn.Position, pubBtn.ZIndex, privBtn.ZIndex = UDim2.new(0.5, 3, 0, 0), 5, 5
	UiTheme.addPadding(pubBtn, 6, 2); constrainText(pubBtn, 10, 12)
	UiTheme.addPadding(privBtn, 6, 2); constrainText(privBtn, 10, 12)
	publicBtn, privateBtn = pubBtn, privBtn
	table.insert(connections, pubBtn.Activated:Connect(function() fireAction("PublicServer") end))
	table.insert(connections, privBtn.Activated:Connect(function() fireAction("CreatePrivateLobby") end))

	local codeCard = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 82), UDim2.fromOffset(0, 98), C.SteelDark, 0.16, 10)
	codeCard.ZIndex = 4
	UiTheme.addStroke(codeCard, C.AccentGold, 1.25, 0.35); UiTheme.addPadding(codeCard, 12, 8)
	local codeDisplay = Instance.new("TextBox")
	codeDisplay.Name, codeDisplay.Size, codeDisplay.BackgroundTransparency, codeDisplay.BorderSizePixel, codeDisplay.ZIndex =
		"LobbyCodeDisplay", UDim2.new(1, 0, 0, 28), 1, 0, 5
	codeDisplay.Font, codeDisplay.Text, codeDisplay.TextColor3, codeDisplay.TextXAlignment = Enum.Font.GothamBlack, "PUBLIC SERVER", C.SlowMoCyan, Enum.TextXAlignment.Center
	codeDisplay.TextEditable, codeDisplay.ClearTextOnFocus, codeDisplay.Selectable = false, false, false
	codeDisplay.Parent = codeCard; constrainText(codeDisplay, 12, 20)
	local memLbl = UiTheme.makeLabel(codeCard, "Members: ...", 11, false, C.TextMuted)
	memLbl.Position, memLbl.Size, memLbl.TextWrapped, memLbl.TextXAlignment, memLbl.ZIndex =
		UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 32), true, Enum.TextXAlignment.Center, 5
	constrainText(memLbl, 9, 11)
	codeBannerBox, membersLbl = codeDisplay, memLbl

	local joinTitle = UiTheme.makeLabel(modal, "JOIN BY LOBBY CODE", 10, true, C.TextMuted)
	joinTitle.Position, joinTitle.Size, joinTitle.ZIndex = UDim2.fromOffset(2, 188), UDim2.new(1, 0, 0, 16), 5; constrainText(joinTitle, 9, 10)

	local joinRow = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 206), nil, 1)
	joinRow.ZIndex = 4
	local box = Instance.new("TextBox")
	box.Name, box.Size, box.ZIndex = "LobbyCodeInput", UDim2.new(1, -98, 1, 0), 5
	box.BackgroundColor3, box.TextColor3, box.PlaceholderColor3 = C.SteelDark, C.TextMain, C.TextMuted
	box.Font, box.TextSize, box.Text, box.PlaceholderText = Enum.Font.GothamBold, 14, "", "ENTER 6-CHAR CODE"
	box.ClearTextOnFocus, box.BorderSizePixel = false, 0
	UiTheme.addCorner(box, 8); UiTheme.addStroke(box, C.PanelStroke, 1.2, 0.35); UiTheme.addPadding(box, 10, 2); constrainText(box, 11, 14)
	box.Parent = joinRow; codeBox = box
	table.insert(connections, box.FocusLost:Connect(function(enterPressed: boolean) if enterPressed then submitJoinCode() end end))

	local joinBtn = UiTheme.makeButton(joinRow, "JOIN", C.AccentGold, UDim2.fromOffset(90, 38), 13, 8)
	joinBtn.AnchorPoint, joinBtn.Position, joinBtn.TextColor3, joinBtn.ZIndex = Vector2.new(1, 0), UDim2.fromScale(1, 0), C.SteelDark, 5
	UiTheme.addPadding(joinBtn, 6, 2); constrainText(joinBtn, 11, 14)
	table.insert(connections, joinBtn.Activated:Connect(submitJoinCode))

	local pvpTitle = UiTheme.makeLabel(modal, "PVP PROTECTION & SAFE SHIELD", 10, true, C.TextMuted)
	pvpTitle.Position, pvpTitle.Size, pvpTitle.ZIndex = UDim2.fromOffset(2, 254), UDim2.new(1, 0, 0, 16), 5; constrainText(pvpTitle, 9, 10)

	local sBadge = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 272), C.SteelDark, 0.14, 9)
	sBadge.ZIndex = 4
	UiTheme.addStroke(sBadge, C.SlowMoCyan, 1.2, 0.3); UiTheme.addPadding(sBadge, 8, 2)
	local sLbl = UiTheme.makeLabel(sBadge, "SAFE SHIELD: 3:00", 12, true, C.SlowMoCyan)
	sLbl.Size, sLbl.TextXAlignment, sLbl.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 5; constrainText(sLbl, 10, 13)
	shieldBadge, shieldLbl = sBadge, sLbl

	local togglePvpBtn = UiTheme.makeButton(modal, "PvP: OFF (Passive)", C.ToastReward, UDim2.new(1, 0, 0, 42), 13, 9)
	togglePvpBtn.Position, togglePvpBtn.ZIndex = UDim2.fromOffset(0, 316), 5; UiTheme.addPadding(togglePvpBtn, 8, 2); constrainText(togglePvpBtn, 11, 14)
	pvpBtn = togglePvpBtn
	table.insert(connections, togglePvpBtn.Activated:Connect(function() fireAction("TogglePvP") end))

	ModalManager.Register(MODAL_ID, { Close = closeLocal, IsOpen = function(): boolean return modalOpen end, FocusTarget = pubBtn })
	applySnapshot({ LobbyMode = "Public", LobbyCode = nil, MemberNames = { player.Name }, IsHost = false, PvPEnabled = false, SafeShieldRemainingSec = 180 })
	table.insert(connections, Remotes.get(Remotes.Names.LobbyStateSync).OnClientEvent:Connect(applySnapshot))
	fireAction("Sync")
end

function MultiplayerLobbyUi.Destroy()
	ModalManager.Unregister(MODAL_ID)
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if screenGui then screenGui:Destroy(); screenGui = nil end
	topBtn, modalFrame, publicBtn, privateBtn, codeBannerBox, membersLbl, codeBox, shieldBadge, shieldLbl, pvpBtn =
		nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
	initialized, modalOpen = false, false
end

return MultiplayerLobbyUi
