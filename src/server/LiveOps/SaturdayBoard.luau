--!strict
-- A window for optional creator events. No automatic event or promised update.
local Assets = require(game.ReplicatedStorage.Shared.CustomAssetIds)
local Board = {}
local week = 7 * 86400
local start = (2 * 24 + 18) * 3600 -- Unix epoch was Thursday. Saturday 18:00 UTC.
function Board.window(now: number): (boolean, number)
	local age = (now - start) % week
	local open = age < 3600
	return open, if open then 3600 - age else week - age
end
local function mount(panel: BasePart): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.CanvasSize = "SaturdayWindow", Enum.NormalId.Front, Vector2.new(960, 242)
	gui.LightInfluence, gui.MaxDistance = 0, 185
	for _, old in panel:GetChildren() do
		if old:IsA("SurfaceGui") then
			old.Enabled = false
		end
	end
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel, bg.Parent =
		UDim2.fromScale(1, 1), Color3.fromHex("17183B"), 0, gui
	local wash = Instance.new("UIGradient")
	wash.Color, wash.Parent = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("4055CF")), bg
	local function label(x: number, y: number, w: number, h: number, text: string, color: Color3)
		local l = Instance.new("TextLabel")
		l.Position, l.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		l.Font, l.TextScaled, l.Text = Enum.Font.GothamBlack, true, text
		l.BackgroundTransparency, l.TextColor3, l.Parent = 1, color, bg
		return l
	end
	label(28, 20, 640, 55, "SATURDAY EVENT WINDOW", Color3.fromHex("56F9FF"))
	local timer = label(30, 85, 630, 129, "", Color3.fromHex("FFF5CE"))
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency, icon.Image, icon.ImageColor3 =
		1, Assets.HudIcons.SpawnRagdoll, Color3.fromHex("050418")
	icon.Size, icon.Position, icon.Rotation, icon.Parent =
		UDim2.fromOffset(212, 212), UDim2.fromOffset(707, 15), -12, bg
	label(724, 88, 179, 90, "???", Color3.fromHex("FFE949"))
	gui.Parent = panel
	return timer
end
function Board.start()
	task.spawn(function()
		local timer: TextLabel? = nil
		while true do
			local town = workspace:FindFirstChild("CityBlock")
			local arcade = town and town:FindFirstChild("NeonArcade", true)
			local panel = arcade and arcade:FindFirstChild("BillboardPanel")
			if panel and panel:IsA("BasePart") then
				if not timer or not timer:IsDescendantOf(panel) then
					timer = mount(panel)
				end
				local open, remaining = Board.window(os.time())
				local mins = math.ceil(remaining / 60)
				timer.Text = if open
					then "WINDOW OPEN"
					else string.format("%dh %02dm", math.floor(mins / 60), mins % 60)
			end
			task.wait(5)
		end
	end)
end
return Board
