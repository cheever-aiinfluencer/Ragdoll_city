--!strict
-- Orchestrates Workshop Bio-Lab levers, Bay Door release, remotes, rate limits, and stunt reporting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local WorldAnchors = require(Shared:WaitForChild("WorldAnchors"))
local Effects = require(script.Parent:WaitForChild("LabHazardEffects"))

local LabHazardController = {}

type Deps = {
	WorkshopLabBuilder: any,
	RagdollRig: any?,
	LimbDamage: any?,
	NpcBrain: any?,
	OnStuntEvent: ((eventName: string, payload: { [string]: any }) -> ())?,
}

local VALID_HAZARDS: { [string]: string } = {
	ZeroG = "ZeroG",
	DropPit = "DropPit",
	Crusher = "Crusher",
	WindTunnel = "WindTunnel",
	Wind = "WindTunnel",
	FireHazard = "FireHazard",
	Fire = "FireHazard",
}

local HAZARD_IDS = { "ZeroG", "DropPit", "Crusher", "WindTunnel", "FireHazard" }

local deps: Deps? = nil
local activeHazards: { [string]: boolean } = {}
local rateLimits: { [number]: number } = {}
local resetEpoch = 0

local function canTrigger(player: Player?, cooldown: number): boolean
	if not player then
		return true
	end
	local now = os.clock()
	if now - (rateLimits[player.UserId] or 0) < cooldown then
		return false
	end
	rateLimits[player.UserId] = now
	return true
end

local function setLeverVisual(id: string, active: boolean)
	local d = deps
	if not d or not d.WorkshopLabBuilder then
		return
	end
	local node = d.WorkshopLabBuilder.GetHazardNodes()[id]
	if not node then
		return
	end
	if node.Lamp then
		node.Lamp.Color = if active then Color3.fromRGB(64, 248, 110) else Color3.fromRGB(90, 36, 36)
	end
	if node.Handle and node.RestHandleCF then
		local cf = if active then node.RestHandleCF * CFrame.Angles(math.rad(50), 0, 0) else node.RestHandleCF
		TweenService:Create(node.Handle, TweenInfo.new(0.2), { CFrame = cf }):Play()
	end
end

local function buildCtx(): Effects.EffectCtx
	local d = deps :: Deps
	return {
		RagdollRig = d.RagdollRig,
		LimbDamage = d.LimbDamage,
		NpcBrain = d.NpcBrain,
		GetEpoch = function()
			return resetEpoch
		end,
		OnDone = function(id: string)
			activeHazards[id] = false
			setLeverVisual(id, false)
		end,
	}
end

