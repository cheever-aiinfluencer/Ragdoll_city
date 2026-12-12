--!strict
-- Tab view builders (DISTRICTS, BREACH, CO-OP) for the Slice 5 City Chaos drawer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

export type PanelCallbacks = {
	OnTeleportDistrict: (districtId: string) -> (),
	OnDistrictAction: (districtId: Types.DistrictId) -> (),
	OnResetDistrict: (districtId: Types.DistrictId) -> (),
	OnTriggerBreach: (breachId: Types.BreachId) -> (),
	OnClaimCrate: () -> (),
	OnCoopAction: (action: string, payload: { [string]: any }?) -> (),
}
export type BreachPanelHandle = { Update: (snapshot: Types.BreachStateSnapshot) -> () }
export type CoopPanelHandle = { Update: (snapshot: Types.CoopStateSnapshot) -> () }

local CityChaosPanels = {}
local C = UiTheme.Colors
local BREACH_LABELS: { [string]: string } = {
	ZeroGOutage = "Zero-G Outage", GiantMutantBreach = "Giant Mutant",
	SwarmOutbreak = "Swarm Outbreak", MeteorStrike = "Meteor Strike",
}

local function makeBtn(parent: Instance, text: string, bg: Color3, size: UDim2, pos: UDim2?, ts: number, r: number, conns: { RBXScriptConnection }, fn: () -> ()): TextButton
	local btn = UiTheme.makeButton(parent, text, bg, size, ts, r)
	if pos then btn.Position = pos end
	table.insert(conns, btn.Activated:Connect(fn))
	return btn
end

local function addList(parent: Instance, dir: Enum.FillDirection, padPx: number)
	local l = Instance.new("UIListLayout")
	l.FillDirection, l.Padding, l.SortOrder = dir, UDim.new(0, padPx), Enum.SortOrder.LayoutOrder
	l.Parent = parent
end

local function setStroke(inst: GuiObject, color: Color3, thick: number, trans: number)
	local s = inst:FindFirstChildOfClass("UIStroke")
	if s then s.Color, s.Thickness, s.Transparency = color, thick, trans else UiTheme.addStroke(inst, color, thick, trans) end
end

function CityChaosPanels.BuildDistrictsTab(parent: Frame, conns: { RBXScriptConnection }, cb: PanelCallbacks)
	makeBtn(parent, "QUICK TRAVEL: MAIN STREET", C.AccentBlue, UDim2.new(1, 0, 0, 32), nil, 12, 8, conns, function() cb.OnTeleportDistrict("MainStreet") end)
	local listHost = UiTheme.makePanel(parent, UDim2.new(1, 0, 1, -40), UDim2.fromOffset(0, 40), nil, 1)
	addList(listHost, Enum.FillDirection.Vertical, 8)

	for idx, rawId in GameConfig.Districts.Order do
		local districtId = rawId :: Types.DistrictId
		local spec = GameConfig.Districts.Catalog[districtId]
		if not spec then continue end
		local card = UiTheme.makePanel(listHost, UDim2.new(1, 0, 0, 80), nil, C.PanelLight, 0.14, 9)
		card.LayoutOrder = idx
		UiTheme.addStroke(card, spec.Color, 1.3, 0.35)
		UiTheme.makePanel(card, UDim2.new(0, 4, 1, -12), UDim2.fromOffset(6, 6), spec.Color, 0, 3)

		local title = UiTheme.makeLabel(card, spec.Name, 13, true, C.TextMain)
		title.Position, title.Size = UDim2.fromOffset(18, 6), UDim2.new(1, -26, 0, 18)
		local sub = UiTheme.makeLabel(card, spec.Subtitle, 10, false, C.TextMuted)
		sub.Position, sub.Size, sub.TextTruncate = UDim2.fromOffset(18, 24), UDim2.new(1, -26, 0, 14), Enum.TextTruncate.AtEnd

		local row = UiTheme.makePanel(card, UDim2.new(1, -26, 0, 28), UDim2.fromOffset(18, 44), nil, 1)
		addList(row, Enum.FillDirection.Horizontal, 6)
		makeBtn(row, "GO", C.AccentBlue, UDim2.fromOffset(72, 26), nil, 11, 6, conns, function() cb.OnTeleportDistrict(districtId) end)
		makeBtn(row, string.upper(spec.ActionLabel), C.AccentOrange, UDim2.fromOffset(196, 26), nil, 11, 6, conns, function() cb.OnDistrictAction(districtId) end)
		makeBtn(row, "RESET", C.PanelBg, UDim2.fromOffset(92, 26), nil, 11, 6, conns, function() cb.OnResetDistrict(districtId) end)
	end
end

