--!strict
-- Ragdoll City Creator Lab — Local Roblox Studio Dock Plugin.
-- Tab 1: Interchangeable Fight Move Builder (Movement/Delivery/Vfx/Mocap blocks + 3D Viewport Preview + Luau Export).
-- Tab 2: Live Liquid-Glass HUD Tweaker (Transparency, Sheen Period, Rim Speed -> Workspace attributes + Luau Export).

if not plugin then return end

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local toolbar = plugin:CreateToolbar("Ragdoll City Lab")
local toggleBtn = toolbar:CreateButton(
	"CreatorLab",
	"Open Fight Move Builder & Liquid-Glass HUD Tweaker",
	"rbxassetid://105284789508853",
	"Creator Lab"
)
toggleBtn.ClickableWhenViewportHidden = true

local widgetInfo = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float, false, false, 360, 560, 310, 440)
local widget = plugin:CreateDockWidgetPluginGui("RagdollCityCreatorLab_v1", widgetInfo)
widget.Title = "Ragdoll City Creator Lab"

local BG = Color3.fromRGB(13, 18, 30)
local CARD = Color3.fromRGB(22, 30, 48)
local TEXT = Color3.fromRGB(242, 247, 255)
local MUTED = Color3.fromRGB(156, 174, 204)
local CYAN = Color3.fromRGB(56, 224, 255)
local PINK = Color3.fromRGB(255, 84, 142)
local GOLD = Color3.fromRGB(255, 196, 62)
local MINT = Color3.fromRGB(58, 232, 148)

local MOVEMENTS = { "UppercutHop", "SlamHop", "DashForward", "None" }
local DELIVERIES = { "ConeBurst", "VortexOrbit", "DelayedShockwave", "MultiHitFlurry" }
local VFX_PRESETS = { "Pillar", "Vortex", "Shockwave", "SlashFlurry", "RingBurst" }
local RAGDOLL_SPINS = { "Backflip", "Cartwheel", "Corkscrew", "WildTumble", "None" }
local COLOR_PAIRS = {
	{ Name = "Solar Gold", C1 = Color3.fromRGB(255, 212, 68), C2 = Color3.fromRGB(255, 148, 48) },
	{ Name = "Cyber Cyan", C1 = Color3.fromRGB(76, 232, 255), C2 = Color3.fromRGB(168, 128, 255) },
	{ Name = "Blaze Coral", C1 = Color3.fromRGB(255, 96, 52), C2 = Color3.fromRGB(255, 206, 72) },
	{ Name = "Phantom Violet", C1 = Color3.fromRGB(186, 112, 255), C2 = Color3.fromRGB(255, 216, 82) },
	{ Name = "Neon Rose", C1 = Color3.fromRGB(255, 84, 142), C2 = Color3.fromRGB(96, 224, 255) },
	{ Name = "Emerald Strike", C1 = Color3.fromRGB(58, 232, 148), C2 = Color3.fromRGB(186, 255, 118) },
}

local moveState = {
	Id = "DragonKick",
	Name = "Dragon Hurricane Kick",
	ShortName = "DRAGON",
	Hotkey = "9",
	KeyCodeName = "Nine",
	AnimId = "",
	MoveIdx = 3, -- DashForward
	DelivIdx = 1, -- ConeBurst
	VfxIdx = 5, -- RingBurst
	SpinIdx = 1, -- Backflip
	ColorIdx = 5, -- Neon Rose
	GroundRipple = true,
	ImpactFlash = true,
	DominoBowling = true,
	Damage = 32,
	Impulse = 90,
	Range = 14,
	Cooldown = 7.0,
	UnlockXp = 320,
	BuyCost = 600,
}

local glassState = {
	Transparency = 0.14,
	SheenPeriod = 4.6,
	RimSpeed = 28,
}

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p
end

local function stroke(p: Instance, col: Color3, t: number?)
	local s = Instance.new("UIStroke"); s.Color, s.Thickness, s.Transparency, s.Parent = col, t or 1.2, 0.3, p
end

