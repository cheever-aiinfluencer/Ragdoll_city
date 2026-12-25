--!strict
return function(test: any, roblox: any, assertEq: any, fixtures: any)
	local makeSig, loadJuggle = fixtures.makeSig, fixtures.loadJuggle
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

		local targets = { dummy }
		local fakeWs = { FindFirstChild = function(_, n: string) return if n == "Dummies" then { GetChildren = function() return targets end } else nil end }
		local toastRemote = { FireClient = function() end }
		local toyFxRemote = { FireAllClients = function(_, k: string, _p: any, _d: any, ex: any) table.insert(fxList, { kind = k, extra = ex }) end }
		local voices = {}
		local voiceRemote = { FireAllClients = function(_, v) table.insert(voices, v) end }
		local remotesStub = {
			Names = { NpcVoiceEvent = "NpcVoiceEvent", ToastEvent = "ToastEvent", ToyFxEvent = "ToyFxEvent" },
			get = function(n: string) return if n == "ToastEvent" then toastRemote elseif n == "NpcVoiceEvent" then voiceRemote else toyFxRemote end,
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
		local pending = {}
		local juggle = loadJuggle(fakeGame, remotesStub, {
			game = fakeGame,
			os = { clock = function() return nowClock end },
			task = { delay = function(_, fn: () -> ()) fn() end, spawn = function(fn) table.insert(pending, fn) end, wait = function() end },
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
		assertEq(fxList[#fxList].kind, "RagdollKoLaunch")
		assertEq(voices[#voices].Category, "WhipThrow")
		assert(xpAwarded >= 18)

		-- A new throw supersedes the pending KO scan. Each living target counts once across all 14 ticks.
		nowClock += 0.3
		assertEq(juggle.ExecuteHandControl(plr, "WhipBounce", roblox.Vector3.new(0, 0, -1), jDeps), true)
		assertEq(fxList[#fxList].extra.Mode, "WhipFling")
		for i = 1, 7 do
			local other, torso = table.clone(dummy), table.clone(dummyTorso)
			other.Name = "Pin" .. i
			torso.Position = dummyTorso.Position + roblox.Vector3.new(if i == 7 then 6 else i * 0.6, 0, 0)
			other.FindFirstChild = function() return torso end
			other.FindFirstChildOfClass = function() return { Health = if i == 6 then 0 else 80 } end
			table.insert(targets, other)
		end
		local before, xp = #fxList, xpAwarded
		assertEq(#pending, 2)
		pending[1]()
		assertEq(#fxList, before)
		pending[2]()
		assertEq(#fxList - before, 5)
		assertEq(xpAwarded - xp, 50)
		for i = 1, 5 do
			local fx = fxList[before + i]
			assertEq(fx.kind, "FighterStomp")
			assertEq(fx.extra.DominoChain, i)
			assertEq(fx.extra.Actor, ch)
		end
		juggle.EnableDominoBowling(plr, dummy, jDeps)
		pending[3]()
		assertEq(fxList[before + 6].extra.DominoChain, 1, "New launch resets chain")
	end)
end
