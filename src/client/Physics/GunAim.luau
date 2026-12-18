--!strict
local input = game:GetService("UserInputService")
local player = game.Players.LocalPlayer
local catalog = require(game.ReplicatedStorage.Shared.GameConfig).Toys.Catalog
local view = require(script.Parent.PresentationView)
local Aim = {}
local mouseOwned = false
local gun: {Range: number}? = nil
local carPoint: Vector3? = nil
local fired = -math.huge
local dot = Instance.new("Frame")
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "GunSight", false, true
gui.Parent = player:WaitForChild("PlayerGui")
dot.Name, dot.Size, dot.AnchorPoint = "AimPoint", UDim2.fromOffset(7,7), Vector2.new(.5,.5)
dot.BorderSizePixel, dot.Visible, dot.Parent = 0, false, gui
Instance.new("UICorner",dot).CornerRadius = UDim.new(1,0)
Instance.new("UIStroke",dot).Thickness = 2

function Aim.set(id: string?)
	local spec = id and catalog[id]
	gun = if spec and (spec.Category == "Guns" or id == "FreezeRay") then spec else nil
end

function Aim.active()
	return gun ~= nil
end

function Aim.drive(point: Vector3?)
	carPoint = point
end

function Aim.kick()
	fired = os.clock()
end

function Aim.sample()
	local camera, char = workspace.CurrentCamera, player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not camera or not root or not root:IsA("BasePart") or not gun then return nil end
	local mouse = input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local xy = if mouse then input:GetMouseLocation() else camera.ViewportSize * Vector2.new(.5,.41)
	if xy.X < 0 or xy.Y < 0 or xy.X >= camera.ViewportSize.X or xy.Y >= camera.ViewportSize.Y then
		xy = camera.ViewportSize * Vector2.new(.5,.41)
	end
	local ray = camera:ViewportPointToRay(xy.X,xy.Y)
	local origin = root.Position + Vector3.yAxis*1.5
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {char}
	local range = gun.Range
	-- Start the sight ray at the player plane. The authoritative shot still starts at the character.
	local advance = math.max(0,(origin-ray.Origin):Dot(camera.CFrame.LookVector)/math.max(.01,ray.Direction:Dot(camera.CFrame.LookVector))-.35)
	local start = ray.Origin+ray.Direction*advance
	local hit = workspace:Raycast(start,ray.Direction*range,params)
	local point = if hit then hit.Position else start+ray.Direction*range
	local actor = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	local direct = actor and actor:GetAttribute("IsDummy")
	if not mouse and not direct and player:GetAttribute("AutoAimEnabled") ~= false then
		local folder = workspace:FindFirstChild("Dummies")
		local best = math.min(38,camera.ViewportSize.Y*.065)
		if folder then
			for _,npc in folder:GetChildren() do
				local body = npc:FindFirstChild("UpperTorso") or npc:FindFirstChild("Torso")
				if not body or not body:IsA("BasePart") then continue end
				local screen,visible = camera:WorldToViewportPoint(body.Position)
				local d = (Vector2.new(screen.X,screen.Y)-xy).Magnitude
				if not visible or d >= best or (body.Position-origin).Magnitude > range then continue end
				local check = workspace:Raycast(start,body.Position-start,params)
				if check and check.Instance:IsDescendantOf(npc) then
					point,best,xy = body.Position,d,Vector2.new(screen.X,screen.Y)
				end
			end
		end
	end
	local delta = point-origin
	if delta.Magnitude < .01 then return nil end
	local block = workspace:Raycast(origin,delta.Unit*range,params)
	local model = block and block.Instance:FindFirstAncestorOfClass("Model")
	if not mouse then dot.Position = UDim2.fromOffset(xy.X,xy.Y) end
	dot.BackgroundColor3 = if model and model:GetAttribute("IsDummy") then Color3.fromRGB(255,90,54) else Color3.new(1,1,1)
	return point,origin
end

-- One cursor only. Update the sight after input, independently of physics interpolation.
game:GetService("RunService").RenderStepped:Connect(function()
	local mouse = input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local aim = dot.Visible and mouse
	if aim then
		local xy = input:GetMouseLocation()
		if xy.X >= 0 and xy.Y >= 0 then
			dot.Position = UDim2.fromOffset(xy.X,xy.Y)
		else
			dot.Position = UDim2.fromScale(.5,.41)
		end
	end
	if aim and not mouseOwned and input.MouseIconEnabled then
		input.MouseIconEnabled = false
		mouseOwned = true
	elseif not aim and mouseOwned then
		input.MouseIconEnabled = true
		mouseOwned = false
	end
end)

local pose = require(script.Parent.GunPose)
game:GetService("RunService").PreSimulation:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seated = hum and hum.SeatPart ~= nil
	dot.Visible = gun ~= nil and not seated and not view.blocked()
	local target = if dot.Visible then Aim.sample() elseif seated and carPoint and not view.blocked(true) then carPoint else nil
	pose(char,target,dt,if view.allowMotion(true) then os.clock()-fired else math.huge)
end)
return Aim