local function makeLabel(parent: Instance, txt: string, size: number, bold: boolean, col: Color3, h: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.Text = UDim2.new(1, 0, 0, h), 1, txt
	l.Font, l.TextSize, l.TextColor3 = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium, size, col
	l.TextXAlignment, l.Parent = Enum.TextXAlignment.Left, parent
	return l
end

local function makeBtn(parent: Instance, txt: string, bg: Color3, fg: Color3, h: number, accent: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Size, b.BackgroundColor3, b.Text = UDim2.new(1, 0, 0, h), bg, txt
	b.Font, b.TextSize, b.TextColor3, b.BorderSizePixel = Enum.Font.GothamBold, 11, fg, 0
	corner(b, 7)
	if accent then stroke(b, accent, 1.2) end
	b.Parent = parent
	return b
end

local root = Instance.new("Frame")
root.Size, root.BackgroundColor3, root.BorderSizePixel, root.Parent = UDim2.fromScale(1, 1), BG, 0, widget

local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom, pad.Parent = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10), root

local tabBar = Instance.new("Frame")
tabBar.Size, tabBar.BackgroundTransparency, tabBar.Parent = UDim2.new(1, 0, 0, 30), 1, root
local tLay = Instance.new("UIGridLayout")
tLay.CellSize, tLay.CellPadding, tLay.Parent = UDim2.new(0.5, -4, 1, 0), UDim2.fromOffset(6, 0), tabBar
local tabMoveBtn = makeBtn(tabBar, "FIGHT MOVE BUILDER", CYAN, BG, 30, CYAN)
local tabGlassBtn = makeBtn(tabBar, "GLASS HUD TWEAKER", CARD, MUTED, 30, PINK)

local function makeScroll(name: string, visible: boolean): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name, s.Visible, s.BackgroundTransparency, s.BorderSizePixel = name, visible, 1, 0
	s.Position, s.Size = UDim2.fromOffset(0, 38), UDim2.new(1, 0, 1, -38)
	s.CanvasSize, s.AutomaticCanvasSize, s.ScrollBarThickness, s.Parent = UDim2.new(), Enum.AutomaticSize.Y, 5, root
	local lay = Instance.new("UIListLayout"); lay.Padding, lay.SortOrder, lay.Parent = UDim.new(0, 7), Enum.SortOrder.LayoutOrder, s
	return s
end

local moveScroll = makeScroll("MoveTab", true)
local glassScroll = makeScroll("GlassTab", false)

local function addInputRow(parent: Instance, label: string, initial: string, onChange: (string) -> ()): TextBox
	local row = Instance.new("Frame"); row.Size, row.BackgroundTransparency, row.Parent = UDim2.new(1, 0, 0, 26), 1, parent
	local l = makeLabel(row, label, 10, true, MUTED, 26); l.Size = UDim2.fromScale(0.36, 1)
	local box = Instance.new("TextBox")
	box.Size, box.Position = UDim2.fromScale(0.64, 1), UDim2.fromScale(0.36, 0)
	box.BackgroundColor3, box.TextColor3, box.Font, box.TextSize = CARD, TEXT, Enum.Font.GothamMedium, 11
	box.Text, box.ClearTextOnFocus, box.TextXAlignment, box.BorderSizePixel = initial, false, Enum.TextXAlignment.Left, 0
	corner(box, 6); stroke(box, CYAN, 1)
	local bp = Instance.new("UIPadding"); bp.PaddingLeft, bp.Parent = UDim.new(0, 6), box
	box.Parent = row
	box.FocusLost:Connect(function() onChange(box.Text) end)
	return box
end

local function addStepper(parent: Instance, label: string, getter: () -> number, step: number, lo: number, hi: number, fmt: string, setter: (number) -> ())
	local row = Instance.new("Frame"); row.Size, row.BackgroundTransparency, row.Parent = UDim2.new(1, 0, 0, 26), 1, parent
	local l = makeLabel(row, label, 10, true, MUTED, 26); l.Size = UDim2.fromScale(0.46, 1)
	local minus = makeBtn(row, "-", CARD, TEXT, 26, CYAN); minus.Size, minus.Position = UDim2.fromOffset(28, 26), UDim2.fromScale(0.46, 0)
	local val = makeLabel(row, string.format(fmt, getter()), 11, true, TEXT, 26)
	val.Size, val.Position, val.TextXAlignment = UDim2.fromScale(0.28, 1), UDim2.new(0.46, 32, 0, 0), Enum.TextXAlignment.Center
	local plus = makeBtn(row, "+", CARD, TEXT, 26, CYAN); plus.Size, plus.Position = UDim2.fromOffset(28, 26), UDim2.new(1, -28, 0, 0)
	local function apply(delta: number)
		local nv = math.clamp(math.floor((getter() + delta) * 100 + 0.5) / 100, lo, hi)
		setter(nv); val.Text = string.format(fmt, nv)
	end
	minus.Activated:Connect(function() apply(-step) end)
	plus.Activated:Connect(function() apply(step) end)
end

-- === TAB 1: FIGHT MOVE BUILDER ===
makeLabel(moveScroll, "IDENTITY & MOCAP CLIP", 10, true, CYAN, 16)
addInputRow(moveScroll, "Move Id", moveState.Id, function(v) if v ~= "" then moveState.Id = v end end)
addInputRow(moveScroll, "Display Name", moveState.Name, function(v) if v ~= "" then moveState.Name = v end end)
addInputRow(moveScroll, "Short / Key", moveState.ShortName .. "," .. moveState.Hotkey, function(v)
	local s, k = string.match(v, "^%s*([^,]+)%s*,%s*([^,]+)%s*$")
	if s and k then moveState.ShortName, moveState.Hotkey = s, k end
end)
addInputRow(moveScroll, "Mocap AnimId", moveState.AnimId, function(v) moveState.AnimId = v end)

makeLabel(moveScroll, "INTERCHANGEABLE BLOCKS (CLICK TO CYCLE)", 10, true, GOLD, 16)
local mvBtn = makeBtn(moveScroll, "Movement: " .. MOVEMENTS[moveState.MoveIdx], CARD, TEXT, 28, CYAN)
mvBtn.Activated:Connect(function()
	moveState.MoveIdx = (moveState.MoveIdx % #MOVEMENTS) + 1
	mvBtn.Text = "Movement: " .. MOVEMENTS[moveState.MoveIdx]
end)
local dlBtn = makeBtn(moveScroll, "Delivery: " .. DELIVERIES[moveState.DelivIdx], CARD, TEXT, 28, GOLD)
dlBtn.Activated:Connect(function()
	moveState.DelivIdx = (moveState.DelivIdx % #DELIVERIES) + 1
	dlBtn.Text = "Delivery: " .. DELIVERIES[moveState.DelivIdx]
end)
local vfxBtn = makeBtn(moveScroll, "VFX Preset: " .. VFX_PRESETS[moveState.VfxIdx], CARD, TEXT, 28, PINK)
vfxBtn.Activated:Connect(function()
	moveState.VfxIdx = (moveState.VfxIdx % #VFX_PRESETS) + 1
	vfxBtn.Text = "VFX Preset: " .. VFX_PRESETS[moveState.VfxIdx]
end)
local spinBtn = makeBtn(moveScroll, "Ragdoll Spin: " .. RAGDOLL_SPINS[moveState.SpinIdx], CARD, MINT, 28, MINT)
spinBtn.Activated:Connect(function()
	moveState.SpinIdx = (moveState.SpinIdx % #RAGDOLL_SPINS) + 1
	spinBtn.Text = "Ragdoll Spin: " .. RAGDOLL_SPINS[moveState.SpinIdx]
end)
local domBtn = makeBtn(moveScroll, "Domino Bowling: ON", CARD, GOLD, 26, GOLD)
domBtn.Activated:Connect(function()
	moveState.DominoBowling = not moveState.DominoBowling
	domBtn.Text = "Domino Bowling: " .. (if moveState.DominoBowling then "ON" else "OFF")
end)
local colBtn = makeBtn(moveScroll, "Palette: " .. COLOR_PAIRS[moveState.ColorIdx].Name, CARD, COLOR_PAIRS[moveState.ColorIdx].C1, 28, COLOR_PAIRS[moveState.ColorIdx].C1)
colBtn.Activated:Connect(function()
	moveState.ColorIdx = (moveState.ColorIdx % #COLOR_PAIRS) + 1
	local p = COLOR_PAIRS[moveState.ColorIdx]
	colBtn.Text, colBtn.TextColor3 = "Palette: " .. p.Name, p.C1
end)
local flagsRow = Instance.new("Frame"); flagsRow.Size, flagsRow.BackgroundTransparency, flagsRow.Parent = UDim2.new(1, 0, 0, 26), 1, moveScroll
local fLay = Instance.new("UIGridLayout"); fLay.CellSize, fLay.CellPadding, fLay.Parent = UDim2.new(0.5, -4, 1, 0), UDim2.fromOffset(6, 0), flagsRow
local ripBtn = makeBtn(flagsRow, "GroundRipple: ON", CARD, MINT, 26, MINT)
ripBtn.Activated:Connect(function()
	moveState.GroundRipple = not moveState.GroundRipple
	ripBtn.Text = "GroundRipple: " .. (if moveState.GroundRipple then "ON" else "OFF")
end)
local flsBtn = makeBtn(flagsRow, "ImpactFlash: ON", CARD, GOLD, 26, GOLD)
flsBtn.Activated:Connect(function()
	moveState.ImpactFlash = not moveState.ImpactFlash
	flsBtn.Text = "ImpactFlash: " .. (if moveState.ImpactFlash then "ON" else "OFF")
end)

makeLabel(moveScroll, "COMBAT TUNING", 10, true, CYAN, 16)
addStepper(moveScroll, "Damage", function() return moveState.Damage end, 4, 8, 120, "%.0f", function(v) moveState.Damage = v end)
addStepper(moveScroll, "Impulse", function() return moveState.Impulse end, 6, 30, 160, "%.0f", function(v) moveState.Impulse = v end)
addStepper(moveScroll, "Range (studs)", function() return moveState.Range end, 2, 6, 32, "%.0f", function(v) moveState.Range = v end)
addStepper(moveScroll, "Cooldown (s)", function() return moveState.Cooldown end, 0.5, 2, 20, "%.1f", function(v) moveState.Cooldown = v end)
addStepper(moveScroll, "Unlock XP", function() return moveState.UnlockXp end, 40, 0, 1000, "%.0f", function(v) moveState.UnlockXp = v end)
addStepper(moveScroll, "Buy Cash ($)", function() return moveState.BuyCost end, 50, 0, 5000, "$%.0f", function(v) moveState.BuyCost = v end)

local moveOut = Instance.new("TextBox")
moveOut.Size, moveOut.BackgroundColor3, moveOut.TextColor3 = UDim2.new(1, 0, 0, 130), Color3.fromRGB(9, 13, 22), MINT
moveOut.Font, moveOut.TextSize, moveOut.MultiLine, moveOut.TextWrapped = Enum.Font.Code, 10, true, true
moveOut.TextXAlignment, moveOut.TextYAlignment, moveOut.ClearTextOnFocus = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, false
moveOut.Text = "-- Click EXPORT LUAU RECIPE to generate FighterMoves.Catalog entry"
corner(moveOut, 7); stroke(moveOut, MINT, 1)

local function getPreviewOrigin(): (Vector3, Vector3)
	local sel = Selection:Get()[1]
	if sel then
		if sel:IsA("BasePart") then return sel.Position, sel.CFrame.LookVector end
		if sel:IsA("Model") then local cf = sel:GetPivot(); return cf.Position, cf.LookVector end
	end
	local cam = Workspace.CurrentCamera
	if cam then return cam.CFrame.Position + cam.CFrame.LookVector * 16, cam.CFrame.LookVector end
	return Vector3.new(0, 5, 0), Vector3.new(0, 0, -1)
end

local function previewVfxInViewport()
	local old = Workspace:FindFirstChild("_RagdollLabVfxPreview")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Archivable, folder.Parent = "_RagdollLabVfxPreview", false, Workspace
	local pos, dir = getPreviewOrigin()
	local pal = COLOR_PAIRS[moveState.ColorIdx]
	local preset = VFX_PRESETS[moveState.VfxIdx]
	local radius = moveState.Range

	local function mk(shape: Enum.PartType, sz: Vector3, cf: CFrame, col: Color3, tr: number): Part
		local p = Instance.new("Part")
		p.Shape, p.Size, p.CFrame, p.Color, p.Transparency = shape, sz, cf, col, tr
		p.Material, p.Anchored, p.CanCollide, p.CastShadow, p.Archivable, p.Parent = Enum.Material.Neon, true, false, false, false, folder
		return p
	end

	if moveState.GroundRipple then
		local r = mk(Enum.PartType.Cylinder, Vector3.new(0.22, 2, 2), CFrame.new(pos - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), pal.C2, 0.18)
		TweenService:Create(r, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.1, radius * 1.3, radius * 1.3), Transparency = 1 }):Play()
	end
	if preset == "Vortex" then
		for i = 1, 4 do
			local band = mk(Enum.PartType.Cylinder, Vector3.new(0.4, 4 + i * 2.4, 4 + i * 2.4), CFrame.new(pos + Vector3.new(0, i * 2 - 1, 0)) * CFrame.Angles(0, 0, math.rad(90)), if i % 2 == 0 then pal.C2 else pal.C1, 0.25)
			TweenService:Create(band, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.3, (4 + i * 2.4) * 1.6, (4 + i * 2.4) * 1.6), Transparency = 1 }):Play()
		end
	elseif preset == "Pillar" then
		local pil = mk(Enum.PartType.Cylinder, Vector3.new(2, 3.4, 3.4), CFrame.new(pos + dir * 2) * CFrame.Angles(0, 0, math.rad(90)), pal.C1, 0.14)
		TweenService:Create(pil, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(18, 6.4, 6.4), CFrame = CFrame.new(pos + dir * 2 + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1 }):Play()
	elseif preset == "SlashFlurry" then
		for i = 1, 5 do
			local pt = pos + dir * (2 + i * 1.8)
			local sl = mk(Enum.PartType.Block, Vector3.new(0.3, 0.5, 5), CFrame.lookAt(pt, pt + dir) * CFrame.Angles(0, 0, math.rad(i * 38)), if i == 5 then pal.C2 else pal.C1, 0.1)
			TweenService:Create(sl, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.1, 2.4, 9.5), Transparency = 1 }):Play()
		end
	else
		local ring = mk(Enum.PartType.Cylinder, Vector3.new(0.55, 3, 3), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), pal.C1, 0.12)
		TweenService:Create(ring, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, radius * 1.7, radius * 1.7), Transparency = 1 }):Play()
	end
	task.delay(1.8, function() if folder.Parent then folder:Destroy() end end)
