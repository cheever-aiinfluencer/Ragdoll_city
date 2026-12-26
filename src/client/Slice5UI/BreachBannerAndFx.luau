--!strict
-- Top-center live Breach / Co-op event pill and Debris-cleaned 3D Breach VFX spawner.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

local BreachBannerAndFx = {}

local initialized = false
local connections: { RBXScriptConnection } = {}
local bannerFrame: Frame? = nil
local bannerStroke: UIStroke? = nil
local badgeLabel: TextLabel? = nil
local textLabel: TextLabel? = nil
local coopFrame: Frame? = nil
local coopStroke: UIStroke? = nil
local coopBadge: TextLabel? = nil
local coopLabel: TextLabel? = nil
local activeColor: Color3 = UiTheme.Colors.AccentRed
local latestBreach: Types.BreachStateSnapshot? = nil
local latestCoop: Types.CoopStateSnapshot? = nil
local warningUntil = 0
local warningName = ""
local warningCc: ColorCorrectionEffect? = nil

local function constrainText(lbl: TextLabel, minSize: number, maxSize: number)
	lbl.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize, c.MaxTextSize, c.Parent = minSize, maxSize, lbl
end

local function makeFxPart(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, trans: number): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.CFrame = name, shape, size, cf
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, color, trans
	p.Parent = Workspace
	return p
end

local function readPos(payload: { [string]: any }): Vector3
	if typeof(payload.Position) == "Vector3" then return payload.Position end
	local plr = Players.LocalPlayer
	local char = if plr then plr.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") then hrp.Position else Vector3.new(0, 6, 0)
end

local function spawnMeteorWarn(pos: Vector3)
	local flat = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local outer = makeFxPart("MeteorWarnRing", Enum.PartType.Cylinder, Vector3.new(0.25, 16, 16), flat, Color3.fromRGB(255, 58, 52), 0.38)
	local inner = makeFxPart("MeteorWarnCore", Enum.PartType.Cylinder, Vector3.new(0.32, 6, 6), flat, Color3.fromRGB(255, 155, 65), 0.25)
	local pulse = TweenInfo.new(0.38, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true)
	TweenService:Create(outer, pulse, { Size = Vector3.new(0.25, 20, 20), Transparency = 0.72 }):Play()
	TweenService:Create(inner, pulse, { Size = Vector3.new(0.32, 11, 11), Transparency = 0.6 }):Play()
	Debris:AddItem(outer, 1.6)
	Debris:AddItem(inner, 1.6)
end

local function spawnMeteorImpact(pos: Vector3)
	local cf = CFrame.new(pos)
	local wave = makeFxPart("MeteorImpactWave", Enum.PartType.Ball, Vector3.new(3, 3, 3), cf, Color3.fromRGB(255, 118, 40), 0.15)
	TweenService:Create(wave, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(26, 26, 26), Color = Color3.fromRGB(255, 52, 42), Transparency = 1,
	}):Play()
	Debris:AddItem(wave, 1.2)

	local host = makeFxPart("MeteorBurst", Enum.PartType.Ball, Vector3.new(1, 1, 1), cf, Color3.fromRGB(255, 140, 40), 1)
	local burst = Instance.new("ParticleEmitter")
	burst.Color = ColorSequence.new(Color3.fromRGB(255, 210, 75), Color3.fromRGB(255, 60, 35))
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) })
	burst.Speed = NumberRange.new(18, 42)
	burst.Lifetime = NumberRange.new(0.45, 0.9)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.LightEmission, burst.Rate = 1, 0
	burst.Parent = host
	burst:Emit(24)
	Debris:AddItem(host, 1.2)
end

local function spawnZeroGPulse(_pos: Vector3)
	-- Smooth weightless Zero-G: intentionally no screen-flooding blue shockwave dome.
end

local function spawnTitanShockwave(pos: Vector3)
	local flat = CFrame.new(pos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local ring = makeFxPart("TitanShockwave", Enum.PartType.Cylinder, Vector3.new(0.6, 6, 6), flat, Color3.fromRGB(168, 92, 255), 0.15)
	TweenService:Create(ring, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, 44, 44), Color = Color3.fromRGB(220, 145, 255), Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 1.1)
end

