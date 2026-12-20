--!strict
-- Circular GTA Radar Minimap, Wanted Threat Banner, Tether Preview, and ToyFxEvent listener.

local Players = game:GetService("Players")
local ReplicatedStorage, RunService = game:GetService("ReplicatedStorage"), game:GetService("RunService")
local TweenService, Workspace = game:GetService("TweenService"), game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig, Remotes = require(Shared:WaitForChild("GameConfig")), require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local RadarUiBuilder = require(script.Parent:WaitForChild("RadarUiBuilder"))
local ToyFxSpawner = require(script.Parent:WaitForChild("ToyFxSpawner"))

export type RadarDeps = {}
type TetherPreviewState = { AttA: Attachment, AttB: Attachment, Beam: Beam, FallbackPart: Part?, DiedConn: RBXScriptConnection?, PartConn: RBXScriptConnection?, Token: number }
type BlipNode = { Label: TextLabel, Corner: UICorner, Kind: string?, X: number?, Y: number?, Vis: boolean, SirenRed: boolean? }

local WORLD_RANGE, RADAR_R, COLORS = 235, RadarUiBuilder.RADAR_RADIUS_PX, RadarUiBuilder.Colors
local TETHER_TEXT, TETHER_TIMEOUT = "Pinned — [R] on Target B to tie, or [R] on open air / same dummy to YANK to you", 12.5
local rgb, v2, v3, cs = Color3.fromRGB, Vector2.new, Vector3.new, ColorSequence.new

local MinimapAndToyFx = {}
local initialized, wantedStars, tetherToken = false, 0, 0
local screenGui: ScreenGui?, uiRefs: RadarUiBuilder.RadarUiRefs?, tetherPill: Frame? = nil, nil, nil
local tetherPreview: TetherPreviewState? = nil
local connections: { RBXScriptConnection }, latestBlips: { Types.MinimapBlip }, blipPool: { BlipNode } = {}, {}, {}
local lastNorthX, lastNorthY = math.huge, math.huge
local lastWantedSiren: boolean? = nil

local function mk(cls: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(cls)
	for k, v in props do inst[k] = v end
	if parent then inst.Parent = parent end
	return inst
end

local function clearTetherPreview()
	local prev = tetherPreview; tetherPreview = nil
	if prev then
		if prev.DiedConn then prev.DiedConn:Disconnect() end
		if prev.PartConn then prev.PartConn:Disconnect() end
		if prev.Beam.Parent then prev.Beam:Destroy() end
		if prev.AttA.Parent then prev.AttA:Destroy() end
		if prev.AttB.Parent then prev.AttB:Destroy() end
		if prev.FallbackPart and prev.FallbackPart.Parent then prev.FallbackPart:Destroy() end
	end
	if tetherPill then tetherPill.Visible = false end
end

local function startTetherPreview(pos: Vector3, extra: any)
	clearTetherPreview()
	local char = if Players.LocalPlayer then Players.LocalPlayer.Character else nil
	local hand = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) else nil
	if not char or not hand or not hand:IsA("BasePart") then return end
	local partA: BasePart?, posA, localOff: Vector3? = nil, pos, nil
	if type(extra) == "table" then
		if typeof(extra.Position) == "Vector3" then posA = extra.Position end
		if typeof(extra.Part) == "Instance" and extra.Part:IsA("BasePart") and extra.Part:IsDescendantOf(Workspace) then partA = extra.Part end
		if typeof(extra.LocalOffset) == "Vector3" then localOff = extra.LocalOffset end
	end
	local fb: Part? = nil
	local attA: Attachment, attB: Attachment = mk("Attachment", { Name = "TetherPreviewAttA" }), mk("Attachment", { Name = "TetherPreviewAttB" }, hand)
	if partA then
		attA.Position, attA.Parent = localOff or partA.CFrame:PointToObjectSpace(posA), partA
	else
		fb = ToyFxSpawner.makePart(Enum.PartType.Ball, v3(0.2, 0.2, 0.2), CFrame.new(posA), Color3.new(1, 1, 1), Enum.Material.Neon, 1, TETHER_TIMEOUT + 1)
		attA.Parent = fb or Workspace.Terrain
	end
	local beam: Beam = mk("Beam", { Name = "TetherPreviewBeam", Attachment0 = attA, Attachment1 = attB, Color = cs(rgb(255, 224, 56), rgb(255, 188, 28)), LightEmission = 1, LightInfluence = 0, Brightness = 2.4, Width0 = 0.24, Width1 = 0.14, FaceCamera = true, Segments = 12 }, attA)
	tetherToken += 1; local tok, hum = tetherToken, char:FindFirstChildOfClass("Humanoid")
	local pConn: RBXScriptConnection? = nil
	if partA then local pinned = partA; pConn = pinned.AncestryChanged:Connect(function() if not pinned:IsDescendantOf(Workspace) then clearTetherPreview() end end) end
	tetherPreview = { AttA = attA, AttB = attB, Beam = beam, FallbackPart = fb, DiedConn = if hum then hum.Died:Connect(clearTetherPreview) else nil, PartConn = pConn, Token = tok }
	if tetherPill then tetherPill.Visible = true end
	task.delay(TETHER_TIMEOUT, function() if tetherPreview and tetherPreview.Token == tok then clearTetherPreview() end end)
