--!strict
-- Phase B: Builds 6 public Street HQ pads with customizable themes, 6 decor slots, car turntable & named sidekick.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10) :: ModuleScript)

local HqPadBuilder = {}

-- 6 decor slot offsets relative to HQ center (pad is 20x16, top at Y = SidewalkTop + 0.35 = 0.95)
local SLOT_OFFSETS: { Vector3 } = {
	Vector3.new(-5.5, 0, -2.5),
	Vector3.new(5.5, 0, -2.5),
	Vector3.new(-5.5, 0, 3.2),
	Vector3.new(5.5, 0, 3.2),
	Vector3.new(0, 0, -4.5),
	Vector3.new(0, 0, 4.8),
}

local function hexColor(hex: string, fallback: Color3): Color3
	local ok, col = pcall(Color3.fromHex, hex)
	return if ok and typeof(col) == "Color3" then col else fallback
end

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Color, p.Material = color, mat
	p.Anchored, p.CanCollide = true, if collide ~= nil then collide else true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addSign(part: BasePart, text: string, accent: Color3, face: Enum.NormalId?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 48
	gui.LightInfluence = 0
	gui.MaxDistance = 170
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = accent, 3, bg
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.Position = UDim2.fromScale(0.94, 0.84), UDim2.fromScale(0.03, 0.08)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.35)
	lbl.Text = text
	lbl.Parent = bg
	gui.Parent = part
end

local function buildSidekick(decor: Folder, baseCf: CFrame, data: Types.HqPlotData, accent: Color3)
	local skColor = hexColor(data.SidekickColorHex, accent)
	local skCf = baseCf * CFrame.new(-7.6, 0, -5.8)
	local m = Instance.new("Model")
	m.Name = "HqSidekick"
	makePart(m, "Base", Vector3.new(2.2, 0.3, 2.2), skCf * CFrame.new(0, 0.15, 0), Color3.fromRGB(28, 34, 44), Enum.Material.Metal)
	makePart(m, "Legs", Vector3.new(1.2, 1.8, 0.8), skCf * CFrame.new(0, 1.2, 0), Color3.fromRGB(40, 48, 60), Enum.Material.SmoothPlastic)
	local torso = makePart(m, "Torso", Vector3.new(1.6, 1.8, 0.9), skCf * CFrame.new(0, 3.0, 0), skColor, Enum.Material.SmoothPlastic)
	local head = makePart(m, "Head", Vector3.new(1.1, 1.1, 1.1), skCf * CFrame.new(0, 4.5, 0), Color3.fromRGB(238, 212, 186), Enum.Material.SmoothPlastic)
	makePart(m, "Visor", Vector3.new(0.9, 0.28, 0.25), skCf * CFrame.new(0, 4.6, -0.52), accent, Enum.Material.Neon, false)
	m.PrimaryPart = torso

	local bb = Instance.new("BillboardGui")
	bb.Size, bb.StudsOffset, bb.MaxDistance = UDim2.fromOffset(170, 38), Vector3.new(0, 1.6, 0), 65
	bb.AlwaysOnTop = false
	bb.Parent = head
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	lbl.Font, lbl.TextSize = Enum.Font.GothamBlack, 13
	lbl.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.35)
	lbl.TextStrokeTransparency = 0.2
	lbl.Text = string.format("%s [%s]", data.SidekickName, string.upper(data.SidekickArchetype))
	lbl.Parent = bb
	m.Parent = decor
end

