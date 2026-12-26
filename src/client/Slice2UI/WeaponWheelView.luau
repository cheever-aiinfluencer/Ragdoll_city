--!strict
-- Brushed-Steel + Truck-Bed Diamond-Tread 6-Slice Radial Weapon Wheel view.
-- Uses Group 106360012 steel plates immediately & auto-upgrades to 60° pie wedges once WheelWedge is registered.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CustomAssetIds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomAssetIds"))
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local UiTheme = require(UIFolder:WaitForChild("UiTheme"))
local SteelWidgets = require(UIFolder:WaitForChild("SteelWidgets"))
local Logic = require(script.Parent:WaitForChild("WeaponWheelLogic"))

export type SliceRefs = {
	Index: number, Root: Frame, BaseX: number, BaseY: number, UnitX: number, UnitY: number, Accent: Color3,
	GlowImg: ImageLabel?, Stroke: UIStroke?, Trim: Frame?, IconScale: UIScale, IconImage: ImageLabel,
	FallbackLabel: TextLabel, NameLabel: TextLabel, CountLabel: TextLabel, Owned: boolean,
}
export type WheelViewRefs = {
	Gui: ScreenGui, PrevBtn: TextButton, NextBtn: TextButton, TouchGui: ScreenGui, TouchBtn: TextButton,
	SetOpenVisual: (open: boolean, instant: boolean) -> (),
	SetActiveSlice: (activeIdx: number?, prevIdx: number?, instant: boolean) -> (),
	UpdateSlice: (idx: number, toyId: string?, toyName: string, ownedCount: number, selectedPos: number, isEquipped: boolean) -> (),
	UpdateCenter: (sliceIdx: number?, toyName: string, dmg: number, rng: number, ownedCount: number, selectedPos: number, isLocked: boolean) -> (),
	Destroy: () -> (),
}

local C = UiTheme.Colors
local WHEEL_SIZE, HALF, NUDGE_PX = 396, 198, 11
local TI_OPEN = TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local TI_CLOSE = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local TI_HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local TI_IDLE = TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local WeaponWheelView = {}

local function makeStatRow(parent: Instance, tag: string, fillCol: Color3, yOff: number): (Frame, TextLabel)
	local row = UiTheme.makePanel(parent, UDim2.new(1, -28, 0, 12), UDim2.fromOffset(14, yOff), nil, 1)
	row.ZIndex = 12
	local lbl = UiTheme.makeLabel(row, tag, 9, true, C.TextMuted)
	lbl.Size, lbl.ZIndex = UDim2.fromOffset(26, 12), 13
	local val = UiTheme.makeLabel(row, "0", 9, true, fillCol:Lerp(Color3.new(1, 1, 1), 0.35))
	val.AnchorPoint, val.Position, val.Size, val.TextXAlignment, val.ZIndex = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromOffset(24, 12), Enum.TextXAlignment.Right, 13
	local track = UiTheme.makePanel(row, UDim2.new(1, -54, 0, 5), UDim2.new(0, 28, 0.5, -2), C.SteelDark, 0.2, 3)
	track.ClipsDescendants, track.ZIndex = true, 13
	UiTheme.addStroke(track, C.PanelStroke, 1, 0.58)
	local fill = UiTheme.makePanel(track, UDim2.fromScale(0.2, 1), nil, fillCol, 0, 3)
	fill.ZIndex = 14
	return fill, val
end