end

local radarElapsed = 0
local function updateRadarFrame(dt: number)
	radarElapsed += dt
	if radarElapsed < 1/24 and not tetherPreview then return end
	radarElapsed %= 1/24
	local refs = uiRefs; if not refs then return end
	local char = if Players.LocalPlayer then Players.LocalPlayer.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local origin = if hrp and hrp:IsA("BasePart") then hrp.Position else Vector3.zero
	local look = if Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame.LookVector else v3(0, 0, -1)
	local fLen = math.sqrt(look.X * look.X + look.Z * look.Z)
	local fx, fz, sirenRed = if fLen > 0.001 then look.X / fLen else 0, if fLen > 0.001 then look.Z / fLen else -1, (math.floor(os.clock() * 5) % 2) == 0
	local nx, ny = math.round(-fx * RADAR_R), math.round(fz * RADAR_R)
	if nx ~= lastNorthX or ny ~= lastNorthY then
		lastNorthX, lastNorthY = nx, ny
		refs.NorthLabel.Position = UDim2.new(0.5, nx, 0.5, ny)
	end
	if wantedStars > 0 and sirenRed ~= lastWantedSiren then
		lastWantedSiren = sirenRed
		refs.WantedStroke.Color = if sirenRed then COLORS.CopRed else COLORS.CopBlue
	elseif wantedStars == 0 then
		lastWantedSiren = nil
	end
	for i, blip in latestBlips do
		local entry = blipPool[i]
		if not entry then
			local lbl: TextLabel = mk("TextLabel", { Name = "Blip_" .. i, AnchorPoint = v2(0.5, 0.5), BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 11, ZIndex = 4 }, refs.RadarFrame)
			local crn: UICorner = mk("UICorner", { Name = "Corner", CornerRadius = UDim.new(1, 0) }, lbl)
			entry = { Label = lbl, Corner = crn, Kind = nil, X = nil, Y = nil, Vis = true, SirenRed = nil }
			blipPool[i] = entry
		end
		local node, c = entry.Label, entry.Corner
		local dx, dz = blip.X - origin.X, blip.Z - origin.Z
		local rx, ry = ((dx * -fz + dz * fx) / WORLD_RANGE) * RADAR_R, (-(dx * fx + dz * fz) / WORLD_RANGE) * RADAR_R
		local dist, clamp = math.sqrt(rx * rx + ry * ry), blip.Kind == "Crate" or blip.Kind == "Lab" or blip.Kind == "Cop" or blip.Kind == "Swat"
		if dist > RADAR_R and not clamp then
			if entry.Vis then entry.Vis = false; node.Visible = false end
		else
			if dist > RADAR_R then local s = RADAR_R / dist; rx *= s; ry *= s end
			local irx, iry = math.round(rx), math.round(ry)
			if not entry.Vis then entry.Vis = true; node.Visible = true end
			if irx ~= entry.X or iry ~= entry.Y then
				entry.X, entry.Y = irx, iry
				node.Position = UDim2.new(0.5, irx, 0.5, iry)
			end
			local kindChanged = entry.Kind ~= blip.Kind
			local isCop = blip.Kind == "Cop" or blip.Kind == "Swat"
			if kindChanged then
				entry.Kind = blip.Kind
				if blip.Kind == "Crate" then
					node.Size, node.BackgroundTransparency, node.Text, node.TextColor3 = UDim2.fromOffset(13, 13), 1, "★", COLORS.CrateGreen
				else
					local sz = if blip.Kind == "Lab" or blip.Kind == "Swat" then 9 elseif blip.Kind == "Cop" or blip.Kind == "Vehicle" then 7 else 5
					node.Size, node.BackgroundTransparency, node.Text = UDim2.fromOffset(sz, sz), 0, ""
					c.CornerRadius = if blip.Kind == "Lab" then UDim.new(0, 2) else UDim.new(1, 0)
					if not isCop then
						node.BackgroundColor3 = if blip.Kind == "Lab" then COLORS.LabCyan elseif blip.Kind == "Vehicle" then COLORS.VehicleYellow else COLORS.DummyGray
					end
				end
			end
			if isCop and (kindChanged or entry.SirenRed ~= sirenRed) then
				entry.SirenRed = sirenRed
				node.BackgroundColor3 = if sirenRed then COLORS.CopRed else COLORS.CopBlue
			end
		end
	end
	for i = #latestBlips + 1, #blipPool do
		local entry = blipPool[i]
		if entry.Vis then entry.Vis = false; entry.Label.Visible = false end
	end
	if tetherPreview then
		if not tetherPreview.AttA:IsDescendantOf(Workspace) or not tetherPreview.AttB:IsDescendantOf(Workspace) then clearTetherPreview()
		else local p = 0.5 + 0.5 * math.sin(os.clock() * 9); tetherPreview.Beam.Width0, tetherPreview.Beam.Width1 = 0.2 + p * 0.08, 0.12 + p * 0.05 end
	end