function CityChaosPanels.BuildBreachTab(parent: Frame, conns: { RBXScriptConnection }, cb: PanelCallbacks): BreachPanelHandle
	local card = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 86), nil, C.PanelLight, 0.14, 9)
	UiTheme.addStroke(card, C.AccentRed, 1.3, 0.35)
	UiTheme.addPadding(card, 10, 8)

	local header = UiTheme.makeLabel(card, "CITY CHAOS METER: 0%", 13, true, C.TextMain)
	header.Size = UDim2.new(1, -118, 0, 18)
	local bpBadge = UiTheme.makeLabel(card, "BLUEPRINTS: 0", 10, true, C.PanelBg)
	bpBadge.AnchorPoint, bpBadge.Position, bpBadge.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromOffset(110, 20)
	bpBadge.BackgroundTransparency, bpBadge.BackgroundColor3, bpBadge.TextXAlignment = 0, C.AccentGold, Enum.TextXAlignment.Center
	UiTheme.addCorner(bpBadge, 6)

	local track = UiTheme.makePanel(card, UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 26), C.PanelBg, 0, 6)
	local fill = UiTheme.makePanel(track, UDim2.fromScale(0, 1), nil, C.SlowMoCyan, 0, 6)
	local statusLbl = UiTheme.makeLabel(card, "STATUS: CALM — Trigger a breach or raise chaos", 11, false, C.TextMuted)
	statusLbl.Position, statusLbl.Size, statusLbl.TextTruncate = UDim2.fromOffset(0, 46), UDim2.new(1, 0, 0, 20), Enum.TextTruncate.AtEnd

	local crateText = string.format("CLAIM BLUEPRINT CRATE (+$%d)", GameConfig.Breaches.RareCrateCash)
	local crateBtn = makeBtn(parent, crateText, C.CashGreen, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 94), 12, 8, conns, cb.OnClaimCrate)
	crateBtn.TextColor3, crateBtn.Visible = C.PanelBg, false

	local gridHost = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 166), UDim2.fromOffset(0, 130), nil, 1)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder = UDim2.new(0.5, -4, 0, 78), UDim2.fromOffset(8, 8), Enum.SortOrder.LayoutOrder
	grid.Parent = gridHost

	for idx, rawId in GameConfig.Breaches.Order do
		local breachId = rawId :: Types.BreachId
		local spec = GameConfig.Breaches.Catalog[breachId]
		if not spec then continue end
		local btn = makeBtn(gridHost, "", C.PanelLight, UDim2.fromOffset(180, 78), nil, 12, 9, conns, function() cb.OnTriggerBreach(breachId) end)
		btn.LayoutOrder = idx
		setStroke(btn, spec.Color, 1.5, 0.25)

		local nLbl = UiTheme.makeLabel(btn, BREACH_LABELS[breachId] or spec.Name, 13, true, spec.Color)
		nLbl.Position, nLbl.Size = UDim2.fromOffset(10, 7), UDim2.new(1, -20, 0, 18)
		local sLbl = UiTheme.makeLabel(btn, spec.Subtitle, 10, false, C.TextMuted)
		sLbl.Position, sLbl.Size, sLbl.TextWrapped, sLbl.TextYAlignment = UDim2.fromOffset(10, 27), UDim2.new(1, -20, 0, 44), true, Enum.TextYAlignment.Top
	end

	return {
		Update = function(s: Types.BreachStateSnapshot)
			local pct = math.clamp(math.floor(s.ChaosMeter + 0.5), 0, 100)
			header.Text, fill.Size = string.format("CITY CHAOS METER: %d%%", pct), UDim2.fromScale(pct / 100, 1)
			fill.BackgroundColor3 = if pct >= 80 then C.AccentRed elseif pct >= 45 then C.AccentOrange else C.SlowMoCyan
			bpBadge.Text, crateBtn.Visible = string.format("BLUEPRINTS: %d", s.RareBlueprintsUnlocked), s.CrateActive
			if s.ActiveBreach then
				local spec = GameConfig.Breaches.Catalog[s.ActiveBreach]
				statusLbl.Text = string.format("ACTIVE: %s (%ds left)", if spec then spec.Name else tostring(s.ActiveBreach), math.max(0, math.ceil(s.TimeRemainingSec)))
				statusLbl.TextColor3 = if spec then spec.Color else C.AccentRed
			else
				statusLbl.Text, statusLbl.TextColor3 = "STATUS: CALM — Trigger a breach or cause city mayhem", C.TextMuted
			end
		end,
	}
end