local function buildSlice(parent: Frame, def: Logic.SliceDef, wedgeId: string?, glowId: string?): SliceRefs
	local ux, uy = Logic.sliceUnitVector(def.Index)
	local useWedge = wedgeId ~= nil
	local baseX = if useWedge then HALF else math.floor(HALF + ux * 138 + 0.5)
	local baseY = if useWedge then HALF else math.floor(HALF + uy * 138 + 0.5)
	local root = UiTheme.makePanel(parent, if useWedge then UDim2.fromOffset(WHEEL_SIZE, WHEEL_SIZE) else UDim2.fromOffset(112, 86), UDim2.fromOffset(baseX, baseY), nil, 1)
	root.Name, root.AnchorPoint, root.ZIndex = "Slice_" .. def.Id, Vector2.new(0.5, 0.5), 4

	local glowImg: ImageLabel?, stroke: UIStroke?, trim: Frame?, host: Frame = nil, nil, nil, root
	if useWedge and wedgeId then
		local w = UiTheme.makeIcon(root, wedgeId, UDim2.fromScale(1, 1), nil, 4)
		w.Name, w.ImageTransparency, w.Rotation, w.ScaleType = "WedgeImg", 0.08, def.Rotation, Enum.ScaleType.Stretch
		if glowId then
			local g = UiTheme.makeIcon(root, glowId, UDim2.fromScale(1, 1), nil, 5)
			g.Name, g.ImageColor3, g.ImageTransparency, g.Rotation, g.ScaleType = "WedgeGlow", def.Color, 0.86, def.Rotation, Enum.ScaleType.Stretch
			glowImg = g
		end
		host = UiTheme.makePanel(root, UDim2.fromOffset(92, 74), UDim2.fromOffset(math.floor(HALF + ux * 144 + 0.5), math.floor(HALF + uy * 144 + 0.5)), nil, 1)
		host.Name, host.AnchorPoint, host.ZIndex = "ContentPod", Vector2.new(0.5, 0.5), 6
	else
		stroke = SteelWidgets.skinSteelSlot(root, def.Color, 0.34, 0.56)
		local topBar = UiTheme.makePanel(root, UDim2.new(1, -24, 0, 2), UDim2.fromOffset(12, 4), def.Color, 0.45, 2)
		topBar.Name, topBar.ZIndex = "AccentTrim", 6
		trim = topBar
	end

	local catLbl = UiTheme.makeLabel(host, def.Label, 8, true, def.Color:Lerp(Color3.new(1, 1, 1), 0.32))
	catLbl.Size, catLbl.Position, catLbl.TextXAlignment, catLbl.ZIndex = UDim2.new(1, -12, 0, 12), UDim2.fromOffset(6, 7), Enum.TextXAlignment.Center, 7
	local iconWrap = UiTheme.makePanel(host, UDim2.fromOffset(42, 42), UDim2.new(0.5, 0, 0, 41), nil, 1)
	iconWrap.AnchorPoint, iconWrap.ZIndex = Vector2.new(0.5, 0.5), 7
	local iconScale = Instance.new("UIScale")
	iconScale.Scale, iconScale.Parent = 1, iconWrap
	local iconImg = UiTheme.makeIcon(iconWrap, "", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), 8)
	iconImg.AnchorPoint, iconImg.Visible = Vector2.new(0.5, 0.5), false
	local fallbackLbl = UiTheme.makeLabel(iconWrap, if def.Id == "Fists" then "FISTS" else "—", 12, true, C.TextMuted)
	fallbackLbl.Size, fallbackLbl.TextXAlignment, fallbackLbl.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 8
	local nameLbl = UiTheme.makeLabel(host, "LOCKED", 9, true, C.TextMain)
	nameLbl.Size, nameLbl.Position, nameLbl.TextXAlignment, nameLbl.TextTruncate, nameLbl.ZIndex = UDim2.new(1, -12, 0, 14), UDim2.new(0, 6, 1, -19), Enum.TextXAlignment.Center, Enum.TextTruncate.AtEnd, 7
	local cntLbl = UiTheme.makeLabel(host, "", 8, true, C.AccentGold)
	cntLbl.AnchorPoint, cntLbl.Position, cntLbl.Size, cntLbl.TextXAlignment, cntLbl.ZIndex = Vector2.new(1, 0), UDim2.new(1, -6, 0, 6), UDim2.fromOffset(24, 12), Enum.TextXAlignment.Right, 8
	return {
		Index = def.Index, Root = root, BaseX = baseX, BaseY = baseY, UnitX = ux, UnitY = uy, Accent = def.Color,
		GlowImg = glowImg, Stroke = stroke, Trim = trim, IconScale = iconScale, IconImage = iconImg,
		FallbackLabel = fallbackLbl, NameLabel = nameLbl, CountLabel = cntLbl, Owned = false,
	}
end