local function buildDecorItem(decor: Folder, item: Types.HqPlacedItem, padCf: CFrame, accent: Color3, vehicleStyle: Types.VehicleStyleData, trophyCount: number, signText: string)
	local off = SLOT_OFFSETS[math.clamp(item.SlotIndex, 1, #SLOT_OFFSETS)]
	local cf = padCf * CFrame.new(off) * CFrame.Angles(0, math.rad(item.YawDeg), 0)

	if item.ItemId == "CarTurntable" then
		local disc = makePart(decor, "CarTurntableDisc", Vector3.new(0.32, 7.6, 7.6), cf * CFrame.new(0, 0.16, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(32, 38, 48), Enum.Material.Metal)
		disc.Shape = Enum.PartType.Cylinder
		local glow = makePart(decor, "TurntableGlow", Vector3.new(0.18, 7.9, 7.9), cf * CFrame.new(0, 0.09, 0) * CFrame.Angles(0, 0, math.rad(90)), hexColor(vehicleStyle.UnderglowHex, accent), Enum.Material.Neon, false)
		glow.Shape = Enum.PartType.Cylinder
		-- Showcase miniature hero silhouette styled in owner's saved paint & plate
		local bodyCol = hexColor(vehicleStyle.PrimaryHex, accent)
		local trimCol = hexColor(vehicleStyle.AccentHex, Color3.fromRGB(246, 192, 66))
		makePart(decor, "ShowCarBody", Vector3.new(3.4, 1.1, 6.2), cf * CFrame.new(0, 1.05, 0), bodyCol, Enum.Material.SmoothPlastic)
		makePart(decor, "ShowCarCabin", Vector3.new(2.8, 0.9, 3.0), cf * CFrame.new(0, 1.95, 0.3), Color3.fromRGB(24, 30, 40), Enum.Material.Glass)
		local plate = makePart(decor, "ShowCarPlate", Vector3.new(1.6, 0.45, 0.12), cf * CFrame.new(0, 0.95, -3.14), trimCol, Enum.Material.Metal, false)
		addSign(plate, vehicleStyle.PlateText, trimCol, Enum.NormalId.Front)
	elseif item.ItemId == "TrophyCase" then
		makePart(decor, "TrophyPedestal", Vector3.new(4.2, 1.4, 1.8), cf * CFrame.new(0, 0.7, 0), Color3.fromRGB(26, 32, 42), Enum.Material.Metal)
		makePart(decor, "TrophyGlass", Vector3.new(4.0, 2.4, 1.6), cf * CFrame.new(0, 2.6, 0), Color3.fromRGB(165, 225, 245), Enum.Material.Glass, false).Transparency = 0.6
		local cups = math.clamp(trophyCount, 1, 5)
		for i = 1, cups do
			local cx = -1.4 + (i - 1) * 0.7
			makePart(decor, "TrophyCup_" .. i, Vector3.new(0.45, 0.85, 0.45), cf * CFrame.new(cx, 1.85, 0), Color3.fromRGB(246, 194, 66), Enum.Material.Neon, false)
		end
	elseif item.ItemId == "PunchingBag" then
		makePart(decor, "BagStand", Vector3.new(0.4, 6.2, 0.4), cf * CFrame.new(-1.1, 3.1, 0), Color3.fromRGB(48, 54, 64), Enum.Material.Metal)
		makePart(decor, "BagArm", Vector3.new(1.6, 0.35, 0.35), cf * CFrame.new(-0.3, 6.0, 0), Color3.fromRGB(48, 54, 64), Enum.Material.Metal)
		local bag = makePart(decor, "HqHeavyBag", Vector3.new(1.5, 3.4, 1.5), cf * CFrame.new(0.4, 3.6, 0), Color3.fromRGB(218, 66, 78), Enum.Material.Fabric)
		bag:SetAttribute("Destructible", false)
	elseif item.ItemId == "NeonArch" then
		makePart(decor, "ArchLeft", Vector3.new(0.55, 6.4, 0.55), cf * CFrame.new(-3.2, 3.2, 0), accent, Enum.Material.Neon, false)
		makePart(decor, "ArchRight", Vector3.new(0.55, 6.4, 0.55), cf * CFrame.new(3.2, 3.2, 0), accent, Enum.Material.Neon, false)
		makePart(decor, "ArchTop", Vector3.new(7.0, 0.65, 0.65), cf * CFrame.new(0, 6.4, 0), accent, Enum.Material.Neon, false)
	elseif item.ItemId == "Boombox" then
		makePart(decor, "BoomboxBody", Vector3.new(3.6, 1.8, 1.4), cf * CFrame.new(0, 0.9, 0), Color3.fromRGB(28, 34, 44), Enum.Material.Metal)
		for _, sx in { -1.1, 1.1 } do
			local sp = makePart(decor, "Speaker_" .. sx, Vector3.new(0.2, 1.1, 1.1), cf * CFrame.new(sx, 0.9, -0.72) * CFrame.Angles(0, math.rad(90), 0), accent, Enum.Material.Neon, false)
			sp.Shape = Enum.PartType.Cylinder
		end
	elseif item.ItemId == "StuntCannon" then
		makePart(decor, "CannonBase", Vector3.new(2.8, 1.2, 2.8), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(40, 46, 56), Enum.Material.Metal)
		local barrel = makePart(decor, "CannonBarrel", Vector3.new(5.2, 1.6, 1.6), cf * CFrame.new(0, 2.1, -0.4) * CFrame.Angles(0, math.rad(90), math.rad(28)), accent, Enum.Material.Metal)
		barrel.Shape = Enum.PartType.Cylinder
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = "Launch!", "HQ Stunt Cannon", 10, false
		prompt.Parent = barrel
		prompt.Triggered:Connect(function(plr: Player)
			local hrp = if plr.Character then plr.Character:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				hrp.AssemblyLinearVelocity = (cf.LookVector * -75) + Vector3.new(0, 68, 0)
			end
		end)
	elseif item.ItemId == "VaultDisplay" then
		makePart(decor, "VaultPedestal", Vector3.new(3.6, 0.6, 2.6), cf * CFrame.new(0, 0.3, 0), Color3.fromRGB(28, 34, 44), Enum.Material.Metal)
		for row = 0, 2 do
			for col = -1, 1 do
				makePart(decor, "GoldBar", Vector3.new(0.95, 0.42, 0.55), cf * CFrame.new(col * 1.05, 0.82 + row * 0.44, 0), Color3.fromRGB(246, 198, 54), Enum.Material.Metal)
			end
		end
	elseif item.ItemId == "HologramSign" then
		makePart(decor, "HoloEmitter", Vector3.new(2.2, 0.5, 2.2), cf * CFrame.new(0, 0.25, 0), Color3.fromRGB(26, 34, 44), Enum.Material.Metal)
		local beam = makePart(decor, "HoloBeam", Vector3.new(0.4, 16, 0.4), cf * CFrame.new(0, 8.2, 0), accent, Enum.Material.Neon, false)
		beam.Transparency = 0.58
		local holo = makePart(decor, "HoloBanner", Vector3.new(9.5, 2.4, 0.25), cf * CFrame.new(0, 12.5, 0), accent, Enum.Material.Neon, false)
		holo.Transparency = 0.35
		addSign(holo, signText, accent, Enum.NormalId.Front)
		addSign(holo, signText, accent, Enum.NormalId.Back)
	end
end

function HqPadBuilder.BuildAll(onPrompt: (Player, number) -> ()): { Model }
	local old = workspace:FindFirstChild("StreetHQs")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "StreetHQs", workspace

	local models: { Model } = {}
	for idx, padDef in WorldAnchors.HqPads do
		local model = Instance.new("Model")
		model.Name = "HqPlot_" .. tostring(idx)
		model:SetAttribute("PlotIndex", idx)

		local baseCf = CFrame.new(padDef.Pos.X, WorldAnchors.Y.SidewalkTop + 0.35, padDef.Pos.Z) * CFrame.Angles(0, math.rad(padDef.YawDeg), 0)
		local slab = makePart(model, "PadFloor", Vector3.new(20, 0.7, 16), baseCf * CFrame.new(0, -0.15, 0), Color3.fromRGB(28, 34, 45), Enum.Material.Metal)
		model.PrimaryPart = slab

		local borderColor = Color3.fromRGB(34, 232, 210)
		makePart(model, "TrimN", Vector3.new(20.4, 0.24, 0.35), baseCf * CFrame.new(0, 0.24, -8.0), borderColor, Enum.Material.Neon, false)
		makePart(model, "TrimS", Vector3.new(20.4, 0.24, 0.35), baseCf * CFrame.new(0, 0.24, 8.0), borderColor, Enum.Material.Neon, false)
		makePart(model, "TrimW", Vector3.new(0.35, 0.24, 16.4), baseCf * CFrame.new(-10.0, 0.24, 0), borderColor, Enum.Material.Neon, false)
		makePart(model, "TrimE", Vector3.new(0.35, 0.24, 16.4), baseCf * CFrame.new(10.0, 0.24, 0), borderColor, Enum.Material.Neon, false)

		local signPost = makePart(model, "BackWall", Vector3.new(18, 4.4, 0.8), baseCf * CFrame.new(0, 2.4, 7.6), Color3.fromRGB(24, 30, 39), Enum.Material.Metal)
		addSign(signPost, "OPEN STREET HQ #" .. tostring(idx) .. " — CLAIM FREE!", borderColor, Enum.NormalId.Front)

		local kiosk = makePart(model, "HqKiosk", Vector3.new(1.8, 3.6, 1.4), baseCf * CFrame.new(8.2, 2.0, -6.2), Color3.fromRGB(26, 32, 42), Enum.Material.Metal)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "HqPrompt"
		prompt.ActionText = "Claim / Customize HQ"
		prompt.ObjectText = "Street HQ #" .. tostring(idx)
		prompt.HoldDuration = 0.25
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = kiosk
		prompt.Triggered:Connect(function(player: Player)
			onPrompt(player, idx)
		end)

		local decor = Instance.new("Folder")
		decor.Name, decor.Parent = "Decor", model
		model.Parent = folder
		models[idx] = model
	end
	return models
end

function HqPadBuilder.ApplyOwnerState(
	model: Model,
	ownerName: string?,
	rank: number,
	data: Types.HqPlotData?,
	vehicleStyle: Types.VehicleStyleData?,
	trophyCount: number
)
	local slab = model:FindFirstChild("PadFloor")
	local backWall = model:FindFirstChild("BackWall")
	local decor = model:FindFirstChild("Decor")
	local kiosk = model:FindFirstChild("HqKiosk")
	local prompt = if kiosk then kiosk:FindFirstChildOfClass("ProximityPrompt") else nil
	if not (slab and slab:IsA("BasePart") and backWall and backWall:IsA("BasePart") and decor and decor:IsA("Folder")) then return end

	decor:ClearAllChildren()
	for _, oldGui in backWall:GetChildren() do
		if oldGui:IsA("SurfaceGui") then oldGui:Destroy() end
	end

	local plotIdx = tonumber(model:GetAttribute("PlotIndex")) or 1
	if not ownerName or not data then
		local openCol = Color3.fromRGB(34, 232, 210)
		slab.Color = Color3.fromRGB(28, 34, 45)
		for _, tName in { "TrimN", "TrimS", "TrimW", "TrimE" } do
			local p = model:FindFirstChild(tName)
			if p and p:IsA("BasePart") then p.Color = openCol end
		end
		addSign(backWall, "OPEN STREET HQ #" .. tostring(plotIdx) .. " — CLAIM FREE!", openCol, Enum.NormalId.Front)
		if prompt then
			prompt.ActionText = "Claim Free Street HQ"
			prompt.ObjectText = "Street HQ #" .. tostring(plotIdx)
		end
		return
	end

	local themes = GameConfig.Retention.HqThemes.Catalog :: { [string]: any }
	local theme = themes[data.ThemeId] or themes.NeonStreet
	local accent = hexColor(data.AccentHex, hexColor(theme.AccentHex, Color3.fromRGB(34, 232, 210)))
	slab.Color = hexColor(theme.BaseHex, Color3.fromRGB(28, 34, 45))
	for _, tName in { "TrimN", "TrimS", "TrimW", "TrimE" } do
		local p = model:FindFirstChild(tName)
		if p and p:IsA("BasePart") then p.Color = accent end
	end
	local titleLine = string.format("%s  •  %s [LV.%d]", string.upper(data.SignText), string.upper(ownerName), rank)
	addSign(backWall, titleLine, accent, Enum.NormalId.Front)
	if prompt then
		prompt.ActionText = "Customize HQ [H]"
		prompt.ObjectText = ownerName .. "'s Street HQ"
	end

	local padTopCf = slab.CFrame * CFrame.new(0, 0.35, 0)
	local vStyle: Types.VehicleStyleData = vehicleStyle or { PrimaryHex = data.AccentHex, AccentHex = "F6C042", UnderglowHex = data.AccentHex, PlateText = "RAGDOLL" }
	buildSidekick(decor, padTopCf, data, accent)
	for _, item in data.PlacedItems do
		buildDecorItem(decor, item, padTopCf, accent, vStyle, trophyCount, data.SignText)
	end
end

return HqPadBuilder
