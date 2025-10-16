local DataStoreService = game:GetService("DataStoreService")
local RunService       = game:GetService("RunService")
local RS               = game:GetService("ReplicatedStorage")

local CAGES_FOLDER = workspace:WaitForChild("Cages")
local PETS_FOLDER  = workspace:WaitForChild("Pets")

local HeadsFolder  = RS:FindFirstChild("Heads")
local BodiesFolder = RS:WaitForChild("Bodies")
local Prefabs      = RS

local Remotes = RS:WaitForChild("Remotes")
local CageRespawnSync = Remotes:FindFirstChild("CageRespawnSync")

local M = {}


local function pickRandomIndices()
	local Heads = (RS:FindFirstChild("Heads") or Instance.new("Folder")):GetChildren()
	local Bodies = (RS:FindFirstChild("Bodies") or Instance.new("Folder")):GetChildren()
	local headCount = #Heads
	local bodyCount = #Bodies
	if headCount == 0 then return 1, 1 end
	local hi = math.random(1, math.min(5, headCount))
	local bi = (bodyCount > 0) and math.clamp(hi, 1, bodyCount) or 1
	return hi, bi
end

-- ---------- Prefabs ----------
local function getCagePrefab()
	local cage = RS:FindFirstChild("Cage")
	if cage then return cage end
	local prefabs = RS:FindFirstChild("Prefabs")
	return prefabs and prefabs:FindFirstChild("Cage") or nil
end

local function getPetPrefab()
	local pet = RS:FindFirstChild("Pet")
	if pet then return pet end
	local prefabs = RS:FindFirstChild("Prefabs")
	return prefabs and prefabs:FindFirstChild("Pet") or nil
end

local CagePrefab = getCagePrefab()
local PetPrefab  = getPetPrefab()

if not CagePrefab then warn("[Persistence] ReplicatedStorage.Cage not found") end
if not PetPrefab  then warn("[Persistence] ReplicatedStorage.Pet not found")  end

-- ---------- Datastore ----------
local mem = {}
local function getStore()
	local ok,ds = pcall(function() return DataStoreService:GetDataStore("FarmState_v2") end)
	if ok then return ds end
	return nil
end

local function dsGet(userId)
	local store = getStore()
	if not store then return mem[userId] end
	local ok, data = pcall(function() return store:GetAsync("u"..userId) end)
	if ok then return data else return mem[userId] end
end

local function dsSet(userId, data)
	local store = getStore()
	mem[userId] = data
	if not store then return end
	pcall(function() store:SetAsync("u"..userId, data) end)
end

-- ---------- Utils ----------
local function firstBasePart(inst)
	return inst:IsA("BasePart") and inst or inst:FindFirstChildWhichIsA("BasePart", true)
end

