--!strict
-- The server owns timers and awards. Render against its clock, never a local tick count.
local player = game.Players.LocalPlayer
local Shared = game.ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.UiTheme)
local Modal = require(script.Parent.ModalManager)
local View = require(script.Parent.Parent.Physics.PresentationView)
local Mix = require(script.Parent.Parent.Audio.AudioMixController)
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local color=Theme.Colors
local times={2,5,10,20,30,60}
local prizes={"+$75","Exotic trial • 45s","+$200 + recipe hint","+$350 + Super Car","Personal breach","+$1,000 + Kingpin"}
local function clock(seconds:number)
	local n=math.max(0,math.ceil(seconds))
	return string.format("%02d:%02d",math.floor(n/60),n%60)
end

local function warning(kind:string,data:any)
	if kind~="BreachWarning" then return end
	local s=Instance.new("Sound")
	s.Name,s.SoundGroup,s.SoundId="BreachSiren",Mix.groups.World,"rbxasset://sounds/electronicpingshort.wav"
	s.Volume,s.PlaybackSpeed,s.Parent=.11,.67,game.SoundService
	s:Play()
	Debris:AddItem(s,2)
	if not View.allowMotion(true) then return end
	local grade=Instance.new("ColorCorrectionEffect")
	grade.Name,grade.Parent="BreachWarningTint",game.Lighting
	Tween:Create(grade,TweenInfo.new(.8),{TintColor=Color3.fromRGB(255,227,211)}):Play()
	local duration=math.clamp(tonumber(data and data.Duration) or 10,2,10)
	task.delay(duration-1,function()
		if grade.Parent then Tween:Create(grade,TweenInfo.new(1),{TintColor=Color3.new(1,1,1)}):Play() end
	end)
	Debris:AddItem(grade,duration+.2)
end

