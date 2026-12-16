--!strict
-- Local-only cameos. Copy clothing onto the existing rig, never replace heads or joints.
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local function dress(m: Model, friend: any)
	local desc = Players:GetHumanoidDescriptionFromUserIdAsync(friend.Id)
	local clothes = Instance.new("HumanoidDescription")
	clothes.Shirt, clothes.Pants = desc.Shirt, desc.Pants
	desc:Destroy()
	local sample = Players:CreateHumanoidModelFromDescriptionAsync(clothes, Enum.HumanoidRigType.R15)
	clothes:Destroy()
	if m.Parent then
		for _, obj in sample:GetChildren() do
			if obj:IsA("Shirt") or obj:IsA("Pants") then
				local prev = m:FindFirstChildOfClass(obj.ClassName)
				if prev then
					prev:Destroy()
				end
				obj.Parent = m
			end
		end
	end
	sample:Destroy()
end
local function cameo(m: Model, friend: any)
	local head = m:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "FriendCameo"
	tag.Size = UDim2.fromOffset(154, 25)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	tag.MaxDistance = 38
	tag.Parent = head
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextSize = 13
	text.BackgroundColor3 = Color3.fromRGB(17, 24, 37)
	text.BackgroundTransparency = 0.15
	text.TextColor3 = Color3.fromRGB(130, 247, 218)
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Text = (friend.DisplayName or friend.Username) .. " • NPC"
	text.Parent = tag
	Instance.new("UICorner", text).CornerRadius = UDim.new(0, 9)
	pcall(dress, m, friend)
end
return function()
	local folder = workspace:WaitForChild("Dummies", 12)
	if not folder or lp.UserId <= 0 then
		return
	end
	local ok, list = pcall(function()
		return Players:GetFriendsAsync(lp.UserId):GetCurrentPage()
	end)
	if not ok or #list == 0 then
		return
	end
	local ordered = {}
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Zone") == "Street" and m:GetAttribute("Archetype") == "Coward" then
			if m:GetAttribute("CityGreeter") == lp.UserId then
				table.insert(ordered, 1, m)
			else
				table.insert(ordered, m)
			end
		end
	end
	for i = 1, math.min(3, #list, #ordered) do
		task.spawn(cameo, ordered[i], list[i])
	end
end
