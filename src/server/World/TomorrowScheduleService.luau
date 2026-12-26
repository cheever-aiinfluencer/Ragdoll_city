--!strict
-- Phase E: Giant Rooftop Bio-Lab "TOMORROW" Countdown Billboard, Sidewalk Event Podium & 20-Hour Lab Incubator Pod.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog", 10) :: ModuleScript)
local GameConfig = require(Shared:WaitForChild("GameConfig", 10) :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes", 10) :: ModuleScript)
local Types = require(Shared:WaitForChild("Types", 10) :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors", 10) :: ModuleScript)

export type TomorrowDeps = {
	ProfileService: any,
	ProgressionAndCrates: any?,
	PlayerFlexService: any?,
	AnalyticsTracker: any?,
}

local TomorrowScheduleService = {}
local deps: TomorrowDeps = { ProfileService = nil }
local initialized = false
local billboardTitle: TextLabel?, billboardTimer: TextLabel? = nil, nil
local rateLimit: { [Player]: number } = {}

local function getDaySchedule(): (any, any, number)
	local now = os.time()
	local events = GameConfig.Retention.DailyEvents
	local dayNum = math.floor(now / 86400)
	local todayIdx = (dayNum % #events) + 1
	local tomorrowIdx = ((dayNum + 1) % #events) + 1
	local secsLeft = 86400 - (now % 86400)
	return events[todayIdx], events[tomorrowIdx], secsLeft
end

local function formatClock(sec: number): string
	local s = math.max(0, math.floor(sec))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local r = s % 60
	return string.format("%02dh %02dm %02ds", h, m, r)
end

local function pickUndiscoveredRecipe(player: Player): any
	local prof = if deps.ProfileService then deps.ProfileService.GetProfile(player) else nil
	local disc = if prof then prof.DiscoveredMutations else {}
	local candidates = {}
	for _, r in AlchemyCatalog.Recipes do
		if not disc[r.Id] then table.insert(candidates, r) end
	end
	if #candidates > 0 then
		return candidates[math.random(1, #candidates)]
	end
	return AlchemyCatalog.Recipes[math.random(1, #AlchemyCatalog.Recipes)]
end

local function lookupRecipeName(recipeId: string): string
	for _, r in AlchemyCatalog.Recipes do
		if r.Id == recipeId then return r.Name end
	end
	return "Mystery Rare Serum"
end

function TomorrowScheduleService.GetSnapshot(player: Player): Types.TomorrowBoardSnapshot
	local today, tomorrow, secsLeft = getDaySchedule()
	local inc: Types.IncubatorData = if deps.ProfileService
		then deps.ProfileService.GetIncubator(player)
		else { Active = false, StartedEpoch = 0, ReadyEpoch = 0, RecipeId = "" }
	local now = os.time()
	local rem = if inc.Active then math.max(0, inc.ReadyEpoch - now) else 0
	return {
		TodayTitle = today.Title,
		TodayBonusText = today.Bonus,
		TomorrowTitle = tomorrow.Title,
		TomorrowBonusText = tomorrow.Bonus,
		SecondsUntilReset = secsLeft,
		Incubator = inc,
		IncubatorRemainingSec = rem,
		IncubatorReady = inc.Active and rem <= 0,
		IncubatorRecipeName = if inc.Active then lookupRecipeName(inc.RecipeId) else "Empty Pod",
	}
end

function TomorrowScheduleService.SyncPlayer(player: Player)
	if not player.Parent then return end
	Remotes.get(Remotes.Names.TomorrowBoardSync):FireClient(player, TomorrowScheduleService.GetSnapshot(player))
end

local function startIncubator(player: Player)
	if not deps.ProfileService then return end
	local inc = deps.ProfileService.GetIncubator(player)
	if inc.Active then
		Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Incubator is already brewing a Rare Serum!", "Info")
		TomorrowScheduleService.SyncPlayer(player)
		return
	end
	local recipe = pickUndiscoveredRecipe(player)
	local now = os.time()
	deps.ProfileService.SetIncubator(player, {
		Active = true,
		StartedEpoch = now,
		ReadyEpoch = now + GameConfig.Retention.IncubatorDurationSec,
		RecipeId = recipe.Id,
	})
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "20h Incubator started! Come back tomorrow to hatch a Rare Serum!", "Reward")
	if deps.AnalyticsTracker and type(deps.AnalyticsTracker.LogRetentionEvent) == "function" then
		deps.AnalyticsTracker.LogRetentionEvent(player, "Retention_IncubatorStarted", 1)
	end
	TomorrowScheduleService.SyncPlayer(player)
end

local function claimIncubator(player: Player)
	if not deps.ProfileService then return end
	local inc = deps.ProfileService.GetIncubator(player)
	if not inc.Active or os.time() < inc.ReadyEpoch then
		TomorrowScheduleService.SyncPlayer(player)
		return
	end
	local recipeId = inc.RecipeId
	local recipeName = lookupRecipeName(recipeId)
	deps.ProfileService.SetIncubator(player, { Active = false, StartedEpoch = 0, ReadyEpoch = 0, RecipeId = "" })
	if recipeId ~= "" then deps.ProfileService.UnlockMutation(player, recipeId) end
	deps.ProfileService.UnlockTrophy(player, "IncubatorHatched")
	if deps.ProgressionAndCrates and type(deps.ProgressionAndCrates.AwardCash) == "function" then
		deps.ProgressionAndCrates.AwardCash(player, 350, WorldAnchors.LabIncubator + Vector3.new(0, 3, 0), "INCUBATOR HATCH!")
	else
		deps.ProfileService.AddCash(player, 350)
	end
	if deps.PlayerFlexService then deps.PlayerFlexService.AwardStreetXp(player, 40) end
	Remotes.get(Remotes.Names.CrateRevealEvent):FireClient(player, {
		Source = "20H LAB INCUBATOR",
		Rarity = "Mythic",
		RewardTitle = recipeName .. " Unlocked!",
		RewardSubtitle = "+$350 Cash + Mad Alchemist Trophy!",
		ReelLabels = { "Magma Titan", "Squeaky Kaiju", "Apex Kaiju", recipeName .. " Unlocked!" },
		WinningIndex = 4,
	})
	TomorrowScheduleService.SyncPlayer(player)
end

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Color, p.Material = color, mat
	p.Anchored, p.CanCollide = true, if collide ~= nil then collide else true
	p.Parent = parent
	return p
end

local function buildWorldLandmarks()
	local old = workspace:FindFirstChild("TomorrowRetentionLandmarks")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "TomorrowRetentionLandmarks", workspace

	-- 1. Giant Rooftop Bio-Lab "TOMORROW" Countdown Billboard (Y = 30.5 above Bio-Lab roof)
	local bPos = WorldAnchors.TomorrowBoard
	makePart(folder, "BoardPostL", Vector3.new(1.2, 6, 1.2), CFrame.new(bPos.X - 11, bPos.Y - 2.2, bPos.Z), Color3.fromRGB(36, 42, 52), Enum.Material.Metal, false)
	makePart(folder, "BoardPostR", Vector3.new(1.2, 6, 1.2), CFrame.new(bPos.X + 11, bPos.Y - 2.2, bPos.Z), Color3.fromRGB(36, 42, 52), Enum.Material.Metal, false)
	local board = makePart(folder, "TomorrowBillboard", Vector3.new(28, 7.2, 1.0), CFrame.new(bPos), Color3.fromRGB(18, 24, 34), Enum.Material.Metal, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face, sg.CanvasSize, sg.LightInfluence, sg.MaxDistance = Enum.NormalId.Back, Vector2.new(980, 260), 0, 240
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel, bg.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(16, 22, 32), 0, sg
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = Color3.fromRGB(34, 232, 210), 4, bg
	local title = Instance.new("TextLabel")
	title.Size, title.Position = UDim2.fromScale(0.96, 0.45), UDim2.fromScale(0.02, 0.06)
	title.BackgroundTransparency, title.Font, title.TextScaled = 1, Enum.Font.GothamBlack, true
	title.TextColor3, title.Text = Color3.fromRGB(246, 192, 66), "TOMORROW: LOADING..."
	title.Parent = bg
	local timer = Instance.new("TextLabel")
	timer.Size, timer.Position = UDim2.fromScale(0.96, 0.44), UDim2.fromScale(0.02, 0.52)
	timer.BackgroundTransparency, timer.Font, timer.TextScaled = 1, Enum.Font.GothamBold, true
	timer.TextColor3, timer.Text = Color3.fromRGB(34, 232, 210), "00h 00m 00s"
	timer.Parent = bg
	sg.Parent = board
	billboardTitle, billboardTimer = title, timer

	-- 2. Sidewalk Event Podium (in front of Bio-Lab)
	local pPos = WorldAnchors.TomorrowPodium
	local pod = makePart(folder, "EventPodium", Vector3.new(3.2, 3.6, 2.2), CFrame.new(pPos.X, pPos.Y + 1.8, pPos.Z), Color3.fromRGB(26, 32, 44), Enum.Material.Metal)
	makePart(folder, "PodiumTrim", Vector3.new(3.4, 0.25, 2.4), CFrame.new(pPos.X, pPos.Y + 3.65, pPos.Z), Color3.fromRGB(34, 232, 210), Enum.Material.Neon, false)
	local pPrompt = Instance.new("ProximityPrompt")
	pPrompt.ActionText, pPrompt.ObjectText, pPrompt.MaxActivationDistance, pPrompt.RequiresLineOfSight = "View Tomorrow Event [F4]", "City Events Board", 12, false
	pPrompt.Parent = pod
	pPrompt.Triggered:Connect(function(player: Player) TomorrowScheduleService.SyncPlayer(player) end)

	-- 3. 20-Hour Bio-Lab Rare Serum Incubator Pod
	local iPos = WorldAnchors.LabIncubator
	makePart(folder, "IncubatorBase", Vector3.new(4.2, 0.8, 4.2), CFrame.new(iPos.X, iPos.Y + 0.4, iPos.Z), Color3.fromRGB(28, 36, 46), Enum.Material.Metal)
	local tube = makePart(folder, "IncubatorGlass", Vector3.new(5.6, 3.0, 3.0), CFrame.new(iPos.X, iPos.Y + 3.6, iPos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 228, 198), Enum.Material.Glass, true)
	tube.Shape, tube.Transparency = Enum.PartType.Cylinder, 0.48
	makePart(folder, "IncubatorCore", Vector3.new(1.4, 1.4, 1.4), CFrame.new(iPos.X, iPos.Y + 3.6, iPos.Z), Color3.fromRGB(246, 192, 66), Enum.Material.Neon, false).Shape = Enum.PartType.Ball
	local iPrompt = Instance.new("ProximityPrompt")
	iPrompt.ActionText, iPrompt.ObjectText, iPrompt.MaxActivationDistance, iPrompt.RequiresLineOfSight = "Start / Hatch 20h Serum", "Bio-Lab 20h Incubator", 12, false
	iPrompt.Parent = tube
	iPrompt.Triggered:Connect(function(player: Player)
		local snap = TomorrowScheduleService.GetSnapshot(player)
		if snap.IncubatorReady then claimIncubator(player) elseif not snap.Incubator.Active then startIncubator(player) else TomorrowScheduleService.SyncPlayer(player) end
	end)
end

function TomorrowScheduleService.Init(serviceDeps: TomorrowDeps)
	if initialized then return end
	initialized = true
	deps = serviceDeps
	buildWorldLandmarks()

	Remotes.get(Remotes.Names.RequestTomorrowAction).OnServerEvent:Connect(function(player: Player, action: unknown)
		if typeof(action) ~= "string" then return end
		local now = os.clock()
		if action ~= "Sync" and now - (rateLimit[player] or 0) < 0.35 then return end
		rateLimit[player] = now
		if action == "Sync" then TomorrowScheduleService.SyncPlayer(player)
		elseif action == "StartIncubator" then startIncubator(player)
		elseif action == "ClaimIncubator" then claimIncubator(player) end
	end)
	Players.PlayerRemoving:Connect(function(p: Player) rateLimit[p] = nil end)

	task.spawn(function()
		while true do
			local _, tomorrow, secsLeft = getDaySchedule()
			if billboardTitle and billboardTitle.Parent then
				billboardTitle.Text = "TOMORROW: " .. tomorrow.Title
			end
			if billboardTimer and billboardTimer.Parent then
				billboardTimer.Text = "LIVE IN " .. formatClock(secsLeft) .. "  •  PRESS [F4]"
			end
			task.wait(1)
		end
	end)
end

return TomorrowScheduleService
