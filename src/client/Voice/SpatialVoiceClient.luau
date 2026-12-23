--!strict
-- Compact floating subtitle pills and cached 3D spatial voice (pre-warmed multi-voice TTS + single-speaker queue).

local Debris, ReplicatedStorage = game:GetService("Debris"), game:GetService("ReplicatedStorage")
local SoundService, TweenService = game:GetService("SoundService"), game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig, Remotes = require(Shared:WaitForChild("GameConfig")), require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

export type SpatialVoiceDeps = { GetPitchScale: (() -> number)? }
type CacheEntry = { Slots: { AudioTextToSpeech }, State: "Loading" | "Ready" | "Failed", LastUsed: number }
type QueuedSpeech = {
	DummyId: string,
	Head: BasePart,
	Role: string,
	VoiceId: string,
	Category: string,
	Text: string,
	UseTTS: boolean,
	PitchScale: number,
	Duration: number,
	Priority: number,
	EnqueuedAt: number,
}

local MAX_CONCURRENT, QUEUE_GAP, QUEUE_MAX_AGE = 1, 0.15, 1.8
local MAX_CACHE, TTS_VOL, BUBBLE_NAME, CACHE_NAME, BUBBLE_DIST = 180, 0.9, "NpcVoiceBubble", "NpcTtsCache", 38
local rgb, u2, v2, v3 = Color3.fromRGB, UDim2.fromOffset, Vector2.new, Vector3.new
local PRIO: { [string]: number } = {
	Cop = 4,
	Fire = 3,
	Pain = 3,
	Robbery = 3,
	FightStart = 2,
	Provoke = 2,
	CarDodge = 2,
	Medic = 2,
	Panic = 1,
	Witness = 1,
	Bystander = 1,
}
local ACCENT: { [string]: Color3 } = {
	Hothead = rgb(240, 76, 62),
	Coward = rgb(245, 204, 72),
	Medic = rgb(54, 212, 128),
	Cop = rgb(82, 162, 255),
	Swat = rgb(52, 224, 255),
	Juggernaut = rgb(224, 36, 52),
	Gang = rgb(196, 68, 228),
}
local VOICE_POOLS: { [string]: { string } } = {
	Cop = { "1", "5", "6" },
	Swat = { "7", "8", "6" },
	Juggernaut = { "7", "8" },
	Hothead = { "2", "6", "1" },
	Gang = { "2", "6", "5" },
	Coward = { "4", "9", "3" },
	Medic = { "3", "10", "4" },
}
local BASE_PITCH: { [string]: number } = {
	Hothead = 0.88,
	Gang = 0.90,
	Coward = 1.15,
	Medic = 1.05,
	Cop = 0.92,
	Swat = 0.82,
	Juggernaut = 0.65,
}
local TTS_PITCH: { [string]: number } = {
	Hothead = 0.92,
	Gang = 0.94,
	Coward = 1.15,
	Medic = 1.05,
	Cop = 0.95,
	Swat = 0.82,
	Juggernaut = 0.65,
}
local PREWARM: { { string } } = {
	{ "4", "AAAAH! PUT ME OUT!" },
	{ "9", "I'M ON FIRE! HELP!" },
	{ "4", "SOMEBODY CALL THE POLICE!" },
	{ "9", "NOPE! I'm outta here!" },
	{ "2", "YO, WHAT IS WRONG WITH YOU?!" },
	{ "6", "Alright, knuckles up!" },
	{ "2", "Say that again to my blocky face!" },
	{ "6", "Wrong block, pal—move along!" },
	{ "2", "You just picked a fight with the whole crew!" },
	{ "1", "HEY YOU! FREEZE!!" },
	{ "5", "DROP THAT RIGHT NOW!" },
	{ "1", "POLICE! DON'T MOVE!" },
	{ "7", "SWAT team on scene, lights out!" },
	{ "8", "Tactical breach! Surround the suspect!" },
	{ "7", "Step aside, I am a walking tank!" },
	{ "8", "Juggernaut deployed—nowhere to run!" },
	{ "3", "Hold still, snapping that shoulder back!" },
	{ "10", "Doctor down! Who heals the healer?!" },
}

local SpatialVoiceClient = {}
local depsRef: SpatialVoiceDeps = {}
local activeVoices, initialized, drainScheduled, currentTurnId = 0, false, false, 0
local queuedSpeech: QueuedSpeech?, listenerCam: Camera?, cacheFolder: Folder? = nil, nil, nil
local ttsCache: { [string]: CacheEntry } = {}
local st = { CachedCount = 0, TtsPlayCount = 0, CacheHitCount = 0, FallbackCount = 0, PrewarmedCount = 0, MaxConcurrentSpeech = MAX_CONCURRENT, ActiveSpeechCount = 0, QueuedPlayedCount = 0, QueuedDroppedCount = 0 }

