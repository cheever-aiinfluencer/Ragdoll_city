--!strict
local active:{[BillboardGui]:{head:BasePart,priority:number}}={}
local running=false
local function refresh()
	local camera=workspace.CurrentCamera
	if not camera then return end
	local origin=camera.CFrame.Position
	local order:{BillboardGui}={}
	for bb,data in active do
		if not bb.Parent or not data.head.Parent then active[bb]=nil;continue end
		local _,visible=camera:WorldToViewportPoint(data.head.Position)
		bb.Enabled=false
		if visible and (origin-data.head.Position).Magnitude<=bb.MaxDistance then table.insert(order,bb) end
	end
	table.sort(order,function(a,b)
		local first,second=active[a],active[b]
		if first.priority~=second.priority then return first.priority>second.priority end
		return (first.head.Position-origin).Magnitude<(second.head.Position-origin).Magnitude
	end)
	local accepted:{Vector3}={}
	for _,bb in order do
		local pos=active[bb].head.Position
		local neighbors=0
		for _,other in accepted do
			if (pos-other).Magnitude<=22 then neighbors+=1 end
		end
		if neighbors<2 then
			bb.Enabled=true
			bb.StudsOffsetWorldSpace=Vector3.new(0,2.35+neighbors*1.6,0)
			table.insert(accepted,pos)
		end
	end
end
return function(bb:BillboardGui,head:BasePart,priority:number)
	active[bb]={head=head,priority=priority}
	refresh()
	if running then return end
	running=true
	task.spawn(function()
		while next(active) do task.wait(.15);refresh() end
		running=false
	end)
end
