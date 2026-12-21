--!strict
-- Deterministic behavior contracts; no Studio, network calls or wall-clock waits.
return function(test: any, load: any, roblox: any, eq: any)
	local v=roblox.Vector3.new
	local function model(position: Vector3, attributes: any?)
		local attrs=attributes or {}
		local hum={Health=100, FloorMaterial=roblox.Enum.Material.Plastic, WalkSpeed=9, MoveTo=function(self: any,goal: Vector3) self.Goal=goal end}
		local m: any={Parent=true, Name="Patient", PrimaryPart={Position=position}}
		m.GetAttribute=function(_,key) return attrs[key] end
		m.SetAttribute=function(_,key,value) attrs[key]=value end
		m.GetPivot=function() return {Position=m.PrimaryPart.Position} end
		m.FindFirstChildOfClass=function() return hum end
		return m,hum,attrs
	end
	test("NPC detours bound concurrent computations and discard canceled async routes",function()
		local tasks,paths={},{}
		local now=0
		local nav=load("src/server/AI/NpcNavigation.luau",{
			os={clock=function() return now end},
			task={spawn=function(fn) table.insert(tasks,fn) end},
			game={GetService=function() return {CreatePath=function()
				local path: any={Status=roblox.Enum.PathStatus.Success,Destroyed=false}
				path.ComputeAsync=function() end
				path.GetWaypoints=function() return {{Position=v(0,0,0)},{Position=v(5,0,5)}} end
				path.Destroy=function() path.Destroyed=true end
				path.Blocked={Connect=function() return {Disconnect=function() end} end}
				table.insert(paths,path); return path
			end} end},
		})
		local actors={}
		for _=1,12 do
			local m,h=model(v(0,0,0)); table.insert(actors,{m,h})
			nav.MoveTo(m,h,v(20,0,0),0)
		end
		for i,pair in actors do now=2+i*.3; nav.MoveTo(pair[1],pair[2],v(20,0,0),now) end
		eq(#tasks,2,"Only two pending computations may hold the global budget")
		for _,pair in actors do nav.Cancel(pair[1]) end
		for _,fn in tasks do fn() end
		for _,path in paths do eq(path.Destroyed,true,"Canceled late results must be destroyed") end
		for _,pair in actors do eq(pair[1]:GetAttribute("NpcNavigation"),nil) end
	end)
	test("Unreachable NPC goals stop retrying instead of flooding pathfinding",function()
		local calls=0
		local now=0
		local nav=load("src/server/AI/NpcNavigation.luau",{
			os={clock=function() return now end}, task={spawn=function(fn) fn() end},
			game={GetService=function() return {CreatePath=function()
				calls+=1; return {Status=roblox.Enum.PathStatus.NoPath,ComputeAsync=function() end,Destroy=function() end}
			end} end},
		})
		local m,h=model(v(0,0,0)); nav.MoveTo(m,h,v(20,0,0),0)
		for i=1,12 do now=i*3; nav.MoveTo(m,h,v(20,0,0),now) end
		eq(calls,3); eq(nav.MoveTo(m,h,v(20,0,0),40),false)
	end)
	test("Medics claim distinct living patients and require uninterrupted stabilization",function()
		local patient,_,attrs=model(v(3,0,0),{Zone="Street",IsLimping=true})
		local medic,h=model(v(0,0,0))
		local other,otherHum=model(v(0,0,0))
		local healed=0
		local service=load("src/server/AI/MedicRescue.luau",{
			script={Parent={NpcNavigation="navigation",NpcGunfire="gunfire"}}, setmetatable=setmetatable,
			require=function(name)
				return if name=="navigation" then {Cancel=function() end,MoveTo=function() return true end}
					else {HasLineOfSight=function() return true end}
			end,
		})
		local deps={DummySpawner={GetActiveDummies=function() return {patient} end},LimbDamage={HealDummy=function() healed+=1;attrs.IsLimping=false end}}
		eq(service.Step(medic,medic.PrimaryPart,h,0,deps),true)
		eq(service.Step(other,other.PrimaryPart,otherHum,0,deps),false,"A second medic must not take the same patient")
		eq(healed,0)
		attrs.GrabbedByUserId=7
		service.Step(medic,medic.PrimaryPart,h,1,deps)
		eq(medic:GetAttribute("MedicStabilizing"),nil); eq(healed,0)
		attrs.GrabbedByUserId=nil
		service.Step(medic,medic.PrimaryPart,h,5,deps)
		service.Step(medic,medic.PrimaryPart,h,6,deps);eq(healed,0)
		service.Step(medic,medic.PrimaryPart,h,6.7,deps);eq(healed,1)
		attrs.IsLimping=true;patient:FindFirstChildOfClass("Humanoid").Health=0
		eq(service.Step(other,other.PrimaryPart,otherHum,10,deps),false,"Corpses must use existing cleanup, never resurrection")
	end)
	test("Police search last seen positions, disengage and escalate armed response",function()
		local visible=true
		local playerAttrs={WantedStars=0}
		local cop,_,attrs=model(v(0,0,0),{Archetype="Cop"})
		local target=model(v(20,0,0))
		local pursuit=load("src/server/AI/NpcPursuit.luau",{
			script={Parent={NpcGunfire="gunfire"}},
			require=function() return {HasLineOfSight=function() return visible end} end,
			game={GetService=function() return {GetPlayerFromCharacter=function() return {GetAttribute=function(_,key) return playerAttrs[key] end} end} end},
		})
		local pos,canAttack=pursuit.Observe(cop,target,cop.PrimaryPart,target.PrimaryPart,0)
		eq(canAttack,true);eq(pos,v(20,0,0));eq(pursuit.CanFire(cop,target,0),false)
		visible=false;target.PrimaryPart.Position=v(30,0,0)
		pos,canAttack=pursuit.Observe(cop,target,cop.PrimaryPart,target.PrimaryPart,1)
		eq(pos,v(20,0,0));eq(canAttack,false)
		eq(pursuit.Observe(cop,target,cop.PrimaryPart,target.PrimaryPart,5),nil)
		attrs.ArmedResponseUntil=8;eq(pursuit.CanFire(cop,target,6),true)
		eq(pursuit.CanFire(cop,target,9),false)
		playerAttrs.WantedStars=2;eq(pursuit.CanFire(cop,target,9),true)
	end)
	test("Medics hold calm moving patients with hysteresis and ignore traffic drivers",function()
		local driver=model(v(2,0,0),{Zone="Street",IsLimping=true,IsTrafficDriver=true})
		local patient,_,pAttrs=model(v(4.8,0,0),{Zone="Street",IsLimping=true})
		local medic,h=model(v(0,0,0))
		local healed=0
		local service=load("src/server/AI/MedicRescue.luau",{
			script={Parent={NpcNavigation="navigation",NpcGunfire="gunfire"}}, setmetatable=setmetatable,
			require=function(name)
				return if name=="navigation" then {Cancel=function() end,MoveTo=function() return true end}
					else {HasLineOfSight=function() return true end}
			end,
		})
		local deps={DummySpawner={GetActiveDummies=function() return {driver,patient} end},LimbDamage={HealDummy=function() healed+=1;pAttrs.IsLimping=false end}}
		eq(service.Step(medic,medic.PrimaryPart,h,0,deps),true)
		eq(medic:GetAttribute("RescueTargetId"),patient.Name,"Traffic drivers must never be rescued")
		eq(medic:GetAttribute("MedicStabilizing"),true)
		eq(patient:GetAttribute("BeingStabilizedUntil"),0.65)
		patient.PrimaryPart.Position=v(6.4,0,0)
		service.Step(medic,medic.PrimaryPart,h,1.0,deps)
		eq(medic:GetAttribute("MedicStabilizing"),true,"Hysteresis keeps stabilizing up to 7.0 studs")
		service.Step(medic,medic.PrimaryPart,h,1.7,deps)
		eq(healed,1); eq(patient:GetAttribute("BeingStabilizedUntil"),nil); eq(medic:GetAttribute("MedicStabilizing"),nil)
		pAttrs.IsCrawling=true; patient.PrimaryPart.Position=v(4.0,0,0)
		service.Step(medic,medic.PrimaryPart,h,8.0,deps); eq(medic:GetAttribute("MedicStabilizing"),true)
		patient.PrimaryPart.Position=v(8.2,0,0)
		service.Step(medic,medic.PrimaryPart,h,8.5,deps)
		eq(medic:GetAttribute("MedicStabilizing"),nil); eq(patient:GetAttribute("BeingStabilizedUntil"),nil)
	end)
	test("Defeated gangs defer repopulation at full capacity and cancel on Reset",function()
		local now,timers,spawns=0,{},0
		local function advance(t: number)
			while true do
				local bestIdx,bestDue=nil,math.huge
				for i,item in timers do if item.due<=t and item.due<bestDue then bestIdx,bestDue=i,item.due end end
				if not bestIdx then break end
				local item=table.remove(timers,bestIdx); now=item.due; item.fn()
			end
			now=t
		end
		local repop=load("src/server/AI/GangRepopulation.luau",{
			task={delay=function(sec,fn) table.insert(timers,{due=now+sec,fn=fn}) end},
		})
		local function watchable()
			local cb: (()->())?=nil
			return {Destroying={Once=function(_,fn) cb=fn end}}, function() if cb then local f=cb; cb=nil; f() end end
		end
		local hasCap=false
		local spawner={HasCapacity=function() return hasCap end}
		local m1,destroy1=watchable()
		local destroy2: (()->())?=nil
		local function replace()
			spawns+=1
			local m2,d2=watchable(); destroy2=d2
			return m2
		end
		repop.Watch(m1,spawner,replace)
		destroy1()
		advance(19); eq(spawns,0)
		advance(24); eq(spawns,0,"Full capacity must defer repopulation instead of exceeding caps")
		hasCap=true; advance(28); eq(spawns,1,"Freed capacity must allow deferred repopulation")
		if destroy2 then destroy2() end
		advance(35); repop.Reset()
		advance(70); eq(spawns,1,"Reset/ClearAll must cancel pending gang repopulation timers")
	end)
	test("CityPopulation serves two active districts with zero growth and <= 6 roles",function()
		local anchors=load("src/shared/WorldAnchors.luau")
		local players={{Character={PrimaryPart={Position=v(0,4,0)}}},{Character={PrimaryPart={Position=v(0,4,363)}}}}
		local dummies,despawns,spawns={},0,0
		local function mkDummy(arch: string,cf: any)
			local pos=if cf then cf.Position else v(-350,4,0)
			local m=model(pos,{Zone="Street",Mood="Stroll",Archetype=arch})
			m.Name="D_"..tostring(#dummies+1); return m
		end
		for _=1,16 do table.insert(dummies,mkDummy("Coward",nil)) end
		local spawner={
			GetActiveDummies=function() return table.clone(dummies) end,
			DespawnDummy=function(target: any)
				despawns+=1; local i=table.find(dummies,target); if i then table.remove(dummies,i) end; target.Parent=nil
			end,
			SpawnDummy=function(arch: string,cf: any)
				spawns+=1; local m=mkDummy(arch,cf); table.insert(dummies,m); return m
			end,
		}
		local cityPop=load("src/server/AI/CityPopulation.luau",{
			game={
				GetService=function(_,svc) return if svc=="Players" then {GetPlayers=function() return players end} else {} end,
				ReplicatedStorage={Shared={WorldAnchors=anchors}},
			},
			require=function(mod) return mod end,
		})
		cityPop(spawner)
		eq(#dummies,16,"Population must stay fixed with zero growth")
		eq(spawns,despawns)
		local mainRoles,harborRoles,totalRoles=0,0,0
		local harborKeys={Medic=true,AirPark=true,Promenade=true,Friend=true,Walker=true}
		for _,d in dummies do
			local r=d:GetAttribute("CityRole")
			if r then totalRoles+=1; if harborKeys[r] then harborRoles+=1 else mainRoles+=1 end end
		end
		assert(totalRoles<=6 and totalRoles>0,"Active venue roles must stay capped at <= 6")
		assert(mainRoles>0 and harborRoles>0,"Both Main Street and Harbor players must get venue roles")
		local steadyDespawns=despawns
		cityPop(spawner); cityPop(spawner)
		eq(despawns,steadyDespawns,"Steady-state two-district ticks must not churn roles")
		eq(#dummies,16)
	end)
	test("LimbDamage stamps player attacker attribution and clears it on no-attacker hit or heal",function()
		local gameConfig=load("src/shared/GameConfig.luau")
		local now=10
		local fakeRemote={FireAllClients=function() end}
		local fakeShared={WaitForChild=function(_,n) return n end}
		local ld=load("src/server/Ragdoll/LimbDamage.luau",{
			os={clock=function() return now end},
			game={GetService=function() return {WaitForChild=function(_,n) return if n=="Shared" then fakeShared else n end} end},
			require=function(n)
				if n=="GameConfig" then return gameConfig end
				if n=="Remotes" then return {Names={VfxImpactEvent="Vfx"},get=function() return fakeRemote end} end
				return {}
			end,
		})
		ld.Init({RagdollRig={EnterRagdoll=function() end,ExitRagdoll=function() end,IsRagdolled=function() return false end}})
		local m,_,attrs=model(v(0,4,0),{Zone="Street"})
		m.PrimaryPart.IsA=function() return true end
		m.Destroying={Connect=function() return {Disconnect=function() end} end}
		m.FindFirstChild=function() return m.PrimaryPart end
		ld.RegisterDummy(m)
		local plr={UserId=42,GetAttribute=function() return nil end}
		ld.ApplyLimbDamage(m,"Torso",15,nil,plr)
		eq(attrs.LastAttackerUserId,42); eq(attrs.LastAttackerAt,10)
		now=12
		ld.ApplyLimbDamage(m,"Torso",15,nil,nil)
		eq(attrs.LastAttackerUserId,nil,"Environmental or NPC hits must clear stale player blame")
		eq(attrs.LastAttackerAt,nil)
		now=14
		ld.ApplyLimbDamage(m,"Torso",15,nil,plr)
		eq(attrs.LastAttackerUserId,42)
		ld.HealDummy(m)
		eq(attrs.LastAttackerUserId,nil); eq(attrs.LastAttackerAt,nil)
	end)
end
