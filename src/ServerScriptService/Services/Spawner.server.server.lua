-- ServerScriptService/Services/Spawner.server.lua
-- Fill ALL free spawn points each wave. Robust against duplicate spawn names.

local RS         = game:GetService("ReplicatedStorage")
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Http       = game:GetService("HttpService")

local Config     = require(RS.Shared.Config)
local Pickup     = require(game.ServerScriptService.Modules.PickupCore)
local Inventory  = require(game.ServerScriptService.Modules.Inventory)

local Spawns     = workspace:WaitForChild("MushroomSpawns")
local Center     = workspace:WaitForChild("MushroomCenter")
local Prefabs    = RS:WaitForChild("Mushrooms")

local MushFolder = workspace:FindFirstChild("Mushrooms") or Instance.new("Folder", workspace)
MushFolder.Name  = "Mushrooms"

local NextWaveAt = Center:FindFirstChild("NextWaveAt") or Instance.new("NumberValue")
NextWaveAt.Name  = "NextWaveAt"
NextWaveAt.Parent= Center

-- ------------------------------------------------------------------------------------
-- Unique spawn IDs (fixes your “everything is Spawn1” issue)
-- ------------------------------------------------------------------------------------
local spawnById: {[string]: BasePart} = {}
local seq = 0
local function newId()
	seq += 1
	return ("spawn_%05d"):format(seq)
end

local function ensureSpawnId(sp: BasePart): string
	local id = sp:GetAttribute("SpawnId")
	if typeof(id) ~= "string" or id == "" then
		id = newId()
		sp:SetAttribute("SpawnId", id)
	end
	spawnById[id] = sp
	return id
end

-- Assign ids to existing spawns
for _,ch in ipairs(Spawns:GetChildren()) do
	if ch:IsA("BasePart") then
		ensureSpawnId(ch)
		-- default flags off on boot
		if ch:GetAttribute("HasMushroom") == nil then ch:SetAttribute("HasMushroom", false) end
		if ch:GetAttribute("Occupied")    == nil then ch:SetAttribute("Occupied",    false) end
	end
end

-- Assign ids to future spawns if added at runtime
Spawns.ChildAdded:Connect(function(ch)
	if ch:IsA("BasePart") then
		ensureSpawnId(ch)
		if ch:GetAttribute("HasMushroom") == nil then ch:SetAttribute("HasMushroom", false) end
		if ch:GetAttribute("Occupied")    == nil then ch:SetAttribute("Occupied",    false) end
	end
end)

-- ------------------------------------------------------------------------------------
-- Logging (Studio only)
-- ------------------------------------------------------------------------------------
local function log(...)
	if RunService:IsStudio() then print(...) end
end

local function dumpState()
	if not RunService:IsStudio() then return end
	print("---- [MUSHROOM SPAWNER STATE] ----")
	local total, busy, free = 0, 0, 0
	for _, s in ipairs(Spawns:GetChildren()) do
		if s:IsA("BasePart") then
			total += 1
			local isBusy = (s:GetAttribute("HasMushroom") == true) or (s:GetAttribute("Occupied") == true)
			if isBusy then busy += 1 else free += 1 end
		end
	end
	print(("Spawns total=%d, busy=%d, free=%d"):format(total, busy, free))
	-- Also show how many mushrooms per SpawnId we see in the world
	local liveById = {}
	for _,m in ipairs(MushFolder:GetChildren()) do
		local sid = m:GetAttribute("SpawnId")
		if typeof(sid) == "string" and sid ~= "" then
			liveById[sid] = (liveById[sid] or 0) + 1
		end
	end
	-- Sorted by name for readability
	local list = {}
	for _, s in ipairs(Spawns:GetChildren()) do
		if s:IsA("BasePart") then table.insert(list, s) end
	end
	table.sort(list, function(a,b) return a.Name < b.Name end)
	for _, s in ipairs(list) do
		local sid = s:GetAttribute("SpawnId") or "?"
		local has = s:GetAttribute("HasMushroom") == true
		local occ = s:GetAttribute("Occupied")    == true
		local liveCount = liveById[sid] or 0
		print(("[Spawn] %s  (id=%s)  HasMushroom=%s  Occupied=%s  live=%d")
			:format(s.Name, tostring(sid), tostring(has), tostring(occ), liveCount))
		liveById[sid] = nil
	end
	for sid, cnt in pairs(liveById) do
		print(("[WARN] Live mushrooms reference unknown SpawnId=%s (count=%d)"):format(sid, cnt))
	end
	print("---- [END STATE] ----")
