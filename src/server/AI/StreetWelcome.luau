--!strict
-- Reserve idle street actors only. Never create more dummies for visitors.
local Players = game:GetService("Players")
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Welcome = {}
local function available(m: Instance): boolean
	if not m:IsA("Model") or not m.PrimaryPart or m:GetAttribute("Zone") ~= "Street" then
		return false
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	return hum ~= nil
		and hum.Health > 0
		and not hum.Sit
		and not m:GetAttribute("CityGreeter")
		and not m:GetAttribute("CityRole")
		and not m:GetAttribute("IsRagdolled")
		and not m:GetAttribute("GrabbedByUserId")
		and m:GetAttribute("Archetype") == "Coward"
		and not m:GetAttribute("GangId")
end
local function stage(p: Player)
	while p.Parent and not p:GetAttribute("CityMode") do task.wait(0.1) end
	if not p.Parent then return end
	local start = os.clock()
	while
		p.Parent
		and os.clock() - start < 12
		and (
			not p.Character
			or not p.Character.PrimaryPart
			or p:GetAttribute("CityNewVisitor") == nil
			or not p:GetAttribute("IntroReady")
		)
	do
		task.wait(0.05)
	end
	local char = p.Character
	local root = char and char.PrimaryPart
	if not root or p:GetAttribute("CityIntroStep") ~= 1 then
		return
	end
	local origin = root.Position
	if Vector3.new(origin.X + 24, 0, origin.Z - 22).Magnitude > 7 then
		return
	end
	local actors: { Model } = {}
	local folder = workspace:FindFirstChild("Dummies")
	if not folder then
		return
	end
	local candidates = folder:GetChildren()
	for index = #candidates, 1, -1 do
		local m = candidates[index]
		if m:IsA("Model") and available(m) then
			local occupied = false
			for _, other in Players:GetPlayers() do
				if other.Character and (other.Character:GetPivot().Position - m:GetPivot().Position).Magnitude < 22 then
					occupied = true
					break
				end
			end
			if occupied then
				continue
			end
			local slot = #actors + 1
			local offset = if slot == 1 then Vector3.new(-5, 0, -9) else Vector3.new(-8, 0, -12)
			local at = Vector3.new(origin.X, 3.5, origin.Z) + offset
			for _, actor in folder:GetChildren() do
				if
					actor:IsA("Model")
					and actor:GetAttribute("CityGreeter")
					and (actor:GetPivot().Position - at).Magnitude < 3
				then
					at += Vector3.xAxis * 6
				end
			end
			m:SetAttribute("CityGreeter", p.UserId)
			m:SetAttribute("WelcomeSlot", slot)
			m:PivotTo(CFrame.lookAt(at, Vector3.new(origin.X, at.Y, origin.Z)))
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:MoveTo(at)
			end
			table.insert(actors, m)
			if slot == 2 then
				break
			end
		end
	end
	local lead = actors[1]
	if not lead then
		return
	end
	local staged = os.clock()
	local spoke = false
	while
		p.Parent
		and root.Parent
		and lead.Parent
		and p:GetAttribute("CityIntroStep") == 1
		and os.clock() - staged < 45
		and (root.Position - origin).Magnitude < 9
		and not lead:GetAttribute("IsRagdolled")
		and not lead:GetAttribute("GrabbedByUserId")
	do
		if not spoke and os.clock() - staged >= 0.7 then
			spoke = true
			lead:SetAttribute("WelcomeWave", workspace:GetServerTimeNow())
			if game:GetService("RunService"):IsStudio() then
				print(
					"[CityOpening] greeting",
					os.clock() - staged,
					lead.Name,
					(lead:GetPivot().Position - root.Position).Magnitude
				)
			end
			Remotes.get(Remotes.Names.NpcVoiceEvent):FireClient(p, {
				DummyId = tostring(lead:GetAttribute("DummyId") or lead.Name),
				Archetype = "Coward",
				Category = "Provoke",
				Text = "Hey! You talkin' to me?",
				UseTTS = true,
				Opening = true,
			})
		end
		task.wait(0.05)
	end
	for _, m in actors do
		if m.Parent and m:GetAttribute("CityGreeter") == p.UserId then
			m:SetAttribute("CityGreeter", nil)
			m:SetAttribute("WelcomeSlot", nil)
			m:SetAttribute("WelcomeWave", nil)
		end
	end
end
function Welcome.init()
	local function join(p: Player)
		task.spawn(stage, p)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
end
return Welcome
