--!strict
-- Machined steel-glass Event/Bounty top-center clock module, Session Gift progress, and arcade Chain Recap.
local player = game.Players.LocalPlayer
local Shared = game.ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.UiTheme)
local SteelWidgets = require(script.Parent.SteelWidgets)
local Modal = require(script.Parent.ModalManager)
local View = require(script.Parent.Parent.Physics.PresentationView)
local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local C = Theme.Colors
local times = { 2, 5, 10, 20, 30, 60 }
local prizes = { "+$75", "Exotic trial • 45s", "+$200 + recipe hint", "+$350 + Super Car", "Personal breach", "+$1,000 + Kingpin" }

local function clock(seconds: number): string
	local n = math.max(0, math.ceil(seconds))
	return string.format("%02d:%02d", math.floor(n / 60), n % 60)
end

local function warning(kind: string, data: any)
	if kind ~= "BreachWarning" then return end
	local s = Instance.new("Sound")
	s.Name, s.SoundGroup, s.SoundId = "BreachSiren", Mix.groups.World, "rbxasset://sounds/electronicpingshort.wav"
	s.Volume, s.PlaybackSpeed, s.Parent = 0.11, 0.67, game.SoundService
	s:Play()
	Debris:AddItem(s, 2)
	if not View.allowMotion(true) then return end
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name, grade.Parent = "BreachWarningTint", game.Lighting
	Tween:Create(grade, TweenInfo.new(0.8), { TintColor = Color3.fromRGB(255, 227, 211) }):Play()
	local duration = math.clamp(tonumber(data and data.Duration) or 10, 2, 10)
	task.delay(duration - 1, function()
		if grade.Parent then Tween:Create(grade, TweenInfo.new(1), { TintColor = Color3.new(1, 1, 1) }):Play() end
	end)
	Debris:AddItem(grade, duration + 0.2)
end

