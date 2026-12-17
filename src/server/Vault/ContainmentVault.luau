--!strict
local Remotes=require(game.ReplicatedStorage.Shared.Remotes)
local Catalog=require(game.ReplicatedStorage.Shared.AlchemyCatalog)
local Effects=require(script.Parent.Parent.Alchemy.MutationEffectsRunner)
local build=require(script.Parent.VaultShell)
local Vault={}
local function toast(p:Player,text:string)
	Remotes.get(Remotes.Names.ToastEvent):FireClient(p,text,"Info")
end
local function near(p:Player,prompt:ProximityPrompt):BasePart?
	local char=p.Character
	local hum=char and char:FindFirstChildOfClass("Humanoid")
	local root=char and char.PrimaryPart
	local pad=prompt.Parent :: BasePart
	if not hum or hum.Health<=0 or hum.Sit or not root or root.Anchored then return nil end
	return if (root.Position-pad.Position).Magnitude<=prompt.MaxActivationDistance+1 then root else nil
end
local function move(root:BasePart,cf:CFrame)
	root.AssemblyLinearVelocity,root.AssemblyAngularVelocity=Vector3.zero,Vector3.zero
	root.CFrame=cf
end
function Vault.Init(spawner:any,profiles:any)
	if workspace:FindFirstChild("ContainmentVault") then return end
	local entry,launch,back,center=build()
	local apex:Model?=nil
	local occupants:{[Player]:Model}={}
	local returnPoint=CFrame.lookAt(Vector3.new(0,14,-79),Vector3.new(0,14,-72))
	local last=0
	local function summon()
		if apex and apex.Parent then return end
		local dummy=spawner.SpawnDummy("Hothead",CFrame.new(center+Vector3.new(0,4,-7))*CFrame.Angles(0,math.pi,0),"Lab")
		if not dummy then return end
		apex=dummy
		dummy:SetAttribute("VaultApex",true)
		local recipe=Catalog.ResolveRecipe({"Aggressive","Fire","Giant"})
		if recipe then Effects.ApplyMutation(dummy,recipe,nil) end
	end
	entry.Triggered:Connect(function(p)
		local root=near(p,entry)
		if not root or not p.Character then return end
		local profile=profiles.GetProfile(p)
		if not profile then toast(p,"Waiting for your Codex.");return end
		local count=0
		for _,recipe in Catalog.Recipes do
			if profile.DiscoveredMutations[recipe.Id] then count+=1 end
		end
		if count<8 then toast(p,string.format("Vault locked • %d/8 mutations discovered",count));return end
		occupants[p]=p.Character
		move(root,CFrame.new(center+Vector3.new(0,4,20)))
		summon()
		toast(p,"Vault unlocked • Activate the center plate!")
	end)
	back.Triggered:Connect(function(p)
		local root=near(p,back)
		if root then occupants[p]=nil;move(root,returnPoint) end
	end)
	launch.Triggered:Connect(function(p)
		local root=near(p,launch)
		if not root or occupants[p]~=p.Character or os.clock()-last<3 or workspace.Gravity<1 then return end
		last=os.clock()
		summon()
		local targets={root}
		if apex and apex.PrimaryPart and not apex:GetAttribute("GrabbedByUserId") then
			table.insert(targets,apex.PrimaryPart)
		end
		for _,part in targets do
			if part.Anchored or (part.Position-center).Magnitude>18 then continue end
			local att=Instance.new("Attachment")
			att.Parent=part
			local gravity=Instance.new("VectorForce")
			gravity.Attachment0,gravity.ApplyAtCenterOfMass=att,true
			gravity.RelativeTo=Enum.ActuatorRelativeTo.World
			gravity.Force=-Vector3.yAxis*workspace.Gravity*part.AssemblyMass
			gravity.Parent=att
			game:GetService("Debris"):AddItem(att,math.min(2.5,2*math.sqrt(32/workspace.Gravity)))
			part.AssemblyLinearVelocity=Vector3.yAxis*math.sqrt(128*workspace.Gravity)
		end
	end)
	task.spawn(function()
		while entry.Parent do
			task.wait(1)
			for p,ch in occupants do
				if not p.Parent or p.Character~=ch or not ch.Parent or (ch:GetPivot().Position-center).Magnitude>75 then
					occupants[p]=nil
				end
			end
			if apex and apex.Parent and not next(occupants) then
				spawner.DespawnDummy(apex)
				apex=nil
			end
		end
	end)
end
return Vault
