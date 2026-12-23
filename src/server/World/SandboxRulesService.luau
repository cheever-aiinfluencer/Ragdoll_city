--!strict
-- Pass B Server Sandbox Rules & Doctor Action Service:
-- Validates & broadcasts SandboxSettingsSnapshot, mirrors workspace attributes, guards NPC Head/Neck integrity, and handles Heal/Revive.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

export type SandboxRulesDeps = { DummySpawner: any?, NpcBrain: any?, LimbDamage: any?, RagdollRig: any?, WantedService: any? }

local DEFAULT_GRAVITY, RULE_COOLDOWN_SEC, DOCTOR_COOLDOWN_SEC = 196.2, 0.1, 0.25
local DEFAULT_FACE_TEX = "rbxasset://textures/face.png"
local ALL_LIMBS: { Types.LimbId } = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local VALID_VIOLENCE = { MildRed = true, StylizedPurple = true, CyanXRay = true, Off = true }
local VALID_HOSTILITY = { Peaceful = true, Normal = true, Aggressive = true, Riot = true }
local VALID_BODY = { Man = true, Blocky = true, Woman = true, Mixed = true }
local VALID_FACE = { Man = true, Woman = true, Mixed = true, Classic = true }
local VALID_ACCENT = { Default = true, Crimson = true, Cobalt = true, Emerald = true, Amber = true, Violet = true, Slate = true }
local VALID_BLOOD = { Red = true, Purple = true, Cyan = true, Lime = true, Gold = true }

local SandboxRulesService = {}
local depsRef: SandboxRulesDeps, initialized = {}, false
local ruleCooldowns: { [Player]: number }, doctorCooldowns: { [Player]: number } = {}, {}

local state: Types.SandboxSettingsSnapshot = {
	ViolenceStyle = "MildRed", RagdollCount = 18, Hostility = "Normal", WantedEnabled = true,
	GravityPercent = 100, RunSpeed = 16, GangFriendlyFire = false,
	NpcBody = "Man", NpcFace = "Mixed", OutfitAccent = "Default", BloodColor = "Red",
}

local function mirrorWorkspaceAttrs()
	workspace:SetAttribute("SandboxViolenceStyle", state.ViolenceStyle); workspace:SetAttribute("SandboxHostility", state.Hostility)
	workspace:SetAttribute("SandboxWantedEnabled", state.WantedEnabled); workspace:SetAttribute("SandboxGravityPercent", state.GravityPercent)
	workspace:SetAttribute("SandboxRunSpeed", state.RunSpeed); workspace:SetAttribute("SandboxGangFriendlyFire", state.GangFriendlyFire)
	workspace:SetAttribute("SandboxNpcBody", state.NpcBody); workspace:SetAttribute("SandboxNpcFace", state.NpcFace)
	workspace:SetAttribute("SandboxOutfitAccent", state.OutfitAccent); workspace:SetAttribute("SandboxBloodColor", state.BloodColor)
end

local function applySpeedToCharacter(char: Model?)
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then hum.WalkSpeed = state.RunSpeed end
end

local function collectActiveDummies(): { Model }
	if depsRef.DummySpawner and type(depsRef.DummySpawner.GetActiveDummies) == "function" then
		return depsRef.DummySpawner.GetActiveDummies() :: { Model }
	end
	local out: { Model } = {}
	local folder = workspace:FindFirstChild("Dummies")
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("IsDummy") == true then table.insert(out, child) end
		end
	end
	return out
end

