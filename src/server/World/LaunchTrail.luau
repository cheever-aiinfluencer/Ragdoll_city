--!strict
local Debris=game:GetService("Debris")
return function(root:BasePart)
	if root.AssemblyLinearVelocity.Magnitude<48 or root:FindFirstChild("LaunchRibbon") then return end
	local width=math.min(root.Size.X*.4,3)
	for _,side in {-1,1} do
		local a=Instance.new("Attachment")
		a.Name,a.Position,a.Parent="LaunchRibbon",Vector3.new(side*width,.45,0),root
		local b=a:Clone()
		b.Position,b.Parent=a.Position-Vector3.yAxis*.35,root
		local trail=Instance.new("Trail")
		trail.Color=ColorSequence.new(Color3.fromRGB(105,251,255),Color3.fromRGB(241,240,255))
		trail.Lifetime,trail.FaceCamera,trail.LightEmission=.33,true,.8
		trail.Transparency=NumberSequence.new(.24,1)
		trail.Attachment0,trail.Attachment1,trail.Parent=a,b,a
		task.delay(.55,function() if trail.Parent then trail.Enabled=false end end)
		Debris:AddItem(a,1)
		Debris:AddItem(b,1)
	end
end