local function mk(cls: string, props: { [string]: any }, parent: Instance?): any
	local i: any = Instance.new(cls)
	for k, v in props do i[k] = v end
	if parent then i.Parent = parent end
	return i
end

local function syncStats()
	if not cacheFolder then return end
	st.ActiveSpeechCount = activeVoices
	for k, v in st do cacheFolder:SetAttribute(k, v) end
end

local function ensureCacheFolder(): Folder
	if cacheFolder and cacheFolder.Parent == SoundService then return cacheFolder end
	local ex = SoundService:FindFirstChild(CACHE_NAME)
	local f = if ex and ex:IsA("Folder") then ex else mk("Folder", { Name = CACHE_NAME }, SoundService)
	cacheFolder = f; syncStats(); return f
end

local function ensureListener()
	local cam = workspace.CurrentCamera
	if not cam or (listenerCam == cam and cam:FindFirstChildOfClass("AudioListener")) then return end
	if pcall(function()
		local l = cam:FindFirstChildOfClass("AudioListener") or mk("AudioListener", { Name = "SpatialVoiceListener" }, cam)
		local o = SoundService:FindFirstChildOfClass("AudioDeviceOutput") or mk("AudioDeviceOutput", { Name = "SpatialVoiceOutput" }, SoundService)
		for _, c in l:GetChildren() do if c:IsA("Wire") and c.TargetInstance == o then return end end
		mk("Wire", { SourceInstance = l, TargetInstance = o }, l)
	end) then listenerCam = cam end
end

local function findDummy(id: string): (Model?, BasePart?)
	local folder = workspace:FindFirstChild("Dummies"); if not folder then return nil, nil end
	local m = folder:FindFirstChild(id)
	if not m then for _, c in folder:GetChildren() do if c:GetAttribute("DummyId") == id then m = c; break end end end
	if not m or not m:IsA("Model") then return nil, nil end
	local h = m:FindFirstChild("Head")
	local head = if h and h:IsA("BasePart") then h else m.PrimaryPart
	return m, head
end

local function resolveVoiceRole(model: Model?, fallbackArch: string): string
	if model then
		if model:GetAttribute("IsJuggernaut") == true then
			return "Juggernaut"
		elseif model:GetAttribute("IsSwat") == true then
			return "Swat"
		elseif model:GetAttribute("IsGangMember") == true then
			return "Gang"
		end
	end
	return fallbackArch
end

local function hashDummyId(id: string): number
	local h = 0
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 65536
	end
	return h
end

