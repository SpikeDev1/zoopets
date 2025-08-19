local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Config=require(RS.Shared.Config)
local Pickup=require(game.ServerScriptService.Modules.PickupCore)
local Inventory=require(game.ServerScriptService.Modules.Inventory)

local Spawns=workspace:WaitForChild("MushroomSpawns")
local Center=workspace:WaitForChild("MushroomCenter")
local Prefabs=RS:WaitForChild("Mushrooms")

local MushFolder=workspace:FindFirstChild("Mushrooms") or Instance.new("Folder",workspace)
MushFolder.Name="Mushrooms"

local NextWaveAt=Center:FindFirstChild("NextWaveAt") or Instance.new("NumberValue",Center)
NextWaveAt.Name="NextWaveAt"

local function chooseType()
	local total=0 for _,v in pairs(Config.WEIGHT) do total+=v end
	local r=math.random(1,total); local acc=0
	for k,v in pairs(Config.WEIGHT) do acc+=v if r<=acc then return k end end
	return "Grow1"
end
local function freeSpawns()
	local t={}
	for _,s in ipairs(Spawns:GetChildren()) do
		if s:IsA("BasePart") and not s:GetAttribute("HasMushroom") then table.insert(t,s) end
	end
	return t
end
local function spawnOneAt(spawnPart,t)
	local prefab=Prefabs:FindFirstChild(t); if not prefab then return end
	local m=prefab:Clone()
	m:PivotTo(spawnPart.CFrame)
	m.Parent=MushFolder
	m:SetAttribute("Type",t)
	m:SetAttribute("SpawnName",spawnPart.Name)
	spawnPart:SetAttribute("HasMushroom",true)
	Pickup.attachAutoPickup(m,Spawns)
end

Players.PlayerAdded:Connect(function(plr) Inventory.ensure(plr) Inventory.sync(plr) end)
for _,p in ipairs(Players:GetPlayers()) do Inventory.ensure(p) Inventory.sync(p) end

task.spawn(function()
	math.randomseed(tick())
	while true do
		NextWaveAt.Value=workspace:GetServerTimeNow()+Config.INTERVAL
		task.wait(Config.INTERVAL)
		local free=freeSpawns(); if #free==0 then continue end
		local need=math.min(#free,math.max(1,math.floor(#Players:GetPlayers()*0.7)))
		for i=1,need do
			local idx=math.random(1,#free)
			local s=table.remove(free,idx)
			local t=chooseType()
			spawnOneAt(s,t)
		end
	end
end)
