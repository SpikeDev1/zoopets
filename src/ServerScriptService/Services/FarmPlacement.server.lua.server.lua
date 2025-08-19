local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local DataStoreService=game:GetService("DataStoreService")
local RunService=game:GetService("RunService")

local Persistence=require(game.ServerScriptService.Modules.Persistence)

local PointsFolder=workspace:WaitForChild("FarmPoints")
local FarmsFolder=workspace:FindFirstChild("Farms") or Instance.new("Folder",workspace)
FarmsFolder.Name="Farms"


-- SAFE DATASTORE WRAPPER
local mem = {} -- { [userId]={point="point1"} }
local function getStore()
	local ok,ds = pcall(function() return DataStoreService:GetDataStore("FarmPlacement_v1") end)
	if ok then return ds end
	return nil
end

local function readPoint(userId)
	local ds = getStore()
	if not ds then
		local d = mem[userId]; return d and d.point or nil
	end
	local ok, data = pcall(function() return ds:GetAsync("u"..userId) end)
	if ok and data then return data.point end
	local d = mem[userId]; return d and d.point or nil
end

local function writePoint(userId, pointName)
	mem[userId] = {point = pointName}
	local ds = getStore()
	if not ds then return end
	pcall(function() ds:SetAsync("u"..userId, {point = pointName}) end)
end

local function getFarmPrefab()
	local f=RS:FindFirstChild("Farm")
	if f then
		warn("[FarmPlacement][DBG] RS.Farm:", f.ClassName, f:GetFullName())
		local inner=f:FindFirstChild("Farm")
		if inner then warn("[FarmPlacement][DBG] RS.Farm.Farm:", inner.ClassName) end
		return f
	end
	local pref=RS:FindFirstChild("Prefabs")
	if pref and pref:FindFirstChild("Farm") then
		warn("[FarmPlacement][DBG] RS.Prefabs.Farm:", pref.Farm.ClassName)
		return pref.Farm
	end
	warn("[FarmPlacement][DBG] Farm prefab not found in ReplicatedStorage")
	return nil
end
local FarmPrefab=getFarmPrefab()

local function pickRootModel(inst)
	if inst:IsA("Model") then
		local inner=inst:FindFirstChild("Farm")
		if inner and inner:IsA("Model") then return inner end
		return inst
	end
	local m=inst:FindFirstChildWhichIsA("Model",true)
	return m or inst
end

for _,pt in ipairs(PointsFolder:GetChildren()) do
	if pt:IsA("BasePart") then
		pt:SetAttribute("Occupied",false)
		pt:SetAttribute("OwnerId",nil)
	end
end

local function listPoints()
	local t={}
	for _,p in ipairs(PointsFolder:GetChildren()) do
		if p:IsA("BasePart") then table.insert(t,p) end
	end
	return t
end


local function reservePoint(preferredName,userId)
	local pts=listPoints()
	local pick=nil
	if preferredName then
		for _,p in ipairs(pts) do
			if p.Name==preferredName and not p:GetAttribute("Occupied") then pick=p break end
		end
	end
	if not pick then
		local free={}
		for _,p in ipairs(pts) do
			if not p:GetAttribute("Occupied") then table.insert(free,p) end
		end
		if #free==0 then return nil end
		pick=free[math.random(1,#free)]
	end
	pick:SetAttribute("Occupied",true)
	pick:SetAttribute("OwnerId",userId)
	return pick
end

local function releasePoint(point)
	if not point then return end
	point:SetAttribute("Occupied",false)
	point:SetAttribute("OwnerId",nil)
end

local function spawnFarmAt(point,userId)
	if not point then warn("[FarmPlacement][DBG] point is nil") return nil end
	if not FarmPrefab then warn("[FarmPlacement][DBG] prefab is nil") return nil end
	local m=FarmPrefab:Clone()
	m:SetAttribute("OwnerId",userId)
	m:SetAttribute("PointName",point.Name)
	local root=pickRootModel(m)
	if root and root:IsA("Model") then
		if not root.PrimaryPart then
			local pp=root:FindFirstChildWhichIsA("BasePart",true)
			if pp then root.PrimaryPart=pp end
		end
		if root.PrimaryPart then
			root:PivotTo(point.CFrame)
		else
			warn("[FarmPlacement][DBG] no PrimaryPart in farm root")
		end
	else
		warn("[FarmPlacement][DBG] cloned prefab has no Model root, class:", m.ClassName)
	end
	m.Parent=FarmsFolder
	warn("[FarmPlacement][DBG] farm spawned:", m:GetFullName(), "root:", root and root.Name)
	return m
end

local function debugPoints()
	local t={}
	for _,p in ipairs(PointsFolder:GetChildren()) do
		if p:IsA("BasePart") then table.insert(t,p.Name) end
	end
	table.sort(t)
	warn("[FarmPlacement][DBG] points:", table.concat(t,", "))
end

debugPoints()

local playerMap={}

local function onAdded(plr)
	local savedPoint=readPoint(plr.UserId)
	local point=reservePoint(savedPoint,plr.UserId)
	if not point then return end
	local farm=spawnFarmAt(point,plr.UserId)
	if not farm then
		warn("[FarmPlacement] spawn failed; prefab=", tostring(FarmPrefab), "point=", point and point.Name or "nil")
		return
	end
	
	playerMap[plr]={farm=farm,point=point}
	Persistence.applyPlayer(plr,farm)
end

local function onRemoving(plr)
	local rec=playerMap[plr]
	if not rec then return end
	Persistence.savePlayer(plr)
	local pointName=rec.point and rec.point.Name or nil
	writePoint(plr.UserId,pointName)
	if rec.farm and rec.farm.Parent then rec.farm:Destroy() end
	releasePoint(rec.point)
	playerMap[plr]=nil
end

for _,p in ipairs(Players:GetPlayers()) do onAdded(p) end
Players.PlayerAdded:Connect(onAdded)
Players.PlayerRemoving:Connect(onRemoving)
