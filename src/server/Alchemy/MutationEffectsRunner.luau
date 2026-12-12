--!strict
-- Applies live mutation scale, pitched voices, visuals, and a single throttled Heartbeat physics loop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[MutationEffectsRunner] Missing ReplicatedStorage.Shared")
local Remotes = require(Shared:WaitForChild("Remotes", 10))
local Types = require(Shared:WaitForChild("Types", 10))

local AlchemyFolder = script.Parent :: Instance
local Actions = require(AlchemyFolder:WaitForChild("MutationAuraActions", 10))

export type MutationDeps = Actions.AuraDeps

type SavedProp = { Part: BasePart, Props: PhysicalProperties? }
type MutantRecord = {
	Model: Model, Recipe: Types.MutationRecipe, Owner: Player?, HasIng: { [string]: boolean },
	Created: { Instance }, OrigProps: { SavedProp }, FloatForce: VectorForce?, FloatMult: number,
	CreatedAt: number, NextHopAt: number, NextAuraAt: number, Popped: boolean, DestroyingConn: RBXScriptConnection?,
}

local TICK_SEC = 0.35
local BOUNCE_PROPS = PhysicalProperties.new(0.7, 0.2, 0.98, 1, 100)

local MutationEffectsRunner = {}
local depsRef: MutationDeps = {}
local mutants: { [Model]: MutantRecord } = {}
local heartbeatConn: RBXScriptConnection? = nil
local tickAcc = 0
local voiceRemote: RemoteEvent? = nil
local vfxRemote: RemoteEvent? = nil

local function cleanupMutant(dummy: Model, restoreProps: boolean)
	local rec = mutants[dummy]
	if not rec then return end
	mutants[dummy] = nil
	if rec.DestroyingConn then rec.DestroyingConn:Disconnect() end
	for _, inst in rec.Created do
		if inst.Parent then inst:Destroy() end
	end
	if restoreProps and dummy.Parent then
		for _, entry in rec.OrigProps do
			if entry.Part.Parent then entry.Part.CustomPhysicalProperties = entry.Props end
		end
	end
end

local function stepMutant(rec: MutantRecord, now: number)
	local dummy = rec.Model
	if not dummy.Parent then cleanupMutant(dummy, false); return end
	local hrp = Actions.GetRoot(dummy)
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end

	local tag, hasIng = rec.Recipe.EffectTag, rec.HasIng
	local scale = math.clamp(rec.Recipe.Scale, 0.4, 2.4)

	if rec.FloatForce and rec.FloatForce.Parent then
		rec.FloatForce.Force = Vector3.new(0, hrp.AssemblyMass * workspace.Gravity * rec.FloatMult, 0)
	end
	if tag == "BlimpPop" and not rec.Popped and (now - rec.CreatedAt >= 4.0 or hrp.Position.Y >= 24) then
		rec.Popped = true
		if rec.FloatForce and rec.FloatForce.Parent then rec.FloatForce:Destroy() end
		rec.FloatForce = nil
		Actions.DetonateBlimp(depsRef, voiceRemote, vfxRemote, dummy, rec.Recipe, hrp)
	end

	local isBouncy = tag == "SuperBounce" or tag == "FireBounce" or tag == "FloatBounce" or hasIng.Bouncy
	if isBouncy and now >= rec.NextHopAt and hum.Health > 0 then
		rec.NextHopAt = now + 1.55
		hum.Jump = true
		local hopDir = Vector3.new((math.random() - 0.5) * 0.9, 1.35, (math.random() - 0.5) * 0.9).Unit
		hrp:ApplyImpulse(hopDir * math.clamp(hrp.AssemblyMass * 32, 35, 3200))
	end

	if now >= rec.NextAuraAt then
		rec.NextAuraAt = now + 1.45
		Actions.StepAuras(depsRef, dummy, rec.Recipe, hasIng, rec.Owner, hrp, hum, scale)
	end
end

function MutationEffectsRunner.Init(deps: MutationDeps?)
	if deps then depsRef = deps end
	voiceRemote = Remotes.get(Remotes.Names.NpcVoiceEvent)
	vfxRemote = Remotes.get(Remotes.Names.VfxImpactEvent)
	if heartbeatConn then return end
	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		tickAcc += dt
		if tickAcc < TICK_SEC then return end
		tickAcc = 0
		local now = os.clock()
		for _, rec in mutants do stepMutant(rec, now) end
	end)
end

