--!strict
-- Pass B 7-Step Guided Starter Mission service + grounded Burger Blitz Cash Register prop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors") :: ModuleScript)

export type OnboardingDeps = {
	AwardCash: ((Player, number, string?) -> ())?,
	StuntClipboard: { [string]: any }?,
	ProfileService: { [string]: any }?,
}
type StepDef = { Id: string, Title: string, Hint: string, Pos: Vector3, BonusCash: number }
type PlayerProgress = { StepIndex: number, Completed: boolean, Skipped: boolean, LastRegisterRobAt: number }

local REGISTER_POS = Vector3.new(-50, 4.43, -41.4)
local REGISTER_REWARD, REGISTER_COOLDOWN_SEC, REGISTER_MAX_DIST, RATE_LIMIT_SEC = 500, 25, 18, 0.3

local STEPS: { StepDef } = table.freeze({
	table.freeze({ Id = "RobRegister", Title = "1/7 Rob a Store Register · +$500", Hint = "Open Burger Blitz Door [E] & Hold [E] at Register", Pos = Vector3.new(-50, 4.43, -41.4), BonusCash = 0 }),
	table.freeze({ Id = "UnlockWeapon", Title = "2/7 Unlock a Weapon", Hint = "Open Toy Shop [B] & buy any toy", Pos = Vector3.new(-24, 4.5, 18), BonusCash = 100 }),
	table.freeze({ Id = "CallCar", Title = "3/7 Call a Car", Hint = "Press [V] or Spawn Car in Toybar", Pos = WorldAnchors.Vehicles.PlayerVehicleSpawn.Position + Vector3.new(0, 3, 0), BonusCash = 100 }),
	table.freeze({ Id = "EnterBioLab", Title = "4/7 Enter the Bio-Lab", Hint = "Walk inside the Workshop Bio-Lab", Pos = WorldAnchors.Lab.BayDoorCenter + Vector3.new(0, -3, -4), BonusCash = 100 }),
	table.freeze({ Id = "TriggerHazard", Title = "5/7 Trigger a Hazard", Hint = "Pull any Bio-Lab control lever", Pos = WorldAnchors.Lab.Levers.ZeroG + Vector3.new(0, 2.5, 0), BonusCash = 125 }),
	table.freeze({ Id = "MixSyringe", Title = "6/7 Mix a Syringe", Hint = "Press [L] or use Lab Serum Mixer", Pos = WorldAnchors.Alchemy.MixerStationPos + Vector3.new(0, 3.5, 0), BonusCash = 150 }),
	table.freeze({ Id = "ReleaseBayDoor", Title = "7/7 Release the Bay Door", Hint = "Pull the Bay Door Release lever", Pos = WorldAnchors.Lab.Levers.ReleaseBayDoor + Vector3.new(0, 2.5, 0), BonusCash = 250 }),
})

local StarterOnboardingService = {}
local depsRef: OnboardingDeps = {}
local progressByUserId: { [number]: PlayerProgress } = {}
local rateLimits: { [Player]: number } = {}
local initialized = false

local function toast(p: Player, msg: string, accent: "Info" | "Reward" | "Alert")
	Remotes.get(Remotes.Names.ToastEvent):FireClient(p, msg, accent)
end

local function awardCash(player: Player, amount: number, reason: string)
	if amount <= 0 then return end
	if depsRef.AwardCash then
		depsRef.AwardCash(player, amount, reason)
	elseif depsRef.StuntClipboard and type(depsRef.StuntClipboard.AddCash) == "function" then
		depsRef.StuntClipboard.AddCash(player, amount, reason)
	elseif depsRef.ProfileService and type(depsRef.ProfileService.AddCash) == "function" then
		depsRef.ProfileService.AddCash(player, amount)
	end
end

local function ensureProgress(player: Player): PlayerProgress
	local existing = progressByUserId[player.UserId]
	if existing then return existing end
	local created: PlayerProgress = { StepIndex = 1, Completed = false, Skipped = false, LastRegisterRobAt = -999 }
	progressByUserId[player.UserId] = created
	return created
end

