local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")

local Id=require(game.ServerScriptService.Modules.IdService)
local Index=require(game.ServerScriptService.Modules.WorldIndex)

local FarmsFolder=workspace:WaitForChild("Farms")
local CagesFolder=workspace:FindFirstChild("Cages") or Instance.new("Folder",workspace); CagesFolder.Name="Cages"
local PetsFolder=workspace:FindFirstChild("Pets") or Instance.new("Folder",workspace); PetsFolder.Name="Pets"

local CagePrefab=RS:WaitForChild("Cage")
local PetPrefab=RS:WaitForChild("Pet")

local HeadsFolder=RS:WaitForChild("Heads")
local BodiesFolder=RS:WaitForChild("Bodies")

local function anyBasePart(o) if o:IsA("BasePart") then return o end return o:FindFirstChildWhichIsA("BasePart",true) end
local function ensurePrimaryPart(m) if m:IsA("Model") and not m.PrimaryPart then local pp=anyBasePart(m); if pp then m.PrimaryPart=pp end end end
local function prefabToModel(p)
	if p:IsA("Model") then local m=p:Clone() ensurePrimaryPart(m) return m else local m=Instance.new("Model"); m.Name=p.Name; local c=p:Clone(); c.Parent=m; m.PrimaryPart=c; return m end
end

