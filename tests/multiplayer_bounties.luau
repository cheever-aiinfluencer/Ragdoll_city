--!strict
-- Deterministic Session 4 tests: Duel, Police/Trap Assist attribution, Passive protection,
-- expiry, disconnect, respawn, mode switching, and duplicate-claim rejection.
return function(test: any, load: any, roblox: any, eq: any)
	local V3 = roblox.Vector3.new

	local function makeSignal()
		local listeners: { (...any) -> () } = {}
		return {
			Connect = function(_, fn: (...any) -> ())
				table.insert(listeners, fn)
				return {
					Disconnect = function()
						local idx = table.find(listeners, fn)
						if idx then table.remove(listeners, idx) end
					end,
				}
			end,
			Once = function(self: any, fn: (...any) -> ())
				local conn: any
				conn = self:Connect(function(...)
					if conn then conn:Disconnect() end
					fn(...)
				end)
				return conn
			end,
			Fire = function(_, ...)
				for _, fn in table.clone(listeners) do fn(...) end
			end,
		}
	end

	local function makeCharacter(hp: number?, pos: Vector3?, opts: { ForceField: boolean?, BodyArmor: number?, Sit: boolean? }?)
		local o = opts or {}
		local cAttrs: { [string]: any } = {}
		if o.BodyArmor then cAttrs.BodyArmor = o.BodyArmor end
		local root: any = {
			Name = "HumanoidRootPart",
			Position = pos or V3(0, 4, 0),
			Anchored = false,
			AssemblyMass = 10,
			AssemblyLinearVelocity = V3(0, 0, 0),
			ImpulseApplied = nil,
			IsA = function(_, cls: string) return cls == "BasePart" or cls == "Part" end,
			ApplyImpulse = function(self: any, imp: Vector3) self.ImpulseApplied = imp end,
		}
		local hum: any = {
			Health = hp or 100,
			MaxHealth = 100,
			Sit = o.Sit == true,
			RootPart = root,
			TakeDamage = function(self: any, amt: number) self.Health = math.max(0, self.Health - amt) end,
			IsA = function(_, cls: string) return cls == "Humanoid" end,
		}
		local char: any = {
			Name = "Char",
			Parent = true,
			ForceField = o.ForceField == true,
			GetAttribute = function(_, k: string) return cAttrs[k] end,
			SetAttribute = function(_, k: string, v: any) cAttrs[k] = v end,
			FindFirstChild = function(_, name: string) return if name == "HumanoidRootPart" then root else nil end,
			FindFirstChildOfClass = function(self: any, cls: string)
				if cls == "Humanoid" then return hum end
				if cls == "ForceField" then return if self.ForceField then {} else nil end
				return nil
			end,
			IsA = function(_, cls: string) return cls == "Model" end,
		}
		hum.Parent = char
		root.Parent = char
		return char, hum, root, cAttrs
	end

	local function makeHarness(initOpts: { PrivateServerId: string?, CanDamage: ((any, any) -> boolean)? }?)
		local opts = initOpts or {}
		local now = 100
		local playerList: { any } = {}
		local awards: { { Player: any, Amount: number, Label: string } } = {}
		local toasts: { { Player: any, Msg: string, Accent: string } } = {}
		local playerAddedSig = makeSignal()
		local playerRemovingSig = makeSignal()
		local canDamageFn = opts.CanDamage or function(a: any, b: any): boolean
			return a ~= b and a:GetAttribute("PvPEnabled") == true and b:GetAttribute("PvPEnabled") == true
				and a:GetAttribute("PvPSafeShield") ~= true and b:GetAttribute("PvPSafeShield") ~= true
				and (a:GetAttribute("LobbyCode") or "") == (b:GetAttribute("LobbyCode") or "")
		end

		local PlayersSvc: any = {
			PlayerAdded = playerAddedSig,
			PlayerRemoving = playerRemovingSig,
			GetPlayers = function() return table.clone(playerList) end,
			GetPlayerByUserId = function(_, uid: number)
				for _, p in playerList do if p.UserId == uid then return p end end
				return nil
			end,
			GetPlayerFromCharacter = function(_, char: any)
				for _, p in playerList do if p.Character == char then return p end end
				return nil
			end,
		}

		local function addPlayer(uid: number, name: string, initAttrs: { [string]: any }?, charOpts: any?)
			local attrs: { [string]: any } = { CityMode = "Passive", LobbyCode = "", PvPEnabled = false, PvPSafeShield = false }
			if initAttrs then for k, v in initAttrs do attrs[k] = v end end
			local attrSigs: { [string]: any } = {}
			local charAddedSig = makeSignal()
			local char, hum, root = makeCharacter(100, V3(uid * 10, 4, 0), charOpts)
			local plr: any = {
				UserId = uid,
				Name = name,
				DisplayName = name,
				Parent = PlayersSvc,
				Character = char,
				CharacterAdded = charAddedSig,
				GetAttribute = function(_, k: string) return attrs[k] end,
				SetAttribute = function(_, k: string, v: any)
					local prev = attrs[k]
					attrs[k] = v
					if prev ~= v and attrSigs[k] then attrSigs[k]:Fire() end
				end,
				GetAttributeChangedSignal = function(_, k: string)
					if not attrSigs[k] then attrSigs[k] = makeSignal() end
					return attrSigs[k]
				end,
			}
			table.insert(playerList, plr)
			playerAddedSig:Fire(plr)
			return plr, hum, root, attrs
		end

		local function removePlayer(plr: any)
			local idx = table.find(playerList, plr)
			if idx then table.remove(playerList, idx) end
			plr.Parent = nil
			playerRemovingSig:Fire(plr)
		end

		local toastRemote = {
			FireClient = function(_, p: any, msg: string, accent: string)
				table.insert(toasts, { Player = p, Msg = msg, Accent = accent })
			end,
		}
		local remotesStub = {
			Names = { ToastEvent = "ToastEvent", VfxImpactEvent = "VfxImpactEvent" },
			get = function(name: string)
				if name == "ToastEvent" then return toastRemote end
				return { FireAllClients = function() end, FireClient = function() end }
			end,
		}
		local progressionStub = {
			AwardCash = function(p: any, amount: number, _pos: any, label: string)
				table.insert(awards, { Player = p, Amount = amount, Label = label })
			end,
		}
		local lobbyStub = { CanDamagePlayer = canDamageFn }

		local fakeGame: any
		fakeGame = {
			PrivateServerId = opts.PrivateServerId or "",
			ReplicatedStorage = { Shared = { Remotes = "Remotes", GameConfig = "GameConfig" } },
			GetService = function(_, name: string)
				if name == "Players" then return PlayersSvc end
				if name == "ReplicatedStorage" then return fakeGame.ReplicatedStorage end
				error("Unexpected service " .. name)
			end,
		}
		local fakeWorkspace: any = {
			GetServerTimeNow = function() return now end,
		}
		local fakeScript = {
			Parent = {
				Parent = {
					Data = { ProgressionAndCrates = "ProgressionAndCrates", MultiplayerLobbyService = "MultiplayerLobbyService" },
					Vehicles = { Bounties = "Bounties" },
				},
			},
		}

		local Bounties = load("src/server/Vehicles/Bounties.luau", {
			game = fakeGame,
			workspace = fakeWorkspace,
			script = fakeScript,
			require = function(target: any)
				if target == "Remotes" then return remotesStub end
				if target == "ProgressionAndCrates" then return progressionStub end
				if target == "MultiplayerLobbyService" then return lobbyStub end
				error("Unexpected require: " .. tostring(target))
			end,
		})

		return {
			Bounties = Bounties,
			PlayersSvc = PlayersSvc,
			addPlayer = addPlayer,
			removePlayer = removePlayer,
			setNow = function(t: number) now = t end,
			getNow = function() return now end,
			awards = awards,
			toasts = toasts,
			fakeGame = fakeGame,
			fakeWorkspace = fakeWorkspace,
			remotesStub = remotesStub,
			lobbyStub = lobbyStub,
		}
	end

	test("Bounties enforce public multi-player eligibility, 60s survival ($250), and expiry rejection", function()
		local h = makeHarness()
		local p1, hum1 = h.addPlayer(1, "SoloRunner")
		-- 1-player server must never activate a bounty
		h.Bounties.update(p1, 3)
		eq(h.Bounties.isActive(p1), false)
		eq(p1:GetAttribute("BountyUntil") or 0, 0)

		-- Second player in Solo or Private Lobby must not unlock bounty
		local p2 = h.addPlayer(2, "PrivatePal", { CityMode = "Solo" })
		h.Bounties.update(p1, 4)
		eq(h.Bounties.isActive(p1), false, "Solo mode player must not count as public peer")
		p2:SetAttribute("CityMode", "Passive")
		p2:SetAttribute("LobbyCode", "ROOM99")
		h.Bounties.update(p1, 4)
		eq(h.Bounties.isActive(p1), false, "Private lobby peer must not unlock public bounty")

		-- Both public -> 3+ stars activates 60s bounty
		p2:SetAttribute("LobbyCode", "")
		h.Bounties.update(p1, 3)
		eq(h.Bounties.isActive(p1), true)
		eq(p1:GetAttribute("BountyUntil"), 160)

		-- Record valid assist, then let bounty expire -> late claim rejected, survival paid once
		eq(h.Bounties.recordAssist(p2, p1, "Police"), true)
		h.setNow(160)
		eq(h.Bounties.claim(p2, p1, "Assist"), false, "Expired bounty cannot be claimed")
		h.Bounties.update(p1, 3)
		eq(#h.awards, 1)
		eq(h.awards[1].Player, p1)
		eq(h.awards[1].Amount, 250)
		eq(h.awards[1].Label, "Bounty survived")

		-- Second update at 3+ stars does not double-pay during the same run
		h.setNow(180)
		h.Bounties.update(p1, 5)
		eq(#h.awards, 1, "Uninterrupted 3+ star run pays at most once")

		-- Dead player at expiry must NOT earn survival cash
		h.Bounties.update(p1, 0) -- resets run
		h.Bounties.update(p1, 3) -- new run starts at 180, deadline 240
		hum1.Health = 0
		h.setNow(240)
		h.Bounties.update(p1, 3)
		eq(#h.awards, 1, "Dead player at expiry must not receive survival payout")
	end)

	test("Mutual PvP Duel capture pays $250 once and Passive protection blocks DuelHit", function()
		local h = makeHarness()
		local attacker, _, aRoot = h.addPlayer(1, "Attacker", { CityMode = "Passive", PvPEnabled = false })
		local victim, vHum = h.addPlayer(2, "Victim", { CityMode = "Passive", PvPEnabled = false })
		h.Bounties.update(victim, 3)
		eq(h.Bounties.isActive(victim), true)

		local rayHitTarget: any = nil
		h.fakeWorkspace.Raycast = function() return rayHitTarget end
		local duelHit = load("src/server/Combat/DuelHit.luau", {
			game = h.fakeGame,
			workspace = h.fakeWorkspace,
			script = {
				Parent = {
					Parent = {
						Data = { MultiplayerLobbyService = "Lobby" },
						Vehicles = { Bounties = "Bounties" },
					},
				},
			},
			RaycastParams = { new = function() return {} end },
			require = function(target: any)
				if target == "GameConfig" then return { Melee = { PunchDamage = 120, ShoveImpulse = 30 } } end
				if target == "Remotes" then return h.remotesStub end
				if target == "Lobby" then return h.lobbyStub end
				if target == "Bounties" then return h.Bounties end
				error("Unexpected require: " .. tostring(target))
			end,
		})

		rayHitTarget = {
			Instance = { FindFirstAncestorOfClass = function() return victim.Character end },
			Position = V3(12, 4, 0),
			Normal = V3(-1, 0, 0),
		}
		aRoot.Position = V3(10, 4, 0)
		victim.Character:FindFirstChild("HumanoidRootPart").Position = V3(14, 4, 0)

		-- Passive attacker cannot hit Passive victim
		eq(duelHit(attacker, attacker.Character, aRoot, V3(1, 0, 0), 8, false), false)
		eq(vHum.Health, 100, "Passive victim must take zero damage")
		eq(h.Bounties.claim(attacker, victim, "Duel"), false)

		-- Attacker opts into PvP, victim stays Passive -> still blocked
		attacker:SetAttribute("PvPEnabled", true)
		attacker:SetAttribute("CityMode", "PvP")
		eq(duelHit(attacker, attacker.Character, aRoot, V3(1, 0, 0), 8, false), false)
		eq(vHum.Health, 100, "Passive victim protected against PvP attacker")

		-- Victim opts into PvP with Safe Shield -> still blocked
		victim:SetAttribute("PvPEnabled", true)
		victim:SetAttribute("CityMode", "PvP")
		victim:SetAttribute("PvPSafeShield", true)
		eq(duelHit(attacker, attacker.Character, aRoot, V3(1, 0, 0), 8, false), false)
		eq(vHum.Health, 100, "Safe-shielded victim protected")

		-- Both PvP without shield -> DuelHit deals damage, sets DuelUntil, claims $250 once
		victim:SetAttribute("PvPSafeShield", false)
		eq(duelHit(attacker, attacker.Character, aRoot, V3(1, 0, 0), 8, false), true)
		eq(vHum.Health, 0)
		eq(attacker:GetAttribute("DuelUntil"), 105)
		eq(victim:GetAttribute("DuelUntil"), 105)
		eq(#h.awards, 1)
		eq(h.awards[1].Player, attacker)
		eq(h.awards[1].Amount, 250)
		eq(h.awards[1].Label, "Bounty captured")

		-- Duplicate claims & deferred death resolution must pay nothing extra
		eq(h.Bounties.claim(attacker, victim, "Duel"), false)
		eq(h.Bounties.claim(attacker, victim, "Assist"), false)
		eq(h.Bounties.onVictimDied(victim), false)
		eq(#h.awards, 1, "No duplicate bounty payouts allowed")
	end)

	test("Police Assist requires verified recent server contribution and rejects bystander/self/stale claims", function()
		local h = makeHarness()
		local victim, vHum = h.addPlayer(1, "Fugitive", { CityMode = "Passive" })
		local helper = h.addPlayer(2, "Helper", { CityMode = "Passive" })
		local bystander = h.addPlayer(3, "Bystander", { CityMode = "Passive" })
		h.Bounties.update(victim, 4)

		-- Unverified direct Assist claim & invalid source & self-claim must all fail
		eq(h.Bounties.claim(bystander, victim, "Assist"), false, "Unverified Assist must be rejected")
		eq(h.Bounties.claim(victim, victim, "Assist"), false, "Self-claim must be rejected")
		eq(h.Bounties.recordAssist(victim, victim, "Police"), false, "Self-assist must be rejected")
		eq(h.Bounties.claim(helper, victim, "InvalidSource"), false)

		-- Pure unassisted police kill pays nobody
		vHum.Health = 0
		eq(h.Bounties.recordPoliceHit(victim, true), false, "Unassisted police kill pays nobody")
		eq(#h.awards, 0)

		-- New 3+ star run after respawn
		h.Bounties.update(victim, 0)
		local char2, hum2 = makeCharacter(100, V3(10, 4, 0))
		victim.Character = char2
		h.Bounties.onCharacterReset(victim)
		h.setNow(120)
		h.Bounties.update(victim, 3)

		-- Stale Police assist (>12s old) is rejected
		eq(h.Bounties.recordAssist(helper, victim, "Police"), true)
		h.setNow(133)
		eq(h.Bounties.claim(helper, victim, "Assist"), false, "Stale assist (>12s) must be rejected")

		-- Fresh Police assist + lethal Police shot credits Passive helper $250 once
		eq(h.Bounties.recordAssist(helper, victim, "Police"), true)
		h.setNow(136)
		hum2.Health = 0
		eq(h.Bounties.recordPoliceHit(victim, true), true)
		eq(#h.awards, 1)
		eq(h.awards[1].Player, helper)
		eq(h.awards[1].Amount, 250)
		eq(h.awards[1].Label, "Bounty captured")

		-- Deferred death & second lethal police shot cannot duplicate payout
		eq(h.Bounties.onVictimDied(victim), false)
		eq(h.Bounties.recordPoliceHit(victim, true), false)
		eq(#h.awards, 1)
	end)

	test("Player-owned Trap Assist preserves Passive protections and credits trap owner on takedown", function()
		local h = makeHarness()
		local trapOwner = h.addPlayer(10, "TrapMaker", { CityMode = "Passive", PvPEnabled = false })
		local victim, vHum, vRoot = h.addPlayer(11, "WantedPassive", { CityMode = "Passive", PvPEnabled = false })
		local alerts: { { Origin: Vector3, Threat: string, Actor: any } } = {}

		local trapAttr = load("src/server/Contraptions/TrapBountyAttribution.luau", {
			game = h.fakeGame,
			workspace = h.fakeWorkspace,
			script = {
				Parent = {
					Parent = {
						WaitForChild = function(_, name: string)
							return { WaitForChild = function(_, sub: string) return name .. "/" .. sub end }
						end,
					},
				},
			},
			require = function(target: any)
				if target == "Vehicles/Bounties" then return h.Bounties end
				if target == "Data/MultiplayerLobbyService" then return h.lobbyStub end
				error("Unexpected require: " .. tostring(target))
			end,
		})

		-- Non-bounty Passive player is completely ignored by traps
		local collected: { any } = {}
		trapAttr.CollectActiveBountyPlayers(collected)
		eq(#collected, 0, "Non-bounty players must not be collected by traps")
		eq(trapAttr.StrikePlayer(nil, trapOwner.UserId, victim, vRoot, V3(0, 90, 0), 52), false)
		eq(vHum.Health, 100)

		-- Activate 3+ star bounty on Passive victim
		h.Bounties.update(victim, 3)
		trapAttr.CollectActiveBountyPlayers(collected)
		eq(#collected, 1, "Active bounty target should be collected")
		eq(collected[1].Player, victim)

		-- Victim's OWN trap never credits self or harms self
		eq(trapAttr.StrikePlayer(nil, victim.UserId, victim, vRoot, V3(0, 90, 0), 52), false)
		eq(vHum.Health, 100)

		-- Passive trap owner hits Passive active bounty victim: 0 HP damage, 0 body fling, alerts Police, records Trap assist!
		local mockDeps = {
			NpcBrain = {
				AlertNearby = function(pos: Vector3, _rad: number, threat: string, actor: any)
					table.insert(alerts, { Origin = pos, Threat = threat, Actor = actor })
				end,
			},
		}
		eq(trapAttr.StrikePlayer(mockDeps, trapOwner.UserId, victim, vRoot, V3(0, 95, 0), 52), true)
		eq(vHum.Health, 100, "Passive bounty victim must take 0 HP damage from another player's trap")
		eq(vRoot.AssemblyLinearVelocity, V3(0, 0, 0), "Passive bounty victim must not be body-flung by another player's trap")
		eq(#alerts, 1, "Trap should alert nearby Police to trapped bounty suspect")
		eq(alerts[1].Actor, victim.Character)

		-- Police take down trapped victim within 12s -> trap owner earns $250 once!
		h.setNow(104)
		vHum.Health = 0
		eq(h.Bounties.recordPoliceHit(victim, true), true)
		eq(#h.awards, 1)
		eq(h.awards[1].Player, trapOwner)
		eq(h.awards[1].Amount, 250)

		-- Mutual PvP trap kill: vehicle trap hit + lethal PvP trap hit
		h.Bounties.update(victim, 0)
		local char2, hum2, root2 = makeCharacter(40, V3(20, 4, 0), { BodyArmor = 10 })
		victim.Character = char2
		h.Bounties.onCharacterReset(victim)
		trapOwner:SetAttribute("PvPEnabled", true); trapOwner:SetAttribute("CityMode", "PvP")
		victim:SetAttribute("PvPEnabled", true); victim:SetAttribute("CityMode", "PvP")
		h.setNow(120)
		h.Bounties.update(victim, 3)

		eq(trapAttr.StrikePlayer(mockDeps, trapOwner.UserId, victim, root2, V3(0, 80, 0), 52), true)
		eq(hum2.Health, 0, "Mutual PvP trap damage respects armor (52 - 10 = 42 >= 40 HP) and KOs")
		eq(root2.AssemblyLinearVelocity, V3(0, 80, 0))
		eq(#h.awards, 2, "Lethal mutual PvP trap immediately awards $250")
		eq(h.awards[2].Player, trapOwner)

		-- Vehicle trap attribution credits owner on driver takedown, rejects self-owned trap
		h.Bounties.update(victim, 0)
		local char3, hum3 = makeCharacter(100, V3(30, 4, 0), { Sit = true })
		victim.Character = char3
		h.Bounties.onCharacterReset(victim)
		h.setNow(140)
		h.Bounties.update(victim, 3)
		local fakeSeat: any = {
			Name = "DriverSeat",
			Occupant = hum3,
			IsA = function(_, cls: string) return cls == "VehicleSeat" end,
		}
		local fakeVeh: any = {
			FindFirstChild = function(_, name: string) return if name == "DriverSeat" then fakeSeat else nil end,
		}
		eq(trapAttr.RecordVehicleHit(victim.UserId, fakeVeh), false, "Self-owned trap on own vehicle rejected")
		eq(trapAttr.RecordVehicleHit(trapOwner.UserId, fakeVeh), true)
		hum3.Health = 0
		eq(h.Bounties.onVictimDied(victim), true, "Trap-linked vehicle death credits trap owner")
		eq(#h.awards, 3)
		eq(h.awards[3].Player, trapOwner)
	end)

	test("Disconnects, mode switches, respawns, and tie-breaking handle bounty cleanup cleanly", function()
		local h = makeHarness()
		local victim, vHum = h.addPlayer(1, "Target")
		local hunterA = h.addPlayer(2, "HunterA")
		local hunterB = h.addPlayer(3, "HunterB")
		h.Bounties.update(victim, 3)

		-- HunterA assists at t=100, HunterB assists at t=104; HunterB disconnects -> HunterA wins!
		eq(h.Bounties.recordAssist(hunterA, victim, "Trap"), true)
		h.setNow(104)
		eq(h.Bounties.recordAssist(hunterB, victim, "Police"), true)
		h.removePlayer(hunterB)
		h.setNow(106)
		vHum.Health = 0
		eq(h.Bounties.recordPoliceHit(victim, true), true)
		eq(#h.awards, 1)
		eq(h.awards[1].Player, hunterA, "Disconnected HunterB purged; eligible HunterA credited")

		-- Respawn clears old assists so new 3+ star run cannot pay stale hunter
		h.Bounties.update(victim, 0)
		local char2, hum2 = makeCharacter(100, V3(0, 4, 0))
		victim.Character = char2
		h.setNow(120)
		h.Bounties.update(victim, 3)
		eq(h.Bounties.recordAssist(hunterA, victim, "Trap"), true)
		local char3, hum3 = makeCharacter(100, V3(0, 4, 0))
		victim.Character = char3
		victim.CharacterAdded:Fire(char3) -- triggers onCharacterReset
		eq(h.Bounties.claim(hunterA, victim, "Assist"), false, "Respawn clears prior-life assists")

		-- Hunter entering Private Lobby is disqualified and 2->1 public drop cancels bounty
		eq(h.Bounties.recordAssist(hunterA, victim, "Police"), true)
		hunterA:SetAttribute("LobbyCode", "PRIV01")
		eq(h.Bounties.isActive(victim), false, "Dropping to 1 public player cancels active bounty")
		eq(h.Bounties.claim(hunterA, victim, "Assist"), false, "Private-lobby hunter cannot claim")
		eq(#h.awards, 1)

		-- Victim disconnect cleans up cleanly and rejects late claims
		hunterA:SetAttribute("LobbyCode", "")
		h.Bounties.update(victim, 3)
		eq(h.Bounties.recordAssist(hunterA, victim, "Trap"), true)
		h.removePlayer(victim)
		eq(h.Bounties.claim(hunterA, victim, "Assist"), false, "Disconnected victim cannot be claimed")
		hum2.Health = 0; hum3.Health = 0
		eq(#h.awards, 1)
	end)

	test("SessionChoice enforces Studio Solo player-count gate and 5s DuelUntil mode-switch lock", function()
		local now = 50
		local playerList: { any } = {}
		local PlayersSvc: any = {
			GetPlayers = function() return table.clone(playerList) end,
			PlayerRemoving = makeSignal(),
		}
		local session = load("src/server/Data/SessionChoice.luau", {
			game = {
				PlaceId = 75418939513887,
				PrivateServerId = "",
				PrivateServerOwnerId = 0,
				GetService = function(_, s: string)
					if s == "Players" then return PlayersSvc end
					if s == "RunService" then return { IsStudio = function() return true end } end
					if s == "TeleportService" then return { TeleportInitFailed = makeSignal() } end
					error("Unexpected service " .. s)
				end,
			},
			workspace = { GetServerTimeNow = function() return now end },
			task = { delay = function() end },
		})

		local function mkPlr(uid: number, attrs: { [string]: any })
			local p: any = {
				UserId = uid,
				GetAttribute = function(_, k: string) return attrs[k] end,
				SetAttribute = function(_, k: string, v: any) attrs[k] = v end,
				GetAttributeChangedSignal = function() return makeSignal() end,
				GetJoinData = function() return { SourcePlaceId = 0, TeleportData = nil } end,
			}
			table.insert(playerList, p)
			return p, attrs
		end

		local p1, a1 = mkPlr(1, { CityNewVisitor = true })
		session.arrive(p1)
		eq(a1.CityMode, "Passive", "Fresh visitor must auto-enter Passive")

		local state1 = { PvPEnabled = false, SafeShieldUntil = 180, ShieldNotifiedExpired = false }
		local noop = function() end

		-- 1-player Studio Solo works
		eq(session.handle(p1, "PlaySolo", state1, noop, noop), true)
		eq(a1.CityMode, "Solo")
		eq(a1.CityModeError, nil)

		-- Return to Passive, then add 2nd player -> Studio Solo must fail with clear message
		eq(session.handle(p1, "PlayPassive", state1, noop, noop), true)
		eq(a1.CityMode, "Passive")
		mkPlr(2, { CityNewVisitor = true })
		eq(session.handle(p1, "PlaySolo", state1, noop, noop), true)
		eq(a1.CityMode, "Passive")
		eq(a1.CityModeError, "Solo preview requires a one-player Studio test.")

		-- Active DuelUntil blocks mode switching for 5s
		a1.DuelUntil = 55
		eq(session.handle(p1, "PlayPvP", state1, noop, noop), true)
		eq(a1.CityMode, "Passive", "DuelUntil must block mode switches")
		eq(a1.CityModeError, "Duel active • wait 5s")
		now = 55
		eq(session.handle(p1, "PlayPvP", state1, noop, noop), true)
		eq(a1.CityMode, "PvP")
		eq(state1.PvPEnabled, true)
		eq(state1.SafeShieldUntil, 0)
	end)

	test("NpcGunfire attributes lethal Cop/Chopper kills to Bounties while ignoring Gang kills", function()
		local h = makeHarness()
		local victim, vHum, vRoot = h.addPlayer(1, "Suspect", { CityMode = "Passive" })
		local helper = h.addPlayer(2, "Spotter", { CityMode = "Passive" })
		h.Bounties.update(victim, 4)
		eq(h.Bounties.recordAssist(helper, victim, "Police"), true)

		local rayHitTarget: any = {
			Instance = { FindFirstAncestorOfClass = function() return victim.Character end },
			Position = vRoot.Position,
			Normal = V3(0, 0, 1),
		}
		h.fakeWorkspace.Raycast = function() return rayHitTarget end
		local gunfire = load("src/server/AI/NpcGunfire.luau", {
			game = {
				PrivateServerId = "",
				GetService = function(_, s: string)
					if s == "Players" then return h.PlayersSvc end
					if s == "Debris" then return { AddItem = function() end } end
					if s == "ReplicatedStorage" then
						return { WaitForChild = function() return { WaitForChild = function() return "RagdollHandler" end } end }
					end
					error("Unexpected service " .. s)
				end,
			},
			workspace = h.fakeWorkspace,
			script = {
				Parent = {
					Parent = {
						WaitForChild = function(_, name: string)
							return { WaitForChild = function(_, sub: string) return name .. "/" .. sub end }
						end,
					},
				},
			},
			RaycastParams = { new = function() return {} end },
			Instance = {
				new = function()
					return { Play = function() end }
				end,
			},
			task = { delay = function() end },
			require = function(target: any)
				if target == "RagdollHandler" then return {} end
				if target == "Vehicles/Bounties" then return h.Bounties end
				error("Unexpected require: " .. tostring(target))
			end,
		})

		local function makeNpc(attrs: { [string]: any })
			local nRoot: any = {
				Parent = true,
				Position = V3(10, 4, 20),
				CFrame = roblox.CFrame.new(10, 4, 20),
			}
			local npc: any = {
				Parent = true,
				GetAttribute = function(_, k: string) return attrs[k] end,
			}
			return npc, nRoot
		end

		-- Gang shot kills victim -> must NOT trigger police bounty payout!
		local gangNpc, gangRoot = makeNpc({ GangId = "Red" })
		vHum.Health = 5
		gunfire.FireBurst(gangNpc, gangRoot, victim.Character, vRoot, nil)
		eq(vHum.Health, 0)
		eq(#h.awards, 0, "Gang gunfire must not credit Police bounty assist")

		-- Cop shot kills victim -> MUST resolve Police bounty assist & pay $250 once!
		vHum.Health = 5
		local copNpc, copRoot = makeNpc({ Archetype = "Cop" })
		gunfire.FireBurst(copNpc, copRoot, victim.Character, vRoot, nil)
		eq(vHum.Health, 0)
		eq(#h.awards, 1)
		eq(h.awards[1].Player, helper)
		eq(h.awards[1].Amount, 250)
	end)
end
