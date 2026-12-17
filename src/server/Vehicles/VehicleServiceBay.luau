--!strict
local Wanted = require(script.Parent.WantedEscalationService)
local Bay = {}
local paints = {
	Color3.fromRGB(10, 202, 202),
	Color3.fromRGB(250, 95, 36),
	Color3.fromRGB(162, 94, 250),
	Color3.fromRGB(245, 189, 37),
}
function Bay.apply(player: Player, car: Model): boolean
	local root = car.PrimaryPart
	local seat = car:FindFirstChild("DriverSeat")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if
		car.Parent ~= workspace:FindFirstChild("Vehicles")
		or not root
		or root.Anchored
		or not seat
		or not seat:IsA("VehicleSeat")
		or not hum
		or hum.Health <= 0
		or seat.Occupant ~= hum
	then
		return false
	end
	local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local flat = if forward.Magnitude > 0.01 then forward.Unit else -Vector3.zAxis
	root:SetNetworkOwner(nil)
	local pos = root.Position + Vector3.yAxis * (if root.CFrame.UpVector.Y < 0.3 then 1.5 else 0)
	car:PivotTo(CFrame.lookAlong(pos, flat) * root.CFrame:ToObjectSpace(car:GetPivot()))
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	root:SetNetworkOwner(player)
	local paint = (car:GetAttribute("PaintIndex") or 0) % #paints + 1
	car:SetAttribute("PaintIndex", paint)
	local shell = car:FindFirstChild("BodyShell", true)
	local original = if shell and shell:IsA("BasePart") then shell.Color else nil
	for _, part in car:GetDescendants() do
		if
			part:IsA("BasePart")
			and (
				part.Name == "BodyShell"
				or part.Name == "Hood"
				or part.Color == original
				or (not shell and part:IsA("MeshPart") and part.Size.Magnitude > 7)
			)
		then
			part.Color = paints[paint]
		end
	end
	root.Color = paints[paint]
	car:SetAttribute("HitCount", 0)
	car:SetAttribute("NitroUntil", workspace:GetServerTimeNow() + 20)
	Wanted.LowerTwoStars(player)
	return true
end
return Bay
