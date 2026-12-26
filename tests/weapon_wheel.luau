--!strict
-- Deterministic Lune unit tests for 6-slice WeaponWheelLogic (radial sector math, deadzone, owned/trial/Fists filtering, sub-weapon wrap).

return function(test: any, loadModuleFromPath: any, _roblox: any, assertEq: any)
	local Logic = loadModuleFromPath("src/client/Slice2UI/WeaponWheelLogic.luau", {})

	local sampleOrder = { "BaseballBat", "Crowbar", "Pistol9mm", "Shotgun", "Grenade", "PortalGun", "TetherRope" }
	local sampleCatalog = {
		BaseballBat = { Name = "Baseball Bat", Category = "Melee", Damage = 26, Range = 9 },
		Crowbar = { Name = "Crowbar", Category = "Melee", Damage = 32, Range = 10 },
		Pistol9mm = { Name = "9mm Pistol", Category = "Guns", Damage = 28, Range = 110 },
		Shotgun = { Name = "Pump Shotgun", Category = "Guns", Damage = 65, Range = 55 },
		Grenade = { Name = "Frag Grenade", Category = "Throwables", Damage = 78, Range = 80 },
		PortalGun = { Name = "Gravity Cannon", Category = "Experimental", Damage = 52, Range = 95 },
		TetherRope = { Name = "Tether Rope", Category = "Gadgets", Damage = 15, Range = 60 },
	}

	test("WeaponWheelLogic.angleToSliceIndex maps all 6 cardinal sectors and respects deadzone", function()
		assertEq(Logic.angleToSliceIndex(0, 0, 40), nil, "Origin must stay in deadzone")
		assertEq(Logic.angleToSliceIndex(25, 25, 40), nil, "Vector shorter than deadzone must return nil")

		-- Screen coords: +X right, +Y down
		assertEq(Logic.angleToSliceIndex(0, -100, 40), 1, "12 o'clock (-90°) -> Gadgets (1)")
		assertEq(Logic.angleToSliceIndex(86, -50, 40), 2, "2 o'clock (-30°) -> Guns (2)")
		assertEq(Logic.angleToSliceIndex(86, 50, 40), 3, "4 o'clock (+30°) -> Throwables (3)")
		assertEq(Logic.angleToSliceIndex(0, 100, 40), 4, "6 o'clock (+90°) -> Experimental (4)")
		assertEq(Logic.angleToSliceIndex(-86, 50, 40), 5, "8 o'clock (+150°) -> Melee (5)")
		assertEq(Logic.angleToSliceIndex(-86, -50, 40), 6, "10 o'clock (-150°) -> Fists (6)")
	end)

	test("WeaponWheelLogic.getOwnedInCategory filters unlocked, trial, and always-owned Fists", function()
		local unlocked = { BaseballBat = true, Pistol9mm = true, TetherRope = true }
		local fists = Logic.getOwnedInCategory("Fists", sampleOrder, sampleCatalog, unlocked, nil)
		assertEq(#fists, 1, "Fists should always contain 1 entry")
		assertEq(fists[1], "Fists", "Fists entry id")

		local guns = Logic.getOwnedInCategory("Guns", sampleOrder, sampleCatalog, unlocked, "Shotgun")
		assertEq(#guns, 2, "Unlocked pistol + trial shotgun")
		assertEq(guns[1], "Pistol9mm")
		assertEq(guns[2], "Shotgun")

		local exp = Logic.getOwnedInCategory("Experimental", sampleOrder, sampleCatalog, unlocked, nil)
		assertEq(#exp, 0, "Locked Experimental category should be empty")
	end)

	test("WeaponWheelLogic.cycleSelection wraps cleanly forward and backward", function()
		assertEq(Logic.cycleSelection({}, nil, 1), nil, "Empty list returns nil")
		assertEq(Logic.cycleSelection({ "Pistol9mm" }, "Pistol9mm", 1), "Pistol9mm", "Single item stays put")

		local list = { "BaseballBat", "Crowbar", "Katana" }
		assertEq(Logic.cycleSelection(list, "BaseballBat", 1), "Crowbar", "Forward step")
		assertEq(Logic.cycleSelection(list, "Katana", 1), "BaseballBat", "Forward wrap")
		assertEq(Logic.cycleSelection(list, "BaseballBat", -1), "Katana", "Backward wrap")
	end)

	test("WeaponWheelLogic.findSliceForToy maps nil/empty/Fists to slice 6 and catalog toys to their category", function()
		assertEq(Logic.findSliceForToy(nil, sampleCatalog), 6, "nil -> Fists (6)")
		assertEq(Logic.findSliceForToy("", sampleCatalog), 6, "empty -> Fists (6)")
		assertEq(Logic.findSliceForToy("Fists", sampleCatalog), 6, "Fists -> 6")
		assertEq(Logic.findSliceForToy("TetherRope", sampleCatalog), 1, "Gadgets -> 1")
		assertEq(Logic.findSliceForToy("Pistol9mm", sampleCatalog), 2, "Guns -> 2")
		assertEq(Logic.findSliceForToy("Grenade", sampleCatalog), 3, "Throwables -> 3")
		assertEq(Logic.findSliceForToy("PortalGun", sampleCatalog), 4, "Experimental -> 4")
		assertEq(Logic.findSliceForToy("BaseballBat", sampleCatalog), 5, "Melee -> 5")
	end)
end
