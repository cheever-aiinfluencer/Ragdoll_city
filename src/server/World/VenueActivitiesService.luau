--!strict
local Server=script.Parent.Parent
local Players=game:GetService("Players")
local Remotes=require(game.ReplicatedStorage.Shared.Remotes)
local Clipboard=require(Server.Combat.StuntClipboard)
local SkyRunTimer = require(script.Parent.SkyRunTimer)
local Profile=require(Server.Data.ProfileService)
local Debris=game:GetService("Debris")
local Activities={}
local function pay(p:Player,n:number,reason:string)
	if not Profile.GetProfile(p) then return end
	Profile.AddCash(p,n)
	Clipboard.AwardCash(p,n,reason,true)
end
local function part(parent:Instance,name:string,pos:Vector3,size:Vector3,color:Color3)
	local a=Instance.new("Part")
	a.Name,a.Size,a.Position,a.Color=name,size,pos,color
	a.Anchored,a.CanCollide,a.CastShadow=true,false,false
	a.Material,a.Parent=Enum.Material.Neon,parent
	return a
end
local function sound(root:BasePart,file:string)
	local s=Instance.new("Sound")
	s.SoundId,s.Volume,s.RollOffMaxDistance="rbxasset://sounds/"..file,.45,52
	s.Parent=root
	s:Play()
	Debris:AddItem(s,2)
end
local serviced = setmetatable({}, {__mode="k"})
local function spray(p:Player,car:Model,seat:VehicleSeat)
	if serviced[car] then return end
	if p:GetAttribute("ServiceUntil") and p:GetAttribute("ServiceUntil")>os.clock() then return end
	p:SetAttribute("ServiceUntil",os.clock()+2)
	local mist=Instance.new("ParticleEmitter")
	mist.Color=ColorSequence.new(Color3.fromRGB(58,231,255))
	mist.Lifetime,mist.Rate,mist.Speed=NumberRange.new(.4),45,NumberRange.new(5,13)
	mist.SpreadAngle,mist.Parent=Vector2.new(140,140),seat
	Debris:AddItem(mist,1.5)
	sound(seat,"action_get_up.mp3")
	task.delay(1.5,function()
		if not car.Parent or not seat.Occupant or seat.Occupant.Parent~=p.Character or (seat.Position-Vector3.new(82,3,-46)).Magnitude>11 then return end
		if require(Server.Vehicles.VehicleServiceBay).apply(p,car) then
			serviced[car]=true
			p:SetAttribute("ServiceUntil",os.clock()+45)
			Remotes.get(Remotes.Names.ToastEvent):FireClient(p,"Fresh paint • Nitro for 20s","Reward")
		end
	end)
end
local lastPad = setmetatable({}, {__mode="k"})
local function ring(folder:Folder,x:number,height:number,color:Color3)
	local center=Vector3.new(x,height,395)
	for i=1,16 do
		local cf=CFrame.new(center)*CFrame.Angles(0,i*math.pi/8,0)*CFrame.new(0,0,5)
		local bit=part(folder,"SkyRing",cf.Position,Vector3.new(1.93,.23,.32),color)
		bit.CFrame=cf
		bit.CanQuery=false
	end
	local sensor=part(folder,"Hoop",center,Vector3.new(9,2,9),color)
	sensor.Transparency,sensor.CanQuery=1,false
	sensor.Touched:Connect(function(hit)
		local m=hit:FindFirstAncestorOfClass("Model")
		if not m or math.abs(hit.AssemblyLinearVelocity.Y)<9 or (hit.Position-center).Magnitude>6 then return end
		local p=Players:GetPlayerFromCharacter(m)
		-- Practice can continue during the existing 15s cash cooldown.
		if p then SkyRunTimer.cross(p, x, workspace:GetServerTimeNow()) end
		if not p and m:GetAttribute("IsDummy") and (m:GetAttribute("ThrownAt") or 0)+5>os.clock() then
			p=Players:GetPlayerByUserId(m:GetAttribute("ThrowOwner") or 0)
		end
		if not p then return end
		local key="Hoop"..math.abs(x)
		if lastPad[p]==x or (p:GetAttribute(key) or 0)>os.clock() then return end
		lastPad[p]=x
		p:SetAttribute(key,os.clock()+15)
		sound(sensor,"electronicpingshort.wav")
		pay(p,35,"Sky ring!")
		Clipboard.RecordEvent(p,"AirParkLaunch",{
			Pos=center,
			RewardCash=35,
			Label="SKY RING!",
			RetryCF=CFrame.new(x,4.5,381)*CFrame.Angles(0,math.pi,0),
		})
		require(Server.AI.CityLife).react("Jump",center,p)
	end)