function LabHazardController.TriggerHazard(hazardId: string, player: Player?)
	local canonical = VALID_HAZARDS[hazardId]
	if not canonical or activeHazards[canonical] or not deps or not deps.WorkshopLabBuilder then
		return
	end
	local node = deps.WorkshopLabBuilder.GetHazardNodes()[canonical]
	if not node then
		return
	end
	activeHazards[canonical] = true
	setLeverVisual(canonical, true)
	local ctx = buildCtx()
	local epoch = resetEpoch
	if canonical == "ZeroG" then
		Effects.RunZeroG(node, ctx, epoch)
	elseif canonical == "DropPit" then
		Effects.RunDropPit(node, ctx, epoch)
	elseif canonical == "Crusher" then
		Effects.RunCrusher(node, ctx, epoch)
	elseif canonical == "WindTunnel" then
		Effects.RunWindTunnel(node, ctx, epoch)
	elseif canonical == "FireHazard" then
		Effects.RunFireHazard(node, ctx, epoch)
	end
	if deps.OnStuntEvent then
		deps.OnStuntEvent("LabHazardTriggered", { Player = player, HazardId = canonical, DummyCount = #Effects.GetLabDummies() })
	end
end

function LabHazardController.ToggleBayDoor(player: Player?)
	local d = deps
	if not d or not d.WorkshopLabBuilder then
		return
	end
	if not d.WorkshopLabBuilder.ToggleBayDoor() then
		return
	end
	require(script.Parent.Parent.Data.StarterOnboardingService).NotifyEvent(player, "ReleaseBayDoor")
	local labDummies = Effects.GetLabDummies()
	if d.NpcBrain and d.NpcBrain.AlertNearby then
		d.NpcBrain.AlertNearby(WorldAnchors.Lab.TestChamberCenter, 42, "BayDoorOpen")
	end
	for _, dummy in labDummies do
		local hum = dummy:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:MoveTo(WorldAnchors.Lab.ReleaseExitTarget + Vector3.new(math.random(-6, 6), 0, math.random(-3, 3)))
		end
	end
	local epoch = resetEpoch
	task.spawn(function()
		local spilled: { [Model]: boolean } = {}
		local count = 0
		for _ = 1, 20 do
			if epoch ~= resetEpoch or not d.WorkshopLabBuilder.IsBayDoorOpen() then
				break
			end
			for _, dummy in labDummies do
				if not spilled[dummy] and dummy.Parent then
					local root = dummy:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") and root.Position.Z > -30 then
						spilled[dummy] = true
						count += 1
					end
				end
			end
			if count > 0 and d.OnStuntEvent then
				d.OnStuntEvent("LabReleasedToStreet", { Player = player, DummyCount = count })
				break
			end
			task.wait(0.5)
		end
	end)
end

function LabHazardController.ResetHazards()
	resetEpoch += 1
	table.clear(activeHazards)
	Effects.ClearAttachments()
	Effects.StopWind()
	if not deps or not deps.WorkshopLabBuilder then return end
	local nodes = deps.WorkshopLabBuilder.GetHazardNodes()
	for _, id in HAZARD_IDS do setLeverVisual(id, false) end
	if nodes.ZeroG then
		for _, coil: BasePart in nodes.ZeroG.Coils do coil.Color = Color3.fromRGB(48, 120, 150) end
	end
	if nodes.DropPit then
		nodes.DropPit.HatchL.CFrame, nodes.DropPit.HatchR.CFrame = nodes.DropPit.ClosedL, nodes.DropPit.ClosedR
		nodes.DropPit.HatchL.CanCollide, nodes.DropPit.HatchR.CanCollide = true, true
	end
	if nodes.Crusher then
		nodes.Crusher.Head.CFrame, nodes.Crusher.Rod.CFrame = nodes.Crusher.RestHeadCF, nodes.Crusher.RestRodCF
		nodes.Crusher.Rod.Size = Vector3.new(2.4, 7.6, 2.4)
	end
	if nodes.WindTunnel then nodes.WindTunnel.Emitter.Enabled = false end
	if nodes.FireHazard then nodes.FireHazard.Fire.Enabled, nodes.FireHazard.Light.Enabled = false, false end
end

function LabHazardController.Init(initDeps: Deps)
	deps = initDeps
	Players.PlayerRemoving:Connect(function(p: Player) rateLimits[p.UserId] = nil end)
	local nodes = initDeps.WorkshopLabBuilder.GetHazardNodes()
	for _, id in HAZARD_IDS do
		local node = nodes[id]
		if node and node.Prompt then
			node.Prompt.Triggered:Connect(function(p: Player)
				if canTrigger(p, 0.4) then LabHazardController.TriggerHazard(id, p) end
			end)
		end
	end
	if nodes.ReleaseBayDoor and nodes.ReleaseBayDoor.Prompt then
		nodes.ReleaseBayDoor.Prompt.Triggered:Connect(function(p: Player)
			if canTrigger(p, 0.6) then LabHazardController.ToggleBayDoor(p) end
		end)
	end
	Remotes.get(Remotes.Names.TriggerLabHazard).OnServerEvent:Connect(function(p: Player, id: unknown)
		if typeof(id) == "string" and canTrigger(p, 0.4) then LabHazardController.TriggerHazard(id, p) end
	end)
	Remotes.get(Remotes.Names.TriggerBayDoor).OnServerEvent:Connect(function(p: Player)
		if canTrigger(p, 0.6) then LabHazardController.ToggleBayDoor(p) end
	end)
end

return LabHazardController
