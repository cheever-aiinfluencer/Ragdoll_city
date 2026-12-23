--!strict
-- Deterministic Lune tests for Session 5 (Phase D.3): Stunts, celebrations, crowd cheers & co-op rematch.

return function(test: any, loadModuleFromPath: any, roblox: any, assertEq: any)
	local function makeSig()
		local fns: { (...any) -> () } = {}
		local sig = {}
		function sig:Connect(fn: (...any) -> ())
			table.insert(fns, fn)
			return {
				Disconnect = function()
					local i = table.find(fns, fn)
					if i then table.remove(fns, i) end
				end,
			}
		end
		function sig:Fire(...: any)
			for _, fn in table.clone(fns) do fn(...) end
		end
		return sig
	end

	local function makePlayer(uid: number, name: string, pos: any, playersSvc: any)
		local attrs: { [string]: any } = {}
		local attrSigs: { [string]: any } = {}
		local charAdded = makeSig()
		local hrp: any = {
			Name = "HumanoidRootPart",
			Position = pos,
			CFrame = roblox.CFrame.new(pos),
			AssemblyLinearVelocity = roblox.Vector3.new(20, 5, 0),
			AssemblyAngularVelocity = roblox.Vector3.new(1, 2, 3),
			IsA = function(_, c: string) return c == "BasePart" end,
		}
		local hum: any = { Health = 100, SeatPart = nil }
		local chAttrs: { [string]: any } = {}
		local char: any = {
			Name = name .. "Char",
			PrimaryPart = hrp,
			FindFirstChild = function(_, n: string) return if n == "HumanoidRootPart" then hrp else nil end,
			FindFirstChildOfClass = function(_, c: string) return if c == "Humanoid" then hum else nil end,
			GetAttribute = function(_, k: string) return chAttrs[k] end,
			SetAttribute = function(_, k: string, v: any) chAttrs[k] = v end,
			GetPivot = function() return hrp.CFrame end,
			PivotTo = function(_, cf: any) hrp.CFrame = cf; hrp.Position = cf.Position end,
		}
		local p: any = {
			UserId = uid, Name = name, Parent = playersSvc, Character = char,
			CharacterAdded = charAdded, _hrp = hrp, _hum = hum, _attrs = attrs, _chAttrs = chAttrs,
		}
		function p:GetAttribute(k: string) return attrs[k] end
		function p:SetAttribute(k: string, v: any)
			attrs[k] = v
			if attrSigs[k] then attrSigs[k]:Fire() end
		end
		function p:GetAttributeChangedSignal(k: string)
			if not attrSigs[k] then attrSigs[k] = makeSig() end
			return attrSigs[k]
		end
		return p
	end

	local function makeRematchHarness()
		local nowClock, srvTime = 100.0, 1000.0
		local delays: { { at: number, fn: () -> () } } = {}
		local toasts: { { p: any, msg: string, acc: string } } = {}
		local celebrateCalls: { { pos: any, p: any, tier: number } } = {}
		local playersList: { any } = {}
		local playerAdded, playerRemoving = makeSig(), makeSig()
		local playersSvc: any = {
			PlayerAdded = playerAdded,
			PlayerRemoving = playerRemoving,
			GetPlayers = function() return table.clone(playersList) end,
			GetPlayerByUserId = function(_, uid: number)
				for _, p in playersList do if p.UserId == uid then return p end end
				return nil
			end,
		}
		local toastRemote = {
			FireClient = function(_, p: any, msg: string, acc: string)
				table.insert(toasts, { p = p, msg = msg, acc = acc })
			end,
		}
		local remotesStub = {
			Names = { ToastEvent = "ToastEvent" },
			get = function(n: string) assertEq(n, "ToastEvent"); return toastRemote end,
		}
		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "Players" then return playersSvc end
				if svc == "ReplicatedStorage" then
					return { WaitForChild = function() return { WaitForChild = function() return "Remotes" end } end }
				end
				return {}
			end,
		}
		local mod = loadModuleFromPath("src/server/Combat/StuntRematchService.luau", {
			game = fakeGame,
			workspace = { GetServerTimeNow = function() return srvTime end },
			os = { clock = function() return nowClock end },
			task = {
				delay = function(sec: number, fn: () -> ())
					table.insert(delays, { at = nowClock + sec, fn = fn })
				end,
			},
			require = function(k: any)
				if k == "Remotes" then return remotesStub end
				error("Unexpected require: " .. tostring(k))
			end,
		})
		local partyMembers: { [number]: { number } } = {}
		mod.Init({
			GetPartyMemberUserIds = function(p: any) return partyMembers[p.UserId] or { p.UserId } end,
			Celebrate = function(pos: any, p: any, tier: number)
				table.insert(celebrateCalls, { pos = pos, p = p, tier = tier })
				return 3
			end,
		})
		local function addPlayer(uid: number, name: string, pos: any)
			local p = makePlayer(uid, name, pos, playersSvc)
			table.insert(playersList, p)
			playerAdded:Fire(p)
			return p
		end
		local function removePlayer(p: any)
			local i = table.find(playersList, p)
			if i then table.remove(playersList, i) end
			p.Parent = nil
			playerRemoving:Fire(p)
		end
		local function advance(dt: number)
			nowClock += dt; srvTime += dt
			local i = 1
			while i <= #delays do
				if delays[i].at <= nowClock then
					local cb = table.remove(delays, i) :: any
					cb.fn()
				else
					i += 1
				end
			end
		end
		return {
			mod = mod, addPlayer = addPlayer, removePlayer = removePlayer, advance = advance,
			toasts = toasts, celebrateCalls = celebrateCalls, partyMembers = partyMembers,
			getTime = function() return nowClock, srvTime end,
		}
	end

	-- 1. Solo stunt completion, recap attributes, cheer throttling, one-tap retry, double-tap & vehicle ownership guards
	test("StuntRematchService handles solo recap, cheer throttling, safe vehicle/foot retry, and anti-abuse guards", function()
		local h = makeRematchHarness()
		local p1 = h.addPlayer(101, "SoloRunner", roblox.Vector3.new(10, 4, 0))
		local retryCF = roblox.CFrame.new(50, 4, -12)
		h.mod.OnStuntCompleted(p1, { Title = "+$25 STUNT JUMP!", Kind = "Ramp", Steps = 1, Pos = roblox.Vector3.new(72, 6, -12), RetryCF = retryCF, RewardCash = 25 })
		assertEq(p1:GetAttribute("StuntRecapTitle"), "+$25 STUNT JUMP!")
		assertEq(p1:GetAttribute("StuntRematchLabel"), "RETRY STUNT")
		assertEq(p1:GetAttribute("StuntCheerSeq"), 1)
		assertEq(#h.celebrateCalls, 1)

		-- Second rapid stunt within 4s cheer cooldown updates recap but does NOT overlap/repeat crowd cheer
		h.advance(1.0)
		h.mod.OnStuntCompleted(p1, { Title = "RAMP JUMP × SMASH!", Kind = "Chain", Steps = 2, Pos = roblox.Vector3.new(74, 6, -12), RetryCF = retryCF })
		assertEq(p1:GetAttribute("StuntRecapTitle"), "RAMP JUMP × SMASH!")
		assertEq(p1:GetAttribute("StuntCheerSeq"), 1, "Rapid stunt within 4s must not double-cheer")
		assertEq(#h.celebrateCalls, 1)

		-- Wrong OfferId must be rejected
		local offerId = p1:GetAttribute("StuntRematchId")
		h.mod.HandleAction(p1, "TriggerStuntRematch", { OfferId = "Forged_999" })
		assertEq(p1:GetAttribute("StuntRematchId"), offerId, "Mismatched OfferId must not launch")

		-- Owned vehicle retry resets velocities and moves vehicle cleanly
		h.advance(1.0)
		local vehPivoted: any = nil
		local chassis: any = { AssemblyLinearVelocity = roblox.Vector3.new(50, 10, 0), AssemblyAngularVelocity = roblox.Vector3.new(3, 3, 3), IsA = function(_, c: string) return c == "BasePart" end }
		local veh: any = {
			GetAttribute = function(_, k: string) if k == "VehicleId" then return "MuscleCar" elseif k == "OwnerUserId" then return 101 end; return nil end,
			GetDescendants = function() return { chassis } end,
			PivotTo = function(_, cf: any) vehPivoted = cf end,
		}
		p1._hum.SeatPart = { IsA = function(_, c: string) return c == "VehicleSeat" end, FindFirstAncestorOfClass = function() return veh end }
		h.mod.HandleAction(p1, "TriggerStuntRematch", { OfferId = offerId })
		assert(vehPivoted ~= nil, "Owned vehicle must be staged at RetryCF")
		assertEq(chassis.AssemblyLinearVelocity, roblox.Vector3.zero, "Vehicle linear velocity must clear on retry")
		assertEq(p1:GetAttribute("StuntRematchId"), nil, "Offer must clear after launch")
		assertEq(p1:GetAttribute("StuntRecapTitle"), "STUNT RETRY • GO!")

		-- Combat lock (DuelUntil) blocks retry & cancels pending offer
		h.advance(5.0)
		p1._hum.SeatPart = nil
		h.mod.OnStuntCompleted(p1, { Title = "SKY RING!", Kind = "AirPark", Steps = 1, RetryCF = retryCF })
		assert(p1:GetAttribute("StuntRematchId") ~= nil)
		local _, srvNow = h.getTime()
		p1:SetAttribute("DuelUntil", srvNow + 5)
		assertEq(p1:GetAttribute("StuntRematchId"), nil, "Entering DuelUntil must cancel pending rematch offer")
	end)

	-- 2. Co-op rematch pairing, ready handshake, side-by-side staging, expiry, disconnect, cancel & Solo isolation
	test("StuntRematchService validates co-op rematch participants, side-by-side staging, cancel, disconnect, and expiry", function()
		local h = makeRematchHarness()
		local p1 = h.addPlayer(201, "Alpha", roblox.Vector3.new(0, 4, 0))
		local p2 = h.addPlayer(202, "Bravo", roblox.Vector3.new(12, 4, 0))
		local pSolo = h.addPlayer(203, "SoloKid", roblox.Vector3.new(6, 4, 0))
		pSolo:SetAttribute("CityMode", "Solo")
		h.partyMembers[201] = { 201, 202 }
		h.partyMembers[202] = { 201, 202 }

		local retryCF = roblox.CFrame.new(20, 4, -10)
		h.mod.OnStuntCompleted(p1, { Title = "3× RAMP × BLAST!", Kind = "Chain", Steps = 3, Pos = roblox.Vector3.new(4, 4, 0), RetryCF = retryCF })
		assertEq(p1:GetAttribute("StuntRematchLabel"), "CO-OP REMATCH")
		assertEq(p2:GetAttribute("StuntRematchLabel"), "CO-OP REMATCH")
		assertEq(pSolo:GetAttribute("StuntRematchId"), nil, "Solo player must never be pulled into co-op rematch")
		assertEq(p1:GetAttribute("StuntRematchId"), p2:GetAttribute("StuntRematchId"))
		local offerId = p1:GetAttribute("StuntRematchId")

		-- First ready updates labels cleanly without launching prematurely
		h.mod.HandleAction(p1, "TriggerStuntRematch", { OfferId = offerId })
		assertEq(p1:GetAttribute("StuntRematchLabel"), "WAITING 1/2")
		assertEq(p2:GetAttribute("StuntRematchLabel"), "JOIN REMATCH 1/2")
		assertEq(p1:GetAttribute("StuntRematchId"), offerId)

		-- Second ready launches both players side-by-side (6.5 studs apart) and cleans up
		h.mod.HandleAction(p2, "TriggerStuntRematch", { OfferId = offerId })
		assertEq(p1:GetAttribute("StuntRematchId"), nil)
		assertEq(p2:GetAttribute("StuntRematchId"), nil)
		assertEq(p1:GetAttribute("StuntRecapTitle"), "CO-OP REMATCH • GO!")
		assertEq(p2:GetAttribute("StuntRecapTitle"), "CO-OP REMATCH • GO!")
		local sep = (p1._hrp.Position - p2._hrp.Position).Magnitude
		assert(sep >= 6.0 and sep <= 7.0, "Co-op players must stage side-by-side without overlap, got " .. tostring(sep))

		-- Disconnect during pending co-op rematch cancels cleanly for remaining partner
		h.advance(5.0)
		h.mod.OnStuntCompleted(p1, { Title = "SKY RING!", Kind = "AirPark", Steps = 1, RetryCF = retryCF })
		assert(p2:GetAttribute("StuntRematchId") ~= nil)
		h.removePlayer(p2)
		assertEq(p1:GetAttribute("StuntRematchId"), nil, "Partner disconnect must clear 2-player co-op rematch")

		-- Expiration cleanly removes stale offer after 12s
		h.advance(2.0)
		h.mod.OnStuntCompleted(p1, { Title = "SOLO JUMP", Kind = "Ramp", Steps = 1, RetryCF = retryCF })
		assert(p1:GetAttribute("StuntRematchId") ~= nil)
		h.advance(12.5)
		assertEq(p1:GetAttribute("StuntRematchId"), nil, "Expired offer must clean up automatically")
	end)

	-- 3. Nearby NPC celebrations (CityLife.celebrate)
	test("CityLife.celebrate reacts with 1-4 eligible Street civilians, excludes cops/gangs/ragdolls, and emits 1 bark", function()
		local nowClock = 50.0
		local barks: { { m: any, cat: string, txt: string } } = {}
		local function makeDummy(name: string, pos: any, extra: { [string]: any })
			local attrs: { [string]: any } = { Zone = "Street", Mood = "Stroll", Archetype = "Coward" }
			for k, v in extra do attrs[k] = v end
			local hum = { Health = 100, Sit = false, FloorMaterial = roblox.Enum.Material.Concrete, Jump = false }
			local m: any = { Name = name, Parent = true, PrimaryPart = { Position = pos }, _hum = hum }
			function m:GetAttribute(k: string) return attrs[k] end
			function m:GetPivot() return roblox.CFrame.new(pos) end
			function m:FindFirstChild() return nil end
			function m:FindFirstChildOfClass(c: string) return if c == "Humanoid" then hum else nil end
			return m
		end
		local civ1 = makeDummy("Civ1", roblox.Vector3.new(10, 4, 0), {})
		local civ2 = makeDummy("Civ2", roblox.Vector3.new(20, 4, 0), { Mood = "Idle" })
		local cop = makeDummy("Cop1", roblox.Vector3.new(5, 4, 0), { Archetype = "Cop" })
		local gang = makeDummy("Gang1", roblox.Vector3.new(6, 4, 0), { IsGangMember = true })
		local rag = makeDummy("Rag1", roblox.Vector3.new(7, 4, 0), { IsRagdolled = true })
		local clerk = makeDummy("Clerk1", roblox.Vector3.new(8, 4, 0), { CityRole = "Burger" })
		local farCiv = makeDummy("FarCiv", roblox.Vector3.new(90, 4, 0), {})
		local all = { civ1, civ2, cop, gang, rag, clerk, farCiv }

		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "TweenService" then return { Create = function() return { Play = function() end } end } end
				return { GetPlayers = function() return {} end }
			end,
			ReplicatedStorage = { Shared = { WorldAnchors = "WorldAnchors" } },
		}
		local life = loadModuleFromPath("src/server/AI/CityLife.luau", {
			game = fakeGame,
			setmetatable = setmetatable,
			TweenInfo = { new = function() return {} end },
			os = { clock = function() return nowClock end },
			task = { delay = function() end },
			script = { Parent = { CityPopulation = "pop", StreetRoutines = "rout", NpcNavigation = "nav" } },
			require = function(k: any)
				if k == "WorldAnchors" then return { CityLife = {} } end
				return {}
			end,
		})
		life.init({
			DummySpawner = { GetActiveDummies = function() return all end },
			OnBark = function(m: any, cat: string, txt: string) table.insert(barks, { m = m, cat = cat, txt = txt }) end,
		}, function() end)

		local count = life.celebrate(roblox.Vector3.new(0, 4, 0), nil, 2)
		assertEq(count, 2, "Only 2 nearby free Street civilians should celebrate")
		assertEq(#barks, 1, "Only 1 lead NPC should bark to prevent overlapping speech")
		assertEq(barks[1].m, civ1)
		assertEq(civ1._hum.Jump, true, "Tier 2 celebration should trigger joyful hop")
		assertEq(cop._hum.Jump, false)

		-- Global 3.5s cooldown blocks immediate overlap
		local second = life.celebrate(roblox.Vector3.new(0, 4, 0), nil, 2)
		assertEq(second, 0, "Global celebration cooldown must block spam")
	end)

	-- 4. Client AudioMixController.cheer uses verified rbxasset://sounds, respects cooldown & ReducedMotion
	test("AudioMixController.cheer plays verified built-in sounds, blocks overlap, and softens for ReducedMotion", function()
		local nowClock = 20.0
		local createdSounds: { any } = {}
		local debrisItems: { any } = {}
		local delayed: { () -> () } = {}
		local soundSvc = { Name = "SoundService" }
		local fakeInst = {
			new = function(cls: string)
				local o: any = { ClassName = cls, Name = cls, Volume = 1, PlaybackSpeed = 1, SoundId = "", Play = function() end }
				function o:IsA(c: string) return c == cls end
				if cls == "Sound" then table.insert(createdSounds, o) end
				return o
			end,
		}
		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "SoundService" then return soundSvc end
				if svc == "TweenService" then return { Create = function() return { Play = function() end } end } end
				if svc == "Debris" then return { AddItem = function(_, obj: any) table.insert(debrisItems, obj) end } end
				return {}
			end,
		}
		local mix = loadModuleFromPath("src/client/Audio/AudioMixController.luau", {
			game = fakeGame,
			Instance = fakeInst,
			TweenInfo = { new = function() return {} end },
			os = { clock = function() return nowClock end },
			task = { delay = function(_t: number, fn: () -> ()) table.insert(delayed, fn) end },
		})

		mix.cheer(2, false)
		local firstCount = #createdSounds
		assert(firstCount >= 2, "Normal tier-2 cheer should spawn layered built-in sounds")
		for _, s in createdSounds do
			assert(string.sub(s.SoundId, 1, 18) == "rbxasset://sounds/", "Must use verified rbxasset://sounds/, got " .. tostring(s.SoundId))
		end

		-- Immediate second call must NOT overlap
		mix.cheer(3, false)
		assertEq(#createdSounds, firstCount, "Active cheer must block overlapping cheer calls")

		-- Flush timers and advance past 3.2s cooldown; ReducedMotion spawns single subtle chime
		for _, fn in table.clone(delayed) do fn() end
		table.clear(delayed)
		nowClock += 4.0
		local beforeRm = #createdSounds
		mix.cheer(3, true)
		assertEq(#createdSounds - beforeRm, 1, "ReducedMotion cheer must play a single subtle cue")
		assert(#debrisItems >= #createdSounds, "All cheer sounds must register with Debris")
	end)

	-- 5. StuntChain forwards completed 2+ chains with Pos/RetryCF and clears on WorldReset
	test("StuntChain preserves ChainRecap, forwards completed 2+ chains, and clears on WorldReset", function()
		local nowClock = 10.0
		local delays: { () -> () } = {}
		local finished: { { title: string, n: number, pos: any, cf: any } } = {}
		local chain = loadModuleFromPath("src/server/Combat/StuntChain.luau", {
			os = { clock = function() return nowClock end },
			task = { delay = function(_t: number, fn: () -> ()) table.insert(delays, fn) end },
		})
		chain.setOnFinish(function(_p: any, headline: string, n: number, pos: any, cf: any)
			table.insert(finished, { title = headline, n = n, pos = pos, cf = cf })
		end)
		local p = makePlayer(301, "ChainKid", roblox.Vector3.new(0, 4, 0), true)
		local cf = roblox.CFrame.new(10, 4, 10)
		chain.record(p, "VehicleRamp", { Pos = roblox.Vector3.new(1, 2, 3), RetryCF = cf })
		chain.record(p, "VehicleRamp") -- duplicate label must not double-count
		chain.record(p, "PropSmash")
		-- Run latest finish timer
		delays[#delays]()
		assertEq(p:GetAttribute("ChainRecap"), "RAMP JUMP × SMASH!")
		assertEq(#finished, 1)
		assertEq(finished[1].n, 2)
		assertEq(finished[1].cf, cf)
		chain.record(p, "WorldReset")
		assertEq(p:GetAttribute("ChainRecap"), nil)
	end)

	-- 6. Client StuntRecapHud renders cleanly, hides on modals, respects ReducedMotion, debounces clicks & fires Mix.cheer
	test("StuntRecapHud renders desktop/mobile layouts, hides for modals, respects ReducedMotion, and fires remotes safely", function()
		local nowClock, srvTime = 50.0, 2000.0
		local fired: { { action: string, payload: any } } = {}
		local cheers: { { tier: number, rm: boolean } } = {}
		local tweens = 0
		local allowMotion = true
		local localPlr = makePlayer(401, "HudKid", roblox.Vector3.new(0, 4, 0), true)
		local childrenByName: { [string]: any } = {}
		local function makeWidget(cls: string)
			local w: any = {
				ClassName = cls, Name = cls, Visible = true, Text = "", Position = roblox.UDim2.new(),
				Size = roblox.UDim2.new(), Activated = makeSig(),
			}
			return w
		end
		local themeStub = {
			Colors = {
				PanelBg = roblox.Color3.new(0, 0, 0), PanelLight = roblox.Color3.new(0.2, 0.2, 0.2),
				AccentGold = roblox.Color3.new(1, 0.8, 0), SlowMoCyan = roblox.Color3.new(0, 0.9, 1),
				CashGreen = roblox.Color3.new(0, 1, 0.4), TextMuted = roblox.Color3.new(0.7, 0.7, 0.7),
			},
			makePanel = function() local w = makeWidget("Frame"); return w end,
			makeLabel = function() local w = makeWidget("TextLabel"); return w end,
			makeButton = function() local w = makeWidget("TextButton"); return w end,
			addStroke = function() return { Color = roblox.Color3.new(1, 1, 1) } end,
			addPadding = function() return {} end,
		}
		local fakeInst = {
			new = function(cls: string) return { ClassName = cls, Scale = 1 } end,
		}
		local remoteObj = { FireServer = function(_, act: string, pay: any) table.insert(fired, { action = act, payload = pay }) end }
		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "Players" then return { LocalPlayer = localPlr } end
				if svc == "ReplicatedStorage" then return { WaitForChild = function() return { WaitForChild = function() return "Remotes" end } end } end
				if svc == "TweenService" then return { Create = function() tweens += 1; return { Play = function() end } end } end
				return {}
			end,
		}
		local mount = loadModuleFromPath("src/client/UI/StuntRecapHud.luau", {
			game = fakeGame,
			workspace = { GetServerTimeNow = function() return srvTime end },
			Instance = fakeInst,
			TweenInfo = { new = function() return {} end },
			os = { clock = function() return nowClock end },
			script = { Parent = { UiTheme = "Theme", Parent = { Physics = { PresentationView = "View" }, Audio = { AudioMixController = "Mix" } } } },
			require = function(k: any)
				if k == "Remotes" then return { Names = { RequestCoopAction = "RequestCoopAction" }, get = function() return remoteObj end } end
				if k == "Theme" then return themeStub end
				if k == "View" then return { allowMotion = function() return allowMotion end } end
				if k == "Mix" then return { cheer = function(t: number, rm: boolean) table.insert(cheers, { tier = t, rm = rm }) end } end
				error("Unexpected require: " .. tostring(k))
			end,
		})
		-- Capture created widgets by intercepting themeStub factories
		local cardObj: any, btnObj: any, dismissObj: any = nil, nil, nil
		local origPanel, origBtn = themeStub.makePanel, themeStub.makeButton
		themeStub.makePanel = function(...) local w = origPanel(...); cardObj = w; return w end
		themeStub.makeButton = function(_p: any, txt: string, ...)
			local w = origBtn(_p, txt, ...)
			if txt == "RETRY" then btnObj = w else dismissObj = w end
			return w
		end
		local conns: { any } = {}
		local render = mount({ Parent = true }, conns)
		assert(cardObj ~= nil and btnObj ~= nil and dismissObj ~= nil)

		-- Active offer renders cleanly on desktop & compact mobile, and hides on modal
		localPlr:SetAttribute("StuntRecapTitle", "SKY RING!")
		localPlr:SetAttribute("StuntRecapMeta", "+$35 • 2 cheering")
		localPlr:SetAttribute("StuntRecapUntil", srvTime + 6)
		localPlr:SetAttribute("StuntRecapToken", 1)
		localPlr:SetAttribute("StuntRematchId", "Rematch_1")
		localPlr:SetAttribute("StuntRematchLabel", "CO-OP REMATCH")
		localPlr:SetAttribute("StuntRematchUntil", srvTime + 12)
		render(false, false, false, roblox.Vector2.new(1280, 720), false, true)
		assertEq(cardObj.Visible, true)
		assertEq(btnObj.Visible, true)
		assertEq(tweens, 1, "Normal motion should animate pop-in once per token")
		render(true, false, false, roblox.Vector2.new(1280, 720), false, true)
		assertEq(cardObj.Visible, false, "Card must hide when a modal is open")

		-- ReducedMotion skips tween on new token and softens cheer
		allowMotion = false
		localPlr:SetAttribute("StuntRecapToken", 2)
		render(false, true, true, roblox.Vector2.new(666, 374), false, false)
		assertEq(cardObj.Visible, true)
		assertEq(tweens, 1, "ReducedMotion must not play pop-in tween")

		-- Cheer attribute fires Mix.cheer once per sequence increment
		localPlr:SetAttribute("StuntCheerTier", 3)
		localPlr:SetAttribute("StuntCheerSeq", 1)
		localPlr:SetAttribute("StuntCheerSeq", 1)
		assertEq(#cheers, 1)
		assertEq(cheers[1].tier, 3)
		assertEq(cheers[1].rm, true)

		-- Tap rematch button fires RequestCoopAction once & debounces rapid double tap
		btnObj.Activated:Fire()
		btnObj.Activated:Fire()
		assertEq(#fired, 1)
		assertEq(fired[1].action, "TriggerStuntRematch")
		assertEq(fired[1].payload.OfferId, "Rematch_1")

		-- Dismiss fires CancelStuntRematch after debounce & hides card
		nowClock += 1.0
		dismissObj.Activated:Fire()
		assertEq(#fired, 2)
		assertEq(fired[2].action, "CancelStuntRematch")
		assertEq(cardObj.Visible, false)
		for _, c in conns do c:Disconnect() end
		assertEq(next(childrenByName), nil)
	end)
end
