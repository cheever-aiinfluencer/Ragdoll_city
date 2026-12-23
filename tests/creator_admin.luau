--!strict
-- Deterministic Lune tests for server-authoritative CreatorAdminService (auth, clamping, self-kick guard, sanitization, spawner).

return function(test: any, loadModuleFromPath: any, roblox: any, assertEq: any)
	local function makeSig()
		local fns: { (...any) -> () } = {}
		local s = {}
		function s:Connect(fn: (...any) -> ()) table.insert(fns, fn); return { Disconnect = function() end } end
		function s:Fire(...: any) for _, fn in table.clone(fns) do fn(...) end end
		return s
	end

	local function makeHarness(isStudio: boolean, creatorId: number)
		local nowClock = 100.0
		local activePlayers: { any } = {}
		local toastsClient: { { any } }, toastsAll: { { any } } = {}, {}
		local toastRemote = {
			FireClient = function(_, p: any, msg: string, acc: string) table.insert(toastsClient, { p, msg, acc }) end,
			FireAllClients = function(_, msg: string, acc: string) table.insert(toastsAll, { msg, acc }) end,
		}
		local remotesStub = {
			Names = { ToastEvent = "ToastEvent" },
			get = function(n: string) assertEq(n, "ToastEvent"); return toastRemote end,
		}
		local moveBlocks = loadModuleFromPath("src/shared/FighterMoveBlocks.luau", {})
		local fighterMoves = loadModuleFromPath("src/shared/FighterMoves.luau", {
			script = { Parent = { WaitForChild = function(_, n: string) return n end } },
			require = function(k: string) if k == "FighterMoveBlocks" then return moveBlocks end error("Unexpected: " .. tostring(k)) end,
		})
		local gameConfigStub = {
			Toys = { Order = { "TetherRope", "BaseballBat", "Pistol9mm", "Balloon" } },
			Breaches = { Catalog = { ZeroGOutage = { Name = "Zero-G" }, MeteorStrike = { Name = "Meteor" } } },
		}
		local playersSvc: any = {
			PlayerAdded = makeSig(),
			PlayerRemoving = makeSig(),
			GetPlayers = function() return activePlayers end,
			GetPlayerByUserId = function(_, uid: number)
				for _, p in activePlayers do if p.UserId == uid then return p end end
				return nil
			end,
		}
		local sharedStub = { WaitForChild = function(_, n: string) return n end }
		local workspaceMock: any = { Gravity = 196.2 }
		local fakeGame: any = {
			CreatorType = roblox.Enum.CreatorType.User,
			CreatorId = creatorId,
			GetService = function(_, svc: string)
				if svc == "Players" then return playersSvc
				elseif svc == "ReplicatedStorage" then return { WaitForChild = function(_, n: string) return if n == "Shared" then sharedStub else n end }
				elseif svc == "RunService" then return { IsStudio = function() return isStudio end }
				elseif svc == "TextService" then return { FilterStringAsync = function() error("studio") end }
				elseif svc == "Workspace" then return workspaceMock end
				return {}
			end,
		}
		local mod = loadModuleFromPath("src/server/LiveOps/CreatorAdminService.luau", {
			game = fakeGame,
			os = { clock = function() return nowClock end, time = os.time },
			require = function(key: string)
				if key == "GameConfig" then return gameConfigStub
				elseif key == "FighterMoves" then return fighterMoves
				elseif key == "Remotes" then return remotesStub end
				error("Unexpected require: " .. tostring(key))
			end,
		})
		local function addPlayer(uid: number, name: string)
			local attrs: { [string]: any } = {}
			local p: any = {
				UserId = uid, Name = name, Parent = playersSvc, KickedReason = nil,
				GetAttribute = function(_, k: string) return attrs[k] end,
				SetAttribute = function(_, k: string, v: any) attrs[k] = v end,
				Kick = function(self: any, r: string) self.KickedReason = r end,
			}
			table.insert(activePlayers, p)
			return p
		end
		return mod, addPlayer, function(dt: number) nowClock += dt end, toastsAll, workspaceMock
	end

	test("CreatorAdminService enforces strict creator/solo-studio authorization and rejects guests", function()
		local admin, addPlayer = makeHarness(false, 777)
		local creator = addPlayer(777, "Owner")
		local guest = addPlayer(999, "Guest")
		admin.Init({})
		assertEq(creator:GetAttribute("IsCityAdmin"), true)
		assertEq(guest:GetAttribute("IsCityAdmin"), false)
		local okGuest, msgGuest = admin.HandleRequest(guest, "GiveCash", { Amount = 500 })
		assertEq(okGuest, false)
		assertEq(msgGuest, "Creator access required")
	end)

	test("CreatorAdminService clamps Cash/XP, prevents self/creator kick, sanitizes broadcasts, and validates spawns", function()
		local admin, addPlayer, advance, toastsAll, workspaceMock = makeHarness(false, 777)
		local creator = addPlayer(777, "Owner")
		local guest = addPlayer(888, "TargetGuest")
		local cashGiven, xpGiven, unlockedToys, unlockedPerks, spawnedVeh = 0, 0, 0, 0, ""
		local lastGravity = 100
		admin.Init({
			ProfileService = {
				AddCash = function(_, amt: number) cashGiven += amt end,
				UnlockToy = function() unlockedToys += 1 end,
				UnlockPerk = function() unlockedPerks += 1 end,
			},
			StuntClipboard = { AwardCash = function() end, SyncPlayer = function() end },
			FighterMovesService = { AwardXp = function(_, amt: number) xpGiven += amt end, SyncPlayer = function() end },
			SandboxRulesService = { SetRule = function(k: string, v: any) if k == "GravityPercent" then lastGravity = v end end },
			VehicleFactory = { SpawnVehicle = function(vId: string) spawnedVeh = vId; return { SetAttribute = function() end } end },
			ChaosBreachService = { TriggerBreach = function() return true end, StopActiveBreach = function() end },
		})

		-- Cash clamps to 50000 and rejects NaN
		local ok1 = admin.HandleRequest(creator, "GiveCash", { TargetUserId = 888, Amount = 999999 })
		assertEq(ok1, true); assertEq(cashGiven, 50000)
		advance(1.0)
		local okBad = admin.HandleRequest(creator, "GiveCash", { TargetUserId = 888, Amount = 0 / 0 })
		assertEq(okBad, false)

		-- XP clamps to 2000
		advance(1.0)
		local okXp = admin.HandleRequest(creator, "GiveXp", { TargetUserId = 888, Amount = 99999 })
		assertEq(okXp, true); assertEq(xpGiven, 2000)

		-- UnlockAll grants all toys & all 4 fighter moves
		advance(1.0)
		local okUnlock = admin.HandleRequest(creator, "UnlockAll", { TargetUserId = 888 })
		assertEq(okUnlock, true); assertEq(unlockedToys, 4); assertEq(unlockedPerks, 4)

		-- Self-kick rejected; guest kick allowed
		advance(1.0)
		local okSelfKick = admin.HandleRequest(creator, "KickPlayer", { TargetUserId = 777 })
		assertEq(okSelfKick, false); assertEq(creator.KickedReason, nil)
		advance(1.0)
		local okGuestKick = admin.HandleRequest(creator, "KickPlayer", { TargetUserId = 888, Reason = "Test\nKick" })
		assertEq(okGuestKick, true); assertEq(guest.KickedReason, "Test Kick")

		-- Announcement sanitizes control chars & clamps length <= 80
		advance(3.0)
		local longMsg = string.rep("A", 120) .. "\n\t!"
		local okAnn = admin.HandleRequest(creator, "Announce", { Text = longMsg })
		assertEq(okAnn, true)
		assert(#toastsAll >= 1 and #toastsAll[#toastsAll][1] <= 92, "Broadcast must be length-clamped")

		-- Gravity clamps to [25, 150] & invalid vehicle rejected
		advance(1.0)
		assertEq(admin.HandleRequest(creator, "SetGravity", { Percent = 5 }), true)
		assertEq(lastGravity, 25)
		advance(1.0)
		assertEq(admin.HandleRequest(creator, "SpawnVehicle", { VehicleId = "FakeTank" }), false)
		advance(1.0)
		assertEq(admin.HandleRequest(creator, "SpawnVehicle", { VehicleId = "SuperCar" }), true)
		assertEq(spawnedVeh, "SuperCar")
		assert(workspaceMock.Gravity == 196.2)
	end)
end
