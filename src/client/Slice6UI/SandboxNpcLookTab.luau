--!strict
-- Pass B NPC Look Customizer tab with live 2D silhouette preview (Body, Face, Outfit Accent, Blood Color).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UiTheme"))

export type NpcLookTabHandle = {
	Refresh: (state: Types.SandboxSettingsSnapshot) -> (),
}

local C = UiTheme.Colors

local BODY_OPTS: { Types.NpcBodyStyle } = { "Man", "Blocky", "Woman", "Mixed" }
local FACE_OPTS: { Types.NpcFaceStyle } = { "Man", "Woman", "Mixed", "Classic" }
local ACCENT_OPTS: { { Id: string, Label: string, Color: Color3 } } = {
	{ Id = "Default", Label = "Def", Color = Color3.fromRGB(228, 232, 240) },
	{ Id = "Crimson", Label = "Red", Color = Color3.fromRGB(196, 46, 58) },
	{ Id = "Cobalt", Label = "Blu", Color = Color3.fromRGB(48, 108, 212) },
	{ Id = "Emerald", Label = "Grn", Color = Color3.fromRGB(44, 168, 102) },
	{ Id = "Amber", Label = "Amb", Color = Color3.fromRGB(224, 154, 42) },
	{ Id = "Violet", Label = "Vio", Color = Color3.fromRGB(142, 82, 216) },
	{ Id = "Slate", Label = "Slt", Color = Color3.fromRGB(68, 78, 96) },
}
local BLOOD_OPTS: { { Id: string, Color: Color3 } } = {
	{ Id = "Red", Color = Color3.fromRGB(215, 36, 48) },
	{ Id = "Purple", Color = Color3.fromRGB(168, 72, 245) },
	{ Id = "Cyan", Color = Color3.fromRGB(56, 216, 255) },
	{ Id = "Lime", Color = Color3.fromRGB(82, 224, 92) },
	{ Id = "Gold", Color = Color3.fromRGB(245, 194, 48) },
}

local FACE_GLYPHS: { [string]: string } = {
	Man = "B|",
	Woman = "^.^",
	Mixed = "o_o",
	Classic = ":)",
}

local BODY_PROPS: { [string]: { torsoW: number, waistW: number, armW: number, radius: number } } = {
	Man = { torsoW = 54, waistW = 46, armW = 15, radius = 6 },
	Blocky = { torsoW = 52, waistW = 52, armW = 16, radius = 2 },
	Woman = { torsoW = 40, waistW = 34, armW = 12, radius = 9 },
	Mixed = { torsoW = 48, waistW = 44, armW = 14, radius = 6 },
}

local SandboxNpcLookTab = {}

local function constrainText(obj: TextLabel | TextButton, minSz: number, maxSz: number, padX: number?)
	obj.TextScaled = true
	obj.TextTruncate = Enum.TextTruncate.AtEnd
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize, tc.MaxTextSize, tc.Parent = minSz, maxSz, obj
	if padX and padX > 0 then UiTheme.addPadding(obj, padX, 0) end
end

local function setSelected(btn: TextButton, selected: boolean, fillSelected: Color3?, fillIdle: Color3?)
	if fillSelected and fillIdle then
		btn.BackgroundColor3 = if selected then fillSelected else fillIdle
	end
	local stroke = btn:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if selected then C.SlowMoCyan else Color3.fromRGB(255, 255, 255)
		stroke.Thickness = if selected then 2 else 1
		stroke.Transparency = if selected then 0 else 0.78
	end
end

local function makeSection(parent: Instance, title: string, height: number, order: number): Frame
	local box = UiTheme.makePanel(parent, UDim2.new(1, 0, 0, height), nil, C.PanelLight, 0.24, 9)
	box.LayoutOrder, box.ZIndex = order, 5
	UiTheme.addStroke(box, C.PanelStroke, 1, 0.48)
	UiTheme.addPadding(box, 8, 5)
	local lbl = UiTheme.makeLabel(box, title, 10, true, C.TextMuted)
	lbl.Size, lbl.ZIndex = UDim2.new(1, 0, 0, 14), 6
	constrainText(lbl, 9, 11)
	return box
end

