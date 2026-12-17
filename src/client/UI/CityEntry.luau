--!strict
local p = game.Players.LocalPlayer
local Shared = game.ReplicatedStorage.Shared
local icons = require(Shared.CustomAssetIds).HudIcons
local remote = require(Shared.Remotes)
local modal = require(script.Parent.ModalManager)
local view = require(script.Parent.Parent.Physics.PresentationView)
local input = game:GetService("UserInputService")
local rgb = Color3.fromRGB
local ink = rgb(13, 18, 41)
local white = rgb(255, 255, 255)
local function edge(obj: GuiObject, r: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, r)
	corner.Parent = obj
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness, stroke.Color, stroke.Parent = 3, ink, obj
end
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
	ui.IgnoreGuiInset = true
	ui.Parent = p.PlayerGui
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
	shade.Size, shade.BackgroundColor3, shade.BackgroundTransparency = UDim2.fromScale(1, 1), ink, 0.29
	shade.Active, shade.Parent = true, ui
	local panel = Instance.new("Frame")
	panel.Size, panel.AnchorPoint, panel.Position =
		UDim2.fromOffset(550, 374), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52)
	panel.BackgroundColor3, panel.Parent = rgb(28, 35, 66), shade
	edge(panel, 24)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function resize()
		local size = shade.AbsoluteSize
		scale.Scale = math.clamp(math.min((size.X - 26) / 550, (size.Y - 52) / 374), 0.2, 1.16)
		scale:SetAttribute("ResponsiveScale", scale.Scale)
	end
	resize()
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	label(panel, "CHOOSE YOUR CITY", 0, 9, 550, 45, 31)
	local status = label(panel, "Choose each time you join", 8, 51, 534, 25, 15)
	status.TextColor3 = rgb(187, 210, 244)
	local pending = false
	local function choose(mode: string)
		if pending or not ui.Parent then
			return
		end
		pending = true
		status.Text = if mode == "Solo" then "Preparing your sandbox…" else "Joining city…"
		remote.get(remote.Names.RequestLobbyAction):FireServer("Play" .. mode)
		task.delay(if mode == "Solo" then 31 else 4, function()
			if ui.Parent and pending then
				pending = false
				status.Text = "Still waiting. Try again."
			end
		end)
	end
	local function card(mode: string, y: number, title: string, desc: string, asset: string, a: Color3, b: Color3)
		local btn = Instance.new("TextButton")
		btn.Name, btn.Text, btn.AutoButtonColor = mode, "", false
		btn.Size, btn.Position, btn.BackgroundColor3, btn.Parent =
			UDim2.fromOffset(510, 101), UDim2.fromOffset(20, y), white, panel
		edge(btn, 16)
		local grad = Instance.new("UIGradient")
		grad.Color, grad.Rotation, grad.Parent = ColorSequence.new(a, b), 18, btn
		local art = Instance.new("ImageLabel")
		art.Size, art.Position, art.BackgroundTransparency = UDim2.fromOffset(94, 94), UDim2.fromOffset(6, 2), 1
		art.Image, art.ScaleType, art.Rotation, art.Parent = asset, Enum.ScaleType.Fit, -7, btn
		local name = label(btn, title, 108, 15, 325, 35, 25)
		name.TextXAlignment, name.TextColor3 = Enum.TextXAlignment.Left, ink
		local sub = label(btn, desc, 109, 52, 395, 34, 16)
		sub.TextXAlignment, sub.TextColor3, sub.Font = Enum.TextXAlignment.Left, ink, Enum.Font.GothamBold
		local arrow = label(btn, "›", 446, 12, 48, 44, 39)
		arrow.TextColor3 = ink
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
		rgb(255, 225, 74),
		rgb(255, 130, 56)
	)
	local solo = card(
		"Solo",
		201,
		"SOLO SANDBOX",
		if game:GetService("RunService"):IsStudio()
			then "Studio preview  •  PvP off"
			else "A private city just for you",
		icons.CitySkyline,
		rgb(91, 243, 251),
		rgb(94, 162, 255)
	)
	local passive = Instance.new("TextButton")
	passive.Name, passive.Text, passive.TextColor3 = "Passive", "Play public with PvP off", white
	passive.Font, passive.TextSize, passive.BackgroundColor3 = Enum.Font.GothamBold, 18, rgb(53, 67, 106)
	passive.Size, passive.Position, passive.Parent = UDim2.fromOffset(510, 44), UDim2.fromOffset(20, 316), panel
	edge(passive, 12)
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
