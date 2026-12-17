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

	local modal = UiTheme.makePanel(gui, UDim2.fromOffset(446, 392), UDim2.fromScale(0.5, 0.5), C.PanelBg, 0.05, 14)
	modal.Name, modal.AnchorPoint, modal.Visible, modal.SelectionGroup = "LobbyModal", Vector2.new(0.5, 0.5), false, true
	UiTheme.addStroke(modal, C.AccentBlue, 1.8, 0.18); UiTheme.addPadding(modal, 14, 12)
	UiTheme.attachResponsiveScale(modal, connections); modalFrame = modal

	local titleLbl = UiTheme.makeLabel(modal, "MULTIPLAYER LOBBY", 16, true, C.SlowMoCyan)
	titleLbl.Size = UDim2.new(1, -40, 0, 22); constrainText(titleLbl, 12, 16)
	local sub = UiTheme.makeLabel(modal, "Choose Public Server or invite friends with a 6-character code", 11, false, C.TextMuted)
	sub.Position, sub.Size = UDim2.fromOffset(0, 22), UDim2.new(1, -40, 0, 16); constrainText(sub, 9, 12)

	local backBtn = UiTheme.makeButton(modal, "← CITY", C.PanelLight, UDim2.fromOffset(68, 26), 11, 7)
	backBtn.AnchorPoint, backBtn.Position = Vector2.new(1, 0), UDim2.new(1, -36, 0, 2)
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

	local closeBtn = UiTheme.makeButton(modal, "X", C.PanelLight, UDim2.fromOffset(30, 30), 13, 8)
	closeBtn.AnchorPoint, closeBtn.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	table.insert(connections, closeBtn.Activated:Connect(function() MultiplayerLobbyUi.SetOpen(false) end))

	local modeRow = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 48), nil, 1)
	local pubBtn = UiTheme.makeButton(modeRow, "Public Server", C.AccentBlue, UDim2.new(0.5, -5, 1, 0), 12, 8)
	local privBtn = UiTheme.makeButton(modeRow, "Make a Private Lobby", C.PanelLight, UDim2.new(0.5, -5, 1, 0), 12, 8)
	privBtn.Position = UDim2.new(0.5, 5, 0, 0)
	UiTheme.addPadding(pubBtn, 6, 2); constrainText(pubBtn, 10, 13)
	UiTheme.addPadding(privBtn, 6, 2); constrainText(privBtn, 10, 13)
	publicBtn, privateBtn = pubBtn, privBtn
	table.insert(connections, pubBtn.Activated:Connect(function() fireAction("PublicServer") end))
	table.insert(connections, privBtn.Activated:Connect(function() fireAction("CreatePrivateLobby") end))

	local codeCard = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 84), UDim2.fromOffset(0, 96), C.PanelLight, 0.12, 10)
	UiTheme.addStroke(codeCard, C.AccentGold, 1.3, 0.35); UiTheme.addPadding(codeCard, 12, 8)
	local codeDisplay = Instance.new("TextBox")
	codeDisplay.Name, codeDisplay.Size, codeDisplay.BackgroundTransparency, codeDisplay.BorderSizePixel = "LobbyCodeDisplay", UDim2.new(1, 0, 0, 28), 1, 0
	codeDisplay.Font, codeDisplay.Text, codeDisplay.TextColor3, codeDisplay.TextXAlignment = Enum.Font.GothamBold, "PUBLIC SERVER", C.SlowMoCyan, Enum.TextXAlignment.Center
	codeDisplay.TextEditable, codeDisplay.ClearTextOnFocus, codeDisplay.Selectable = false, false, false
	codeDisplay.Parent = codeCard; constrainText(codeDisplay, 12, 20)
	local memLbl = UiTheme.makeLabel(codeCard, "Members: ...", 11, false, C.TextMuted)
	memLbl.Position, memLbl.Size, memLbl.TextWrapped, memLbl.TextXAlignment = UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 34), true, Enum.TextXAlignment.Center
	constrainText(memLbl, 9, 12)
	codeBannerBox, membersLbl = codeDisplay, memLbl

	local joinTitle = UiTheme.makeLabel(modal, "JOIN BY LOBBY CODE", 11, true, C.TextMuted)
	joinTitle.Position, joinTitle.Size = UDim2.fromOffset(0, 190), UDim2.new(1, 0, 0, 16); constrainText(joinTitle, 9, 11)

	local joinRow = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 208), nil, 1)
	local box = Instance.new("TextBox")
	box.Name, box.Size = "LobbyCodeInput", UDim2.new(1, -98, 1, 0)
	box.BackgroundColor3, box.TextColor3, box.PlaceholderColor3 = C.PillBg, C.TextMain, C.TextMuted
	box.Font, box.TextSize, box.Text, box.PlaceholderText = Enum.Font.GothamBold, 14, "", "ENTER 6-CHAR CODE"
	box.ClearTextOnFocus, box.BorderSizePixel = false, 0
	UiTheme.addCorner(box, 8); UiTheme.addStroke(box, C.PanelStroke, 1.2, 0.25); UiTheme.addPadding(box, 8, 2); constrainText(box, 11, 14)
	box.Parent = joinRow; codeBox = box
	table.insert(connections, box.FocusLost:Connect(function(enterPressed: boolean) if enterPressed then submitJoinCode() end end))

	local joinBtn = UiTheme.makeButton(joinRow, "JOIN", C.AccentGold, UDim2.fromOffset(90, 38), 13, 8)
	joinBtn.AnchorPoint, joinBtn.Position, joinBtn.TextColor3 = Vector2.new(1, 0), UDim2.fromScale(1, 0), C.PanelBg
	UiTheme.addPadding(joinBtn, 6, 2); constrainText(joinBtn, 11, 14)
	table.insert(connections, joinBtn.Activated:Connect(submitJoinCode))

	local pvpTitle = UiTheme.makeLabel(modal, "PvP PROTECTION & SAFE SHIELD", 11, true, C.TextMuted)
	pvpTitle.Position, pvpTitle.Size = UDim2.fromOffset(0, 258), UDim2.new(1, 0, 0, 16); constrainText(pvpTitle, 9, 11)

	local sBadge = UiTheme.makePanel(modal, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 276), C.PanelLight, 0.1, 8)
	UiTheme.addStroke(sBadge, C.SlowMoCyan, 1.3, 0.25); UiTheme.addPadding(sBadge, 8, 2)
	local sLbl = UiTheme.makeLabel(sBadge, "SAFE SHIELD: 3:00", 12, true, C.SlowMoCyan)
	sLbl.Size, sLbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center; constrainText(sLbl, 10, 13)
	shieldBadge, shieldLbl = sBadge, sLbl

	local togglePvpBtn = UiTheme.makeButton(modal, "PvP: OFF (Passive)", C.ToastReward, UDim2.new(1, 0, 0, 40), 13, 8)
	togglePvpBtn.Position = UDim2.fromOffset(0, 318); UiTheme.addPadding(togglePvpBtn, 8, 2); constrainText(togglePvpBtn, 11, 14)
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
