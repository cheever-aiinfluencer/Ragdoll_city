--!strict
-- 4-Platform Input Binder: Desktop (KB/Mouse), Phone & Tablet (Touch Arc), and Console (Gamepad CAS).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local ModalManager = require(script.Parent:WaitForChild("ModalManager"))
local AutoAimController = require(script.Parent.Parent:WaitForChild("Physics"):WaitForChild("AutoAimController") :: ModuleScript)

export type LanyardClientLike = { StartHold: (() -> ())?, ReleaseHold: (() -> ())?, TriggerThrow: (() -> ())?, TriggerTie: (() -> ())?, IsHolding: (() -> boolean)? }
export type ToyClientLike = { FireActiveWeapon: (() -> boolean)?, CycleWeapon: ((number) -> ())? }
export type InputBinderDeps = {
	GrabClient: { ToggleGrab: (() -> ())?, StartGrab: (() -> ())?, EndGrab: (() -> ())?, ReleaseGrab: (() -> ())?, TryGrab: (() -> ())?, IsGrabbing: (() -> boolean)? }?,
	SlowMoAndVfx: { ToggleSlowMo: (() -> ())?, ToggleXRay: (() -> boolean)? }?,
	PlayerMeleeAnim: { PlayPunch: (() -> ())?, PlayShove: (() -> ())?, PlayKick: (() -> ())?, PlayStomp: (() -> ())?, SetBlocking: ((boolean) -> ())? }?,
	LanyardClient: LanyardClientLike?, ToyClient: ToyClientLike?, HudController: any?,
}
local InputBinder = {}
local CAS_ACTIONS = { "RagdollPadFire", "RagdollPadLanyard", "RagdollPadX", "RagdollPadY", "RagdollPadCycle", "RagdollPadSlowMo", "RagdollPadBlock", "RagdollPadDodge" }
local SPECIAL_KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Five] = "RisingUppercut",
	[Enum.KeyCode.Six] = "WhirlingVortex",
	[Enum.KeyCode.Seven] = "MeteorSlam",
	[Enum.KeyCode.Eight] = "PhantomBarrage",
}
local deps: InputBinderDeps = {}
local initialized, rmbHoldingGrab, lanyardHeld, blockHeld = false, false, false, false
local connections: { RBXScriptConnection } = {}
local unsubModal: (() -> ())? = nil
local touchGui: ScreenGui? = nil
local lastPunchAt, lastShoveAt, lastTauntAt, lastSlowMoAt, lastDodgeAt = 0, 0, 0, 0, 0

local function on(sig: RBXScriptSignal, fn: (...any) -> ()) table.insert(connections, sig:Connect(fn)) end
local function getToyClient(): ToyClientLike?
	if deps.ToyClient then return deps.ToyClient end
	local s2 = script.Parent.Parent:FindFirstChild("Slice2UI")
	local mod = if s2 then s2:FindFirstChild("ToybarAndShopUi") else nil
	if mod and mod:IsA("ModuleScript") then
		local ok, resolved = pcall(require, mod)
		if ok and type(resolved) == "table" then return resolved :: ToyClientLike end
	end
	return nil
end
local function isGameplayBlocked(): boolean
	local char = Players.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then return true end
	return ModalManager.IsAnyOpen() or UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen or GuiService.SelectedObject ~= nil
end
local function isHoldingLanyard(): boolean
	local lan = deps.LanyardClient
	return lanyardHeld or (lan ~= nil and lan.IsHolding ~= nil and lan.IsHolding())
end
local function startLanyardHold()
	local lan = deps.LanyardClient
	if lan and lan.StartHold then lanyardHeld = true; lan.StartHold() end
end
local function releaseLanyardHold()
	if not lanyardHeld and not isHoldingLanyard() then return end
	lanyardHeld = false
	if deps.LanyardClient and deps.LanyardClient.ReleaseHold then deps.LanyardClient.ReleaseHold() end
end
local function releaseGrab()
	local g = deps.GrabClient
	if g then if g.ReleaseGrab then g.ReleaseGrab() elseif g.EndGrab then g.EndGrab() end end
end
local function stopBlockHold()
	if not blockHeld then return end
	blockHeld = false
	if deps.PlayerMeleeAnim and deps.PlayerMeleeAnim.SetBlocking then deps.PlayerMeleeAnim.SetBlocking(false) end
	Remotes.get(Remotes.Names.RequestMelee):FireServer("BlockEnd")
