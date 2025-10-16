-- ServerScriptService/Services/FarmPlacement.server.lua

local Players            = game:GetService("Players")
local RS                 = game:GetService("ReplicatedStorage")
local DataStoreService   = game:GetService("DataStoreService")
local RunService         = game:GetService("RunService")
local SSS                = game:GetService("ServerScriptService")

local Persistence        = require(SSS.Modules.Persistence)

-- WorldIndex is optional; guard require
local WorldIndex = nil
pcall(function()
	WorldIndex = require(SSS.Modules.WorldIndex)
end)

-- Workspace folders
local PointsFolder = workspace:WaitForChild("FarmPoints")

-- Ensure Farms folder exists
local FarmsFolder = workspace:FindFirstChild("Farms")
if not FarmsFolder then
	FarmsFolder = Instance.new("Folder")
	FarmsFolder.Name = "Farms"
	FarmsFolder.Parent = workspace
end

-- Cages / Pets folders (create if your game expects them to always exist)
local CagesFolder = workspace:FindFirstChild("Cages")
if not CagesFolder then
	CagesFolder = Instance.new("Folder")
	CagesFolder.Name = "Cages"
	CagesFolder.Parent = workspace
end

local PetsFolder = workspace:FindFirstChild("Pets")
if not PetsFolder then
	PetsFolder = Instance.new("Folder")
	PetsFolder.Name = "Pets"
	PetsFolder.Parent = workspace
end

-- ==== Helpers =================================================================

local function attrUserIdEquals(inst, userId)
	local v = inst:GetAttribute("OwnerId")
	if v == nil then return false end
	if typeof(v) == "number" then return v == userId end
	if typeof(v) == "string" then return tonumber(v) == userId end
	return false
end

local function ensureFarmSpawnSettings(spawn: SpawnLocation)
	-- Make sure the spawn can always accept the owner
	spawn.Neutral = true
	spawn.Enabled = true
	spawn.AllowTeamChangeOnTouch = false
	spawn.Duration = 0
end

local function findFarmSpawn(farmModel: Instance)
	-- Prefer a direct child named SpawnLocation, else search deep
	local sp = farmModel:FindFirstChild("SpawnLocation")
	if sp and sp:IsA("SpawnLocation") then return sp end
	return farmModel:FindFirstChildWhichIsA("SpawnLocation", true)
end

local function teleportCharacterToSpawn(plr: Player, sp: SpawnLocation)
	if not plr or not sp or not sp.Parent then return end
	local char = plr.Character
	if not char or not char.Parent then return end
	local cf = sp.CFrame + Vector3.new(0, 3, 0)
	char:PivotTo(cf)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		hum:ChangeState(Enum.HumanoidStateType.Running)
	end
end

-- ==============================================================================

-- ==== Datastore (with safe in-memory fallback) =================================
local mem = {} -- { [userId] = { point = "point1" } }

local function getStore()
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore("FarmPlacement_v1")
	end)
	if ok then return ds end
	return nil
end

local function readPoint(userId)
	local ds = getStore()
	if not ds then
		local d = mem[userId]; return d and d.point or nil
	end
	local ok, data = pcall(function() return ds:GetAsync("u" .. userId) end)
	if ok and data then return data.point end
	local d = mem[userId]; return d and d.point or nil
end

local function writePoint(userId, pointName)
	mem[userId] = { point = pointName }
	local ds = getStore()
	if not ds then return end
	pcall(function()
		ds:SetAsync("u" .. userId, { point = pointName })
	end)
end
-- ==============================================================================

-- ==== Farm prefab discovery ====================================================

local function getFarmPrefab()
	local f = RS:FindFirstChild("Farm")
	if f then
		warn("[FarmPlacement][DBG] RS.Farm:", f.ClassName, f:GetFullName())
		local inner = f:FindFirstChild("Farm")
		if inner then warn("[FarmPlacement][DBG] RS.Farm.Farm:", inner.ClassName) end
		return f
	end
	local pref = RS:FindFirstChild("Prefabs")
	if pref and pref:FindFirstChild("Farm") then
		warn("[FarmPlacement][DBG] RS.Prefabs.Farm:", pref.Farm.ClassName)
		return pref.Farm
	end
	warn("[FarmPlacement][DBG] Farm prefab not found in ReplicatedStorage")
	return nil
end

local FarmPrefab = getFarmPrefab()

local function pickRootModel(inst)
	if inst:IsA("Model") then
		local inner = inst:FindFirstChild("Farm")
		if inner and inner:IsA("Model") then return inner end
		return inst
	end
	local m = inst:FindFirstChildWhichIsA("Model", true)
	return m or inst
end

-- ==============================================================================

-- Initialize farm points attributes
for _, pt in ipairs(PointsFolder:GetChildren()) do
	if pt:IsA("BasePart") then
		pt:SetAttribute("Occupied", false)
		pt:SetAttribute("OwnerId", nil)
	end
end

local function listPoints()
	local t = {}
	for _, p in ipairs(PointsFolder:GetChildren()) do
		if p:IsA("BasePart") then table.insert(t, p) end
	end
	return t
end

