--!strict
-- Pure physics, VFX, bark, and aura actions invoked by MutationEffectsRunner.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
assert(Shared, "[MutationAuraActions] Missing ReplicatedStorage.Shared")
local Types = require(Shared:WaitForChild("Types", 10))

export type AuraDeps = {
	RagdollRig: { [string]: any }?, LimbDamage: { [string]: any }?,
	NpcBrain: { [string]: any }?, ProvocationService: { [string]: any }?,
}

local MutationAuraActions = {}

function MutationAuraActions.GetRoot(model: Model): BasePart?
	if model.PrimaryPart then return model.PrimaryPart end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

function MutationAuraActions.GetAllDummies(): { Model }
	local folder = workspace:FindFirstChild("Dummies")
	if not folder then return {} end
	local out: { Model } = {}
	for _, c in folder:GetChildren() do
		if c:IsA("Model") and c:GetAttribute("IsDummy") == true then table.insert(out, c) end
	end
	return out
end

function MutationAuraActions.AlertNearby(deps: AuraDeps, origin: Vector3, radius: number, threat: string, instigator: Instance?)
	if deps.NpcBrain and type(deps.NpcBrain.AlertNearby) == "function" then deps.NpcBrain.AlertNearby(origin, radius, threat, instigator) end
end

function MutationAuraActions.RagdollPush(deps: AuraDeps, dummy: Model, dur: number, impulse: Vector3, hitPart: BasePart?)
	if deps.RagdollRig and type(deps.RagdollRig.EnterRagdoll) == "function" then deps.RagdollRig.EnterRagdoll(dummy, dur, impulse, hitPart)
	elseif hitPart and not hitPart.Anchored then hitPart:ApplyImpulse(impulse * math.max(1, hitPart.AssemblyMass)) end
end

function MutationAuraActions.TriggerBrawlAggro(deps: AuraDeps, dummy: Model, origin: Vector3, range: number)
	if not deps.NpcBrain or type(deps.NpcBrain.TriggerAggro) ~= "function" then return end
	local nearest: Model?, bestDist = nil, range
	for _, other in MutationAuraActions.GetAllDummies() do
		if other == dummy or not other.Parent then continue end
		local r = MutationAuraActions.GetRoot(other)
		if r then
			local d = (r.Position - origin).Magnitude
			if d < bestDist then nearest, bestDist = other, d end
		end
	end
	if nearest then
		deps.NpcBrain.TriggerAggro(dummy, nearest)
		local arch = nearest:GetAttribute("Archetype")
		if arch == "Cop" or arch == "Hothead" then deps.NpcBrain.TriggerAggro(nearest, dummy) end
	end
end

function MutationAuraActions.EmitPitchedBark(
	deps: AuraDeps, voiceRemote: RemoteEvent?, dummy: Model, recipe: Types.MutationRecipe, customText: string?
)
	if not dummy.Parent then return end
	local text = customText
	if not text then
		text = if recipe.VoicePitch >= 1.45 then "SQUEAK! Behold " .. recipe.Name .. "!!"
			elseif recipe.VoicePitch <= 0.72 then "ROAR! I AM " .. string.upper(recipe.Name) .. "!"
			else "Whoa! " .. recipe.Name .. " unleashed!"
	end
	if voiceRemote then
		local payload: Types.VoiceLinePayload = {
			DummyId = tostring(dummy:GetAttribute("DummyId") or dummy.Name),
			Archetype = (dummy:GetAttribute("Archetype") or "Coward") :: Types.NpcArchetype,
			Category = "DynamicTTS",
			Text = text,
			UseTTS = true,
			PitchScale = recipe.VoicePitch,
		}
		voiceRemote:FireAllClients(payload)
	elseif deps.ProvocationService and type(deps.ProvocationService.EmitBark) == "function" then
		deps.ProvocationService.EmitBark(dummy, "DynamicTTS", text)
	end
end

function MutationAuraActions.AddBadge(head: BasePart, recipe: Types.MutationRecipe, scale: number): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Adornee, bb.Size = "MutationBadge", head, UDim2.fromOffset(170, 30)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 1.55 + scale * 0.9, 0)
	bb.MaxDistance, bb.AlwaysOnTop, bb.LightInfluence = 72, false, 0

	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundColor3, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), Color3.fromRGB(16, 18, 26), 0.16
	lbl.Font, lbl.TextSize, lbl.TextColor3 = Enum.Font.GothamBlack, 13, recipe.Color
	lbl.Text, lbl.Parent = string.upper(recipe.Name), bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), lbl
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = recipe.Color, 1.8, lbl
	bb.Parent = head
	return bb
end