function MutationEffectsRunner.ApplyMutation(dummy: Model, recipe: Types.MutationRecipe, owner: Player?)
	if not dummy or not dummy.Parent then return end
	if not voiceRemote then MutationEffectsRunner.Init(depsRef) end
	local hrp = Actions.GetRoot(dummy)
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end

	cleanupMutant(dummy, true)
	local prevScale = (dummy:GetAttribute("SizeScale") :: number?) or 1.0
	local targetScale = math.clamp(recipe.Scale, 0.4, 2.4)
	pcall(function() dummy:ScaleTo(targetScale) end)
	if targetScale > prevScale then
		dummy:PivotTo(dummy:GetPivot() + Vector3.new(0, (targetScale - prevScale) * 2.2, 0))
	end

	dummy:SetAttribute("SizeScale", targetScale)
	dummy:SetAttribute("MutationId", recipe.Id)
	dummy:SetAttribute("MutationName", recipe.Name)
	dummy:SetAttribute("VoicePitchMult", recipe.VoicePitch)
	dummy:SetAttribute("SerumDazedUntil", os.clock() + 12)

	local created: { Instance } = {}
	local origProps: { SavedProp } = {}
	local hasIng: { [string]: boolean } = {}
	for _, ing in recipe.Ingredients do hasIng[ing] = true end

	local hl = Instance.new("Highlight")
	hl.Name, hl.FillColor, hl.OutlineColor = "MutationHighlight", recipe.Color, Color3.new(1, 1, 1)
	hl.FillTransparency, hl.OutlineTransparency, hl.DepthMode = 0.56, 0.12, Enum.HighlightDepthMode.Occluded
	hl.Parent = dummy
	table.insert(created, hl)

	local headInst = dummy:FindFirstChild("Head")
	local badgeTarget = if headInst and headInst:IsA("BasePart") then headInst else hrp
	table.insert(created, Actions.AddBadge(badgeTarget, recipe, targetScale))

	local torsoInst = dummy:FindFirstChild("Torso")
	local torso = if torsoInst and torsoInst:IsA("BasePart") then torsoInst else hrp
	local tag = recipe.EffectTag

	if tag == "SuperBounce" or tag == "FireBounce" or tag == "FloatBounce" or hasIng.Bouncy then
		for _, desc in dummy:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(origProps, { Part = desc, Props = desc.CustomPhysicalProperties })
				desc.CustomPhysicalProperties = BOUNCE_PROPS
			end
		end
	end

	local floatForce: VectorForce? = nil
	local floatMult = 0.78
	if tag == "Float" or tag == "FloatBounce" or tag == "BlimpPop" or hasIng.Helium then
		floatMult = if tag == "BlimpPop" then 1.14 else 0.78
		local att = Instance.new("Attachment")
		att.Name, att.Parent = "MutationFloatAtt", hrp
		local vf = Instance.new("VectorForce")
		vf.Name, vf.Attachment0, vf.ApplyAtCenterOfMass = "MutationFloatForce", att, true
		vf.RelativeTo = Enum.ActuatorRelativeTo.World
		vf.Force = Vector3.new(0, hrp.AssemblyMass * workspace.Gravity * floatMult, 0)
		vf.Parent = hrp
		floatForce = vf
		table.insert(created, att)
		table.insert(created, vf)
	end

	if tag == "FireAura" or tag == "FireBounce" or tag == "ApexBoss" or hasIng.Fire then
		local fire = Instance.new("Fire")
		fire.Name, fire.Size, fire.Heat = "MutationFire", math.clamp(4.5 * targetScale, 2.5, 11), 12
		fire.Color, fire.SecondaryColor, fire.Parent = recipe.Color, Color3.fromRGB(255, 220, 90), torso
		table.insert(created, fire)
		Actions.AlertNearby(depsRef, hrp.Position, 26, "Fire", dummy)
	end

	if tag == "FrostAura" or hasIng.Cryo then
		local sp = Instance.new("Sparkles")
		sp.Name, sp.SparkleColor, sp.Parent = "MutationFrostSparkles", Color3.fromRGB(115, 235, 255), torso
		local glow = Instance.new("PointLight")
		glow.Name, glow.Color, glow.Brightness, glow.Range, glow.Parent = "MutationFrostGlow", Color3.fromRGB(115, 235, 255), 1.4, 14, torso
		table.insert(created, sp)
		table.insert(created, glow)
	end

	if tag == "HyperBrawl" or tag == "ApexBoss" or hasIng.Aggressive then
		hum.WalkSpeed = if tag == "ApexBoss" then 24 else 21
		Actions.AlertNearby(depsRef, hrp.Position, 34, "Fight", dummy)
		Actions.TriggerBrawlAggro(depsRef, dummy, hrp.Position, 34)
	end

	local now = os.clock()
	mutants[dummy] = {
		Model = dummy, Recipe = recipe, Owner = owner, HasIng = hasIng,
		Created = created, OrigProps = origProps, FloatForce = floatForce, FloatMult = floatMult,
		CreatedAt = now, NextHopAt = now + 0.9, NextAuraAt = now + 1.1, Popped = false,
		DestroyingConn = dummy.Destroying:Connect(function() cleanupMutant(dummy, false) end),
	}
	Actions.EmitPitchedBark(depsRef, voiceRemote, dummy, recipe, nil)
end

function MutationEffectsRunner.ClearAll()
	local list: { Model } = {}
	for dummy in mutants do table.insert(list, dummy) end
	for _, dummy in list do cleanupMutant(dummy, true) end
end

return MutationEffectsRunner