local function triggerBreachWarning(name: string, duration: number)
	warningName = name
	warningUntil = os.clock() + math.clamp(duration, 2, 15)
	if not warningCc or not warningCc.Parent then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "BreachWarningTint"
		cc.Parent = Lighting
		warningCc = cc
	end
	local cc = warningCc :: ColorCorrectionEffect
	TweenService:Create(cc, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TintColor = Color3.fromRGB(255, 206, 188),
		Contrast = 0.08,
	}):Play()

	local alarm = Instance.new("Sound")
	alarm.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	alarm.Volume = 0.32
	alarm.PlaybackSpeed = 0.72
	alarm.Parent = SoundService
	alarm:Play()
	Debris:AddItem(alarm, 1.2)

	task.delay(duration, function()
		if os.clock() >= warningUntil - 0.1 and warningCc and warningCc.Parent then
			TweenService:Create(warningCc, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				TintColor = Color3.new(1, 1, 1),
				Contrast = 0,
			}):Play()
		end
	end)
end

local function onBreachFx(eventKind: any, payload: any)
	if typeof(eventKind) ~= "string" then return end
	local tbl = if typeof(payload) == "table" then payload else {}
	if eventKind == "BreachWarning" then
		local bName = if typeof(tbl.Name) == "string" then tbl.Name else "CHAOS BREACH"
		local dur = if typeof(tbl.Duration) == "number" then tbl.Duration else 6
		triggerBreachWarning(bName, dur)
		return
	elseif eventKind == "BreachStarted" or eventKind == "BreachEnded" then
		warningUntil = 0
		if warningCc and warningCc.Parent then
			TweenService:Create(warningCc, TweenInfo.new(0.5), { TintColor = Color3.new(1, 1, 1), Contrast = 0 }):Play()
		end
		return
	end
	local pos = readPos(tbl)
	if eventKind == "MeteorWarn" then
		spawnMeteorWarn(pos)
	elseif eventKind == "MeteorImpact" then
		spawnMeteorImpact(pos)
	elseif eventKind == "ZeroGPulse" then
		spawnZeroGPulse(pos)
	elseif eventKind == "TitanShockwave" then
		spawnTitanShockwave(pos)
	end
end

local function refreshBanner()
	local frame, stroke, badge, lbl = bannerFrame, bannerStroke, badgeLabel, textLabel
	if not (frame and stroke and badge and lbl) then return end

	local breachVisible = false
	if latestBreach and latestBreach.ActiveBreach then
		local spec = GameConfig.Breaches.Catalog[latestBreach.ActiveBreach]
		local title = if spec then spec.Name else tostring(latestBreach.ActiveBreach)
		activeColor = if spec then spec.Color else UiTheme.Colors.AccentRed
		badge.Text, badge.BackgroundColor3, stroke.Color = "BREACH", activeColor, activeColor
		lbl.Text = string.format("%s — %ds", title, math.max(0, math.ceil(latestBreach.TimeRemainingSec)))
		breachVisible = true
	elseif os.clock() < warningUntil then
		local rem = math.max(1, math.ceil(warningUntil - os.clock()))
		activeColor = UiTheme.Colors.AccentOrange
		badge.Text, badge.BackgroundColor3, stroke.Color = "INCOMING", activeColor, activeColor
		lbl.Text = string.format("%s IN %ds!", string.upper(warningName), rem)
		breachVisible = true
	end
	frame.Visible = breachVisible

	local cFrame, cStroke, cBadge, cLbl = coopFrame, coopStroke, coopBadge, coopLabel
	if cFrame and cStroke and cBadge and cLbl then
		if latestCoop and latestCoop.ActiveMode ~= "FreeRoam" then
			local secs = math.max(0, math.ceil(latestCoop.ModeTimeRemainingSec))
			local modeColor: Color3
			if latestCoop.ActiveMode == "ScoreAttack" then
				local totalScore = 0
				for _, m in latestCoop.Members do totalScore += m.Score end
				modeColor = UiTheme.Colors.AccentGold
				cBadge.Text = "60s SCORE"
				cLbl.Text = string.format("SCORE: %d | %ds", totalScore, secs)
			else
				local scores = latestCoop.FactionScores or { Hotheads = 0, Cops = 0 }
				modeColor = UiTheme.Colors.AccentOrange
				cBadge.Text = "FACTION WAR"
				cLbl.Text = string.format("HOTHEADS %d vs COPS %d | %ds", scores.Hotheads, scores.Cops, secs)
			end
			cBadge.BackgroundColor3, cStroke.Color = modeColor, modeColor
			cFrame.Position = UDim2.new(0.5, 0, 0, if breachVisible then 98 else 58)
			cFrame.Visible = true
		else
			cFrame.Visible = false
		end
	end
end

function BreachBannerAndFx.UpdateBreach(snapshot: Types.BreachStateSnapshot)
	latestBreach = snapshot
	refreshBanner()
end

function BreachBannerAndFx.UpdateCoop(snapshot: Types.CoopStateSnapshot)
	latestCoop = snapshot
	refreshBanner()
end