end

local function handleToyFxEvent(kind: string, pos: Vector3, dir: Vector3?, extra: any?)
	if require(script.Parent.Parent.Effects.GravityBurst).play(kind,pos,dir,extra) then return end
	local uid = if Players.LocalPlayer then Players.LocalPlayer.UserId else -1
	local ownerId = if type(extra) == "table" and type(extra.OwnerUserId) == "number" then extra.OwnerUserId else nil
	local action = if type(extra) == "table" and type(extra.Action) == "string" then extra.Action else kind
	if action == "TetherPin" then if ownerId == nil or ownerId == uid then startTetherPreview(pos, extra) end; return
	elseif action == "TetherClear" then if ownerId == nil or ownerId == uid then clearTetherPreview() end; return
	elseif action == "TetherYank" then
		if ownerId == nil or ownerId == uid then clearTetherPreview() end
		local sP = if type(extra) == "table" and typeof(extra.StartPos) == "Vector3" then extra.StartPos else pos
		local eP = if type(extra) == "table" and typeof(extra.EndPos) == "Vector3" then extra.EndPos else pos + v3(0, 4, 0)
		local pA = ToyFxSpawner.spawnBeamPair(sP, eP, cs(rgb(255, 240, 110), rgb(255, 185, 30)), cs(rgb(255, 210, 60)), 0.36, 0.55, 0.34, 4)
		if pA then TweenService:Create(pA, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(eP) }):Play() end
		ToyFxSpawner.spawnRing(sP, 1.4, 10.5, rgb(255, 224, 62), 0.32); return
	elseif action == "TetherLink" and ownerId == uid then clearTetherPreview() end
	ToyFxSpawner.spawn(kind, pos, dir, extra)
end

function MinimapAndToyFx.Init(_deps: RadarDeps?)
	if initialized then return end; initialized = true
	local player = Players.LocalPlayer; if not player then return end
	local gui: ScreenGui = mk("ScreenGui", { Name = "RagdollRadarUi", ResetOnSpawn = false, DisplayOrder = 10, IgnoreGuiInset = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local pill: Frame = mk("Frame", { Name = "TetherPinStatusPill", AnchorPoint = v2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -130), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), BackgroundColor3 = rgb(20, 24, 34), BackgroundTransparency = 0.08, BorderSizePixel = 0, Visible = false, ZIndex = 8 }, gui)
	mk("UICorner", { CornerRadius = UDim.new(0, 10) }, pill); mk("UIStroke", { Color = rgb(255, 215, 50), Thickness = 1.6, Transparency = 0.1 }, pill); mk("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, pill)
	mk("TextLabel", { Name = "StatusText", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), Font = Enum.Font.GothamBold, Text = TETHER_TEXT, TextSize = 12, TextColor3 = rgb(255, 232, 92), ZIndex = 9 }, pill)
	local sc: UIScale = mk("UIScale", {}, pill)
	local function syncScale() local cam = Workspace.CurrentCamera; if cam then sc.Scale = math.clamp(math.min(cam.ViewportSize.X / 1280, cam.ViewportSize.Y / 720), 0.65, 1.1) end end
	syncScale(); if Workspace.CurrentCamera then table.insert(connections, Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(syncScale)) end
	screenGui, uiRefs, tetherPill = gui, RadarUiBuilder.build(gui, connections), pill
	table.insert(connections, player.CharacterRemoving:Connect(clearTetherPreview))
	table.insert(connections, Remotes.get(Remotes.Names.MinimapSyncEvent).OnClientEvent:Connect(function(blips: { Types.MinimapBlip }) latestBlips = if type(blips) == "table" then blips else {} end))
	table.insert(connections, Remotes.get(Remotes.Names.WantedSyncEvent).OnClientEvent:Connect(function(stars: number, _heat: number, label: string)
		wantedStars = math.clamp(math.floor(stars or 0), 0, 5); if not uiRefs then return end; uiRefs.WantedBanner.Visible = wantedStars > 0
		if wantedStars > 0 then uiRefs.WantedLabel.Text = string.rep("★", wantedStars) .. " " .. (if label and #label > 0 then string.upper(label) else (GameConfig.Wanted.ThreatLabels[wantedStars] or "WANTED")) end
	end))
	table.insert(connections, Remotes.get(Remotes.Names.ToyFxEvent).OnClientEvent:Connect(handleToyFxEvent))
	table.insert(connections, RunService.RenderStepped:Connect(updateRadarFrame))
end

function MinimapAndToyFx.Destroy()
	initialized = false; clearTetherPreview()
	for _, conn in connections do conn:Disconnect() end
	table.clear(connections); table.clear(latestBlips); table.clear(blipPool)
	lastNorthX, lastNorthY, lastWantedSiren = math.huge, math.huge, nil
	if screenGui then screenGui:Destroy(); screenGui = nil end
	uiRefs, tetherPill = nil, nil; ToyFxSpawner.cleanup()
end

return MinimapAndToyFx