function StarterOnboardingService.GetSnapshot(player: Player): Types.OnboardingSnapshot
	local prog = ensureProgress(player)
	local active = (not prog.Completed) and (not prog.Skipped)
	local idx = math.clamp(prog.StepIndex, 1, #STEPS)
	local def = STEPS[idx]
	return {
		Active = active, Completed = prog.Completed, Skipped = prog.Skipped,
		CurrentStep = idx, TotalSteps = #STEPS, StepId = def.Id, StepTitle = def.Title, StepHint = def.Hint,
		RewardCash = if idx == 1 then REGISTER_REWARD else def.BonusCash, TargetPos = if active then def.Pos else nil,
	}
end

local function syncPlayer(player: Player)
	if player.Parent then
		Remotes.get(Remotes.Names.OnboardingStateSync):FireClient(player, StarterOnboardingService.GetSnapshot(player))
	end
end

function StarterOnboardingService.NotifyEvent(player: Player?, stepId: string)
	if not player or not player.Parent then return end
	local prog = ensureProgress(player)
	if prog.Completed or prog.Skipped then return end
	local def = STEPS[prog.StepIndex]
	if not def or def.Id ~= stepId then return end
	if def.BonusCash > 0 then awardCash(player, def.BonusCash, "Starter Mission: " .. def.Id) end

	if prog.StepIndex >= #STEPS then
		prog.Completed = true
		toast(player, string.format("Starter Mission Complete! +$%d Bonus!", def.BonusCash), "Reward")
	else
		prog.StepIndex += 1
		local bonusText = if def.BonusCash > 0 then string.format(" (+$%d)", def.BonusCash) else ""
		toast(player, string.format("Step complete%s! Next: %s", bonusText, STEPS[prog.StepIndex].Title), "Reward")
	end
	syncPlayer(player)
end

local function tryRobRegister(player: Player)
	local prog = ensureProgress(player)
	local now = os.clock()
	local elapsed = now - prog.LastRegisterRobAt
	if elapsed < REGISTER_COOLDOWN_SEC then
		toast(player, string.format("Register restocking... try again in %ds.", math.ceil(REGISTER_COOLDOWN_SEC - elapsed)), "Info")
		return
	end
	prog.LastRegisterRobAt = now
	awardCash(player, REGISTER_REWARD, "Burger Blitz Register")
	toast(player, "Burger Blitz Register cracked! +$500 Cash!", "Reward")
	StarterOnboardingService.NotifyEvent(player, "RobRegister")
end

local function handleOnboardingAction(player: Player, action: unknown, _payload: unknown)
	if type(action) ~= "string" then return end
	local now = os.clock()
	if action ~= "Sync" then
		if now - (rateLimits[player] or 0) < RATE_LIMIT_SEC then return end
		rateLimits[player] = now
	end
	local prog = ensureProgress(player)
	if action == "Sync" then
		syncPlayer(player)
	elseif action == "Skip" then
		if not prog.Skipped and not prog.Completed then
			prog.Skipped = true
			toast(player, "Starter Mission skipped. Enjoy the sandbox!", "Info")
			syncPlayer(player)
		end
	elseif action == "Restart" then
		prog.StepIndex, prog.Completed, prog.Skipped = 1, false, false
		toast(player, "Starter Mission restarted!", "Info")
		syncPlayer(player)
	elseif action == "RobRegister" then
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") and (hrp.Position - REGISTER_POS).Magnitude <= REGISTER_MAX_DIST then
			tryRobRegister(player)
		else
			toast(player, "Walk up to the Burger Blitz Register first!", "Info")
		end
	end
end

function StarterOnboardingService.OnPlayerAdded(player: Player)
	ensureProgress(player)
	task.defer(function() syncPlayer(player) end)
end

function StarterOnboardingService.OnPlayerRemoving(player: Player)
	rateLimits[player] = nil
	progressByUserId[player.UserId] = nil
end

function StarterOnboardingService.Init(deps: OnboardingDeps?)
	depsRef = deps or {}
	if initialized then return end
	initialized = true
	Remotes.get(Remotes.Names.RequestOnboardingAction).OnServerEvent:Connect(handleOnboardingAction)
	Players.PlayerAdded:Connect(StarterOnboardingService.OnPlayerAdded)
	Players.PlayerRemoving:Connect(StarterOnboardingService.OnPlayerRemoving)
	for _, p in Players:GetPlayers() do StarterOnboardingService.OnPlayerAdded(p) end

	task.spawn(function()
		while task.wait(1) do
			for _, player in Players:GetPlayers() do
				local prog = progressByUserId[player.UserId]
				if not prog or prog.Completed or prog.Skipped then continue end
				local step = STEPS[prog.StepIndex]
				if not step or step.Id ~= "EnterBioLab" then continue end
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") and WorldAnchors.isInsideLab(hrp.Position) then
					StarterOnboardingService.NotifyEvent(player, "EnterBioLab")
				end
			end
		end
	end)
end

return StarterOnboardingService
