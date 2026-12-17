--!strict
local v=Vector3.new
local Routines={}
local nextAt:{[Model]:number}=setmetatable({},{__mode="k"}) :: any
local patient:Model?=nil
local deadline=0
local function eligible(m:Model)
	return m.Parent and m.PrimaryPart and m:GetAttribute("IsKnockedOut") and not m:GetAttribute("GrabbedByUserId")
		and m:GetAttribute("Zone")=="Street" and (m:GetPivot().Position-v(0,3,347)).Magnitude<105
end
function Routines.rescue(m:Model,root:BasePart,hum:Humanoid,now:number,deps:any,speak:any):boolean
	if patient and (now>deadline or not eligible(patient)) then patient=nil end
	if not patient and now>=(nextAt[m] or 0) then
		nextAt[m]=now+2
		for _,d in deps.DummySpawner.GetActiveDummies() do
			if eligible(d) then
				patient=d
				deadline=now+24
				speak(m,"Medic",{"Hang on, I'm coming!"})
				break
			end
		end
	end
	local pos=root.Position
	local target=patient
	if target then
		local goal=target:GetPivot().Position
		if (goal-pos).Magnitude<5 then
			deps.LimbDamage.HealDummy(target)
			speak(m,"Medic",{"Easy now. Back on your feet."})
			patient=nil
			nextAt[m]=now+6
		else
			local waypoint=if pos.Z>399 then v(51,4,if pos.X>53 then 407 else 395)
				elseif pos.Z>372 then v(62,4,369)
				elseif pos.Z>352 then v(62,3,349) else goal
			hum.WalkSpeed=15
			hum:MoveTo(waypoint)
		end
		return true
	end
	if pos.Z<399 then
		local waypoint=if pos.Z<359 and math.abs(pos.X-62)>5 then v(62,3,347)
			elseif pos.Z<376 then v(62,4,381)
			elseif pos.Z<393 then v(51,4,396) else v(51,4,407)
		hum:MoveTo(waypoint)
		return true
	end
	return false
end

function Routines.step(m:Model,root:BasePart,hum:Humanoid,now:number,key:string,face:any,speak:any,gesture:any):boolean
	local pos=root.Position
	local ready=now>=(nextAt[m] or 0)
	if key=="AirPark" then
		local mat=v(-82,5,395)
		if math.abs(pos.X-mat.X)>3 or math.abs(pos.Z-mat.Z)>3 then
			hum:MoveTo(mat)
		elseif ready and pos.Y<6.5 and math.abs(root.AssemblyLinearVelocity.Y)<1 then
			nextAt[m]=now+2.8
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			root.AssemblyLinearVelocity=v(0,math.sqrt(20*workspace.Gravity),0)
		end
	elseif key=="Friend" or key=="Promenade" then
		local friend=key=="Friend"
		local at=v(if friend then 21 else 16,4,363)
		if (pos-at).Magnitude>2 then hum:MoveTo(at) else
			hum:Move(Vector3.zero)
			face(root,at+v(if friend then -5 else 5,0,0))
			if ready then
				nextAt[m]=now+18
				if friend then
					task.delay(2.8,function()
						if m.Parent and not m:GetAttribute("IsRagdolled") and not m:GetAttribute("GrabbedByUserId") then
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
			hum:MoveTo(v(math.random(-74,-12),4,363))
		end
	elseif key=="Bench" then
		if ready then
			local at=v(-64,4,26.6)
			if (pos-at).Magnitude>2.8 then hum:MoveTo(at) else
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
		if (pos-at).Magnitude>2 then hum:MoveTo(at) else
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