end
local function bag(folder:Folder)
	local mount=part(folder,"PowerMeter",Vector3.new(81,10,46),Vector3.new(7,2,1),Color3.fromRGB(19,23,40))
	mount.Material=Enum.Material.Metal
	local target=part(folder,"HeavyBag",Vector3.new(81,5,46),Vector3.new(6,2.6,2.6),Color3.fromRGB(227,46,72))
	target.Shape,target.Material,target.Anchored=Enum.PartType.Cylinder,Enum.Material.Fabric,false
	target.CFrame*=CFrame.Angles(0,0,math.pi/2)
	local a,b=Instance.new("Attachment"),Instance.new("Attachment")
	a.Parent,b.Parent=mount,target
	b.Position,b.Axis,b.SecondaryAxis=Vector3.new(5,0,0),Vector3.new(0,-1,0),Vector3.xAxis
	local hinge=Instance.new("HingeConstraint")
	hinge.Attachment0,hinge.Attachment1,hinge.LimitsEnabled=a,b,true
	hinge.LowerAngle,hinge.UpperAngle,hinge.Parent=-65,65,target
	require(Server.World.WorldPartUtil).AddSign(mount,"PUNCH • POWER",Enum.NormalId.Front,mount.Color,Color3.fromRGB(255,212,55),0,2)
end
function Activities.hit(p:Player,target:BasePart,dir:Vector3,force:number)
	local power=math.floor(force*(.6+math.abs(dir.Z)*.4)*20)
	local record=power>(p:GetAttribute("BestPunch") or 0)
	if record then p:SetAttribute("BestPunch",power) end
	target:ApplyImpulse(dir*target.AssemblyMass*force)
	local meter=target.Parent:FindFirstChild("PowerMeter")
	local text=meter and meter:FindFirstChildWhichIsA("TextLabel",true)
	if text then text.Text=(if record then "BEST!  " else "")..power.." FORCE" end
	sound(target,"action_jump_land.mp3")
	if (p:GetAttribute("LastBagXpAt") or 0)+0.9<=os.clock() then
		p:SetAttribute("LastBagXpAt",os.clock())
		require(Server.Combat.FighterMovesService).AwardXp(p,10,"GymTraining")
	end
	if (p:GetAttribute("HeavyUntil") or 0)<=os.clock() then
		p:SetAttribute("HeavyUntil",os.clock()+60)
		pay(p,50,"Heavy Hands • 60s")
	end
end
function Activities.init()
	local f=Instance.new("Folder")
	f.Name,f.Parent="VenueGames",workspace
	bag(f)
	ring(f,-82,11,Color3.fromRGB(49,246,202))
	ring(f,-62,20,Color3.fromRGB(255,206,52))
	ring(f,-42,15,Color3.fromRGB(255,76,128))
	task.spawn(function()
		while f.Parent do
			for car in serviced do
				if not car.Parent or (car:GetPivot().Position-Vector3.new(82,3,-46)).Magnitude>16 then serviced[car]=nil end
			end
			for _,p in Players:GetPlayers() do
				if p:GetAttribute("SkyStart") then SkyRunTimer.check(p, workspace:GetServerTimeNow()) end
				local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				local pad=lastPad[p]
				if pad then
					local root=p.Character and p.Character.PrimaryPart
					if not root or math.abs(root.Position.X-pad)>8 or math.abs(root.Position.Z-395)>9 then lastPad[p]=nil end
				end
				local seat=h and h.SeatPart
				if seat and seat:IsA("VehicleSeat") and (seat.Position-Vector3.new(82,3,-46)).Magnitude<10 then
					local car=seat:FindFirstAncestorOfClass("Model")
					if car and car:GetAttribute("VehicleId") then spray(p,car,seat) end
				end
			end
			task.wait(.25)
		end
	end)
end
return Activities
