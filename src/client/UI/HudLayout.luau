--!strict
-- Coordinate persistent HUD layers without owning individual menu contents.
-- Organizes the Sleek Dark Glass + Neon Left Icon Rail (2x3 desktop / 3x2 short phone) and unified bottom hotbar.

local Input = game:GetService("UserInputService")
local Modal = require(script.Parent.ModalManager)
local Theme = require(script.Parent.UiTheme)
local Layout = {}

local desktopCells: { [string]: Vector2 } = {
	ArsenalDockBtn = Vector2.new(0, 0),
	DojoToggleBtn = Vector2.new(1, 0),
	CityToggleBtn = Vector2.new(0, 1),
	StoreToggleBtn = Vector2.new(1, 1),
	SandboxToggleBtn = Vector2.new(0, 2),
	AdminToggleBtn = Vector2.new(1, 2),
}
local compactCells: { [string]: Vector2 } = {
	ArsenalDockBtn = Vector2.new(0, 0),
	DojoToggleBtn = Vector2.new(1, 0),
	CityToggleBtn = Vector2.new(2, 0),
	StoreToggleBtn = Vector2.new(0, 1),
	SandboxToggleBtn = Vector2.new(1, 1),
	AdminToggleBtn = Vector2.new(2, 1),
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

	local tasks = Theme.makeButton(gui, "TASKS  ›", Theme.Colors.PanelBg, UDim2.fromOffset(102, 40), 14, 12)
	tasks.Name, tasks.AnchorPoint, tasks.TextColor3 = "TasksToggle", Vector2.new(1, 0), Theme.Colors.TextMain
	Theme.applyGlass(tasks, Theme.Colors.AccentGold, { CornerRadius = 12, StrokeThickness = 1.6, RippleOnInteract = true, SheenPeriod = 5.2 })
	local renderSession = require(script.Parent.SessionHud)(gui, tasks, connections)

	local function isAdmin(): boolean
		return player:GetAttribute("IsCityAdmin") == true or player:GetAttribute("CityLiveConsole") == true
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
		local scale = if short then math.clamp(size.Y / 540, 0.56, 0.78) else math.clamp(size.Y / 720, 0.78, 1)
		local stride = 76
		local grid = if short then compactCells else desktopCells
		local adminVisible = isAdmin()

		local function show(name: string, yes: boolean)
			local obj = refs[name]
			if obj then obj.Visible = yes end
		end

		for name, cell in grid do
			local btn = refs[name]
			if not btn or not btn.Parent then continue end
			local anchor = btn.Parent :: GuiObject
			local scaler = anchor:FindFirstChildOfClass("UIScale")
			if scaler then scaler.Scale = scale end
			local arsenal = name == "ArsenalDockBtn"
			local isAdminBtn = name == "AdminToggleBtn"
			local reveal = if isAdminBtn then adminVisible
				elseif name == "DojoToggleBtn" then (all or phase >= 2)
				else (all or (arsenal and phase >= 2) or name == "CityToggleBtn")
			anchor.Visible = reveal and not modal and not open and not driving
			if arsenal and phase == 2 and anchor.Visible and not seen then
				seen = true
				require(script.Parent.DockTile).flashSheen(btn)
			end
			anchor.Position = UDim2.fromOffset(14, math.floor(14 + 78 * scale))
			btn.Position = if not all and name == "CityToggleBtn" and not isAdminBtn
				then UDim2.fromOffset(if phase == 1 then 0 else stride, 0)
				else UDim2.fromOffset(cell.X * stride, cell.Y * stride)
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
			then UDim2.fromOffset(358, 12)
			else UDim2.new(1, -14, 0, if open or not active or (driving and touch) then 11 else 105)
		if refs.TopRightClipboard then refs.TopRightClipboard.Position = UDim2.new(1, -14, 0, 62) end
		if refs.QuickSlotBar then
			local qScale = refs.QuickSlotBar:FindFirstChildOfClass("UIScale")
			if qScale and short then qScale.Scale = math.clamp(size.X / 840, 0.56, 0.76) end
			refs.QuickSlotBar.Position = UDim2.new(0.5, if touch then -12 else 0, 1, -10)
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

	for _, attr in { "CityIntroStep", "CityNewVisitor", "IsCityAdmin", "CityLiveConsole" } do
		table.insert(connections, player:GetAttributeChangedSignal(attr):Connect(refresh))
	end

	local function watch(obj: Instance)
		if refs[obj.Name] == obj or not obj.Parent or not obj:IsA("GuiObject") or not (desktopCells[obj.Name] or watched[obj.Name]) then
			return
		end
		refs[obj.Name] = obj
		if obj.Name == "SpeedometerCard" and obj.Parent:IsA("ScreenGui") then
			watchVehicleGui(obj.Parent)
		elseif obj.Name == "OnboardingMissionCard" then
			table.insert(connections, obj:GetPropertyChangedSignal("Visible"):Connect(refresh))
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
