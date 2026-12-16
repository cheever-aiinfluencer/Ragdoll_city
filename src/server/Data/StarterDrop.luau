--!strict
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local function point(char: Model, root: BasePart): Vector3?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true
	for _, offset in { Vector3.new(5, 0, -7), Vector3.new(-5, 0, -7), Vector3.new(0, 0, -9), Vector3.new(7, 0, 0) } do
		local origin = root.CFrame:PointToWorldSpace(offset)
		local hit = workspace:Raycast(origin + Vector3.yAxis * 2, -Vector3.yAxis * 12, params)
		if not hit or not hit.Instance.Anchored or hit.Normal.Y < 0.9 or hit.Position.Y > root.Position.Y - 1 then
			continue
		end
		if workspace:Raycast(root.Position, hit.Position + Vector3.yAxis * 2 - root.Position, params) then
			continue
		end
		if workspace:Raycast(hit.Position + Vector3.yAxis * 0.1, Vector3.yAxis * 4, params) then
			continue
		end
		return hit.Position
	end
	return nil
end
return function(p: Player, builder: any, claim: (Player, string) -> ())
	for _ = 1, 16 do
		if not p.Parent or p:GetAttribute("CityNewVisitor") ~= true then
			return
		end
		local char = p.Character
		local root = char and char.PrimaryPart
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and char and hum and not hum.Sit and hum.Health > 0 then
			local pos = point(char, root)
			local crate = pos and builder.Spawn(claim, p, pos)
			if crate then
				local id = crate.Name
				p:SetAttribute("StarterCrateId", id)
				crate.Destroying:Once(function()
					task.defer(function()
						if p.Parent and p:GetAttribute("StarterCrateId") == id then
							p:SetAttribute("StarterCrateId", nil)
						end
					end)
				end)
				Remotes.get(Remotes.Names.ToastEvent):FireClient(p, "Starter crate nearby • 45s free trial", "Info")
				return
			end
		end
		task.wait(5)
	end
end
