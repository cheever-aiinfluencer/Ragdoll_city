--!strict
-- Realistic everyday urban street outfits for natural pedestrians plus crisp Police/SWAT/Juggernaut uniforms.
-- Direct MeshPart tinting + slim welded details keep sculpted Man R15 contours and leg gap crisp.

local NpcStreetGear = {}

export type WeldFn = (
	model: Model, anchor: BasePart, name: string, size: Vector3, color: Color3,
	relCF: CFrame, mat: Enum.Material?, shape: Enum.PartType?, trans: number?, refl: number?
) -> Part

type TopSpec = { Style: string, Main: Color3, Trim: Color3, ShortSleeve: boolean }
type BottomSpec = { Color: Color3, HasBelt: boolean }

local TOP_PALETTE: { TopSpec } = {
	{ Style = "Hoodie", Main = Color3.fromRGB(54, 60, 72), Trim = Color3.fromRGB(220, 224, 232), ShortSleeve = false },
	{ Style = "Denim", Main = Color3.fromRGB(58, 86, 126), Trim = Color3.fromRGB(232, 234, 238), ShortSleeve = false },
	{ Style = "Leather", Main = Color3.fromRGB(34, 34, 38), Trim = Color3.fromRGB(214, 218, 226), ShortSleeve = false },
	{ Style = "Bomber", Main = Color3.fromRGB(72, 86, 66), Trim = Color3.fromRGB(32, 36, 34), ShortSleeve = false },
	{ Style = "Tee", Main = Color3.fromRGB(168, 74, 64), Trim = Color3.fromRGB(48, 42, 42), ShortSleeve = true },
	{ Style = "Hoodie", Main = Color3.fromRGB(118, 48, 56), Trim = Color3.fromRGB(226, 226, 230), ShortSleeve = false },
	{ Style = "Tee", Main = Color3.fromRGB(64, 96, 124), Trim = Color3.fromRGB(228, 232, 238), ShortSleeve = true },
	{ Style = "Bomber", Main = Color3.fromRGB(44, 54, 76), Trim = Color3.fromRGB(28, 32, 44), ShortSleeve = false },
	{ Style = "Leather", Main = Color3.fromRGB(82, 54, 40), Trim = Color3.fromRGB(234, 230, 222), ShortSleeve = false },
	{ Style = "Tee", Main = Color3.fromRGB(194, 152, 74), Trim = Color3.fromRGB(56, 50, 44), ShortSleeve = true },
	{ Style = "Hoodie", Main = Color3.fromRGB(122, 128, 136), Trim = Color3.fromRGB(40, 44, 52), ShortSleeve = false },
	{ Style = "Denim", Main = Color3.fromRGB(84, 108, 140), Trim = Color3.fromRGB(40, 44, 50), ShortSleeve = false },
}

local BOTTOM_PALETTE: { BottomSpec } = {
	{ Color = Color3.fromRGB(40, 54, 78), HasBelt = true },
	{ Color = Color3.fromRGB(84, 104, 132), HasBelt = true },
	{ Color = Color3.fromRGB(166, 146, 114), HasBelt = true },
	{ Color = Color3.fromRGB(48, 52, 60), HasBelt = false },
	{ Color = Color3.fromRGB(72, 80, 64), HasBelt = true },
}

local SHOE_PALETTE: { Color3 } = {
	Color3.fromRGB(232, 234, 238),
	Color3.fromRGB(36, 38, 44),
	Color3.fromRGB(118, 84, 56),
	Color3.fromRGB(46, 58, 82),
}

local HAT_PALETTE: { Color3 } = {
	Color3.fromRGB(42, 46, 56),
	Color3.fromRGB(64, 82, 104),
	Color3.fromRGB(134, 54, 58),
	Color3.fromRGB(72, 88, 66),
	Color3.fromRGB(108, 92, 72),
}

