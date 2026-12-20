--!strict
local input = game:GetService("UserInputService")
local player = game.Players.LocalPlayer
local catalog = require(game.ReplicatedStorage.Shared.GameConfig).Toys.Catalog
local view = require(script.Parent.PresentationView)
local Aim = {}
local mouseOwned = false
local params = RaycastParams.new()
local filtered: Model? = nil
local function viewportPoint(camera: Camera, mouse: boolean): Vector2
	local size = camera.ViewportSize
	if mouse then
		local xy = input:GetMouseLocation()
		if xy.X >= 0 and xy.Y >= 0 and xy.X < size.X and xy.Y < size.Y then return xy end
	end
	return size * Vector2.new(.5,.41)
end

local function restoreMouse()
	if mouseOwned then
		input.MouseIconEnabled = true
		mouseOwned = false
	end
end
local gun: {Range: number}? = nil
local hot = false
local carPoint: Vector3? = nil
local fired = -math.huge
local dot = Instance.new("Frame")
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "GunSight", false, true
gui.Destroying:Connect(function()
	game:GetService("RunService"):UnbindFromRenderStep("CityGunSight")
	restoreMouse()
end)
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")
dot.Name, dot.Size, dot.AnchorPoint = "AimPoint", UDim2.fromOffset(7,7), Vector2.new(.5,.5)
dot.BackgroundColor3 = Color3.new(1,1,1)
dot.BorderSizePixel, dot.Visible, dot.Parent = 0, false, gui
Instance.new("UICorner",dot).CornerRadius = UDim.new(1,0)
Instance.new("UIStroke",dot).Thickness = 2

function Aim.set(id: string?)
	local spec = id and catalog[id]
	gun = if spec and (spec.Category == "Guns" or spec.Category == "Experimental") then spec else nil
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

function Aim.sample(rangeOverride: number?)
	local camera, char = workspace.CurrentCamera, player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not camera or not root or not root:IsA("BasePart") then return nil end
	local mouse = input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local xy = viewportPoint(camera,mouse)
	local ray = camera:ViewportPointToRay(xy.X,xy.Y)
	local origin = root.Position + Vector3.yAxis*1.5
	if filtered ~= char then
		filtered = char
		params.FilterDescendantsInstances = {char}
	end
	local range = rangeOverride or (gun and gun.Range)
	if not range then return nil end
	-- Start the sight ray at the player plane. The authoritative shot still starts at the character.
	local advance = math.max(0,(origin-ray.Origin):Dot(camera.CFrame.LookVector)/math.max(.01,ray.Direction:Dot(camera.CFrame.LookVector))-.35)
	local start = ray.Origin+ray.Direction*advance
	local hit = workspace:Raycast(start,ray.Direction*range,params)
	local point = if hit then hit.Position else start+ray.Direction*range
	local actor = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	local direct = actor and actor:GetAttribute("IsDummy")
	if not mouse and not direct and player:GetAttribute("AutoAimEnabled") ~= false then
		local folder = workspace:FindFirstChild("Dummies")
		local center = xy
		local best = math.min(38,camera.ViewportSize.Y*.065)
		if folder then
			for _,npc in folder:GetChildren() do
				local body = npc:FindFirstChild("UpperTorso") or npc:FindFirstChild("Torso")
				if not body or not body:IsA("BasePart") then continue end
				if (body.Position-origin).Magnitude > range then continue end
				local screen,visible = camera:WorldToViewportPoint(body.Position)
				local d = (Vector2.new(screen.X,screen.Y)-center).Magnitude
				if not visible or d >= best then continue end
				local check = workspace:Raycast(start,body.Position-start,params)
				if check and check.Instance:IsDescendantOf(npc) then
					point,best,xy = body.Position,d,Vector2.new(screen.X,screen.Y)
				end
			end
		end
	end
	local delta = point-origin
	if delta.Magnitude < .01 then return nil end
	if rangeOverride then return point,origin end
	local block = workspace:Raycast(origin,delta.Unit*range,params)
	local model = block and block.Instance:FindFirstAncestorOfClass("Model")
	if not mouse then dot.Position = UDim2.fromOffset(xy.X,xy.Y) end
	local onTarget = model ~= nil and model:GetAttribute("IsDummy") == true
	if hot ~= onTarget then
		hot = onTarget
		dot.BackgroundColor3 = if hot then Color3.fromRGB(255,90,54) else Color3.new(1,1,1)
	end
	return point,origin
end

-- One cursor only. Update the sight after input, independently of physics interpolation.
game:GetService("RunService"):BindToRenderStep("CityGunSight",Enum.RenderPriority.Input.Value+1,function()
	local mouse = input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local visible = gun ~= nil and not view.blocked()
	if visible ~= dot.Visible then dot.Visible = visible end
	local aim = dot.Visible and mouse
	local camera = workspace.CurrentCamera
	if aim and camera then
		local xy = viewportPoint(camera,true)
		local pos = UDim2.fromOffset(xy.X,xy.Y)
		if dot.Position ~= pos then dot.Position = pos end
	end
	if aim and not mouseOwned and input.MouseIconEnabled then
		input.MouseIconEnabled = false
		mouseOwned = true
	elseif not aim then
		restoreMouse()
	end
end)

local pose = require(script.Parent.GunPose)
game:GetService("RunService").PreSimulation:Connect(function(dt)
	if not dot.Visible and not carPoint then
		pose(nil,nil,dt,math.huge)
		return
	end
	local target = if dot.Visible then Aim.sample() elseif carPoint and not view.blocked(true) then carPoint else nil
	pose(player.Character,target,dt,if view.allowMotion(true) then os.clock()-fired else math.huge)
end)
return Aim
