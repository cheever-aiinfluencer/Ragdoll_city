--!strict
-- Phase A: Tactile 3D Hit Popups (CRIT / CRACK / KO!), comic impact rings & hit-stop camera punch.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local HitPopFx = {}
local activePops: { Instance } = {}
local MAX_POPS = 14

local function trackPop(inst: Instance, lifetime: number)
	while #activePops >= MAX_POPS do
		local oldest = table.remove(activePops, 1)
		if oldest and oldest.Parent then oldest:Destroy() end
	end
	table.insert(activePops, inst)
	Debris:AddItem(inst, lifetime)
end

function HitPopFx.OnImpact(payload: Types.VfxImpactPayload)
	local pos = payload.Position
	local intensity = math.clamp(payload.Intensity or 0.5, 0.15, 1)
	local isLocal = payload.AttackerUserId == nil or (Players.LocalPlayer ~= nil and payload.AttackerUserId == Players.LocalPlayer.UserId)

	-- Crisp expanding comic impact ring
	if intensity >= 0.45 then
		local ring = Instance.new("Part")
		ring.Name = "HitPopRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
		ring.Material = Enum.Material.Neon
		ring.Color = if payload.BoneBroken then Color3.fromRGB(255, 92, 92) elseif intensity >= 0.8 then Color3.fromRGB(246, 192, 66) else Color3.fromRGB(34, 232, 210)
		ring.Transparency = 0.25
		ring.Size = Vector3.new(0.14, 1.4, 1.4)
		ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = workspace
		local expand = 3.2 + intensity * 3.4
		TweenService:Create(ring, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.06, expand, expand),
			Transparency = 1,
		}):Play()
		trackPop(ring, 0.3)
	end

	-- Floating comic damage / callout pop
	local dmg = if typeof(payload.Damage) == "number" and payload.Damage > 0 then math.floor(payload.Damage + 0.5) else nil
	local text = payload.PopText
	if not text or text == "" then
		if payload.BoneBroken then
			text = if dmg then string.format("CRACK! -%d", dmg) else "BONE CRACK!"
		elseif dmg and dmg >= 30 then
			text = string.format("CRIT -%d!", dmg)
		elseif dmg then
			text = string.format("-%d", dmg)
		elseif intensity >= 0.85 then
			text = "SMASH!"
		else
			return
		end
	end

	local anchor = Instance.new("Part")
	anchor.Name = "HitPopAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
	anchor.CFrame = CFrame.new(pos + Vector3.new((math.random() - 0.5) * 1.4, 1.1, (math.random() - 0.5) * 1.4))
	anchor.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop, bb.MaxDistance = true, 85
	bb.Size = UDim2.fromOffset(170, 44)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 0.5, 0)
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = text
	lbl.TextSize = if payload.BoneBroken or intensity >= 0.85 then 24 else 19
	lbl.TextColor3 = if payload.BoneBroken then Color3.fromRGB(255, 84, 96)
		elseif intensity >= 0.8 then Color3.fromRGB(255, 214, 72)
		elseif isLocal then Color3.fromRGB(242, 248, 255)
		else Color3.fromRGB(180, 210, 232)
	lbl.TextStrokeColor3 = Color3.fromRGB(12, 16, 22)
	lbl.TextStrokeTransparency = 0.15
	lbl.Parent = bb

	local sc = Instance.new("UIScale")
	sc.Scale = 0.45
	sc.Parent = lbl
	TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.08 }):Play()
	TweenService:Create(bb, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(0, 3.8, 0),
	}):Play()
	task.delay(0.32, function()
		if lbl.Parent then
			TweenService:Create(lbl, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}):Play()
		end
	end)
	trackPop(anchor, 0.85)
end

return HitPopFx