local function partOf(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function tintParts(model: Model, partNames: { string }, color: Color3, mat: Enum.Material?)
	for _, name in partNames do
		local p = partOf(model, name)
		if p then
			p.Color = color
			p.Material = mat or Enum.Material.SmoothPlastic
		end
	end
end

local function addSleekShades(model: Model, head: BasePart, weld: WeldFn, tint: Color3, trans: number)
	local hs, frameCol = head.Size, Color3.fromRGB(24, 26, 30)
	for _, sx in { -1, 1 } do
		weld(model, head, "ShadeLens" .. sx, Vector3.new(hs.X * 0.30, hs.Y * 0.17, 0.04), tint, CFrame.new(sx * hs.X * 0.21, hs.Y * 0.04, -hs.Z * 0.535), Enum.Material.Glass, nil, trans, 0.32)
		weld(model, head, "ShadeRim" .. sx, Vector3.new(hs.X * 0.32, 0.03, 0.045), frameCol, CFrame.new(sx * hs.X * 0.21, hs.Y * 0.12, -hs.Z * 0.535))
		weld(model, head, "ShadeArm" .. sx, Vector3.new(0.035, 0.04, hs.Z * 0.50), frameCol, CFrame.new(sx * hs.X * 0.44, hs.Y * 0.08, -hs.Z * 0.26))
	end
	weld(model, head, "ShadeBridge", Vector3.new(hs.X * 0.14, 0.035, 0.045), frameCol, CFrame.new(0, hs.Y * 0.07, -hs.Z * 0.535))
end

local function addTopDetails(model: Model, upper: BasePart, weld: WeldFn, top: TopSpec)
	local s = upper.Size
	if top.Style == "Hoodie" then
		weld(model, upper, "HoodFold", Vector3.new(s.X * 0.62, 0.22, 0.28), top.Main, CFrame.new(0, s.Y * 0.44, s.Z * 0.44), Enum.Material.Fabric)
		for _, sx in { -1, 1 } do
			weld(model, upper, "HoodString" .. sx, Vector3.new(0.04, s.Y * 0.34, 0.03), top.Trim, CFrame.new(sx * s.X * 0.12, s.Y * 0.22, -s.Z * 0.515), Enum.Material.Fabric)
		end
		weld(model, upper, "HoodPocket", Vector3.new(s.X * 0.64, s.Y * 0.28, 0.04), top.Main:Lerp(Color3.new(0, 0, 0), 0.12), CFrame.new(0, -s.Y * 0.24, -s.Z * 0.51), Enum.Material.Fabric)
	elseif top.Style == "Denim" or top.Style == "Leather" then
		weld(model, upper, "InnerTee", Vector3.new(s.X * 0.32, s.Y * 0.88, 0.035), top.Trim, CFrame.new(0, -s.Y * 0.02, -s.Z * 0.508), Enum.Material.Fabric)
		local metal = Color3.fromRGB(196, 202, 210)
		for _, sx in { -1, 1 } do
			weld(model, upper, "JacketLapel" .. sx, Vector3.new(s.X * 0.16, s.Y * 0.30, 0.05), top.Main:Lerp(Color3.new(0, 0, 0), 0.10), CFrame.new(sx * s.X * 0.22, s.Y * 0.28, -s.Z * 0.518))
			if top.Style == "Denim" then
				weld(model, upper, "JacketBtn" .. sx, Vector3.new(0.06, 0.06, 0.04), metal, CFrame.new(sx * s.X * 0.18, s.Y * 0.04, -s.Z * 0.52), Enum.Material.Metal, nil, 0, 0.35)
			end
		end
		if top.Style == "Leather" then
			weld(model, upper, "JacketZip", Vector3.new(0.045, s.Y * 0.78, 0.045), metal, CFrame.new(s.X * 0.16, -s.Y * 0.04, -s.Z * 0.518), Enum.Material.Metal, nil, 0, 0.4)
		end
	elseif top.Style == "Bomber" then
		weld(model, upper, "BomberCollar", Vector3.new(s.X * 0.54, 0.14, s.Z * 0.72), top.Trim, CFrame.new(0, s.Y * 0.47, 0.02), Enum.Material.Fabric)
		weld(model, upper, "BomberZip", Vector3.new(0.04, s.Y * 0.84, 0.04), Color3.fromRGB(186, 192, 200), CFrame.new(0, -s.Y * 0.02, -s.Z * 0.512), Enum.Material.Metal, nil, 0, 0.35)
		for _, side in { "Left", "Right" } do
			local la = partOf(model, side .. "LowerArm")
			if la then
				local ls = la.Size
				weld(model, la, side .. "BomberCuff", Vector3.new(ls.X * 1.03, ls.Y * 0.16, ls.Z * 1.03), top.Trim, CFrame.new(0, -ls.Y * 0.36, 0), Enum.Material.Fabric)
			end
		end
	end
end

local function addHeadAccessory(model: Model, head: BasePart, weld: WeldFn, seed: number)
	local hs = head.Size
	local pick = ((seed * 7) % 6) + 1
	local accent = HAT_PALETTE[((seed * 3) % #HAT_PALETTE) + 1]
	if pick <= 2 then
		-- Natural bare-headed pedestrian
		return
	elseif pick == 3 then
		-- Knit beanie sitting cleanly above the face
		weld(model, head, "BeanieCuff", Vector3.new(hs.X * 0.98, hs.Y * 0.14, hs.Z * 0.98), accent, CFrame.new(0, hs.Y * 0.40, 0), Enum.Material.Fabric)
		weld(model, head, "BeanieCrown", Vector3.new(hs.X * 0.90, hs.Y * 0.24, hs.Z * 0.90), accent, CFrame.new(0, hs.Y * 0.53, hs.Z * 0.03), Enum.Material.Fabric)
	elseif pick == 4 then
		-- Baseball cap above the brows
		weld(model, head, "CapCrown", Vector3.new(hs.X * 0.98, hs.Y * 0.24, hs.Z * 0.98), accent, CFrame.new(0, hs.Y * 0.45, 0), Enum.Material.Fabric)
		weld(model, head, "CapBrim", Vector3.new(hs.X * 0.88, 0.06, hs.Z * 0.44), Color3.fromRGB(28, 30, 36), CFrame.new(0, hs.Y * 0.36, -hs.Z * 0.60) * CFrame.Angles(math.rad(8), 0, 0), Enum.Material.Fabric)
		weld(model, head, "CapButton", Vector3.new(0.12, 0.05, 0.12), Color3.fromRGB(28, 30, 36), CFrame.new(0, hs.Y * 0.58, 0), nil, Enum.PartType.Cylinder)
	elseif pick == 5 then
		-- Everyday eyeglasses or sunglasses
		local isClear = (seed % 2) == 0
		addSleekShades(model, head, weld, if isClear then Color3.fromRGB(210, 224, 240) else Color3.fromRGB(18, 22, 28), if isClear then 0.62 else 0.28)
	else
		-- Cap or glasses combo / street headphones
		local bandCol, padCol, ringCol = Color3.fromRGB(30, 32, 38), Color3.fromRGB(22, 24, 28), Color3.fromRGB(178, 184, 194)
		weld(model, head, "PhoneBandTop", Vector3.new(hs.X * 1.08, 0.10, 0.18), bandCol, CFrame.new(0, hs.Y * 0.54, 0))
		for _, sx in { -1, 1 } do
			weld(model, head, "PhoneBandSide" .. sx, Vector3.new(0.08, hs.Y * 0.54, 0.15), bandCol, CFrame.new(sx * (hs.X * 0.52), hs.Y * 0.24, 0))
			weld(model, head, "PhoneCup" .. sx, Vector3.new(0.20, hs.Y * 0.34, hs.Z * 0.34), padCol, CFrame.new(sx * (hs.X * 0.54), 0, 0), nil, Enum.PartType.Cylinder)
			weld(model, head, "PhoneRing" .. sx, Vector3.new(0.22, hs.Y * 0.18, hs.Z * 0.18), ringCol, CFrame.new(sx * (hs.X * 0.55), 0, 0), Enum.Material.Metal, Enum.PartType.Cylinder, 0, 0.35)
		end
	end
end

function NpcStreetGear.BuildCitizen(model: Model, weld: WeldFn, subjectNumber: number?)
	local seed = if subjectNumber and subjectNumber > 0 then math.floor(subjectNumber) else math.random(1, 999)
	local top = TOP_PALETTE[((seed - 1) % #TOP_PALETTE) + 1]
	local bottom = BOTTOM_PALETTE[(math.floor((seed - 1) / 2) % #BOTTOM_PALETTE) + 1]
	local shoe = SHOE_PALETTE[((seed * 5) % #SHOE_PALETTE) + 1]

	local armParts = if top.ShortSleeve
		then { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }
		else { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" }
	tintParts(model, armParts, top.Main, Enum.Material.SmoothPlastic)
	tintParts(model, { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }, bottom.Color, Enum.Material.SmoothPlastic)
	tintParts(model, { "LeftFoot", "RightFoot" }, shoe, Enum.Material.SmoothPlastic)

	local upper = partOf(model, "UpperTorso")
	if upper then
		addTopDetails(model, upper, weld, top)
	end
	local lower = partOf(model, "LowerTorso")
	if lower and bottom.HasBelt then
		local ls = lower.Size
		local beltCol = Color3.fromRGB(36, 30, 28)
		weld(model, lower, "StreetBelt", Vector3.new(ls.X * 1.01, ls.Y * 0.24, ls.Z * 1.02), beltCol, CFrame.new(0, ls.Y * 0.24, 0))
		weld(model, lower, "StreetBuckle", Vector3.new(0.18, 0.12, 0.04), Color3.fromRGB(184, 188, 196), CFrame.new(0, ls.Y * 0.24, -ls.Z * 0.52), Enum.Material.Metal, nil, 0, 0.35)
	end
	local head = partOf(model, "Head")
	if head then
		addHeadAccessory(model, head, weld, seed)
	end
end

function NpcStreetGear.BuildCoward(model: Model, weld: WeldFn, subjectNumber: number?)
	NpcStreetGear.BuildCitizen(model, weld, subjectNumber)
end

function NpcStreetGear.BuildHothead(model: Model, weld: WeldFn, subjectNumber: number?)
	NpcStreetGear.BuildCitizen(model, weld, subjectNumber)
end

function NpcStreetGear.BuildMedic(model: Model, weld: WeldFn, subjectNumber: number?)
	NpcStreetGear.BuildCitizen(model, weld, subjectNumber)
end

function NpcStreetGear.BuildCop(model: Model, weld: WeldFn)
	local navy = Color3.fromRGB(28, 42, 72)
	local pantsNavy = Color3.fromRGB(22, 30, 46)
	local black, silver = Color3.fromRGB(22, 24, 30), Color3.fromRGB(210, 218, 228)
	tintParts(model, { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }, navy, Enum.Material.SmoothPlastic)
	tintParts(model, { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }, pantsNavy, Enum.Material.SmoothPlastic)
	tintParts(model, { "LeftFoot", "RightFoot" }, black, Enum.Material.SmoothPlastic)

	local head, upper, lower = partOf(model, "Head"), partOf(model, "UpperTorso"), partOf(model, "LowerTorso")
	if head then
		local hs = head.Size
		weld(model, head, "CopCapBand", Vector3.new(hs.X * 0.96, hs.Y * 0.14, hs.Z * 0.96), black, CFrame.new(0, hs.Y * 0.42, 0))
		weld(model, head, "CopCapCrown", Vector3.new(hs.X * 1.02, hs.Y * 0.18, hs.Z * 1.02), navy, CFrame.new(0, hs.Y * 0.55, hs.Z * 0.03) * CFrame.Angles(math.rad(5), 0, 0))
		weld(model, head, "CopCapVisor", Vector3.new(hs.X * 0.88, 0.06, hs.Z * 0.44), Color3.fromRGB(16, 18, 22), CFrame.new(0, hs.Y * 0.36, -hs.Z * 0.58) * CFrame.Angles(math.rad(10), 0, 0), nil, nil, 0, 0.35)
		weld(model, head, "CopCapShield", Vector3.new(0.18, 0.20, 0.05), silver, CFrame.new(0, hs.Y * 0.54, -hs.Z * 0.52), Enum.Material.Metal, nil, 0, 0.45)
	end
	if upper then
		local s = upper.Size
		weld(model, upper, "SilverBadge", Vector3.new(0.22, 0.26, 0.04), silver, CFrame.new(-s.X * 0.24, s.Y * 0.18, -s.Z * 0.515), Enum.Material.Metal, nil, 0, 0.48)
		weld(model, upper, "NameBar", Vector3.new(0.28, 0.08, 0.035), silver, CFrame.new(s.X * 0.24, s.Y * 0.18, -s.Z * 0.512), Enum.Material.Metal, nil, 0, 0.38)
	end
	if lower then
		local s = lower.Size
		weld(model, lower, "DutyBelt", Vector3.new(s.X * 1.02, s.Y * 0.32, s.Z * 1.04), black, CFrame.new(0, s.Y * 0.22, 0))
		weld(model, lower, "DutyBuckle", Vector3.new(0.24, 0.16, 0.05), silver, CFrame.new(0, s.Y * 0.22, -s.Z * 0.535), Enum.Material.Metal, nil, 0, 0.42)
	end
end

function NpcStreetGear.BuildSwat(model: Model, weld: WeldFn, isJuggernaut: boolean)
	local charcoal = if isJuggernaut then Color3.fromRGB(24, 26, 32) else Color3.fromRGB(32, 36, 44)
	local pantsSlate = Color3.fromRGB(26, 30, 38)
	local black = Color3.fromRGB(20, 22, 26)
	local visorCol = if isJuggernaut then Color3.fromRGB(56, 20, 24) else Color3.fromRGB(22, 32, 46)
	tintParts(model, { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" }, charcoal, Enum.Material.SmoothPlastic)
	tintParts(model, { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }, pantsSlate, Enum.Material.SmoothPlastic)
	tintParts(model, { "LeftHand", "RightHand", "LeftFoot", "RightFoot" }, black, Enum.Material.SmoothPlastic)

	local head, upper = partOf(model, "Head"), partOf(model, "UpperTorso")
	if head then
		local hs = head.Size
		weld(model, head, "BallisticHelm", Vector3.new(hs.X * 1.04, hs.Y * 0.36, hs.Z * 1.04), black, CFrame.new(0, hs.Y * 0.42 + 0.12, hs.Z * 0.03), nil, nil, 0, 0.06)
		weld(model, head, "HelmVisor", Vector3.new(hs.X * 0.92, hs.Y * 0.14, 0.07), visorCol, CFrame.new(0, hs.Y * 0.32 + 0.12, -hs.Z * 0.53), Enum.Material.Glass, nil, 0.38, 0.35)
		for _, sx in { -1, 1 } do
			weld(model, head, "HelmRail" .. sx, Vector3.new(0.05, 0.12, hs.Z * 0.50), charcoal, CFrame.new(sx * hs.X * 0.53, hs.Y * 0.36 + 0.12, 0.04), Enum.Material.Metal, nil, 0, 0.2)
		end
	end
	if upper then
		local s = upper.Size
		weld(model, upper, "SlimVestFront", Vector3.new(s.X * 0.78, s.Y * 0.68, 0.10), black, CFrame.new(0, -s.Y * 0.02, -s.Z * 0.52), nil, nil, 0, 0.05)
		weld(model, upper, "SlimVestBack", Vector3.new(s.X * 0.76, s.Y * 0.66, 0.10), black, CFrame.new(0, -s.Y * 0.02, s.Z * 0.52), nil, nil, 0, 0.05)
		for _, sx in { -1, 1 } do
			weld(model, upper, "VestStrap" .. sx, Vector3.new(0.18, 0.08, s.Z * 0.88), black, CFrame.new(sx * s.X * 0.26, s.Y * 0.49, 0))
		end
		local placard = weld(model, upper, "SwatPlacard", Vector3.new(s.X * 0.68, 0.28, 0.03), black, CFrame.new(0, s.Y * 0.14, -s.Z * 0.585))
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.SizingMode, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(160, 48), 0.25
		gui.Parent = placard
		local lbl = Instance.new("TextLabel")
		lbl.Size, lbl.BackgroundTransparency, lbl.Text = UDim2.fromScale(1, 1), 1, if isJuggernaut then "JUGGERNAUT" else "S.W.A.T."
		lbl.TextColor3, lbl.Font, lbl.TextScaled, lbl.Parent = Color3.fromRGB(236, 240, 246), Enum.Font.GothamBlack, true, gui
	end
end

return NpcStreetGear