return function(gui: ScreenGui, tasks: TextButton, connections: { RBXScriptConnection })
	-- Dedicated top-edge ScreenGui so CityEventClock aligns flush with the top viewport edge (between Roblox topbar icons)
	local clockGui = Instance.new("ScreenGui")
	clockGui.Name, clockGui.ResetOnSpawn, clockGui.IgnoreGuiInset = "CityTopClockGui", false, true
	clockGui.ScreenInsets, clockGui.ZIndexBehavior, clockGui.DisplayOrder = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling, 14
	clockGui.Parent = gui.Parent
	gui.Destroying:Once(function()
		if clockGui.Parent then clockGui:Destroy() end
	end)

	-- Sculpted 4.22:1 Winged Trapezoid Clock Chassis (760x180 -> 252x60 desktop / 180x42 compact) flush at top edge
	local eventBox = Theme.makePanel(clockGui, UDim2.fromOffset(252, 60), UDim2.fromScale(0.5, 0), C.PanelBg, 1, 8)
	eventBox.Name, eventBox.AnchorPoint = "CityEventClock", Vector2.new(0.5, 0)
	local clockPlate = SteelWidgets.makeHeroPlate(eventBox, "HudClockPlate", 0, Color3.new(1, 1, 1), 0.05)
	local eventStroke: UIStroke? = nil
	if not clockPlate then
		eventBox.BackgroundTransparency = 0.58
		eventStroke = Theme.applyGlass(eventBox, C.SlowMoCyan, {
			CornerRadius = 8,
			FrameKind = "None",
			StrokeThickness = 1.0,
			StrokeTransparency = 0.52,
			Transparency = 0.58,
			DiamondGrid = true,
			GridAlpha = 0.89,
			SheenPeriod = 6.5,
			TintBottom = false,
		})
	end

	local wingL = Theme.makePanel(eventBox, UDim2.fromOffset(22, 1), UDim2.new(0, -26, 0.5, 0), C.SteelBright, 0.54, 1)
	local wingR = Theme.makePanel(eventBox, UDim2.fromOffset(22, 1), UDim2.new(1, 4, 0.5, 0), C.SteelBright, 0.54, 1)
	if clockPlate then
		wingL.Visible, wingR.Visible = false, false
	end

	local tagLbl = Theme.makeLabel(eventBox, "NEXT CITY EVENT", 9, true, C.TextMuted)
	tagLbl.Position, tagLbl.Size, tagLbl.TextXAlignment, tagLbl.ZIndex = UDim2.fromOffset(36, 9), UDim2.new(1, -72, 0, 12), Enum.TextXAlignment.Center, 5

	local clockLbl = Theme.makeLabel(eventBox, "00:00", 20, true, C.SlowMoCyan)
	clockLbl.Font, clockLbl.Position, clockLbl.Size = Enum.Font.GothamBlack, UDim2.fromOffset(36, 22), UDim2.new(1, -72, 0, 26)
	clockLbl.TextXAlignment, clockLbl.ZIndex = Enum.TextXAlignment.Center, 5

	local dot = Theme.makePanel(tasks, UDim2.fromOffset(11, 11), UDim2.new(1, -8, 0, -3), C.CashGreen, 0, 8)
	dot.Name, dot.Visible, dot.ZIndex = "GiftReady", false, 8
	Theme.addStroke(dot, C.SteelDark, 1.8, 0)

	local claim = Theme.makeButton(gui, "", C.PanelBg, UDim2.fromOffset(244, 44), 12, 10)
	claim.Name, claim.Visible, claim.TextWrapped = "ClaimSessionGift", false, true
	claim.AnchorPoint, claim.Position = Vector2.new(1, 0), UDim2.new(1, -124, 0, 10)
	local border = claim:FindFirstChildOfClass("UIStroke")
	local fill = Theme.makePanel(claim, UDim2.new(), UDim2.new(0, 8, 1, -5), C.CashGreen, 0, 2)
	fill.Name = "GiftProgress"

	local chain = Theme.makeLabel(gui, "", 20, true, C.SlowMoCyan)
	chain.Name, chain.Font, chain.Visible = "ChainRecap", Enum.Font.GothamBlack, false
	chain.AnchorPoint, chain.TextXAlignment = Vector2.new(0.5, 0), Enum.TextXAlignment.Center
	chain.BackgroundTransparency, chain.TextScaled, chain.TextWrapped = 1, true, false
	chain.TextStrokeColor3, chain.TextStrokeTransparency = C.SteelDark, 0.06
	chain.ZIndex = 12
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize, limit.MinTextSize, limit.Parent = 24, 11, chain
	local scale = Instance.new("UIScale")
	scale.Parent = chain

	local previous, previousWidth = "", 0
	local motion: { Tween } = {}
	local function floatRecap(text: string, compact: boolean, width: number)
		if text == previous and width == previousWidth then return end
		previous, previousWidth = text, width
		for _, animation in motion do animation:Cancel() end
		table.clear(motion)
		chain.Visible = text ~= ""
		if not chain.Visible then return end
		local animate = View.allowMotion(true)
		local narrow = compact and width < 900
		local center = if narrow then 0.42 else 0.5
		local top = if compact then (if narrow then 48 else 4) else 56
		chain.Size = UDim2.fromOffset(math.min(width * (if narrow then 0.36 else 0.48), if compact and width >= 900 then width - 520 else 460), if compact then 24 else 30)
		chain.Text, chain.TextTransparency, chain.TextStrokeTransparency = text, 0, 0.06
		chain.Position = UDim2.new(center, 0, 0, top + (if animate then (if compact then 18 else 34) else 0))
		scale.Scale = if animate then 0.78 else 1
		if animate then
			table.insert(motion, Tween:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }))
			table.insert(motion, Tween:Create(chain, TweenInfo.new(1.42, Enum.EasingStyle.Quad), { Position = UDim2.new(center, 0, 0, top) }))
		end
		table.insert(motion, Tween:Create(chain, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.99), { TextTransparency = 1, TextStrokeTransparency = 1 }))
		for _, animation in motion do animation:Play() end
	end

	local renderRecap = require(script.Parent.StuntRecapHud)(gui, connections)
	local ready, nextClick = false, 0
	table.insert(connections, claim.Activated:Connect(function()
		if not ready or os.clock() < nextClick then return end
		nextClick = os.clock() + 1
		Remotes.get(Remotes.Names.ClaimSessionGift):FireServer()
	end))
	table.insert(connections, Remotes.get(Remotes.Names.BreachFxEvent).OnClientEvent:Connect(warning))

	local function render()
		if not gui.Parent then return end
		local now = workspace:GetServerTimeNow()
		local size = gui.AbsoluteSize
		local compact = size.Y < 480 or size.X < 840
		local state = Modal.GetActiveId()
		local open = state == "Tasks"
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local driving = hum and hum.SeatPart ~= nil
		local deadline = workspace:GetAttribute("NextBreachAt") or 0
		local bounty = (player:GetAttribute("BountyUntil") or 0) - now
		local recap = player:GetAttribute("ChainRecap") or ""
		local urgency = deadline > 0 and deadline - now <= 10
		local isBounty = bounty > 0 and not urgency

		local narrowPhone = size.X < 620
		local compactBar = size.Y < 450 or narrowPhone
		local clockVisible = not state and not (compact and driving) and (deadline > now or bounty > 0)
		clockGui.Enabled = clockVisible
		eventBox.Visible = clockVisible
		if clockPlate then
			eventBox.Size = UDim2.fromOffset(if compactBar then 180 else 252, if compactBar then 42 else 60)
		else
			eventBox.Size = UDim2.fromOffset(if compactBar then 148 else 176, if compactBar then 36 else 42)
		end
		eventBox.AnchorPoint = Vector2.new(0.5, 0)
		eventBox.Position = UDim2.fromScale(0.5, 0)
		wingL.Visible, wingR.Visible = (not clockPlate) and not narrowPhone, (not clockPlate) and not narrowPhone

		tagLbl.Text = if isBounty then "BOUNTY • $250" elseif urgency then "BREACH IMMINENT" else "NEXT CITY EVENT"
		tagLbl.TextSize = if compactBar then 7 else 9
		local sideInset = if clockPlate then (if compactBar then 24 else 36) else 6
		tagLbl.Position = UDim2.fromOffset(sideInset, if compactBar then 6 else 9)
		tagLbl.Size = UDim2.new(1, -sideInset * 2, 0, if compactBar then 10 else 12)
		clockLbl.Text = if isBounty then clock(bounty) else clock(deadline - now)
		clockLbl.TextSize = if compactBar then 16 else 20
		clockLbl.Position = UDim2.fromOffset(sideInset, if compactBar then 17 else 22)
		clockLbl.Size = UDim2.new(1, -sideInset * 2, 0, if compactBar then 19 else 26)
		local accent = if urgency or isBounty then C.AccentRed else C.SlowMoCyan
		clockLbl.TextColor3 = accent
		tagLbl.TextColor3 = if urgency or isBounty then Color3.fromRGB(255, 178, 162) else C.TextMuted
		if clockPlate then
			clockPlate.ImageColor3 = if urgency or isBounty then Color3.fromRGB(255, 210, 206) else Color3.new(1, 1, 1)
		end
		if eventStroke then eventStroke.Transparency = if urgency then 0.14 else 0.52 end

		floatRecap(if state then "" else recap, compact, size.X)
		renderRecap(state ~= nil, compact, driving, size, (not state) and recap ~= "", eventBox.Visible)

		local index = player:GetAttribute("GiftIndex") or 1
		local start = player:GetAttribute("SessionStarted")
		local goal = times[index]
		local elapsed = if start then now - start else 0
		local remaining = if goal then goal * 60 - elapsed else 0
		ready = start ~= nil and goal ~= nil and remaining <= 0
		claim.Visible = open and start ~= nil
		dot.Visible = ready and not open
		if not open then return end
		local prevGoal = (times[index - 1] or 0) * 60
		local ratio = if goal then math.clamp((elapsed - prevGoal) / (goal * 60 - prevGoal), 0, 1) else 1
		fill.Size = UDim2.new(ratio, -16 * ratio, 0, 3)
		claim.BackgroundColor3 = if ready then C.CashGreen else C.PanelBg
		claim.TextColor3 = if ready then C.SteelDark else C.TextMain
		claim.Selectable, claim.AutoButtonColor = ready, ready
		claim.Size = UDim2.fromOffset(math.min(244, size.X - 275), 44)
		if border then border.Color, border.Transparency = C.CashGreen, 0.22 end
		claim.Text = if not goal then (if player:GetAttribute("Kingpin") then "★ KINGPIN • All gifts claimed" else "All gifts claimed")
			elseif ready then "CLAIM " .. times[index] .. "m GIFT\n" .. prizes[index]
			else "GIFT " .. index .. "/6   •   " .. clock(remaining) .. "\n" .. prizes[index]
	end

	table.insert(connections, player:GetAttributeChangedSignal("ChainRecap"):Connect(render))
	table.insert(connections, player:GetAttributeChangedSignal("StuntRecapToken"):Connect(render))
	table.insert(connections, player:GetAttributeChangedSignal("StuntRematchId"):Connect(render))
	table.insert(connections, player:GetAttributeChangedSignal("StuntRematchLabel"):Connect(render))
	table.insert(connections, player:GetAttributeChangedSignal("GiftIndex"):Connect(render))
	task.spawn(function()
		while gui.Parent do render(); task.wait(0.25) end
	end)
	return render
end
