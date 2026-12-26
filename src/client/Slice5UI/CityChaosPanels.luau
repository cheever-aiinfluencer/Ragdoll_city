--!strict
-- Machined Grey-Steel tab view builders (DISTRICTS, BREACH, CO-OP) for the City Ops drawer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets"))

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
	ZeroGOutage = "ZERO-G OUTAGE",
	GiantMutantBreach = "GIANT MUTANT",
	SwarmOutbreak = "SWARM OUTBREAK",
	MeteorStrike = "METEOR STRIKE",
}

local function makeBtn(parent: Instance, text: string, bg: Color3, size: UDim2, pos: UDim2?, ts: number, r: number, conns: { RBXScriptConnection }, fn: () -> ()): TextButton
	local btn = UiTheme.makeButton(parent, text, bg, size, ts, r)
	btn.ZIndex = 6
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
	require(script.Parent.WorldDestinations)(parent, conns, cb.OnTeleportDistrict)

	for idx, rawId in GameConfig.Districts.Order do
		local districtId = rawId :: Types.DistrictId
		local spec = GameConfig.Districts.Catalog[districtId]
		if not spec then continue end

		local card = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 100), UDim2.fromOffset(0, 152 + (idx - 1) * 108), C.PanelLight, 0.22, 10)
		card.Name, card.ZIndex = districtId, 5
		UiTheme.addStroke(card, spec.Color, 1.25, 0.36)

		local stripe = UiTheme.makePanel(card, UDim2.new(0, 4, 1, -16), UDim2.fromOffset(6, 8), spec.Color, 0, 2)
		stripe.ZIndex = 6

		local title = UiTheme.makeLabel(card, string.upper(spec.Name), 15, true, C.TextMain)
		title.Position, title.Size, title.Font, title.ZIndex = UDim2.fromOffset(18, 7), UDim2.new(1, -116, 0, 20), Enum.Font.GothamBlack, 6

		local tag = SteelWidgets.makeBadgePill(card, "DISTRICT", spec.Color, UDim2.fromOffset(74, 18), UDim2.new(1, -10, 0, 8), 6)
		tag.AnchorPoint = Vector2.new(1, 0)

		local sub = UiTheme.makeLabel(card, spec.Subtitle, 11, false, C.TextMuted)
		sub.Position, sub.Size, sub.ZIndex = UDim2.fromOffset(18, 28), UDim2.new(1, -28, 0, 16), 6

		local row = UiTheme.makePanel(card, UDim2.new(1, -26, 0, 38), UDim2.fromOffset(18, 52), nil, 1)
		row.ZIndex = 6
		addList(row, Enum.FillDirection.Horizontal, 6)

		local go = makeBtn(row, "TRAVEL", C.SlowMoCyan, UDim2.new(0.22, -4, 1, 0), nil, 12, 8, conns, function() cb.OnTeleportDistrict(districtId) end)
		go.Name, go.TextColor3 = "Travel" .. districtId, C.SteelDark

		local trigger = makeBtn(row, string.upper(spec.ActionLabel), C.SteelDark, UDim2.new(0.54, -4, 1, 0), nil, 11, 8, conns, function() cb.OnDistrictAction(districtId) end)
		trigger.TextColor3 = spec.Color
		setStroke(trigger, spec.Color, 1.2, 0.28)

		local resetBtn = makeBtn(row, "RESET", C.SteelDark, UDim2.new(0.24, -4, 1, 0), nil, 11, 8, conns, function() cb.OnResetDistrict(districtId) end)
		resetBtn.TextColor3 = C.TextMuted
		setStroke(resetBtn, C.PanelStroke, 1.1, 0.45)
	end
end

