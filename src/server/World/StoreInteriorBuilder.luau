--!strict
-- Builds spacious 30-stud deep enterable storefront shells, working TweenService doors, and richly furnished interiors with robbable registers & bank vault.

local TweenService = game:GetService("TweenService")
local PartUtil = require(script.Parent:WaitForChild("WorldPartUtil"))

export type EnterableSpec = {
	name: string, sign: string, x: number, z: number, w: number, h: number, depth: number?, facing: number,
	wallC: Color3, baseC: Color3, awnC: Color3, textC: Color3, signBg: Color3, material: Enum.Material, enterable: string?,
}
type SlidingPiece = { Part: Part, Closed: CFrame, Open: CFrame }

local StoreInteriorBuilder = {}
local FLOOR_TOP, GROUND_H, DOOR_W, DOOR_H, AUTO_CLOSE_SEC = 0.65, 11.2, 7.0, 8.6, 6.0
local DOOR_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function mk(m: Model, n: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, nocoll: boolean?): Part
	return PartUtil.MakePart({ Name = n, Size = sz, CFrame = cf, Color = col, Material = mat or Enum.Material.SmoothPlastic, CanCollide = if nocoll then false else true, Parent = m })
end

local function wireSlidingDoor(trigger: BasePart, pieces: { SlidingPiece }, title: string, openText: string, closeText: string, automatic: boolean?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "DoorPrompt", openText, title
	prompt.KeyboardKeyCode, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Enum.KeyCode.E, 0, 10, false
	prompt.Enabled = not automatic
	prompt.Parent = trigger
	local isOpen, token = false, 0
	local function setOpen(open: boolean)
		if isOpen == open then return end
		isOpen = open; token += 1; local myToken = token
		prompt.ActionText = if open then closeText else openText
		for _, item in pieces do
			if open then item.Part.CanCollide = false end
			local tw = TweenService:Create(item.Part, DOOR_TWEEN, { CFrame = if open then item.Open else item.Closed })
			tw:Play()
			if not open then
				tw.Completed:Once(function()
					if not isOpen and token == myToken and item.Part.Parent then item.Part.CanCollide = true end
				end)
			end
		end
		if open and not automatic then
			task.delay(AUTO_CLOSE_SEC, function()
				if isOpen and token == myToken and trigger.Parent then setOpen(false) end
			end)
		end
	end
	if automatic then
		task.spawn(require(script.Parent.AutomaticEntrance), trigger, setOpen, AUTO_CLOSE_SEC)
		return
	end
	prompt.Triggered:Connect(function() setOpen(not isOpen) end)
	-- Keep the entry interaction. Let players leave without turning back to aim at the prompt.
	if trigger.Name == "DoorTrigger" then
		local inside = math.sign(trigger.Position.Z)
		task.spawn(function()
			while trigger.Parent do
				if not isOpen then
					for _, player in game:GetService("Players"):GetPlayers() do
						local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
						if root then
							local delta = root.Position - trigger.Position
							local depth = delta.Z * inside
							if depth > 0 and depth < 7 and math.abs(delta.X) < 3.6 and math.abs(delta.Y) < 5
								and root.AssemblyLinearVelocity.Z * inside < -1 then
								setOpen(true)
								break
							end
						end
					end
				end
				task.wait(0.15)
			end
		end)
	end
end

local function addSlidingGlassDoors(m: Model, doorX: number, frontZ: number, facing: number, title: string, automatic: boolean?)
	local dark, glassC, handleC = Color3.fromHex("FFC45C"), Color3.fromRGB(168, 212, 232), Color3.fromRGB(204, 198, 182)
	local frameZ, leafZ, midY = frontZ - facing * 0.50, frontZ - facing * 1.16, FLOOR_TOP + DOOR_H * 0.5
	mk(m, "DoorFrameL", Vector3.new(0.18, DOOR_H, 1.32), CFrame.new(doorX - DOOR_W * 0.5 + 0.09, midY, frameZ), dark, Enum.Material.Metal)
	mk(m, "DoorFrameR", Vector3.new(0.18, DOOR_H, 1.32), CFrame.new(doorX + DOOR_W * 0.5 - 0.09, midY, frameZ), dark, Enum.Material.Metal)
	mk(m, "DoorFrameTop", Vector3.new(DOOR_W, 0.22, 1.32), CFrame.new(doorX, FLOOR_TOP + DOOR_H - 0.11, frameZ), dark, Enum.Material.Metal)
	local pieces: { SlidingPiece } = {}
	for _, side in { -1, 1 } do
		local closedX, openX = doorX + side * 1.72, doorX + side * 5.06
		local leafCF = CFrame.new(closedX, midY, leafZ)
		local leaf = PartUtil.MakePart({ Name = if side < 0 then "DoorLeafL" else "DoorLeafR", Size = Vector3.new(3.40, DOOR_H - 0.12, 0.16), CFrame = leafCF, Color = glassC, Material = Enum.Material.Glass, Transparency = 0.48, Reflectance = 0.25, Parent = m })
		local hClosed = CFrame.new(doorX + side * 0.42, FLOOR_TOP + 3.8, leafZ + facing * 0.16)
		local hOpen = CFrame.new(doorX + side * 3.76, FLOOR_TOP + 3.8, leafZ + facing * 0.16)
		local handle = mk(m, "DoorHandle", Vector3.new(0.14, 1.4, 0.22), hClosed, handleC, Enum.Material.Metal, true)
		table.insert(pieces, { Part = leaf, Closed = leafCF, Open = CFrame.new(openX, midY, leafZ) })
		table.insert(pieces, { Part = handle, Closed = hClosed, Open = hOpen })
	end
	local trigger = PartUtil.MakePart({ Name = "DoorTrigger", Size = Vector3.new(5.0, 4.0, 1.8), CFrame = CFrame.new(doorX, FLOOR_TOP + 3.6, frontZ), Color = dark, Transparency = 1, CanCollide = false, CastShadow = false, Parent = m })
	wireSlidingDoor(trigger, pieces, title, "Open Door", "Close Door", automatic)
end

local function addWindowWallSection(m: Model, s: EnterableSpec, cx: number, width: number, baseY: number, wallZ: number)
	local sillBot, winBot, winTop, ceilY, jambW = 2.70, 3.06, 8.25, baseY + GROUND_H, 1.5
	local glassW = math.max(2.0, width - jambW * 2)
	mk(m, "FrontWainscot", Vector3.new(width, sillBot - baseY, 1.0), CFrame.new(cx, (baseY + sillBot) * 0.5, wallZ), s.baseC, Enum.Material.SmoothPlastic)
	mk(m, "ShopSill", Vector3.new(width, winBot - sillBot, 1.36), CFrame.new(cx, (sillBot + winBot) * 0.5, wallZ), Color3.fromHex("FFF6E3"), Enum.Material.SmoothPlastic)
	mk(m, "FrontUpperWall", Vector3.new(width, ceilY - winTop, 1.0), CFrame.new(cx, (winTop + ceilY) * 0.5, wallZ), s.wallC, s.material)
	for _, side in { -1, 1 } do
		mk(m, "WinJamb", Vector3.new(jambW, winTop - winBot, 1.0), CFrame.new(cx + side * (width * 0.5 - jambW * 0.5), (winBot + winTop) * 0.5, wallZ), s.wallC, s.material)
	end
	PartUtil.MakePart({ Name = "ShopGlass", Size = Vector3.new(glassW, winTop - winBot, 0.14), CFrame = CFrame.new(cx, (winBot + winTop) * 0.5, wallZ), Color = Color3.fromHex("8FDDFF"), Material = Enum.Material.Glass, Transparency = 0.46, Reflectance = 0.25, Parent = m })
end

local function addCeilingLight(m: Model, pos: Vector3, color: Color3, range: number, brightness: number)
	local lamp = mk(m, "CeilingLight", Vector3.new(3.6, 0.24, 1.4), CFrame.new(pos), color, Enum.Material.Neon, true)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Parent = color, range, brightness, false, lamp
end

local function addAlarmBeacon(m: Model, pos: Vector3, storeName: string)
	local beacon = mk(m, "AlarmBeacon", Vector3.new(0.9, 0.7, 0.9), CFrame.new(pos), Color3.fromRGB(110, 22, 22), Enum.Material.Neon, true)
	beacon:SetAttribute("AlarmBeacon", true); beacon:SetAttribute("StoreName", storeName)
	local pl = Instance.new("PointLight")
	pl.Name, pl.Color, pl.Range, pl.Brightness, pl.Enabled, pl.Parent = "AlarmLight", Color3.fromRGB(255, 32, 32), 34, 0, false, beacon
end

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.GameConfig)