local function reservePoint(preferredName, userId)
	local pts = listPoints()
	local pick = nil
	if preferredName then
		for _, p in ipairs(pts) do
			if p.Name == preferredName and not p:GetAttribute("Occupied") then pick = p; break end
		end
	end
	if not pick then
		local free = {}
		for _, p in ipairs(pts) do
			if not p:GetAttribute("Occupied") then table.insert(free, p) end
		end
		if #free == 0 then return nil end
		pick = free[math.random(1, #free)]
	end
	pick:SetAttribute("Occupied", true)
	pick:SetAttribute("OwnerId", userId)
	return pick
end

local function releasePoint(point)
	if not point then return end
	point:SetAttribute("Occupied", false)
	point:SetAttribute("OwnerId", nil)
end

local function spawnFarmAt(point, userId, hasSave)
	if not point or not FarmPrefab then return nil end

	local m = FarmPrefab:Clone()
	m:SetAttribute("OwnerId", userId)
	m:SetAttribute("PointName", point.Name)
	if hasSave then m:SetAttribute("HasSave", true) end  -- << NEW

	local root = pickRootModel(m)
	if root and root:IsA("Model") then
		if not root.PrimaryPart then
			local pp = root:FindFirstChildWhichIsA("BasePart", true)
			if pp then root.PrimaryPart = pp end
		end
		if root.PrimaryPart then
			root:PivotTo(point.CFrame)
		end
	end

	m.Parent = FarmsFolder
	return m
end


local function debugPoints()
	local t = {}
	for _, p in ipairs(PointsFolder:GetChildren()) do
		if p:IsA("BasePart") then table.insert(t, p.Name) end
	end
	table.sort(t)
	warn("[FarmPlacement][DBG] points:", table.concat(t, ", "))
end

debugPoints()

-- ==== CLEANUP (farms + cages + pets) ==========================================

local function cleanupPlayerWorld(ownerUserId)
	-- 1) Destroy cages
	for _, cage in ipairs(CagesFolder:GetChildren()) do
		if cage:IsA("Model") and attrUserIdEquals(cage, ownerUserId) then
			pcall(function()
				if WorldIndex and WorldIndex.unregisterCage then
					WorldIndex.unregisterCage(cage:GetAttribute("CageId"))
				end
			end)
			cage:Destroy()
		end
	end

	-- 2) Destroy pets
	for _, pet in ipairs(PetsFolder:GetChildren()) do
		if pet:IsA("Model") and attrUserIdEquals(pet, ownerUserId) then
			pcall(function()
				if WorldIndex and WorldIndex.unregisterPet then
					WorldIndex.unregisterPet(pet:GetAttribute("PetId"))
				end
			end)
			pet:Destroy()
		end
	end

	-- 3) Destroy the farm model
	for _, farm in ipairs(FarmsFolder:GetChildren()) do
		if attrUserIdEquals(farm, ownerUserId) then
			farm:Destroy()
		end
	end
end

-- ==== Lifecycle ===============================================================

-- { [player] = { farm = Model, point = BasePart, spawn = SpawnLocation } }
local playerMap = {}

local function bindPlayerSpawn(plr: Player, farmModel: Instance)
	if not plr or not farmModel then return end
	local sp = findFarmSpawn(farmModel)
	if sp then
		ensureFarmSpawnSettings(sp)
		plr.RespawnLocation = sp
		playerMap[plr] = playerMap[plr] or {}
		playerMap[plr].spawn = sp
		-- snap current character if already spawned
		if plr.Character then
			teleportCharacterToSpawn(plr, sp)
		end
	else
		warn("[FarmPlacement] SpawnLocation not found in farm for", plr.Name)
	end
end

local function snapToFarmSpawn(plr: Player)
	local rec = playerMap[plr]; if not rec then return end
	local sp  = rec.spawn
	if sp and sp.Parent then
		plr.RespawnLocation = sp
		teleportCharacterToSpawn(plr, sp)
	end
end

local function onAdded(plr: Player)
	local savedPoint = readPoint(plr.UserId)
	local point = reservePoint(savedPoint, plr.UserId)
	if not point then return end

	local hasSave = false
	pcall(function() hasSave = (Persistence.hasSave and Persistence.hasSave(plr.UserId)) or false end)

	local farm = spawnFarmAt(point, plr.UserId, hasSave)
	if not farm then return end

	playerMap[plr] = { farm = farm, point = point }

	-- restore **after** farm exists
	Persistence.applyPlayer(plr, farm)
end

local function onPlayerRemoving(plr: Player)
	-- Save BEFORE destroying world instances
	pcall(function() Persistence.savePlayer(plr) end)

	-- Persist last point (if we know it)
	local rec = playerMap[plr]
	local pointName = rec and rec.point and rec.point.Name or readPoint(plr.UserId)
	if pointName then writePoint(plr.UserId, pointName) end

	-- Remove farm, cages, pets
	cleanupPlayerWorld(plr.UserId)

	-- Free the farm point
	if rec and rec.point then
		releasePoint(rec.point)
	end

	-- Clear spawn binding
	plr.RespawnLocation = nil
	if rec then rec.spawn = nil end
	playerMap[plr] = nil
end

-- Hook player join/leave
for _, p in ipairs(Players:GetPlayers()) do onAdded(p) end
Players.PlayerAdded:Connect(onAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Ensure character snaps to the correct farm spawn on every respawn
Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function()
		-- defer to allow farm models to load first
		task.defer(function() snapToFarmSpawn(p) end)
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	p.CharacterAdded:Connect(function()
		task.defer(function() snapToFarmSpawn(p) end)
	end)
end