end
local function faceNearestThreat()
	local lp = Players.LocalPlayer
	local ch = if lp then lp.Character else nil
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	if not (hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 and not hum.Sit) then return end
	local dummies = Workspace:FindFirstChild("Dummies")
	local bestPos: Vector3?, bestScore = nil, math.huge
	if dummies then
		for _, m in dummies:GetChildren() do
			if not m:IsA("Model") or m:GetAttribute("IsRagdolled") == true or m:GetAttribute("IsKnockedOut") == true then continue end
			local dRoot = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			local dHum = m:FindFirstChildOfClass("Humanoid")
			if not (dRoot and dRoot:IsA("BasePart") and dHum and dHum.Health > 0) then continue end
			local dist = (dRoot.Position - hrp.Position).Magnitude
			local winding = m:GetAttribute("NpcAttackState") == "Windup" or m:GetAttribute("NpcAttackState") == "Strike"
			if dist <= (if winding then 22 else 15) then
				local score = dist - (if winding then 14 else 0)
				if score < bestScore then bestScore, bestPos = score, dRoot.Position end
			end
		end
	end
	if bestPos then
		local flat = Vector3.new(bestPos.X, hrp.Position.Y, bestPos.Z)
		if (flat - hrp.Position).Magnitude > 0.3 then hrp.CFrame = CFrame.lookAt(hrp.Position, flat) end
	end
end
local function startBlockHold()
	if blockHeld or isGameplayBlocked() then return end
	blockHeld = true
	faceNearestThreat()
	if deps.PlayerMeleeAnim and deps.PlayerMeleeAnim.SetBlocking then deps.PlayerMeleeAnim.SetBlocking(true) end
	Remotes.get(Remotes.Names.RequestMelee):FireServer("BlockStart")
end
local function cancelActiveHolds()
	releaseLanyardHold()
	stopBlockHold()
	if rmbHoldingGrab then rmbHoldingGrab = false; releaseGrab() end
end
local function triggerLanyardTieOr(fallback: () -> ())
	if isHoldingLanyard() and deps.LanyardClient and deps.LanyardClient.TriggerTie then lanyardHeld = false; deps.LanyardClient.TriggerTie()
	else fallback() end
end
local function getLookDirection(): Vector3
	local cam = Workspace.CurrentCamera
	if cam then return cam.CFrame.LookVector end
	local p = Players.LocalPlayer
	local hrp = if p and p.Character then p.Character:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") then hrp.CFrame.LookVector else Vector3.new(0, 0, -1)
end
local function getMeleeDirection(baseRange: number): Vector3
	if AutoAimController.IsEnabled() then
		local p = Players.LocalPlayer
		local hrp = if p and p.Character then p.Character:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local maxDist, dummy, aimPos = baseRange + 10, AutoAimController.GetLockedDummy(), nil :: Vector3?
			if dummy then
				local pt = dummy:FindFirstChild("UpperTorso") or dummy:FindFirstChild("Torso") or dummy:FindFirstChild("HumanoidRootPart") or dummy.PrimaryPart
				if pt and pt:IsA("BasePart") and (pt.Position - hrp.Position).Magnitude <= maxDist then aimPos = pt.Position end
			end
			aimPos = aimPos or AutoAimController.GetAimTarget(maxDist)
			if aimPos and (aimPos - hrp.Position).Magnitude > 0.2 and (aimPos - hrp.Position).Magnitude <= maxDist then return (aimPos - hrp.Position).Unit end
		end
	end
	return getLookDirection()
end

local function hasGroundedDummyInReach(range: number): boolean
	local lp = Players.LocalPlayer
	local hrp = if lp and lp.Character then lp.Character:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then return false end
	local locked = AutoAimController.GetLockedDummy()
	local function check(m: Model): boolean
		local r = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
		if not r or not r:IsA("BasePart") or (r.Position - hrp.Position).Magnitude > range + 2.5 then return false end
		return m:GetAttribute("IsRagdolled") == true or m:GetAttribute("IsCrawling") == true or m:GetAttribute("IsKnockedOut") == true or r.Position.Y <= hrp.Position.Y - 1.35
	end
	if locked and check(locked) then return true end
	local df = Workspace:FindFirstChild("Dummies")
	if df then
		for _, m in df:GetChildren() do
			if m:IsA("Model") and check(m) then return true end
		end
	end
	return false
end