local function addRegisterOrVault(m: Model, pos: Vector3, storeName: string, payout: number, cooldown: number, isVault: boolean, facing: number?)
	local dir = facing or 1
	local target: Part
	if isVault then
		target = PartUtil.MakePart({ Name = "VaultGoldStack", Size = Vector3.new(4.2, 1.6, 2.2), CFrame = CFrame.new(pos), Color = Color3.fromRGB(246, 198, 52), Material = Enum.Material.Metal, Reflectance = 0.35, Parent = m })
		for r = 0, 1 do
			for c = -1, 1 do
				mk(m, "GoldBar", Vector3.new(1.15, 0.42, 0.62), CFrame.new(pos + Vector3.new(c * 1.28, 1.01 + r * 0.44, -0.35 + r * 0.35)), Color3.fromRGB(255, 214, 68), Enum.Material.Neon, true)
			end
		end
	else
		target = mk(m, "CashRegister", Vector3.new(1.8, 1.0, 1.4), CFrame.new(pos), if storeName == "Burger Blitz" then Color3.fromHex("29333B") else Color3.fromRGB(48, 54, 64), Enum.Material.Metal)
		mk(m, "RegScreen", Vector3.new(1.3, 0.5, 0.2), CFrame.new(pos + Vector3.new(0, 0.75, -0.35 * dir)), if storeName == "Burger Blitz" then Color3.fromHex("62F5BF") else Color3.fromRGB(72, 228, 134), Enum.Material.Neon, true)
		mk(m, "RegDrawer", Vector3.new(1.45, 0.22, 0.16), CFrame.new(pos + Vector3.new(0, -0.22, 0.72 * dir)), Color3.fromRGB(224, 184, 64), Enum.Material.Metal, true)
	end
	target:SetAttribute("RobbableRegister", true); target:SetAttribute("StoreName", storeName)
	target:SetAttribute("Payout", payout); target:SetAttribute("CooldownSec", cooldown); target:SetAttribute("IsVault", isVault)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText = "RobPrompt", if isVault then "Crack Bank Vault" else "Rob Register"
	prompt.ObjectText = string.format("%s ($%d)", storeName, payout)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.KeyboardKeyCode = if isVault then 2.2 else 1.4, 12, false, Enum.KeyCode.E
	prompt.Parent = target
end

local function buildTiledFloor(m: Model, cx: number, cz: number, innerW: number, innerD: number, cols: number, rows: number, c1: Color3, c2: Color3, mat: Enum.Material)
	local tw, td = innerW / cols, innerD / rows
	local startX, startZ = cx - innerW * 0.5, cz - innerD * 0.5
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			mk(m, "FloorTile", Vector3.new(tw, FLOOR_TOP, td), CFrame.new(startX + tw * (i + 0.5), FLOOR_TOP * 0.5, startZ + td * (j + 0.5)), if (i + j) % 2 == 0 then c1 else c2, mat)
		end
	end
end

