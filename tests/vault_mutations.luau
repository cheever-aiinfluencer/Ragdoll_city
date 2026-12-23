--!strict
-- Deterministic Lune tests for Session 6: Bio-Lab, Mutations, Vault & Apex.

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

	local alchemyCatalog = loadModuleFromPath("src/shared/AlchemyCatalog.luau", {
		script = { Parent = { WaitForChild = function(_, n: string) return n end } },
		require = function(k: string)
			if k == "Types" then return {} end
			error("Unexpected require in AlchemyCatalog: " .. tostring(k))
		end,
	})

	test("AlchemyCatalog has 8 serums, 22 unique recipes, and order-independent resolution", function()
		assertEq(#alchemyCatalog.SerumOrder, 8, "Must have exactly 8 base serums")
		local count = 0
		for _ in alchemyCatalog.Serums do count += 1 end
		assertEq(count, 8)
		assertEq(#alchemyCatalog.Recipes, 22, "Must have exactly 22 official mutation recipes")

		-- Test resolution order independence
		local r1 = alchemyCatalog.ResolveRecipe({"Fire", "Bouncy"})
		assert(r1 ~= nil, "Recipe must resolve")
		assertEq(r1.Id, "FireBounce")
		local r2 = alchemyCatalog.ResolveRecipe({"Bouncy", "Fire"})
		assertEq(r2.Id, "FireBounce", "Resolution must be order-independent")

		local r3 = alchemyCatalog.ResolveRecipe({"Giant", "Fire", "Aggressive"})
		assertEq(r3.Id, "ApexBoss", "3-ingredient recipe must resolve")
	end)

	test("SerumMixerService processes experimental blends and official recipes correctly", function()
		local nowClock = 100.0
		local fxList: { { kind: string, extra: any } } = {}
		local toasts: { { player: any, text: string, kind: string } } = {}
		local mutatedDummies = 0

		local dummyRoot = {
			Position = roblox.Vector3.new(0, 0, 0),
			AssemblyMass = 5,
		}
		local dummyHum = { Health = 100 }
		local dummyModel: any = {
			Parent = true,
			Name = "Dummy1",
			PrimaryPart = dummyRoot,
			GetAttribute = function(_, k)
				if k == "IsDummy" then return true end
				return nil
			end,
			SetAttribute = function() end,
			FindFirstChildOfClass = function(_, c) return if c == "Humanoid" then dummyHum else nil end,
			FindFirstChild = function(_, n) return if n == "HumanoidRootPart" then dummyRoot else nil end,
			GetDescendants = function() return {} end,
			ScaleTo = function() end,
			GetPivot = function() return roblox.CFrame.new() end,
			PivotTo = function() end,
			Destroying = makeSig(),
		}

		local playerObj: any = {
			Name = "Cheever", Parent = true,
			Character = { FindFirstChild = function() return dummyRoot end },
		}

		local profiles: { [any]: any } = {
			[playerObj] = { DiscoveredMutations = {} }
		}

		local toastRemote = { FireClient = function(_, p: any, text: string, kind: string) table.insert(toasts, {player = p, text = text, kind = kind}) end }
		local alchemyCodexSync = { FireClient = function() end }
		local vfxRemote = { FireAllClients = function() end }
		local voiceRemote = { FireAllClients = function() end }
		local mixRequestSig = makeSig()

		local remotesStub = {
			Names = { ToastEvent = "ToastEvent", AlchemyCodexSync = "AlchemyCodexSync", RequestMixSerum = "RequestMixSerum", VfxImpactEvent = "VfxImpactEvent", NpcVoiceEvent = "NpcVoiceEvent" },
			get = function(n: string)
				if n == "ToastEvent" then return toastRemote end
				if n == "AlchemyCodexSync" then return alchemyCodexSync end
				if n == "RequestMixSerum" then return { OnServerEvent = mixRequestSig } end
				if n == "VfxImpactEvent" then return vfxRemote end
				if n == "NpcVoiceEvent" then return voiceRemote end
				return nil
			end,
		}

		local fakeGame = {
			GetService = function(_, svc: string)
				if svc == "ReplicatedStorage" then
					return {
						WaitForChild = function(_, n: string)
							return { WaitForChild = function(_, m: string) return n .. "/" .. m end }
						end
					}
				end
				if svc == "RunService" then return { Heartbeat = makeSig() } end
				return {}
			end,
		}

		local mutationRunner = loadModuleFromPath("src/server/Alchemy/MutationEffectsRunner.luau", {
			game = fakeGame,
			script = { Parent = { WaitForChild = function(_, n) return n end } },
			os = { clock = function() return nowClock end },
			require = function(k: string)
				if k == "Remotes" then return remotesStub end
				if k == "Types" then return {} end
				if k == "MutationAuraActions" then return {
					GetRoot = function(m: any) return m.PrimaryPart end,
					AddBadge = function() return { Parent = true, Destroy = function() end } end,
					StepAuras = function() end,
					DetonateBlimp = function() end,
					AlertNearby = function() end,
					TriggerBrawlAggro = function() end,
					EmitPitchedBark = function() mutatedDummies += 1 end,
				} end
				error("Unexpected require in MutationEffectsRunner: " .. tostring(k))
			end,
		})

		local mixer = loadModuleFromPath("src/server/Alchemy/SerumMixerService.luau", {
			game = fakeGame,
			script = { Parent = { WaitForChild = function(_, n) return n end } },
			os = { clock = function() return nowClock end },
			task = { spawn = function(fn: any) fn() end, delay = function(t: any, fn: any) end },
			require = function(k: string)
				if k == "AlchemyCatalog" then return alchemyCatalog end
				if k == "Remotes" then return remotesStub end
				if k == "Types" then return {} end
				if k == "WorldAnchors" then return {
					isInsideLab = function() return true end,
					Alchemy = { MixerStationPos = roblox.Vector3.zero, StreetUnleashPos = roblox.Vector3.zero }
				} end
				if k == "MixerStationBuilder" then return { Build = function() return nil, { Triggered = makeSig() } end, FlashVat = function() end } end
				if k == "MutationEffectsRunner" then return mutationRunner end
				error("Unexpected require in SerumMixerService: " .. tostring(k))
			end,
		})

		mixer.Init({
			DummySpawner = { SpawnDummy = function() return dummyModel end },
			ProfileService = {
				GetProfile = function(p: any) return profiles[p] end,
				UnlockMutation = function(p: any, id: string) profiles[p].DiscoveredMutations[id] = true end,
			},
			StuntClipboard = { AwardCash = function() end },
		})
		
		-- Test an experimental blend
		mixRequestSig:Fire(playerObj, {"Fire", "Cryo", "Magnet"}, "NearestLab", nil)
		assertEq(mutatedDummies, 1, "Experimental blend should trigger mutation")
		assert(string.find(toasts[#toasts].text, "Experimental Blend", 1, true) ~= nil)

		-- Test an official recipe
		nowClock += 1.0
		mixRequestSig:Fire(playerObj, {"Fire", "Bouncy"}, "NearestLab", nil)
		assertEq(mutatedDummies, 2, "Official recipe should trigger mutation")
		assert(string.find(toasts[#toasts].text, "Discovered", 1, true) ~= nil, "First time craft should show Discovered")
		assertEq(profiles[playerObj].DiscoveredMutations["FireBounce"], true)
	end)

	test("ContainmentVault logic handles 8+ mutations properly", function()
		local nowClock = 100.0
		local toasts: { { player: any, text: string, kind: string } } = {}
		
		local playerObj: any = {
			Name = "Cheever", Parent = true,
			Character = { PrimaryPart = { Position = roblox.Vector3.new(0, 14, -79), AssemblyLinearVelocity = roblox.Vector3.zero, AssemblyAngularVelocity = roblox.Vector3.zero } },
		}
		playerObj.Character.FindFirstChildOfClass = function() return { Health = 100, Sit = false } end

		local profiles: { [any]: any } = {
			[playerObj] = { DiscoveredMutations = {} }
		}

		local toastRemote = { FireClient = function(_, p: any, text: string, kind: string) table.insert(toasts, {player = p, text = text, kind = kind}) end }
		
		local remotesStub = {
			Names = { ToastEvent = "ToastEvent" },
			get = function(n: string)
				if n == "ToastEvent" then return toastRemote end
				return nil
			end,
		}

		local entryTrigger = makeSig()
		local launchTrigger = makeSig()
		local backTrigger = makeSig()

		local vault = loadModuleFromPath("src/server/Vault/ContainmentVault.luau", {
			game = {
				ReplicatedStorage = { Shared = { Remotes = "Remotes", AlchemyCatalog = "AlchemyCatalog" } },
				GetService = function(_, svc: string)
					if svc == "Debris" then return { AddItem = function() end } end
					return {}
				end
			},
			script = { Parent = { Parent = { Alchemy = { MutationEffectsRunner = "Effects" } } } },
			workspace = { FindFirstChild = function() return nil end, Gravity = 196.2 },
			task = { spawn = function(fn: any) end, wait = function() end },
			os = { clock = function() return nowClock end },
			require = function(k: string)
				if k == "Remotes" then return remotesStub end
				if k == "AlchemyCatalog" then return alchemyCatalog end
				if k == "Effects" then return { ApplyMutation = function() end } end
				if k == "src/server/Vault/VaultShell.luau" then return function()
					return { Triggered = entryTrigger, Parent = { Position = roblox.Vector3.zero }, MaxActivationDistance = 10 },
					       { Triggered = launchTrigger, Parent = { Position = roblox.Vector3.zero }, MaxActivationDistance = 10 },
					       { Triggered = backTrigger, Parent = { Position = roblox.Vector3.zero }, MaxActivationDistance = 10 },
					       roblox.Vector3.zero
				end end
				error("Unexpected require in ContainmentVault: " .. tostring(k))
			end,
		})

		vault.Init(
			{ SpawnDummy = function() return { SetAttribute = function() end } end, DespawnDummy = function() end },
			{ GetProfile = function(p: any) return profiles[p] end }
		)

		-- Enter with 0 mutations
		entryTrigger:Fire(playerObj)
		assert(string.find(toasts[#toasts].text, "Vault locked", 1, true) ~= nil, "Should be locked with 0 mutations")

		-- Add 8 mutations
		for i = 1, 8 do
			profiles[playerObj].DiscoveredMutations[alchemyCatalog.Recipes[i].Id] = true
		end

		-- Enter with 8 mutations
		entryTrigger:Fire(playerObj)
		assert(string.find(toasts[#toasts].text, "Vault unlocked", 1, true) ~= nil, "Should be unlocked with 8 mutations")
	end)
end