local function pickVoiceId(role: string, dummyId: string): string
	local pool = VOICE_POOLS[role] or VOICE_POOLS.Cop
	local idx = (hashDummyId(dummyId) % #pool) + 1
	return pool[idx]
end

local cluster = require(script.Parent.SpeechCluster)
local function showSpeechBubble(head: BasePart, role: string, text: string, dur: number, priority:number)
	local old = head:FindFirstChild(BUBBLE_NAME); if old then old:Destroy() end
	local bb: BillboardGui = mk("BillboardGui", { Name = BUBBLE_NAME, Adornee = head, Size = u2(188, 44), StudsOffsetWorldSpace = v3(0, 2.35, 0), MaxDistance = BUBBLE_DIST, AlwaysOnTop = false, LightInfluence = 0 }, head)
	local pill: Frame = mk("Frame", { AnchorPoint = v2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), AutomaticSize = Enum.AutomaticSize.XY, Size = u2(0, 24), ClipsDescendants = true, BackgroundColor3 = rgb(16, 20, 28), BackgroundTransparency = 0.35, BorderSizePixel = 0 }, bb)
	mk("UISizeConstraint", { MinSize = v2(34, 22), MaxSize = v2(188, 44) }, pill)
	mk("UICorner", { CornerRadius = UDim.new(0, 14) }, pill)
	local stroke: UIStroke = mk("UIStroke", { Color = ACCENT[role] or rgb(220, 226, 236), Thickness = 1.35, Transparency = 0.5 }, pill)
	mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, pill)
	local body: TextLabel = mk("TextLabel", { AutomaticSize = Enum.AutomaticSize.XY, Size = u2(0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 11, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = rgb(246, 248, 252), TextStrokeColor3 = rgb(8, 10, 14), TextStrokeTransparency = 0.7, TextXAlignment = Enum.TextXAlignment.Center, Text = text }, pill)
	mk("UISizeConstraint", { MaxSize = v2(172, 38) }, body)
	TweenService:Create(pill, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	task.delay(math.max(0.2, dur - 0.25), function()
		if not bb.Parent then return end
		local ti = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(pill, ti, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(stroke, ti, { Transparency = 1 }):Play()
		TweenService:Create(body, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	cluster(bb,head,priority)
	Debris:AddItem(bb, dur + 0.05)
end

local function pitchSemis(s: number): number
	return if math.abs(s - 1) <= 0.03 then 0 else math.clamp(12 * math.log(math.clamp(s, 0.5, 2.0), 2), -12, 12)
end

local function evictIfFull()
	if st.CachedCount < MAX_CACHE then return end
	local oldK: string?, oldT = nil, math.huge
	for k, e in ttsCache do
		local busy = false
		for _, s in e.Slots do if s.Parent and s.IsPlaying then busy = true; break end end
		if e.State == "Ready" and not busy and e.LastUsed < oldT then oldK, oldT = k, e.LastUsed end
	end
	if oldK then
		local e = ttsCache[oldK]; ttsCache[oldK] = nil; st.CachedCount = math.max(0, st.CachedCount - 1)
		for _, s in e.Slots do if s.Parent then s:Destroy() end end
	end
end

local function createTts(folder: Folder, vid: string, text: string, pScale: number): AudioTextToSpeech?
	local ok, inst = pcall(function() return mk("AudioTextToSpeech", { Name = "CachedTTS_" .. vid, Text = text, VoiceId = vid, Volume = TTS_VOL, Pitch = pitchSemis(pScale) }, folder) end)
	return if ok then inst :: AudioTextToSpeech else nil
end

local function playFallback(head: BasePart, role: string, pScale: number, onDone: () -> ())
	ensureCacheFolder(); st.FallbackCount += 1; syncStats()
	local conn: RBXScriptConnection? = nil
	local finished = false
	local function done()
		if finished then return end
		finished = true
		if conn then conn:Disconnect(); conn = nil end
		onDone()
	end
	if head.Parent then
		local s: Sound = mk("Sound", { Name = "NpcVocalChirp", SoundId = "rbxasset://sounds/volume_slider.ogg", Volume = 0.22, PlaybackSpeed = math.clamp((BASE_PITCH[role] or 1) * pScale, 0.35, 1.8), RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = GameConfig.Voice.VoiceRollOffMin, RollOffMaxDistance = GameConfig.Voice.VoiceRollOffMax }, head)
		conn = s.Ended:Once(done); pcall(function() s:Play() end); Debris:AddItem(s, 1.2)
	end
	task.delay(0.7, done)
end

local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local function playSlot(tts: AudioTextToSpeech, head: BasePart, pScale: number, dur: number, onDone: () -> ()): boolean
	if not head.Parent or tts.IsPlaying then return false end
	ensureListener()
	local conn: RBXScriptConnection? = nil
	local finished = false
	local release: (() -> ())? = nil
	local emitter: AudioEmitter? = nil
	local wire: Wire? = nil
	local gone: RBXScriptConnection? = nil
	local function cleanup()
		if finished then return end
		finished = true
		if release then release() end
		if conn then conn:Disconnect(); conn = nil end
		if gone then gone:Disconnect(); gone=nil end
		pcall(function() tts:Pause(); tts.TimePosition = 0 end)
		if wire then wire:Destroy() end
		if emitter then emitter:Destroy() end
	end
	local function done()
		if finished then return end
		cleanup()
		onDone()
	end
	local ok = pcall(function()
		for _, c in tts:GetChildren() do if c:IsA("Wire") then c:Destroy() end end
		tts.Volume = TTS_VOL; local tp = pitchSemis(pScale); if math.abs(tts.Pitch - tp) > 0.05 then tts.Pitch = tp end
		local em: AudioEmitter = mk("AudioEmitter", { Name = "NpcVoiceEmitter" }, head)
		emitter=em
		pcall(function() (em :: any).AcousticSimulationEnabled = false end)
		em:SetDistanceAttenuation({ [0] = 1, [GameConfig.Voice.VoiceRollOffMin] = 1, [48] = 0.45, [85] = 0.12, [GameConfig.Voice.VoiceRollOffMax] = 0 })
		wire = mk("Wire", { SourceInstance = tts, TargetInstance = em }, tts)
		gone=head.Destroying:Once(done)
		tts.TimePosition = 0
		local okE, c = pcall(function() return tts.Ended:Once(done) end)
		if okE and typeof(c) == "RBXScriptConnection" then conn = c end
		tts:Play()
		if not finished and head and workspace.CurrentCamera and (workspace.CurrentCamera.CFrame.Position-head.Position).Magnitude < 75 then release = Mix.speech() end
		local length=tts.TimeLength
		task.delay(if length>0 then math.clamp(length+.35,.5,8) else dur, done)
	end)
	if not ok then cleanup() end
	return ok
end

local function finishEntry(entry: CacheEntry, folder: Folder, head: BasePart, role: string, pScale: number, dur: number, hit: boolean, turnId: number, onDone: () -> ())
	if turnId ~= currentTurnId or not head.Parent then onDone(); return end
	entry.LastUsed = os.clock()
	for _, slot in entry.Slots do
		if slot.Parent == folder and not slot.IsPlaying then
			if playSlot(slot, head, pScale, dur, onDone) then st.TtsPlayCount += 1; if hit then st.CacheHitCount += 1 end; syncStats()
			else playFallback(head, role, pScale, onDone) end
			return
		end
	end
	playFallback(head, role, pScale, onDone)
end

local function loadEntry(folder: Folder, vid: string, text: string, pScale: number): (CacheEntry?, AudioTextToSpeech?)
	local key = vid .. "|" .. text; evictIfFull()
	if st.CachedCount>=MAX_CACHE then return nil,nil end
	local tts = createTts(folder, vid, text, pScale); if not tts then return nil, nil end
	local entry: CacheEntry = { Slots = { tts }, State = "Loading", LastUsed = os.clock() }
	ttsCache[key] = entry; st.CachedCount += 1; syncStats()
	task.delay(2.5,function()
		if ttsCache[key]==entry and entry.State=="Loading" then
			entry.State="Failed"
			ttsCache[key]=nil; st.CachedCount=math.max(0,st.CachedCount-1)
			tts:Destroy(); syncStats()
		end
	end)
	local ok, r = pcall(function() return tts:LoadAsync() end)
	if not ok or not tts.Parent or ttsCache[key]~=entry or (r ~= Enum.AssetFetchStatus.Success and not tts.IsLoaded) then
		entry.State = "Failed"
		if ttsCache[key] == entry then ttsCache[key] = nil; st.CachedCount = math.max(0, st.CachedCount - 1) end
		tts:Destroy(); syncStats(); return nil, nil
	end
	entry.State = "Ready"; syncStats(); return entry, tts
end

local function playSpatialTTS(head: BasePart, role: string, vid: string, text: string, pScale: number, dur: number, turnId: number, onDone: () -> ())
	local folder = ensureCacheFolder()
	local key = vid .. "|" .. text; local entry = ttsCache[key]
	if entry and (#entry.Slots == 0 or entry.Slots[1].Parent ~= folder) then ttsCache[key] = nil; st.CachedCount = math.max(0, st.CachedCount - 1); entry = nil end
	if entry then
		if entry.State == "Ready" then finishEntry(entry, folder, head, role, pScale, dur, true, turnId, onDone); return end
		task.spawn(function()
			local dl = os.clock() + 2.5; while entry.State == "Loading" and os.clock() < dl do task.wait(0.05) end
			if turnId == currentTurnId and entry.State == "Ready" and entry.Slots[1] and entry.Slots[1].Parent == folder then
				finishEntry(entry, folder, head, role, pScale, dur, true, turnId, onDone)
			elseif turnId==currentTurnId then playFallback(head,role,pScale,onDone) else onDone() end
		end); return
	end
	local loading=true
	task.delay(2.6,function()
		if loading and turnId==currentTurnId then
			loading=false; currentTurnId+=1
			playFallback(head,role,pScale,onDone)
		end
	end)
	task.spawn(function()
		local loaded = loadEntry(folder, vid, text, pScale)
		if not loading then return end
		loading=false
		if not loaded then if turnId == currentTurnId then playFallback(head, role, pScale, onDone) else onDone() end; return end
		finishEntry(loaded, folder, head, role, pScale, dur, false, turnId, onDone)
	end)
end

local startSpeech: (req: QueuedSpeech) -> ()
local function drainQueue()
	if drainScheduled or activeVoices >= MAX_CONCURRENT or not queuedSpeech then return end
	drainScheduled = true
	task.delay(QUEUE_GAP, function()
		drainScheduled = false; if activeVoices >= MAX_CONCURRENT or not queuedSpeech then return end
		local req = queuedSpeech; queuedSpeech = nil
		local head: BasePart? = nil
		if (os.clock() - req.EnqueuedAt) <= QUEUE_MAX_AGE then
			if req.Head.Parent then
				head = req.Head
			else
				local _, foundHead = findDummy(req.DummyId)
				head = foundHead
			end
		end
		local camera=workspace.CurrentCamera
		if not head or (camera and (camera.CFrame.Position-head.Position).Magnitude>GameConfig.Voice.VoiceRollOffMax) then st.QueuedDroppedCount += 1; syncStats(); return end
		req.Head = head; st.QueuedPlayedCount += 1; startSpeech(req)
	end)
end

startSpeech = function(req: QueuedSpeech)
	currentTurnId += 1; local turnId, released = currentTurnId, false; activeVoices += 1; syncStats()
	local function finishTurn()
		if released then return end; released = true
		if currentTurnId == turnId then currentTurnId += 1 end
		activeVoices = math.max(0, activeVoices - 1); syncStats(); drainQueue()
	end
	task.delay(11.5, finishTurn)
	if req.UseTTS then playSpatialTTS(req.Head, req.Role, req.VoiceId, req.Text, req.PitchScale, req.Duration, turnId, finishTurn)
	else playFallback(req.Head, req.Role, req.PitchScale, finishTurn) end
end

local function onVoiceEvent(p: Types.VoiceLinePayload)
	if type(p) ~= "table" or type(p.DummyId) ~= "string" or type(p.Text) ~= "string" then return end
	local model, head = findDummy(p.DummyId); if not head then return end
	local arch, cat = tostring(p.Archetype or "Coward"), tostring(p.Category or "Bystander")
	local role = resolveVoiceRole(model, arch)
	local vid = pickVoiceId(role, p.DummyId)
	local baseScale = p.PitchScale or (if depsRef.GetPitchScale then depsRef.GetPitchScale() else 1)
	local rolePitch = TTS_PITCH[role] or 1.0
	local finalPitch = math.clamp(baseScale * rolePitch * (0.95 + (hashDummyId(p.DummyId) % 100) / 1000), 0.60, 1.35)
	local job = model and model:GetAttribute("CityRole")
	local staff = role=="Cop" or role=="Medic" or job=="Burger" or job=="Donuts" or job=="Pawn"
	local priority = if p.Opening then 100 elseif cat=="Provoke" or cat=="FightStart" or cat=="Pain" then 8
		elseif staff then 6 else PRIO[cat] or 1
	local camera=workspace.CurrentCamera
	if camera and (camera.CFrame.Position-head.Position).Magnitude>GameConfig.Voice.VoiceRollOffMax then return end

	if p.Opening and game:GetService("RunService"):IsStudio() then print("[CityOpening] caption",p.Text,p.UseTTS) end
	showSpeechBubble(head, role, p.Text, if p.Opening then 1.2 else math.clamp(1.65 + #p.Text * 0.025, 1.8, 2.4),priority)
	local req: QueuedSpeech = {
		DummyId = p.DummyId,
		Head = head,
		Role = role,
		VoiceId = vid,
		Category = cat,
		Text = p.Text,
		UseTTS = p.UseTTS == true,
		PitchScale = finalPitch,
		Duration = math.clamp(2.2 + #p.Text * 0.04, 2.5, 4.4),
		Priority = priority,
		EnqueuedAt = os.clock(),
	}
	if activeVoices >= MAX_CONCURRENT or drainScheduled then
		if queuedSpeech and (os.clock() - queuedSpeech.EnqueuedAt) > QUEUE_MAX_AGE then queuedSpeech = nil; st.QueuedDroppedCount += 1 end
		if not queuedSpeech or req.Priority >= queuedSpeech.Priority then if queuedSpeech then st.QueuedDroppedCount += 1 end; queuedSpeech = req else st.QueuedDroppedCount += 1 end
		syncStats(); return
	end
	startSpeech(req)
end

function SpatialVoiceClient.Init(deps: SpatialVoiceDeps?)
	depsRef = deps or {}; if initialized then return end
	initialized = true; ensureCacheFolder(); ensureListener()
	Remotes.get(Remotes.Names.NpcVoiceEvent).OnClientEvent:Connect(onVoiceEvent)
	task.spawn(function()
		task.wait(1.5); local folder = ensureCacheFolder()
		for _, item in PREWARM do
			if not ttsCache[item[1] .. "|" .. item[2]] then if loadEntry(folder, item[1], item[2], 1.0) then st.PrewarmedCount += 1; syncStats() end end
			task.wait(0.9)
		end
	end)
end

return SpatialVoiceClient
