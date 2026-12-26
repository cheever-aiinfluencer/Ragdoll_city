--!strict
-- Add translation after Roblox's camera update. Never take ownership of look input.
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local catalog = require(game:GetService("ReplicatedStorage").Shared.GameConfig).Toys.Catalog
local View = require(script.Parent.PresentationView)
local Audio = require(script.Parent.Parent.Audio.AudioMixController)
local Director = {}
local camera: Camera? = nil
local base, lastWritten = 70, 70
local slowActive, slowFrom, slowDepth, slowStart = false, 0, 0, 0
local wheelActive, wheelFrom, wheelDepth, wheelStart = false, 0, 0, 0
local pulseStart, amplitude, side = -math.huge, 0, 0
local shakeStart, shakeDur, shakeMag = -math.huge, 0.25, 0
local parryAt, recoil, lastDomino = -math.huge, 0, -math.huge
local shoulder, ranged, gun = 0, false, false
local held: InputObject? = nil
local params = RaycastParams.new()
params.RespectCanCollide = true

function Director.setTool(id: string?)
	local spec = if id then catalog[id] else nil
	gun = spec ~= nil and (spec.Category == "Guns" or spec.Category == "Experimental")
	ranged = spec ~= nil and (spec.Category == "Guns" or spec.Category == "Experimental")
	if not ranged then held = nil end
end

local function beginAim(input: InputObject)
	if ranged and View.allowMotion() then held = input end
end

function Director.bindFire(button: GuiButton)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then beginAim(input) end
	end)
end

function Director.slow(active: boolean)
	if active == slowActive then return end
	slowActive, slowFrom, slowStart = active, slowDepth, os.clock()
	Audio.focus(active, "slow")
end

function Director.wheel(active: boolean)
	if active == wheelActive then return end
	wheelActive, wheelFrom, wheelStart = active, wheelDepth, os.clock()
end

function Director.isPunching(): boolean
	return amplitude > 2 and os.clock() - pulseStart < 0.35
end

function Director.xray(boost: boolean)
	Audio.focus(true, "xray")
	task.delay(0.35, function() Audio.focus(false, "xray") end)
	if View.allowMotion() then pulseStart, amplitude = os.clock(), if boost then 7 else 5 end
end

function Director.hit(position: Vector3)
	local cam = workspace.CurrentCamera
	if not cam or Director.isPunching() or not View.allowMotion() then return end
	local point, visible = cam:WorldToViewportPoint(position)
	if not visible then return end
	side = if point.X > cam.ViewportSize.X / 2 then -1 else 1
	pulseStart, amplitude = os.clock(), 2
end

function Director.shake(intensity: number, duration: number?, fovPunch: number?)
	if not View.allowMotion() then return end
	local mag = math.clamp(intensity, 0.05, 3.2)
	if mag >= shakeMag * 0.5 or os.clock() - shakeStart >= shakeDur then
		shakeStart, shakeDur, shakeMag = os.clock(), math.clamp(duration or 0.26, 0.08, 1.2), mag
	end
	if type(fovPunch) == "number" and fovPunch > 0 and not Director.isPunching() then
		pulseStart, amplitude = os.clock(), math.clamp(fovPunch, 1.5, 12)
	end
end

function Director.parry(direction: Vector3)
	local cam = workspace.CurrentCamera
	if not cam or not View.allowMotion() then return end
	parryAt = os.clock()
	recoil = -cam.CFrame.RightVector:Dot(direction) * 0.14
	if not Director.isPunching() then pulseStart, amplitude = parryAt, 2.6 end
end

function Director.domino()
	local now = os.clock()
	if now - lastDomino < 0.2 or not View.allowMotion() then return end
	lastDomino = now
end

local function translate(cam: Camera, offset: number)
	if math.abs(offset) < 0.001 then return end
	local cf = cam.CFrame
	local delta = cf.RightVector * offset
	-- Sweep the camera body sideways, then reject offsets that would peek behind a jamb.
	local wall = workspace:Spherecast(cf.Position, 0.35, delta, params)
	if wall then delta = delta.Unit * math.max(0, wall.Distance - 0.06) end
	local focus = cam.Focus.Position
	if not workspace:Raycast(focus, cf.Position + delta - focus, params) then
		cam.CFrame = cf + delta
	end
end

