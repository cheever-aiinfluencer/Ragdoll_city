--!strict
local p = game.Players.LocalPlayer
local Shared = game.ReplicatedStorage.Shared
local icons = require(Shared.CustomAssetIds).HudIcons
local remote = require(Shared.Remotes)
local modal = require(script.Parent.ModalManager)
local view = require(script.Parent.Parent.Physics.PresentationView)
local input = game:GetService("UserInputService")
local rgb = Color3.fromRGB
local white = rgb(255, 255, 255)
local function label(parent: Instance, value: string, x: number, y: number, w: number, h: number, size: number)
	local l = Instance.new("TextLabel")
	l.Size, l.Position = UDim2.fromOffset(w, h), UDim2.fromOffset(x, y)
	l.BackgroundTransparency, l.Font, l.TextSize = 1, Enum.Font.GothamBlack, size
	l.TextColor3, l.Text, l.Parent = white, value, parent
	return l
end
return function()
	-- Never capture movement while the profile or arrival mode is resolving.
	while p.Parent and p:GetAttribute("CityNewVisitor")==nil and not p:GetAttribute("CityMode") do task.wait() end
	if not p.Parent or p:GetAttribute("CityNewVisitor") or p:GetAttribute("CityMode") then
		return
	end
	local ui = Instance.new("ScreenGui")
	ui.Name, ui.ResetOnSpawn, ui.DisplayOrder = "CityEntry", false, 150
	ui.IgnoreGuiInset, ui.ZIndexBehavior = true, Enum.ZIndexBehavior.Sibling
	ui.Parent = p.PlayerGui
	local Theme = require(script.Parent.UiTheme)
	local C = Theme.Colors
	-- Frame Main Street while choosing, then hand control back to Roblox.
	local run = game:GetService("RunService")
	local street = CFrame.lookAt(Vector3.new(19, 13, 12), Vector3.new(-68, 7, -10))
	local previous: CFrame? = nil
	local function release()
		run:UnbindFromRenderStep("CityEntryPreview")
		local cam = workspace.CurrentCamera
		if previous and cam and cam.CameraType == Enum.CameraType.Custom then
			cam.CFrame = previous
		end
		previous = nil
	end
	ui.Destroying:Once(release)
	run:BindToRenderStep("CityEntryPreview", Enum.RenderPriority.Camera.Value + 10, function()
		local cam = workspace.CurrentCamera
		if cam and cam.CameraType == Enum.CameraType.Custom and not game:GetService("VRService").VREnabled then
			if not previous then
				previous = cam.CFrame
			end
			cam.CFrame = street
		end
	end)
	local shade = Instance.new("Frame")
	shade.Size, shade.BackgroundColor3, shade.BackgroundTransparency = UDim2.fromScale(1, 1), Color3.fromRGB(10, 14, 20), 0.36
	shade.Active, shade.Parent = true, ui
	local panel = Instance.new("Frame")
	panel.Size, panel.AnchorPoint, panel.Position =
		UDim2.fromOffset(554, 384), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52)
	panel.BackgroundColor3, panel.BorderSizePixel, panel.Parent = C.PanelBg, 0, shade
	Theme.applyGlass(panel, C.SlowMoCyan, {
		CornerRadius = 16,
		StrokeThickness = 1.6,
		Transparency = 0.12,
		SheenPeriod = 6.2,
		TintBottom = false,
		CornerBolts = true,
	})
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function resize()
		local size = shade.AbsoluteSize
		scale.Scale = math.clamp(math.min((size.X - 26) / 554, (size.Y - 44) / 384), 0.35, 1.12)
		scale:SetAttribute("ResponsiveScale", scale.Scale)
	end
	resize()
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	local titleLbl = label(panel, "CHOOSE YOUR CITY", 0, 14, 554, 36, 26)
	titleLbl.ZIndex = 5
	local status = label(panel, "SELECT SESSION MODE", 8, 52, 538, 22, 12)
	status.TextColor3, status.ZIndex = C.SlowMoCyan, 5
	local pending = false
	local function choose(mode: string)
		if pending or not ui.Parent then
			return
		end
		pending = true
		status.Text = if mode == "Solo" then "PREPARING YOUR SANDBOX..." else "JOINING CITY..."
		remote.get(remote.Names.RequestLobbyAction):FireServer("Play" .. mode)
		task.delay(if mode == "Solo" then 31 else 4, function()
			if ui.Parent and pending then
				pending = false
				status.Text = "STILL WAITING — TRY AGAIN"
			end
		end)
	end
	local function card(mode: string, y: number, title: string, desc: string, asset: string, accent: Color3, _b: Color3)
		local btn = Instance.new("TextButton")
		btn.Name, btn.Text, btn.AutoButtonColor = mode, "", false
		btn.Size, btn.Position, btn.BackgroundColor3, btn.BackgroundTransparency, btn.BorderSizePixel, btn.ZIndex, btn.Parent =
			UDim2.fromOffset(510, 100), UDim2.fromOffset(22, y), C.PanelLight, 0.2, 0, 5, panel
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0, 12), btn
		Theme.addStroke(btn, accent, 1.4, 0.28)
		local stripe = Theme.makePanel(btn, UDim2.new(0, 5, 1, -18), UDim2.fromOffset(8, 9), accent, 0, 3)
		stripe.ZIndex = 6
		local well = Theme.makePanel(btn, UDim2.fromOffset(74, 74), UDim2.fromOffset(22, 13), C.SteelDark, 0.14, 10)
		well.ZIndex = 6
		Theme.addStroke(well, accent, 1.15, 0.38)
		local art = Instance.new("ImageLabel")
		art.Size, art.Position, art.AnchorPoint, art.BackgroundTransparency, art.ZIndex =
			UDim2.fromOffset(60, 60), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 1, 7
		art.Image, art.ScaleType, art.Parent = asset, Enum.ScaleType.Fit, well
		local name = label(btn, title, 110, 18, 330, 32, 22)
		name.TextXAlignment, name.TextColor3, name.ZIndex = Enum.TextXAlignment.Left, accent, 6
		local sub = label(btn, desc, 110, 52, 344, 28, 14)
		sub.TextXAlignment, sub.TextColor3, sub.Font, sub.ZIndex = Enum.TextXAlignment.Left, C.TextMain, Enum.Font.GothamMedium, 6
		local arrow = label(btn, "›", 456, 18, 42, 62, 38)
		arrow.TextColor3, arrow.ZIndex = accent, 6
		btn.Activated:Connect(function()
			choose(mode)
		end)
		local base = btn.Position
		local function shift(n: number)
			if view.allowMotion(true) then
				btn:TweenPosition(base + UDim2.fromOffset(n, 0), "Out", "Quad", 0.12, true)
			end
		end
		btn.MouseEnter:Connect(function()
			shift(4)
		end)
		btn.MouseLeave:Connect(function()
			shift(0)
		end)
		return btn
	end
	local public = card(
		"PvP",
		86,
		"PUBLIC  /  PVP",
		"Melee duels on  •  Spawn shield off",
		icons.Multiplayer,
		C.AccentGold,
		C.AccentOrange
	)
	local solo = card(
		"Solo",
		198,
		"SOLO SANDBOX",
		if game:GetService("RunService"):IsStudio()
			then "Studio preview  •  PvP off"
			else "A private city just for you",
		icons.CitySkyline,
		C.SlowMoCyan,
		C.AccentBlue
	)
	local passive = Instance.new("TextButton")
	passive.Name, passive.Text, passive.TextColor3 = "Passive", "PLAY PUBLIC WITH PVP OFF", C.TextMain
	passive.Font, passive.TextSize, passive.BackgroundColor3, passive.BackgroundTransparency, passive.BorderSizePixel, passive.ZIndex =
		Enum.Font.GothamBold, 14, C.SteelDark, 0.14, 0, 5
	passive.Size, passive.Position, passive.Parent = UDim2.fromOffset(510, 44), UDim2.fromOffset(22, 314), panel
	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius, pCorner.Parent = UDim.new(0, 10), passive
	Theme.addStroke(passive, C.PanelStroke, 1.2, 0.35)
	passive.Activated:Connect(function()
		choose("Passive")
	end)
	public.NextSelectionDown, solo.NextSelectionDown, passive.NextSelectionUp, solo.NextSelectionUp =
		solo, passive, solo, public
	local done = false
	local attached: { RBXScriptConnection } = {}
	local function finish()
		if done or not p:GetAttribute("CityMode") then
			return
		end
		done = true
		release()
		modal.Close("CityEntry")
		modal.Unregister("CityEntry")
		game:GetService("ContextActionService"):UnbindAction("CityEntryMove")
		ui:Destroy()
		for _, co in attached do
			co:Disconnect()
		end
	end
	table.insert(attached, p:GetAttributeChangedSignal("CityMode"):Connect(finish))
	table.insert(
		attached,
		p:GetAttributeChangedSignal("CityModeError"):Connect(function()
			local message = p:GetAttribute("CityModeError")
			if message then
				status.Text = message
				pending = false
			end
		end)
	)
	game:GetService("ContextActionService"):BindActionAtPriority(
		"CityEntryMove",
		function()
			return Enum.ContextActionResult.Sink
		end,
		false,
		3100,
		Enum.PlayerActions.CharacterForward,
		Enum.PlayerActions.CharacterBackward,
		Enum.PlayerActions.CharacterLeft,
		Enum.PlayerActions.CharacterRight,
		Enum.PlayerActions.CharacterJump
	)
	modal.Register("CityEntry", {
		IsOpen = function()
			return not done
		end,
		Close = function()
			choose("Passive")
		end,
		FocusTarget = passive,
	})
	modal.Open("CityEntry")
	task.delay(0.21, function()
		if ui.Parent then
			resize()
		end
	end)
	if input.PreferredInput == Enum.PreferredInput.Gamepad then
		game:GetService("GuiService").SelectedObject = passive
	end
	finish()
end
