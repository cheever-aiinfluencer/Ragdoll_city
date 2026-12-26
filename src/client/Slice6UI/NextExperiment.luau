--!strict
-- Reuse the finished mission card for one optional experiment, without adding an eighth step.
local shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(shared.AlchemyCatalog)
local Types = require(shared.Types)
local Lab = require(script.Parent.Parent.Slice4UI.AlchemyCodexUi)
local Modal = require(script.Parent.Parent.UI.ModalManager)
local colors = require(script.Parent.Parent.UI.UiTheme).Colors

local function suggest(): Types.MutationRecipe?
	for _, pair in { { "Bouncy", "Helium" }, { "Cryo", "Fire" }, { "Tiny", "Bouncy" } } do
		local recipe = Catalog.ResolveRecipe(pair :: { Types.SerumId })
		if recipe and not Lab.HasDiscovered(recipe.Id) then
			return recipe
		end
	end
	return nil
end

return function(card: Frame, title: TextLabel, hint: TextLabel, detail: TextLabel, button: TextButton)
	local preview: Types.MutationRecipe? = nil
	local function show()
		local recipe = suggest()
		if not recipe then return end
		preview = recipe
		title.Text = "Try " .. recipe.Name
		hint.Text = table.concat(recipe.Ingredients, " + ")
		detail.Text = "Optional • Preview in mixer"
		button.Text, button.TextColor3 = "LOAD", colors.PanelBg
		button.BackgroundColor3, button.BackgroundTransparency = colors.SlowMoCyan, 0
		card.Visible = true
		task.delay(20, function()
			if card.Parent and preview == recipe then
				preview, card.Visible = nil, false
			end
		end)
	end
	local function activate()
		local recipe = preview
		if not recipe or Modal.IsAnyOpen() then return end
		preview, card.Visible = nil, false
		Lab.Preview(recipe)
	end
	return show, activate
end
