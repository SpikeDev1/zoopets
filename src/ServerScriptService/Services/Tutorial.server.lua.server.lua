-- ServerScriptService/Services/Tutorial.server.lua

local Players          = game:GetService("Players")
local RS               = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService       = game:GetService("RunService")
local SSS              = game:GetService("ServerScriptService")

local Config           = require(RS.Shared.Config)
local PickupCore       = require(SSS.Modules.PickupCore)

-- Remotes (create if missing)
local Remotes = RS:FindFirstChild("Remotes") or Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = RS

local TutorialSync   = Remotes:FindFirstChild("TutorialSync")   or Instance.new("RemoteEvent")
TutorialSync.Name    = "TutorialSync"
TutorialSync.Parent  = Remotes

local TutorialEvent  = Remotes:FindFirstChild("TutorialEvent")  or Instance.new("RemoteEvent")
TutorialEvent.Name   = "TutorialEvent"
TutorialEvent.Parent = Remotes

-- Datastore (safe fallback)
local DS_OK, DS = pcall(function() return DataStoreService:GetDataStore("Tutorial_v1") end)
local mem = {} -- fallback cache: mem[userId] = {t1=false,t2=false,t3=false,t4=false}

local function destroyTutorialMushroom(userId:number)
	local folder = workspace:FindFirstChild("Mushrooms")
	if not folder then return end
	for _,m in ipairs(folder:GetChildren()) do
		if m:IsA("Model") then
			local isTut = m:GetAttribute("Tutorial")
			local owner = m:GetAttribute("OwnerId")
			if isTut and owner and tonumber(owner) == tonumber(userId) then
				m:Destroy()
			elseif m.Name == ("TutorialGrow1_%d"):format(userId) then
				m:Destroy()
			end
		end
	end
end

local function readState(uid:number)
	if DS_OK then
		local ok, data = pcall(function() return DS:GetAsync("u"..uid) end)
		if ok and type(data)=="table" then
			return {
				t1 = data.t1 and true or false,
				t2 = data.t2 and true or false,
				t3 = data.t3 and true or false,
				t4 = data.t4 and true or false,
			}
		end
	end
	mem[uid] = mem[uid] or {t1=false,t2=false,t3=false,t4=false}
	return mem[uid]
end

local function writeState(uid:number, st)
	mem[uid] = st
	if DS_OK then
		pcall(function()
			DS:SetAsync("u"..uid, {t1=st.t1, t2=st.t2, t3=st.t3, t4=st.t4})
		end)
	end
end

-- Helpers
local FarmsFolder = workspace:WaitForChild("Farms")
local CagesFolder = workspace:WaitForChild("Cages")
local PetsFolder  = workspace:WaitForChild("Pets")

local function attrUserIdEquals(inst, uid)
	local v = inst:GetAttribute("OwnerId")
	if v==nil then return false end
	if typeof(v)=="number" then return v==uid end
	if typeof(v)=="string" then return tonumber(v)==uid end
	return false
end

local function findPlayerFarm(uid:number)
	for _,m in ipairs(FarmsFolder:GetChildren()) do
		if m:IsA("Model") and attrUserIdEquals(m, uid) then
			return m
		end
	end
	return nil
end

local function ensureMushFolder()
	local f = workspace:FindFirstChild("Mushrooms")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Mushrooms"
		f.Parent = workspace
	end
	return f
end

local function spawnTutorialMushroom(plr: Player)
	local farm = findPlayerFarm(plr.UserId)
	if not farm then return end
	-- SpawnTutorialMushroom can be anywhere under the farm model
	local anchor = farm:FindFirstChild("SpawnTutorialMushroom", true)
	if not anchor or not anchor:IsA("BasePart") then return end

	local pref = RS:FindFirstChild("Mushrooms") and RS.Mushrooms:FindFirstChild("Grow1")
	if not pref then return end

	local model = pref:Clone()
	model.Name = ("TutorialGrow1_%d"):format(plr.UserId)
	model:SetAttribute("Type", "Grow1")
	model:SetAttribute("Tutorial", true)
	model:SetAttribute("Locked", false)
	model:SetAttribute("OwnerId", plr.UserId)        -- ← NEW (so we can find & remove it)
	model:SetAttribute("LockedBy", nil)
	model:SetAttribute("SpawnName", "SpawnTutorialMushroom")

	-- make sure it has a PrimaryPart
	if not model.PrimaryPart then
		local pp = model:FindFirstChildWhichIsA("BasePart", true)
		if pp then model.PrimaryPart = pp end
	end
	if not model.PrimaryPart then model:Destroy(); return end

	model.Parent = ensureMushFolder()
	model:PivotTo(anchor.CFrame + Vector3.new(0, 0.5, 0))

	-- ensure the parts are pickable and stable
	for _,p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = true
			p.Massless = false
		end
	end

	-- hook auto-pickup using existing system
	if PickupCore and PickupCore.attachAutoPickup then
		PickupCore.attachAutoPickup(model)
	end
end

local function centerPos()
	local c = workspace:FindFirstChild("BattleZone")
		or workspace:FindFirstChild("NameFoodArena")
		or workspace:FindFirstChild("MushroomCenter")
	if not c then return nil end
	if c:IsA("BasePart") then return c.Position end
	local p = c:FindFirstChildWhichIsA("BasePart", true)
	return p and p.Position or nil
end