local function triggerMelee(kind: "Punch" | "Shove", range: number, cd: number)
	local now = os.clock()
	local last = if kind == "Punch" then lastPunchAt else lastShoveAt
	if now - last < cd * 0.85 then return end
	local grounded = hasGroundedDummyInReach(range)
	if kind == "Punch" then
		lastPunchAt = now
		if grounded and deps.PlayerMeleeAnim and deps.PlayerMeleeAnim.PlayKick then deps.PlayerMeleeAnim.PlayKick()
		elseif deps.PlayerMeleeAnim and deps.PlayerMeleeAnim.PlayPunch then deps.PlayerMeleeAnim.PlayPunch() end
	else
		lastShoveAt = now
		if grounded and deps.PlayerMeleeAnim and deps.PlayerMeleeAnim.PlayStomp then deps.PlayerMeleeAnim.PlayStomp()
		elseif deps.PlayerMeleeAnim and deps.PlayerMeleeAnim.PlayShove then deps.PlayerMeleeAnim.PlayShove() end
	end
	Remotes.get(Remotes.Names.RequestMelee):FireServer(kind, getMeleeDirection(range))
end

function InputBinder.GetLockedDummy(): Model? return AutoAimController.GetLockedDummy() end
function InputBinder.TriggerPunch() triggerMelee("Punch", GameConfig.Melee.PunchRangeStuds, GameConfig.Melee.PunchCooldownSec) end
function InputBinder.TriggerShove() triggerMelee("Shove", GameConfig.Melee.ShoveRangeStuds, GameConfig.Melee.ShoveCooldownSec) end
function InputBinder.TriggerPrimaryAction()
	if isHoldingLanyard() then
		if deps.LanyardClient and deps.LanyardClient.TriggerThrow then lanyardHeld = false; deps.LanyardClient.TriggerThrow() end
		return
	end
	if Players.LocalPlayer and Players.LocalPlayer:GetAttribute("PrismTetherActive") == true then
		InputBinder.TriggerHandWhip()
		return
	end
	local toy = getToyClient()
	if toy and toy.FireActiveWeapon and toy.FireActiveWeapon() then return end
	InputBinder.TriggerPunch()
end
function InputBinder.TriggerTaunt()
	local now = os.clock()
	if now - lastTauntAt < GameConfig.Provocation.TauntCooldownSec * 0.85 then return end
	lastTauntAt = now; Remotes.get(Remotes.Names.RequestTaunt):FireServer(getLookDirection())
end
function InputBinder.TriggerGrabToggle()
	local g = deps.GrabClient
	if not g then return end
	if g.ToggleGrab then g.ToggleGrab(); return end
	if g.IsGrabbing and g.IsGrabbing() then releaseGrab()
	elseif g.StartGrab then g.StartGrab() elseif g.TryGrab then g.TryGrab() end
end
function InputBinder.TriggerDodge()
	local now = os.clock()
	if now - lastDodgeAt < 1.0 or isGameplayBlocked() then return end
	lastDodgeAt = now
	stopBlockHold()
	local lp = Players.LocalPlayer
	local hum = if lp and lp.Character then lp.Character:FindFirstChildOfClass("Humanoid") else nil
	local moveDir = if hum and hum.MoveDirection.Magnitude > 0.1 then hum.MoveDirection else -getLookDirection()
	Remotes.get(Remotes.Names.RequestMelee):FireServer("Dodge", moveDir)
end
function InputBinder.TriggerSpecialMove(moveId: string)
	if isGameplayBlocked() then return end
	stopBlockHold()
	Remotes.get(Remotes.Names.RequestMelee):FireServer("Special:" .. moveId, getMeleeDirection(16))
end
function InputBinder.TriggerHandPull()
	if isGameplayBlocked() then return end
	stopBlockHold()
	Remotes.get(Remotes.Names.RequestMelee):FireServer("HandPull", getLookDirection())
end
function InputBinder.TriggerHandWhip()
	if isGameplayBlocked() then return end
	stopBlockHold()
	Remotes.get(Remotes.Names.RequestMelee):FireServer("HandWhip", getLookDirection())
end
function InputBinder.TriggerSlowMo()
	local now = os.clock()
	if now - lastSlowMoAt < GameConfig.SlowMo.CooldownSec * 0.85 then return end
	lastSlowMoAt = now
	if deps.SlowMoAndVfx and deps.SlowMoAndVfx.ToggleSlowMo then deps.SlowMoAndVfx.ToggleSlowMo()
	else Remotes.get(Remotes.Names.ToggleSlowMo):FireServer() end
end
function InputBinder.TriggerXRayToggle()
	if deps.SlowMoAndVfx and deps.SlowMoAndVfx.ToggleXRay then
		local on = deps.SlowMoAndVfx.ToggleXRay()
		if deps.HudController and type(deps.HudController.ShowToast) == "function" then
			deps.HudController.ShowToast(if on then "X-RAY RAGDOLL: ON [X]" else "X-RAY RAGDOLL: OFF [X]")
		end
	end
end

