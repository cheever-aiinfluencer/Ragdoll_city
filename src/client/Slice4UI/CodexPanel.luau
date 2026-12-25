--!strict
-- Machined Grey-Steel Mutation Codex tab builder (segmented discovery meter + 22-specimen dossier grid).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared:WaitForChild("CustomAssetIds"))
local Types = require(Shared:WaitForChild("Types"))
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local SteelWidgets = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("SteelWidgets"))

type SerumDef = { Name: string, Color: Color3, VoicePitch: number, Scale: number }

export type CodexTabHandle = {
	Refresh: (discovered: { [string]: boolean }, totalCount: number, recentId: string?, milestones: { number }) -> (),
}

local Theme = UiKit.Theme
local SERUMS = AlchemyCatalog.Serums :: { [string]: SerumDef }

local CodexPanel = {}

function CodexPanel.ToDiscoveryMap(discoveredIds: any): ({ [string]: boolean }, number)
	local map: { [string]: boolean } = {}
	if typeof(discoveredIds) == "table" then
		for k, v in discoveredIds do
			if typeof(v) == "string" then
				map[v] = true
			elseif typeof(k) == "string" and v == true then
				map[k] = true
			end
		end
	end
	local count = 0
	for _, r in AlchemyCatalog.Recipes do
		if map[r.Id] then
			count += 1
		end
	end
	return map, count
end

