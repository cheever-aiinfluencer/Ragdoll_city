--!strict
-- Phase C: Contextual 2-Player Co-Op Gate invite banner (only shown when standing on a 1/2 pad) + Friend Crew Boost pill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local UiTheme = require(UIFolder:WaitForChild("UiTheme") :: ModuleScript)
local SteelWidgets = require(UIFolder:WaitForChild("SteelWidgets") :: ModuleScript)

local C = UiTheme.Colors
local CoopGatePromptUi = {}
local initialized = false
local conns: { RBXScriptConnection } = {}
local promptGui: ScreenGui?, banner: Frame?, crewGui: ScreenGui?, crewPill: Frame?, crewLbl: TextLabel? = nil, nil, nil, nil, nil
local titleLbl: TextLabel?, subLbl: TextLabel? = nil, nil

local function promptInvite()
	local lp = Players.LocalPlayer
	if not lp then return end
	local ok, canSend = pcall(function()
		return SocialService:CanSendGameInviteAsync(lp)
	end)
	if ok and canSend then
		pcall(function()
			SocialService:PromptGameInvite(lp)
		end)
	end
end

local function applyStatus(status: Types.CoopGateStatus)
	if crewPill and crewLbl then
		local friends = status.FriendCrewCount or 0
		crewPill.Visible = friends > 0
		if friends > 0 then
			local pct = math.floor(((status.FriendCrewMult or 1) - 1) * 100 + 0.5)
			crewLbl.Text = string.format("CREW x%d  •  +%d%% CASH", friends, pct)
		end
	end

	if not banner then return end
	local show = status.OnPad and status.PlayersOnPad < status.RequiredPlayers and status.CooldownRemainingSec <= 0
	banner.Visible = show
	if show and titleLbl and subLbl then
		titleLbl.Text = string.format("%s (%d/%d READY)", status.Title, status.PlayersOnPad, status.RequiredPlayers)
		subLbl.Text = "Need 1 more player on Pad B — " .. status.RewardText
	end
end

function CoopGatePromptUi.Init()
	if initialized then return end
	initialized = true
	local lp = Players.LocalPlayer
	if not lp then return end
	local pg = lp:WaitForChild("PlayerGui", 10)
	if not pg then return end

	-- Contextual invite prompt (culled by IdleScreenGuiCuller when closed)
	local pGui = Instance.new("ScreenGui")
	pGui.Name, pGui.ResetOnSpawn, pGui.DisplayOrder = "CoopGatePromptGui", false, 48
	pGui.ScreenInsets, pGui.ZIndexBehavior, pGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, pg
	promptGui = pGui

	local f = UiTheme.makePanel(pGui, UDim2.fromOffset(440, 72), UDim2.new(0.5, 0, 1, -118), C.PanelBg, 0.1, 12)
	f.Name, f.AnchorPoint, f.Visible = "CoopInviteBanner", Vector2.new(0.5, 1), false
	UiTheme.applyGlass(f, C.AccentGold, { CornerRadius = 12, StrokeThickness = 1.6, Transparency = 0.12 })
	UiTheme.addPadding(f, 12, 8)
	UiTheme.attachResponsiveScale(f, conns)

	local t = UiTheme.makeLabel(f, "2-PLAYER CO-OP MEGA-VAULT (1/2 READY)", 13, true, C.AccentGold)
	t.Font, t.Size, t.ZIndex = Enum.Font.GothamBlack, UDim2.new(1, -148, 0, 22), 5
	local s = UiTheme.makeLabel(f, "Invite a friend to stand on Pad B for +$450 EACH!", 11, false, C.TextMain)
	s.Position, s.Size, s.ZIndex = UDim2.fromOffset(0, 24), UDim2.new(1, -148, 0, 24), 5

	local btn = UiTheme.makeButton(f, "INVITE FRIEND", C.CashGreen, UDim2.fromOffset(132, 40), 12, 9)
	btn.AnchorPoint, btn.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
	btn.TextColor3, btn.ZIndex = C.SteelDark, 6
	table.insert(conns, btn.Activated:Connect(promptInvite))

	banner, titleLbl, subLbl = f, t, s

	-- Subtle Friend Crew Boost pill (only visible when playing with 1+ Roblox friends)
	local cGui = Instance.new("ScreenGui")
	cGui.Name, cGui.ResetOnSpawn, cGui.DisplayOrder = "FriendCrewPillGui", false, 20
	cGui.ScreenInsets, cGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, pg
	crewGui = cGui
	local pill, pLbl = SteelWidgets.makeBadgePill(cGui, "CREW x1  •  +15% CASH", C.CashGreen, UDim2.fromOffset(162, 22), UDim2.new(0.5, 0, 0, 12), 6)
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Visible = false
	crewPill, crewLbl = pill, pLbl

	table.insert(conns, Remotes.get(Remotes.Names.CoopGateStateEvent).OnClientEvent:Connect(function(st: any)
		if typeof(st) == "table" then applyStatus(st :: Types.CoopGateStatus) end
	end))
	Remotes.get(Remotes.Names.RequestCoopGateSync):FireServer()
end

function CoopGatePromptUi.Destroy()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if promptGui then promptGui:Destroy(); promptGui = nil end
	if crewGui then crewGui:Destroy(); crewGui = nil end
	banner, crewPill, crewLbl, titleLbl, subLbl, initialized = nil, nil, nil, nil, nil, false
end

return CoopGatePromptUi
