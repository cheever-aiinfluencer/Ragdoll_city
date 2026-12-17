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
		UDim2.fromOffset(224, 108), UDim2.fromOffset(14, math.min(310,ui.AbsoluteSize.Y-122)), Color3.fromRGB(22, 24, 62)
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
	local items = { "Crowbar", "FlameThrower", "MiniRocket", "TetherRope", "Balloon", "Pistol9mm", id, "BaseballBat" }
	for i, item in items do
		local pic = Instance.new("ImageLabel")
		pic.Size, pic.Position = UDim2.fromOffset(66, 66), UDim2.fromOffset(73 + (i - 1) * 72, 1)
		pic.ScaleType, pic.BackgroundTransparency, pic.Image = Enum.ScaleType.Fit, 1, art[item] or ""
		pic.ImageTransparency, pic.Parent = if item == id then 0 else 0.36, strip
	end
	local title = Instance.new("TextLabel")
	title.Size, title.Position, title.BackgroundTransparency = UDim2.fromOffset(216, 32), UDim2.fromOffset(4, 72), 1
	title.Font, title.TextColor3, title.TextSize = Enum.Font.GothamBlack, Color3.fromRGB(255, 224, 82), 16
	title.Text, title.Parent = "FREE TRIAL", panel
	local finish = UDim2.fromOffset(-432, 0)
	local duration = if view.allowMotion(true) then 0.78 else 0
	tween
		:Create(strip, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = finish })
		:Play()
	task.delay(duration, function()
		if ui.Parent then
			title.Text = catalog[id].Name .. "  •  " .. math.ceil(seconds) .. "s"
		end
	end)
	game:GetService("Debris"):AddItem(ui, 2.6)
end