local function distXZ(a: Vector3, b: Vector3)
	return (Vector3.new(a.X,0,a.Z) - Vector3.new(b.X,0,b.Z)).Magnitude
end

-- Per-player wires
local wires = {}  -- [player] = {cons={}, stepLoop=RBXScriptConnection}

local function sendSync(plr, st)
	TutorialSync:FireClient(plr, {
		t1 = st.t1, t2 = st.t2, t3 = st.t3, t4 = st.t4
	})
end

local function setTask(plr: Player, key: "t1"|"t2"|"t3"|"t4", value: boolean)
	local st = readState(plr.UserId)
	local was = st[key]
	if was == value then return end
	st[key] = value
	writeState(plr.UserId, st)
	sendSync(plr, st)

	-- If Task 1 just completed, remove the tutorial mushroom (if it still exists)
	if key == "t1" and value == true then
		destroyTutorialMushroom(plr.UserId)
	end
end

local function hookInventory(plr: Player)
	-- When inventory becomes non-empty -> Task 1 complete
	local inv = plr:FindFirstChild("Inventory")
	if not inv then return end

	local function recalc()
		local total = 0
		local v = inv:FindFirstChild("Total")
		if v and v:IsA("IntValue") then total = v.Value end
		if total <= 0 then
			-- fallback: count items by strings
			local items = inv:FindFirstChild("Items")
			if items then
				for _,sv in ipairs(items:GetChildren()) do
					if sv:IsA("StringValue") then total += 1 end
				end
			end
		end
		if total > 0 then setTask(plr, "t1", true) end
	end

	-- initial check + wires
	recalc()
	table.insert(wires[plr].cons, inv.ChildAdded:Connect(recalc))
	table.insert(wires[plr].cons, inv.ChildRemoved:Connect(recalc))

	for _,name in ipairs({"Grow1","Grow2","Mut","Total"}) do
		local v = inv:FindFirstChild(name)
		if v and v:IsA("IntValue") then
			table.insert(wires[plr].cons, v.Changed:Connect(recalc))
		end
	end
	local items = inv:FindFirstChild("Items")
	if items then
		table.insert(wires[plr].cons, items.ChildAdded:Connect(recalc))
		table.insert(wires[plr].cons, items.ChildRemoved:Connect(recalc))
	end
end

local function hookPets(plr: Player)
	-- When any of the player's pets increases BodyLevel -> Task 3 complete
	local uid = plr.UserId
	local function onPetAdded(p)
		if not p:IsA("Model") or not attrUserIdEquals(p, uid) then return end
		local last = p:GetAttribute("BodyLevel") or 1
		table.insert(wires[plr].cons, p:GetAttributeChangedSignal("BodyLevel"):Connect(function()
			local lvl = p:GetAttribute("BodyLevel") or last
			if lvl > last then
				setTask(plr, "t3", true)
			end
			last = lvl
		end))
	end
	for _,p in ipairs(PetsFolder:GetChildren()) do onPetAdded(p) end
	table.insert(wires[plr].cons, PetsFolder.ChildAdded:Connect(onPetAdded))
end

local function startArenaCheck(plr: Player)
	-- When player enters Food Arena radius -> Task 4 complete
	local done = false
	wires[plr].stepLoop = RunService.Heartbeat:Connect(function()
		if done then return end
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local c = centerPos()
		if hrp and c then
			local r = Config.BATTLE_RADIUS or 30
			if distXZ(hrp.Position, c) <= r then
				setTask(plr, "t4", true)
				done = true
			end
		end
	end)
end

-- TutorialEvent from client
TutorialEvent.OnServerEvent:Connect(function(plr, tag)
	-- tag "stepped_floor" from client when menu pops near red button
	if tag == "stepped_floor" then
		setTask(plr, "t2", true)
	end
end)

-- Join/leave
local function onAdded(plr: Player)
	wires[plr] = { cons = {} }

	local st = readState(plr.UserId)
	sendSync(plr, st)

	-- Spawn tutorial mushroom if Task 1 not finished
	if not st.t1 then
		-- farm may spawn a frame later; defer a bit
		task.defer(function()
			for i=1,60 do
				if findPlayerFarm(plr.UserId) then break end
				task.wait(0.1)
			end
			if not readState(plr.UserId).t1 then
				spawnTutorialMushroom(plr)
			end
		end)
	end

	-- Hook inventory / pets / arena
	local function tryHookInv()
		hookInventory(plr)
	end
	if plr:FindFirstChild("Inventory") then
		tryHookInv()
	else
		table.insert(wires[plr].cons, plr.ChildAdded:Connect(function(ch)
			if ch.Name == "Inventory" then tryHookInv() end
		end))
	end

	hookPets(plr)
	startArenaCheck(plr)
end

local function cleanup(plr: Player)
	if wires[plr] then
		for _,c in ipairs(wires[plr].cons) do pcall(function() c:Disconnect() end) end
		if wires[plr].stepLoop then pcall(function() wires[plr].stepLoop:Disconnect() end) end
		wires[plr] = nil
	end
end

local function onRemoving(plr: Player)
	cleanup(plr)
	destroyTutorialMushroom(plr.UserId)  -- safety cleanup
	writeState(plr.UserId, readState(plr.UserId))
end

for _,p in ipairs(Players:GetPlayers()) do onAdded(p) end
Players.PlayerAdded:Connect(onAdded)
Players.PlayerRemoving:Connect(onRemoving)
