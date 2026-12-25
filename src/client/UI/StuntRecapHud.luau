--!strict
-- Compact machined steel-glass Stunt Recap & optional one-tap Solo Retry / Co-op Rematch pill.
-- Respects Reduced Motion, active modals, mobile/driving viewports, and server timestamps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Theme = require(script.Parent.UiTheme)
local View = require(script.Parent.Parent.Physics.PresentationView)
local Mix = require(script.Parent.Parent.Audio.AudioMixController)

local C = Theme.Colors

return function(gui: ScreenGui, connections: { RBXScriptConnection })
	local player = Players.LocalPlayer
	if not player then return function() end end

	local card = Theme.makePanel(gui, UDim2.fromOffset(328, 50), UDim2.new(0.5, 0, 0, 58), C.PanelBg, 0.14, 11)
	card.Name, card.AnchorPoint, card.Visible, card.ZIndex = "StuntRecapCard", Vector2.new(0.5, 0), false, 13
	local stroke: UIStroke = if type((Theme :: any).applyGlass) == "function"
		then Theme.applyGlass(card, C.AccentGold, {
			CornerRadius = 11,
			StrokeThickness = 1.4,
			Transparency = 0.16,
			SheenPeriod = 5.4,
		})
		else Theme.addStroke(card, C.AccentGold, 1.4, 0.2)
	local scale = Instance.new("UIScale")
	scale.Parent = card

	local darkBg = C.SteelDark or C.PanelBg
	local accentBar = Instance.new("Frame")
	accentBar.Size, accentBar.Position = UDim2.new(0, 3, 1, -14), UDim2.fromOffset(6, 7)
	accentBar.BackgroundColor3, accentBar.BorderSizePixel, accentBar.ZIndex = C.AccentGold, 0, 15
	accentBar.Parent = card
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius, barCorner.Parent = UDim.new(0, 2), accentBar

	local title = Theme.makeLabel(card, "", 13, true, C.AccentGold)
	title.Name, title.Font, title.TextTruncate = "RecapTitle", Enum.Font.GothamBlack, Enum.TextTruncate.AtEnd
	title.Position, title.Size, title.ZIndex = UDim2.fromOffset(15, 6), UDim2.new(1, -144, 0, 18), 15

	local meta = Theme.makeLabel(card, "", 10, true, C.TextMuted)
	meta.Name, meta.TextTruncate = "RecapMeta", Enum.TextTruncate.AtEnd
	meta.Position, meta.Size, meta.ZIndex = UDim2.fromOffset(15, 25), UDim2.new(1, -144, 0, 16), 15

	local actionBtn = Theme.makeButton(card, "RETRY", C.CashGreen, UDim2.fromOffset(96, 30), 11, 8)
	actionBtn.Name, actionBtn.AnchorPoint, actionBtn.Position, actionBtn.ZIndex = "RematchBtn", Vector2.new(1, 0.5), UDim2.new(1, -34, 0.5, 0), 15
	actionBtn.TextColor3, actionBtn.TextScaled = darkBg, true
	local btnLimit = Instance.new("UITextSizeConstraint")
	btnLimit.MinTextSize, btnLimit.MaxTextSize, btnLimit.Parent = 8, 11, actionBtn
	Theme.addPadding(actionBtn, 4, 2)

	local closeBtn = Theme.makeButton(card, "×", darkBg, UDim2.fromOffset(22, 22), 13, 6)
	closeBtn.Name, closeBtn.AnchorPoint, closeBtn.Position, closeBtn.ZIndex = "DismissBtn", Vector2.new(1, 0.5), UDim2.new(1, -7, 0.5, 0), 15
	closeBtn.TextColor3 = C.TextMuted

	local lastClickAt, lastToken, lastCheerSeq = 0, -1, 0
	local dismissedToken = -1
	local currentOfferId: string? = nil

	table.insert(connections, actionBtn.Activated:Connect(function()
		local offerId = currentOfferId
		if not offerId or os.clock() - lastClickAt < 0.8 then return end
		lastClickAt = os.clock()
		Remotes.get(Remotes.Names.RequestCoopAction):FireServer("TriggerStuntRematch", { OfferId = offerId })
	end))

	table.insert(connections, closeBtn.Activated:Connect(function()
		if os.clock() - lastClickAt < 0.4 then return end
		lastClickAt = os.clock()
		dismissedToken = lastToken
		local offerId = currentOfferId
		if offerId then
			Remotes.get(Remotes.Names.RequestCoopAction):FireServer("CancelStuntRematch", { OfferId = offerId })
		end
		card.Visible = false
	end))

	local function onCheerChanged()
		local seq = player:GetAttribute("StuntCheerSeq")
		if type(seq) ~= "number" or seq <= lastCheerSeq then return end
		lastCheerSeq = seq
		local tier = player:GetAttribute("StuntCheerTier")
		Mix.cheer(if type(tier) == "number" then tier else 1, not View.allowMotion(true))
	end
	table.insert(connections, player:GetAttributeChangedSignal("StuntCheerSeq"):Connect(onCheerChanged))

	local function render(modalOpen: boolean, compact: boolean, driving: boolean, size: Vector2, hasChain: boolean, hasClock: boolean)
		if not gui.Parent then return end
		local now = workspace:GetServerTimeNow()
		local recapUntil = player:GetAttribute("StuntRecapUntil")
		local rematchUntil = player:GetAttribute("StuntRematchUntil")
		local offerId = player:GetAttribute("StuntRematchId")
		local token = player:GetAttribute("StuntRecapToken")
		local tokenNum = if type(token) == "number" then token else 0

		local hasOffer = type(offerId) == "string" and offerId ~= "" and type(rematchUntil) == "number" and rematchUntil > now
		local hasRecap = type(recapUntil) == "number" and recapUntil > now
		local visible = not modalOpen and (hasRecap or hasOffer) and tokenNum ~= dismissedToken

		if not visible then
			currentOfferId = nil
			card.Visible = false
			return
		end

		currentOfferId = if hasOffer then offerId :: string else nil
		local rawTitle = player:GetAttribute("StuntRecapTitle")
		local rawMeta = player:GetAttribute("StuntRecapMeta")
		local rawLabel = player:GetAttribute("StuntRematchLabel")
		local isReady = player:GetAttribute("StuntRematchReady") == true

		title.Text = if type(rawTitle) == "string" and rawTitle ~= "" then rawTitle else "STUNT COMPLETE!"
		if hasOffer and type(rematchUntil) == "number" then
			local remSec = math.max(0, math.ceil(rematchUntil - now))
			local baseMeta = if type(rawMeta) == "string" and rawMeta ~= "" then rawMeta else "Stunt cleared"
			meta.Text = string.format("%s • %ds", baseMeta, remSec)
		else
			meta.Text = if type(rawMeta) == "string" then rawMeta else ""
		end

		actionBtn.Visible = hasOffer
		local isCoopLabel = type(rawLabel) == "string" and (string.find(rawLabel, "REMATCH", 1, true) ~= nil or string.find(rawLabel, "WAITING", 1, true) ~= nil)
		if hasOffer then
			actionBtn.Text = if type(rawLabel) == "string" and rawLabel ~= "" then rawLabel else "RETRY STUNT"
			actionBtn.BackgroundColor3 = if isReady then C.PanelLight elseif isCoopLabel then C.SlowMoCyan else C.CashGreen
			actionBtn.TextColor3 = if isReady then C.TextMuted else darkBg
			actionBtn.AutoButtonColor = not isReady
		end
		accentBar.BackgroundColor3 = if isCoopLabel then C.SlowMoCyan else C.AccentGold
		if type((Theme :: any).applyGlass) ~= "function" then
			stroke.Color = if isCoopLabel then C.SlowMoCyan else C.AccentGold
		end

		local cardW = if compact then math.min(276, math.max(216, size.X - 30)) else 334
		local cardH = if compact then 46 else 50
		local topY = if compact
			then (if driving then 52 elseif hasChain then 74 else 52)
			else (if hasChain then 86 elseif hasClock then 58 else 14)
		card.Size = UDim2.fromOffset(cardW, cardH)
		card.Position = UDim2.new(0.5, 0, 0, topY)
		local rightPad = if hasOffer then 140 else 42
		title.Size = UDim2.new(1, -rightPad, 0, if compact then 16 else 18)
		meta.Size = UDim2.new(1, -rightPad, 0, 15)
		meta.Position = UDim2.fromOffset(15, if compact then 23 else 26)

		local isNewToken = tokenNum ~= lastToken
		if isNewToken then
			lastToken = tokenNum
			if View.allowMotion(true) then
				scale.Scale = 0.88
				TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			else
				scale.Scale = 1
			end
		end
		card.Visible = true
	end

	return render
end
