local DataStoreService = game:GetService("DataStoreService")
local RunService       = game:GetService("RunService")
local RS               = game:GetService("ReplicatedStorage")

local CAGES_FOLDER = workspace:WaitForChild("Cages")
local PETS_FOLDER  = workspace:WaitForChild("Pets")

local HeadsFolder  = RS:FindFirstChild("Heads") -- папка с головами по именам
local BodiesFolder=RS:WaitForChild("Bodies")
local Prefabs      = RS

local M = {}

local function getCagePrefab()
	-- основной путь как в FarmSpawner
	local cage = RS:FindFirstChild("Cage")
	if cage then return cage end
	-- запасной вариант
	local prefabs = RS:FindFirstChild("Prefabs")
	return prefabs and prefabs:FindFirstChild("Cage") or nil
end

local function getPetPrefab()
	-- основной путь как в FarmSpawner
	local pet = RS:FindFirstChild("Pet")
	if pet then return pet end
	-- запасной вариант
	local prefabs = RS:FindFirstChild("Prefabs")
	return prefabs and prefabs:FindFirstChild("Pet") or nil
end

local CagePrefab = getCagePrefab()
local PetPrefab  = getPetPrefab()

if not CagePrefab then warn("[Persistence] ReplicatedStorage.Cage not found") end
if not PetPrefab  then warn("[Persistence] ReplicatedStorage.Pet not found")  end

local mem = {} -- fallback-хранилище для Studio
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
		else if new:IsA("BasePart") then new.CFrame = ref.CFrame end end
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

-- ========= CAPTURE (SAVE) =========
function M.capturePlayerState(plr)
	local uid = plr.UserId
	local out = {
		point   = nil,         -- имя точки фермы
		cages   = {},          -- список клеток игрока
		pets    = {},          -- petId → данные питомца
		version = 2,
	}

	-- ловим любую клетку этого игрока, чтобы взять point (если клетка хранит PointName)
	for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
		if cage:IsA("Model") and cage:GetAttribute("OwnerId") == uid then
			out.point = out.point or cage:GetAttribute("PointName")
		end
	end

	for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
		if cage:IsA("Model") and cage:GetAttribute("OwnerId") == uid then
			table.insert(out.cages, {
				CageId   = cage:GetAttribute("CageId"),
				Level    = cage:GetAttribute("Level") or 1,
				PointName= cage:GetAttribute("PointName"),
				PetId    = cage:GetAttribute("PetId"),
			})
		end
	end

	for _,pet in ipairs(PETS_FOLDER:GetChildren()) do
		if pet:IsA("Model") and pet:GetAttribute("CageId") then
			-- принадлежность по cage → далее cage.OwnerId проверим
			local cageId = pet:GetAttribute("CageId")
			local ownerOk = false
			for _,cage in ipairs(CAGES_FOLDER:GetChildren()) do
				if cage:IsA("Model") and cage:GetAttribute("CageId")==cageId and cage:GetAttribute("OwnerId")==uid then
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

-- ========= APPLY (LOAD) =========
local function farmSlots(farmModel)
	-- безопасно: всегда возвращаем таблицу
	if not farmModel or not farmModel.Parent then return {} end

	-- если префаб имеет вложенную модель "Farm", берём её как корень
	local root = farmModel:FindFirstChild("Farm")
	if root and root:IsA("Model") then
		farmModel = root
	end

	local pts = {}
	-- точки могут лежать как непосредственно под root, так и глубже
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

local function spawnCageAt(cf, ownerId, pointName, level, cageId, petId)
	if not CagePrefab then return nil end
	local c = CagePrefab:Clone()
	if not c.PrimaryPart then
		local pp=c:FindFirstChildWhichIsA("BasePart",true); if pp then c.PrimaryPart=pp end
	end
	c:SetAttribute("OwnerId", ownerId)
	c:SetAttribute("PointName", pointName or "")
	c:SetAttribute("CageId", cageId or ("cage-"..tostring(math.random(1,1e9))))
	c:SetAttribute("PetId",  petId or "")
	c:SetAttribute("Level",  level or 1)
	c:PivotTo(cf)
	c.Parent = CAGES_FOLDER
	return c
end