-- Regression guard: never destroys Head; guarantees intact Neck Motor6D & Head.face Decal after every NPC LOOK swap.
local function guardDummyHeadIntegrity(dummy: Model): boolean
	local headInst, upperInst = dummy:FindFirstChild("Head"), dummy:FindFirstChild("UpperTorso") or dummy:FindFirstChild("Torso")
	if not headInst or not headInst:IsA("BasePart") or not upperInst or not upperInst:IsA("BasePart") then return false end
	local head, upper = headInst :: BasePart, upperInst :: BasePart
	local isR6 = upper.Name == "Torso"

	local directNeck = head:FindFirstChild("Neck") or upper:FindFirstChild("Neck")
	local neck: Motor6D? = if directNeck and directNeck:IsA("Motor6D") then directNeck else nil
	if not neck then
		for _, desc in dummy:GetDescendants() do
			if desc:IsA("Motor6D") and (desc.Name == "Neck" or (desc.Part0 == upper and desc.Part1 == head)) then neck = desc; break end
		end
	end

	local isRagdolled = dummy:GetAttribute("IsRagdolled") == true
	if not neck or neck.Part0 ~= upper or neck.Part1 ~= head then
		local c0: CFrame
		local c1: CFrame
		if isR6 then
			c0 = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
			c1 = CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
		else
			local torsoAtt, headAtt = upper:FindFirstChild("NeckRigAttachment"), head:FindFirstChild("NeckRigAttachment")
			c0 = if torsoAtt and torsoAtt:IsA("Attachment") then torsoAtt.CFrame else CFrame.new(0, upper.Size.Y * 0.5, 0)
			c1 = if headAtt and headAtt:IsA("Attachment") then headAtt.CFrame else CFrame.new(0, -head.Size.Y * 0.5, 0)
		end
		local repaired = neck or Instance.new("Motor6D")
		repaired.Name, repaired.Part0, repaired.Part1, repaired.C0, repaired.C1 = "Neck", upper, head, c0, c1
		repaired.Enabled, repaired.Parent = not isRagdolled, if isR6 then upper else head
		if not isRagdolled then head.CFrame = upper.CFrame * c0 * c1:Inverse() end
		neck = repaired
	elseif not isRagdolled and not neck.Enabled then
		neck.Enabled = true
	end

	local face = head:FindFirstChild("face")
	if not face or not face:IsA("Decal") then
		local decal = Instance.new("Decal"); decal.Name, decal.Face, decal.Texture, decal.Parent = "face", Enum.NormalId.Front, DEFAULT_FACE_TEX, head
	else
		if face.Face ~= Enum.NormalId.Front then face.Face = Enum.NormalId.Front end
		if face.Texture == "" then face.Texture = DEFAULT_FACE_TEX end
	end
	return neck ~= nil and neck.Part0 == upper and neck.Part1 == head and head.Parent == dummy
end

function SandboxRulesService.VerifyDummyHeadIntegrity(): number
	local badHeads = 0
	for _, dummy in collectActiveDummies() do
		if dummy.Parent and not guardDummyHeadIntegrity(dummy) then badHeads += 1 end
	end
	workspace:SetAttribute("SandboxNpcHeadIntegrityOk", badHeads == 0)
	if badHeads > 0 then warn(string.format("[SandboxRulesService] Head integrity guard detected %d broken dummy heads", badHeads)) end
	return badHeads
end

local function applyNpcLook()
	if depsRef.DummySpawner and type(depsRef.DummySpawner.ApplyNpcLookToActive) == "function" then
		depsRef.DummySpawner.ApplyNpcLookToActive({
			NpcBody = state.NpcBody, NpcFace = state.NpcFace, OutfitAccent = state.OutfitAccent, BloodColor = state.BloodColor,
		})
	end
	SandboxRulesService.VerifyDummyHeadIntegrity()
end

