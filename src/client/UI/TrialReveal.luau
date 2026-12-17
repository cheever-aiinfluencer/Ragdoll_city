--!strict
-- A short receipt for a confirmed trial. It never picks the prize or captures input.
local shared = game.ReplicatedStorage.Shared
local art = require(shared.CustomAssetIds).Weapons
local catalog = require(shared.GameConfig).Toys.Catalog
local view = require(script.Parent.Parent.Physics.PresentationView)
local tween = game:GetService("TweenService")
local active: ScreenGui? = nil
return function(id: string, seconds: number)
	if active then
		active:Destroy()
	end
	local ui = Instance.new("ScreenGui")
	ui.Name, ui.ResetOnSpawn, ui.DisplayOrder = "TrialReveal", false, 78
	ui.Parent = game.Players.LocalPlayer.PlayerGui
	active = ui
	local panel = Instance.new("Frame")
	panel.Size, panel.Position, panel.BackgroundColor3 =
		UDim2.fromOffset(224, 108),
		UDim2.fromOffset(14, math.min(310, ui.AbsoluteSize.Y - 122)),
		Color3.fromRGB(22, 24, 62)
	panel.Parent = ui
	local small = ui.AbsoluteSize.Y < 460
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = if small then 0.72 else 1, panel
	if small then
		panel.Position = UDim2.fromOffset(146, 76)
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 15), panel
	local outline = Instance.new("UIStroke")
	outline.Thickness, outline.Color, outline.Parent = 3, Color3.fromRGB(255, 209, 51), panel
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency, frame.ClipsDescendants, frame.Parent = 1, true, panel
	frame.Size, frame.Position = UDim2.fromOffset(212, 68), UDim2.fromOffset(6, 3)
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency, strip.Size, strip.Parent = 1, UDim2.fromScale(1, 1), frame
	local highlight = Instance.new("Frame")
	highlight.Size, highlight.Position = UDim2.fromOffset(68, 68), UDim2.fromOffset(72, 0)
	highlight.BackgroundColor3, highlight.Parent = Color3.fromRGB(101, 68, 203), frame
	highlight.ZIndex = 1
	local highlightCorner = corner:Clone()
	highlightCorner.Parent = highlight
	local items = { "Crowbar", "Flamethrower", "MiniRocket", "TetherRope", "Balloon", "Pistol9mm", id, "BaseballBat" }
	for i, item in items do
		local pic = Instance.new("ImageLabel")
		pic.Size, pic.Position = UDim2.fromOffset(66, 66), UDim2.fromOffset(73 + (i - 1) * 72, 1)
		pic.ScaleType, pic.BackgroundTransparency, pic.Image = Enum.ScaleType.Fit, 1, art[item] or ""
		pic.ZIndex = 3
		pic.ImageTransparency, pic.Parent = if i == 7 then 0 else 0.36, strip
		if pic.Image == "" then
			local fallback = Instance.new("TextLabel")
			fallback.Size, fallback.BackgroundTransparency = UDim2.fromScale(1, 1), 1
			fallback.Text, fallback.TextWrapped, fallback.Font = catalog[item].Name, true, Enum.Font.GothamBlack
			fallback.TextColor3, fallback.TextSize, fallback.ZIndex = Color3.new(1, 1, 1), 13, 4
			fallback.Parent = pic
		end
	end
	local title = Instance.new("TextLabel")
	title.Size, title.Position, title.BackgroundTransparency = UDim2.fromOffset(216, 32), UDim2.fromOffset(4, 72), 1
	title.Font, title.TextColor3, title.TextSize = Enum.Font.GothamBlack, Color3.fromRGB(255, 224, 82), 16
	title.Text, title.Parent = "FREE TRIAL", panel
	local marker = Instance.new("TextLabel")
	marker.Text, marker.TextColor3, marker.Font = "▼", outline.Color, Enum.Font.GothamBlack
	marker.TextSize, marker.BackgroundTransparency, marker.ZIndex = 18, 1, 5
	marker.Size, marker.Position, marker.Parent = UDim2.fromOffset(24, 20), UDim2.fromOffset(100, -7), panel
	local finish = UDim2.fromOffset(-432, 0)
	local duration = if view.allowMotion(true) then 0.78 else 0
	tween
		:Create(strip, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = finish })
		:Play()
	task.delay(duration, function()
		if ui.Parent then
			highlight.BackgroundColor3 = Color3.fromRGB(19, 151, 128)
			title.Text = catalog[id].Name .. "  •  " .. math.ceil(seconds) .. "s"
		end
	end)
	game:GetService("Debris"):AddItem(ui, 2.6)
end
