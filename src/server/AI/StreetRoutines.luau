--!strict
local v=Vector3.new
local navigation=require(script.Parent.NpcNavigation)
local Routines={}
local nextAt:{[Model]:number}=setmetatable({},{__mode="k"}) :: any
function Routines.step(m:Model,root:BasePart,hum:Humanoid,now:number,key:string,face:any,speak:any,gesture:any):boolean
	local pos=root.Position
	local ready=now>=(nextAt[m] or 0)
	if key=="AirPark" then
		local mat=v(-82,5,395)
		if math.abs(pos.X-mat.X)>3 or math.abs(pos.Z-mat.Z)>3 then
			navigation.MoveTo(m,hum,mat,now)
		elseif ready and pos.Y<6.5 and math.abs(root.AssemblyLinearVelocity.Y)<1 then
			nextAt[m]=now+2.8
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			root.AssemblyLinearVelocity=v(0,math.sqrt(20*workspace.Gravity),0)
		end
	elseif key=="Friend" or key=="Promenade" then
		local friend=key=="Friend"
		local at=v(if friend then 21 else 16,4,363)
		if (pos-at).Magnitude>2 then navigation.MoveTo(m,hum,at,now) else
			hum:Move(Vector3.zero)
			face(root,at+v(if friend then -5 else 5,0,0))
			if ready then
				nextAt[m]=now+18
				if friend then
					task.delay(2.8,function()
						if m.Parent and not m:GetAttribute("IsRagdolled") and not m:GetAttribute("GrabbedByUserId")
							and not m:GetAttribute("IsFrozen") and (m:GetAttribute("Mood")=="Idle" or m:GetAttribute("Mood")=="Stroll") then
							gesture(m,false)
							speak(m,"Bystander",{"He landed in the fountain!","I told him to take the bus."})
						end
					end)
				else
					gesture(m,false)
					speak(m,"Bystander",{"Did you see that guy fly?","Where'd the stunt driver go?"})
				end
			end
		end
	elseif key=="Walker" then
		if ready then
			nextAt[m]=now+8
			m:SetAttribute("StreetWalkGoal",v(math.random(-74,-12),4,363))
		end
		local goal=m:GetAttribute("StreetWalkGoal")
		if typeof(goal)=="Vector3" then navigation.MoveTo(m,hum,goal,now) end
	elseif key=="Bench" then
		if ready then
			local at=v(-64,4,26.6)
			if (pos-at).Magnitude>2.8 then navigation.MoveTo(m,hum,at,now) else
				face(root,v(-64,3,0))
				hum.Sit=true
				nextAt[m]=now+11
				task.delay(5,function()
					if hum.Parent and not m:GetAttribute("IsRagdolled") then hum.Sit=false end
				end)
			end
		end
	elseif key=="Window" then
		local at=v(if math.floor(now/12)%2==0 then -37 else -58,4,-26)
		if (pos-at).Magnitude>2 then navigation.MoveTo(m,hum,at,now) else
			hum:Move(Vector3.zero)
			face(root,at-v(0,0,10))
			if ready then
				nextAt[m]=now+30
				speak(m,"Bystander",{"Is that a triple cheeseburger?","Smells good in there."})
			end
		end
	else return false end
	return true
end
return Routines
