--!strict
local v,cf=Vector3.new,CFrame.new
local graphite,steel,mint,warning=Color3.fromHex("182137"),Color3.fromHex("445674"),Color3.fromHex("47FFE3"),Color3.fromHex("FFB033")
local function panel(parent:Instance,name:string,size:Vector3,pos:Vector3,color:Color3,neon:boolean?)
	local p=Instance.new("Part")
	p.Name,p.Size,p.CFrame,p.Color=name,size,cf(pos),color
	p.Anchored,p.CanCollide,p.CastShadow=true,not neon,not neon
	p.Material=if neon then Enum.Material.Neon else Enum.Material.Metal
	p.Parent=parent
	return p
end
local function sign(part:Part,text:string,tint:Color3)
	local gui=Instance.new("SurfaceGui")
	gui.Face,gui.CanvasSize,gui.LightInfluence=Enum.NormalId.Back,Vector2.new(1024,180),0
	local label=Instance.new("TextLabel")
	label.Size,label.BackgroundTransparency,label.TextScaled=UDim2.fromScale(.95,.85),1,true
	label.Position,label.Font=UDim2.fromScale(.025,.075),Enum.Font.GothamBlack
	label.Text,label.TextColor3,label.Parent=text,tint,gui
	gui.Parent=part
end
local function prompt(part:Part,key:string,title:string,action:string,range:number)
	local p=Instance.new("ProximityPrompt")
	p.Name,p.ObjectText,p.ActionText=key,title,action
	p.MaxActivationDistance,p.HoldDuration,p.RequiresLineOfSight=range,.42,false
	p.Parent=part
	return p
end
return function()
	local vault=Instance.new("Folder")
	vault.Name="ContainmentVault"
	local door=panel(vault,"Bulkhead",v(14,10,.55),v(0,15.6,-83.6),graphite)
	for _,side in {-1,1} do
		panel(vault,"Leaf",v(6,9,.4),v(side*3.15,15.6,-83.15),steel)
		panel(vault,"LockStrip",v(.25,8,.2),v(side*.45,15.6,-82.8),warning,true)
		for i=0,5 do
			panel(vault,"Lock",v(1.5,.55,.45),v(side*5.5,12.4+i*1.25,-82.8),graphite)
		end
	end
	local title=panel(vault,"Sign",v(18,3,.75),v(0,21.5,-83.4),graphite)
	sign(title,"CONTAINMENT VAULT ???\nUNLOCKS AT 8 MUTATIONS",warning)
	local entry=prompt(door,"UnlockVault","Containment Vault","Scan Codex",6)
	local center=v(0,-130,-80)
	panel(vault,"Floor",v(56,1,60),center-v(0,.5,0),graphite)
	panel(vault,"Roof",v(56,1,60),center+v(0,52,0),graphite)
	for _,s in {-1,1} do
		panel(vault,"LongWall",v(1,52,60),center+v(s*28,26,0),steel)
		panel(vault,"ShortWall",v(56,52,1),center+v(0,26,s*30),steel)
		for i=-2,2 do
			panel(vault,"Reinforcement",v(2,52,2),center+v(s*27,26,i*12),graphite)
			panel(vault,"Guide",v(.3,48,.7),center+v(s*25.8,26,i*12),mint,true)
		end
		local strip=panel(vault,"Bar",v(1,.5,36),center+v(s*11,18,0),mint,true)
		local lamp=Instance.new("PointLight")
		lamp.Range,lamp.Brightness,lamp.Color,lamp.Parent=39,1.35,Color3.fromHex("C9ECFF"),strip
	end
	sign(panel(vault,"Legend",v(44,7,1),center+v(0,14,-29),graphite),"APEX TEST CHAMBER\nHYPERGRAVITY   /   02 G",mint)
	local pad=panel(vault,"GravityPlate",v(14,.6,14),center+v(0,.3,0),steel)
	for _,s in {-1,1} do
		panel(vault,"Threshold",v(14,.2,.8),center+v(0,.72,s*6.6),warning,true)
	end
	local launch=prompt(pad,"FireVault","Gravity plate","Launch test",9)
	local exit=panel(vault,"Return",v(8,8,1),center+v(0,4,28),graphite)
	local back=prompt(exit,"ExitVault","Bio-Lab","Return to lab",10)
	local board=panel(vault,"ExitSign",v(12,2,.7),center+v(0,9,28),graphite)
	sign(board,"EXIT   /   BIO-LAB",mint)
	local gui=board:FindFirstChildOfClass("SurfaceGui")
	if gui then gui.Face=Enum.NormalId.Front end
	vault.Parent=workspace
	return entry,launch,back,center
end
