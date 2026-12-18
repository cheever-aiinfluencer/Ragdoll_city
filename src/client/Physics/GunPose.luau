--!strict
-- Override only the aiming joints after Animator has sampled locomotion.
type Joint = {motor: Motor6D | AnimationConstraint, Part0: BasePart, C0: CFrame, C1: CFrame}
local touched: {[Motor6D | AnimationConstraint]: CFrame} = {}
local weight = 0
local cached: {[string]: Joint} = {}
local function lookup(char: Model, name: string): Joint?
	local m = char:FindFirstChild(name,true)
	if m and m:IsA("Motor6D") and m.Part0 and m.Part1 then
		return {motor=m,Part0=m.Part0,C0=m.C0,C1=m.C1}
	elseif m and m:IsA("AnimationConstraint") and m.Attachment0 and m.Attachment1 then
		local base = m.Attachment0.Parent
		if base and base:IsA("BasePart") then
			return {motor=m,Part0=base,C0=m.Attachment0.CFrame,C1=m.Attachment1.CFrame}
		end
	end
	return nil
end

local function joint(char: Model, name: string): Joint?
	local value = cached[name]
	if value and value.motor:IsDescendantOf(char) and value.Part0.Parent then return value end
	value = lookup(char,name)
	cached[name] = value
	return value
end
game.Players.LocalPlayer.CharacterRemoving:Connect(function() table.clear(cached) end)

local function orient(m: Joint, parent: CFrame, rotation: CFrame): CFrame
	local anchor = parent*m.C0
	local original = m.motor.Transform
	touched[m.motor] = original
	m.motor.Transform = original:Lerp(anchor.Rotation:Inverse()*rotation*m.C1.Rotation,weight)
	return anchor*m.motor.Transform*m.C1:Inverse()
end

game:GetService("RunService").PreAnimation:Connect(function()
	for motor,original in touched do
		if motor.Parent then motor.Transform = original end
	end
	table.clear(touched)
end)

return function(char: Model?, target: Vector3?, dt: number, age: number)
	if not char or not target then weight = 0 return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local shoulder = joint(char,"RightShoulder") or joint(char,"Right Shoulder")
	if not hum or not root or not root:IsA("BasePart") or not shoulder or not shoulder.Part0 then return end
	local flat = (target-root.Position)*Vector3.new(1,0,1)
	if flat.Magnitude < .05 then return end
	weight = 1-(1-weight)*math.exp(-dt*24)
	if not hum.Sit and not root.Anchored and root.CFrame.LookVector:Dot(flat.Unit)<.86 then
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position,root.Position+flat),1-math.exp(-dt*22))
	end
	local torso = shoulder.Part0.CFrame
	local waist = joint(char,"Waist")
	if waist and waist.Part0 then
		local base = waist.Part0.CFrame
		local localDir = base:VectorToObjectSpace(flat.Unit)
		local yaw = math.clamp(math.atan2(-localDir.X,-localDir.Z)+.23,-1.15,1.15)
		torso = orient(waist,base,base.Rotation*CFrame.Angles(0,yaw,0))
	end
	local origin = (torso*shoulder.C0).Position
	local delta = target-origin
	if delta.Magnitude < .05 then return end
	local kick = math.exp(-age*17)*.16
	local line = CFrame.lookAt(Vector3.zero,delta).Rotation*CFrame.Angles(kick,0,0)
	local elbow,wrist = joint(char,"RightElbow"),joint(char,"RightWrist")
	local upper = orient(shoulder,torso,line*CFrame.Angles(math.pi/2-(if elbow then .17+kick else 0),0,0))
	if elbow and wrist then
		local lower = orient(elbow,upper,line*CFrame.Angles(math.pi/2+.22+kick,0,0))
		orient(wrist,lower,line*CFrame.Angles(math.pi/2,0,0))
	end
end