local function buildBodyScan(dummy: Model): Types.BodyScanResult
	local limbHP: { [string]: number }, fractured: { [string]: boolean } = {}, {}
	local snap = if depsRef.LimbDamage and type(depsRef.LimbDamage.GetLimbState) == "function" then depsRef.LimbDamage.GetLimbState(dummy) else nil
	local totalHp, injured, broken, baseHp = 0, {}, {}, GameConfig.Ragdoll.BaseLimbHP
	for _, limb in ALL_LIMBS do
		local hp = if snap and snap.HP then math.floor((snap.HP[limb] or baseHp) + 0.5)
			else math.floor(((dummy:GetAttribute("LimbHP_" .. limb) :: number?) or baseHp) + 0.5)
		local isFrac = if snap and snap.Fractured then snap.Fractured[limb] == true else dummy:GetAttribute("LimbFractured_" .. limb) == true
		limbHP[limb], fractured[limb] = hp, isFrac; totalHp += hp
		if hp < baseHp then table.insert(injured, limb) end
		if isFrac then table.insert(broken, limb) end
	end
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	local alive = not (dummy:GetAttribute("IsKnockedOut") == true or (hum ~= nil and hum.Health <= 0))
	local bloodAttr = dummy:GetAttribute("BloodPercent")
	local bloodPct = if typeof(bloodAttr) == "number" then math.clamp(math.floor(bloodAttr + 0.5), 0, 100)
		else math.clamp(math.floor((totalHp / (#ALL_LIMBS * baseHp)) * 100 + 0.5), 0, 100)
	local pros: { [string]: string } = {}
	for _, slot in { "Head", "Arms", "Legs", "Back" } do
		local installed = dummy:GetAttribute("Prosthetic_" .. slot)
		if type(installed) == "string" and installed ~= "" then pros[slot] = installed end
	end
	local mutAttr = dummy:GetAttribute("MutationName")
	return {
		DummyId = tostring(dummy:GetAttribute("DummyId") or dummy.Name), Archetype = tostring(dummy:GetAttribute("Archetype") or "Hothead"),
		Mood = tostring(dummy:GetAttribute("Mood") or "Idle"), MutationName = if type(mutAttr) == "string" and mutAttr ~= "" then mutAttr else nil,
		LimbHP = limbHP, Fractured = fractured, Prosthetics = pros, Alive = alive, BloodPercent = bloodPct, InjuredLimbs = injured, BrokenBones = broken,
	}
end

local function handleSandboxRule(player: Player, ruleKey: unknown, value: unknown)
	if type(ruleKey) ~= "string" then return end
	local now = os.clock()
	if now - (ruleCooldowns[player] or 0) < RULE_COOLDOWN_SEC then return end
	ruleCooldowns[player] = now

	local changed = false
	if ruleKey == "ViolenceStyle" and type(value) == "string" and VALID_VIOLENCE[value] then
		state.ViolenceStyle, changed = value :: Types.ViolenceStyle, true
	elseif ruleKey == "RagdollCount" and type(value) == "number" and value == value then
		state.RagdollCount, changed = math.clamp(math.floor(value + 0.5), 6, 24), true
		if depsRef.DummySpawner and type(depsRef.DummySpawner.SetTargetRagdollCount) == "function" then
			depsRef.DummySpawner.SetTargetRagdollCount(state.RagdollCount)
		end
	elseif ruleKey == "Hostility" and type(value) == "string" and VALID_HOSTILITY[value] then
		state.Hostility, changed = value :: Types.HostilityMode, true
		if state.Hostility == "Peaceful" then
			for _, d in collectActiveDummies() do
				local m = d:GetAttribute("Mood")
				if m == "Fighting" or m == "Chasing" or m == "Annoyed" then d:SetAttribute("Mood", "Stroll") end
			end
		end
	elseif ruleKey == "WantedEnabled" and type(value) == "boolean" then
		state.WantedEnabled, changed = value, true
		if not value and depsRef.WantedService and type(depsRef.WantedService.ClearWanted) == "function" then
			for _, p in Players:GetPlayers() do depsRef.WantedService.ClearWanted(p) end
		end
	elseif ruleKey == "GravityPercent" and type(value) == "number" and value == value then
		state.GravityPercent, changed = math.clamp(math.floor(value + 0.5), 25, 150), true
		workspace.Gravity = SandboxRulesService.GetBaseGravity()
	elseif ruleKey == "RunSpeed" and type(value) == "number" and value == value then
		state.RunSpeed, changed = math.clamp(math.floor(value + 0.5), 10, 36), true
		for _, p in Players:GetPlayers() do applySpeedToCharacter(p.Character) end
	elseif ruleKey == "GangFriendlyFire" and type(value) == "boolean" then
		state.GangFriendlyFire, changed = value, true
	elseif ruleKey == "NpcBody" and type(value) == "string" and VALID_BODY[value] then
		state.NpcBody, changed = value :: Types.NpcBodyStyle, true; applyNpcLook()
	elseif ruleKey == "NpcFace" and type(value) == "string" and VALID_FACE[value] then
		state.NpcFace, changed = value :: Types.NpcFaceStyle, true; applyNpcLook()
	elseif ruleKey == "OutfitAccent" and type(value) == "string" and VALID_ACCENT[value] then
		state.OutfitAccent, changed = value, true; applyNpcLook()
	elseif ruleKey == "BloodColor" and type(value) == "string" and VALID_BLOOD[value] then
		state.BloodColor, changed = value, true; applyNpcLook()
	end

	if changed then mirrorWorkspaceAttrs(); Remotes.get(Remotes.Names.SandboxStateSync):FireAllClients(table.clone(state)) end
end

local function handleDoctorAction(player: Player, action: unknown, dummyModel: unknown)
	if action ~= "Heal" and action ~= "Revive" then return end
	if typeof(dummyModel) ~= "Instance" or not dummyModel:IsA("Model") or not dummyModel.Parent or dummyModel:GetAttribute("IsDummy") ~= true then return end
	local now = os.clock()
	if now - (doctorCooldowns[player] or 0) < DOCTOR_COOLDOWN_SEC then return end
	doctorCooldowns[player] = now

	local hum = dummyModel:FindFirstChildOfClass("Humanoid")
	local bloodAttr = dummyModel:GetAttribute("BloodPercent")
	local wasInjuredOrDown = (hum ~= nil and hum.Health < hum.MaxHealth)
		or dummyModel:GetAttribute("IsKnockedOut") == true
		or dummyModel:GetAttribute("IsRagdolled") == true
		or (typeof(bloodAttr) == "number" and bloodAttr < 100)
	local isPoliceUnit = dummyModel:GetAttribute("Archetype") == "Cop"
		or dummyModel:GetAttribute("IsSwat") == true
		or dummyModel:GetAttribute("IsJuggernaut") == true
	if hum then hum.Health = hum.MaxHealth end
	if depsRef.LimbDamage and type(depsRef.LimbDamage.HealDummy) == "function" then depsRef.LimbDamage.HealDummy(dummyModel) end
	dummyModel:SetAttribute("BloodPercent", 100); dummyModel:SetAttribute("IsKnockedOut", false)
	if action == "Revive" then
		if depsRef.RagdollRig and type(depsRef.RagdollRig.ExitRagdoll) == "function" then depsRef.RagdollRig.ExitRagdoll(dummyModel) end
		dummyModel:SetAttribute("Mood", "Idle"); dummyModel:SetAttribute("Alive", true)
	end
	guardDummyHeadIntegrity(dummyModel)

	if wasInjuredOrDown and isPoliceUnit then
		local Bounties = require(script.Parent.Parent.Vehicles.Bounties)
		local copPos = dummyModel:GetPivot().Position
		local bestTarget: Player?, bestChar: Model?, bestDist = nil, nil, 75
		for _, other in Players:GetPlayers() do
			if other ~= player and Bounties.isActive(other) and other.Character then
				local oHum = other.Character:FindFirstChildOfClass("Humanoid")
				local oRoot = other.Character:FindFirstChild("HumanoidRootPart")
				if oHum and oHum.Health > 0 and oRoot and oRoot:IsA("BasePart") then
					local d = (oRoot.Position - copPos).Magnitude
					if d <= bestDist then bestTarget, bestChar, bestDist = other, other.Character, d end
				end
			end
		end
		if bestTarget and bestChar and Bounties.recordAssist(player, bestTarget, "Police") then
			if depsRef.NpcBrain and type(depsRef.NpcBrain.TriggerAggro) == "function" then
				depsRef.NpcBrain.TriggerAggro(dummyModel, bestChar)
			end
		end
	end

	local label = tostring(dummyModel:GetAttribute("Archetype") or dummyModel.Name)
	Remotes.get(Remotes.Names.ToastEvent):FireClient(player, (if action == "Revive" then "Revived " else "Healed ") .. label .. "!", "Reward")
	Remotes.get(Remotes.Names.BodyScanSync):FireClient(player, buildBodyScan(dummyModel))
end

function SandboxRulesService.GetBaseGravity(): number return DEFAULT_GRAVITY * (state.GravityPercent / 100) end
function SandboxRulesService.GetState(): Types.SandboxSettingsSnapshot return table.clone(state) end
function SandboxRulesService.SetRule(ruleKey: string, value: unknown)
	local dummy = Players:GetPlayers()[1]
	if dummy then
		ruleCooldowns[dummy] = 0
		handleSandboxRule(dummy, ruleKey, value)
	end
end

function SandboxRulesService.Init(deps: SandboxRulesDeps?)
	if deps then depsRef = deps end
	if initialized then return end
	initialized = true; mirrorWorkspaceAttrs(); workspace.Gravity = SandboxRulesService.GetBaseGravity()
	Remotes.get(Remotes.Names.RequestSandboxRule).OnServerEvent:Connect(handleSandboxRule)
	Remotes.get(Remotes.Names.RequestDoctorAction).OnServerEvent:Connect(handleDoctorAction)

	local syncRemote = Remotes.get(Remotes.Names.SandboxStateSync)
	local function onJoin(player: Player)
		player.CharacterAdded:Connect(function(char: Model) task.defer(applySpeedToCharacter, char) end)
		applySpeedToCharacter(player.Character); syncRemote:FireClient(player, table.clone(state))
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do onJoin(p) end
	Players.PlayerRemoving:Connect(function(p: Player) ruleCooldowns[p], doctorCooldowns[p] = nil, nil end)
end

return SandboxRulesService
