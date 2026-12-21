--!strict
-- Pursuers search the last visible position for four seconds, then disengage.
local Gunfire = require(script.Parent.NpcGunfire)
type Memory = {Target: Model, Position: Vector3, SeenAt: number, CheckAt: number, Visible: boolean}
local memory: {[Model]: Memory} = {}
local Pursuit = {}
function Pursuit.Cancel(model: Model) memory[model]=nil end
function Pursuit.Observe(model: Model, target: Model, root: BasePart, targetRoot: BasePart, now: number): (Vector3?, boolean)
	if (targetRoot.Position-root.Position).Magnitude>110 then return nil,false end
	local rec=memory[model]
	if not rec or rec.Target~=target then
		rec={Target=target, Position=targetRoot.Position, SeenAt=now, CheckAt=0, Visible=false}
		memory[model]=rec
	end
	if now>=rec.CheckAt then
		rec.CheckAt=now+.6
		rec.Visible=Gunfire.HasLineOfSight(root.Position+Vector3.new(0,1.1,0),target,targetRoot,{model})
		if rec.Visible then rec.Position, rec.SeenAt=targetRoot.Position, now end
	end
	if now-rec.SeenAt>4 then return nil,false end
	return if rec.Visible then targetRoot.Position else rec.Position,rec.Visible
end
function Pursuit.CanFire(model: Model, target: Model, now: number): boolean
	if model:GetAttribute("Archetype")~="Cop" or model:GetAttribute("IsSwat") or model:GetAttribute("IsJuggernaut") then return true end
	local player=game:GetService("Players"):GetPlayerFromCharacter(target)
	return (tonumber(model:GetAttribute("ArmedResponseUntil")) or 0)>now
		or (player~=nil and (tonumber(player:GetAttribute("WantedStars")) or 0)>=2)
end
return Pursuit
