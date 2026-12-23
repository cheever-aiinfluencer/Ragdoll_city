--!strict
local Players=game:GetService("Players")
local Tween=game:GetService("TweenService")
local anchors=require(game.ReplicatedStorage.Shared.WorldAnchors).CityLife
local populate=require(script.Parent.CityPopulation)
local routines=require(script.Parent.StreetRoutines)
local navigation=require(script.Parent.NpcNavigation)
local Life={}
local deps:any=nil
local chase:any=nil
local nextPopulation=0
local nextCrowd=0
local nextCelebrate=0
local greetings:{[string]:{string}}={
	Burger={"Welcome in! Extra fries?","We do burgers. Please park outside."},
	Donuts={"Fresh batch! Want a sample?","Glazed or chocolate today?"},
	Pawn={"What'd you bring me?","I buy tools, not trouble."},
	Medic={"You look a little bent. Need a hand?","First aid, right here."},
	Bank={"Morning. Keep the vault clear.","Here to make a deposit?"},
}
local lines:{[string]:{string}}={
	Jump={"Did you see that landing?","That car just flew!","Do it again!"},
	Stunt={"Cleanest stunt all day!","Now THAT was sick!","Crowd's going wild!","Give it another run!"},
	Coop={"Double stunt! Do it again!","What a team move!","Crowd loves a co-op rematch!"},
	Explosion={"Whoa, get back!","There goes the neighborhood!"},
	Brawl={"Hey, break it up!","Somebody call a ref!","Worldstar!"},
	Honk={"Hey! I'm walking here!","Okay, okay! I'm moving!"},
}
local holds:{[Model]:{untilTime:number,point:Vector3}}=setmetatable({},{__mode="k"}) :: any
local cooldown:{[Model]:number}=setmetatable({},{__mode="k"}) :: any
local function pose(m:Model,both:boolean)
	local duration=if both then 3 else .7
	local pairsList = if both
		then { { "Left Shoulder", "LeftShoulder", false }, { "Right Shoulder", "RightShoulder", true } }
		else { { "Right Shoulder", "RightShoulder", true } }
	for _,entry in pairsList do
		local r6Name, r15Name, isRight = entry[1], entry[2], entry[3]
		local joint=m:FindFirstChild(r6Name,true)
		local isR6 = joint ~= nil and joint:IsA("Motor6D")
		if not isR6 then
			joint=m:FindFirstChild(r15Name,true)
		end
		if not joint or not joint:IsA("Motor6D") or joint:GetAttribute("Gesturing") then continue end
		local base=joint.C0
		joint:SetAttribute("Gesturing",true)
		local goal = if isR6
			then base*CFrame.Angles(0,0,if isRight then 2.35 else -2.35)
			else base*CFrame.Angles(2.35,0,(if isRight then 1 else -1)*.43)
		Tween:Create(joint,TweenInfo.new(.18),{C0=goal}):Play()
		task.delay(duration,function()
			if joint.Parent then
				Tween:Create(joint,TweenInfo.new(.2),{C0=base}):Play()
				task.delay(.22,function() if joint.Parent then joint:SetAttribute("Gesturing",nil) end end)
			end
		end)
	end