local function refreshTouchVisibility()
	if not touchGui then return end
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.GamepadEnabled)
	touchGui.Enabled = isTouch and not ModalManager.IsAnyOpen()
end
local function makeArcBtn(parent: Frame, label: string, accent: Color3, sz: UDim2, pos: UDim2, rad: number, primary: boolean?): TextButton
	local btn = UiTheme.makeButton(parent, label, if primary then accent else UiTheme.Colors.PanelBg, sz, 10, rad)
	btn.Position, btn.TextScaled = pos, true
	btn.BackgroundTransparency = if primary then 0.14 else 0.24
	btn.TextColor3 = if primary then Color3.new(1, 1, 1) else accent:Lerp(Color3.new(1, 1, 1), 0.45)
	local s = btn:FindFirstChildOfClass("UIStroke")
	if s then s.Color, s.Thickness, s.Transparency = accent, if primary then 1.8 else 1.4, if primary then 0.12 else 0.22 end
	local tc = Instance.new("UITextSizeConstraint"); tc.MinTextSize, tc.MaxTextSize, tc.Parent = 8, 11, btn
	return btn
end
local function buildTouchControls()
	local player = Players.LocalPlayer
	if not player then return end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "RagdollTouchControls", false, false
	gui.ScreenInsets, gui.ZIndexBehavior, gui.DisplayOrder, gui.Parent = Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, 12, player:WaitForChild("PlayerGui")
	touchGui = gui
	local arc = UiTheme.makePanel(gui, UDim2.fromOffset(224, 108), UDim2.new(1, -12, 1, -104), UiTheme.Colors.PanelBg, 1, 0)
	arc.Name, arc.AnchorPoint = "TouchArc", Vector2.new(1, 1)

	local C = UiTheme.Colors
	local fire = makeArcBtn(arc, "FIRE", C.AccentRed, UDim2.fromOffset(56, 56), UDim2.fromOffset(168, 52), 99, true)
	require(script.Parent.Parent.Physics.CameraDirector).bindFire(fire)
	on(fire.Activated, InputBinder.TriggerPrimaryAction)
	local lanBtn = makeArcBtn(arc, "HOLD\nROPE", C.AccentGold, UDim2.fromOffset(48, 48), UDim2.fromOffset(112, 58), 99)
	on(lanBtn.MouseButton1Down, startLanyardHold)
	on(lanBtn.MouseButton1Up, releaseLanyardHold)
	on(lanBtn.InputEnded, function(inp: InputObject) if inp.UserInputType == Enum.UserInputType.Touch then releaseLanyardHold() end end)
	on(makeArcBtn(arc, "THROW\nSHOVE", C.AccentOrange, UDim2.fromOffset(48, 44), UDim2.fromOffset(172, 2), 14).Activated, function()
		if isHoldingLanyard() and deps.LanyardClient and deps.LanyardClient.TriggerThrow then lanyardHeld = false; deps.LanyardClient.TriggerThrow()
		else InputBinder.TriggerShove() end
	end)
	on(makeArcBtn(arc, "TAUNT", C.AccentPurple, UDim2.fromOffset(48, 44), UDim2.fromOffset(114, 2), 14).Activated, function() triggerLanyardTieOr(InputBinder.TriggerTaunt) end)
	on(makeArcBtn(arc, "SLOW", C.SlowMoCyan, UDim2.fromOffset(48, 44), UDim2.fromOffset(56, 60), 14).Activated, InputBinder.TriggerSlowMo)
	local blkBtn = makeArcBtn(arc, "BLOCK", C.AccentBlue, UDim2.fromOffset(48, 44), UDim2.fromOffset(56, 4), 14)
	on(blkBtn.MouseButton1Down, startBlockHold)
	on(blkBtn.MouseButton1Up, stopBlockHold)
	on(blkBtn.InputEnded, function(inp: InputObject) if inp.UserInputType == Enum.UserInputType.Touch then stopBlockHold() end end)
	on(makeArcBtn(arc, "DODGE", C.CashGreen, UDim2.fromOffset(48, 44), UDim2.fromOffset(0, 60), 14).Activated, InputBinder.TriggerDodge)
	refreshTouchVisibility()
end
local function bindPadTap(name: string, fn: (InputObject) -> (), ...: Enum.KeyCode)
	ContextActionService:BindAction(name, function(_, st, inp)
		if st ~= Enum.UserInputState.Begin or isGameplayBlocked() then return Enum.ContextActionResult.Pass end
		fn(inp); return Enum.ContextActionResult.Sink
	end, false, ...)
