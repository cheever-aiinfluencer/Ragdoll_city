--!strict
local Theme = require(script.Parent.UiTheme)
local Run = require(game.ReplicatedStorage.Shared.SkyRun)
local C = Theme.Colors
local p = game.Players.LocalPlayer
local colors = { [15] = Color3.fromRGB(255,104,153), [20] = C.AccentGold, [10] = C.SlowMoCyan }

return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local invite = require(script.Parent.SkyRunInvite)(gui, connections)
	local card = Theme.makePanel(gui, UDim2.fromOffset(240, 84), nil, C.SteelDark, 0.08, 10)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	card.Name, card.Visible, card.AnchorPoint = "SkyRun", false, Vector2.new(1, 0)
	local border = Theme.addStroke(card, C.AccentGold, 1.3, 0.18)
	local function label(top: number, size: number)
		local l = Theme.makeLabel(card, "", size, true, C.TextMain)
		l.Size, l.Position = UDim2.new(1, -16, 0, 21), UDim2.fromOffset(8, top)
		l.TextXAlignment = Enum.TextXAlignment.Center
		return l
	end
	local title, detail = label(4, 14), label(57, 12)
	local tiles = {}
	for i = 1, 5 do
		local tile = label(29, 15)
		tile.Size = UDim2.fromOffset(39, 25)
		Theme.addCorner(tile, 5)
		tiles[i] = tile
	end
	return function(now: number, size: Vector2, state: string?, driving: boolean)
		local root = p.Character and p.Character.PrimaryPart
		local inside = root ~= nil and Run.inside(root.Position)
		invite(now, size, state == "Tasks", inside, driving)
		card.Visible = state == nil and not driving and inside
		if not card.Visible then return end
		local day = Run.day(now)
		local course = Run.course(day)
		local current = p:GetAttribute("SkyDay") == day
		local n = current and p:GetAttribute("SkyGates") or 0
		local best = current and p:GetAttribute("SkyBest")
		local last = best and p:GetAttribute("SkyLast")
		local start = n > 0 and p:GetAttribute("SkyStart")
		local nextGate = course.gates[n + 1]
		local small = size.X < 840
		scale.Scale = if small then 0.78 else 1
		local top = if size.X < 680 then 126 elseif size.Y < 480 then 10 else 56
		if (p:GetAttribute("CityIntroStep") or 0) > 0 then top = math.max(top, 126) end
		card.Position = UDim2.new(1, -12, 0, top)
		for i, tile in tiles do
			local gate = course.gates[i]
			tile.Visible = gate ~= nil
			if not gate then continue end
			tile.Position = UDim2.fromOffset(120 - #course.gates * 22 + (i - 1) * 44 + 2, 29)
			tile.Text = if i <= n then "✓" else tostring(gate)
			tile.TextColor3 = if i <= n then C.CashGreen elseif i == n + 1 then C.SteelDark else colors[gate]
			tile.BackgroundColor3 = if i == n + 1 then colors[gate] else C.PanelLight
			tile.BackgroundTransparency = 0
		end
		title.TextColor3 = colors[nextGate]
		local delta = Vector3.new(Run.X[nextGate], 0, 395) - root.Position
		local cam = workspace.CurrentCamera
		local side = if cam then cam.CFrame.RightVector:Dot(Vector3.new(delta.X, 0, delta.Z)) else 0
		local arrow = if side > 5 then "→ " elseif side < -5 then "← " else ""
		if start then
			title.Text = arrow .. string.format("NEXT  %d studs    •    %.1fs", nextGate, math.max(0, now - start))
			detail.Text = if best then string.format("Session best   %.2fs", best) else "Gold under " .. course.gold .. "s"
		elseif last then
			local diff = p:GetAttribute("SkyDelta")
			local result = if diff and diff < 0 then string.format("−%.2fs", -diff) else string.format("Best %.2fs", best)
			title.Text = string.format("%s   %.2fs   •   %s", if last < course.gold then "GOLD" else "TIME", last, result)
			title.TextColor3 = if last < course.gold then C.AccentGold else C.CashGreen
			local tomorrow = Run.course(day + 1)
			detail.Text = if math.floor(now / 4) % 2 == 0 then "Tomorrow • " .. table.concat(tomorrow.gates, " › ")
				else arrow .. "Retry on " .. nextGate .. "  •  Gold under " .. course.gold .. "s"
		else
			title.Text = course.name .. "   •   Gold under " .. course.gold .. "s"
			detail.Text = arrow .. "Start on the " .. nextGate .. " stud pad"
		end
		border.Color = title.TextColor3
	end
end