function CityChaosPanels.BuildCoopTab(parent: Frame, conns: { RBXScriptConnection }, cb: PanelCallbacks): CoopPanelHandle
	local partyCard = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 74), nil, C.PanelLight, 0.14, 9)
	UiTheme.addStroke(partyCard, C.AccentPurple, 1.3, 0.3)
	UiTheme.addPadding(partyCard, 10, 7)

	local partyStatus = UiTheme.makeLabel(partyCard, "SOLO SANDBOX", 13, true, C.TextMain)
	partyStatus.Size = UDim2.new(1, 0, 0, 18)
	local btnRow = UiTheme.makePanel(partyCard, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 28), nil, 1)
	addList(btnRow, Enum.FillDirection.Horizontal, 6)

	local coopBuild = false
	local joinBtn = makeBtn(btnRow, "Create / Join", C.CashGreen, UDim2.fromOffset(118, 28), nil, 11, 7, conns, function() cb.OnCoopAction("CreateParty") end)
	joinBtn.TextColor3 = C.PanelBg
	makeBtn(btnRow, "Leave Party", C.AccentRed, UDim2.fromOffset(96, 28), nil, 11, 7, conns, function() cb.OnCoopAction("LeaveParty") end)
	local buildBtn = makeBtn(btnRow, "Co-op Build: OFF", C.PanelBg, UDim2.fromOffset(154, 28), nil, 11, 7, conns, function()
		cb.OnCoopAction("ToggleCoopBuild", { Enabled = not coopBuild })
	end)

	local invCard = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 84), UDim2.fromOffset(0, 82), C.PanelLight, 0.18, 9)
	UiTheme.addPadding(invCard, 8, 6)
	UiTheme.makeLabel(invCard, "SERVER PLAYERS — INVITE TO PARTY", 10, true, C.TextMuted).Size = UDim2.new(1, 0, 0, 14)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position, scroll.Size = UDim2.fromOffset(0, 18), UDim2.new(1, 0, 1, -18)
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 4
	scroll.AutomaticCanvasSize, scroll.CanvasSize = Enum.AutomaticSize.Y, UDim2.new(0, 0, 0, 0)
	scroll.Parent = invCard
	addList(scroll, Enum.FillDirection.Vertical, 4)

	local modeStatus = UiTheme.makeLabel(parent, "MODE: FREE ROAM", 12, true, C.AccentGold)
	modeStatus.Position, modeStatus.Size = UDim2.fromOffset(2, 174), UDim2.new(1, -4, 0, 18)

	makeBtn(parent, "NPC FACTION WARS", C.AccentOrange, UDim2.new(0.5, -4, 0, 44), UDim2.fromOffset(0, 198), 12, 9, conns, function() cb.OnCoopAction("StartFactionWars") end)
	makeBtn(parent, "60s SCORE ATTACK", C.AccentPurple, UDim2.new(0.5, -4, 0, 44), UDim2.new(0.5, 4, 0, 198), 12, 9, conns, function() cb.OnCoopAction("StartScoreAttack") end)
	local stopBtn = makeBtn(parent, "STOP MODE", C.AccentRed, UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 250), 12, 8, conns, function() cb.OnCoopAction("StopMode") end)

	local invConns: { RBXScriptConnection } = {}
	return {
		Update = function(s: Types.CoopStateSnapshot)
			coopBuild = s.CoopBuildEnabled
			partyStatus.Text = if s.PartyId then string.format("PARTY (%d/%d)", #s.Members, GameConfig.Coop.MaxPartySize) else "SOLO SANDBOX"
			partyStatus.TextColor3 = if s.PartyId then C.CashGreen else C.TextMain
			buildBtn.Text = if coopBuild then "Co-op Build: ON" else "Co-op Build: OFF"
			buildBtn.BackgroundColor3 = if coopBuild then C.CashGreen else C.PanelBg
			buildBtn.TextColor3 = if coopBuild then C.PanelBg else C.TextMain

			for _, conn in invConns do conn:Disconnect() end
			table.clear(invConns)
			for _, child in scroll:GetChildren() do
				if not child:IsA("UIListLayout") then child:Destroy() end
			end

			local localId, others = if Players.LocalPlayer then Players.LocalPlayer.UserId else -1, 0
			for _, info in (s.OnlinePlayers or {}) do
				if info.UserId ~= localId then
					others += 1
					local row = UiTheme.makePanel(scroll, UDim2.new(1, -6, 0, 24), nil, C.PanelBg, 0.25, 6)
					local nLbl = UiTheme.makeLabel(row, info.Name, 11, false, C.TextMain)
					nLbl.Position, nLbl.Size, nLbl.TextTruncate = UDim2.fromOffset(8, 0), UDim2.new(1, -76, 1, 0), Enum.TextTruncate.AtEnd
					makeBtn(row, "+ INVITE", C.AccentBlue, UDim2.fromOffset(64, 20), UDim2.new(1, -68, 0, 2), 10, 5, invConns, function()
						cb.OnCoopAction("InvitePlayer", { TargetUserId = info.UserId, UserId = info.UserId })
					end)
				end
			end
			if others == 0 then
				UiTheme.makeLabel(scroll, "No other players in server — play modes solo anytime!", 11, false, C.TextMuted).Size = UDim2.new(1, 0, 0, 24)
			end

			local secs = math.max(0, math.ceil(s.ModeTimeRemainingSec))
			if s.ActiveMode == "FactionWars" then
				local sc = s.FactionScores or { Hotheads = 0, Cops = 0 }
				modeStatus.Text = string.format("FACTION WARS: HOTHEADS %d vs COPS %d (%ds)", sc.Hotheads, sc.Cops, secs)
			elseif s.ActiveMode == "ScoreAttack" then
				modeStatus.Text = string.format("60s SCORE ATTACK LIVE (%ds left)", secs)
			else
				modeStatus.Text = "MODE: FREE ROAM — Pick a chaos mode below"
			end
			stopBtn.BackgroundColor3 = if s.ActiveMode ~= "FreeRoam" then C.AccentRed else C.PanelBg
		end,
	}
end

return CityChaosPanels