function CityChaosPanels.BuildBreachTab(parent: Frame, conns: { RBXScriptConnection }, cb: PanelCallbacks): BreachPanelHandle
	local card = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 90), nil, C.PanelLight, 0.22, 10)
	card.ZIndex = 5
	UiTheme.addStroke(card, C.AccentRed, 1.3, 0.35)
	UiTheme.addPadding(card, 12, 9)

	local header = UiTheme.makeLabel(card, "CITY CHAOS METER: 0%", 13, true, C.TextMain)
	header.Size, header.ZIndex = UDim2.new(1, -130, 0, 18), 6

	local bpPill, bpBadge = SteelWidgets.makeBadgePill(card, "BLUEPRINTS: 0", C.AccentGold, UDim2.fromOffset(118, 20), UDim2.fromScale(1, 0), 6)
	bpPill.AnchorPoint = Vector2.new(1, 0)

	local segBar = SteelWidgets.makeSegmentedBar(card, 10, C.SlowMoCyan, UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 26), 6)
	segBar.SetRatio(0, C.SlowMoCyan)

	local statusLbl = UiTheme.makeLabel(card, "STATUS: CALM  •  Trigger a breach or raise city chaos", 11, false, C.TextMuted)
	statusLbl.Position, statusLbl.Size, statusLbl.ZIndex = UDim2.fromOffset(0, 48), UDim2.new(1, 0, 0, 18), 6
	statusLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local crateText = string.format("CLAIM RARE BLUEPRINT CRATE (+$%d)", GameConfig.Breaches.RareCrateCash)
	local crateBtn = makeBtn(parent, crateText, C.CashGreen, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 98), 12, 8, conns, cb.OnClaimCrate)
	crateBtn.TextColor3, crateBtn.Visible = C.SteelDark, false

	local gridHost = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 172), UDim2.fromOffset(0, 146), nil, 1)
	gridHost.ZIndex = 5
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding, grid.SortOrder = UDim2.new(0.5, -4, 0, 80), UDim2.fromOffset(8, 8), Enum.SortOrder.LayoutOrder
	grid.Parent = gridHost

	for idx, rawId in GameConfig.Breaches.Order do
		local breachId = rawId :: Types.BreachId
		local spec = GameConfig.Breaches.Catalog[breachId]
		if not spec then continue end
		local btn = makeBtn(gridHost, "", C.PanelLight, UDim2.fromOffset(180, 80), nil, 12, 10, conns, function() cb.OnTriggerBreach(breachId) end)
		btn.LayoutOrder, btn.BackgroundTransparency = idx, 0.22
		setStroke(btn, spec.Color, 1.35, 0.3)

		local bar = UiTheme.makePanel(btn, UDim2.new(0, 4, 1, -14), UDim2.fromOffset(6, 7), spec.Color, 0, 2)
		bar.ZIndex = 7

		local nLbl = UiTheme.makeLabel(btn, BREACH_LABELS[breachId] or string.upper(spec.Name), 13, true, spec.Color)
		nLbl.Font, nLbl.Position, nLbl.Size, nLbl.ZIndex = Enum.Font.GothamBlack, UDim2.fromOffset(18, 8), UDim2.new(1, -26, 0, 18), 7

		local sLbl = UiTheme.makeLabel(btn, spec.Subtitle, 10, false, C.TextMuted)
		sLbl.Position, sLbl.Size, sLbl.TextWrapped, sLbl.TextYAlignment, sLbl.ZIndex = UDim2.fromOffset(18, 28), UDim2.new(1, -26, 0, 44), true, Enum.TextYAlignment.Top, 7
	end

	return {
		Update = function(s: Types.BreachStateSnapshot)
			local pct = math.clamp(math.floor(s.ChaosMeter + 0.5), 0, 100)
			header.Text = string.format("CITY CHAOS METER: %d%%", pct)
			local barCol = if pct >= 80 then C.AccentRed elseif pct >= 45 then C.AccentOrange else C.SlowMoCyan
			segBar.SetRatio(pct / 100, barCol)
			bpBadge.Text, crateBtn.Visible = string.format("BLUEPRINTS: %d", s.RareBlueprintsUnlocked), s.CrateActive
			if s.ActiveBreach then
				local spec = GameConfig.Breaches.Catalog[s.ActiveBreach]
				statusLbl.Text = string.format("ACTIVE: %s (%ds left)", if spec then spec.Name else tostring(s.ActiveBreach), math.max(0, math.ceil(s.TimeRemainingSec)))
				statusLbl.TextColor3 = if spec then spec.Color else C.AccentRed
			else
				statusLbl.Text, statusLbl.TextColor3 = "STATUS: CALM  •  Trigger a breach or cause city mayhem", C.TextMuted
			end
		end,
	}