return function(gui:ScreenGui,tasks:TextButton,connections:{RBXScriptConnection})
	local event=Theme.makeLabel(gui,"",13,true,color.AccentGold)
	event.Name,event.TextXAlignment,event.Font="CityEventClock",Enum.TextXAlignment.Center,Enum.Font.GothamBlack
	event.BackgroundTransparency,event.BackgroundColor3=.09,color.PanelBg
	Theme.addCorner(event,10)
	Theme.addStroke(event,color.AccentGold,1.5,.15)
	local dot=Theme.makePanel(tasks,UDim2.fromOffset(13,13),UDim2.new(1,-10,0,-3),color.CashGreen,0,8)
	dot.Name,dot.Visible="GiftReady",false
	Theme.addStroke(dot,color.PillBg,2,0)
	local claim=Theme.makeButton(gui,"",color.PanelLight,UDim2.fromOffset(243,44),13,10)
	claim.Name,claim.Visible,claim.TextWrapped="ClaimSessionGift",false,true
	claim.AnchorPoint,claim.Position=Vector2.new(1,0),UDim2.new(1,-126,0,10)
	local border=claim:FindFirstChildOfClass("UIStroke")
	local fill=Theme.makePanel(claim,UDim2.new(),UDim2.new(0,8,1,-5),color.CashGreen,0,2)
	fill.Name="GiftProgress"
	local chain=Theme.makeLabel(gui,"",18,true,color.AccentGold)
	chain.Name,chain.Font,chain.Visible="ChainRecap",Enum.Font.GothamBlack,false
	chain.AnchorPoint,chain.TextXAlignment=Vector2.new(.5,0),Enum.TextXAlignment.Center
	chain.BackgroundTransparency,chain.TextScaled,chain.TextWrapped=1,true,false
	chain.TextStrokeColor3,chain.TextStrokeTransparency=color.PanelBg,.08
	chain.ZIndex=12
	local limit=Instance.new("UITextSizeConstraint")
	limit.MaxTextSize,limit.MinTextSize,limit.Parent=22,10,chain
	local scale=Instance.new("UIScale")
	scale.Parent=chain
	local previous,previousWidth="",0
	local motion: {Tween} = {}
	local function floatRecap(text:string,compact:boolean,width:number)
		if text==previous and width==previousWidth then return end
		previous,previousWidth=text,width
		for _,animation in motion do animation:Cancel() end
		table.clear(motion)
		chain.Visible=text~=""
		if not chain.Visible then return end
		local animate=View.allowMotion(true)
		local narrow=compact and width<900
		local center=if narrow then .405 else .5
		local top=if compact then (if narrow then 48 else 3) else 49
		chain.Size=UDim2.fromOffset(math.min(width*(if narrow then .36 else .48),if compact and width>=900 then width-520 else 460),if compact then 22 else 28)
		chain.Text,chain.TextTransparency,chain.TextStrokeTransparency=text,0,.08
		chain.Position=UDim2.new(center,0,0,top+(if animate then (if compact then 19 else 38) else 0))
		scale.Scale=if animate then .76 else 1
		if animate then
			table.insert(motion,Tween:Create(scale,TweenInfo.new(.2,Enum.EasingStyle.Back),{Scale=1}))
			table.insert(motion,Tween:Create(chain,TweenInfo.new(1.42,Enum.EasingStyle.Quad),{Position=UDim2.new(center,0,0,top)}))
		end
		table.insert(motion,Tween:Create(chain,TweenInfo.new(.4,Enum.EasingStyle.Quad,Enum.EasingDirection.In,0,false,.99),{TextTransparency=1,TextStrokeTransparency=1}))
		for _,animation in motion do animation:Play() end
	end
	local renderRecap = require(script.Parent.StuntRecapHud)(gui, connections)
	local ready=false
	local nextClick=0
	table.insert(connections,claim.Activated:Connect(function()
		if not ready or os.clock()<nextClick then return end
		nextClick=os.clock()+1
		Remotes.get(Remotes.Names.ClaimSessionGift):FireServer()
	end))
	table.insert(connections,Remotes.get(Remotes.Names.BreachFxEvent).OnClientEvent:Connect(warning))
	local function render()
		if not gui.Parent then return end
		local now=workspace:GetServerTimeNow()
		local size=gui.AbsoluteSize
		local compact=size.Y<480 or size.X<840
		local state=Modal.GetActiveId()
		local open=state=="Tasks"
		local hum=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local driving=hum and hum.SeatPart~=nil
		local deadline=workspace:GetAttribute("NextBreachAt") or 0
		local bounty=(player:GetAttribute("BountyUntil") or 0)-now
		local recap=player:GetAttribute("ChainRecap") or ""
		local urgency=deadline>0 and deadline-now<=10
		event.Visible=not state and not (compact and driving) and (deadline>now or bounty>0)
		event.Size=UDim2.fromOffset(if compact then 94 else 152,if compact then 30 else 34)
		event.AnchorPoint=Vector2.new(if compact then 0 else .5,0)
		event.Position=if compact then UDim2.fromOffset(149,14) else UDim2.new(.5,0,0,12)
		event.TextSize=if compact then 11 else 14
		event.TextColor3=if urgency or bounty>0 then Color3.fromRGB(255,141,112) else color.AccentGold
		event.Text=if bounty>0 and not urgency then "⚑ "..clock(bounty).." $250" else "⚡ EVENT "..clock(deadline-now)
		floatRecap(if state then "" else recap,compact,size.X)
		renderRecap(state ~= nil, compact, driving, size, (not state) and recap ~= "", event.Visible)
		local index=player:GetAttribute("GiftIndex") or 1
		local start=player:GetAttribute("SessionStarted")
		local goal=times[index]
		local elapsed=if start then now-start else 0
		local remaining=if goal then goal*60-elapsed else 0
		ready=start~=nil and goal~=nil and remaining<=0
		claim.Visible=open and start~=nil
		dot.Visible=ready and not open
		if not open then return end
		local previous=(times[index-1] or 0)*60
		local ratio=if goal then math.clamp((elapsed-previous)/(goal*60-previous),0,1) else 1
		fill.Size=UDim2.new(ratio,-16*ratio,0,3)
		claim.BackgroundColor3=if ready then color.CashGreen else color.PanelLight
		claim.TextColor3=if ready then color.PanelBg else color.TextMain
		claim.Selectable,claim.AutoButtonColor=ready,ready
		claim.Size=UDim2.fromOffset(math.min(243,size.X-275),44)
		if border then border.Color,border.Transparency=color.CashGreen,.2 end
		claim.Text=if not goal then (if player:GetAttribute("Kingpin") then "★ KINGPIN • All gifts claimed" else "All gifts claimed")
			elseif ready then "CLAIM "..times[index].."m GIFT\n"..prizes[index]
			else "GIFT "..index.."/6   •   "..clock(remaining).."\n"..prizes[index]
	end
	table.insert(connections,player:GetAttributeChangedSignal("ChainRecap"):Connect(render))
	table.insert(connections,player:GetAttributeChangedSignal("StuntRecapToken"):Connect(render))
	table.insert(connections,player:GetAttributeChangedSignal("StuntRematchId"):Connect(render))
	table.insert(connections,player:GetAttributeChangedSignal("StuntRematchLabel"):Connect(render))
	table.insert(connections,player:GetAttributeChangedSignal("GiftIndex"):Connect(render))
	task.spawn(function()
		while gui.Parent do render();task.wait(.25) end
	end)
	return render
end
