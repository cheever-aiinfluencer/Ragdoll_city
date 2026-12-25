--!strict
-- Deterministic Lune tests for Street Brawl AI, Block/Parry/Dodge, Fighter XP/Rank & Anime/FF Special Moves.

return function(test: any, loadModuleFromPath: any, roblox: any, assertEq: any)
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
		local voices = {}
		local voiceRemote = { FireAllClients = function(_, payload) table.insert(voices, payload) end }
		local toyFxRemote = { FireAllClients = function(_, k: string, _p: any, _d: any, extra: any) table.insert(fxEvents, { kind = k, extra = extra }) end }
		local vfxRemote = { FireAllClients = function() end }
		local remotesStub = {
			Names = { NpcVoiceEvent = "NpcVoiceEvent", ToyFxEvent = "ToyFxEvent", VfxImpactEvent = "VfxImpactEvent" },
			get = function(n: string) return if n == "ToyFxEvent" then toyFxRemote elseif n == "NpcVoiceEvent" then voiceRemote else vfxRemote end,
		}
		local gameConfigStub = { Voice = { BarkCooldownPerDummySec = 2 }, Melee = { PunchRangeStuds = 7, PunchImpulse = 60, PunchDamage = 15 } }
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
		local env: any = {
			game = fakeGame,
			os = { clock = function() return nowClock end },
			task = { delay = function() end },
			require = function(k: any)
				if k == "GameConfig" then return gameConfigStub end
				if k == "Remotes" then return remotesStub end
				error("Unexpected require: " .. tostring(k))
			end,
		}
		local strike = loadModuleFromPath("src/server/AI/NpcBrawlStrike.luau", env)
		env.script = { Parent = { NpcBrawlStrike = strike } }
		local sharedRequire = env.require
		env.require = function(k) return if k == strike then strike else sharedRequire(k) end
		local brawl = loadModuleFromPath("src/server/AI/NpcBrawlHelper.luau", env)
		local npcAttrs: { [string]: any } = { DummyId = "NPC7", Archetype = "Hothead" }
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
		nowClock += 0.48
		targetAttrs.DodgeUntil = nowClock + 0.2
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assertEq(tHum.Health, 100, "Active DodgeUntil must evade NPC strike")
		targetAttrs.DodgeUntil = nil
		assertEq(#voices, 0)
		assertEq(fxEvents[#fxEvents].extra.Evaded, true)

		-- Timed Parry (<= 0.55s): 0 damage, ragdolls attacker, fires OnPlayerParry
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		nowClock += 0.48
		targetAttrs.IsBlocking = true
		targetAttrs.BlockStartedAt = nowClock - 0.12
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assertEq(tHum.Health, 100, "Timed Parry must take 0 damage")
		assertEq(parriedCount, 1, "Timed Parry must invoke OnPlayerParry")
		assertEq(ragdolledCount, 1, "Timed Parry must ragdoll attacker")

		assertEq(fxEvents[#fxEvents].extra.TimedParry, true)
		assertEq(#voices, 1)
		assertEq(voices[1].DummyId, "NPC7")
		assertEq(voices[1].Archetype, "Hothead")
		assertEq(voices[1].Category, "TimedParry")
		assertEq(voices[1].UseTTS, true)
		assert(#voices[1].Text > 0)

		-- Tap-to-Parry: releasing block early still parries while ParryUntil grace window is active
		local function parryAgain()
			brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
			nowClock += 0.48
			targetAttrs.IsBlocking = false
			targetAttrs.ParryUntil = nowClock + 0.22
			brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
			targetAttrs.ParryUntil = nil
		end
		parryAgain()
		assertEq(parriedCount, 2)
		assertEq(#voices, 1, "Repeat parry cannot spam the voice channel")
		nowClock += 2
		parryAgain()
		assertEq(#voices, 2)
		nowClock += 2
		-- Standard Block (> 0.55s): chip damage (<= 5) and zero knockback impulse
		local impBefore = tRoot.impulses
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		nowClock += 0.48
		targetAttrs.IsBlocking = true
		targetAttrs.BlockStartedAt = nowClock - 1.0
		brawl.StepMelee(npcModel, npcRoot, npcHum, targetChar, tRoot, false, nowClock, 0, cb)
		assert(tHum.Health < 100 and tHum.Health >= 95, "Standard Block should reduce damage by ~75%, got HP " .. tostring(tHum.Health))
		assertEq(#voices, 2, "Late block cannot trigger a parry bark")
		assertEq(tRoot.impulses, impBefore, "Standard Block must cancel knockback")
	end)

	require("./fighter_motion")(test, loadModuleFromPath, roblox, assertEq)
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

	local function loadJuggle(gameStub: any, remotes: any, env: any)
		local launch = loadModuleFromPath("src/server/Combat/RagdollLaunch.luau", { game = gameStub, os = env.os })
		env.script = { Parent = { RagdollLaunch = launch } }
		env.require = function(k)
			if k == "Remotes" then return remotes end
			if k == launch then return launch end
			error("Unexpected: " .. tostring(k))
		end
		return loadModuleFromPath("src/server/Combat/RagdollJugglePhysics.luau", env)
	end
	local fixtures = { makeSig = makeSig, loadJuggle = loadJuggle }
	require("./fighter_moves")(test, loadModuleFromPath, roblox, assertEq, fixtures, fighterMoves)
	require("./fighter_juggle")(test, roblox, assertEq, fixtures)
end
