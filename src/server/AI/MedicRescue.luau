--!strict
-- One claim per patient, live-patient validation and interruptible stabilization; no extra constraints.
local Navigation = require(script.Parent.NpcNavigation)
local Gunfire = require(script.Parent.NpcGunfire)
type Rescue = {Patient: Model, Deadline: number, StableAt: number?}
local rescues: {[Model]: Rescue} = {}
local claims: {[Model]: Model} = setmetatable({}, {__mode="kv"}) :: any
local nextScan: {[Model]: number} = setmetatable({}, {__mode="k"}) :: any
local RescueService = {}
local function eligible(model: Model): boolean
	local hum = model:FindFirstChildOfClass("Humanoid")
	return model.Parent~=nil and model.PrimaryPart~=nil and hum~=nil and hum.Health>0
		and model:GetAttribute("Zone")=="Street" and not model:GetAttribute("IsTrafficDriver")
		and not model:GetAttribute("GrabbedByUserId") and not model:GetAttribute("IsFrozen")
		and not model:GetAttribute("OnFire") and not model:GetAttribute("IsBurning")
		and (model:GetAttribute("IsRagdolled")==true or model:GetAttribute("IsCrawling")==true or model:GetAttribute("IsLimping")==true)
end
function RescueService.Cancel(medic: Model)
	local rec = rescues[medic]
	if rec then
		claims[rec.Patient]=nil; rescues[medic]=nil; Navigation.Cancel(medic)
		if rec.Patient.Parent then rec.Patient:SetAttribute("BeingStabilizedUntil",nil) end
	end
	if medic.Parent then medic:SetAttribute("RescueTargetId",nil); medic:SetAttribute("MedicStabilizing",nil) end
end
function RescueService.Step(medic: Model, root: BasePart, hum: Humanoid, now: number, deps: any): boolean
	if not deps.DummySpawner or not deps.LimbDamage or not deps.LimbDamage.HealDummy then return false end
	local rec = rescues[medic]
	if rec and (now>rec.Deadline or not eligible(rec.Patient)
		or (rec.Patient:GetPivot().Position-root.Position).Magnitude>110) then
		RescueService.Cancel(medic); nextScan[medic]=now+3; rec=nil
	end
	if not rec and now>=(nextScan[medic] or 0) then
		nextScan[medic]=now+2
		local nearest: Model? = nil
		local distance = 100
		for _, patient in deps.DummySpawner.GetActiveDummies() do
			if patient==medic or claims[patient] or not eligible(patient) then continue end
			local d = (patient:GetPivot().Position-root.Position).Magnitude
			if d<distance then nearest, distance=patient, d end
		end
		if nearest then
			rec={Patient=nearest, Deadline=now+24, StableAt=nil}
			rescues[medic], claims[nearest]=rec, medic
			medic:SetAttribute("RescueTargetId", nearest:GetAttribute("DummyId") or nearest.Name)
			if deps.OnBark then deps.OnBark(medic,"Medic","Hang on, I'm coming!") end
		end
	end
	if not rec then return false end
	local patient = rec.Patient
	local target = patient.PrimaryPart :: BasePart
	local maxRange = if rec.StableAt then 7.0 else 5.2
	local close = (target.Position-root.Position).Magnitude<maxRange
	if close and Gunfire.HasLineOfSight(root.Position,patient,target,{medic}) then
		Navigation.Cancel(medic); hum:MoveTo(root.Position)
		medic:SetAttribute("MedicStabilizing",true)
		patient:SetAttribute("BeingStabilizedUntil",now+0.65)
		rec.StableAt = rec.StableAt or now+1.6
		if now>=rec.StableAt then
			deps.LimbDamage.HealDummy(patient)
			RescueService.Cancel(medic); nextScan[medic]=now+6
			if deps.OnBark then deps.OnBark(medic,"Medic","Easy now. Back on your feet.") end
		end
	else
		rec.StableAt=nil; medic:SetAttribute("MedicStabilizing",nil); patient:SetAttribute("BeingStabilizedUntil",nil)
		if not Navigation.MoveTo(medic,hum,target.Position,now) then
			RescueService.Cancel(medic); nextScan[medic]=now+4
		end
	end
	return true
end
return RescueService
