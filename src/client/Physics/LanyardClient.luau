--!strict
-- Client Hold-R Lanyard controller: glowing golden-cyan elastic beam, drag updates, Throw & Tie actions.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local AutoAimController = require(script.Parent.AutoAimController)

local MAX_RANGE, HOLD_DISTANCE, UPDATE_INTERVAL = 65, 14, 0.06
local HINT_TEXT = "HOLD [R] DRAGGING · [LMB/F] THROW · [E] TIE · RELEASE [R] DROP"

local LanyardClient = {}
local initialized, holding, updateAccum = false, false, 0
local heldPart: BasePart?, heldModel: Model? = nil, nil
local actionRemote: RemoteEvent?, stateRemote: RemoteEvent? = nil, nil
local beam: Beam?, handAtt: Attachment?, targetAtt: Attachment? = nil, nil, nil
local hintGui: ScreenGui? = nil
local conns: { RBXScriptConnection } = {}

local function isGameplayBlocked(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen
end

local function getHandPart(): BasePart?
	local player = Players.LocalPlayer
	local char = if player then player.Character else nil
	if not char then return nil end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function raycastAim(maxDist: number, excludeInst: Instance?, allowAnchored: boolean): (BasePart?, Vector3?)
	local cam = Workspace.CurrentCamera
	if not cam then return nil, nil end
	local cf = cam:GetRenderCFrame()
	local params, excl: { Instance } = RaycastParams.new(), {}
	params.FilterType = Enum.RaycastFilterType.Exclude
	local player = Players.LocalPlayer
	if player and player.Character then table.insert(excl, player.Character) end
	if excludeInst then table.insert(excl, excludeInst) end
	params.FilterDescendantsInstances = excl
	local hit = Workspace:Raycast(cf.Position, cf.LookVector * maxDist, params)
	if not hit or not hit.Instance:IsA("BasePart") then return nil, nil end
	if not allowAnchored and hit.Instance.Anchored then return nil, nil end
	return hit.Instance, hit.Position
end

local function computeDesiredHoldPoint(): Vector3?
	local cam = Workspace.CurrentCamera
	if not cam then return nil end
	local cf = cam:GetRenderCFrame()
	local raw = cf.Position + cf.LookVector * HOLD_DISTANCE + Vector3.new(0, 1.2, 0)
	local params, excl: { Instance } = RaycastParams.new(), {}
	params.FilterType = Enum.RaycastFilterType.Exclude
	local player = Players.LocalPlayer
	if player and player.Character then table.insert(excl, player.Character) end
	if heldModel then table.insert(excl, heldModel) elseif heldPart then table.insert(excl, heldPart) end
	params.FilterDescendantsInstances = excl
	local down = Workspace:Raycast(raw + Vector3.new(0, 2, 0), Vector3.new(0, -6.5, 0), params)
	if down then raw = Vector3.new(raw.X, math.max(raw.Y, down.Position.Y + 2.6), raw.Z) end
	return raw
end

local function buildHintGui()
	local player = Players.LocalPlayer
	if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "LanyardHintGui", false, 18, false
	gui.ZIndexBehavior, gui.Parent = Enum.ZIndexBehavior.Sibling, player:WaitForChild("PlayerGui")

	local pill = Instance.new("Frame")
	pill.Name, pill.AnchorPoint, pill.Position = "HintPill", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -158)
	pill.Size, pill.AutomaticSize = UDim2.fromOffset(0, 30), Enum.AutomaticSize.X
	pill.BackgroundColor3, pill.BackgroundTransparency, pill.BorderSizePixel, pill.Parent = Color3.fromRGB(12, 17, 26), 0.16, 0, gui
	local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(1, 0), pill
	local stroke = Instance.new("UIStroke"); stroke.Color, stroke.Thickness, stroke.Transparency, stroke.Parent = Color3.fromRGB(108, 236, 255), 1.4, 0.22, pill
	local pad = Instance.new("UIPadding"); pad.PaddingLeft, pad.PaddingRight, pad.Parent = UDim.new(0, 14), UDim.new(0, 14), pill

	local label = Instance.new("TextLabel")
	label.Name, label.BackgroundTransparency, label.AutomaticSize = "Text", 1, Enum.AutomaticSize.X
	label.Size, label.Font, label.TextSize = UDim2.fromScale(0, 1), Enum.Font.GothamBold, 12
	label.Text, label.TextColor3 = HINT_TEXT, Color3.fromRGB(238, 248, 255)
	label.TextStrokeColor3, label.TextStrokeTransparency, label.Parent = Color3.fromRGB(8, 12, 20), 0.45, pill
	hintGui = gui
end

local function clearVisuals()
	if beam then beam:Destroy(); beam = nil end
	if handAtt then handAtt:Destroy(); handAtt = nil end
	if targetAtt then targetAtt:Destroy(); targetAtt = nil end
	if hintGui then hintGui.Enabled = false end
end