end
local function bindGamepadActions()
	bindPadTap("RagdollPadFire", function() InputBinder.TriggerPrimaryAction() end, Enum.KeyCode.ButtonR2)
	ContextActionService:BindAction("RagdollPadLanyard", function(_, st)
		if st == Enum.UserInputState.Begin then
			if isGameplayBlocked() then return Enum.ContextActionResult.Pass end
			startLanyardHold(); return Enum.ContextActionResult.Sink
		elseif st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then releaseLanyardHold() end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonL2)
	bindPadTap("RagdollPadX", function() triggerLanyardTieOr(InputBinder.TriggerShove) end, Enum.KeyCode.ButtonX)
	bindPadTap("RagdollPadY", function() InputBinder.TriggerTaunt() end, Enum.KeyCode.ButtonY)
	bindPadTap("RagdollPadCycle", function(inp)
		local toy = getToyClient()
		if toy and toy.CycleWeapon then toy.CycleWeapon(if inp.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1) end
	end, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
	bindPadTap("RagdollPadSlowMo", function() InputBinder.TriggerSlowMo() end, Enum.KeyCode.DPadDown)
	bindPadTap("RagdollPadDodge", function() InputBinder.TriggerDodge() end, Enum.KeyCode.ButtonR3)
	ContextActionService:BindAction("RagdollPadBlock", function(_, st)
		if st == Enum.UserInputState.Begin then startBlockHold(); return Enum.ContextActionResult.Sink
		elseif st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then stopBlockHold() end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonL3)
end
local function onInputBegan(input: InputObject, gp: boolean)
	if gp or isGameplayBlocked() then return end
	local specialId = SPECIAL_KEYS[input.KeyCode]
	if specialId then InputBinder.TriggerSpecialMove(specialId); return end
	if input.KeyCode == Enum.KeyCode.LeftControl then startBlockHold(); return end
	if input.KeyCode == Enum.KeyCode.LeftShift then InputBinder.TriggerDodge(); return end
	if input.KeyCode == Enum.KeyCode.Z then InputBinder.TriggerHandPull(); return end
	if input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.LeftAlt then InputBinder.TriggerHandWhip(); return end
	if input.KeyCode == Enum.KeyCode.R then startLanyardHold()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F then InputBinder.TriggerPrimaryAction()
	elseif input.KeyCode == Enum.KeyCode.Q then InputBinder.TriggerShove()
	elseif input.KeyCode == Enum.KeyCode.E then
		local lp = Players.LocalPlayer
		local hum = if lp and lp.Character then lp.Character:FindFirstChildOfClass("Humanoid") else nil
		if hum and hum.SeatPart then return end
		triggerLanyardTieOr(InputBinder.TriggerTaunt)
	elseif input.KeyCode == Enum.KeyCode.T then InputBinder.TriggerSlowMo()
	elseif input.KeyCode == Enum.KeyCode.X then InputBinder.TriggerXRayToggle()
	elseif input.KeyCode == Enum.KeyCode.G then InputBinder.TriggerGrabToggle()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		local g = deps.GrabClient
		if g and (g.StartGrab or g.TryGrab) then rmbHoldingGrab = true; if g.StartGrab then g.StartGrab() elseif g.TryGrab then g.TryGrab() end
		else InputBinder.TriggerGrabToggle() end
	end
end
function InputBinder.Init(binderDeps: InputBinderDeps?)
	if initialized then return end
	initialized = true; deps = binderDeps or {}
	ModalManager.Init(); AutoAimController.Init(); buildTouchControls(); bindGamepadActions()
	on(UserInputService.InputBegan, onInputBegan)
	on(UserInputService.InputEnded, function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.R then releaseLanyardHold()
		elseif input.KeyCode == Enum.KeyCode.LeftControl then stopBlockHold()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 and rmbHoldingGrab then rmbHoldingGrab = false; releaseGrab() end
	end)
	on(UserInputService.WindowFocusReleased, cancelActiveHolds)
	on(UserInputService.GamepadDisconnected, cancelActiveHolds)
	on(UserInputService:GetPropertyChangedSignal("PreferredInput"), refreshTouchVisibility)
	on(UserInputService.LastInputTypeChanged, refreshTouchVisibility)
	unsubModal = ModalManager.OnChange(function(openId: string?) if openId ~= nil then cancelActiveHolds() end; refreshTouchVisibility() end)
end
function InputBinder.Destroy()
	cancelActiveHolds(); if unsubModal then unsubModal(); unsubModal = nil end
	for _, action in CAS_ACTIONS do ContextActionService:UnbindAction(action) end
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections); if touchGui then touchGui:Destroy(); touchGui = nil end; initialized = false
end

return InputBinder