end

-- ------------------------------------------------------------------------------------
-- Helpers
-- ------------------------------------------------------------------------------------
local function chooseType(): string
	local total = 0
	for _, v in pairs(Config.WEIGHT) do total += v end
	local r, acc = math.random(1, total), 0
	for k, v in pairs(Config.WEIGHT) do
		acc += v
		if r <= acc then return k end
	end
	return "Grow1"
end

local function setBusy(sp: BasePart, busy: boolean)
	sp:SetAttribute("HasMushroom", busy and true or false)
	sp:SetAttribute("Occupied",    busy and true or false)
end

local function clearBySpawnId(spawnId: string)
	local sp = spawnById[spawnId]
	if sp and sp.Parent then
		setBusy(sp, false)
	end
end

local function resyncFlagsFromWorld()
	-- authoritative: any model in MushFolder with SpawnId => that spawn is busy
	local busyIds = {}
	for _,m in ipairs(MushFolder:GetChildren()) do
		local sid = m:GetAttribute("SpawnId")
		if typeof(sid) == "string" and sid ~= "" then
			busyIds[sid] = true
		end
	end
	for id, sp in pairs(spawnById) do
		setBusy(sp, busyIds[id] == true)
	end
end

local function freeSpawns(): {BasePart}
	local t = {}
	for _,sp in ipairs(Spawns:GetChildren()) do
		if sp:IsA("BasePart") then
			local has = sp:GetAttribute("HasMushroom") == true
			local occ = sp:GetAttribute("Occupied")    == true
			if not has and not occ then
				table.insert(t, sp)
			end
		end
	end
	return t
end

-- ------------------------------------------------------------------------------------
-- Spawning
-- ------------------------------------------------------------------------------------
local function spawnOneAt(spawnPart: BasePart, mushType: string)
	local prefab = Prefabs:FindFirstChild(mushType); if not prefab then return end

	local sid = ensureSpawnId(spawnPart)

	local m = prefab:Clone()
	m:SetAttribute("Type", mushType)
	m:SetAttribute("SpawnId", sid)            -- key by id (NOT by Name)
	m:SetAttribute("SpawnName", spawnPart.Name) -- optional: keep for debugging/legacy UI

	m:PivotTo(spawnPart.CFrame)
	m.Parent = MushFolder

	setBusy(spawnPart, true)

	-- Attach auto-pickup so taking it removes the model
	pcall(function()
		if Pickup and Pickup.attachAutoPickup then
			Pickup.attachAutoPickup(m, Spawns)
		end
	end)

	-- When this model leaves MushFolder in ANY way — free the source spawn
	m.AncestryChanged:Connect(function(_, newParent)
		if newParent ~= MushFolder then
			local id = m:GetAttribute("SpawnId")
			if typeof(id) == "string" and id ~= "" then
				clearBySpawnId(id)
			end
		end
	end)
end

-- Also free on any direct removal from MushFolder (extra safety)
MushFolder.ChildRemoved:Connect(function(child)
	local id =  child:GetAttribute("SpawnId")
	if typeof(id) == "string" and id ~= "" then
		clearBySpawnId(id)
	end
end)

-- ------------------------------------------------------------------------------------
-- Init players (inventory)
-- ------------------------------------------------------------------------------------
Players.PlayerAdded:Connect(function(plr)
	Inventory.ensure(plr)
	Inventory.sync(plr)
end)
for _,p in ipairs(Players:GetPlayers()) do
	Inventory.ensure(p)
	Inventory.sync(p)
end

math.randomseed(os.clock() * 1e6 % 2^31)

-- ------------------------------------------------------------------------------------
-- Wave loop
-- ------------------------------------------------------------------------------------
task.spawn(function()
	while true do
		local interval = Config.INTERVAL or 5
		NextWaveAt.Value = workspace:GetServerTimeNow() + interval
		task.wait(interval)

		-- Diagnostics + repair
		dumpState()
		resyncFlagsFromWorld()

		-- Fill ALL free points this wave
		local free = freeSpawns()
		log(("[Spawner] free points this wave: %d"):format(#free))
		if #free == 0 then
			log("[Spawner] All points occupied — skipping spawn this wave.")
			continue
		end

		for _, sp in ipairs(free) do
			spawnOneAt(sp, chooseType())
		end

		dumpState()
	end
end)
