--!strict
-- Check live motion instead of awarding a stunt for tying to a parked car.
local Util = require(script.Parent.ToyPhysicsUtil)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

return function(player: Player, a: BasePart, b: BasePart, rope: RopeConstraint)
	local dummy = Util.FindTagged(a, "IsDummy") or Util.FindTagged(b, "IsDummy")
	local car = Util.FindTagged(a, "IsVehicle") or Util.FindTagged(b, "IsVehicle")
	if not car or not dummy then
		return
	end
	local root, chassis = Util.GetRoot(dummy), Util.GetRoot(car)
	if not root or not chassis then
		return
	end
	local start = root.Position
	task.spawn(function()
		local untilTime = os.clock() + 18
		while os.clock() < untilTime and player.Parent and rope.Parent and root.Parent and chassis.Parent do
			local speed = chassis.AssemblyLinearVelocity
			local velocity = root.AssemblyLinearVelocity
			local delta = (root.Position - start) * Vector3.new(1, 0, 1)
			if
				rope.Enabled
				and rope.Attachment0
				and rope.Attachment1
				and delta.Magnitude >= 28
				and speed.Magnitude >= 24
				and velocity.Magnitude >= 20
				and velocity:Dot(speed.Unit) > 12
				and (chassis.Position - root.Position).Magnitude < 60
			then
				Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "STREET DRAG STUNT!", "Reward")
				require(script.Parent.Parent.AI.CityLife).react("Brawl", root.Position, player)
				return
			end
			task.wait(0.15)
		end
	end)
end