local function setOnlyChildVisible(parent, childName)
	for _,ch in ipairs(parent:GetChildren()) do
		local on = (ch.Name == childName)
		for _,d in ipairs(ch:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = on and 0 or 1
				d.CanCollide   = on
			elseif d:IsA("ParticleEmitter") or d:IsA("Trail") then
				d.Enabled = on
			end
		end
	end
end

local function attachHeadByName(pet, headName)
	if not HeadsFolder or not headName or headName == "" then return end
	local root = pet:FindFirstChild("PetRoot") or pet
	local body = root:FindFirstChild("BodyAttachmentPlace") or root
	local mount = body and body:FindFirstChild("HeadAttachmentPlace")
	if not mount then return end
	local ref = firstBasePart(mount)
	for _,ch in ipairs(mount:GetChildren()) do ch:Destroy() end
	local src = HeadsFolder:FindFirstChild(headName)
	if not src then return end
	local new = src:Clone()
	new.Parent = mount
	if new:IsA("Model") and not new.PrimaryPart then
		local pp = new:FindFirstChildWhichIsA("BasePart", true)
		if pp then new.PrimaryPart = pp end
	end
	if ref then
		if new:IsA("Model") then new:PivotTo(ref.CFrame)
		elseif new:IsA("BasePart") then new.CFrame = ref.CFrame end
	end
end

local function setBodyById(pet, bodyId)
	local root = pet:FindFirstChild("PetRoot") or pet
	local body = root:FindFirstChild("BodyAttachmentPlace")
	if not body or not bodyId then return end
	if body:FindFirstChild(bodyId) then
		setOnlyChildVisible(body, bodyId)
	end
end

-- ---------- SAVE ----------
function M.capturePlayerState(plr)
	local uid = plr.UserId
	local out = {
		point   = nil,
		cages   = {},
		pets    = {},
		version = 2,
	}

	-- derive farm point name (from any cage)
	for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
		if cage:IsA("Model") and cage:GetAttribute("OwnerId") == uid then
			out.point = out.point or cage:GetAttribute("PointName")
		end
	end

	for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
		if cage:IsA("Model") and cage:GetAttribute("OwnerId") == uid then
			table.insert(out.cages, {
				CageId    = cage:GetAttribute("CageId"),
				Level     = tonumber(cage:GetAttribute("Level")) or 1,
				PointName = cage:GetAttribute("PointName"),
				PetId     = cage:GetAttribute("PetId"),       -- may be ""
				RespawnAt = cage:GetAttribute("PetRespawnAt") -- NEW: persist countdown
			})
		end
	end

	for _,pet in ipairs(PETS_FOLDER:GetChildren()) do
		if pet:IsA("Model") and pet:GetAttribute("CageId") then
			local cageId = pet:GetAttribute("CageId")
			local ownerOk = false
			for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
				if cage:IsA("Model")
					and cage:GetAttribute("CageId")==cageId
					and cage:GetAttribute("OwnerId")==uid then
					ownerOk = true
					break
				end
			end
			if ownerOk then
				local pid = pet:GetAttribute("PetId")
				if pid and pid ~= "" then
					out.pets[pid] = {
						PetId      = pid,
						CageId     = cageId,
						BodyLevel  = pet:GetAttribute("BodyLevel") or 1,
						HeadLevel  = pet:GetAttribute("HeadLevel") or (pet:GetAttribute("BodyLevel") or 1),
						HeadId     = pet:GetAttribute("HeadId") or "",
						BodyId     = pet:GetAttribute("BodyId") or "",
						-- NEW: persist indices used by PetUpgrade:
						HeadIndex  = pet:GetAttribute("HeadIndex") or 1,
						BodyIndex  = pet:GetAttribute("BodyIndex") or (pet:GetAttribute("HeadIndex") or 1),
						Mutated    = pet:GetAttribute("Mutated") or false,
					}
				end
			end
		end
	end

	return out
end

function M.savePlayer(plr)
	local state = M.capturePlayerState(plr)
	dsSet(plr.UserId, state)
	return state
end

-- ---------- LOAD ----------

-- Get all slot BaseParts under farm (name starts with "Point" case-insensitive)
local function farmSlots(farmModel)
	if not farmModel or not farmModel.Parent then return {} end
	local root = farmModel:FindFirstChild("Farm")
	if root and root:IsA("Model") then
		farmModel = root
	end
	local pts = {}
	for _,ch in ipairs(farmModel:GetDescendants()) do
		if ch:IsA("BasePart") then
			local n = ch.Name
			if n and n:lower():match("^point") then
				table.insert(pts, ch)
			end
		end
	end
	table.sort(pts, function(a,b) return a.Name < b.Name end)
	return pts
end


local function cageById(cageId)
	for _,c in ipairs(CAGES_FOLDER:GetChildren()) do
		if c:IsA("Model") and c:GetAttribute("CageId")==cageId then return c end
	end
	return nil
end


local function resolveCF(slotOrModel)
	if typeof(slotOrModel) == "CFrame" then return slotOrModel end
	if typeof(slotOrModel) == "Instance" then
		local bp = slotOrModel:IsA("BasePart") and slotOrModel or slotOrModel:FindFirstChildWhichIsA("BasePart", true)
		if bp then return bp.CFrame end
	end
	return nil
end

-- index farm slots by name
local function indexSlotsByName(slots)
	local map = {}
	for _,s in ipairs(slots) do map[s.Name] = s end
	return map
end

-- nuke owner’s existing content to avoid duplicates on restore
local function wipeOwnerWorld(uid)
	for _,pet in ipairs(PETS_FOLDER:GetChildren()) do
		if pet:IsA("Model") and pet:GetAttribute("OwnerId")==uid then pet:Destroy() end
	end
	for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
		if cage:IsA("Model") and cage:GetAttribute("OwnerId")==uid then cage:Destroy() end
	end
end

-- expose a tiny probe so FarmPlacement can know if a player has a save
function M.hasSave(userId)
	local d = dsGet(userId)
	return d and type(d)=="table" and d.cages and #d.cages>0
end

-- IMPORTANT: parent first, then pivot; also mark slot Occupied if we have a part
local function spawnCageAt(slotPart, ownerId, pointName, level, cageId, petId)
	if not CagePrefab or not slotPart then return nil end
	local c = CagePrefab:Clone()
	if not c.PrimaryPart then
		local pp=c:FindFirstChildWhichIsA("BasePart",true); if pp then c.PrimaryPart=pp end
	end

	-- parent first so PivotTo applies
	c.Parent = CAGES_FOLDER

	-- normalize numeric level
	local lvl = tonumber(level) or 1

	-- attributes
	c:SetAttribute("OwnerId", ownerId)
	c:SetAttribute("PointName", pointName or slotPart.Name)
	c:SetAttribute("CageId", cageId or ("cage-"..tostring(math.random(1,1e9))))
	c:SetAttribute("PetId",  petId or "")
	c:SetAttribute("Level",  lvl)

	-- place at the slot
	local cf = resolveCF(slotPart)
	if cf then c:PivotTo(cf) end

	-- mark the slot so FarmSpawner won’t re-use it
	slotPart:SetAttribute("Occupied", true)
	slotPart:SetAttribute("OwnerId", ownerId)

	return c
end


local function sortByAttr(folder, attr)
	local t = folder:GetChildren()
	table.sort(t,function(a,b)
		local ia=a:GetAttribute(attr) or tonumber(a.Name:match("%d+")) or 0
		local ib=b:GetAttribute(attr) or tonumber(b.Name:match("%d+")) or 0
		return ia<ib
	end)
	return t
end

local function indexFromName(folder, name, indexAttr)
	if not folder or not name or name == "" then return nil end
	local bestIdx, bestOrder = nil, math.huge
	for _,it in ipairs(folder:GetChildren()) do
		if it.Name == name then
			-- prefer explicit index attribute, else keep first exact match
			local idx = it:GetAttribute(indexAttr)
			if typeof(idx) == "number" then return idx end
			bestIdx = bestIdx or 1
		end
	end
	return bestIdx
end

local function spawnPetForCage(cage, petData)
	if not cage or not PetPrefab then return nil end

	-- derive indices if only ids were saved
	local bodyIdx = petData.BodyIndex or 1
	local headIdx = petData.HeadIndex or 1

	local p = PetPrefab:Clone()
	-- set attribs FIRST so PetUpgrade hook attaches correct parts on parent
	p:SetAttribute("PetId",     petData.PetId or ("pet-"..tostring(math.random(1,1e9))))
	p:SetAttribute("CageId",    cage:GetAttribute("CageId"))
	p:SetAttribute("BodyLevel", petData.BodyLevel or 1)
	p:SetAttribute("HeadLevel", petData.HeadLevel or (petData.BodyLevel or 1))
	p:SetAttribute("HeadId",    petData.HeadId or "")
	p:SetAttribute("BodyId",    petData.BodyId or "")
	p:SetAttribute("HeadIndex", headIdx)
	p:SetAttribute("BodyIndex", bodyIdx)
	p:SetAttribute("Mutated",   petData.Mutated and true or false)
	p:SetAttribute("OwnerId",   cage:GetAttribute("OwnerId"))

	p.Parent = PETS_FOLDER  -- triggers PetUpgrade to build body/head

	local base=cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart",true)
	if base then p:PivotTo(base.CFrame) end

	cage:SetAttribute("PetId", p:GetAttribute("PetId"))
	return p
end


-- Remove any existing world content for this owner (prevents duplicates on load)
local function wipeOwnerWorld(uid)
	for _,pet in ipairs(PETS_FOLDER:GetChildren()) do
		if pet:IsA("Model") and pet:GetAttribute("OwnerId")==uid then pet:Destroy() end
	end
	for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
		if cage:IsA("Model") and cage:GetAttribute("OwnerId")==uid then cage:Destroy() end
	end
end

-- build a name->slot map
local function indexSlotsByName(slots)
	local map = {}
	for _,s in ipairs(slots) do map[s.Name] = s end
	return map
end

local function setLegacyNextPetAt(cage, when)
	local nv = cage:FindFirstChild("NextPetAt")
	if when == nil then
		if nv then nv:Destroy() end
		return
	end
	if not nv then
		nv = Instance.new("NumberValue")
		nv.Name = "NextPetAt"
		nv.Parent = cage
	end
	nv.Value = when
end

local function scheduleRespawnAfterLoad(cage: Model, when: number)
	-- stamp flags for clients/UI
	cage:SetAttribute("PetRespawnAt", when)
	setLegacyNextPetAt(cage, when)
	pcall(function() if CageRespawnSync then CageRespawnSync:FireAllClients(cage, when) end end)

	local now = workspace:GetServerTimeNow()
	local delaySec = math.max(0, when - now)
	task.delay(delaySec, function()
		if not cage or not cage.Parent then return end
		-- spawn a fresh level-1 non-mut pet (your normal respawn behavior)
		local bodyLevel = 1
		local petData = { BodyLevel = bodyLevel, HeadLevel = bodyLevel, Mutated = false }
		-- re-use your spawnPetForCage from Persistence (which sets indices and lets PetUpgrade attach)
		if spawnPetForCage then
			local hi, bi = pickRandomIndices()
			spawnPetForCage(cage, { BodyLevel=1, HeadLevel=1, HeadIndex=hi, BodyIndex=bi, HeadId="", BodyId="", Mutated=false })
		end
		cage:SetAttribute("PetRespawnAt", nil)
		setLegacyNextPetAt(cage, nil)
		pcall(function() if CageRespawnSync then CageRespawnSync:FireAllClients(cage, nil) end end)
	end)
end

function M.applyPlayer(plr, farmModel)
	local uid  = plr.UserId
	local data = dsGet(uid)
	if not data or type(data) ~= "table" or not data.cages or #data.cages==0 then
		return
	end

	-- 1) remove any pre-existing content for this owner to avoid duplicates
	wipeOwnerWorld(uid)

	-- 2) collect farm slots and a quick-lookup by name
	local slots       = farmSlots(farmModel)
	local slotByName  = indexSlotsByName(slots)
	local taken       = {}  -- set of slot instances we’ve assigned during this restore

	-- helper: pick first free slot (stable order)
	local function firstFreeSlot()
		for _,s in ipairs(slots) do
			if not taken[s] then return s end
		end
		return nil
	end

	-- 3) restore cages
	for _,rec in ipairs(data.cages) do
		-- choose slot: by saved name if valid; else first free
		local slot = slotByName[rec.PointName]
		if not slot then
			slot = firstFreeSlot()
		end
		if not slot then
			warn("[Persistence] no available slot to place cage", rec.CageId, "— skipping")
		else
			taken[slot] = true
			local lvl = tonumber(rec.Level) or 1
			local cage = spawnCageAt(slot, uid, slot.Name, lvl, rec.CageId, rec.PetId)
			
			-- after you have: local cage = spawnCageAt(slot, uid, slot.Name, lvl, rec.CageId, rec.PetId)

			local now = workspace:GetServerTimeNow()
			local petData = rec.PetId and data.pets and data.pets[rec.PetId] or nil

			if petData then
				-- Your existing rebuild path (destroy present & spawn with indices so PetUpgrade attaches)
				local present = nil
				for _,p in ipairs(PETS_FOLDER:GetChildren()) do
					if p:IsA("Model") and p:GetAttribute("PetId")==rec.PetId then present = p break end
				end
				if present then present:Destroy() end
				spawnPetForCage(cage, petData)
			else
				-- No valid pet snapshot — rely on RespawnAt or spawn now
				local when = tonumber(rec.RespawnAt)
				
				if when and when > now then
					-- future respawn → show countdown, spawn later (already randomized in scheduler)
					scheduleRespawnAfterLoad(cage, when)
				else
					-- time passed OR no respawn timestamp → spawn now with random indices
					local hi, bi = pickRandomIndices()
					spawnPetForCage(cage, {
						BodyLevel = 1, HeadLevel = 1,
						HeadIndex = hi, BodyIndex = bi,
						HeadId = "", BodyId = "",
						Mutated = false
					})
				end
			end

		end
	end
end


return M
