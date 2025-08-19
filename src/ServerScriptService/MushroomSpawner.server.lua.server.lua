local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")

local Spawns=workspace:WaitForChild("MushroomSpawns")
local Center=workspace:WaitForChild("MushroomCenter")
local Prefabs=RS:WaitForChild("Mushrooms")

local MushFolder=workspace:FindFirstChild("Mushrooms") or Instance.new("Folder",workspace)
MushFolder.Name="Mushrooms"

local Remotes=RS:FindFirstChild("Remotes") or Instance.new("Folder",RS)
Remotes.Name="Remotes"
local PickupStart=Remotes:FindFirstChild("PickupStart") or Instance.new("RemoteEvent",Remotes)
PickupStart.Name="PickupStart"
local PickupCancel=Remotes:FindFirstChild("PickupCancel") or Instance.new("RemoteEvent",Remotes)
PickupCancel.Name="PickupCancel"
local InventorySync=Remotes:FindFirstChild("InventorySync") or Instance.new("RemoteEvent",Remotes)
InventorySync.Name="InventorySync"

local NextWaveAt=Center:FindFirstChild("NextWaveAt") or Instance.new("NumberValue",Center)
NextWaveAt.Name="NextWaveAt"

local WEIGHT={Grow1=6,Grow2=3,Mut=1}
local INTERVAL=10
local AUTO_RADIUS=8
local HOLD=1.2
local DEFAULT_CAP=5
local CHECK_STEP=0.08

local function ensureInventory(plr)
	local inv=plr:FindFirstChild("Inventory")
	if not inv then
		inv=Instance.new("Folder"); inv.Name="Inventory"; inv.Parent=plr
		for _,n in ipairs({"Grow1","Grow2","Mut","Total","Capacity"}) do
			local v=Instance.new("IntValue"); v.Name=n; v.Value=0; v.Parent=inv
		end
		inv.Capacity.Value=DEFAULT_CAP
		local items=Instance.new("Folder"); items.Name="Items"; items.Parent=inv
	else
		if not inv:FindFirstChild("Items") then local items=Instance.new("Folder"); items.Name="Items"; items.Parent=inv end
	end
end

local function invTotals(plr)
	local inv=plr:FindFirstChild("Inventory")
	if not inv then return 0,0,0,0,0 end
	return inv.Grow1.Value,inv.Grow2.Value,inv.Mut.Value,inv.Total.Value,inv.Capacity.Value
end

local function getSlots(plr)
	local inv=plr:FindFirstChild("Inventory"); if not inv then return {} end
	local items=inv:FindFirstChild("Items"); if not items then return {} end
	local ch=items:GetChildren()
	table.sort(ch,function(a,b) return a.Name<b.Name end)
	local slots={}
	for i=1,inv.Capacity.Value do
		slots[i]=ch[i] and ch[i].Value or nil
	end
	return slots
end

local function syncInv(plr)
	local g1,g2,mut,total,cap=invTotals(plr)
	local slots=getSlots(plr)
	InventorySync:FireClient(plr,{Grow1=g1,Grow2=g2,Mut=mut,Total=total,Capacity=cap,Slots=slots})
end

local function addItem(plr,t)
	local inv=plr:FindFirstChild("Inventory"); if not inv then return false end
	if inv.Total.Value>=inv.Capacity.Value then return false end
	local items=inv:FindFirstChild("Items"); if not items then return false end
	local sv=Instance.new("StringValue")
	sv.Name=string.format("Slot_%02d",inv.Total.Value+1)
	sv.Value=t
	sv.Parent=items
	if inv:FindFirstChild(t) then inv[t].Value+=1 end
	inv.Total.Value+=1
	syncInv(plr)
	return true
end

Players.PlayerAdded:Connect(function(plr) ensureInventory(plr) syncInv(plr) end)
for _,p in ipairs(Players:GetPlayers()) do ensureInventory(p) syncInv(p) end

local function chooseType()
	local total=0 for _,v in pairs(WEIGHT) do total+=v end
	local r=math.random(1,total); local acc=0
	for k,v in pairs(WEIGHT) do acc+=v if r<=acc then return k end end
	return "Grow1"
end

local function freeSpawns()
	local list={}
	for _,s in ipairs(Spawns:GetChildren()) do
		if s:IsA("BasePart") and not s:GetAttribute("HasMushroom") then table.insert(list,s) end
	end
	return list
end