end

function CityChaosPanels.BuildCoopTab(parent: Frame, conns: { RBXScriptConnection }, cb: PanelCallbacks): CoopPanelHandle
	local partyCard = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 88), nil, C.PanelLight, 0.22, 10)
	partyCard.ZIndex = 5
	UiTheme.addStroke(partyCard, C.AccentPurple, 1.3, 0.35)
	UiTheme.addPadding(partyCard, 10, 8)

	local partyStatus = UiTheme.makeLabel(partyCard, "NO ACTIVE PARTY", 13, true, C.TextMain)
	partyStatus.Size, partyStatus.ZIndex = UDim2.new(1, 0, 0, 18), 6
	local btnRow = UiTheme.makePanel(partyCard, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 28), nil, 1)
	btnRow.ZIndex = 6
	addList(btnRow, Enum.FillDirection.Horizontal, 6)

	local coopBuild = false
	local joinBtn = makeBtn(btnRow, "CREATE / JOIN", C.CashGreen, UDim2.new(0.34, -4, 1, 0), nil, 11, 8, conns, function() cb.OnCoopAction("CreateParty") end)
	joinBtn.TextColor3 = C.SteelDark
	local leaveBtn = makeBtn(btnRow, "LEAVE", Color3.fromRGB(54, 30, 38), UDim2.new(0.24, -4, 1, 0), nil, 11, 8, conns, function() cb.OnCoopAction("LeaveParty") end)
	leaveBtn.TextColor3 = C.AccentRed
	setStroke(leaveBtn, C.AccentRed, 1.1, 0.35)
	local buildBtn = makeBtn(btnRow, "CO-OP BUILD: OFF", C.SteelDark, UDim2.new(0.42, -4, 1, 0), nil, 11, 8, conns, function()
		cb.OnCoopAction("ToggleCoopBuild", { Enabled = not coopBuild })
	end)
	setStroke(buildBtn, C.PanelStroke, 1.1, 0.45)

	local invCard = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, 92), UDim2.fromOffset(0, 96), C.SteelDark, 0.2, 10)
	invCard.ZIndex = 5
	UiTheme.addStroke(invCard, C.PanelStroke, 1.1, 0.45)
	UiTheme.addPadding(invCard, 10, 7)
	local invHdr = UiTheme.makeLabel(invCard, "SERVER PLAYERS  •  INVITE TO PARTY", 10, true, C.TextMuted)
	invHdr.Size, invHdr.ZIndex = UDim2.new(1, 0, 0, 14), 6

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position, scroll.Size, scroll.ZIndex = UDim2.fromOffset(0, 18), UDim2.new(1, 0, 1, -18), 6
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 4
	scroll.AutomaticCanvasSize, scroll.CanvasSize = Enum.AutomaticSize.Y, UDim2.new(0, 0, 0, 0)
	scroll.Parent = invCard
	addList(scroll, Enum.FillDirection.Vertical, 4)

	local modeStatus = UiTheme.makeLabel(parent, "MODE: FREE ROAM", 12, true, C.AccentGold)
	modeStatus.Position, modeStatus.Size, modeStatus.ZIndex = UDim2.fromOffset(2, 196), UDim2.new(1, -4, 0, 18), 6

	local fwBtn = makeBtn(parent, "NPC FACTION WARS", C.PanelLight, UDim2.new(0.5, -4, 0, 42), UDim2.fromOffset(0, 218), 12, 9, conns, function() cb.OnCoopAction("StartFactionWars") end)
	fwBtn.TextColor3 = C.AccentOrange
	setStroke(fwBtn, C.AccentOrange, 1.25, 0.3)

	local saBtn = makeBtn(parent, "60s SCORE ATTACK", C.PanelLight, UDim2.new(0.5, -4, 0, 42), UDim2.new(0.5, 4, 0, 218), 12, 9, conns, function() cb.OnCoopAction("StartScoreAttack") end)
	saBtn.TextColor3 = C.AccentPurple
	setStroke(saBtn, C.AccentPurple, 1.25, 0.3)

	local stopBtn = makeBtn(parent, "STOP ACTIVE MODE", C.SteelDark, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 268), 12, 8, conns, function() cb.OnCoopAction("StopMode") end)
	stopBtn.TextColor3 = C.TextMuted
	setStroke(stopBtn, C.PanelStroke, 1.1, 0.45)

	local invConns: { RBXScriptConnection } = {}
	return {
		Update = function(s: Types.CoopStateSnapshot)
			coopBuild = s.CoopBuildEnabled
			partyStatus.Text = if s.PartyId then string.format("PARTY (%d/%d)", #s.Members, GameConfig.Coop.MaxPartySize) else "NO ACTIVE PARTY"
			partyStatus.TextColor3 = if s.PartyId then C.CashGreen else C.TextMain
			buildBtn.Text = if coopBuild then "CO-OP BUILD: ON" else "CO-OP BUILD: OFF"
			buildBtn.BackgroundColor3 = if coopBuild then C.CashGreen else C.SteelDark
			buildBtn.TextColor3 = if coopBuild then C.SteelDark else C.TextMain

			for _, conn in invConns do conn:Disconnect() end
			table.clear(invConns)
			for _, child in scroll:GetChildren() do
				if not child:IsA("UIListLayout") then child:Destroy() end
			end

			local localId, others = if Players.LocalPlayer then Players.LocalPlayer.UserId else -1, 0
			for _, info in (s.OnlinePlayers or {}) do
				if info.UserId ~= localId then
					others += 1
					local row = UiTheme.makePanel(scroll, UDim2.new(1, -6, 0, 38), nil, C.PanelLight, 0.25, 7)
					row.ZIndex = 7
					local nLbl = UiTheme.makeLabel(row, info.Name, 11, true, C.TextMain)
					nLbl.Position, nLbl.Size, nLbl.TextTruncate, nLbl.ZIndex = UDim2.fromOffset(8, 0), UDim2.new(1, -78, 1, 0), Enum.TextTruncate.AtEnd, 8
					local invBtn = makeBtn(row, "+ INVITE", C.SlowMoCyan, UDim2.fromOffset(66, 30), UDim2.new(1, -70, 0.5, -15), 10, 6, invConns, function()
						cb.OnCoopAction("InvitePlayer", { TargetUserId = info.UserId, UserId = info.UserId })
					end)
					invBtn.TextColor3 = C.SteelDark
				end
			end
			if others == 0 then
				local empty = UiTheme.makeLabel(scroll, "No other players in server — play modes solo anytime!", 11, false, C.TextMuted)
				empty.Size, empty.ZIndex = UDim2.new(1, 0, 0, 24), 7
			end

			local secs = math.max(0, math.ceil(s.ModeTimeRemainingSec))
			if s.ActiveMode == "FactionWars" then
				local sc = s.FactionScores or { Hotheads = 0, Cops = 0 }
				modeStatus.Text = string.format("FACTION WARS: HOTHEADS %d vs COPS %d (%ds)", sc.Hotheads, sc.Cops, secs)
			elseif s.ActiveMode == "ScoreAttack" then
				modeStatus.Text = string.format("60s SCORE ATTACK LIVE (%ds left)", secs)
			else
				modeStatus.Text = "MODE: FREE ROAM  •  Pick a chaos mode below"
			end
			local active = s.ActiveMode ~= "FreeRoam"
			stopBtn.BackgroundColor3 = if active then Color3.fromRGB(64, 28, 36) else C.SteelDark
			stopBtn.TextColor3 = if active then C.AccentRed else C.TextMuted
			setStroke(stopBtn, if active then C.AccentRed else C.PanelStroke, 1.15, if active then 0.25 else 0.45)
		end,
	}
end

return CityChaosPanels
