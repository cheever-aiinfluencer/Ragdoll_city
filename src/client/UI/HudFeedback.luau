--!strict
local TweenService = game:GetService("TweenService")
local View = require(script.Parent.Parent.Physics.PresentationView)
local Audio = require(script.Parent.Parent.Audio.AudioMixController)
local Feedback = {}

function Feedback.motion()
	return View.allowMotion(true)
end

function Feedback.cash(label: TextLabel, target: number, formatMoney: (number) -> string)
	local previous = label:GetAttribute("Balance")
	if previous == target then
		return
	end
	label:SetAttribute("Balance", target)
	local counter = label:FindFirstChildOfClass("NumberValue")
	if not counter then
		counter = Instance.new("NumberValue")
		counter.Name, counter.Value, counter.Parent = "CashRoll", target, label
		label.Text = formatMoney(target)
		counter.Changed:Connect(function(value)
			label.Text = formatMoney(math.round(value))
		end)
		return
	end
	if previous and target > previous then
		Audio.reward()
	end
	-- A replacement tween starts at the displayed value and cancels the old target.
	TweenService:Create(
		counter,
		TweenInfo.new(if Feedback.motion() then 0.32 else 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = target }
	):Play()
end

function Feedback.star(star: GuiObject, lit: boolean)
	if star:GetAttribute("Lit") == lit then
		return
	end
	star:SetAttribute("Lit", lit)
	local scale = star:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = star
	end
	local animate = lit and Feedback.motion()
	scale.Scale = if animate then 1.35 else 1
	TweenService:Create(
		scale,
		TweenInfo.new(if animate then 0.18 else 0, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end
return Feedback
