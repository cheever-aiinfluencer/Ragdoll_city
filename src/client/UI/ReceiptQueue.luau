--!strict
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Theme = require(script.Parent.UiTheme)
local Feedback = require(script.Parent.HudFeedback)
type Notice = { message: string, rank: number, time: number, amount: number?, count: number }

-- Merge explicit cash receipts only. Never add a purchase, trial or advertised prize to a payout.
local function gain(message: string): number?
	if message:find("−") or message:find("Claim") or message:find("Unlock") then
		return nil
	end
	return tonumber(message:match("%+%$(%d+)%s*Cash!$") or message:match("%+%$(%d+)$"))
end

return function(frame: Frame, label: TextLabel)
	local queue: { Notice } = {}
	local current: Notice? = nil
	local token = 0
	local function display(n: Notice)
		token += 1
		local id = token
		current = n
		frame.BackgroundColor3 = if n.rank == 3
			then Theme.Colors.ToastAlert
			elseif n.rank == 2 then Theme.Colors.ToastReward
			else Theme.Colors.ToastInfo
		local char = Players.LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seated = hum and hum.SeatPart ~= nil
		local dest = if seated then UDim2.new(0.5, 0, 1, -62) else UDim2.new(0.5, 0, 0, 58)
		frame.Position = dest + UDim2.fromOffset(0, if seated then 8 else -8)
		label.Text, frame.Visible = n.message, true
		TweenService:Create(frame, TweenInfo.new(if Feedback.motion() then 0.16 else 0), { Position = dest }):Play()
		task.delay(if n.rank == 1 then 1.6 else 2.2, function()
			if token ~= id or not frame.Parent then
				return
			end
			current = nil
			frame.Visible = false
			while #queue > 0 do
				local nextNotice = table.remove(queue, 1) :: Notice
				if nextNotice.rank > 1 or os.clock() - nextNotice.time < 3 then
					display(nextNotice)
					break
				end
			end
		end)
	end
	return function(message: string, accent: string)
		local rank = if accent == "Alert" or accent == "Warning" then 3 elseif accent == "Reward" then 2 else 1
		local now = os.clock()
		local amount = if rank == 2 then gain(message) else nil
		local n: Notice = { message = message, rank = rank, time = now, amount = amount, count = 1 }
		local active = current
		if not active or (rank > 1 and active.rank == 1) then
			display(n)
			return
		end
		local last = active
		for _, entry in queue do
			if entry.rank == 2 and entry.time > last.time then
				last = entry
			end
		end
		if amount and last.amount and now - last.time <= 0.35 then
			local total = amount + last.amount
			last.amount, last.count = total, last.count + 1
			last.message = string.format("+$%d  •  %d rewards", total, last.count)
			if last == active then
				label.Text = last.message
			end
			return
		end
		if active.message == message and not amount then
			return
		end
		local index = #queue + 1
		for i, entry in queue do
			if entry.rank < rank then
				index = i
				break
			end
		end
		table.insert(queue, index, n)
		if #queue > 4 then
			table.remove(queue)
		end
	end
end
