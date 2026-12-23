--!strict
-- Deterministic Lune tests for Street Brawl AI, Block/Parry/Dodge, Fighter XP/Rank & Anime/FF Special Moves.

return function(test: any, loadModuleFromPath: any, roblox: any, assertEq: any)
	local function makeSig()
		local fns: { (...any) -> () } = {}
		local s = {}
		function s:Connect(fn: (...any) -> ())
			table.insert(fns, fn)
			return { Disconnect = function() end }
		end
		function s:Fire(...: any) for _, fn in table.clone(fns) do fn(...) end end
		return s
	end

	local moveBlocks = loadModuleFromPath("src/shared/FighterMoveBlocks.luau", {})
	local fighterMoves = loadModuleFromPath("src/shared/FighterMoves.luau", {
		script = { Parent = { WaitForChild = function(_, n: string) return n end } },
		require = function(k: string) if k == "FighterMoveBlocks" then return moveBlocks end error("Unexpected: " .. tostring(k)) end,
	})

	-- 1. FighterMoves catalog, composable blocks validation, rank scaling, and v1 ProfileSchema compatibility
	test("FighterMoves ranks, composable blocks, and XP/Cash unlocks are consistent and v1-schema compatible", function()
		assertEq(#fighterMoves.Ranks, 5)
		assertEq(#fighterMoves.Order, 4)
		for _, id in fighterMoves.Order do
			local ok, reason = moveBlocks.ValidateSpec(fighterMoves.Catalog[id])
			assertEq(ok, true, "Built-in move failed validation (" .. id .. "): " .. reason)
		end
		local badOk = moveBlocks.ValidateSpec({ Id = "Bad", Name = "Bad", CooldownSec = 5, Range = 10, Damage = 10, Impulse = 50, UnlockXp = 0, BuyCost = 0, XpReward = 0, Movement = { Kind = "Fly", Forward = 0, Up = 0 }, Delivery = { Kind = "ConeBurst", RagdollSec = 2 }, Vfx = { Preset = "Pillar" } })
		assertEq(badOk, false, "Invalid Movement kind must be rejected")
		local r1, next1 = fighterMoves.GetRankForXp(0)
		assertEq(r1.Rank, 1); assertEq(next1.Rank, 2)
		local r3 = fighterMoves.GetRankForXp(200)
		assertEq(r3.Rank, 3); assert(r3.DamageMult > r1.DamageMult)
		local r5, next5 = fighterMoves.GetRankForXp(999)
		assertEq(r5.Rank, 5); assertEq(next5, nil)

		assertEq(fighterMoves.IsUnlocked(0, {}, "WhirlingVortex"), false)
		assertEq(fighterMoves.IsUnlocked(150, {}, "WhirlingVortex"), true, "XP threshold must unlock move")
		assertEq(fighterMoves.IsUnlocked(0, { FightMove_WhirlingVortex = true }, "WhirlingVortex"), true, "Cash perk must unlock move")
	end)

	-- 2. NpcBrawlHelper: Guard stance, telegraphed wind-up, counter-interrupt, Dodge, Timed Parry & Standard Block
	test("NpcBrawlHelper telegraphs attacks, allows counter-interrupt, and resolves Dodge, Timed Parry, and Block", function()
		local nowClock = 50.0
		local fxEvents: { { kind: string, extra: any } } = {}
		local parriedCount, ragdolledCount = 0, 0
		local toyFxRemote = { FireAllClients = function(_, k: string, _p: any, _d: any, extra: any) table.insert(fxEvents, { kind = k, extra = extra }) end }
		local vfxRemote = { FireAllClients = function() end }
		local remotesStub = {
			Names = { ToyFxEvent = "ToyFxEvent", VfxImpactEvent = "VfxImpactEvent" },
			get = function(n: string) return if n == "ToyFxEvent" then toyFxRemote else vfxRemote end,
		}
		local gameConfigStub = { Melee = { PunchRangeStuds = 7, PunchImpulse = 60, PunchDamage = 15 } }
		local targetAttrs: { [string]: any } = {}
		local playerObj: any = {
			UserId = 1, Name = "Brawler",
			GetAttribute = function(_, k: string) return targetAttrs[k] end,
			SetAttribute = function(_, k: string, v: any) targetAttrs[k] = v end,
		}
		local tHum = { Health = 100, TakeDamage = function(self: any, d: number) self.Health = math.max(0, self.Health - d) end }
		local tRoot = { Position = roblox.Vector3.new(0, 4, 4), CFrame = roblox.CFrame.new(0, 4, 4), AssemblyMass = 5, impulses = 0, ApplyImpulse = function(self: any) self.impulses += 1 end }
		local targetChar: any = {
			Parent = true,
			GetAttribute = function() return nil end,
			SetAttribute = function() end,
			FindFirstChildOfClass = function(_, c: string) return if c == "Humanoid" then tHum else nil end,
		}
		local playersSvc = {
			GetPlayers = function() return { playerObj } end,
			GetPlayerFromCharacter = function(_, ch: any) return if ch == targetChar then playerObj else nil end,
		}
		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "Players" then return playersSvc end
				if svc == "ReplicatedStorage" then return { WaitForChild = function() return { WaitForChild = function(_, n: string) return n end } end } end
				return {}
			end,
		}
		local brawl = loadModuleFromPath("src/server/AI/NpcBrawlHelper.luau", {
			game = fakeGame,
			os = { clock = function() return nowClock end },
			task = { delay = function() end },
			require = function(k: any)
				if k == "GameConfig" then return gameConfigStub end
				if k == "Remotes" then return remotesStub end
				error("Unexpected require: " .. tostring(k))
			end,
		})
		local npcAttrs: { [string]: any } = {}
		local npcModel: any = {
			Parent = true,
			GetAttribute = function(_, k: string) return npcAttrs[k] end,
			SetAttribute = function(_, k: string, v: any) npcAttrs[k] = v end,
		}
		local npcRoot: any = { Position = roblox.Vector3.new(0, 4, 0), CFrame = roblox.CFrame.new(0, 4, 0), AssemblyMass = 5 }
		local npcHum: any = { MoveTo = function() end }
		local cb = {
			Navigation = { MoveTo = function() end, Cancel = function() end },
			RagdollRig = { EnterRagdoll = function() ragdolledCount += 1 end },
			OnPlayerParry = function() parriedCount += 1 end,
		}

		-- Starts windup telegraph cleanly
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assertEq(brawl.IsWindingUp(npcModel), true, "NPC must enter readable wind-up before hitting")
		assertEq(npcAttrs.NpcAttackState, "Windup")
		assertEq(fxEvents[#fxEvents].kind, "FighterWindup")

		-- Counter-interrupt cancels active wind-up
		assertEq(brawl.TryInterrupt(npcModel), true)
		assertEq(brawl.IsWindingUp(npcModel), false)

		-- Dodge I-frames avoid all damage
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		nowClock += 0.4
		targetAttrs.DodgeUntil = nowClock + 0.2
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assertEq(tHum.Health, 100, "Active DodgeUntil must evade NPC strike")
		targetAttrs.DodgeUntil = nil

		-- Timed Parry (<= 0.32s): 0 damage, ragdolls attacker, fires OnPlayerParry
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		nowClock += 0.4
		targetAttrs.IsBlocking = true
		targetAttrs.BlockStartedAt = nowClock - 0.12
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assertEq(tHum.Health, 100, "Timed Parry must take 0 damage")
		assertEq(parriedCount, 1, "Timed Parry must invoke OnPlayerParry")
		assertEq(ragdolledCount, 1, "Timed Parry must ragdoll attacker")

		-- Standard Block (> 0.32s): chip damage (<= 5) and zero knockback impulse
		local impBefore = tRoot.impulses
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		nowClock += 0.4
		targetAttrs.BlockStartedAt = nowClock - 1.0
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assert(tHum.Health < 100 and tHum.Health >= 95, "Standard Block should reduce damage by ~75%, got HP " .. tostring(tHum.Health))
		assertEq(tRoot.impulses, impBefore, "Standard Block must cancel knockback")
	end)

	-- 3. FighterMovesService: XP leveling, Cash early unlock, Passive protection & Special Move execution
	test("FighterMovesService awards Fighter XP, supports Cash/XP unlocks, enforces cooldowns, and protects Passive players", function()
		local nowClock, srvNow = 20.0, 500.0
		local toasts: { string } = {}
		local fxCalls: { { kind: string, extra: any } } = {}
		local ragdolledDummies = 0
		local profiles: { [any]: any } = {}
		local playersList: { any } = {}
		local playersSvc: any = {
			PlayerAdded = makeSig(), PlayerRemoving = makeSig(),
			GetPlayers = function() return playersList end,
		}
		local function makePlr(uid: number, name: string, pos: any, cash: number)
			local attrs: { [string]: any } = {}
			local hrp: any = {
				Name = "HumanoidRootPart", Parent = true, Position = pos, CFrame = roblox.CFrame.new(pos),
				AssemblyMass = 5, IsA = function(_, c: string) return c == "BasePart" end, ApplyImpulse = function() end,
			}
			local hum: any = { Health = 100, Sit = false, TakeDamage = function(self: any, d: number) self.Health = math.max(0, self.Health - d) end }
			local ch: any = {
				Parent = true,
				FindFirstChild = function(_, n: string) return if n == "HumanoidRootPart" then hrp else nil end,
				FindFirstChildOfClass = function(_, c: string) return if c == "Humanoid" then hum else nil end,
				GetAttribute = function() return nil end, SetAttribute = function() end,
			}
			local p: any = { UserId = uid, Name = name, Parent = playersSvc, Character = ch, _hum = hum }
			function p:GetAttribute(k: string) return attrs[k] end
			function p:SetAttribute(k: string, v: any) attrs[k] = v end
			profiles[p] = { Cash = cash, Xp = 0, UnlockedPerks = {} }
			table.insert(playersList, p)
			return p
		end
		local fighter = makePlr(11, "Hero", roblox.Vector3.new(0, 4, 0), 400)
		local passivePlr = makePlr(12, "PassiveGuy", roblox.Vector3.new(0, 4, -4), 0)

		local dummyRoot: any = {
			Position = roblox.Vector3.new(0, 4, -5), Anchored = false, AssemblyMass = 4,
			AssemblyLinearVelocity = roblox.Vector3.zero, AssemblyAngularVelocity = roblox.Vector3.zero,
			IsA = function(_, c: string) return c == "BasePart" end, ApplyImpulse = function() end,
		}
		local dummyHum: any = { Health = 100 }
		local dummy: any = {
			Name = "Dummy_1", Parent = true, PrimaryPart = dummyRoot,
			IsA = function(_, c: string) return c == "Model" end,
			FindFirstChild = function(_, n: string) return if n == "HumanoidRootPart" then dummyRoot else nil end,
			FindFirstChildOfClass = function(_, c: string) return if c == "Humanoid" then dummyHum else nil end,
			GetAttribute = function() return nil end,
			SetAttribute = function() end,
		}
		local fakeWs = {
			GetServerTimeNow = function() return srvNow end,
			FindFirstChild = function(_, n: string) return if n == "Dummies" then { GetChildren = function() return { dummy } end } else nil end,
		}
		local toastRemote = { FireClient = function(_, _p: any, m: string) table.insert(toasts, m) end }
		local toyFxRemote = { FireAllClients = function(_, k: string, _pos: any, _dir: any, ex: any) table.insert(fxCalls, { kind = k, extra = ex }) end }
		local remotesStub = {
			Names = { ToastEvent = "ToastEvent", ToyFxEvent = "ToyFxEvent" },
			get = function(n: string) return if n == "ToastEvent" then toastRemote else toyFxRemote end,
		}
		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "Players" then return playersSvc end
				if svc == "Workspace" then return fakeWs end
				if svc == "RunService" then return { Heartbeat = makeSig() } end
				if svc == "ReplicatedStorage" then return { WaitForChild = function() return { WaitForChild = function(_, n: string) return n end } end } end
				return {}
			end,
		}
		local moveRunner = loadModuleFromPath("src/server/Combat/MoveDeliveryRunner.luau", {
			game = fakeGame,
			task = { defer = function(fn: (...any) -> (), ...: any) fn(...) end, delay = function(_, fn: () -> ()) fn() end, spawn = function(fn: () -> ()) fn() end, wait = function() end },
			require = function(k: any) if k == "FighterMoves" then return fighterMoves end error("Unexpected: " .. tostring(k)) end,
		})
		local juggleMod = loadModuleFromPath("src/server/Combat/RagdollJugglePhysics.luau", {
			game = fakeGame,
			os = { clock = function() return nowClock end },
			task = { defer = function(fn: (...any) -> (), ...: any) fn(...) end, delay = function(_, fn: () -> ()) fn() end, spawn = function() end, wait = function() end },
			require = function(k: any) if k == "Remotes" then return remotesStub end error("Unexpected: " .. tostring(k)) end,
		})
		local fakeScript = {
			Parent = {
				WaitForChild = function(_, n: string) return n end,
				Parent = {
					WaitForChild = function(_, n: string)
						return { WaitForChild = function(_, m: string) return n .. "/" .. m end }
					end,
				},
			},
		}
		local svc = loadModuleFromPath("src/server/Combat/FighterMovesService.luau", {
			game = fakeGame,
			script = fakeScript,
			os = { clock = function() return nowClock end },
			task = { defer = function(fn: (...any) -> (), ...: any) fn(...) end, delay = function() end, spawn = function(fn: () -> ()) fn() end, wait = function() end },
			require = function(k: any)
				if k == "FighterMoves" then return fighterMoves end
				if k == "MoveDeliveryRunner" then return moveRunner end
				if k == "RagdollJugglePhysics" then return juggleMod end
				if k == "Remotes" then return remotesStub end
				if k == "Data/MultiplayerLobbyService" then return { CanDamagePlayer = function() return false end } end
				if k == "Vehicles/Bounties" then return { claim = function() end, recordAssist = function() end } end
				if k == "AI/NpcBrawlHelper" then return { TryInterrupt = function() return false end } end
				error("Unexpected require: " .. tostring(k))
			end,
		})
		svc.Init({
			ProfileService = {
				GetProfile = function(p: any) return profiles[p] end,
				AddXp = function(p: any, d: number) profiles[p].Xp += d end,
				AddCash = function(p: any, d: number) profiles[p].Cash += d end,
				UnlockPerk = function(p: any, k: string) profiles[p].UnlockedPerks[k] = true; return true end,
			},
			StuntClipboard = { GetPlayerState = function() return nil end, SyncPlayer = function() end, RecordEvent = function() end },
			RagdollRig = { EnterRagdoll = function() ragdolledDummies += 1 end },
			LimbDamage = { ApplyLimbDamage = function() end },
			NpcBrain = { TriggerAggro = function() end },
		})

		-- Locked move is rejected
		assertEq(svc.ExecuteMove(fighter, "WhirlingVortex", roblox.Vector3.new(0, 0, -1)), false)

		-- Cash buy unlocks WhirlingVortex ($350), leaves $50, rejects duplicate buy
		assertEq(svc.UnlockMoveWithCash(fighter, "WhirlingVortex"), true)
		assertEq(profiles[fighter].Cash, 50)
		assertEq(svc.UnlockMoveWithCash(fighter, "WhirlingVortex"), false)

		-- XP unlocks RisingUppercut (60 XP) & levels to Rank 2 (80 XP)
		svc.AwardXp(fighter, 85, "GymTraining")
		assertEq(fighter:GetAttribute("FighterRank"), 2)
		assert(string.find(fighter:GetAttribute("FighterMoves") or "", "RisingUppercut", 1, true) ~= nil)

		-- Execute RisingUppercut: ragdolls dummy, protects Passive player (0 damage), enforces cooldown
		assertEq(svc.ExecuteMove(fighter, "RisingUppercut", roblox.Vector3.new(0, 0, -1)), true)
		assertEq(ragdolledDummies, 1)
		assertEq(passivePlr._hum.Health, 100, "Special move must never damage Passive player")
		assertEq(svc.ExecuteMove(fighter, "RisingUppercut", roblox.Vector3.new(0, 0, -1)), false, "Cooldown must block spam")

		-- Composable runtime registration: new custom move executes cleanly with zero runner code edits
		local regOk = fighterMoves.RegisterMove({
			Id = "DragonKick", Name = "Dragon Kick", ShortName = "DRAGON", Hotkey = "9", KeyCodeName = "Nine",
			UnlockXp = 50, BuyCost = 100, CooldownSec = 4, Range = 12, Damage = 30, Impulse = 88, XpReward = 15,
			Color = roblox.Color3.fromRGB(255, 84, 142), Description = "Custom test kick",
			Movement = { Kind = "DashForward", Forward = 32, Up = 0 },
			Delivery = { Kind = "ConeBurst", ForwardOffset = 4, MinDot = 0.15, UpBias = 0.65, RagdollSec = 3.0 },
			Vfx = { Preset = "RingBurst", PrimaryColor = roblox.Color3.fromRGB(255, 84, 142), SecondaryColor = roblox.Color3.fromRGB(96, 224, 255), GroundRipple = true, ImpactFlash = true },
			Animation = { AnimationId = "rbxassetid://123456", Speed = 1.1 },
		})
		assertEq(regOk, true)
		assertEq(svc.ExecuteMove(fighter, "DragonKick", roblox.Vector3.new(0, 0, -1)), true)
		assertEq(ragdolledDummies, 2, "Custom composable move must hit dummy through MoveDeliveryRunner")
		assertEq(fxCalls[#fxCalls].extra.Vfx.Preset, "RingBurst")
		assertEq(fxCalls[#fxCalls].extra.Animation.AnimationId, "rbxassetid://123456")

		-- Quake Slam (MeteorSlam) triggers QuakeRagdollWatch with hit targets for ForceField impact blowout
		svc.AwardXp(fighter, 220, "UnlockQuake")
		assertEq(svc.ExecuteMove(fighter, "MeteorSlam", roblox.Vector3.new(0, 0, -1)), true)
		assertEq(fxCalls[#fxCalls - 1].kind, "QuakeRagdollWatch")
		assertEq(#fxCalls[#fxCalls - 1].extra.Targets, 1)
	end)

	-- 4. RagdollJugglePhysics: Backflip/WildTumble spins, KO Overdrive launch, and Hand-Control [Z] Yoink & [V] Whip-Bounce
	test("RagdollJugglePhysics applies spins, KO Overdrive launches, and directional Hand-Control pull/whip", function()
		local nowClock = 200.0
		local fxList: { { kind: string, extra: any } } = {}
		local xpAwarded = 0
		local playersList: { any } = {}
		local playersSvc: any = { GetPlayers = function() return playersList end }
		local dummyTorso: any = {
			Name = "UpperTorso", Parent = true, Position = roblox.Vector3.new(0, 4, -14), Anchored = false,
			AssemblyLinearVelocity = roblox.Vector3.zero, AssemblyAngularVelocity = roblox.Vector3.zero, AssemblyMass = 4,
			IsA = function(_, c: string) return c == "BasePart" end, ApplyImpulse = function() end,
		}
		local dAttrs: { [string]: any } = { IsRagdolled = false }
		local dummy: any = {
			Name = "JuggleDummy", Parent = true, PrimaryPart = dummyTorso,
			IsA = function(_, c: string) return c == "Model" end,
			GetAttribute = function(_, k: string) return dAttrs[k] end,
			FindFirstChild = function(_, n: string) return if n == "UpperTorso" then dummyTorso else nil end,
			FindFirstChildOfClass = function() return { Health = 80 } end,
		}
		local hrp: any = {
			Name = "HumanoidRootPart", Position = roblox.Vector3.new(0, 4, 0),
			CFrame = roblox.CFrame.new(0, 4, 0), IsA = function(_, c: string) return c == "BasePart" end,
		}
		local ch: any = {
			Parent = true,
			FindFirstChild = function(_, n: string) return if n == "HumanoidRootPart" then hrp else nil end,
			FindFirstChildOfClass = function() return { Health = 100, Sit = false } end,
		}
		local plr: any = { UserId = 42, Name = "Juggler", Parent = playersSvc, Character = ch, SetAttribute = function() end }
		table.insert(playersList, plr)

		local fakeWs = { FindFirstChild = function(_, n: string) return if n == "Dummies" then { GetChildren = function() return { dummy } end } else nil end }
		local toastRemote = { FireClient = function() end }
		local toyFxRemote = { FireAllClients = function(_, k: string, _p: any, _d: any, ex: any) table.insert(fxList, { kind = k, extra = ex }) end }
		local remotesStub = {
			Names = { ToastEvent = "ToastEvent", ToyFxEvent = "ToyFxEvent" },
			get = function(n: string) return if n == "ToastEvent" then toastRemote else toyFxRemote end,
		}
		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "Players" then return playersSvc end
				if svc == "Workspace" then return fakeWs end
				if svc == "RunService" then return { Heartbeat = makeSig() } end
				if svc == "ReplicatedStorage" then return { WaitForChild = function() return { WaitForChild = function(_, n: string) return n end } end } end
				return {}
			end,
		}
		local juggle = loadModuleFromPath("src/server/Combat/RagdollJugglePhysics.luau", {
			game = fakeGame,
			os = { clock = function() return nowClock end },
			task = { delay = function(_, fn: () -> ()) fn() end, spawn = function() end, wait = function() end },
			require = function(k: string) if k == "Remotes" then return remotesStub end error("Unexpected: " .. tostring(k)) end,
		})
		local jDeps = { RagdollRig = { EnterRagdoll = function() end }, LimbDamage = { ApplyLimbDamage = function() end }, AwardXp = function(_, a: number) xpAwarded += a end }

		-- Non-ragdolled dummy cannot be hand-pulled
		assertEq(juggle.ExecuteHandControl(plr, "PullToHand", roblox.Vector3.new(0, 0, -1), jDeps), false)

		-- Once ragdolled, [Z] PullToHand snaps ragdoll forward toward player hands & imparts Corkscrew spin
		dAttrs.IsRagdolled = true
		assertEq(juggle.ExecuteHandControl(plr, "PullToHand", roblox.Vector3.new(0, 0, -1), jDeps), true)
		assert(dummyTorso.AssemblyLinearVelocity.Z > 10, "PullToHand must pull distant dummy toward player")
		assert(dummyTorso.AssemblyAngularVelocity.Magnitude > 10, "PullToHand must impart spin")
		assertEq(fxList[#fxList].kind, "HandTetherControl")
		assertEq(fxList[#fxList].extra.Mode, "PullToHand")

		-- Aiming down with [V] WhipBounce while tethered immediately throws/bounces (even 0.3s after [Z])!
		nowClock += 0.3
		assertEq(juggle.ExecuteHandControl(plr, "WhipBounce", roblox.Vector3.new(0, -0.7, -0.7), jDeps), true)
		assert(dummyTorso.AssemblyLinearVelocity.Y > 40, "BounceSlam must bounce ragdoll back upward for juggling")
		assertEq(fxList[#fxList].extra.Mode, "BounceSlam")

		-- Tap [Z] again even 55 studs away mid-flight: remembers thrown target and pulls them right back!
		nowClock += 1.0
		dummyTorso.Position = roblox.Vector3.new(0, 8, -55)
		assertEq(juggle.ExecuteHandControl(plr, "PullToHand", roblox.Vector3.new(0, 0, -1), jDeps), true)
		assert(dummyTorso.AssemblyLinearVelocity.Z > 40, "Mid-flight PullToHand must yoink thrown ragdoll back from 55 studs away")

		-- KO Overdrive blasts ragdoll wildly & emits RagdollKoLaunch
		juggle.TriggerKoOverdrive(plr, dummy, roblox.Vector3.new(0, 0, -1), 70, 1.75, jDeps)
		assert(dummyTorso.AssemblyLinearVelocity.Magnitude >= 90, "KO Overdrive must launch crazily")
		assert(dummyTorso.AssemblyAngularVelocity.Magnitude >= 25, "KO Overdrive must spin wildly")
		assertEq(fxList[#fxList - 1].kind, "RagdollKoLaunch")
		assert(xpAwarded >= 18)
	end)
end
