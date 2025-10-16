-- ServerScriptService/Services/SellPet.server.lua

local RS          = game:GetService("ReplicatedStorage")
local Players     = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Remotes         = RS:WaitForChild("Remotes")
local SellPetEv       = Remotes:WaitForChild("SellPet")
local CageRespawnSync = Remotes:FindFirstChild("CageRespawnSync") or Instance.new("RemoteEvent", Remotes)
CageRespawnSync.Name  = "CageRespawnSync"

local Config  = require(RS:WaitForChild("Shared"):WaitForChild("Config"))
local Pricing = require(RS:WaitForChild("Shared"):WaitForChild("Pricing"))
local Money   = require(game.ServerScriptService.Modules.PlayerMoney)
local Sfx     = require(RS.Shared.Sfx)

local CagesFolder = workspace:WaitForChild("Cages")
local PetsFolder  = workspace:WaitForChild("Pets")

-- Prefab
local function getPetPrefab()
	local prefabs = RS:FindFirstChild("Prefabs")
	if prefabs and prefabs:FindFirstChild("Pet") then return prefabs.Pet end
	if RS:FindFirstChild("Pet") then return RS.Pet end
	warn("[SellPet] Pet prefab not found")
	return nil
end
local PetPrefab = getPetPrefab()

-- Utils
local function toNum(v) local n=tonumber(v); return n end
local function sameUser(a,b) return toNum(a) ~= nil and toNum(a) == toNum(b) end

local function resolveCage(fromInst: Instance?): Model?
	if not fromInst then return nil end
	local a = fromInst
	while a and a.Parent do
		if a:IsA("Model") and a.Parent == CagesFolder then return a end
		a = a.Parent
	end
	return nil
end

local function pickRandomIndices()
	local Heads  = (RS:FindFirstChild("Heads")  or Instance.new("Folder")):GetChildren()
	local Bodies = (RS:FindFirstChild("Bodies") or Instance.new("Folder")):GetChildren()
	local hc, bc = #Heads, #Bodies
	if hc == 0 then return 1, 1 end
	local hi = math.random(1, math.min(5, hc))
	local bi = (bc > 0) and math.clamp(hi, 1, bc) or 1
	return hi, bi
end

-- Spawn a pet in a cage. Accepts optional petData (indices/levels).
local function spawnPetForCage(cage: Model, petData: table?)
	if not PetPrefab or not cage or not cage.Parent then return end
	petData = petData or {}

	local pet  = PetPrefab:Clone()
	local petId  = "pet-" .. HttpService:GenerateGUID(false)
	local cageId = cage:GetAttribute("CageId") or ("cage-" .. HttpService:GenerateGUID(false))

	-- write cage links/flags
	cage:SetAttribute("CageId", cageId)
	cage:SetAttribute("PetId",  petId)
	cage:SetAttribute("PetRespawnAt", nil)
	-- legacy NumberValue (for any older UIs still watching it)
	local nv = cage:FindFirstChild("NextPetAt"); if nv then nv:Destroy() end

	-- set pet attributes BEFORE parenting so PetUpgrade builds visuals properly
	pet:SetAttribute("PetId",     petId)
	pet:SetAttribute("CageId",    cageId)
	pet:SetAttribute("OwnerId",   cage:GetAttribute("OwnerId"))
	pet:SetAttribute("BodyLevel", petData.BodyLevel or 1)
	pet:SetAttribute("HeadLevel", petData.HeadLevel or (petData.BodyLevel or 1))
	pet:SetAttribute("Mutated",   petData.Mutated and true or false)

	if petData.HeadIndex then pet:SetAttribute("HeadIndex", petData.HeadIndex) end
	if petData.BodyIndex then pet:SetAttribute("BodyIndex", petData.BodyIndex) end
	pet:SetAttribute("HeadId", petData.HeadId or "")
	pet:SetAttribute("BodyId", petData.BodyId or "")

	-- parent AFTER attributes so client hooks see them
	pet.Parent = PetsFolder

	-- place at cage
	local base = cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart", true)
	if base then pet:PivotTo(base.CFrame) end

	return pet
end

local RESPAWN_SEC = Config.PET_RESPAWN_SEC or 20

local function ensureNextPetNumberValue(cage: Instance, when: number?)
	-- keep legacy NV in sync for billboards that still read it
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

local function schedulePetRespawn(cage: Model, whenAbs: number?)
	if not cage or not cage.Parent then return end
	local now  = workspace:GetServerTimeNow()
	local when = whenAbs or (now + RESPAWN_SEC)

	-- stamp flags for save & UI
	cage:SetAttribute("PetRespawnAt", when)
	ensureNextPetNumberValue(cage, when)
	pcall(function() CageRespawnSync:FireAllClients(cage, when) end)

	-- spawn later (or immediately if time already passed)
	local delaySec = math.max(0, when - now)
	task.delay(delaySec, function()
		if not cage or not cage.Parent then return end
		local ownerId = cage:GetAttribute("OwnerId")
		if not ownerId or not Players:GetPlayerByUserId(toNum(ownerId) or -1) then return end

		local hi, bi = pickRandomIndices()
		spawnPetForCage(cage, {
			BodyLevel = 1, HeadLevel = 1,
			HeadIndex = hi, BodyIndex = bi,
			HeadId = "", BodyId = "",
			Mutated = false
		})

		pcall(function() CageRespawnSync:FireAllClients(cage, nil) end)
	end)
end

-- Find current pet for a cage
local function getPetForCage(cage: Model): Model?
	local pid = cage:GetAttribute("PetId")
	if pid and pid ~= "" then
		for _,p in ipairs(PetsFolder:GetChildren()) do
			if p:IsA("Model") and p:GetAttribute("PetId") == pid then return p end
		end
	end
	-- fallback: nearest by CageId
	local cid = cage:GetAttribute("CageId")
	if cid and cid ~= "" then
		for _,p in ipairs(PetsFolder:GetChildren()) do
			if p:IsA("Model") and p:GetAttribute("CageId") == cid then return p end
		end
	end
	return nil
end

SellPetEv.OnServerEvent:Connect(function(plr, plateOrCage)
	if not plr or not plateOrCage or not plateOrCage.Parent then return end

	-- resolve cage
	local cage = (plateOrCage:IsA("Model") and plateOrCage.Parent == CagesFolder) and plateOrCage or resolveCage(plateOrCage)
	if not cage or not cage.Parent then return end

	-- owner-only (numbers can be stored as strings in Attributes)
	local ownerId = cage:GetAttribute("OwnerId")
	if not sameUser(ownerId, plr.UserId) then
		return
	end

	local pet = getPetForCage(cage)
	if not pet then
		-- no pet to sell; silently ignore (client Sell button should be disabled by UI)
		return
	end

	-- compute price from actual pet just before destroy
	local lvl = tonumber(pet:GetAttribute("BodyLevel")) or 1
	local mut = (pet:GetAttribute("Mutated") == true)
	local price = Pricing.petPrice(lvl, mut)
	Money.add(plr, price)

	-- sfx at the cage
	pcall(function() Sfx.playAt(cage.PrimaryPart or cage, "SELL") end)

	-- destroy pet
	pet:Destroy()

	-- clear cage and schedule respawn (with countdown + random indices)
	cage:SetAttribute("PetId", "")
	schedulePetRespawn(cage)
end)
