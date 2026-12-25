--!strict
-- Quick-access facilities and instant city spawners row inside the World & City Ops drawer.

local Drawer = require(script.Parent.WorldDrawer)
local C = require(script.Parent.Parent.UI.UiTheme).Colors
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

return function(body: Frame, connections: { RBXScriptConnection }, close: () -> ())
	local tools = Drawer.row(body, 70)
	local labBtn = Drawer.action(tools, "BIO-LAB", C.AccentPurple, "LabFlask")
	local buildBtn = Drawer.action(tools, "WORKBENCH", C.SlowMoCyan, "BuildWrench")
	local garageBtn = Drawer.action(tools, "GARAGE", C.AccentOrange, "GarageKey")
	local homeBtn = Drawer.action(tools, "SAFEHOUSE", C.CashGreen, "Safehouse")

	local spawns = Drawer.row(body, 116)
	local npcBtn = Drawer.action(spawns, "+ NPC", C.CashGreen, "SpawnRagdoll")
	local copBtn = Drawer.action(spawns, "+ COP", C.AccentBlue, "PoliceBadge")
	local carBtn = Drawer.action(spawns, "+ CAR", C.AccentGold, "GarageKey")
	local clearBtn = Drawer.action(spawns, "CLEAR ★", C.AccentRed, "WantedStar")

	local clientRoot = if script.Parent then script.Parent.Parent else nil
	table.insert(
		connections,
		labBtn.Activated:Connect(function()
			close()
			local mod = if clientRoot and clientRoot:FindFirstChild("Slice4UI")
				then clientRoot.Slice4UI:FindFirstChild("AlchemyCodexUi")
				else nil
			if mod and mod:IsA("ModuleScript") then
				local ok, m = pcall(require, mod)
				if ok and m.TogglePanel then
					m.TogglePanel()
				end
			end
		end)
	)
	table.insert(
		connections,
		buildBtn.Activated:Connect(function()
			close()
			local mod = if clientRoot and clientRoot:FindFirstChild("Slice3UI")
				then clientRoot.Slice3UI:FindFirstChild("TrapBuilderUi")
				else nil
			if mod and mod:IsA("ModuleScript") then
				local ok, m = pcall(require, mod)
				if ok and m.ToggleBuildMode then
					m.ToggleBuildMode()
				end
			end
		end)
	)
	table.insert(
		connections,
		garageBtn.Activated:Connect(function()
			close()
			local mod = if clientRoot and clientRoot:FindFirstChild("Slice6UI")
				then clientRoot.Slice6UI:FindFirstChild("MissionAndPerksUi")
				else nil
			if mod and mod:IsA("ModuleScript") then
				local ok, m = pcall(require, mod)
				if ok and m.OpenGarage then
					m.OpenGarage()
				end
			end
		end)
	)
	table.insert(
		connections,
		homeBtn.Activated:Connect(function()
			Remotes.get(Remotes.Names.RequestMissionAction):FireServer("TeleportSafehouse")
		end)
	)
	local nextHothead = false
	table.insert(
		connections,
		npcBtn.Activated:Connect(function()
			nextHothead = not nextHothead
			Remotes.get(Remotes.Names.RequestSpawnDummy)
				:FireServer(if nextHothead then "Hothead" else "Coward", "Street")
		end)
	)
	table.insert(
		connections,
		copBtn.Activated:Connect(function()
			Remotes.get(Remotes.Names.RequestSpawnDummy):FireServer("Cop", "Street")
		end)
	)
	table.insert(
		connections,
		carBtn.Activated:Connect(function()
			Remotes.get(Remotes.Names.RequestSpawnVehicle):FireServer("MuscleCar")
		end)
	)
	table.insert(
		connections,
		clearBtn.Activated:Connect(function()
			Remotes.get(Remotes.Names.RequestMissionAction):FireServer("ClearStars")
		end)
	)
end
