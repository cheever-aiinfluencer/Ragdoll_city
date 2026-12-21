--!strict
-- Deterministic client voice contracts: Pause() cleanup (no :Stop()), 2.6s slow-load watchdog, failed loads.
return function(test: any, load: any, roblox: any, eq: any)
	local v3 = roblox.Vector3.new
	local function makeSignal()
		local listeners: { (...any) -> () } = {}
		local sig: any = {}
		function sig:Connect(fn: (...any) -> ())
			table.insert(listeners, fn)
			return { Disconnect = function() local i = table.find(listeners, fn); if i then table.remove(listeners, i) end end }
		end
		function sig:Once(fn: (...any) -> ())
			local conn: any = nil
			conn = sig:Connect(function(...) if conn then conn:Disconnect() end; fn(...) end)
			return conn
		end
		function sig:Fire(...)
			for _, fn in table.clone(listeners) do fn(...) end
		end
		return sig
	end

	local function buildHarness(loadBehavior: (tts: any) -> any)
		local now, timers, mixActive, onVoiceEvent = 0, {}, 0, nil :: ((any) -> ())?
		local createdTts: { any }, createdEmitters: { any }, createdWires: { any } = {}, {}, {}
		local function schedule(delaySec: number, fn: () -> ())
			table.insert(timers, { due = now + delaySec, fn = fn })
		end
		local function advance(targetTime: number)
			while true do
				local bestIdx, bestDue = nil, math.huge
				for i, item in timers do
					if item.due <= targetTime and item.due < bestDue then bestIdx, bestDue = i, item.due end
				end
				if not bestIdx then break end
				local item = table.remove(timers, bestIdx)
				now = item.due
				item.fn()
			end
			now = targetTime
		end
		local function makeInst(cls: string)
			local children, attrs = {}, {}
			local destroying = makeSignal()
			local inst: any = { ClassName = cls, Name = cls, Parent = nil, Destroyed = false, Destroying = destroying }
			inst.IsA = function(_, c: string) return c == cls or (c == "BasePart" and cls == "Part") end
			inst.GetAttribute = function(_, k: string) return attrs[k] end
			inst.SetAttribute = function(_, k: string, val: any) attrs[k] = val end
			inst.GetChildren = function() return table.clone(children) end
			inst.FindFirstChild = function(_, name: string)
				for _, c in children do if c.Name == name then return c end end; return nil
			end
			inst.FindFirstChildOfClass = function(_, c: string)
				for _, ch in children do if ch.ClassName == c then return ch end end; return nil
			end
			inst.Destroy = function(self: any)
				if self.Destroyed then return end
				self.Destroyed = true
				destroying:Fire()
				self.Parent = nil
			end
			setmetatable(inst, {
				__newindex = function(t, k, val)
					if k == "Parent" then
						local old = rawget(t, "_parent")
						if old and old._children then local i = table.find(old._children, t); if i then table.remove(old._children, i) end end
						rawset(t, "_parent", val)
						if val and val._children then table.insert(val._children, t) end
					else rawset(t, k, val) end
				end,
				__index = function(t, k)
					if k == "Parent" then return rawget(t, "_parent") end
					if k == "_children" then return children end
					return nil
				end,
			})
			if cls == "AudioTextToSpeech" then
				inst.IsPlaying, inst.IsLoaded, inst.TimeLength, inst.TimePosition, inst.Volume, inst.Pitch = false, false, 1.4, 0, 0.9, 0
				inst.Ended, inst.PauseCalls, inst.PlayCalls = makeSignal(), 0, 0
				inst.LoadAsync = function(self: any) return loadBehavior(self) end
				inst.Play = function(self: any) self.IsPlaying = true; self.PlayCalls += 1 end
				inst.Pause = function(self: any) self.IsPlaying = false; self.PauseCalls += 1 end
				-- Intentionally NO :Stop() method, matching real Roblox AudioTextToSpeech API!
				table.insert(createdTts, inst)
			elseif cls == "AudioEmitter" then
				inst.SetDistanceAttenuation = function(self: any, curve: any) self.Curve = curve end
				table.insert(createdEmitters, inst)
			elseif cls == "Wire" then
				table.insert(createdWires, inst)
			elseif cls == "Sound" then
				inst.Ended = makeSignal(); inst.Play = function() end
			end
			return inst
		end

		local soundService, dummiesFolder = makeInst("Folder"), makeInst("Folder")
		dummiesFolder.Name = "Dummies"
		local cam = makeInst("Camera"); cam.CFrame = { Position = v3(0, 4, 0) }
		local fakeWorkspace = { CurrentCamera = cam, FindFirstChild = function(_, n: string) return if n == "Dummies" then dummiesFolder else nil end }
		local gameConfig = load("src/shared/GameConfig.luau")
		local taskMock = {
			delay = function(sec: number, fn: () -> ()) schedule(sec, fn) end,
			spawn = function(fn: (...any) -> (), ...: any)
				local co = coroutine.create(fn)
				local ok, err = coroutine.resume(co, ...)
				if not ok then error(err) end
			end,
			wait = function(sec: number?)
				local co = coroutine.running()
				schedule(sec or 0.05, function() local ok, err = coroutine.resume(co); if not ok then error(err) end end)
				return coroutine.yield()
			end,
		}
		local voice = load("src/client/Voice/SpatialVoiceClient.luau", {
			os = { clock = function() return now end },
			task = taskMock,
			workspace = fakeWorkspace,
			TweenInfo = { new = function() return {} end },
			Instance = { new = makeInst },
			script = { Parent = { SpeechCluster = "cluster", Parent = { Audio = { AudioMixController = "mix" } } } },
			game = { GetService = function(_, svc: string)
				if svc == "SoundService" then return soundService end
				if svc == "Debris" then return { AddItem = function() end } end
				if svc == "TweenService" then return { Create = function() return { Play = function() end } end } end
				if svc == "RunService" then return { IsStudio = function() return false end } end
				local fakeShared = { WaitForChild = function(_, n: string) return n end }
				return { WaitForChild = function(_, n: string) return if n == "Shared" then fakeShared else n end }
			end },
			require = function(target: any)
				if target == "GameConfig" then return gameConfig end
				if target == "Remotes" then return { Names = { NpcVoiceEvent = "NpcVoiceEvent" }, get = function()
					return { OnClientEvent = { Connect = function(_, fn: (any) -> ()) onVoiceEvent = fn end } }
				end } end
				if target == "cluster" then return function() end end
				if target == "mix" then return { speech = function() mixActive += 1; return function() mixActive -= 1 end end } end
				return {}
			end,
		})
		voice.Init({})
		local function addDummy(id: string, pos: Vector3)
			local d = makeInst("Model"); d.Name = id; d:SetAttribute("DummyId", id); d.Parent = dummiesFolder
			local h = makeInst("Part"); h.Name = "Head"; h.Position = pos; h.Parent = d; d.PrimaryPart = h
			return d, h
		end
		return {
			emit = function(payload: any) assert(onVoiceEvent); onVoiceEvent(payload) end,
			advance = advance, addDummy = addDummy, cache = function() return soundService:FindFirstChild("NpcTtsCache") end,
			tts = createdTts, emitters = createdEmitters, wires = createdWires, mixActive = function() return mixActive end,
		}
	end

	test("SpatialVoiceClient pauses TTS on head destruction without calling non-existent :Stop()", function()
		local h = buildHarness(function(tts) tts.IsLoaded = true; return roblox.Enum.AssetFetchStatus.Success end)
		local _, head = h.addDummy("VoiceDummy1", v3(0, 4, 8))
		h.emit({ DummyId = "VoiceDummy1", Archetype = "Cop", Category = "Cop", Text = "Unique pause test!", UseTTS = true })
		local stats = h.cache()
		eq(stats:GetAttribute("ActiveSpeechCount"), 1)
		eq(stats:GetAttribute("TtsPlayCount"), 1)
		eq(h.tts[1].IsPlaying, true)
		eq(h.mixActive(), 1)
		head:Destroy()
		eq(h.tts[1].PauseCalls, 1, "Cleanup must call :Pause() on AudioTextToSpeech")
		eq(h.tts[1].IsPlaying, false, "AudioTextToSpeech must stop playing when speaker head is destroyed")
		eq(h.tts[1].TimePosition, 0)
		eq(stats:GetAttribute("ActiveSpeechCount"), 0)
		eq(h.mixActive(), 0)
		eq(h.emitters[1].Destroyed, true)
		eq(h.wires[#h.wires].Destroyed, true)
	end)

	test("SpatialVoiceClient falls back at 2.6s on stalled LoadAsync with zero late playback", function()
		local pendingResume: (() -> ())? = nil
		local h = buildHarness(function(tts)
			if tts.Text ~= "Stalled TTS line!" then return roblox.Enum.AssetFetchStatus.Failure end
			local co = coroutine.running()
			pendingResume = function()
				tts.IsLoaded = true
				local ok, err = coroutine.resume(co, roblox.Enum.AssetFetchStatus.Success)
				if not ok then error(err) end
			end
			return coroutine.yield()
		end)
		h.addDummy("SlowDummy", v3(0, 4, 10))
		h.emit({ DummyId = "SlowDummy", Archetype = "Coward", Category = "Panic", Text = "Stalled TTS line!", UseTTS = true })
		local stats = h.cache()
		h.advance(1.0)
		eq(stats:GetAttribute("FallbackCount"), 0)
		h.advance(2.55)
		eq(stats:GetAttribute("CachedCount"), 0, "2.5s timeout must evict stalled cache entry")
		h.advance(2.65)
		eq(stats:GetAttribute("FallbackCount"), 1, "2.6s watchdog must trigger fallback chirp")
		h.advance(4.0)
		if pendingResume then pendingResume() end
		eq(stats:GetAttribute("TtsPlayCount"), 0, "Late LoadAsync completion must never play delayed TTS")
		eq(stats:GetAttribute("ActiveSpeechCount"), 0)
	end)

	test("SpatialVoiceClient fails over cleanly when TTS LoadAsync fails", function()
		local h = buildHarness(function() return roblox.Enum.AssetFetchStatus.Failure end)
		h.addDummy("FailDummy", v3(0, 4, 10))
		h.emit({ DummyId = "FailDummy", Archetype = "Medic", Category = "Medic", Text = "Failed TTS line!", UseTTS = true })
		local stats = h.cache()
		eq(stats:GetAttribute("FallbackCount"), 1)
		eq(stats:GetAttribute("CachedCount"), 0, "Failed TTS load must not leak cache capacity")
		h.advance(0.8)
		eq(stats:GetAttribute("ActiveSpeechCount"), 0)
	end)
end
