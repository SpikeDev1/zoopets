local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local HttpService=game:GetService("HttpService")

local Remotes=RS:WaitForChild("Remotes")
local SellPet=Remotes:WaitForChild("SellPet")
local Pricing=require(RS:WaitForChild("Shared"):WaitForChild("Pricing"))
local Money=require(game.ServerScriptService.Modules.PlayerMoney)
local Sfx=require(game.ReplicatedStorage.Shared.Sfx)

local CagesFolder=workspace:WaitForChild("Cages")
local PetsFolder=workspace:WaitForChild("Pets")

-- безопасно получаем префаб питомца
local function getPetPrefab()
	-- предпочитаем ReplicatedStorage/Prefabs/Pet
	local prefabs=RS:FindFirstChild("Prefabs")
	if prefabs and prefabs:FindFirstChild("Pet") then return prefabs.Pet end
	-- запасной вариант: ReplicatedStorage/Pet
	if RS:FindFirstChild("Pet") then return RS.Pet end
	warn("[SellPet] Pet prefab not found (expected ReplicatedStorage/Prefabs/Pet)")
	return nil
end

local PetPrefab=getPetPrefab()

local function cageFromAny(inst)
	local a=inst
	while a and a.Parent do
		if a:IsA("Model") and a.Parent==CagesFolder then return a end
		a=a.Parent
	end
	return nil
end

local function petById(petId)
	if not petId or petId=="" then return nil end
	for _,p in ipairs(PetsFolder:GetChildren()) do
		if p:IsA("Model") and p:GetAttribute("PetId")==petId then return p end
	end
	return nil
end

local function petForCage(cage)
	local pid=cage:GetAttribute("PetId")
	local p=petById(pid)
	if p then return p end
	-- на случай несинхрона ищем ближайшего
	local cp=cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart",true)
	local best,bestD=nil,1e9
	for _,cand in ipairs(PetsFolder:GetChildren()) do
		if cand:IsA("Model") then
			local bp=cand:FindFirstChildWhichIsA("BasePart",true)
			if bp and cp then
				local d=(bp.Position-cp.Position).Magnitude
				if d<bestD then best=cand bestD=d end
			end
		end
	end
	return best
end

-- спавн нового питомца в клетке
local function spawnPetForCage(cage)
	if not PetPrefab or not cage or not cage.Parent then return end
	local pet=PetPrefab:Clone()
	pet.Parent=PetsFolder

	local petId="pet-"..HttpService:GenerateGUID(false)
	local cageId=cage:GetAttribute("CageId") or ("cage-"..HttpService:GenerateGUID(false))
	cage:SetAttribute("CageId",cageId)
	cage:SetAttribute("PetId",petId)

	pet:SetAttribute("PetId",petId)
	pet:SetAttribute("CageId",cageId)
	if pet:GetAttribute("BodyLevel")==nil then pet:SetAttribute("BodyLevel",1) end
	if pet:GetAttribute("Mutated")==nil then pet:SetAttribute("Mutated",false) end

	local base=cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart",true)
	local cf=(base and base.CFrame or cage:GetPivot())
	pet:PivotTo(cf)

	return pet
end

-- показать обратный отсчет на клиенте через NumberValue
local function showRespawnCountdown(cage, seconds)
	local nv=cage:FindFirstChild("NextPetAt")
	if not nv then
		nv=Instance.new("NumberValue")
		nv.Name="NextPetAt"
		nv.Parent=cage
	end
	nv.Value=workspace:GetServerTimeNow()+(seconds or 20)
end

-- планировщик респауна (с защитой от повторов)
local function schedulePetRespawn(cage, seconds)
	if not cage or not cage.Parent then return end
	local token="t"..tick()..math.random()
	cage:SetAttribute("RespawnToken",token)
	showRespawnCountdown(cage, seconds or 20)

	task.spawn(function()
		local deadline=cage:FindFirstChild("NextPetAt") and cage.NextPetAt.Value or (workspace:GetServerTimeNow()+20)
		while workspace:GetServerTimeNow()<deadline do
			if not cage.Parent then return end
			if cage:GetAttribute("RespawnToken")~=token then return end
			task.wait(0.25)
		end
		if not cage.Parent then return end
		if cage:GetAttribute("RespawnToken")~=token then return end

		spawnPetForCage(cage)
		local nv=cage:FindFirstChild("NextPetAt")
		if nv then nv.Value=0 end
		cage:SetAttribute("RespawnToken",nil)
	end)
end

SellPet.OnServerEvent:Connect(function(plr,plateOrCage)
	if not plr or not plateOrCage or not plateOrCage.Parent then return end
	local cage
	if plateOrCage:IsA("Model") and plateOrCage.Parent==CagesFolder then
		cage=plateOrCage
	else
		cage=cageFromAny(plateOrCage)
	end
	if not cage then return end

	local pet=petForCage(cage); if not pet then return end
	local lvl=pet:GetAttribute("BodyLevel") or 1
	local mut=pet:GetAttribute("Mutated") or false

	local price=Pricing.petPrice(lvl,mut)
	Money.add(plr,price)
	Sfx.playAt(cage, "SELL")
	-- уничтожаем питомца и запускаем таймер респауна
	pet:Destroy()
	schedulePetRespawn(cage, 20)
end)
