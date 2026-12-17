--!strict
local TweenService = game:GetService("TweenService")
local Motion = {}
local cancel: (() -> ())? = nil

function Motion.stop()
	if cancel then
		cancel()
	end
end

-- Reuse the responsive scale nearest the drawer root. Never resize its controls individually.
function Motion.play(target: GuiObject?, onClosed: (() -> ())?)
	Motion.stop()
	local scale: UIScale? = nil
	local node: Instance? = target
	while node and node:IsA("GuiObject") do
		scale = node:FindFirstChildOfClass("UIScale") or scale
		node = node.Parent
	end
	if not scale or not require(script.Parent.Parent.Physics.PresentationView).allowMotion(true) then
		if onClosed then
			onClosed()
		end
		return
	end
	local scaler = scale
	local base = scaler.Scale
	local panel = scaler.Parent :: GuiObject
	local interactive = panel.Interactable
	if onClosed then
		panel.Interactable = false
	else
		scaler.Scale = 0.97 * base
	end
	local duration = if onClosed then 0.11 else 0.165
	local direction = if onClosed then Enum.EasingDirection.In else Enum.EasingDirection.Out
	local tween = TweenService:Create(scaler, TweenInfo.new(duration, Enum.EasingStyle.Quad, direction), {
		Scale = if onClosed then base * 0.97 else base,
	})
	local function finish()
		if cancel ~= finish then
			return
		end
		cancel = nil
		tween:Cancel()
		if scaler.Parent then
			scaler.Scale = scaler:GetAttribute("ResponsiveScale") or base
			panel.Interactable = interactive
		end
	end
	cancel = finish
	tween.Completed:Once(function()
		if cancel ~= finish then
			return
		end
		finish()
		if onClosed then
			onClosed()
		end
	end)
	tween:Play()
end
return Motion