local function getFarmFor(userId)
	for _,m in ipairs(FarmsFolder:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("OwnerId")==userId then return m end
	end
	return nil
end

local function farmRoot(farmModel)
	if not farmModel then return nil end
	local inner=farmModel:FindFirstChild("Farm")
	return (inner and inner:IsA("Model")) and inner or farmModel
end

local function getPoints(farmModel)
	local root=farmRoot(farmModel); if not root then return {} end
	local t={}
	for _,d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.Name:lower():match("^point") then
			table.insert(t,d)
		end
	end
	table.sort(t,function(a,b) return a.Name<b.Name end)
	return t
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

local function placePetNear(cage,petId)
	local pet=PetPrefab:Clone()
	pet.Parent=PetsFolder
	pet:SetAttribute("PetId",petId or Id.new("pet"))
	pet:SetAttribute("CageId",cage:GetAttribute("CageId"))
	pet:SetAttribute("OwnerId",cage:GetAttribute("OwnerId"))
	pet:SetAttribute("PrefabId","Pet")
	if pet:GetAttribute("BodyLevel")==nil then pet:SetAttribute("BodyLevel",1) end
	if pet:GetAttribute("Mutated")==nil then pet:SetAttribute("Mutated",false) end

	local H=sortByAttr(HeadsFolder,"HeadIndex")
	local B=sortByAttr(BodiesFolder,"BodyIndex")
	local hi=math.random(1, math.min(5,#H))
	local bi=math.clamp(hi,1,#B)
	pet:SetAttribute("HeadIndex",hi)
	pet:SetAttribute("HeadId",H[hi] and H[hi].Name or "")
	pet:SetAttribute("BodyIndex",bi)
	pet:SetAttribute("BodyId",B[bi] and B[bi].Name or "")

	local base=anyBasePart(cage) or cage.PrimaryPart
	local cf=(base and base.CFrame or cage:GetPivot())
	pet:PivotTo(cf)
	Index.registerPet(pet)
	return pet
end

local function spawnCageAt(point,level,ownerId,farmId)
	local cage=prefabToModel(CagePrefab); if not cage then return end
	cage.Parent=CagesFolder
	ensurePrimaryPart(cage)
	local cageId=Id.new("cage")
	cage:SetAttribute("CageId",cageId)
	cage:SetAttribute("FarmId",farmId or "")
	cage:SetAttribute("OwnerId",ownerId)
	cage:SetAttribute("PointName",point.Name)
	cage:SetAttribute("Level",level)
	cage:SetAttribute("PrefabId","Cage")
	cage:PivotTo(point.CFrame)
	Index.registerCage(cage)
	local pet=placePetNear(cage)
	cage:SetAttribute("PetId",pet:GetAttribute("PetId"))
	Index.link(cageId,pet:GetAttribute("PetId"))
	point:SetAttribute("Occupied",true)
	return cage
end

local function markOccupiedByExisting(points, ownerId)
	local map={}
	for _,p in ipairs(points) do map[p.Name]=p end
	for _,c in ipairs(CagesFolder:GetChildren()) do
		if c:IsA("Model") and c:GetAttribute("OwnerId")==ownerId then
			local pn=c:GetAttribute("PointName")
			if pn and map[pn] then map[pn]:SetAttribute("Occupied",true) end
		end
	end
end

local function freePoints(points)
	local t={}
	for _,p in ipairs(points) do
		if not p:GetAttribute("Occupied") then table.insert(t,p) end
	end
	return t
end

local function showCountdown(point,dur)
	local bb=point:FindFirstChild("CageTimer")
	if not bb then
		bb=Instance.new("BillboardGui"); bb.Name="CageTimer"; bb.Size=UDim2.new(0,140,0,36); bb.AlwaysOnTop=true; bb.StudsOffset=Vector3.new(0,3,0); bb.Adornee=point; bb.Parent=point
		local tl=Instance.new("TextLabel"); tl.Name="Text"; tl.Size=UDim2.new(1,0,1,0); tl.BackgroundTransparency=1; tl.TextScaled=true; tl.Font=Enum.Font.GothamBold; tl.TextColor3=Color3.new(0.1,0.1,0.1); tl.Parent=bb
	end
	local conn
	conn=point:GetAttributeChangedSignal("Occupied"):Connect(function() if point:GetAttribute("Occupied") then local t=point:FindFirstChild("CageTimer"); if t then t:Destroy() end if conn then conn:Disconnect() end end end)
	for t=dur,1,-1 do if point:GetAttribute("Occupied") or not point.Parent then break end point.CageTimer.Text.Text="Next cage in "..t.."s" task.wait(1) end
	if conn then conn:Disconnect() end
	if not point:GetAttribute("Occupied") then local t=point:FindFirstChild("CageTimer"); if t then t:Destroy() end end
end

local function startForPlayer(plr,farm)
	local uid=plr.UserId
	local points=getPoints(farm); if #points==0 then return end
	for _,p in ipairs(points) do if p:GetAttribute("Occupied")==nil then p:SetAttribute("Occupied",false) end end
	markOccupiedByExisting(points,uid)
	local anyOwned=false
	for _,c in ipairs(CagesFolder:GetChildren()) do if c:IsA("Model") and c:GetAttribute("OwnerId")==uid then anyOwned=true break end end
	if not anyOwned then
		if not points[1]:GetAttribute("Occupied") then spawnCageAt(points[1],1,uid,farm:GetAttribute("FarmId")) end
	end
	while farm.Parent and plr.Parent do
		local free=freePoints(points)
		if #free==0 then break end
		local pt=free[math.random(1,#free)]
		task.spawn(function() showCountdown(pt,20) end)
		task.wait(20)
		if farm.Parent
			and plr.Parent                      -- player still in game
			and Players:GetPlayerByUserId(uid)  -- owner online (belt & suspenders)
			and not pt:GetAttribute("Occupied") then

			spawnCageAt(pt, 1, uid, farm:GetAttribute("FarmId"))
		end
	end
end

local function waitPlayerFarm(plr, timeout)
	local t0=time()
	local farm=getFarmFor(plr.UserId)
	if farm then return farm end
	local conn
	repeat
		conn=FarmsFolder.ChildAdded:Connect(function(ch)
			if ch:IsA("Model") and ch:GetAttribute("OwnerId")==plr.UserId then farm=ch end
		end)
		task.wait(0.2)
		if conn then conn:Disconnect() conn=nil end
	until farm or (timeout and time()-t0>timeout)
	return farm
end

Players.PlayerAdded:Connect(function(plr)
	local farm=waitPlayerFarm(plr,15)
	if not farm then return end
	startForPlayer(plr,farm)
end)