function CodexPanel.BuildCodexTab(parent: Frame): CodexTabHandle
	local banner = UiKit.Frame(parent, "MilestoneBanner", UDim2.new(1, 0, 0, 74), UDim2.fromOffset(0, 0), Theme.BgSlot, 0.2)
	UiKit.Corner(banner, 10)
	UiKit.Stroke(banner, Theme.NeonCyan, 1.2, 0.35)
	UiKit.Padding(banner, 6, 10, 6, 10)

	UiKit.Label(banner, "Title", "RESEARCH MILESTONES", UDim2.new(0.48, 0, 0, 16), UDim2.fromOffset(0, 0), 11, Theme.TextSoft, Enum.Font.GothamBlack)
	local countLbl = UiKit.Label(banner, "Count", "0 / 22 DISCOVERED", UDim2.new(0.52, 0, 0, 16), UDim2.fromScale(0.48, 0), 11, Theme.NeonCyan, Enum.Font.GothamBlack, Enum.TextXAlignment.Right)

	local progressBar = SteelWidgets.makeSegmentedBar(banner, 11, Theme.NeonCyan, UDim2.new(1, 0, 0, 8), UDim2.fromOffset(0, 20), 5)

	local mRow = UiKit.Frame(banner, "Pills", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 34), Theme.BgCard, 1)
	local mList = Instance.new("UIListLayout")
	mList.FillDirection = Enum.FillDirection.Horizontal
	mList.Padding = UDim.new(0, 6)
	mList.SortOrder = Enum.SortOrder.LayoutOrder
	mList.Parent = mRow

	local milestonePills: { { Frame: Frame, Label: TextLabel, Stroke: UIStroke, Count: number, Reward: number } } = {}
	for idx, m in AlchemyCatalog.Milestones do
		local pill = UiKit.Frame(mRow, "M_" .. m.Count, UDim2.new(0.25, -5, 1, 0), UDim2.new(), Theme.BgCardDim, 0.16)
		pill.LayoutOrder = idx
		UiKit.Corner(pill, 6)
		local pStroke = UiKit.Stroke(pill, Theme.StrokeMuted, 1.1, 0.45)
		local pLbl = UiKit.Label(pill, "Text", tostring(m.Count) .. " • $" .. tostring(m.RewardCash), UDim2.fromScale(1, 1), UDim2.new(), 11, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		table.insert(milestonePills, { Frame = pill, Label = pLbl, Stroke = pStroke, Count = m.Count, Reward = m.RewardCash })
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "RecipeScroll"
	scroll.Size = UDim2.new(1, 0, 1, -82)
	scroll.Position = UDim2.fromOffset(0, 82)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Theme.NeonCyan
	scroll.Selectable = true
	scroll.Parent = parent
	UiKit.Padding(scroll, 2, 8, 4, 0)

	local rGrid = Instance.new("UIGridLayout")
	local function reflow()
		rGrid.CellSize = if parent.AbsoluteSize.X < 466 then UDim2.new(1, -4, 0, 108) else UDim2.new(0.5, -4, 0, 108)
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)
	reflow()
	rGrid.CellPadding = UDim2.fromOffset(8, 8)
	rGrid.SortOrder = Enum.SortOrder.LayoutOrder
	rGrid.Parent = scroll

	local cards: { { Recipe: Types.MutationRecipe, Frame: Frame, Stroke: UIStroke } } = {}
	for idx, recipe in AlchemyCatalog.Recipes do
		local card = UiKit.Frame(scroll, "Recipe_" .. recipe.Id, UDim2.fromOffset(225, 108), UDim2.new(), Theme.BgCardDim, 0.18)
		card.LayoutOrder = idx
		UiKit.Corner(card, 10)
		local cStroke = UiKit.Stroke(card, Theme.StrokeMuted, 1.1, 0.45)
		UiKit.Padding(card, 8, 8, 8, 8)
		card.Selectable = true
		table.insert(cards, { Recipe = recipe, Frame = card, Stroke = cStroke })
	end

	local function refresh(discovered: { [string]: boolean }, totalCount: number, recentId: string?, milestones: { number })
		local found = 0
		for _, r in AlchemyCatalog.Recipes do
			if discovered[r.Id] then found += 1 end
		end
		local total = if totalCount > 0 then totalCount else #AlchemyCatalog.Recipes
		countLbl.Text = tostring(found) .. " / " .. tostring(total) .. " DISCOVERED"
		progressBar.SetRatio(found / math.max(1, total), Theme.NeonCyan)

		local claimed: { [number]: boolean } = {}
		for _, num in milestones do claimed[num] = true end
		for _, mp in milestonePills do
			local done = claimed[mp.Count] == true or found >= mp.Count
			mp.Frame.BackgroundColor3 = if done then Color3.fromRGB(22, 58, 48) else Theme.BgCardDim
			mp.Stroke.Color = if done then Theme.NeonGreen else Theme.StrokeMuted
			mp.Label.Text = (if done then "✓ " else "") .. tostring(mp.Count) .. " • $" .. tostring(mp.Reward)
			mp.Label.TextColor3 = if done then Theme.NeonGreen else Theme.TextMuted
		end

		for _, entry in cards do
			local card = entry.Frame
			local r = entry.Recipe
			local state = if discovered[r.Id] then (if recentId == r.Id then "New" else "Known") else "Hidden"
			if card:GetAttribute("RecipeState") == state then continue end
			card:SetAttribute("RecipeState", state)
			for _, child in card:GetChildren() do
				if not child:IsA("UICorner") and not child:IsA("UIStroke") and not child:IsA("UIPadding") then
					child:Destroy()
				end
			end

			if discovered[r.Id] then
				local isNew = recentId == r.Id
				card.BackgroundColor3 = Theme.BgCard:Lerp(r.Color, 0.14)
				entry.Stroke.Color = if isNew then Theme.NeonGold else r.Color
				entry.Stroke.Thickness = if isNew then 1.8 else 1.2
				entry.Stroke.Transparency = 0.2
				UiKit.Label(card, "Name", string.upper(r.Name), UDim2.new(1, -42, 0, 22), UDim2.new(), 14, r.Color:Lerp(Theme.TextBright, 0.4), Enum.Font.GothamBlack)
				if isNew then
					SteelWidgets.makeBadgePill(card, "NEW", Theme.NeonGold, UDim2.fromOffset(38, 18), UDim2.new(1, -38, 0, 2), 6)
				end

				local ingRow = UiKit.Frame(card, "Ings", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 28), Theme.BgCard, 1)
				local iList = Instance.new("UIListLayout")
				iList.FillDirection = Enum.FillDirection.Horizontal
				iList.Padding = UDim.new(0, 4)
				iList.Parent = ingRow
				for _, sid in r.Ingredients do
					local sDef = SERUMS[sid]
					if sDef then
						local chip = UiKit.Frame(ingRow, "Chip_" .. sid, UDim2.new(1 / #r.Ingredients, -3, 1, 0), UDim2.new(), Theme.BgSlot:Lerp(sDef.Color, 0.26), 0.12)
						UiKit.Corner(chip, 5)
						UiKit.Stroke(chip, sDef.Color, 1, 0.45)
						UiKit.Label(chip, "T", string.upper(sDef.Name), UDim2.fromScale(1, 1), UDim2.new(), 11, Theme.TextBright, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
					end
				end

				local meta = string.format("%.2gx SZ  •  %.2gx VX  •  %s", r.Scale, r.VoicePitch, string.upper(r.EffectTag))
				UiKit.Label(card, "Tags", meta, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 62), 10, Theme.TextSoft, Enum.Font.GothamBold)
			else
				card.BackgroundColor3 = Theme.BgCardDim
				entry.Stroke.Color = Theme.StrokeMuted
				entry.Stroke.Thickness = 1.1
				local apex = r.EffectTag == "ApexBoss"
				local accent = if apex then Theme.NeonGold else Theme.NeonCyan
				local tile = UiKit.Frame(card, "Mystery", UDim2.fromOffset(64, 86), UDim2.fromOffset(0, 2), Theme.BgSlot, 0.08)
				UiKit.Corner(tile, 8)
				UiKit.Stroke(tile, accent, 1.1, 0.42)
				local image = Instance.new("ImageLabel")
				image.Name, image.Image = "Silhouette", Icons.GetIcon("HudIcons", "SpawnRagdoll") or ""
				image.BackgroundTransparency, image.ScaleType, image.ImageColor3 = 1, Enum.ScaleType.Fit, accent:Lerp(Theme.BgSlot, 0.65)
				image.Size, image.Position, image.Parent = UDim2.fromOffset(54, 54), UDim2.fromOffset(5, 4), tile
				UiKit.Label(tile, "Hidden", "???", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 60), 16, accent, Enum.Font.GothamBlack, Enum.TextXAlignment.Center)

				local need = if apex then "3-SERUM APEX BOSS" else tostring(#r.Ingredients) .. " SERUMS"
				SteelWidgets.makeBadgePill(card, need, accent, UDim2.new(1, -74, 0, 22), UDim2.fromOffset(74, 4), 5)

				local hint = UiKit.Label(card, "Hint", r.Hint, UDim2.new(1, -74, 0, 56), UDim2.fromOffset(74, 32), 12, Theme.TextSoft)
				hint.TextWrapped = true
				hint.TextYAlignment = Enum.TextYAlignment.Top
			end
		end
	end

	return { Refresh = refresh }
end

return table.freeze(CodexPanel)
