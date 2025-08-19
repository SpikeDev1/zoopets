local RS=game:GetService("ReplicatedStorage")
local Remotes=RS:WaitForChild("Remotes")
local InventorySync=Remotes:WaitForChild("InventorySync")
local Config=require(RS.Shared.Config)
local M={}
function M.ensure(plr)
	local inv=plr:FindFirstChild("Inventory")
	if not inv then
		inv=Instance.new("Folder"); inv.Name="Inventory"; inv.Parent=plr
		for _,n in ipairs({"Grow1","Grow2","Mut","Total","Capacity"}) do
			local v=Instance.new("IntValue"); v.Name=n; v.Value=0; v.Parent=inv
		end
		inv.Capacity.Value=Config.DEFAULT_CAP
		local items=Instance.new("Folder"); items.Name="Items"; items.Parent=inv
	elseif not inv:FindFirstChild("Items") then
		local items=Instance.new("Folder"); items.Name="Items"; items.Parent=inv
	end
end
function M.totals(plr)
	local inv=plr:FindFirstChild("Inventory")
	if not inv then return 0,0,0,0,0 end
	return inv.Grow1.Value,inv.Grow2.Value,inv.Mut.Value,inv.Total.Value,inv.Capacity.Value
end
function M.slots(plr)
	local inv=plr:FindFirstChild("Inventory"); if not inv then return {} end
	local items=inv:FindFirstChild("Items"); if not items then return {} end
	local ch=items:GetChildren()
	table.sort(ch,function(a,b) return a.Name<b.Name end)
	local t={}
	for i=1,inv.Capacity.Value do t[i]=ch[i] and ch[i].Value or nil end
	return t
end
function M.sync(plr)
	local g1,g2,mut,total,cap=M.totals(plr)
	InventorySync:FireClient(plr,{Grow1=g1,Grow2=g2,Mut=mut,Total=total,Capacity=cap,Slots=M.slots(plr)})
end
function M.add(plr,typ)
	local inv=plr:FindFirstChild("Inventory"); if not inv then return false end
	if inv.Total.Value>=inv.Capacity.Value then return false end
	local items=inv:FindFirstChild("Items"); if not items then return false end
	local sv=Instance.new("StringValue"); sv.Name=string.format("Slot_%02d",inv.Total.Value+1); sv.Value=typ; sv.Parent=items
	if inv:FindFirstChild(typ) then inv[typ].Value+=1 end
	inv.Total.Value+=1
	M.sync(plr)
	return true
end
function M.clearAll(plr)
	local inv=plr:FindFirstChild("Inventory"); if not inv then return end
	local items=inv:FindFirstChild("Items"); if items then items:ClearAllChildren() end
	if inv:FindFirstChild("Grow1") then inv.Grow1.Value=0 end
	if inv:FindFirstChild("Grow2") then inv.Grow2.Value=0 end
	if inv:FindFirstChild("Mut") then inv.Mut.Value=0 end
	inv.Total.Value=0
	M.sync(plr)
end
return M