function WeaponWheelView.Build(connections: { RBXScriptConnection }): WheelViewRefs
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, n in { "RagdollWeaponWheelGui", "RagdollTouchWheelGui" } do
		local old = playerGui:FindFirstChild(n)
		if old then old:Destroy() end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.Enabled, gui.ResetOnSpawn, gui.IgnoreGuiInset = "RagdollWeaponWheelGui", false, false, true
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder, gui.Parent = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling, 22, playerGui
	local backdrop = UiTheme.makePanel(gui, UDim2.fromScale(1, 1), nil, Color3.fromRGB(7, 10, 15), 1)
	backdrop.Name, backdrop.ZIndex = "WheelBackdrop", 1
	local host = UiTheme.makePanel(gui, UDim2.fromOffset(WHEEL_SIZE, WHEEL_SIZE), UDim2.fromScale(0.5, 0.5), nil, 1)
	host.Name, host.AnchorPoint, host.ZIndex = "WheelHost", Vector2.new(0.5, 0.5), 2
	UiTheme.attachResponsiveScale(host, connections, 0.70)
	local wheelRoot = UiTheme.makePanel(host, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), nil, 1)
	wheelRoot.Name, wheelRoot.AnchorPoint, wheelRoot.ZIndex = "WheelRoot", Vector2.new(0.5, 0.5), 3
	local popScale = Instance.new("UIScale")
	popScale.Scale, popScale.Parent = 0.84, wheelRoot

	local wedgeId, glowId, hubId = CustomAssetIds.GetIcon("UiFrames", "WheelWedge"), CustomAssetIds.GetIcon("UiFrames", "WheelWedgeGlow"), CustomAssetIds.GetIcon("UiFrames", "WheelCenterHub")
	if not wedgeId then
		local ring = UiTheme.makePanel(wheelRoot, UDim2.fromOffset(330, 330), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(10, 14, 21), 0.62, 999)
		ring.Name, ring.AnchorPoint, ring.ZIndex = "SteelRingBackdrop", Vector2.new(0.5, 0.5), 3
		UiTheme.addStroke(ring, C.SteelBright, 1.5, 0.68)
	end

	local slices: { SliceRefs } = {}
	for _, def in Logic.SLICES do table.insert(slices, buildSlice(wheelRoot, def, wedgeId, glowId)) end

	local hub = UiTheme.makePanel(wheelRoot, UDim2.fromOffset(164, 164), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(14, 19, 27), if hubId then 1 else 0.14, 999)
	hub.Name, hub.AnchorPoint, hub.ZIndex = "CenterHub", Vector2.new(0.5, 0.5), 10
	if hubId then
		local hImg = UiTheme.makeIcon(hub, hubId, UDim2.fromOffset(196, 196), UDim2.fromScale(0.5, 0.5), 10)
		hImg.AnchorPoint = Vector2.new(0.5, 0.5)
	else
		local treadId = CustomAssetIds.GetIcon("UiFrames", "DiamondTreadTile")
		if treadId then
			local tr = UiTheme.makeIcon(hub, treadId, UDim2.fromScale(1, 1), nil, 10)
			tr.ImageTransparency, tr.ScaleType, tr.TileSize = 0.46, Enum.ScaleType.Tile, UDim2.fromOffset(48, 48)
			UiTheme.addCorner(tr, 999)
		end
		SteelWidgets.makeHeroPlate(hub, "HudRadarBezel", 11, Color3.fromRGB(210, 232, 248), 0.16)
	end

	local hubCatPill, hubCatLabel, hubCatStroke = SteelWidgets.makeBadgePill(hub, "ARSENAL", C.SlowMoCyan, UDim2.fromOffset(92, 18), UDim2.new(0.5, 0, 0, 22), 12)
	hubCatPill.AnchorPoint = Vector2.new(0.5, 0)
	local hubName = UiTheme.makeLabel(hub, "FISTS & BRAWL", 13, true, C.TextMain)
	hubName.Font, hubName.AnchorPoint, hubName.Position, hubName.Size = Enum.Font.GothamBlack, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 44), UDim2.new(1, -24, 0, 26)
	hubName.TextXAlignment, hubName.TextScaled, hubName.TextWrapped, hubName.ZIndex = Enum.TextXAlignment.Center, true, true, 12
	local htc = Instance.new("UITextSizeConstraint"); htc.MinTextSize, htc.MaxTextSize, htc.Parent = 9, 13, hubName
	local dmgFill, dmgVal = makeStatRow(hub, "DMG", C.AccentRed, 76)
	local rngFill, rngVal = makeStatRow(hub, "RNG", C.SlowMoCyan, 92)

	local cycleRow = UiTheme.makePanel(hub, UDim2.fromOffset(102, 22), UDim2.new(0.5, 0, 0, 112), nil, 1)
	cycleRow.AnchorPoint, cycleRow.ZIndex, cycleRow.Visible = Vector2.new(0.5, 0), 13, false
	local prevBtn = UiTheme.makeButton(cycleRow, "<", C.SteelDark, UDim2.fromOffset(22, 20), 12, 6); prevBtn.Position, prevBtn.ZIndex = UDim2.fromOffset(0, 1), 14
	local nextBtn = UiTheme.makeButton(cycleRow, ">", C.SteelDark, UDim2.fromOffset(22, 20), 12, 6); nextBtn.AnchorPoint, nextBtn.Position, nextBtn.ZIndex = Vector2.new(1, 0), UDim2.new(1, 0, 0, 1), 14
	local cycleText = UiTheme.makeLabel(cycleRow, "1 / 1", 10, true, C.AccentGold); cycleText.Size, cycleText.TextXAlignment, cycleText.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 13
	local hintLbl = UiTheme.makeLabel(hub, "RELEASE TO EQUIP", 8, true, C.TextMuted)
	hintLbl.AnchorPoint, hintLbl.Position, hintLbl.Size, hintLbl.TextXAlignment, hintLbl.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 117), UDim2.new(1, -24, 0, 14), Enum.TextXAlignment.Center, 12

	local touchGui = Instance.new("ScreenGui")
	touchGui.Name, touchGui.Enabled, touchGui.ResetOnSpawn, touchGui.IgnoreGuiInset = "RagdollTouchWheelGui", false, false, false
	touchGui.ScreenInsets, touchGui.ZIndexBehavior, touchGui.DisplayOrder, touchGui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 13, playerGui
	local touchBtn = UiTheme.makeButton(touchGui, "WHEEL", C.PanelBg, UDim2.fromOffset(48, 44), 9, 14)
	touchBtn.Name, touchBtn.AnchorPoint, touchBtn.Position, touchBtn.BackgroundTransparency, touchBtn.TextColor3 = "TouchWheelBtn", Vector2.new(1, 1), UDim2.new(1, -188, 1, -164), 0.22, C.SlowMoCyan:Lerp(Color3.new(1, 1, 1), 0.45)
	UiTheme.addStroke(touchBtn, C.SlowMoCyan, 1.4, 0.22)

	local openToken = 0
	local function setSliceState(s: SliceRefs, active: boolean, instant: boolean)
		local pos = UDim2.fromOffset(math.floor(s.BaseX + (if active then s.UnitX * NUDGE_PX else 0) + 0.5), math.floor(s.BaseY + (if active then s.UnitY * NUDGE_PX else 0) + 0.5))
		local sc, ti = if active then 1.16 else 1.0, if active then TI_HOVER else TI_IDLE
		s.Root.ZIndex = if active then 8 else 4
		if instant then s.Root.Position, s.IconScale.Scale = pos, sc
		else TweenService:Create(s.Root, ti, { Position = pos }):Play(); TweenService:Create(s.IconScale, ti, { Scale = sc }):Play() end
		if s.GlowImg then
			local gT = if active then 0.08 else 0.86
			if instant then s.GlowImg.ImageTransparency = gT else TweenService:Create(s.GlowImg, ti, { ImageTransparency = gT }):Play() end
		end
		if s.Stroke then s.Stroke.Color = if active then s.Accent:Lerp(Color3.new(1, 1, 1), 0.28) else s.Accent; s.Stroke.Transparency = if active then 0.08 elseif s.Owned then 0.56 else 0.78 end
		if s.Trim then s.Trim.BackgroundTransparency = if active then 0.05 else 0.52 end
	end

	return {
		Gui = gui, PrevBtn = prevBtn, NextBtn = nextBtn, TouchGui = touchGui, TouchBtn = touchBtn,
		SetOpenVisual = function(open: boolean, instant: boolean)
			openToken += 1; local tok = openToken
			if open then
				gui.Enabled = true
				if instant then popScale.Scale, backdrop.BackgroundTransparency = 1, 0.56
				else popScale.Scale, backdrop.BackgroundTransparency = 0.84, 1; TweenService:Create(popScale, TI_OPEN, { Scale = 1 }):Play(); TweenService:Create(backdrop, TI_OPEN, { BackgroundTransparency = 0.56 }):Play() end
			elseif instant then popScale.Scale, backdrop.BackgroundTransparency, gui.Enabled = 0.84, 1, false
			else
				local tw = TweenService:Create(popScale, TI_CLOSE, { Scale = 0.86 }); TweenService:Create(backdrop, TI_CLOSE, { BackgroundTransparency = 1 }):Play(); tw:Play()
				tw.Completed:Once(function() if tok == openToken then gui.Enabled = false end end)
			end
		end,
		SetActiveSlice = function(activeIdx: number?, prevIdx: number?, instant: boolean)
			if prevIdx and slices[prevIdx] then setSliceState(slices[prevIdx], false, instant) end
			if activeIdx and slices[activeIdx] then setSliceState(slices[activeIdx], true, instant) end
		end,
		UpdateSlice = function(idx: number, toyId: string?, toyName: string, ownedCount: number, selectedPos: number, isEquipped: boolean)
			local s = slices[idx]; if not s then return end
			s.Owned = ownedCount > 0
			local iconId = if toyId and toyId ~= Logic.FISTS_ID then CustomAssetIds.GetIcon("Weapons", toyId) else nil
			if iconId then s.IconImage.Image, s.IconImage.Visible, s.FallbackLabel.Visible = iconId, true, false
			else
				s.IconImage.Visible, s.FallbackLabel.Visible = false, true
				s.FallbackLabel.Text = if toyId == Logic.FISTS_ID then "FISTS" elseif s.Owned then string.upper(string.sub(toyName, 1, 5)) else "—"
				s.FallbackLabel.TextColor3 = if s.Owned then C.TextMain else C.TextMuted
			end
			s.NameLabel.Text, s.NameLabel.TextColor3 = if s.Owned then string.upper(toyName) else "LOCKED", if isEquipped then C.AccentGold elseif s.Owned then C.TextMain else C.TextMuted
			s.CountLabel.Text = if ownedCount > 1 then (tostring(selectedPos) .. "/" .. tostring(ownedCount)) else ""
		end,
		UpdateCenter = function(sliceIdx: number?, toyName: string, dmg: number, rng: number, ownedCount: number, selectedPos: number, isLocked: boolean)
			local def = if sliceIdx then Logic.SLICES[sliceIdx] else nil
			hubCatLabel.Text, hubCatStroke.Color = if def then def.Label else "HOLD TO EQUIP", if def then def.Color else C.SlowMoCyan
			hubName.Text, hubName.TextColor3 = string.upper(toyName), if isLocked then C.TextMuted else C.TextMain
			dmgFill.Size, dmgVal.Text = UDim2.fromScale(math.clamp(dmg / 85, 0.05, 1), 1), tostring(math.floor(dmg + 0.5))
			rngFill.Size, rngVal.Text = UDim2.fromScale(math.clamp(rng / 140, 0.05, 1), 1), tostring(math.floor(rng + 0.5))
			cycleRow.Visible, hintLbl.Visible = ownedCount > 1, ownedCount <= 1
			if ownedCount > 1 then cycleText.Text = tostring(selectedPos) .. " / " .. tostring(ownedCount)
			else hintLbl.Text = if isLocked then "UNLOCK IN ARSENAL [B]" else "RELEASE TO EQUIP" end
		end,
		Destroy = function() gui:Destroy(); touchGui:Destroy() end,
	}
end

return WeaponWheelView
