--!strict
-- Mutation Codex tab builder (milestone banner + 22-recipe scrollable grid).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local AlchemyCatalog = require(Shared:WaitForChild("AlchemyCatalog"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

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
	local banner = UiKit.Frame(parent, "MilestoneBanner", UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 0), Theme.BgCard)
	UiKit.Corner(banner, 8)
	UiKit.Stroke(banner, Theme.NeonPurple, 1.3, 0.25)
	UiKit.Padding(banner, 4, 8, 5, 8)

	UiKit.Label(banner, "Title", "CODEX MILESTONES", UDim2.new(0.52, 0, 0, 14), UDim2.fromOffset(0, 0), 10, Theme.TextSoft, Enum.Font.GothamBold)
	local countLbl = UiKit.Label(banner, "Count", "0 / 22 DISCOVERED", UDim2.new(0.48, 0, 0, 14), UDim2.fromScale(0.52, 0), 10, Theme.NeonCyan, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

	local mRow = UiKit.Frame(banner, "Pills", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 18), Theme.BgCard, 1)
	local mList = Instance.new("UIListLayout")
	mList.FillDirection = Enum.FillDirection.Horizontal
	mList.Padding = UDim.new(0, 5)
	mList.SortOrder = Enum.SortOrder.LayoutOrder
	mList.Parent = mRow

	local milestonePills: { { Frame: Frame, Label: TextLabel, Stroke: UIStroke, Count: number, Reward: number } } = {}
	for idx, m in AlchemyCatalog.Milestones do
		local pill = UiKit.Frame(mRow, "M_" .. m.Count, UDim2.new(0.25, -4, 1, 0), UDim2.new(), Theme.BgSlot)
		pill.LayoutOrder = idx
		UiKit.Corner(pill, 5)
		local pStroke = UiKit.Stroke(pill, Theme.StrokeMuted, 1.1)
		local pLbl = UiKit.Label(pill, "Text", tostring(m.Count) .. " • $" .. tostring(m.RewardCash), UDim2.fromScale(1, 1), UDim2.new(), 10, Theme.TextMuted, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		table.insert(milestonePills, { Frame = pill, Label = pLbl, Stroke = pStroke, Count = m.Count, Reward = m.RewardCash })
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "RecipeScroll"
	scroll.Size = UDim2.new(1, 0, 1, -56)
	scroll.Position = UDim2.fromOffset(0, 56)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Theme.NeonCyan
	scroll.Parent = parent
	UiKit.Padding(scroll, 2, 8, 4, 0)

	local rGrid = Instance.new("UIGridLayout")
	rGrid.CellSize = UDim2.new(0.5, -4, 0, 72)
	rGrid.CellPadding = UDim2.fromOffset(6, 6)
	rGrid.SortOrder = Enum.SortOrder.LayoutOrder
	rGrid.Parent = scroll

	local cards: { { Recipe: Types.MutationRecipe, Frame: Frame, Stroke: UIStroke } } = {}
	for idx, recipe in AlchemyCatalog.Recipes do
		local card = UiKit.Frame(scroll, "Recipe_" .. recipe.Id, UDim2.fromOffset(160, 72), UDim2.new(), Theme.BgCardDim)
		card.LayoutOrder = idx
		UiKit.Corner(card, 7)
		local cStroke = UiKit.Stroke(card, Theme.StrokeMuted, 1.2)
		UiKit.Padding(card, 5, 6, 5, 6)
		table.insert(cards, { Recipe = recipe, Frame = card, Stroke = cStroke })
	end

	local function refresh(discovered: { [string]: boolean }, totalCount: number, recentId: string?, milestones: { number })
		local found = 0
		for _, r in AlchemyCatalog.Recipes do
			if discovered[r.Id] then
				found += 1
			end
		end
		local total = if totalCount > 0 then totalCount else #AlchemyCatalog.Recipes
		countLbl.Text = tostring(found) .. " / " .. tostring(total) .. " DISCOVERED"

		local claimed: { [number]: boolean } = {}
		for _, num in milestones do
			claimed[num] = true
		end
		for _, mp in milestonePills do
			local done = claimed[mp.Count] == true or found >= mp.Count
			mp.Frame.BackgroundColor3 = if done then Color3.fromRGB(24, 62, 50) else Theme.BgSlot
			mp.Stroke.Color = if done then Theme.NeonGreen else Theme.StrokeMuted
			mp.Label.Text = (if done then "✓ " else "") .. tostring(mp.Count) .. " • $" .. tostring(mp.Reward)
			mp.Label.TextColor3 = if done then Theme.NeonGreen else Theme.TextMuted
		end

		for _, entry in cards do
			local card = entry.Frame
			local r = entry.Recipe
			for _, child in card:GetChildren() do
				if not child:IsA("UICorner") and not child:IsA("UIStroke") and not child:IsA("UIPadding") then
					child:Destroy()
				end
			end

			if discovered[r.Id] then
				local isNew = recentId == r.Id
				card.BackgroundColor3 = Theme.BgCard:Lerp(r.Color, 0.18)
				entry.Stroke.Color = if isNew then Theme.NeonGold else r.Color
				entry.Stroke.Thickness = if isNew then 2.0 else 1.4
				UiKit.Label(card, "Name", r.Name, UDim2.new(1, -28, 0, 16), UDim2.fromOffset(0, 0), 11, r.Color, Enum.Font.GothamBold)
				if isNew then
					UiKit.Label(card, "New", "NEW", UDim2.fromOffset(28, 14), UDim2.new(1, -28, 0, 1), 9, Theme.NeonGold, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
				end

				local ingRow = UiKit.Frame(card, "Ings", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 20), Theme.BgCard, 1)
				local iList = Instance.new("UIListLayout")
				iList.FillDirection = Enum.FillDirection.Horizontal
				iList.Padding = UDim.new(0, 3)
				iList.Parent = ingRow
				for _, sid in r.Ingredients do
					local sDef = SERUMS[sid]
					if sDef then
						local chip = UiKit.Frame(ingRow, "Chip_" .. sid, UDim2.fromOffset(48, 16), UDim2.new(), Theme.BgSlot:Lerp(sDef.Color, 0.32))
						UiKit.Corner(chip, 4)
						UiKit.Label(chip, "T", sDef.Name, UDim2.fromScale(1, 1), UDim2.new(), 9, Theme.TextBright, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
					end
				end

				local meta = string.format("%.2gx Sz • %.2gx Vx • %s", r.Scale, r.VoicePitch, r.EffectTag)
				UiKit.Label(card, "Tags", meta, UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 44), 9, Theme.TextSoft)
			else
				card.BackgroundColor3 = Theme.BgCardDim
				entry.Stroke.Color = Theme.StrokeMuted
				entry.Stroke.Thickness = 1.1
				UiKit.Label(card, "Hidden", "???", UDim2.new(0.5, 0, 0, 18), UDim2.fromOffset(0, 0), 13, Theme.TextMuted, Enum.Font.GothamBold)
				UiKit.Label(card, "Need", tostring(#r.Ingredients) .. " Serums", UDim2.new(0.5, 0, 0, 16), UDim2.new(0.5, 0, 0, 1), 9, Theme.TextMuted, Enum.Font.GothamMedium, Enum.TextXAlignment.Right)
				local hint = UiKit.Label(card, "Hint", r.Hint, UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 22), 10, Theme.TextSoft)
				hint.TextWrapped = true
				hint.TextYAlignment = Enum.TextYAlignment.Top
			end
		end
	end

	return { Refresh = refresh }
end

return table.freeze(CodexPanel)
