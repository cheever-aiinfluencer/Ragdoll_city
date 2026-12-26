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
type PlayerProgress = { StepIndex: number, Completed: boolean, Skipped: boolean }

local REGISTER_REWARD = require(Shared.GameConfig).BurgerRegisterCash
local RATE_LIMIT_SEC = 0.3

local STEPS: { StepDef } = table.freeze({
	table.freeze({ Id = "RobRegister", Title = string.format("1/7  Burger Blitz  +$%d", REGISTER_REWARD), Hint = "Walk in and find the register", Pos = Vector3.new(-50, 4.25, -31), BonusCash = 0 }),
	table.freeze({ Id = "UnlockWeapon", Title = "2/7 Unlock a Weapon", Hint = "Open Arsenal and unlock an item", Pos = Vector3.new(-24, 4.5, 18), BonusCash = 100 }),
	table.freeze({ Id = "CallCar", Title = "3/7 Call a Car", Hint = "Arsenal or World → + CAR", Pos = WorldAnchors.Vehicles.PlayerVehicleSpawn.Position + Vector3.new(0, 3, 0), BonusCash = 100 }),
	table.freeze({ Id = "EnterBioLab", Title = "4/7 Enter the Bio-Lab", Hint = "Use LAB ENTRY on the left", Pos = Vector3.new(-24.5, 4, -32), BonusCash = 100 }),
	table.freeze({ Id = "TriggerHazard", Title = "5/7 Trigger a Hazard", Hint = "Go upstairs to the control levers", Pos = WorldAnchors.Lab.Levers.ZeroG + Vector3.new(0, 2.5, 0), BonusCash = 125 }),
	table.freeze({ Id = "MixSyringe", Title = "6/7 Mix a Syringe", Hint = "Press [L] or use Lab Serum Mixer", Pos = WorldAnchors.Alchemy.MixerStationPos + Vector3.new(0, 3.5, 0), BonusCash = 150 }),
	table.freeze({ Id = "ReleaseBayDoor", Title = "7/7 Release the Bay Door", Hint = "Pull the Bay Door Release lever", Pos = WorldAnchors.Lab.Levers.ReleaseBayDoor + Vector3.new(0, 2.5, 0), BonusCash = 250 }),
})

local opening = {
	{Id="StreetWelcome", Title="1/7  Taunt a heckler  +$60", Hint="Taunt a street NPC", Pos=WorldAnchors.PlayerSpawn.Position, BonusCash=60},
	{Id="UnlockWeapon", Title="2/7  Unlock Steel Crowbar", Hint="Open Arsenal", Pos=Vector3.zero, BonusCash=20},
	{Id="RobRegister", Title="3/7  Burger Blitz  +$120", Hint="Walk in and find the register", Pos=STEPS[1].Pos, BonusCash=80},
	{Id="CallCar", Title="4/7  Call a car", Hint="World → + CAR", Pos=STEPS[3].Pos, BonusCash=100},
	{Id="TriggerHazard", Title="5/7  Bio-Lab hazard", Hint="Lab entry → upstairs levers", Pos=STEPS[5].Pos, BonusCash=125}, STEPS[6],STEPS[7],
}
local function fresh(player:Player):boolean
	return player:GetAttribute("CityNewVisitor")==true
end
local function step(player:Player,idx:number):StepDef
	if fresh(player) and idx==4 and player:GetAttribute("IntroCarCalled") then
		return {Id="LaunchRamp",Title="4/7  Launch the ramp",Hint="Drive onto a yellow ramp",Pos=Vector3.zero,BonusCash=0}
	end
	return if fresh(player) then opening[idx] else STEPS[idx]
end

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
	local created: PlayerProgress = { StepIndex = 1, Completed = false, Skipped = false }
	progressByUserId[player.UserId] = created
	return created
end

