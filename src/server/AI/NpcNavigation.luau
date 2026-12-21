--!strict
-- Keep cheap direct walking; request bounded asynchronous detours only when progress stops.
local Pathfinding = game:GetService("PathfindingService")
type Route = {
	Goal: Vector3, Position: Vector3, ProgressAt: number, NextTry: number, Failures: number,
	Pending: boolean, Path: Path?, Blocked: RBXScriptConnection?, Points: {PathWaypoint}?, Index: number,
}
local Navigation = {}
local routes: {[Model]: Route} = {}
local working, nextRequest = 0, 0
local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X-b.X, 0, a.Z-b.Z).Magnitude
end
local function clearPath(rec: Route)
	if rec.Blocked then rec.Blocked:Disconnect(); rec.Blocked = nil end
	if rec.Path then rec.Path:Destroy(); rec.Path = nil end
	rec.Points = nil
end
function Navigation.Cancel(model: Model)
	local rec = routes[model]
	if rec then clearPath(rec); routes[model] = nil end
	if model.Parent then model:SetAttribute("NpcNavigation", nil) end
end
function Navigation.MoveTo(model: Model, hum: Humanoid, goal: Vector3, now: number?): boolean
	local root = model.PrimaryPart
	if not root then return false end
	local clock = now or os.clock()
	local rec = routes[model]
	if not rec then
		rec = {Goal=goal, Position=root.Position, ProgressAt=clock, NextTry=0, Failures=0,
			Pending=false, Path=nil, Blocked=nil, Points=nil, Index=2}
		routes[model] = rec
	elseif flat(rec.Goal, goal)>8 then
		Navigation.Cancel(model)
		return Navigation.MoveTo(model, hum, goal, clock)
	end
	if flat(root.Position, goal)<2.5 and math.abs(root.Position.Y-goal.Y)<6 then
		Navigation.Cancel(model); hum:MoveTo(goal); return true
	end
	if flat(root.Position, rec.Position)>.6 then
		rec.Position, rec.ProgressAt = root.Position, clock
	end
	local stalled = clock-rec.ProgressAt>1.6
	if stalled and rec.Points then clearPath(rec); rec.Failures += 1 end
	if stalled and not rec.Pending and clock>=rec.NextTry and working<2 and clock>=nextRequest
		and hum.FloorMaterial~=Enum.Material.Air then
		if rec.Failures>=3 then model:SetAttribute("NpcNavigation", "Unreachable"); return false end
		rec.Pending, rec.NextTry = true, clock+2
		working += 1; nextRequest = clock+.25
		local current, start, destination = rec, root.Position, goal
		task.spawn(function()
			local path: Path? = nil
			local ok = pcall(function()
				path = Pathfinding:CreatePath({AgentRadius=2, AgentHeight=5, AgentCanJump=not model:GetAttribute("IsCrawling"),
					AgentCanClimb=false, WaypointSpacing=4, Costs={Water=math.huge}})
				local computed = path :: Path
				computed:ComputeAsync(start, destination)
			end)
			working -= 1
			if routes[model]~=current or not model.Parent then if path then path:Destroy() end; return end
			current.Pending = false
			if not ok or not path or path.Status~=Enum.PathStatus.Success then
				if path then path:Destroy() end
				current.Failures += 1; return
			end
			clearPath(current)
			current.Path, current.Points, current.Index = path, path:GetWaypoints(), 2
			current.Position, current.ProgressAt = root.Position, os.clock()
			current.Blocked = path.Blocked:Connect(function(index: number)
				if index>=current.Index then clearPath(current); current.ProgressAt=0 end
			end)
		end)
	end
	local point = goal
	if rec.Points then
		local wp = rec.Points[rec.Index]
		while wp and flat(root.Position, wp.Position)<2.5 and math.abs(root.Position.Y-wp.Position.Y)<6 do
			rec.Index += 1; wp = rec.Points[rec.Index]
		end
		if wp then
			point = wp.Position
			if wp.Action==Enum.PathWaypointAction.Jump and not model:GetAttribute("IsCrawling") then hum.Jump=true end
		else clearPath(rec) end
	end
	model:SetAttribute("NpcNavigation", if rec.Points then "Path" elseif rec.Pending then "Waiting" else "Direct")
	hum:MoveTo(point)
	return true
end
return Navigation
