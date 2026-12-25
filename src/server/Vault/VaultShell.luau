--!strict
-- Builds the Hero 8-Lock Octagonal Containment Vault Door on the Bio-Lab Control Deck
-- and the Clean High-Tech Underground Apex Test Chamber (with automatic procedural fallback).

local v, cf = Vector3.new, CFrame.new
local BioLabAssetPlacer = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("BioLabAssetPlacer"))

local graphite, steel = Color3.fromHex("272C2E"), Color3.fromHex("5C6567")
local shellWhite, mint, warning = Color3.fromHex("CBD2D5"), Color3.fromHex("22E8D2"), Color3.fromHex("FFB033")

local function panel(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, neon: boolean?, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf(pos), color
	p.Anchored, p.CanCollide, p.CastShadow = true, not neon, not neon
	p.Material = if neon then Enum.Material.Neon else (mat or Enum.Material.Metal)
	p.Parent = parent
	return p
end

local function sign(part: Part, text: string, tint: Color3, face: Enum.NormalId?)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = face or Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60, 0
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel, bg.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(16, 22, 26), 0, gui
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = tint, 3, bg
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency, label.TextScaled = UDim2.fromScale(0.94, 0.80), 1, true
	label.Position, label.Font = UDim2.fromScale(0.03, 0.10), Enum.Font.GothamBlack
	label.Text, label.TextColor3, label.Parent = text, tint, bg
	gui.Parent = part
end

local function prompt(part: Part, key: string, title: string, action: string, range: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ObjectText, p.ActionText = key, title, action
	p.MaxActivationDistance, p.HoldDuration, p.RequiresLineOfSight = range, 0.42, false
	p.Parent = part
	return p
end

local function faceDir(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir)
end

local function buildDeckVaultDoor(vault: Folder, hasKit: boolean): ProximityPrompt
	if hasKit then
		-- Hero 16x16 8-Lock Octagonal Vault Door flush on the Control Deck Back Wall (Y=10.6..26.6, Z=-83.9)
		BioLabAssetPlacer.BuildOctagonalVaultDoor(vault, faceDir(v(0, 10.6, -83.9), Vector3.zAxis), "LabOctagonalVaultDoor")
		local triggerHost = panel(vault, "VaultEntryTrigger", v(6, 6, 1), v(0, 14.5, -81.5), graphite, true)
		triggerHost.Transparency = 1
		local title = panel(vault, "Sign", v(11.6, 1.45, 0.36), v(0, 25.1, -81.2), graphite)
		sign(title, "CONTAINMENT VAULT  //  8 MUTATIONS", mint, Enum.NormalId.Back)
		local glow = Instance.new("PointLight")
		glow.Color, glow.Brightness, glow.Range, glow.Shadows, glow.Parent = mint, 0.42, 16, false, triggerHost
		return prompt(triggerHost, "UnlockVault", "Containment Vault", "Scan Codex", 9)
	end

	-- Procedural fallback when CustomAssets/BioLab is absent
	local door = panel(vault, "Bulkhead", v(14, 10, 0.55), v(0, 15.6, -83.6), graphite)
	for _, side in { -1, 1 } do
		panel(vault, "Leaf", v(6, 9, 0.4), v(side * 3.15, 15.6, -83.15), steel)
		panel(vault, "LockStrip", v(0.25, 8, 0.2), v(side * 0.45, 15.6, -82.8), warning, true)
		for i = 0, 5 do
			panel(vault, "Lock", v(1.5, 0.55, 0.45), v(side * 5.5, 12.4 + i * 1.25, -82.8), graphite)
		end
	end
	local title = panel(vault, "Sign", v(18, 3, 0.75), v(0, 21.5, -83.4), graphite)
	sign(title, "CONTAINMENT VAULT ???\nUNLOCKS AT 8 MUTATIONS", warning)
	return prompt(door, "UnlockVault", "Containment Vault", "Scan Codex", 6)
end

local function buildKitApexChamber(vault: Folder, center: Vector3)
	-- Modular 8x8 Clean High-Tech floor tiles across 56x56 arena (skipping 16x16 center GravityPlate cutout)
	local xs = { -24, -16, -8, 0, 8, 16, 24 }
	local zs = { -24, -16, -8, 0, 8, 16, 24 }
	for zi, dz in zs do
		for xi, dx in xs do
			if math.abs(dx) <= 4 and math.abs(dz) <= 4 then
				continue
			end
			local tile = "SM_Floor_Light"
			local yaw = ((xi + zi) % 4) * 90
			if math.abs(dx) == 8 and math.abs(dz) <= 16 then
				tile = "SM_Floor_Strip"
				yaw = if dx > 0 then 0 else 180
			elseif math.abs(dz) == 16 and math.abs(dx) <= 16 then
				tile = "SM_Floor_Band"
				yaw = if dz < 0 then 0 else 180
			elseif math.abs(dx) == 24 or math.abs(dz) == 24 then
				tile = "SM_Floor_Dark"
				yaw = 0
			end
			BioLabAssetPlacer.Place(tile, cf(center + v(dx, 0, dz)) * CFrame.Angles(0, math.rad(yaw), 0), vault, {
				Name = string.format("VaultTile_%d_%d", xi, zi),
				AlignMode = "Top",
				CastShadow = false,
			})
		end
	end

	-- North bulkhead (Z=-27.5, facing South +Z): Hero Octagonal Vault Door + flanking TubeBays
	BioLabAssetPlacer.BuildOctagonalVaultDoor(vault, faceDir(center + v(0, 0, -27.5), Vector3.zAxis), "ApexOctagonalVault")
	for _, sx in { -12, 12 } do
		BioLabAssetPlacer.PlaceTubeBay(faceDir(center + v(sx, 0, -27.5), Vector3.zAxis), vault, "VaultNorthTubeBay_" .. sx, true)
	end
	for _, sx in { -20, 20 } do
		BioLabAssetPlacer.Place("SM_Wall_DarkPanel", faceDir(center + v(sx, 0, -27.5), Vector3.zAxis), vault, { Name = "VaultNorthWing_" .. sx, BackAlign = true })
	end

	-- South exit wall (Z=+27.5, facing North -Z): Sci-fi Airlock Chamber Door + wall panels
	BioLabAssetPlacer.Place("SM_Wall_ChamberDoor", faceDir(center + v(0, 0, 27.5), -Vector3.zAxis), vault, { Name = "VaultExitAirlock", BackAlign = true })
	for _, sx in { -8, 8 } do
		BioLabAssetPlacer.Place("SM_Wall_Plain", faceDir(center + v(sx, 0, 27.5), -Vector3.zAxis), vault, { Name = "VaultSouthPlain_" .. sx, BackAlign = true })
	end
	for _, sx in { -16, 16 } do
		BioLabAssetPlacer.Place("SM_Wall_DarkPanel", faceDir(center + v(sx, 0, 27.5), -Vector3.zAxis), vault, { Name = "VaultSouthDark_" .. sx, BackAlign = true })
	end

	-- East & West side walls (X=±26.8): alternating TubeBays, PipePanels & DarkPanels
	local sideLayout = {
		{ dz = -16, asset = "SM_Wall_PipePanel" },
		{ dz = -8, asset = "TubeBay" },
		{ dz = 0, asset = "SM_Wall_DarkPanel" },
		{ dz = 8, asset = "TubeBay" },
		{ dz = 16, asset = "SM_Wall_Plain" },
	}
	for _, side in { -1, 1 } do
		local dir = if side < 0 then Vector3.xAxis else -Vector3.xAxis
		for i, slot in sideLayout do
			local pos = center + v(side * 26.8, 0, slot.dz)
			if slot.asset == "TubeBay" then
				BioLabAssetPlacer.PlaceTubeBay(faceDir(pos, dir), vault, string.format("VaultSideTube_%d_%d", side, i), true)
			else
				BioLabAssetPlacer.Place(slot.asset, faceDir(pos, dir), vault, { Name = string.format("VaultSide_%d_%d", side, i), BackAlign = true })
			end
		end
	end

	-- 4 Corner Armored Bio-Vats + 2 Flank ConsoleBenches (all safely outside 18-stud GravityPlate launch radius)
	for i, c in { { -20.5, -20.5 }, { 20.5, -20.5 }, { -20.5, 20.5 }, { 20.5, 20.5 } } do
		local vatPos = center + v(c[1], 0, c[2])
		local vat = BioLabAssetPlacer.Place("SM_ArmoredVat", CFrame.lookAt(vatPos, center), vault, { Name = "VaultArmoredVat_" .. i })
		if vat and vat.PrimaryPart then
			local pl = Instance.new("PointLight")
			pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = mint, 1.0, 20, false, vat.PrimaryPart
		end
		local crateOff = v(if c[1] < 0 then 4.2 else -4.2, 0, if c[2] < 0 then 0.5 else -0.5)
		BioLabAssetPlacer.Place("SM_BiohazardCrate", cf(vatPos + crateOff) * CFrame.Angles(0, math.rad(i * 25), 0), vault, { Name = "VaultCrate_" .. i })
	end
	for _, side in { -1, 1 } do
		local dir = if side < 0 then Vector3.xAxis else -Vector3.xAxis
		BioLabAssetPlacer.Place("SM_ConsoleBench", faceDir(center + v(side * 22.2, 0, 0), dir), vault, { Name = "VaultConsole_" .. side })
	end

	-- Overhead Octagonal Ceiling Light Ring + Main Vent at Y = +51.2
	local ceilCenter = center + v(0, 51.2, 0)
	for k = 0, 7 do
		local ang = k * (math.pi / 4)
		local segPos = ceilCenter + v(math.sin(ang) * 14.0, 0, math.cos(ang) * 14.0)
		BioLabAssetPlacer.Place("SM_Ceiling_LightRingSeg", CFrame.lookAt(segPos, ceilCenter), vault, {
			Name = "VaultCeilRing_" .. (k + 1),
			AlignMode = "Top",
			CanCollide = false,
			CastShadow = false,
		})
	end
	BioLabAssetPlacer.Place("SM_Ceiling_VentMain", cf(ceilCenter), vault, {
		Name = "VaultCeilVent",
		AlignMode = "Top",
		CanCollide = false,
		CastShadow = false,
	})
end

return function()
	local vault = Instance.new("Folder")
	vault.Name = "ContainmentVault"
	local hasKit = BioLabAssetPlacer.HasAssets()

	local entry = buildDeckVaultDoor(vault, hasKit)
	local center = v(0, -130, -80)

	-- Airtight structural chamber envelope (56x52x60): bright Clean High-Tech ceramic/slate when kit active
	local floorDrop = if hasKit then 0.85 else 0.5
	panel(vault, "Floor", v(56, 1, 60), center - v(0, floorDrop, 0), if hasKit then shellWhite else graphite, false, Enum.Material.SmoothPlastic)
	panel(vault, "Roof", v(56, 1, 60), center + v(0, 52, 0), if hasKit then Color3.fromHex("A3B1B0") else graphite)
	for _, s in { -1, 1 } do
		panel(vault, "LongWall", v(1, 52, 60), center + v(s * 28, 26, 0), if hasKit then shellWhite else steel, false, if hasKit then Enum.Material.SmoothPlastic else Enum.Material.Metal)
		panel(vault, "ShortWall", v(56, 52, 1), center + v(0, 26, s * 30), if hasKit then shellWhite else steel, false, if hasKit then Enum.Material.SmoothPlastic else Enum.Material.Metal)
		if hasKit then
			-- Clean architectural horizon band & upper vertical structural ribs (Y=16..52)
			panel(vault, "UpperBandSide", v(1.2, 1.4, 58), center + v(s * 27.3, 16.7, 0), steel)
			panel(vault, "UpperBandEnd", v(56, 1.4, 1.2), center + v(0, 16.7, s * 29.2), steel)
			for i = -2, 2 do
				panel(vault, "UpperRib", v(1.1, 35, 1.4), center + v(s * 27.3, 34.5, i * 12), steel)
			end
		else
			for i = -2, 2 do
				panel(vault, "Reinforcement", v(2, 52, 2), center + v(s * 27, 26, i * 12), graphite)
				panel(vault, "Guide", v(0.3, 48, 0.7), center + v(s * 25.8, 26, i * 12), mint, true)
			end
		end
		local barY = if hasKit then 34 else 20
		local barX = if hasKit then 16 else 12
		local strip = panel(vault, "Bar", v(1, 0.5, 36), center + v(s * barX, barY, 0), Color3.fromHex("F2FBFA"), true)
		local lamp = Instance.new("PointLight")
		lamp.Range, lamp.Brightness, lamp.Color, lamp.Parent = 52, if hasKit then 1.25 else 1.55, Color3.fromHex("D8F8FF"), strip
	end

	if hasKit then
		buildKitApexChamber(vault, center)
	end

	-- Apex Test Chamber Legend (mounted cleanly above the 16-stud Octagonal Vault backdrop)
	sign(panel(vault, "Legend", v(34, 4.5, 0.8), center + v(0, 22.0, -28.6), graphite), "APEX TEST CHAMBER  //  HYPERGRAVITY 02G", mint, Enum.NormalId.Back)

	-- Center Hypergravity Launch Plate (top at Y = center.Y + 0.6, zero Z-fighting)
	local pad = panel(vault, "GravityPlate", v(14, 0.6, 14), center + v(0, 0.3, 0), steel)
	for _, s in { -1, 1 } do
		panel(vault, "Threshold", v(14, 0.2, 0.8), center + v(0, 0.72, s * 6.6), if hasKit then mint else warning, true)
	end
	local launch = prompt(pad, "FireVault", "Gravity plate", "Launch test", 9)

	-- Return Exit Trigger & Sign
	local exit = panel(vault, "Return", v(8, 8, 1), center + v(0, 4, if hasKit then 26.2 else 28), graphite, hasKit)
	if hasKit then
		exit.Transparency = 1
	end
	local back = prompt(exit, "ExitVault", "Bio-Lab", "Return to lab", 10)
	local board = panel(vault, "ExitSign", v(12, 2, 0.7), center + v(0, if hasKit then 13.5 else 9, if hasKit then 26.0 else 28), graphite)
	sign(board, "EXIT   /   BIO-LAB", mint, Enum.NormalId.Front)

	vault.Parent = workspace
	return entry, launch, back, center
end