function StarterOnboardingService.GetSnapshot(player: Player): Types.OnboardingSnapshot
	local prog = ensureProgress(player)
	local active = (not prog.Completed) and (not prog.Skipped)
	local idx = math.clamp(prog.StepIndex, 1, #STEPS)
	local def = step(player,idx)
	return {
		Active = active, Completed = prog.Completed, Skipped = prog.Skipped,
		CurrentStep = idx, TotalSteps = #STEPS, StepId = def.Id, StepTitle = def.Title, StepHint = def.Hint,
		RewardCash = if def.Id == "RobRegister" then REGISTER_REWARD else def.BonusCash,
		TargetPos = if active and def.Id ~= "StreetWelcome" and def.Id ~= "UnlockWeapon" and def.Id ~= "CallCar" and def.Id ~= "LaunchRamp" then def.Pos else nil,
	}
end

local function syncPlayer(player: Player)
	if player.Parent and player:GetAttribute("CityNewVisitor")~=nil then
		local progress = ensureProgress(player)
		player:SetAttribute("CityIntroStep", if fresh(player) and not progress.Skipped and not progress.Completed then progress.StepIndex else 0)
		Remotes.get(Remotes.Names.OnboardingStateSync):FireClient(player, StarterOnboardingService.GetSnapshot(player))
	end
end

function StarterOnboardingService.NotifyEvent(player: Player?, stepId: string, cost: number?)
	if not player or not player.Parent or player:GetAttribute("CityNewVisitor")==nil then return end
	local prog = ensureProgress(player)
	if prog.Completed or prog.Skipped then return end
	local def = step(player,prog.StepIndex)
	if fresh(player) and stepId=="RobRegister" and prog.StepIndex<3 then
		player:SetAttribute("IntroRegisterDone",true)
	end
	if not def or def.Id ~= stepId then return end
	if stepId == "StreetWelcome" then
		if player:GetAttribute("StreetPaid") then return end
		player:SetAttribute("StreetPaid",true)
	end
	local bonus = def.BonusCash
	local profile = depsRef.ProfileService and depsRef.ProfileService.GetProfile(player)
	if stepId=="StreetWelcome" and profile and profile.Cash>=60 then bonus=0 end
	if bonus>0 then awardCash(player, bonus, "Mission bonus • " .. (def.Title:gsub("^%d+/%d+%s*", ""):gsub("%s*%+%$%d+", ""))) end

	if fresh(player) and stepId=="CallCar" then
		player:SetAttribute("IntroCarCalled",true)
		toast(player,"Car called +$100 • Try the ramp!","Reward")
		syncPlayer(player)
		return true
	end
	if prog.StepIndex >= #STEPS then
		prog.Completed = true
		toast(player, string.format("Starter Mission Complete! +$%d Bonus!", def.BonusCash), "Reward")
	else
		prog.StepIndex += 1
		-- The register already sends its own payout receipt.
		if cost then
			toast(player, string.format("Unlock −$%d   •   Bonus +$%d", cost, def.BonusCash), "Reward")
		elseif def.Id == "StreetWelcome" then
			toast(player,if bonus>0 then "Street bonus +$60 • Arsenal unlocked" else "Arsenal unlocked","Reward")
		elseif def.Id == "RobRegister" and fresh(player) then
			task.delay(1.7,function() if player.Parent then toast(player, "Upgrade bonus +$80", "Reward") end end)
		elseif def.BonusCash > 0 then
			toast(player, string.format("%s   +$%d bonus", def.Title, def.BonusCash), "Reward")
		end
	end
	syncPlayer(player)
	if stepId=="UnlockWeapon" and player:GetAttribute("IntroRegisterDone") then
		StarterOnboardingService.NotifyEvent(player,"RobRegister")
	end
	return true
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
		player:SetAttribute("IntroReady",true)
		syncPlayer(player)
	elseif action == "Skip" then
		if not prog.Skipped and not prog.Completed then
			prog.Skipped = true
			toast(player, "Starter Mission skipped. Enjoy the sandbox!", "Info")
			syncPlayer(player)
		end
	elseif action == "Restart" and not fresh(player) then
		prog.StepIndex, prog.Completed, prog.Skipped = 1, false, false
		toast(player, "Starter Mission restarted!", "Info")
		syncPlayer(player)
	end
end

function StarterOnboardingService.OnPlayerAdded(player: Player)
	ensureProgress(player)
	if player:GetAttribute("CityNewVisitor")==nil then
		player:GetAttributeChangedSignal("CityNewVisitor"):Once(function() syncPlayer(player) end)
	end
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
				if not prog then continue end
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") and WorldAnchors.isInsideLab(hrp.Position) then
					require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 9, "EnteredBioLab")
					if fresh(player) and prog.StepIndex==4 and player:GetAttribute("IntroCarCalled") then
						StarterOnboardingService.NotifyEvent(player,"LaunchRamp")
					end
					if fresh(player) and not prog.Skipped and prog.StepIndex>=5 and not player:GetAttribute("CityLabPaid") then
						player:SetAttribute("CityLabPaid",true)
						awardCash(player,100,"Entered Bio-Lab")
					elseif not prog.Completed and not prog.Skipped and prog.StepIndex == 4 then
						StarterOnboardingService.NotifyEvent(player, "EnterBioLab")
					end
				end
			end
		end
	end)
end

return StarterOnboardingService