end

local function formatColor(c: Color3): string
	return string.format("Color3.fromRGB(%d, %d, %d)", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function exportMoveLuau(): string
	local pal = COLOR_PAIRS[moveState.ColorIdx]
	local mv = MOVEMENTS[moveState.MoveIdx]
	local dl = DELIVERIES[moveState.DelivIdx]
	local vfx = VFX_PRESETS[moveState.VfxIdx]
	local spin = RAGDOLL_SPINS[moveState.SpinIdx]
	local fwd = if mv == "DashForward" then 40 elseif mv == "UppercutHop" then 16 elseif mv == "SlamHop" then 12 else 0
	local up = if mv == "UppercutHop" then 34 elseif mv == "SlamHop" then 24 else 0
	return string.format(
		'%s = {\n  Id = "%s", Name = "%s", ShortName = "%s", Hotkey = "%s", KeyCodeName = "%s",\n  UnlockXp = %d, BuyCost = %d, CooldownSec = %.1f, Range = %d, Damage = %d, Impulse = %d, XpReward = 20,\n  Color = %s, Description = "Custom combo move.",\n  Movement = { Kind = "%s", Forward = %d, Up = %d },\n  Delivery = { Kind = "%s", ForwardOffset = 4, MinDot = 0.15, UpBias = 0.72, RagdollSec = 3.4 },\n  Vfx = { Preset = "%s", PrimaryColor = %s, SecondaryColor = %s, GroundRipple = %s, ImpactFlash = %s },\n  Animation = { AnimationId = "%s", Speed = 1.1 },\n  RagdollControl = { Spin = "%s", SpinSpeed = 26, DominoBowling = %s, KoLaunchMult = 1.75 },\n},',
		moveState.Id, moveState.Id, moveState.Name, moveState.ShortName, moveState.Hotkey, moveState.KeyCodeName,
		moveState.UnlockXp, moveState.BuyCost, moveState.Cooldown, moveState.Range, moveState.Damage, moveState.Impulse,
		formatColor(pal.C1), mv, fwd, up, dl, vfx, formatColor(pal.C1), formatColor(pal.C2),
		tostring(moveState.GroundRipple), tostring(moveState.ImpactFlash), moveState.AnimId, spin, tostring(moveState.DominoBowling)
	)
end

local actRow = Instance.new("Frame"); actRow.Size, actRow.BackgroundTransparency, actRow.Parent = UDim2.new(1, 0, 0, 32), 1, moveScroll
local aLay = Instance.new("UIGridLayout"); aLay.CellSize, aLay.CellPadding, aLay.Parent = UDim2.new(0.5, -4, 1, 0), UDim2.fromOffset(6, 0), actRow
local prevBtn = makeBtn(actRow, "PREVIEW 3D VFX", CYAN, BG, 32, CYAN)
local expBtn = makeBtn(actRow, "EXPORT LUAU SPEC", MINT, BG, 32, MINT)
moveOut.Parent = moveScroll
prevBtn.Activated:Connect(previewVfxInViewport)
expBtn.Activated:Connect(function() moveOut.Text = exportMoveLuau() end)

-- === TAB 2: GLASS HUD TWEAKER ===
makeLabel(glassScroll, "LIQUID-GLASS LIVE PARAMETERS", 10, true, PINK, 16)
addStepper(glassScroll, "Glass Transparency", function() return glassState.Transparency end, 0.02, 0.04, 0.50, "%.2f", function(v) glassState.Transparency = v end)
addStepper(glassScroll, "Sheen Period (sec)", function() return glassState.SheenPeriod end, 0.4, 1.6, 8.0, "%.1f", function(v) glassState.SheenPeriod = v end)
addStepper(glassScroll, "Rim Spin (deg/s)", function() return glassState.RimSpeed end, 6, 0, 84, "%.0f", function(v) glassState.RimSpeed = v end)

local glassOut = Instance.new("TextBox")
glassOut.Size, glassOut.BackgroundColor3, glassOut.TextColor3 = UDim2.new(1, 0, 0, 96), Color3.fromRGB(9, 13, 22), CYAN
glassOut.Font, glassOut.TextSize, glassOut.MultiLine, glassOut.TextWrapped = Enum.Font.Code, 10, true, true
glassOut.TextXAlignment, glassOut.TextYAlignment, glassOut.ClearTextOnFocus = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, false
glassOut.Text = "-- Apply Live updates GlassFx immediately in Play mode."
corner(glassOut, 7); stroke(glassOut, PINK, 1)

local gActRow = Instance.new("Frame"); gActRow.Size, gActRow.BackgroundTransparency, gActRow.Parent = UDim2.new(1, 0, 0, 32), 1, glassScroll
local gaLay = Instance.new("UIGridLayout"); gaLay.CellSize, gaLay.CellPadding, gaLay.Parent = UDim2.new(0.5, -4, 1, 0), UDim2.fromOffset(6, 0), gActRow
local applyGlassBtn = makeBtn(gActRow, "APPLY LIVE", PINK, BG, 32, PINK)
local resetGlassBtn = makeBtn(gActRow, "RESET DEFAULTS", CARD, TEXT, 32, CYAN)
glassOut.Parent = glassScroll

applyGlassBtn.Activated:Connect(function()
	local rec = if not RunService:IsRunning() then ChangeHistoryService:TryBeginRecording("ApplyGlassHudTuning") else nil
	Workspace:SetAttribute("GlassTuning_Transparency", glassState.Transparency)
	Workspace:SetAttribute("GlassTuning_SheenPeriod", glassState.SheenPeriod)
	Workspace:SetAttribute("GlassTuning_RimSpeed", glassState.RimSpeed)
	if rec then ChangeHistoryService:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
	glassOut.Text = string.format("-- GlassFx Live Defaults:\nTransparency = %.2f,\nSheenPeriod = %.1f,\nRimSpeed = %.0f,", glassState.Transparency, glassState.SheenPeriod, glassState.RimSpeed)
end)

resetGlassBtn.Activated:Connect(function()
	Workspace:SetAttribute("GlassTuning_Transparency", nil)
	Workspace:SetAttribute("GlassTuning_SheenPeriod", nil)
	Workspace:SetAttribute("GlassTuning_RimSpeed", nil)
	glassOut.Text = "-- Cleared live Workspace GlassTuning_* overrides."
end)

local function selectTab(isMove: boolean)
	moveScroll.Visible, glassScroll.Visible = isMove, not isMove
	tabMoveBtn.BackgroundColor3, tabMoveBtn.TextColor3 = if isMove then CYAN else CARD, if isMove then BG else MUTED
	tabGlassBtn.BackgroundColor3, tabGlassBtn.TextColor3 = if not isMove then PINK else CARD, if not isMove then BG else MUTED
end
tabMoveBtn.Activated:Connect(function() selectTab(true) end)
tabGlassBtn.Activated:Connect(function() selectTab(false) end)

toggleBtn.Click:Connect(function()
	widget.Enabled = not widget.Enabled
	toggleBtn:SetActive(widget.Enabled)
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	toggleBtn:SetActive(widget.Enabled)
end)