local function pickIdxName(folder, attr)
	local list=folder:GetChildren()
	table.sort(list,function(a,b)
		local ia=a:GetAttribute(attr) or tonumber(a.Name:match("%d+")) or 0
		local ib=b:GetAttribute(attr) or tonumber(b.Name:match("%d+")) or 0
		return ia<ib
	end)
	if #list==0 then return 1,"" end
	local limit=math.min(5,#list)
	local i=math.random(1,limit)
	return i,list[i].Name
end

local function sortByAttr(folder, attr)
	local t=folder:GetChildren()
	table.sort(t,function(a,b)
		local ia=a:GetAttribute(attr) or tonumber(a.Name:match("%d+")) or 0
		local ib=b:GetAttribute(attr) or tonumber(b.Name:match("%d+")) or 0
		return ia<ib
	end)
	return t
end

local function spawnPetForCage(cage, petData)
	if not cage or not PetPrefab then return nil end
	local H=sortByAttr(HeadsFolder,"HeadIndex")
	local B=sortByAttr(BodiesFolder,"BodyIndex")
	if (not petData.HeadId or petData.HeadId=="") and #H>0 then
		local hi=math.random(1, math.min(5,#H))
		petData.HeadIndex=hi
		petData.HeadId=H[hi].Name
	end
	if (not petData.BodyId or petData.BodyId=="") and #B>0 then
		local hi=petData.HeadIndex or 1
		local bi=math.clamp(hi,1,#B)
		petData.BodyIndex=bi
		petData.BodyId=B[bi].Name
	end

	local p=PetPrefab:Clone()
	p:SetAttribute("PetId",petData.PetId or ("pet-"..tostring(math.random(1,1e9))))
	p:SetAttribute("CageId",cage:GetAttribute("CageId"))
	p:SetAttribute("BodyLevel",petData.BodyLevel or 1)
	p:SetAttribute("HeadLevel",petData.HeadLevel or (petData.BodyLevel or 1))
	p:SetAttribute("HeadId",petData.HeadId or "")
	p:SetAttribute("BodyId",petData.BodyId or "")
	p:SetAttribute("HeadIndex",petData.HeadIndex or 1)
	p:SetAttribute("BodyIndex",petData.BodyIndex or 1)
	p:SetAttribute("Mutated",petData.Mutated and true or false)
	p:SetAttribute("OwnerId", cage:GetAttribute("OwnerId"))
	
	local base=cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart",true)
	if base then p:PivotTo(base.CFrame) end
	p.Parent=PETS_FOLDER
	if p:GetAttribute("HeadId")~="" then attachHeadByName(p,p:GetAttribute("HeadId")) end
	if p:GetAttribute("BodyId")~="" then setBodyById(p,p:GetAttribute("BodyId")) end
	cage:SetAttribute("PetId",p:GetAttribute("PetId"))
	return p
end

function M.applyPlayer(plr, farmModel)
	local uid = plr.UserId
	local data = dsGet(uid) or {}
	-- если нет сохранения: ничего не делаем, остальная логика спавна/таймеров отработает отдельно
	if not data or type(data) ~= "table" then return end

	local slots = farmSlots(farmModel)
	-- создаём/обновляем клетки
	for _,rec in ipairs(data.cages or {}) do
		local cage = cageById(rec.CageId)
		if not cage then
			-- ищем slot по имени
			local slotCF = nil
			for _,s in ipairs(slots) do
				if s.Name == rec.PointName then slotCF = s.CFrame break end
			end
			-- fallback: первый слот
			slotCF = slotCF or (slots[1] and slots[1].CFrame)
			if slotCF then
				cage = spawnCageAt(slotCF, uid, rec.PointName, rec.Level, rec.CageId, rec.PetId)
			end
		else
			cage:SetAttribute("OwnerId", uid)
			cage:SetAttribute("PointName", rec.PointName or cage:GetAttribute("PointName"))
			cage:SetAttribute("Level", rec.Level or (cage:GetAttribute("Level") or 1))
			cage:SetAttribute("PetId", rec.PetId or "")
		end

		if cage and rec.PetId and data.pets and data.pets[rec.PetId] then
			local petData = data.pets[rec.PetId]
			local present = nil
			for _,p in ipairs(PETS_FOLDER:GetChildren()) do
				if p:IsA("Model") and p:GetAttribute("PetId")==rec.PetId then present = p break end
			end
			if not present then
				spawnPetForCage(cage, petData)
			else
				-- обновим состояние существующего
				present:SetAttribute("BodyLevel", petData.BodyLevel or 1)
				present:SetAttribute("HeadLevel", petData.HeadLevel or (petData.BodyLevel or 1))
				present:SetAttribute("HeadId", petData.HeadId or "")
				present:SetAttribute("BodyId", petData.BodyId or "")
				present:SetAttribute("Mutated", petData.Mutated and true or false)
				if petData.HeadId and petData.HeadId~="" then attachHeadByName(present, petData.HeadId) end
				if petData.BodyId and petData.BodyId~="" then setBodyById(present, petData.BodyId) end
			end
		end
	end
end

return M
