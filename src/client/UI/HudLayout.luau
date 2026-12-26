--!strict
-- Coordinate persistent HUD layers without owning individual menu contents.
-- Dynamically positions the Machined Glass Left Rail beneath TopLeftStatus with zero Desktop/Mobile overlap.

local Input = game:GetService("UserInputService")
local Modal = require(script.Parent.ModalManager)
local Theme = require(script.Parent.UiTheme)
local Layout = {}

local TILE_ORDER: { string } = {
	"ArsenalDockBtn",
	"DojoToggleBtn",
	"CityToggleBtn",
	"HqToggleBtn",
	"BookToggleBtn",
	"EventsToggleBtn",
	"StoreToggleBtn",
	"SandboxToggleBtn",
	"AdminToggleBtn",
}
local TILE_SET: { [string]: boolean } = {
	ArsenalDockBtn = true,
	DojoToggleBtn = true,
	CityToggleBtn = true,
	HqToggleBtn = true,
	BookToggleBtn = true,
	EventsToggleBtn = true,
	StoreToggleBtn = true,
	SandboxToggleBtn = true,
	AdminToggleBtn = true,
}
local watched = {
	TopLeftStatus = true,
	TopRightClipboard = true,
	QuickSlotBar = true,
	CircularRadar = true,
	OnboardingCardAnchor = true,
	MissionAndArmorStack = true,
	TouchArc = true,
	SpeedometerCard = true,
	OnboardingMissionCard = true,
}