local function furnishBurgerBlitz(m: Model, s: EnterableSpec, innerD: number, frontZ: number)
	buildTiledFloor(m, s.x, s.z, s.w - 2, innerD, 6, 8, Color3.fromRGB(228, 222, 210), Color3.fromRGB(48, 50, 56), Enum.Material.SmoothPlastic)
	for _, dz in { -7.5, 6.5 } do
		for _, dx in { -6, 6 } do
			addCeilingLight(m, Vector3.new(s.x + dx, 11.55, s.z + dz), Color3.fromRGB(255, 233, 206), 19, 0.68)
		end
	end
	-- Spacious front dining room with 4 booths flanking the center aisle (clear of front doors & counter)
	for _, bz in { -35.2, -40.2 } do
		for _, side in { -1, 1 } do
			local bx = s.x + side * 8.6
			mk(m, "BoothTable", Vector3.new(3.6, 0.25, 2.2), CFrame.new(bx, FLOOR_TOP + 2.55, bz), Color3.fromRGB(238, 234, 224))
			mk(m, "TableLeg", Vector3.new(0.4, 2.4, 0.4), CFrame.new(bx, FLOOR_TOP + 1.2, bz), Color3.fromRGB(168, 172, 178), Enum.Material.Metal)
			for _, dz in { -1.65, 1.65 } do
				mk(m, "BoothBench", Vector3.new(3.6, 1.5, 1.05), CFrame.new(bx, FLOOR_TOP + 0.75, bz + dz), Color3.fromRGB(174, 38, 36), Enum.Material.Fabric)
				mk(m, "BoothBack", Vector3.new(3.6, 2.3, 0.30), CFrame.new(bx, FLOOR_TOP + 1.95, bz + dz * 1.24), Color3.fromRGB(154, 34, 32), Enum.Material.Fabric)
			end
		end
	end
	-- Mid-room red diner counter (walkthrough passages on both ends into the full rear kitchen)
	local counterZ = -43.7
	mk(m, "DinerCounter", Vector3.new(13.6, 3.0, 2.2), CFrame.new(s.x, FLOOR_TOP + 1.5, counterZ), Color3.fromRGB(172, 42, 38))
	mk(m, "CounterTop", Vector3.new(14.0, 0.28, 2.6), CFrame.new(s.x, FLOOR_TOP + 3.14, counterZ), Color3.fromRGB(184, 177, 164), Enum.Material.Marble)
	local menu = mk(m, "MenuBoard", Vector3.new(13.2, 2.8, 0.28), CFrame.new(s.x, 8.8, counterZ - 0.6), Color3.fromRGB(28, 24, 24), Enum.Material.Metal, true)
	PartUtil.AddSign(menu, "BLITZ BURGER $5  |  FRIES $3  |  SHAKE $4", Enum.NormalId.Back, Color3.fromRGB(32, 22, 22), Color3.fromRGB(255, 216, 112), 0.12, 8)
	-- Cash Register kept at (-50, 4.43, -43.5) for seamless StarterOnboardingService compatibility
	addRegisterOrVault(m, Vector3.new(s.x, FLOOR_TOP + 3.78, -43.5), "Burger Blitz", GameConfig.BurgerRegisterCash, 45, false)

	-- Full Rear Kitchen Area (Z[-60, -46.5]): prep island, stainless grill, deep fryers, exhaust hood, fridge & back staff doorway
	local steelC, darkSteel = Color3.fromRGB(174, 180, 188), Color3.fromRGB(64, 70, 78)
	mk(m, "KitchenPrepIsland", Vector3.new(9.6, 3.0, 2.8), CFrame.new(s.x, FLOOR_TOP + 1.5, -51.4), steelC, Enum.Material.Metal)
	mk(m, "PrepBoard", Vector3.new(3.2, 0.24, 1.8), CFrame.new(s.x - 1.8, FLOOR_TOP + 3.12, -51.4), Color3.fromRGB(218, 198, 160), Enum.Material.Wood)
	mk(m, "StainlessGrill", Vector3.new(6.8, 3.2, 2.6), CFrame.new(s.x - 4.2, FLOOR_TOP + 1.6, -58.3), steelC, Enum.Material.Metal)
	mk(m, "GrillTop", Vector3.new(6.2, 0.24, 2.0), CFrame.new(s.x - 4.2, FLOOR_TOP + 3.32, -58.3), darkSteel, Enum.Material.DiamondPlate)
	mk(m, "GrillBurnerGlow", Vector3.new(5.4, 0.18, 0.4), CFrame.new(s.x - 4.2, FLOOR_TOP + 3.53, -58.3), Color3.fromRGB(255, 116, 36), Enum.Material.Neon, true)
	mk(m, "DeepFryer", Vector3.new(4.4, 3.2, 2.6), CFrame.new(s.x + 2.2, FLOOR_TOP + 1.6, -58.3), steelC, Enum.Material.Metal)
	mk(m, "FryerOil", Vector3.new(3.6, 0.22, 1.8), CFrame.new(s.x + 2.2, FLOOR_TOP + 3.31, -58.3), Color3.fromRGB(204, 148, 36), Enum.Material.SmoothPlastic, true)
	mk(m, "ExhaustHood", Vector3.new(12.2, 2.2, 3.2), CFrame.new(s.x - 1.0, FLOOR_TOP + 7.8, -58.0), Color3.fromRGB(154, 160, 168), Enum.Material.Metal)
	mk(m, "WalkInFridge", Vector3.new(2.2, 7.6, 6.2), CFrame.new(s.x - 10.7, FLOOR_TOP + 3.8, -53.8), Color3.fromRGB(184, 190, 196), Enum.Material.Metal)
	mk(m, "FridgeHandle", Vector3.new(0.28, 1.6, 0.35), CFrame.new(s.x - 9.48, FLOOR_TOP + 3.8, -52.2), darkSteel, Enum.Material.Metal, true)
	-- Rear staff doorway frame on east back wall
	mk(m, "BackDoorFrame", Vector3.new(4.4, 7.8, 0.45), CFrame.new(s.x + 8.6, FLOOR_TOP + 3.9, -59.75), darkSteel, Enum.Material.Metal)
	mk(m, "BackDoorLeaf", Vector3.new(3.8, 7.3, 0.25), CFrame.new(s.x + 8.6, FLOOR_TOP + 3.7, -59.60), Color3.fromRGB(122, 128, 136), Enum.Material.Metal)
	mk(m, "BackExitSign", Vector3.new(2.6, 0.75, 0.25), CFrame.new(s.x + 8.6, FLOOR_TOP + 8.35, -59.65), Color3.fromRGB(224, 42, 42), Enum.Material.Neon, true)
	addAlarmBeacon(m, Vector3.new(s.x + 9.2, 10.8, frontZ - 2.2), "Burger Blitz")
end