function SandboxNpcLookTab.Build(
	parent: Frame,
	connections: { RBXScriptConnection },
	onRuleChange: (ruleKey: string, value: any) -> ()
): NpcLookTabHandle
	-- Left Live Preview Chamber
	local preview = UiTheme.makePanel(parent, UDim2.new(0, 142, 1, 0), UDim2.fromOffset(0, 0), C.SteelDark, 0.14, 11)
	preview.ZIndex = 5
	UiTheme.addStroke(preview, C.SlowMoCyan, 1.25, 0.36)
	UiTheme.addPadding(preview, 8, 8)

	local pvTitle = UiTheme.makeLabel(preview, "SPECIMEN PREVIEW", 10, true, C.SlowMoCyan)
	pvTitle.Size, pvTitle.TextXAlignment, pvTitle.ZIndex = UDim2.new(1, 0, 0, 14), Enum.TextXAlignment.Center, 6
	constrainText(pvTitle, 8, 10)

	local stage = UiTheme.makePanel(preview, UDim2.new(1, 0, 0, 184), UDim2.fromOffset(0, 20), C.PanelBg, 0.25, 8)
	stage.ZIndex = 6
	UiTheme.addStroke(stage, C.PanelStroke, 1, 0.5)
	local head = UiTheme.makePanel(stage, UDim2.fromOffset(36, 36), UDim2.new(0.5, 0, 0, 12), Color3.fromRGB(238, 240, 244), 0, 9)
	head.AnchorPoint = Vector2.new(0.5, 0)
	local faceLbl = UiTheme.makeLabel(head, ":)", 14, true, Color3.fromRGB(26, 30, 38))
	faceLbl.Size, faceLbl.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center

	local torso = UiTheme.makePanel(stage, UDim2.fromOffset(48, 44), UDim2.new(0.5, 0, 0, 52), Color3.fromRGB(228, 232, 240), 0, 6)
	torso.AnchorPoint = Vector2.new(0.5, 0)
	local waist = UiTheme.makePanel(stage, UDim2.fromOffset(44, 16), UDim2.new(0.5, 0, 0, 94), Color3.fromRGB(212, 218, 228), 0, 5)
	waist.AnchorPoint = Vector2.new(0.5, 0)
	local leftArm = UiTheme.makePanel(stage, UDim2.fromOffset(14, 54), UDim2.new(0.5, -34, 0, 53), Color3.fromRGB(210, 216, 226), 0, 5)
	leftArm.AnchorPoint = Vector2.new(0.5, 0)
	local rightArm = UiTheme.makePanel(stage, UDim2.fromOffset(14, 54), UDim2.new(0.5, 34, 0, 53), Color3.fromRGB(210, 216, 226), 0, 5)
	rightArm.AnchorPoint = Vector2.new(0.5, 0)
	local leftLeg = UiTheme.makePanel(stage, UDim2.fromOffset(18, 56), UDim2.new(0.5, -11, 0, 114), Color3.fromRGB(232, 236, 242), 0, 4)
	leftLeg.AnchorPoint = Vector2.new(0.5, 0)
	local rightLeg = UiTheme.makePanel(stage, UDim2.fromOffset(18, 56), UDim2.new(0.5, 11, 0, 114), Color3.fromRGB(232, 236, 242), 0, 4)
	rightLeg.AnchorPoint = Vector2.new(0.5, 0)

	local summaryLbl = UiTheme.makeLabel(preview, "Mixed · Mixed", 11, true, C.TextMain)
	summaryLbl.Size, summaryLbl.Position = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 212)
	summaryLbl.TextXAlignment = Enum.TextXAlignment.Center
	constrainText(summaryLbl, 9, 11)

	local bloodRow = UiTheme.makePanel(preview, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 234), C.PanelLight, 0.3, 7)
	UiTheme.addPadding(bloodRow, 8, 4)
	local bloodDot = UiTheme.makePanel(bloodRow, UDim2.fromOffset(14, 14), UDim2.new(0, 0, 0.5, -7), Color3.fromRGB(215, 36, 48), 0, 7)
	UiTheme.addStroke(bloodDot, Color3.new(1, 1, 1), 1.2, 0.35)
	local bloodLbl = UiTheme.makeLabel(bloodRow, "Blood: Red", 11, true, C.TextMain)
	bloodLbl.Size, bloodLbl.Position = UDim2.new(1, -22, 1, 0), UDim2.fromOffset(22, 0)
	constrainText(bloodLbl, 9, 11)

	-- Right Selector Column
	local controls = UiTheme.makePanel(parent, UDim2.new(1, -150, 1, 0), UDim2.fromOffset(150, 0), nil, 1)
	controls.ZIndex = 5
	local list = Instance.new("UIListLayout")
	list.Padding, list.SortOrder, list.Parent = UDim.new(0, 7), Enum.SortOrder.LayoutOrder, controls

	local bodyBtns: { [string]: TextButton } = {}
	local bodyBox = makeSection(controls, "BODY SHAPE", 56, 1)
	local bodyRow = UiTheme.makePanel(bodyBox, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 18), nil, 1)
	local bList = Instance.new("UIListLayout")
	bList.FillDirection, bList.Padding, bList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), bodyRow
	for _, opt in BODY_OPTS do
		local btn = UiTheme.makeButton(bodyRow, opt, C.PanelBg, UDim2.new(0.25, -4, 1, 0), 11, 6)
		constrainText(btn, 9, 11, 3)
		bodyBtns[opt] = btn
		table.insert(connections, btn.Activated:Connect(function() onRuleChange("NpcBody", opt) end))
	end

	local faceBtns: { [string]: TextButton } = {}
	local faceBox = makeSection(controls, "FACE STYLE", 56, 2)
	local faceRow = UiTheme.makePanel(faceBox, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 18), nil, 1)
	local fList = Instance.new("UIListLayout")
	fList.FillDirection, fList.Padding, fList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), faceRow
	for _, opt in FACE_OPTS do
		local btn = UiTheme.makeButton(faceRow, opt, C.PanelBg, UDim2.new(0.25, -4, 1, 0), 11, 6)
		constrainText(btn, 9, 11, 3)
		faceBtns[opt] = btn
		table.insert(connections, btn.Activated:Connect(function() onRuleChange("NpcFace", opt) end))
	end

	local accentBtns: { [string]: TextButton } = {}
	local accentColorMap: { [string]: Color3 } = {}
	local accentBox = makeSection(controls, "OUTFIT ACCENT COLOR", 62, 3)
	local accentRow = UiTheme.makePanel(accentBox, UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 19), nil, 1)
	local aList = Instance.new("UIListLayout")
	aList.FillDirection, aList.Padding, aList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 4), accentRow
	for _, opt in ACCENT_OPTS do
		accentColorMap[opt.Id] = opt.Color
		local btn = UiTheme.makeButton(accentRow, opt.Label, opt.Color, UDim2.new(1 / #ACCENT_OPTS, -4, 1, 0), 10, 6)
		btn.TextColor3 = if opt.Id == "Default" or opt.Id == "Amber" then Color3.fromRGB(22, 26, 34) else C.TextMain
		constrainText(btn, 8, 10, 2)
		accentBtns[opt.Id] = btn
		table.insert(connections, btn.Activated:Connect(function() onRuleChange("OutfitAccent", opt.Id) end))
	end

	local bloodBtns: { [string]: TextButton } = {}
	local bloodColorMap: { [string]: Color3 } = {}
	local bloodBox = makeSection(controls, "BLOOD COLOR SWATCH", 62, 4)
	local bSwRow = UiTheme.makePanel(bloodBox, UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 19), nil, 1)
	local blList = Instance.new("UIListLayout")
	blList.FillDirection, blList.Padding, blList.Parent = Enum.FillDirection.Horizontal, UDim.new(0, 5), bSwRow
	for _, opt in BLOOD_OPTS do
		bloodColorMap[opt.Id] = opt.Color
		local btn = UiTheme.makeButton(bSwRow, opt.Id, opt.Color, UDim2.new(1 / #BLOOD_OPTS, -4, 1, 0), 11, 6)
		btn.TextColor3 = if opt.Id == "Cyan" or opt.Id == "Lime" or opt.Id == "Gold" then Color3.fromRGB(18, 22, 30) else C.TextMain
		constrainText(btn, 8, 11, 2)
		bloodBtns[opt.Id] = btn
		table.insert(connections, btn.Activated:Connect(function() onRuleChange("BloodColor", opt.Id) end))
	end

	local liveNote = UiTheme.makeLabel(controls, "Applies live to street ragdolls — updates faces & tint safely", 10, false, C.TextMuted)
	liveNote.LayoutOrder, liveNote.Size = 5, UDim2.new(1, 0, 0, 16)
	constrainText(liveNote, 8, 10)

	local function refresh(state: Types.SandboxSettingsSnapshot)
		local bp = BODY_PROPS[state.NpcBody] or BODY_PROPS.Mixed
		local shirtCol = accentColorMap[state.OutfitAccent] or accentColorMap.Default
		local armCol = shirtCol:Lerp(Color3.fromRGB(28, 32, 42), 0.22)
		torso.Size = UDim2.fromOffset(bp.torsoW, 44)
		waist.Size = UDim2.fromOffset(bp.waistW, 16)
		leftArm.Size, rightArm.Size = UDim2.fromOffset(bp.armW, 54), UDim2.fromOffset(bp.armW, 54)
		local armX = math.floor(bp.torsoW * 0.5 + bp.armW * 0.5 + 3)
		leftArm.Position, rightArm.Position = UDim2.new(0.5, -armX, 0, 53), UDim2.new(0.5, armX, 0, 53)
		torso.BackgroundColor3, waist.BackgroundColor3 = shirtCol, shirtCol:Lerp(Color3.fromRGB(20, 24, 34), 0.12)
		leftArm.BackgroundColor3, rightArm.BackgroundColor3 = armCol, armCol
		local tc = torso:FindFirstChildOfClass("UICorner")
		if tc then tc.CornerRadius = UDim.new(0, bp.radius) end

		faceLbl.Text = FACE_GLYPHS[state.NpcFace] or ":)"
		summaryLbl.Text = state.NpcBody .. " · " .. state.NpcFace
		local bCol = bloodColorMap[state.BloodColor] or bloodColorMap.Red
		bloodDot.BackgroundColor3 = bCol
		bloodLbl.Text = "Blood: " .. state.BloodColor

		for id, btn in bodyBtns do setSelected(btn, id == state.NpcBody, C.AccentBlue, C.PanelBg) end
		for id, btn in faceBtns do setSelected(btn, id == state.NpcFace, C.AccentPurple, C.PanelBg) end
		for id, btn in accentBtns do setSelected(btn, id == state.OutfitAccent, nil, nil) end
		for id, btn in bloodBtns do setSelected(btn, id == state.BloodColor, nil, nil) end
	end

	return { Refresh = refresh }
end

return SandboxNpcLookTab