local function getHRP(plr)
	local c = plr.Character
	return c and c:FindFirstChild("HumanoidRootPart") or nil
end

local function getPP(model)
	if not model or not model.Parent then return nil end
	local pp = model.PrimaryPart
	if pp and pp.Parent then return pp end
	local b = model:FindFirstChildWhichIsA("BasePart", true)
	if b then model.PrimaryPart = b return b end
	return nil
end

local function distOK(plr, model)
	local hrp = getHRP(plr)
	local pp = getPP(model)
	if not hrp or not pp then return false end
	return (hrp.Position - pp.Position).Magnitude <= AUTO_RADIUS + 0.2
end

local function canStart(plr,model)
	if not plr or not plr.Parent then return false end
	if not model or not model.Parent then return false end
	if model:GetAttribute("Locked") then return false end
	local _,_,_,total,cap=invTotals(plr)
	if total>=cap then return false end
	return true
end

local function performCollect(plr,model)
	local t=model:GetAttribute("Type")
	if addItem(plr,t) then
		local spawnPart=model:GetAttribute("SpawnName") and Spawns:FindFirstChild(model:GetAttribute("SpawnName"))
		if spawnPart then spawnPart:SetAttribute("HasMushroom",false) end
		model:Destroy()
	else
		model:SetAttribute("Locked",false)
		model:SetAttribute("LockedBy",nil)
	end
end

local function startPickup(plr,model)
	if not canStart(plr,model) then return end
	model:SetAttribute("Locked",true)
	model:SetAttribute("LockedBy",plr.UserId)
	PickupStart:FireClient(plr,model,HOLD)
	local t0=workspace:GetServerTimeNow()
	while workspace:GetServerTimeNow()-t0<HOLD do
		if not plr.Parent or not model.Parent then
			PickupCancel:FireClient(plr,model)
			if model and model.Parent then model:SetAttribute("Locked",false) model:SetAttribute("LockedBy",nil) end
			return
		end
		if model:GetAttribute("LockedBy")~=plr.UserId then PickupCancel:FireClient(plr,model) return end
		if not distOK(plr,model) then
			PickupCancel:FireClient(plr,model)
			model:SetAttribute("Locked",false)
			model:SetAttribute("LockedBy",nil)
			return
		end
		local _,_,_,total,cap=invTotals(plr)
		if total>=cap then
			PickupCancel:FireClient(plr,model)
			model:SetAttribute("Locked",false)
			model:SetAttribute("LockedBy",nil)
			return
		end
		task.wait(0.05)
	end
	performCollect(plr,model)
end

local function attachAutoPickup(model)
	model:SetAttribute("Locked", false)
	model:SetAttribute("LockedBy", nil)

	task.spawn(function()
		while model and model.Parent do
			if model:GetAttribute("Locked") then break end
			local pp = getPP(model)
			if not pp then break end

			local bestPlr, bestD2
			for _, plr in ipairs(Players:GetPlayers()) do
				if canStart(plr, model) then
					local hrp = getHRP(plr)
					if hrp then
						local d = (hrp.Position - pp.Position).Magnitude
						if d <= AUTO_RADIUS then
							local d2 = d*d
							if not bestD2 or d2 < bestD2 then
								bestD2 = d2
								bestPlr = plr
							end
						end
					end
				end
			end

			if bestPlr and not model:GetAttribute("Locked") then
				startPickup(bestPlr, model)
			end

			task.wait(CHECK_STEP)
		end
	end)
end

local function spawnOneAt(spawnPart,t)
	local prefab=Prefabs:FindFirstChild(t); if not prefab then return end
	local m=prefab:Clone()
	m:PivotTo(spawnPart.CFrame)
	m.Parent=MushFolder
	m:SetAttribute("Type",t)
	m:SetAttribute("SpawnName",spawnPart.Name)
	spawnPart:SetAttribute("HasMushroom",true)
	attachAutoPickup(m)
end

local function wave()
	local free=freeSpawns(); if #free==0 then return end
	local need=math.min(#free,math.max(1,math.floor(#Players:GetPlayers()*0.7)))
	for i=1,need do
		local idx=math.random(1,#free)
		local s=table.remove(free,idx)
		local t=chooseType()
		spawnOneAt(s,t)
	end
end

task.spawn(function()
	math.randomseed(tick())
	while true do
		NextWaveAt.Value=workspace:GetServerTimeNow()+INTERVAL
		task.wait(INTERVAL)
		wave()
	end
end)