function MutationAuraActions.DetonateBlimp(
	deps: AuraDeps, voiceRemote: RemoteEvent?, vfxRemote: RemoteEvent?, dummy: Model, recipe: Types.MutationRecipe, hrp: BasePart
)
	local pos = hrp.Position
	local orb = Instance.new("Part")
	orb.Name, orb.Shape, orb.Anchored, orb.CanCollide = "BlimpPopOrb", Enum.PartType.Ball, true, false
	orb.Material, orb.Color, orb.Transparency = Enum.Material.Neon, recipe.Color, 0.3
	orb.Size, orb.CFrame, orb.Parent = Vector3.new(12, 12, 12), CFrame.new(pos), workspace
	Debris:AddItem(orb, 0.35)
	if vfxRemote then vfxRemote:FireAllClients({ Position = pos, Normal = Vector3.yAxis, Intensity = 1.0, BoneBroken = false }) end
	MutationAuraActions.EmitPitchedBark(deps, voiceRemote, dummy, recipe, "POP!! GOING DOWN!!")
	MutationAuraActions.RagdollPush(deps, dummy, 4.2, Vector3.new(0, 38, 0), hrp)
	for _, other in MutationAuraActions.GetAllDummies() do
		if other == dummy or not other.Parent then continue end
		local oRoot = MutationAuraActions.GetRoot(other)
		if not oRoot then continue end
		local delta = oRoot.Position - pos
		if delta.Magnitude <= 22 then
			local push = ((if delta.Magnitude > 0.2 then delta.Unit else Vector3.yAxis) + Vector3.new(0, 0.65, 0)).Unit * 72
			MutationAuraActions.RagdollPush(deps, other, 3.8, push, oRoot)
		end
	end
	MutationAuraActions.AlertNearby(deps, pos, 42, "Explosion", dummy)
end

function MutationAuraActions.StepAuras(
	deps: AuraDeps, dummy: Model, recipe: Types.MutationRecipe, hasIng: { [string]: boolean },
	owner: Player?, hrp: BasePart, hum: Humanoid, scale: number
)
	local tag, pos = recipe.EffectTag, hrp.Position
	local dummies = MutationAuraActions.GetAllDummies()

	if tag == "FireAura" or tag == "FireBounce" or tag == "ApexBoss" or hasIng.Fire then
		MutationAuraActions.AlertNearby(deps, pos, 26, "Fire", dummy)
		local rad = 10.5 * math.max(1, scale * 0.8)
		for _, other in dummies do
			if other == dummy or not other.Parent then continue end
			local oRoot = MutationAuraActions.GetRoot(other)
			if not oRoot or (oRoot.Position - pos).Magnitude > rad then continue end
			local f = Instance.new("Fire")
			f.Size, f.Heat, f.Parent = 4, 9, oRoot
			Debris:AddItem(f, 2.8)
			if deps.LimbDamage and type(deps.LimbDamage.ApplyLimbDamage) == "function" then
				deps.LimbDamage.ApplyLimbDamage(other, "Torso", 8, nil, owner)
			end
		end
	end

	if tag == "FrostAura" or hasIng.Cryo then
		for _, other in dummies do
			if other == dummy or not other.Parent then continue end
			local oRoot, oHum = MutationAuraActions.GetRoot(other), other:FindFirstChildOfClass("Humanoid")
			if oRoot and oHum and (oRoot.Position - pos).Magnitude <= 14 then
				oHum.WalkSpeed = math.max(5, math.min(oHum.WalkSpeed, 7.5))
				local sp = Instance.new("Sparkles")
				sp.SparkleColor, sp.Parent = Color3.fromRGB(115, 235, 255), oRoot
				Debris:AddItem(sp, 1.8)
			end
		end
	end

	if tag == "MagnetPull" or hasIng.Magnet then
		for _, other in dummies do
			if other == dummy or not other.Parent then continue end
			local oRoot = MutationAuraActions.GetRoot(other)
			if oRoot then
				local pull = pos - oRoot.Position
				if pull.Magnitude > 3.5 and pull.Magnitude <= 22 then
					oRoot:ApplyImpulse((pull.Unit + Vector3.new(0, 0.15, 0)) * math.clamp(oRoot.AssemblyMass * 18, 25, 1400))
				end
			end
		end
		local params = OverlapParams.new()
		params.MaxParts, params.FilterType, params.FilterDescendantsInstances = 16, Enum.RaycastFilterType.Exclude, { dummy }
		local pulled = 0
		for _, part in workspace:GetPartBoundsInRadius(pos, 20, params) do
			if pulled >= 6 then break end
			if not part.Anchored and not part:FindFirstAncestorOfClass("Humanoid") then
				local pull = pos - part.Position
				if pull.Magnitude > 3 then
					part:ApplyImpulse(pull.Unit * math.clamp(part.AssemblyMass * 22, 10, 800))
					pulled += 1
				end
			end
		end
	end

	if tag == "HyperBrawl" or tag == "ApexBoss" or hasIng.Aggressive then
		hum.WalkSpeed = math.max(hum.WalkSpeed, if tag == "ApexBoss" then 24 else 21)
		MutationAuraActions.AlertNearby(deps, pos, 32, "Fight", dummy)
		MutationAuraActions.TriggerBrawlAggro(deps, dummy, pos, 34)
	end

	if tag == "SteamBlast" then
		local sm = Instance.new("Smoke")
		sm.Size, sm.RiseVelocity, sm.Opacity, sm.Color, sm.Parent = 7, 6, 0.55, Color3.fromRGB(220, 205, 255), hrp
		Debris:AddItem(sm, 1.3)
		for _, other in dummies do
			if other == dummy or not other.Parent then continue end
			local oRoot = MutationAuraActions.GetRoot(other)
			if not oRoot then continue end
			local delta = oRoot.Position - pos
			if delta.Magnitude <= 18 then
				local push = ((if delta.Magnitude > 0.2 then delta.Unit else Vector3.yAxis) + Vector3.new(0, 0.5, 0)).Unit * 54
				MutationAuraActions.RagdollPush(deps, other, 2.8, push, oRoot)
			end
		end
		MutationAuraActions.AlertNearby(deps, pos, 28, "Explosion", dummy)
	end
end

return MutationAuraActions