end
local function speak(m:Model,category:string,pool:{string})
	if m.Parent then deps.OnBark(m,category,pool[math.random(#pool)]) end
end
local function free(m:Model)
	return m.Parent and m.PrimaryPart and not m:GetAttribute("GrabbedByUserId") and not m:GetAttribute("IsKnockedOut")
		and not m:GetAttribute("IsRagdolled") and not m:GetAttribute("CityGreeter")
end
function Life.react(kind:string,position:Vector3,player:Player?)
	if not deps then return end
	local now=os.clock()
	local crowd=lines[kind]
	if crowd and now<nextCrowd then return end
	local nearest:Model?=nil
	local best=if crowd then 45 else 30
	for _,m in deps.DummySpawner.GetActiveDummies() do
		if not free(m) or m:GetAttribute("Zone")~="Street" then continue end
		local role=m:GetAttribute("CityRole")
		local d=(m:GetPivot().Position-position).Magnitude
		local match=if kind=="Robbery" then role~="Medic" and greetings[role]~=nil
			elseif kind=="Aid" then role=="Medic"
			else crowd and not greetings[role] and m:GetAttribute("Archetype")~="Cop"
				and not m:GetAttribute("IsGangMember") and (m:GetAttribute("Mood")=="Stroll" or m:GetAttribute("Mood")=="Idle")
		if match and d<best then best,nearest=d,m end
	end
	if not nearest then return end
	local m=nearest
	local role=m:GetAttribute("CityRole")
	local point=if player and player.Character then player.Character:GetPivot().Position else position
	holds[m]={untilTime=now+(if kind=="Robbery" then 4 else 2),point=point}
	cooldown[m]=now+9
	if crowd then
		nextCrowd=now+2
		pose(m,false)
		speak(m,"Witness",crowd)
	elseif kind=="Aid" then
		pose(m,false)
		speak(m,"Medic",{"Good as new!","All patched up. Take care!"})
	elseif role=="Bank" then
		speak(m,"Cop",{"Step away from the vault!","Security! Stop right there!"})
		if player and player.Character then chase(m,player.Character) end
	else
		pose(m,true)
		speak(m,"Robbery",{"Take it! Please, just go!","Help! Call the police!"})
	end
end

function Life.celebrate(position:Vector3,player:Player?,intensity:number?):number
	if not deps or not deps.DummySpawner then return 0 end
	local now=os.clock()
	if now<nextCelebrate then return 0 end
	local level=math.clamp(math.floor(intensity or 1),1,3)
	local maxCount=math.clamp(level+1,2,4)
	local candidates:{{m:Model,d:number}}={}
	for _,m in deps.DummySpawner.GetActiveDummies() do
		if not free(m) or m:GetAttribute("Zone")~="Street" then continue end
		if now<(cooldown[m] or 0) then continue end
		local role=m:GetAttribute("CityRole")
		if greetings[role]~=nil or m:GetAttribute("Archetype")=="Cop" or m:GetAttribute("IsGangMember") then continue end
		local mood=m:GetAttribute("Mood")
		if mood~="Stroll" and mood~="Idle" then continue end
		local d=(m:GetPivot().Position-position).Magnitude
		if d<=52 then table.insert(candidates,{m=m,d=d}) end
	end
	if #candidates==0 then return 0 end
	table.sort(candidates,function(a,b) return a.d<b.d end)
	nextCelebrate=now+3.5
	nextCrowd=math.max(nextCrowd,now+2.5)
	local point=if player and player.Character then player.Character:GetPivot().Position else position
	local count=math.min(#candidates,maxCount)
	for i=1,count do
		local m=candidates[i].m
		holds[m]={untilTime=now+2.4,point=point}
		cooldown[m]=now+10
		pose(m,level>=2)
		if level>=2 then
			local hum=m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health>0 and not hum.Sit and hum.FloorMaterial~=Enum.Material.Air then
				hum.Jump=true
			end
		end
	end
	local pool=if level>=3 then lines.Coop else lines.Stunt
	speak(candidates[1].m,"Witness",pool)
	return count
end

function Life.init(services:any,trigger:any)
	deps,chase=services,trigger
end
function Life.update(now:number)
	if now<nextPopulation or not deps or not deps.DummySpawner then return end
	nextPopulation=now+2
	populate(deps.DummySpawner)
end
function Life.step(m:Model,root:BasePart,hum:Humanoid,now:number,face:(BasePart,Vector3?)->()):boolean
	local hold=holds[m]
	if hold and now<hold.untilTime then
		hum:Move(Vector3.zero)
		face(root,hold.point)
		return true
	end
	local role=m:GetAttribute("CityRole")
	if not role then return false end
	local home=anchors[role]
	if not greetings[role] then return routines.step(m,root,hum,now,role,face,speak,pose) end
	if (root.Position-home.Position).Magnitude>2.3 then navigation.MoveTo(m,hum,home.Position,now); return true end
	hum:Move(Vector3.zero)
	local point=home.Position+home.LookVector*8
	local best=18
	for _,p in Players:GetPlayers() do
		local rp=p.Character and p.Character.PrimaryPart
		if rp then
			local d=(rp.Position-root.Position).Magnitude
			if d<best then best,point=d,rp.Position end
		end
	end
	face(root,point)
	if best<18 and now>(cooldown[m] or 0) then
		cooldown[m]=now+27
		pose(m,false)
		speak(m,if role=="Medic" then "Medic" elseif role=="Bank" then "Cop" else "Bystander",greetings[role])
	end
	return true
end
return Life
