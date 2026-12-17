--!strict
-- Reassign only distant, calm ambient actors. No growth, even when multiple districts are watched.
local Players = game:GetService("Players")
local anchors = require(game.ReplicatedStorage.Shared.WorldAnchors).CityLife
local sites: {[string]:CFrame} = table.clone(anchors)
sites.Friend = anchors.Promenade + Vector3.new(5,0,0)
sites.Walker = CFrame.new(-19,4,363)
sites.Bench = CFrame.new(-64,4,24)
sites.Window = CFrame.new(-37,4,-25)
local roles: {[string]:string} = {Bank="Cop",Medic="Medic"}
local assigned: {[string]:Model} = {}
local function distance(position:Vector3)
	local best=math.huge
	for _,p in Players:GetPlayers() do
		local root=p.Character and p.Character.PrimaryPart
		if root then best=math.min(best,(root.Position-position).Magnitude) end
	end
	return best
end

local function safe(m:Model)
	local mood=m:GetAttribute("Mood")
	return m.Parent and m.PrimaryPart and m:GetAttribute("Zone")=="Street"
		and not m:GetAttribute("IsRagdolled") and not m:GetAttribute("GrabbedByUserId")
		and not m:GetAttribute("CityGreeter") and not m:GetAttribute("IsKnockedOut")
		and not m:GetAttribute("IsGangMember") and not m:GetAttribute("GangId")
		and not m:GetAttribute("IsSwat") and not m:GetAttribute("IsBurning")
		and not m:GetAttribute("IsTrafficDriver") and (mood=="Stroll" or mood=="Idle")
end

local function uniform(m:Model,key:string)
	local color=({Burger="EA513E", Donuts="FC82B9",Pawn="429975", Medic="F1FAFF"})[key]
	if not color then return end
	for _,n in {"UpperTorso","LowerTorso","LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm"} do
		local part=m:FindFirstChild(n)
		if part and part:IsA("BasePart") then part.Color=Color3.fromHex(color) end
	end
end

local function place(spawner:any,key:string)
	local donor:Model?=nil
	local best=48
	for _,m in spawner.GetActiveDummies() do
		if safe(m) and not m:GetAttribute("CityRole") and m:GetAttribute("Archetype")~="Cop" then
			local d=distance(m:GetPivot().Position)
			if d>best then donor,best=m,d end
		end
	end
	if not donor then return end
	spawner.DespawnDummy(donor)
	local m=spawner.SpawnDummy(roles[key] or "Coward",sites[key],"Street")
	if m then
		m:SetAttribute("CityRole",key)
		uniform(m,key)
		assigned[key]=m
	end
end

return function(spawner:any)
	local priority: {[string]:number}={}
	local order: {string}={}
	for key,cf in sites do
		local d=distance(cf.Position)
		if d<105 then
			priority[key]=d-(if assigned[key] then 12 else 0)-(if anchors[key] then 15 else 0)
			table.insert(order,key)
		end
	end
	table.sort(order,function(a,b) return priority[a]<priority[b] end)
	local desired:{[string]:boolean}={}
	for i=1,math.min(6,#order) do desired[order[i]]=true end
	local count=0
	for key,m in assigned do
		if not m.Parent then
			assigned[key]=nil
		elseif not desired[key] and safe(m) and distance(m:GetPivot().Position)>44 then
			assigned[key]=nil
			spawner.DespawnDummy(m)
			spawner.SpawnDummy("Coward",nil,"Street")
		else count+=1 end
	end
	for _,key in order do
		if count>=6 then break end
		if desired[key] and not assigned[key] then
			place(spawner,key)
			if assigned[key] then count+=1 end
		end
	end
end