local function ensureBeam(target: BasePart)
	clearVisuals()
	local hand = getHandPart()
	if not hand or not target.Parent then return end
	local a0 = Instance.new("Attachment"); a0.Name, a0.Parent = "LanyardClientHandAtt", hand
	local a1 = Instance.new("Attachment"); a1.Name, a1.Parent = "LanyardClientTargetAtt", target
	local b = Instance.new("Beam")
	b.Name, b.Attachment0, b.Attachment1 = "LanyardElasticBeam", a0, a1
	b.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 68)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(130, 244, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(72, 238, 255)),
	})
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.12) })
	b.Width0, b.Width1, b.LightEmission, b.LightInfluence = 0.24, 0.16, 0.85, 0
	b.FaceCamera, b.Segments, b.CurveSize0, b.CurveSize1, b.Parent = true, 12, 0.35, -0.35, hand
	beam, handAtt, targetAtt = b, a0, a1
	if hintGui then hintGui.Enabled = true end
end

local function clearHoldLocal()
	holding, heldPart, heldModel, updateAccum = false, nil, nil, 0
	clearVisuals()
end

function LanyardClient.IsHolding(): boolean return holding end
function LanyardClient.GetHeldTarget(): (BasePart?, Model?) return heldPart, heldModel end

function LanyardClient.StartHold(): boolean
	if holding or not actionRemote then return false end
	local part, model, hitPos = AutoAimController.GetLockedPart(MAX_RANGE)
	if part and part.Anchored then part, model, hitPos = nil, nil, nil end
	if not part then
		local rPart, rPos = raycastAim(MAX_RANGE, nil, false)
		part, hitPos, model = rPart, rPos, if rPart then rPart:FindFirstAncestorOfClass("Model") else nil
	end
	if not part then return false end
	holding, heldPart, heldModel, updateAccum = true, part, model, UPDATE_INTERVAL
	ensureBeam(part)
	actionRemote:FireServer("Attach", part, hitPos or part.Position)
	return true
end

function LanyardClient.ReleaseHold()
	if not holding then return end
	clearHoldLocal()
	if actionRemote then actionRemote:FireServer("Release") end
end

function LanyardClient.TriggerThrow(): boolean
	if not holding or not actionRemote then return false end
	local cam = Workspace.CurrentCamera
	local lookDir = if cam then cam:GetRenderCFrame().LookVector else Vector3.new(0, 0, -1)
	clearHoldLocal()
	actionRemote:FireServer("Throw", nil, nil, lookDir)
	return true
end

function LanyardClient.TriggerTie(): boolean
	if not holding or not actionRemote then return false end
	local excludeInst: Instance? = heldModel or heldPart
	local partB, _, hitPosB = AutoAimController.GetLockedPart(MAX_RANGE, excludeInst)
	if not partB then partB, hitPosB = raycastAim(MAX_RANGE, excludeInst, true) end
	if not partB then return false end
	clearHoldLocal()
	actionRemote:FireServer("Tie", partB, hitPosB or partB.Position)
	return true
end

function LanyardClient.Init(_deps: any?)
	if initialized then return end
	initialized = true
	actionRemote, stateRemote = Remotes.get(Remotes.Names.RequestLanyardAction), Remotes.get(Remotes.Names.LanyardStateEvent)
	buildHintGui()

	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, gpe: boolean)
		if gpe or isGameplayBlocked() then return end
		if input.KeyCode == Enum.KeyCode.R then LanyardClient.StartHold()
		elseif holding then
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F then LanyardClient.TriggerThrow()
			elseif input.KeyCode == Enum.KeyCode.E then LanyardClient.TriggerTie() end
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.R and holding then LanyardClient.ReleaseHold() end
	end))
	table.insert(conns, GuiService.MenuOpened:Connect(function() if holding then LanyardClient.ReleaseHold() end end))
	table.insert(conns, UserInputService.WindowFocusReleased:Connect(function() if holding then LanyardClient.ReleaseHold() end end))
	local lp = Players.LocalPlayer
	if lp then table.insert(conns, lp.CharacterRemoving:Connect(function() if holding then LanyardClient.ReleaseHold() end end)) end
	table.insert(conns, (stateRemote :: RemoteEvent).OnClientEvent:Connect(function(payload: any)
		local player = Players.LocalPlayer
		if type(payload) ~= "table" or not player or payload.UserId ~= player.UserId then return end
		local act = payload.Action
		if act == "Attached" and typeof(payload.TargetPart) == "Instance" and payload.TargetPart:IsA("BasePart") then
			if holding then
				heldPart = payload.TargetPart
				heldModel = if typeof(payload.TargetModel) == "Instance" and payload.TargetModel:IsA("Model") then payload.TargetModel else nil
				ensureBeam(payload.TargetPart)
			end
		elseif act == "Released" or act == "Thrown" or act == "Tied" or act == "Rejected" then clearHoldLocal() end
	end))
	table.insert(conns, RunService.PreRender:Connect(function(dt: number)
		if not holding then return end
		if not heldPart or not heldPart.Parent then LanyardClient.ReleaseHold(); return end
		if beam and handAtt and targetAtt then
			local taut = math.clamp(1 - (handAtt.WorldPosition - targetAtt.WorldPosition).Magnitude / 42, 0.08, 0.5)
			beam.CurveSize0, beam.CurveSize1 = taut, -taut
		end
		updateAccum += dt
		if updateAccum >= UPDATE_INTERVAL and actionRemote then
			updateAccum = 0
			local holdPos = computeDesiredHoldPoint()
			if holdPos then actionRemote:FireServer("Update", nil, holdPos) end
		end
	end))
end

function LanyardClient.Destroy()
	initialized = false
	clearHoldLocal()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if hintGui then hintGui:Destroy(); hintGui = nil end
end

return LanyardClient
