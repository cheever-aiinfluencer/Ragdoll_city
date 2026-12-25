--!strict
return function(test: any, loadModuleFromPath: any, roblox: any, assertEq: any, fixtures: any, fighterMoves: any)
	local makeSig, loadJuggle = fixtures.makeSig, fixtures.loadJuggle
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
		local juggleMod = loadJuggle(fakeGame, remotesStub, {
			game = fakeGame,
			os = { clock = function() return nowClock end },
			task = { defer = function(fn: (...any) -> (), ...: any) fn(...) end, delay = function(_, fn: () -> ()) fn() end, spawn = function() end, wait = function() end },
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

	test("Confirmed local dash drives sustained horizontal speed, ignores duplicates, and settles cleanly", function()
		local v = roblox.Vector3
		local events, stepped = makeSig(), makeSig()
		local now = 10
		local root = { Position = v.zero, AssemblyLinearVelocity = v.zero, AssemblyMass = 3, Parent = true, IsA = function() return true end }
		local actor = {
			Parent = true,
			FindFirstChild = function() return root end, GetAttribute = function() return nil end,
			FindFirstChildOfClass = function() return { Health = 100 } end, IsA = function() return true end,
		}
		local remotes = { Names = { ToyFxEvent = "ToyFxEvent" }, get = function() return { OnClientEvent = events } end }
		local services = {
			Players = { LocalPlayer = { Character = actor }, GetPlayers = function() return {} end },
			RunService = { Stepped = stepped }, Workspace = { FindFirstChild = function() return nil end },
			ReplicatedStorage = { WaitForChild = function() return { WaitForChild = function() return remotes end } end },
		}
		local physics = {
			CombatVfxRenderer = { HandleEvent = function() end }, CombatPose = {},
			CombatFxBudget = { near = function() return false end }, PresentationView = { allowMotion = function() return false end },
		}
		local motion = loadModuleFromPath("src/client/Physics/CombatMotionClient.luau", {
			script = { Parent = physics }, require = function(m) return m end,
			game = { GetService = function(_, name) return services[name] end },
			os = { clock = function() return now end },
			typeof = function(x) return if type(x) == "table" then "Instance" else typeof(x) end,
		})
		motion.Init()
		events:Fire("FighterDodge", v.zero, v.xAxis, { Actor = table.clone(actor) })
		events:Fire("FighterDodge", v.zero, v.xAxis, { Actor = actor, Evaded = true })
		assertEq(root.AssemblyLinearVelocity, v.zero)
		events:Fire("FighterDodge", v.zero, v.xAxis, { Actor = actor })
		assertEq(root.AssemblyLinearVelocity, v.new(72, 0, 0))
		-- Simulate Humanoid ground friction braking velocity; Stepped must sustain the dash across 0.22s
		now += 0.08
		root.AssemblyLinearVelocity = v.new(12, -2, 0)
		events:Fire("FighterDodge", v.zero, v.xAxis, { Actor = actor }) -- duplicate within 0.15s ignored
		stepped:Fire()
		assert(root.AssemblyLinearVelocity.X > 55, "Dash must overcome ground braking mid-window")
		assertEq(root.AssemblyLinearVelocity.Y, -2)
		-- Settle cleanly at end of 0.22s window
		now += 0.16
		stepped:Fire()
		assert(root.AssemblyLinearVelocity.X <= 18, "Dash must bleed down cleanly on finish")
		-- PhantomBarrage triggers a fresh dash after window ends
		now += 0.1
		events:Fire("FighterSpecial", v.zero, v.xAxis, { Actor = actor, MoveId = "PhantomBarrage" })
		assertEq(root.AssemblyLinearVelocity, v.new(58, 0, 0))
		motion.Destroy()
	end)
end