local function render(dt: number)
	local cam = workspace.CurrentCamera
	if camera ~= cam then
		local previous = camera
		if previous and previous.FieldOfView == lastWritten then previous.FieldOfView = base end
		camera, shoulder, amplitude = cam, 0, 0
		if cam then base, lastWritten = cam.FieldOfView, cam.FieldOfView end
	end
	if not cam then return end
	if cam.FieldOfView ~= lastWritten then base, lastWritten = cam.FieldOfView, cam.FieldOfView end
	local allowed = View.allowMotion() and cam.CameraType == Enum.CameraType.Custom
	if not allowed then
		parryAt, lastDomino, shakeMag = -math.huge, -math.huge, 0
		held, amplitude, slowDepth, slowFrom, wheelDepth, wheelFrom = nil, 0, 0, 0, 0, 0
		slowStart, wheelStart = os.clock(), os.clock()
		if not View.allowMotion(true) or cam.CameraType ~= Enum.CameraType.Custom then shoulder = 0 end
	end
	local now = os.clock()
	local goal = if slowActive and allowed then 6 else 0
	local t = math.clamp((now - slowStart) / (if slowActive then 0.10 else 0.24), 0, 1)
	slowDepth = goal + (slowFrom - goal) * (1 - t)^2
	local wGoal = if wheelActive and allowed then 4 else 0
	local wt = math.clamp((now - wheelStart) / (if wheelActive then 0.15 else 0.18), 0, 1)
	wheelDepth = wGoal + (wheelFrom - wGoal) * (1 - wt)^2
	local age, heavy = now - pulseStart, amplitude > 2
	local attack, release = if heavy then 0.07 else 0.065, if heavy then 0.28 else 0.19
	if pulseStart == parryAt then attack, release = 0.045, 0.15 end
	local pulse = if age < attack then 1 - (1 - age / attack)^2 else math.max(0, 1 - (age - attack) / release)^2
	local fov = math.clamp(base - slowDepth - wheelDepth - amplitude * pulse, 1, 120)
	if math.abs(fov - lastWritten) > 0.0001 then
		cam.FieldOfView = fov
		lastWritten = cam.FieldOfView
	end
	if (cam.CFrame.Position - cam.Focus.Position).Magnitude < 2 then shoulder = 0; return end
	local target = if (gun or held) and ranged and allowed then 1.65 else 0
	shoulder += (target - shoulder) * (1 - math.exp(-dt * 21))
	local kick = if amplitude == 2 and age < 0.11 then side * 0.11 * math.sin(math.pi * age / 0.11) else 0
	local sAge = now - shakeStart
	local sX, sY, rPitch, rRoll = 0, 0, 0, 0
	if allowed and shakeMag > 0 and sAge < shakeDur then
		local decay = (1 - sAge / shakeDur) ^ 1.65
		sX = math.sin(sAge * 62) * shakeMag * 0.58 * decay
		sY = math.cos(sAge * 77 + 1.3) * shakeMag * 0.48 * decay
		rPitch = math.sin(sAge * 51 + 0.6) * math.rad(math.min(3.8, shakeMag * 1.45)) * decay
		rRoll = math.cos(sAge * 66 + 2.1) * math.rad(math.min(4.6, shakeMag * 1.85)) * decay
	end
	-- The first three pins may fall before the larger throw shake has finished.
	local thump = (now - lastDomino) / 0.14
	if allowed and thump < 1 then
		local wave = math.sin(2 * math.pi * thump) * (1 - thump)
		sY -= 0.095 * wave
		rPitch -= math.rad(0.35) * wave
	end
	local elapsed = now - parryAt
	if allowed and elapsed < 0.125 then
		local snap = math.sin(math.pi * elapsed / 0.125)
		sX += recoil * snap
		rPitch += math.rad(0.55) * snap
	end
	translate(cam, shoulder + kick + sX)
	if math.abs(sY) > 0.001 or math.abs(rPitch) > 0.0001 or math.abs(rRoll) > 0.0001 then
		local cf = cam.CFrame
		cam.CFrame = (cf + cf.UpVector * sY) * CFrame.Angles(rPitch, 0, rRoll)
	end
end

function Director.init()
	local function reset(character: Model?)
		held, shoulder, amplitude = nil, 0, 0
		parryAt, lastDomino, shakeMag = -math.huge, -math.huge, 0
		params.FilterDescendantsInstances = if character then { character } else {}
	end
	reset(player.Character)
	player.CharacterAdded:Connect(reset)
	player.CharacterRemoving:Connect(function() reset(nil) end)
	Input.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.ButtonR2 or (not processed and
			(input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton1)) then
			beginAim(input)
		end
	end)
	Input.InputEnded:Connect(function(input)
		local current = held
		if current == input or (current and current.UserInputType ~= Enum.UserInputType.Touch
			and current.UserInputType == input.UserInputType and current.KeyCode == input.KeyCode) then
			held = nil
		end
	end)
	Input.GamepadDisconnected:Connect(function() held = nil end)
	Input.WindowFocusReleased:Connect(function() held = nil end)
	Run:BindToRenderStep("RagdollCameraDirector", Enum.RenderPriority.Camera.Value + 1, render)
end

return Director