function BreachBannerAndFx.Init(parentGui: ScreenGui)
	if initialized then return end
	initialized = true

	-- Top-center Breach banner sits cleanly at Y=58 BELOW the top nav pills (Y=10..44) with zero overlap.
	local frame = UiTheme.makePanel(parentGui, UDim2.fromOffset(336, 34), UDim2.new(0.5, 0, 0, 58), UiTheme.Colors.PanelBg, 0.14, 10)
	frame.Name, frame.AnchorPoint, frame.Visible = "LiveEventBanner", Vector2.new(0.5, 0), false
	UiTheme.applyGlass(frame, activeColor, { CornerRadius = 10, StrokeThickness = 1.6, Transparency = 0.14, SheenPeriod = 4.5 })
	UiTheme.attachResponsiveScale(frame, connections)

	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke

	local badge = UiTheme.makeLabel(frame, "BREACH", 10, true, UiTheme.Colors.SteelDark)
	badge.Size, badge.Position, badge.ZIndex = UDim2.fromOffset(82, 22), UDim2.fromOffset(8, 6), 5
	badge.BackgroundTransparency, badge.BackgroundColor3, badge.TextXAlignment = 0, activeColor, Enum.TextXAlignment.Center
	UiTheme.addCorner(badge, 6); constrainText(badge, 9, 11)

	local lbl = UiTheme.makeLabel(frame, "", 13, true, UiTheme.Colors.TextMain)
	lbl.Size, lbl.Position, lbl.ZIndex, lbl.TextTruncate = UDim2.new(1, -102, 1, 0), UDim2.fromOffset(96, 0), 5, Enum.TextTruncate.AtEnd
	constrainText(lbl, 10, 13)

	-- Compact Co-op countdown pill sits at Y=58 alone, or Y=98 below the Breach banner when both are active.
	local cFrame = UiTheme.makePanel(parentGui, UDim2.fromOffset(316, 30), UDim2.new(0.5, 0, 0, 58), UiTheme.Colors.PanelBg, 0.14, 10)
	cFrame.Name, cFrame.AnchorPoint, cFrame.Visible = "CoopCountdownPill", Vector2.new(0.5, 0), false
	UiTheme.applyGlass(cFrame, UiTheme.Colors.AccentGold, { CornerRadius = 10, StrokeThickness = 1.4, Transparency = 0.14, SheenPeriod = 5.0 })
	UiTheme.attachResponsiveScale(cFrame, connections)

	local cStroke = cFrame:FindFirstChildOfClass("UIStroke") :: UIStroke

	local cBadge = UiTheme.makeLabel(cFrame, "60s SCORE", 10, true, UiTheme.Colors.SteelDark)
	cBadge.Size, cBadge.Position, cBadge.ZIndex = UDim2.fromOffset(86, 20), UDim2.fromOffset(6, 5), 5
	cBadge.BackgroundTransparency, cBadge.BackgroundColor3, cBadge.TextXAlignment = 0, UiTheme.Colors.AccentGold, Enum.TextXAlignment.Center
	UiTheme.addCorner(cBadge, 6); constrainText(cBadge, 8, 10)

	local cLbl = UiTheme.makeLabel(cFrame, "", 12, true, UiTheme.Colors.TextMain)
	cLbl.Size, cLbl.Position, cLbl.ZIndex, cLbl.TextTruncate = UDim2.new(1, -102, 1, 0), UDim2.fromOffset(98, 0), 5, Enum.TextTruncate.AtEnd
	constrainText(cLbl, 10, 12)

	bannerFrame, bannerStroke, badgeLabel, textLabel = frame, stroke, badge, lbl
	coopFrame, coopStroke, coopBadge, coopLabel = cFrame, cStroke, cBadge, cLbl

	table.insert(connections, RunService.Heartbeat:Connect(function()
		if os.clock() < warningUntil then
			refreshBanner()
		end
		if frame.Visible then
			stroke.Transparency = 0.05 + (0.5 + 0.5 * math.sin(os.clock() * 6.5)) * 0.45
		end
	end))
	table.insert(connections, Remotes.get(Remotes.Names.BreachFxEvent).OnClientEvent:Connect(onBreachFx))
end

function BreachBannerAndFx.Destroy()
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections)
	if bannerFrame then bannerFrame:Destroy() end
	if coopFrame then coopFrame:Destroy() end
	bannerFrame, bannerStroke, badgeLabel, textLabel = nil, nil, nil, nil
	coopFrame, coopStroke, coopBadge, coopLabel = nil, nil, nil, nil
	latestBreach, latestCoop, initialized = nil, nil, false
end

return BreachBannerAndFx
