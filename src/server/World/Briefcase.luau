--!strict
local server=script.Parent.Parent
local Debris=game:GetService("Debris")
local active:{Part}={}
local function handle(p:Player,box:Part)
	local c=p.Character
	local root=c and c.PrimaryPart
	if not root or not box.Parent or (root.Position-box.Position).Magnitude>10 then return end
	local joint=box:FindFirstChild("Grip")
	if joint then
		if not joint:IsA("WeldConstraint") or joint.Part0~=root then return end
		joint:Destroy()
		box.Massless,box.CanCollide=false,true
		box:SetNetworkOwner(nil)
		box.AssemblyLinearVelocity=root.CFrame.LookVector*21+Vector3.yAxis*6
		box.ProximityPrompt.ActionText="Carry gold"
		return
	end
	box.Anchored,box.CanCollide,box.Massless=false,false,true
	box.CFrame=root.CFrame*CFrame.new(1.45,0,-1)
	local weld=Instance.new("WeldConstraint")
	weld.Name,weld.Part0,weld.Part1,weld.Parent="Grip",root,box,box
	box.ProximityPrompt.ActionText="Toss • Pawn & Loans"
	box:SetAttribute("Carrier",p.UserId)
end
return function(pos:Vector3)
	if #active>=4 then return end
	local box=Instance.new("Part")
	box.Name,box.Size,box.Position="GoldBriefcase",Vector3.new(2.4,1.7,.75),pos+Vector3.yAxis*2
	box.Color,box.Material,box.CastShadow=Color3.fromRGB(255,180,23),Enum.Material.Metal,false
	local grip=Instance.new("Part")
	grip.Size,grip.CFrame,grip.CanCollide=Vector3.new(.95,.32,.45),box.CFrame*CFrame.new(0,.95,0),false
	grip.Color,grip.Massless,grip.CastShadow,grip.Parent=Color3.fromRGB(39,31,20),true,false,box
	local weld=Instance.new("WeldConstraint")
	weld.Part0,weld.Part1,weld.Parent=box,grip,grip
	local prompt=Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode,prompt.ActionText,prompt.ObjectText=Enum.KeyCode.J,"Carry gold","Pawn & Loans • $180"
	prompt.RequiresLineOfSight,prompt.Parent=false,box
	prompt.Triggered:Connect(function(p) handle(p,box) end)
	table.insert(active,box)
	box.Destroying:Once(function() local i=table.find(active,box) if i then table.remove(active,i) end end)
	box.Parent=workspace
	box:SetNetworkOwner(nil)
	Debris:AddItem(box,60)
	task.spawn(function()
		while box.Parent do
			local id=box:GetAttribute("Carrier")
			local p=id and game.Players:GetPlayerByUserId(id)
			local root=p and p.Character and p.Character.PrimaryPart
			local point=Vector3.new(40,4,47)
			if root and (root.Position-point).Magnitude<10 and (box.Position-point).Magnitude<4.8 then
				box:Destroy()
				require(server.Data.ProfileService).AddCash(p,180)
				require(server.Combat.StuntClipboard).AwardCash(p,180,"Gold fenced!",true)
				break
			end
			if id and box:FindFirstChild("Grip") and not root then box:Destroy() break end
			task.wait(.1)
		end
	end)
end