local function furnishDonuts(m: Model, s: EnterableSpec, innerD: number, frontZ: number)
	buildTiledFloor(m, s.x, s.z, s.w - 2, innerD, 6, 8, Color3.fromRGB(246, 232, 234), Color3.fromRGB(218, 236, 230), Enum.Material.SmoothPlastic)
	for _, dz in { -7.5, 6.5 } do
		for _, dx in { -6, 6 } do
			addCeilingLight(m, Vector3.new(s.x + dx, 11.55, s.z + dz), Color3.fromRGB(255, 232, 218), 21, 0.85)
		end
	end
	-- Front pastel bakery café lounge with 4 bistro seating tables & stools
	for _, tz in { -35.4, -40.2 } do
		for _, side in { -1, 1 } do
			local tx = s.x + side * 8.2
			PartUtil.MakePart({ Name = "CafeTableTop", Size = Vector3.new(0.28, 3.0, 3.0), CFrame = CFrame.new(tx, FLOOR_TOP + 2.55, tz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(250, 246, 242), Material = Enum.Material.Marble, Shape = Enum.PartType.Cylinder, Parent = m })
			mk(m, "CafeTablePedestal", Vector3.new(0.45, 2.45, 0.45), CFrame.new(tx, FLOOR_TOP + 1.22, tz), Color3.fromRGB(186, 152, 162), Enum.Material.Metal)
			for _, dz in { -1.9, 1.9 } do
				PartUtil.MakePart({ Name = "CafeStool", Size = Vector3.new(1.5, 1.35, 1.35), CFrame = CFrame.new(tx, FLOOR_TOP + 0.75, tz + dz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(224, 134, 160), Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, Parent = m })
			end
		end
	end
	-- Long bakery counter with twin glass display cases & colorful donuts
	local counterZ = -44.2
	mk(m, "PinkCounter", Vector3.new(14.8, 3.0, 2.2), CFrame.new(s.x, FLOOR_TOP + 1.5, counterZ), Color3.fromRGB(224, 126, 152))
	mk(m, "PinkCounterTop", Vector3.new(15.2, 0.28, 2.6), CFrame.new(s.x, FLOOR_TOP + 3.14, counterZ), Color3.fromRGB(248, 244, 238), Enum.Material.Marble)
	PartUtil.MakePart({ Name = "DonutCaseL", Size = Vector3.new(5.6, 2.0, 2.0), CFrame = CFrame.new(s.x - 4.0, FLOOR_TOP + 4.28, counterZ + 0.1), Color = Color3.fromRGB(215, 240, 248), Material = Enum.Material.Glass, Transparency = 0.62, Reflectance = 0.22, Parent = m })
	PartUtil.MakePart({ Name = "DonutCaseC", Size = Vector3.new(4.2, 2.0, 2.0), CFrame = CFrame.new(s.x + 1.2, FLOOR_TOP + 4.28, counterZ + 0.1), Color = Color3.fromRGB(215, 240, 248), Material = Enum.Material.Glass, Transparency = 0.62, Reflectance = 0.22, Parent = m })
	local colors = { Color3.fromRGB(242, 112, 158), Color3.fromRGB(116, 68, 42), Color3.fromRGB(248, 206, 92), Color3.fromRGB(118, 218, 172), Color3.fromRGB(132, 168, 244), Color3.fromRGB(246, 236, 214) }
	for i, col in colors do
		PartUtil.MakePart({ Name = "MiniDonut", Size = Vector3.new(0.36, 1.0, 1.0), CFrame = CFrame.new(s.x - 5.9 + ((i - 1) % 3) * 1.9, FLOOR_TOP + (if i <= 3 then 3.55 else 4.35), counterZ + 0.1) * CFrame.Angles(0, 0, math.rad(90)), Color = col, Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	end
	local sign = mk(m, "FreshDonutsSign", Vector3.new(11.6, 2.6, 0.28), CFrame.new(s.x, 8.6, counterZ - 0.6), Color3.fromRGB(38, 24, 34), Enum.Material.Metal, true)
	PartUtil.AddSign(sign, "FRESH DONUTS & COFFEE", Enum.NormalId.Back, Color3.fromRGB(44, 24, 38), Color3.fromRGB(255, 138, 194), 0.05, 8)
	for _, dy in { -1.42, 1.42 } do mk(m, "NeonBar", Vector3.new(11.8, 0.16, 0.2), CFrame.new(s.x, 8.6 + dy, counterZ - 0.42), Color3.fromRGB(255, 128, 188), Enum.Material.Neon, true) end
	addRegisterOrVault(m, Vector3.new(s.x + 5.2, FLOOR_TOP + 3.78, counterZ + 0.1), "Donuts", 110, 45, false)

	-- Rear Baking Room (Z[-60, -47]): stainless prep island, commercial bakery oven, cooling racks & flour sacks
	local steelC = Color3.fromRGB(178, 184, 190)
	mk(m, "BakingIsland", Vector3.new(9.4, 3.0, 3.0), CFrame.new(s.x, FLOOR_TOP + 1.5, -51.8), steelC, Enum.Material.Metal)
	mk(m, "DoughBoard", Vector3.new(4.2, 0.22, 2.0), CFrame.new(s.x, FLOOR_TOP + 3.11, -51.8), Color3.fromRGB(238, 224, 196), Enum.Material.Wood)
	mk(m, "BakeryOven", Vector3.new(8.2, 6.8, 3.2), CFrame.new(s.x - 5.2, FLOOR_TOP + 3.4, -58.2), Color3.fromRGB(152, 158, 166), Enum.Material.Metal)
	mk(m, "OvenWindow", Vector3.new(5.6, 2.2, 0.24), CFrame.new(s.x - 5.2, FLOOR_TOP + 4.4, -56.5), Color3.fromRGB(255, 168, 72), Enum.Material.Neon, true)
	-- Cooling rack with stacked pastry trays
	for _, rx in { s.x + 3.2, s.x + 7.6 } do
		mk(m, "RackFrame", Vector3.new(3.2, 6.2, 2.0), CFrame.new(rx, FLOOR_TOP + 3.1, -58.2), steelC, Enum.Material.Metal)
		for shelf = 1, 3 do
			mk(m, "DonutTray", Vector3.new(2.8, 0.22, 1.7), CFrame.new(rx, FLOOR_TOP + 1.4 * shelf, -58.0), Color3.fromRGB(242, 166, 188), Enum.Material.SmoothPlastic, true)
		end
	end
	for stack = 0, 1 do
		mk(m, "FlourSack", Vector3.new(2.2, 1.1, 3.0), CFrame.new(s.x + 10.2, FLOOR_TOP + 0.55 + stack * 1.12, -52.5), Color3.fromRGB(236, 230, 214), Enum.Material.Fabric)
	end
	addAlarmBeacon(m, Vector3.new(s.x - 9.2, 10.8, frontZ - 2.2), "Donuts")
end

local function furnishCityBank(m: Model, s: EnterableSpec, innerD: number)
	buildTiledFloor(m, s.x, s.z, s.w - 2, innerD, 6, 6, Color3.fromRGB(224, 220, 212), Color3.fromRGB(204, 200, 192), Enum.Material.Marble)
	-- Twin ornate gold chandeliers illuminating the grand marble lobby
	for _, cz in { -37.5, -45.0 } do
		mk(m, "ChandelierRod", Vector3.new(0.28, 1.4, 0.28), CFrame.new(s.x, 11.1, cz), Color3.fromRGB(196, 162, 76), Enum.Material.Metal, true)
		mk(m, "ChandelierRing", Vector3.new(4.4, 0.28, 4.4), CFrame.new(s.x, 10.3, cz), Color3.fromRGB(196, 162, 76), Enum.Material.Metal, true)
		addCeilingLight(m, Vector3.new(s.x, 10.05, cz), Color3.fromRGB(255, 236, 188), 24, 1.10)
	end
	addCeilingLight(m, Vector3.new(s.x, 11.45, -55.4), Color3.fromRGB(255, 224, 148), 26, 1.55)

	-- Marble lobby waiting bench & velvet queue stanchions
	mk(m, "LobbyBench", Vector3.new(6.0, 1.6, 2.0), CFrame.new(s.x + 8.4, FLOOR_TOP + 0.8, -36.5), Color3.fromRGB(82, 44, 34), Enum.Material.Wood)
	for _, sx in { s.x - 9.5, s.x - 5.5, s.x - 1.5 } do
		mk(m, "StanchionPost", Vector3.new(0.32, 3.0, 0.32), CFrame.new(sx, FLOOR_TOP + 1.5, -39.2), Color3.fromRGB(204, 172, 78), Enum.Material.Metal)
	end
	mk(m, "VelvetRope", Vector3.new(8.2, 0.22, 0.22), CFrame.new(s.x - 5.5, FLOOR_TOP + 2.6, -39.2), Color3.fromRGB(148, 28, 34), Enum.Material.Fabric, true)

	-- 3 Teller Counters across Z = -45.5 (leaving clear 7-stud security corridor on East side to the Vault Room)
	local tellerX, tellerZ = s.x - 3.2, -45.5
	mk(m, "TellerDesk", Vector3.new(17.8, 3.4, 2.2), CFrame.new(tellerX, FLOOR_TOP + 1.7, tellerZ), Color3.fromRGB(88, 46, 32), Enum.Material.Wood)
	mk(m, "TellerLedge", Vector3.new(18.2, 0.28, 2.6), CFrame.new(tellerX, FLOOR_TOP + 3.54, tellerZ), Color3.fromRGB(228, 224, 216), Enum.Material.Marble)
	for _, dx in { -5.8, 0, 5.8 } do
		local tx = tellerX + dx
		PartUtil.MakePart({ Name = "TellerGlass", Size = Vector3.new(5.2, 3.6, 0.16), CFrame = CFrame.new(tx, FLOOR_TOP + 5.5, tellerZ + 0.9), Color = Color3.fromRGB(182, 214, 228), Material = Enum.Material.Glass, Transparency = 0.56, Reflectance = 0.22, Parent = m })
		mk(m, "TellerDivider", Vector3.new(0.35, 3.8, 2.2), CFrame.new(tx + 2.75, FLOOR_TOP + 5.6, tellerZ), Color3.fromRGB(196, 162, 76), Enum.Material.Metal)
		mk(m, "TellerRegister", Vector3.new(1.5, 0.85, 1.15), CFrame.new(tx, FLOOR_TOP + 4.10, tellerZ - 0.15), Color3.fromRGB(44, 48, 56), Enum.Material.Metal)
	end

	-- Dedicated Back Vault Room (Z[-60, -50.5], centered around Z=-55) behind steel bars & massive circular vault door
	local vaultWallZ, vaultCenterZ = -50.5, -55.4
	local steelDark, steelBar = Color3.fromRGB(58, 64, 72), Color3.fromRGB(108, 114, 124)
	mk(m, "VaultPartitionW", Vector3.new(9.0, 9.8, 1.0), CFrame.new(s.x - 8.5, FLOOR_TOP + 4.9, vaultWallZ), steelDark, Enum.Material.DiamondPlate)
	mk(m, "VaultPartitionE", Vector3.new(9.0, 9.8, 1.0), CFrame.new(s.x + 8.5, FLOOR_TOP + 4.9, vaultWallZ), steelDark, Enum.Material.DiamondPlate)
	mk(m, "VaultHeader", Vector3.new(26.0, 2.2, 1.2), CFrame.new(s.x, FLOOR_TOP + 8.9, vaultWallZ), steelDark, Enum.Material.Metal)
	for _, i in { -3, -2, 2, 3 } do
		mk(m, "VaultBar", Vector3.new(0.24, 7.8, 0.24), CFrame.new(s.x + i * 1.12, FLOOR_TOP + 3.9, vaultWallZ), steelBar, Enum.Material.Metal)
	end
	-- Heavy circular steel vault door swung open inside the vault archway
	PartUtil.MakePart({ Name = "VaultRoundDoor", Size = Vector3.new(1.1, 6.8, 6.8), CFrame = CFrame.new(s.x + 4.2, FLOOR_TOP + 3.8, vaultWallZ - 2.4) * CFrame.Angles(0, math.rad(28), 0), Color = Color3.fromRGB(84, 90, 98), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	-- Armored gold pedestal + robbable Bank Vault Gold Stack + flanking gold bullion & safety deposit boxes
	mk(m, "VaultPedestal", Vector3.new(5.4, 1.8, 3.0), CFrame.new(s.x, FLOOR_TOP + 0.9, vaultCenterZ), steelDark, Enum.Material.Metal)
	addRegisterOrVault(m, Vector3.new(s.x, FLOOR_TOP + 2.6, vaultCenterZ), "City Bank Vault", 450, 70, true)
	for _, side in { -1, 1 } do
		mk(m, "DepositBoxBank", Vector3.new(6.8, 7.2, 1.6), CFrame.new(s.x + side * 8.2, FLOOR_TOP + 3.6, -59.0), Color3.fromRGB(128, 134, 142), Enum.Material.DiamondPlate)
		mk(m, "ReserveGoldPallet", Vector3.new(3.4, 1.4, 2.2), CFrame.new(s.x + side * 8.8, FLOOR_TOP + 0.7, -55.0), Color3.fromRGB(238, 192, 48), Enum.Material.Metal)
	end
	addAlarmBeacon(m, Vector3.new(s.x, FLOOR_TOP + 9.2, vaultWallZ + 0.65), "City Bank Vault")
end

local function furnishAutoShop(m: Model, s: EnterableSpec, innerD: number, frontZ: number)
	mk(m, "GarageFloor", Vector3.new(s.w - 2, FLOOR_TOP, innerD), CFrame.new(s.x, FLOOR_TOP * 0.5, s.z), Color3.fromRGB(108, 112, 116), Enum.Material.Concrete)
	for _, dz in { -7.5, 6.5 } do
		for _, dx in { -5.8, 5.8 } do
			addCeilingLight(m, Vector3.new(s.x + dx, 11.55, s.z + dz), Color3.fromRGB(232, 242, 255), 22, 0.88)
		end
	end
	-- Double-length hydraulic lift bay with parallel floor rails (top = FLOOR_TOP + 0.22 = 0.87, zero Z-fighting)
	local bayX = s.x + 5.4
	for _, dx in { -2.8, 2.8 } do
		mk(m, "LiftRail", Vector3.new(1.0, 0.22, 18.0), CFrame.new(bayX + dx, FLOOR_TOP + 0.11, -46.5), Color3.fromRGB(218, 168, 36), Enum.Material.DiamondPlate)
	end
	for _, lz in { -40.5, -51.5 } do
		for _, lx in { bayX - 4.0, bayX + 4.0 } do
			mk(m, "LiftPost", Vector3.new(0.9, 9.0, 0.9), CFrame.new(lx, FLOOR_TOP + 4.5, lz), Color3.fromRGB(42, 92, 168), Enum.Material.Metal)
			mk(m, "LiftArm", Vector3.new(2.2, 0.35, 0.5), CFrame.new(lx + (if lx < bayX then 1.2 else -1.2), FLOOR_TOP + 1.4, lz), Color3.fromRGB(224, 174, 42), Enum.Material.Metal)
		end
		mk(m, "LiftBeam", Vector3.new(8.8, 0.55, 0.65), CFrame.new(bayX, FLOOR_TOP + 9.1, lz), Color3.fromRGB(224, 174, 42), Enum.Material.Metal)
	end
	-- Tire racks along east garage wall + red mechanic tool cabinets & workbench along rear wall
	for _, tz in { -37.2, -46.2 } do
		for stack = 0, 2 do
			PartUtil.MakePart({ Name = "Tire", Size = Vector3.new(0.85, 2.4, 2.4), CFrame = CFrame.new(s.x + 11.2, FLOOR_TOP + 0.45 + stack * 0.86, tz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(30, 32, 36), Material = Enum.Material.Rubber, Shape = Enum.PartType.Cylinder, Parent = m })
		end
	end
	for _, cx in { s.x + 2.4, s.x + 8.6 } do
		mk(m, "ToolChest", Vector3.new(4.8, 3.6, 2.2), CFrame.new(cx, FLOOR_TOP + 1.8, -58.6), Color3.fromRGB(186, 38, 34), Enum.Material.Metal)
		mk(m, "ToolChestTop", Vector3.new(4.9, 0.3, 2.3), CFrame.new(cx, FLOOR_TOP + 3.75, -58.6), Color3.fromRGB(232, 184, 42), Enum.Material.Metal)
	end
	mk(m, "Workbench", Vector3.new(11.6, 0.32, 2.2), CFrame.new(s.x + 5.5, FLOOR_TOP + 5.8, -59.0), Color3.fromRGB(68, 74, 82), Enum.Material.DiamondPlate, true)
	PartUtil.MakePart({ Name = "AirCompressor", Size = Vector3.new(4.6, 2.2, 2.2), CFrame = CFrame.new(s.x - 10.6, FLOOR_TOP + 2.3, -58.2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(42, 102, 176), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	-- Front-West parts counter (robbable register) + rear manager office desk & chair
	mk(m, "ShopCounter", Vector3.new(8.2, 3.0, 2.2), CFrame.new(s.x - 7.6, FLOOR_TOP + 1.5, -42.2), Color3.fromRGB(58, 64, 72), Enum.Material.Metal)
	mk(m, "ShopCounterTop", Vector3.new(8.6, 0.28, 2.6), CFrame.new(s.x - 7.6, FLOOR_TOP + 3.14, -42.2), Color3.fromRGB(194, 148, 86), Enum.Material.Wood)
	addRegisterOrVault(m, Vector3.new(s.x - 7.6, FLOOR_TOP + 3.78, -42.0), "Auto Shop", 160, 45, false)
	mk(m, "OfficeDesk", Vector3.new(5.6, 2.8, 2.6), CFrame.new(s.x - 7.6, FLOOR_TOP + 1.4, -52.8), Color3.fromRGB(122, 86, 56), Enum.Material.Wood)
	mk(m, "OfficeMonitor", Vector3.new(1.8, 1.3, 0.25), CFrame.new(s.x - 7.6, FLOOR_TOP + 3.55, -53.2), Color3.fromRGB(62, 198, 142), Enum.Material.Neon, true)
	mk(m, "OfficeChair", Vector3.new(2.0, 2.8, 2.0), CFrame.new(s.x - 7.6, FLOOR_TOP + 1.4, -55.4), Color3.fromRGB(40, 44, 52), Enum.Material.Fabric)
	addAlarmBeacon(m, Vector3.new(s.x - 2.0, 10.8, frontZ - 2.2), "Auto Shop")
end

local function furnishPawnLoans(m: Model, s: EnterableSpec, innerD: number, frontZ: number)
	-- Warm wood-plank floor across X[28,56], Z[32,56] (front door faces North at frontZ = 31)
	buildTiledFloor(m, s.x, s.z, s.w - 2, innerD, 6, 6, Color3.fromRGB(118, 84, 56), Color3.fromRGB(104, 74, 48), Enum.Material.WoodPlanks)
	for _, dz in { -5.5, 5.5 } do
		for _, dx in { -6.5, 6.5 } do
			addCeilingLight(m, Vector3.new(s.x + dx, 11.55, s.z + dz), Color3.fromRGB(255, 226, 178), 21, 0.82)
		end
	end

	-- Flanking hardwood & glass display cases filled with gold watches, rings, cameras & gadgets
	local woodDark, velvetC, goldC = Color3.fromRGB(76, 46, 32), Color3.fromRGB(116, 26, 34), Color3.fromRGB(238, 196, 62)
	for _, side in { -1, 1 } do
		local cx = s.x + side * 8.6
		local cz = frontZ + 7.6
		mk(m, "DisplayCaseBase", Vector3.new(6.8, 2.6, 2.4), CFrame.new(cx, FLOOR_TOP + 1.3, cz), woodDark, Enum.Material.Wood)
		mk(m, "DisplayVelvet", Vector3.new(6.2, 0.22, 1.9), CFrame.new(cx, FLOOR_TOP + 2.71, cz), velvetC, Enum.Material.Fabric, true)
		PartUtil.MakePart({ Name = "DisplayCaseGlass", Size = Vector3.new(6.6, 1.6, 2.2), CFrame = CFrame.new(cx, FLOOR_TOP + 3.62, cz), Color = Color3.fromRGB(196, 228, 238), Material = Enum.Material.Glass, Transparency = 0.58, Reflectance = 0.24, Parent = m })
		-- Gold watches & gadgets inside glass display case
		for itemIdx = -2, 2 do
			local ix = cx + itemIdx * 1.15
			local isGold = (itemIdx + side) % 2 == 0
			mk(m, "PawnItem", Vector3.new(0.65, 0.34, 0.65), CFrame.new(ix, FLOOR_TOP + 3.0, cz), if isGold then goldC else Color3.fromRGB(54, 62, 74), Enum.Material.Metal, true)
			if isGold then
				mk(m, "WatchFace", Vector3.new(0.35, 0.14, 0.35), CFrame.new(ix, FLOOR_TOP + 3.25, cz), Color3.fromRGB(255, 232, 138), Enum.Material.Neon, true)
			end
		end
		-- Wall antique/guitar display shelf on East & West side walls
		local wx = s.x + side * (s.w * 0.5 - 1.6)
		mk(m, "SideWallShelf", Vector3.new(1.0, 0.3, 8.0), CFrame.new(wx, FLOOR_TOP + 4.4, frontZ + 8.5), woodDark, Enum.Material.Wood)
		mk(m, "VintageRadio", Vector3.new(0.8, 1.1, 1.8), CFrame.new(wx, FLOOR_TOP + 5.1, frontZ + 6.5), Color3.fromRGB(142, 74, 48), Enum.Material.Wood, true)
		mk(m, "TrophyCup", Vector3.new(0.7, 1.4, 0.7), CFrame.new(wx, FLOOR_TOP + 5.25, frontZ + 10.5), goldC, Enum.Material.Metal, true)
	end

	-- Iron Pawn Cage Counter across Z = 47.0 (leaving open 5.5-stud walkable side corridor on East)
	local counterX, counterZ = s.x - 2.0, frontZ + 16.0
	local ironC = Color3.fromRGB(48, 52, 58)
	mk(m, "PawnCounterBase", Vector3.new(18.0, 3.2, 2.4), CFrame.new(counterX, FLOOR_TOP + 1.6, counterZ), woodDark, Enum.Material.Wood)
	mk(m, "PawnCounterTop", Vector3.new(18.4, 0.28, 2.8), CFrame.new(counterX, FLOOR_TOP + 3.34, counterZ), Color3.fromRGB(68, 66, 64), Enum.Material.Granite)
	mk(m, "PawnCageHeader", Vector3.new(18.4, 0.6, 0.6), CFrame.new(counterX, FLOOR_TOP + 8.6, counterZ - 0.9), ironC, Enum.Material.Metal)
	-- Iron security cage bars with open transaction window right in front of the register
	for barIdx = -7, 7 do
		local bx = counterX + barIdx * 1.18
		if math.abs(barIdx) > 1 then
			mk(m, "PawnCageBar", Vector3.new(0.18, 5.1, 0.18), CFrame.new(bx, FLOOR_TOP + 6.0, counterZ - 0.9), ironC, Enum.Material.Metal)
		else
			mk(m, "PawnCageBarTop", Vector3.new(0.18, 1.9, 0.18), CFrame.new(bx, FLOOR_TOP + 7.6, counterZ - 0.9), ironC, Enum.Material.Metal)
		end
	end
	local pawnSign = mk(m, "PawnInteriorSign", Vector3.new(13.2, 2.0, 0.28), CFrame.new(counterX, FLOOR_TOP + 9.8, counterZ - 0.8), Color3.fromRGB(36, 22, 22), Enum.Material.Metal, true)
	PartUtil.AddSign(pawnSign, "CASH FOR GOLD  |  PAWN & LOANS", Enum.NormalId.Front, Color3.fromRGB(42, 22, 22), Color3.fromRGB(246, 206, 98), 0.12, 8)
	-- Robbable Cash Register (facing North -1 toward customer)
	addRegisterOrVault(m, Vector3.new(counterX, FLOOR_TOP + 3.98, counterZ - 0.15), "Pawn & Loans", 175, 50, false, -1)

	-- Back Weapon Display Rack mounted along South back wall (Z = 55.2) + Floor Safe
	local rackZ = frontZ + innerD + 0.1
	mk(m, "WeaponRackBoard", Vector3.new(12.6, 6.2, 0.38), CFrame.new(counterX, FLOOR_TOP + 5.2, rackZ), Color3.fromRGB(42, 46, 52), Enum.Material.DiamondPlate)
	mk(m, "WeaponRackTrim", Vector3.new(13.0, 0.35, 0.55), CFrame.new(counterX, FLOOR_TOP + 8.35, rackZ - 0.08), woodDark, Enum.Material.Wood)
	for row = 0, 2 do
		local ry = FLOOR_TOP + 3.4 + row * 1.8
		mk(m, "WeaponPegBar", Vector3.new(11.4, 0.18, 0.45), CFrame.new(counterX, ry - 0.25, rackZ - 0.25), ironC, Enum.Material.Metal, true)
		for slot = -1, 1, 2 do
			local wx = counterX + slot * 3.0
			mk(m, "DisplayBarrel", Vector3.new(4.2, 0.24, 0.24), CFrame.new(wx + 0.5, ry + 0.18, rackZ - 0.35), Color3.fromRGB(32, 36, 42), Enum.Material.Metal, true)
			mk(m, "DisplayStock", Vector3.new(1.8, 0.42, 0.26), CFrame.new(wx - 2.0, ry + 0.05, rackZ - 0.35), Color3.fromRGB(118, 72, 42), Enum.Material.Wood, true)
		end
	end
	mk(m, "PawnFloorSafe", Vector3.new(3.2, 3.6, 2.8), CFrame.new(s.x - 11.4, FLOOR_TOP + 1.8, rackZ - 1.6), ironC, Enum.Material.Metal)
	mk(m, "SafeDial", Vector3.new(0.7, 0.7, 0.25), CFrame.new(s.x - 11.4, FLOOR_TOP + 2.2, rackZ - 3.08), goldC, Enum.Material.Metal, true)
	addAlarmBeacon(m, Vector3.new(s.x + 10.2, 10.8, frontZ + 2.2), "Pawn & Loans")
end

local function furnishMetroGym(m: Model, s: EnterableSpec, innerD: number, frontZ: number)
	-- Dark athletic rubber-mat floor across X[67,93], Z[32,56] (front door faces North at frontZ = 31)
	buildTiledFloor(m, s.x, s.z, s.w - 2, innerD, 6, 6, Color3.fromRGB(44, 48, 54), Color3.fromRGB(52, 56, 64), Enum.Material.Rubber)
	for _, dz in { -5.5, 5.5 } do
		for _, dx in { -6.0, 6.0 } do
			addCeilingLight(m, Vector3.new(s.x + dx, 11.55, s.z + dz), Color3.fromRGB(232, 244, 255), 22, 0.88)
		end
	end

	-- Front-West Athletic Check-In Desk + Robbable Cash Register (clear of center doorway)
	local deskX, deskZ = s.x - 7.8, frontZ + 6.4
	local orangeC, darkSteel = Color3.fromRGB(196, 102, 42), Color3.fromRGB(36, 40, 46)
	mk(m, "GymCheckinDesk", Vector3.new(7.4, 3.0, 2.2), CFrame.new(deskX, FLOOR_TOP + 1.5, deskZ), darkSteel, Enum.Material.Metal)
	mk(m, "DeskAccent", Vector3.new(7.5, 0.35, 0.16), CFrame.new(deskX, FLOOR_TOP + 2.4, deskZ - 1.12), orangeC, Enum.Material.SmoothPlastic, true)
	mk(m, "GymDeskTop", Vector3.new(7.8, 0.28, 2.6), CFrame.new(deskX, FLOOR_TOP + 3.14, deskZ), Color3.fromRGB(228, 232, 236), Enum.Material.Marble)
	local gymSign = mk(m, "GymWallSign", Vector3.new(7.2, 1.8, 0.24), CFrame.new(deskX - 4.7, FLOOR_TOP + 7.2, deskZ + 1.0) * CFrame.Angles(0, math.rad(90), 0), darkSteel, Enum.Material.Metal, true)
	PartUtil.AddSign(gymSign, "METRO ATHLETIC", Enum.NormalId.Back, Color3.fromRGB(24, 28, 36), Color3.fromRGB(242, 174, 86), 0.12, 6)
	addRegisterOrVault(m, Vector3.new(deskX, FLOOR_TOP + 3.78, deskZ - 0.1), "Metro Gym", 130, 45, false, -1)

	-- 3 Treadmills along the Front-East cardio zone (Z = 35.4, 39.2, 43.0)
	for i = 0, 2 do
		local tx, tz = s.x + 8.6, frontZ + 4.6 + i * 3.8
		mk(m, "TreadmillDeck", Vector3.new(4.6, 0.48, 2.1), CFrame.new(tx, FLOOR_TOP + 0.24, tz), Color3.fromRGB(32, 34, 38), Enum.Material.Rubber)
		mk(m, "TreadmillBelt", Vector3.new(4.0, 0.22, 1.5), CFrame.new(tx - 0.1, FLOOR_TOP + 0.59, tz), Color3.fromRGB(24, 26, 30), Enum.Material.SmoothPlastic, true)
		mk(m, "TreadmillUpright", Vector3.new(0.45, 3.4, 2.0), CFrame.new(tx + 2.0, FLOOR_TOP + 1.8, tz), darkSteel, Enum.Material.Metal)
		mk(m, "TreadmillConsole", Vector3.new(0.7, 1.1, 1.8), CFrame.new(tx + 1.75, FLOOR_TOP + 3.6, tz) * CFrame.Angles(0, 0, math.rad(-20)), Color3.fromRGB(54, 198, 174), Enum.Material.Neon, true)
	end

	-- Raised Boxing Ring with Canvas Mat, Corner Posts & 3 Rope Tiers (South-West floor area)
	local ringX, ringZ, ringSize = s.x - 4.0, frontZ + 17.6, 11.4
	local ringTop = FLOOR_TOP + 1.6
	mk(m, "RingPlatform", Vector3.new(ringSize, 1.6, ringSize), CFrame.new(ringX, FLOOR_TOP + 0.8, ringZ), Color3.fromRGB(36, 44, 62), Enum.Material.Fabric)
	mk(m, "RingCanvas", Vector3.new(ringSize - 0.4, 0.22, ringSize - 0.4), CFrame.new(ringX, ringTop + 0.11, ringZ), Color3.fromRGB(218, 214, 204), Enum.Material.Fabric)
	mk(m, "RingStep", Vector3.new(3.2, 0.8, 1.4), CFrame.new(ringX, FLOOR_TOP + 0.4, ringZ - ringSize * 0.5 - 0.7), darkSteel, Enum.Material.DiamondPlate)
	local postOff = ringSize * 0.5 - 0.45
	local cornerSpecs = {
		{ -1, -1, Color3.fromRGB(196, 42, 42) },
		{ 1, 1, Color3.fromRGB(42, 92, 186) },
		{ -1, 1, Color3.fromRGB(224, 224, 220) },
		{ 1, -1, Color3.fromRGB(224, 224, 220) },
	}
	for _, cp in cornerSpecs do
		mk(m, "RingCornerPost", Vector3.new(0.65, 4.8, 0.65), CFrame.new(ringX + cp[1] * postOff, ringTop + 2.4, ringZ + cp[2] * postOff), cp[3], Enum.Material.SmoothPlastic)
	end
	local ropeColors = { Color3.fromRGB(196, 42, 42), Color3.fromRGB(232, 232, 228), Color3.fromRGB(42, 92, 186) }
	for tier, col in ropeColors do
		local ry = ringTop + 1.2 + tier * 1.1
		for _, side in { -1, 1 } do
			mk(m, "RingRopeX", Vector3.new(ringSize - 0.9, 0.16, 0.16), CFrame.new(ringX, ry, ringZ + side * postOff), col, Enum.Material.Fabric, true)
			mk(m, "RingRopeZ", Vector3.new(0.16, 0.16, ringSize - 0.9), CFrame.new(ringX + side * postOff, ry, ringZ), col, Enum.Material.Fabric, true)
		end
	end

	-- Dumbbell Rack, Wall Mirror & 2 Weight Benches with Barbells (South-East free-weights zone)
	local eastWallX = s.x + s.w * 0.5 - 1.3
	PartUtil.MakePart({ Name = "GymWallMirror", Size = Vector3.new(0.18, 5.4, 9.6), CFrame = CFrame.new(eastWallX + 0.15, FLOOR_TOP + 4.8, frontZ + 19.0), Color = Color3.fromRGB(178, 206, 218), Material = Enum.Material.Glass, Reflectance = 0.62, Parent = m })
	mk(m, "DumbbellRack", Vector3.new(1.8, 2.4, 8.6), CFrame.new(eastWallX - 1.0, FLOOR_TOP + 1.2, frontZ + 19.0), darkSteel, Enum.Material.Metal)
	for dIdx = 0, 4 do
		local dz = frontZ + 15.6 + dIdx * 1.7
		for _, yOff in { 1.4, 2.55 } do
			mk(m, "DumbbellBar", Vector3.new(1.1, 0.22, 0.22), CFrame.new(eastWallX - 1.0, FLOOR_TOP + yOff, dz), Color3.fromRGB(184, 188, 194), Enum.Material.Metal, true)
			for _, side in { -0.45, 0.45 } do
				PartUtil.MakePart({ Name = "DumbbellWeight", Size = Vector3.new(0.28, 0.62, 0.62), CFrame = CFrame.new(eastWallX - 1.0 + side, FLOOR_TOP + yOff, dz), Color = Color3.fromRGB(28, 30, 34), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
			end
		end
	end
	for _, bz in { frontZ + 16.4, frontZ + 21.4 } do
		local bx = s.x + 6.4
		mk(m, "WeightBenchPad", Vector3.new(4.4, 0.45, 1.4), CFrame.new(bx, FLOOR_TOP + 1.45, bz), Color3.fromRGB(32, 34, 38), Enum.Material.Fabric)
		mk(m, "WeightBenchFrame", Vector3.new(3.8, 1.2, 0.9), CFrame.new(bx, FLOOR_TOP + 0.6, bz), darkSteel, Enum.Material.Metal)
		mk(m, "BenchRackUpright", Vector3.new(0.35, 3.2, 2.2), CFrame.new(bx - 1.7, FLOOR_TOP + 1.6, bz), orangeC, Enum.Material.Metal)
		mk(m, "BarbellShaft", Vector3.new(0.22, 0.22, 4.8), CFrame.new(bx - 1.7, FLOOR_TOP + 3.25, bz), Color3.fromRGB(192, 196, 202), Enum.Material.Metal, true)
		for _, pSide in { -1.9, 1.9 } do
			PartUtil.MakePart({ Name = "BarbellPlate", Size = Vector3.new(0.34, 1.35, 1.35), CFrame = CFrame.new(bx - 1.7, FLOOR_TOP + 3.25, bz + pSide) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(26, 28, 32), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
		end
	end
	addAlarmBeacon(m, Vector3.new(s.x - 10.0, 10.8, frontZ + 2.2), "Metro Gym")
end

function StoreInteriorBuilder.BuildEnterableShell(m: Model, s: EnterableSpec, baseY: number, frontZ: number)
	local depth = s.depth or 16
	local halfD, innerD = depth * 0.5, depth - 2.0
	local backZ, wallZ, midY, upperH = s.z - s.facing * halfD, frontZ - s.facing * 0.5, baseY + GROUND_H * 0.5, s.h - 12.0
	local wallH, wallMidY = GROUND_H + baseY, (GROUND_H + baseY) * 0.5
	mk(m, "BackWall", Vector3.new(s.w, wallH, 1.0), CFrame.new(s.x, wallMidY, backZ + s.facing * 0.5), s.wallC, s.material)
	mk(m, "LeftWall", Vector3.new(1.0, wallH, innerD), CFrame.new(s.x - s.w * 0.5 + 0.5, wallMidY, s.z), s.wallC, s.material)
	mk(m, "RightWall", Vector3.new(1.0, wallH, innerD), CFrame.new(s.x + s.w * 0.5 - 0.5, wallMidY, s.z), s.wallC, s.material)
	mk(m, "CeilingSlab", Vector3.new(s.w, 0.8, depth), CFrame.new(s.x, baseY + GROUND_H + 0.4, s.z), Color3.fromRGB(224, 222, 216), Enum.Material.Concrete)
	mk(m, "UpperBody", Vector3.new(s.w, upperH, depth), CFrame.new(s.x, baseY + 12.0 + upperH * 0.5, s.z), s.wallC, s.material)
	local lintelH = (baseY + GROUND_H) - (FLOOR_TOP + DOOR_H)
	local lintelY = FLOOR_TOP + DOOR_H + lintelH * 0.5
	if s.enterable == "AutoShop" then
		local doorX, bayX, bayW = s.x - 7.0, s.x + 5.5, 11.0
		mk(m, "FrontPillarL", Vector3.new(3.5, GROUND_H, 1.0), CFrame.new(s.x - 12.25, midY, wallZ), s.wallC, s.material)
		mk(m, "FrontPillarM", Vector3.new(3.5, GROUND_H, 1.0), CFrame.new(s.x - 1.75, midY, wallZ), s.wallC, s.material)
		mk(m, "FrontPillarR", Vector3.new(3.0, GROUND_H, 1.0), CFrame.new(s.x + 12.5, midY, wallZ), s.wallC, s.material)
		mk(m, "DoorLintelWall", Vector3.new(DOOR_W, lintelH, 1.0), CFrame.new(doorX, lintelY, wallZ), s.wallC, s.material)
		mk(m, "BayLintelWall", Vector3.new(bayW, lintelH, 1.0), CFrame.new(bayX, lintelY, wallZ), s.wallC, s.material)
		addSlidingGlassDoors(m, doorX, frontZ, s.facing, "Auto Shop")
		local rollupCF = CFrame.new(bayX, FLOOR_TOP + DOOR_H * 0.5, wallZ)
		local rollup = mk(m, "GarageRollup", Vector3.new(bayW - 0.3, DOOR_H - 0.1, 0.24), rollupCF, Color3.fromRGB(112, 118, 124), Enum.Material.DiamondPlate)
		local bayTrig = PartUtil.MakePart({ Name = "GarageTrigger", Size = Vector3.new(8.0, 4.0, 1.8), CFrame = CFrame.new(bayX, FLOOR_TOP + 3.6, frontZ), Color = Color3.fromRGB(40, 44, 50), Transparency = 1, CanCollide = false, CastShadow = false, Parent = m })
		wireSlidingDoor(bayTrig, { { Part = rollup, Closed = rollupCF, Open = rollupCF + Vector3.new(0, 8.2, 0) } }, "Auto Shop Bay", "Open Garage", "Close Garage")
	else
		local sideW = (s.w - DOOR_W) * 0.5
		mk(m, "DoorLintelWall", Vector3.new(DOOR_W, lintelH, 1.0), CFrame.new(s.x, lintelY, wallZ), s.wallC, s.material)
		addWindowWallSection(m, s, s.x - (DOOR_W * 0.5 + sideW * 0.5), sideW, baseY, wallZ)
		addWindowWallSection(m, s, s.x + (DOOR_W * 0.5 + sideW * 0.5), sideW, baseY, wallZ)
		addSlidingGlassDoors(m, s.x, frontZ, s.facing, s.sign, s.enterable == "BurgerBlitz")
	end
	if s.enterable == "BurgerBlitz" then furnishBurgerBlitz(m, s, innerD, frontZ)
	elseif s.enterable == "Donuts" then furnishDonuts(m, s, innerD, frontZ)
	elseif s.enterable == "CityBank" then furnishCityBank(m, s, innerD)
	elseif s.enterable == "AutoShop" then furnishAutoShop(m, s, innerD, frontZ)
	elseif s.enterable == "PawnLoans" then furnishPawnLoans(m, s, innerD, frontZ)
	elseif s.enterable == "MetroGym" then furnishMetroGym(m, s, innerD, frontZ) end
end

return StoreInteriorBuilder