function Layout.bind(gui: ScreenGui, connections: { RBXScriptConnection })
	local pg = gui.Parent :: PlayerGui
	require(script.Parent.StarterClaim)(gui, connections)
	local refs: { [string]: GuiObject } = {}
	local open = false
	local player = game.Players.LocalPlayer
	local seen = false

	local tasks = Theme.makeButton(gui, "TASKS  ›", Theme.Colors.PanelBg, UDim2.fromOffset(102, 34), 12, 10)
	tasks.Name, tasks.AnchorPoint, tasks.TextColor3 = "TasksToggle", Vector2.new(1, 0), Theme.Colors.TextMain
	Theme.applyGlass(tasks, Theme.Colors.AccentGold, {
		CornerRadius = 8,
		FrameKind = "Pill",
		SliceScale = 0.40,
		ImageTransparency = 0.12,
		RimTransparency = 0.32,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.50,
		Transparency = 0.54,
		DiamondGrid = true,
		GridAlpha = 0.90,
		RippleOnInteract = true,
		SheenPeriod = 5.8,
	})
	local renderSession = require(script.Parent.SessionHud)(gui, tasks, connections)

	local function isAdmin(): boolean
		return player:GetAttribute("IsCityAdmin") == true or player:GetAttribute("CityLiveConsole") == true
	end

	local function getTopLeftBottomPx(): number
		local tl = refs.TopLeftStatus
		if not tl then return 94 end
		local sc = tl:FindFirstChildOfClass("UIScale")
		local tlScale = if sc then sc.Scale else 1
		local card = tl:FindFirstChild("StatusCard")
		local tray = tl:FindFirstChild("WantedTray")
		local cardH = if card and card:IsA("GuiObject") then card.Size.Y.Offset else 80
		local extraH = if tray and tray:IsA("GuiObject") and tray.Visible then 40 else 0
		return 10 + math.ceil((cardH + extraH) * tlScale) + 10
	end

	local function refresh()
		if not gui.Parent then return end
		local phase = player:GetAttribute("CityIntroStep")
		if phase == nil or player:GetAttribute("CityNewVisitor") == nil then phase = 1 end
		local all = phase == 0 or phase >= 5
		local modal = Modal.IsAnyOpen() and not open
		local driving = refs.SpeedometerCard and refs.SpeedometerCard.Visible or false
		local size = gui.AbsoluteSize
		local touch = Input.PreferredInput == Enum.PreferredInput.Touch
		local short = size.Y < 460
		local scale = if short then math.clamp(size.Y / 560, 0.54, 0.72) else math.clamp(size.Y / 740, 0.76, 0.96)
		local stride = 74
		local cols = if short then 3 else 2
		local adminVisible = isAdmin()
		local railTopY = getTopLeftBottomPx()

		local function show(name: string, yes: boolean)
			local obj = refs[name]
			if obj then obj.Visible = yes end
		end

		-- Pack only revealed rail tiles cleanly with zero awkward gaps
		local slotIdx = 0
		for _, name in TILE_ORDER do
			local btn = refs[name]
			if not btn or not btn.Parent then continue end
			local anchor = btn.Parent :: GuiObject
			local scaler = anchor:FindFirstChildOfClass("UIScale")
			if scaler then scaler.Scale = scale end
			local arsenal = name == "ArsenalDockBtn"
			local isAdminBtn = name == "AdminToggleBtn"
			local reveal = if isAdminBtn then adminVisible
				elseif name == "DojoToggleBtn" then (all or phase >= 2)
				elseif name == "HqToggleBtn" then true
				else (all or (arsenal and phase >= 2) or name == "CityToggleBtn")
			local visible = reveal and not modal and not open and not driving
			anchor.Visible = visible
			if visible then
				if arsenal and phase == 2 and not seen then
					seen = true
					require(script.Parent.DockTile).flashSheen(btn)
				end
				local col = slotIdx % cols
				local row = math.floor(slotIdx / cols)
				slotIdx += 1
				anchor.Position = UDim2.fromOffset(12, railTopY)
				btn.Position = UDim2.fromOffset(col * stride, row * stride)
			end
			local badge = btn:FindFirstChild("HotkeyBadge")
			if badge and badge:IsA("GuiObject") then badge.Visible = not touch end
		end

		show("TopLeftStatus", not modal)
		show("OnboardingCardAnchor", not modal and not open and not (driving and touch))
		show("QuickSlotBar", not modal and not open and not driving)
		show("CircularRadar", not modal and (open or (not touch and (not short or driving or size.Y > 320))))
		show("TouchArc", not driving and not open and not modal)
		show("MissionAndArmorStack", open)
		show("TopRightClipboard", open)

		tasks.Visible = not modal and (all or phase >= 3 or open or (player:GetAttribute("SessionStarted") ~= nil and workspace:GetServerTimeNow() - player:GetAttribute("SessionStarted") >= 120))
		tasks.Text = if open then "CLOSE  ×" else "TASKS  ›"
		local active = refs.OnboardingMissionCard and refs.OnboardingMissionCard.Visible
		tasks.Position = if short and not driving and not open
			then UDim2.fromOffset(416, 12)
			else UDim2.new(1, -12, 0, if open or not active or (driving and touch) then 12 else 90)
		if refs.TopRightClipboard then refs.TopRightClipboard.Position = UDim2.new(1, -12, 0, 56) end
		if refs.QuickSlotBar then
			local qScale = refs.QuickSlotBar:FindFirstChildOfClass("UIScale")
			if qScale and short then qScale.Scale = math.clamp(size.X / 880, 0.54, 0.72) end
			refs.QuickSlotBar.Position = UDim2.new(0.5, if touch then -14 else 0, 1, -10)
		end
		renderSession()
		local car = refs.SpeedometerCard
		if car and car.Parent and car.Parent:IsA("ScreenGui") then
			local anyCarUi = false
			for _, child in car.Parent:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then anyCarUi = true; break end
			end
			car.Parent.Enabled = not modal and not open and anyCarUi
		end
	end

	local hookedVehicleGui: ScreenGui? = nil
	local watchedCarChildren: { [Instance]: RBXScriptConnection } = {}
	local function watchCarChild(child: Instance)
		if watchedCarChildren[child] or not child:IsA("GuiObject") then return end
		local conn = child:GetPropertyChangedSignal("Visible"):Connect(refresh)
		watchedCarChildren[child] = conn
		table.insert(connections, conn)
	end
	local function watchVehicleGui(vgui: ScreenGui)
		if hookedVehicleGui == vgui then return end
		hookedVehicleGui = vgui
		for _, child in vgui:GetChildren() do watchCarChild(child) end
		table.insert(connections, vgui.ChildAdded:Connect(function(child: Instance) watchCarChild(child); refresh() end))
		table.insert(connections, vgui.ChildRemoved:Connect(function(child: Instance)
			local conn = watchedCarChildren[child]
			if conn then conn:Disconnect(); watchedCarChildren[child] = nil end
			refresh()
		end))
	end

	for _, attr in { "CityIntroStep", "CityNewVisitor", "IsCityAdmin", "CityLiveConsole", "WantedHeat", "WantedStars" } do
		table.insert(connections, player:GetAttributeChangedSignal(attr):Connect(refresh))
	end

	local function watch(obj: Instance)
		if refs[obj.Name] == obj or not obj.Parent or not obj:IsA("GuiObject") or not (TILE_SET[obj.Name] or watched[obj.Name]) then
			return
		end
		refs[obj.Name] = obj
		if obj.Name == "SpeedometerCard" and obj.Parent:IsA("ScreenGui") then
			watchVehicleGui(obj.Parent)
		elseif obj.Name == "OnboardingMissionCard" then
			table.insert(connections, obj:GetPropertyChangedSignal("Visible"):Connect(refresh))
		elseif obj.Name == "TopLeftStatus" then
			local card = obj:FindFirstChild("StatusCard")
			if card and card:IsA("GuiObject") then
				table.insert(connections, card:GetPropertyChangedSignal("Size"):Connect(refresh))
			end
			local tray = obj:FindFirstChild("WantedTray")
			if tray and tray:IsA("GuiObject") then
				table.insert(connections, tray:GetPropertyChangedSignal("Visible"):Connect(refresh))
			end
		end
		task.defer(refresh)
	end

	Modal.Register("Tasks", { IsOpen = function() return open end, Close = function() open = false end, FocusTarget = tasks })
	local unsubscribe = Modal.OnChange(refresh)
	table.insert(connections, tasks.Activated:Connect(function()
		if open then Modal.Close("Tasks") else open = true; Modal.Open("Tasks") end
	end))
	table.insert(connections, pg.DescendantAdded:Connect(function(obj) if obj:IsA("GuiObject") then task.defer(watch, obj) end end))
	for _, obj in pg:GetDescendants() do watch(obj) end
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(refresh) end))
	table.insert(connections, Input:GetPropertyChangedSignal("PreferredInput"):Connect(refresh))
	gui.Destroying:Once(function() unsubscribe(); Modal.Unregister("Tasks") end)
	refresh()
end

return Layout
