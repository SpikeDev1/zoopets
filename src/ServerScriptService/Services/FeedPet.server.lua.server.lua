local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = RS:WaitForChild("Remotes")
local FeedRequest = Remotes:WaitForChild("FeedRequest")
local InventorySync = Remotes:FindFirstChild("InventorySync")
local Sfx=require(game.ReplicatedStorage.Shared.Sfx)

local CagesFolder = workspace:WaitForChild("Cages")
local PetsFolder  = workspace:WaitForChild("Pets")
local HeadsFolder = RS:WaitForChild("Heads")

local DEBUG = true
local function dbg(...)
	if DEBUG then print("[Feed]", ...) end
end

local TYPE_ALIASES = {
	Grow1 = {"Grow1","Small","MushroomSmall","Mushroom Small"},
	Grow2 = {"Grow2","Medium","MushroomMedium","Mushroom Medium"},
	Mut   = {"Mut","Magic","MushroomMagic","Mushroom Magic"},
}

local function isAlias(name, list)
	for _,n in ipairs(list) do if n==name then return true end end
	return false
end

local function cageFromAny(inst)
	local a = inst
	while a and a.Parent do
		if a:IsA("Model") and a.Parent == CagesFolder and (a:GetAttribute("Level") ~= nil or a:GetAttribute("CageId") ~= nil) then
			return a
		end
		a = a.Parent
	end
	return nil
end

local function petById(petId)
	if not petId or petId == "" then return nil end
	for _,p in ipairs(PetsFolder:GetChildren()) do
		if p:IsA("Model") and p:GetAttribute("PetId") == petId then return p end
	end
	return nil
end

local function petForCage(cage)
	if not cage then return nil end
	local pid = cage:GetAttribute("PetId")
	local p = petById(pid)
	if p then return p end
	local cp = cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart", true)
	local best, bestD = nil, 1e9
	for _,cand in ipairs(PetsFolder:GetChildren()) do
		if cand:IsA("Model") then
			local bp = cand:FindFirstChildWhichIsA("BasePart", true)
			if bp and cp then
				local d = (bp.Position - cp.Position).Magnitude
				if d < bestD then best = cand; bestD = d end
			end
		end
	end
	return best
end

local function cageLevelCap(cage)
	local lv = (cage and cage:GetAttribute("Level")) or 1
	return math.clamp(lv,1,20)*3
end

local function intCount(inv, name)
	local v = inv:FindFirstChild(name)
	return (v and v:IsA("IntValue")) and v.Value or 0
end

local function itemsCount(inv, aliasList)
	local items = inv:FindFirstChild("Items")
	if not items then return 0 end
	local c = 0
	for _,sv in ipairs(items:GetChildren()) do
		if sv:IsA("StringValue") and isAlias(sv.Value, aliasList) then c += 1 end
	end
	return c
end

local function invCounts(inv)
	local g1 = intCount(inv,"Grow1")
	local g2 = intCount(inv,"Grow2")
	local mu = intCount(inv,"Mut")
	if g1 == 0 then g1 = itemsCount(inv, TYPE_ALIASES.Grow1) end
	if g2 == 0 then g2 = itemsCount(inv, TYPE_ALIASES.Grow2) end
	if mu == 0 then mu = itemsCount(inv, TYPE_ALIASES.Mut)   end
	return g1,g2,mu
end

local function removeOneFromItems(inv, aliasList)
	local items = inv:FindFirstChild("Items"); if not items then return false end
	for _,sv in ipairs(items:GetChildren()) do
		if sv:IsA("StringValue") and isAlias(sv.Value, aliasList) then sv:Destroy() return true end
	end
	return false
end

local function takeOne(inv, typ)
	local v = inv:FindFirstChild(typ)
	if v and v:IsA("IntValue") and v.Value > 0 then
		v.Value -= 1
		local total = inv:FindFirstChild("Total")
		if total then total.Value = math.max(0, total.Value - 1) end
		removeOneFromItems(inv, TYPE_ALIASES[typ])
		return true
	end
	if removeOneFromItems(inv, TYPE_ALIASES[typ]) then
		local total = inv:FindFirstChild("Total")
		if total then total.Value = math.max(0, total.Value - 1) end

		return true
	end
	return false
end

local function syncInv(plr, inv)
	if not InventorySync then return end
	local g1,g2,mu = invCounts(inv)
	local total = inv:FindFirstChild("Total")
	local capv  = inv:FindFirstChild("Capacity")
	local tot = total and total.Value or (g1+g2+mu)
	local cap = capv and capv.Value or 0
	InventorySync:FireClient(plr, {Grow1=g1, Grow2=g2, Mut=mu, Total=tot, Capacity=cap})
end

local function headMountFolder(pet)
	local root = pet:FindFirstChild("PetRoot") or pet
	local body = root:FindFirstChild("BodyAttachmentPlace") or root
	return body:FindFirstChild("HeadAttachmentPlace")
end

local function headPointCF(hf)
	if not hf then return nil end
	local hp = hf:FindFirstChild("HeadPoint")
	if hp and hp:IsA("BasePart") then return hp.CFrame end
	local bp = hf:FindFirstChildWhichIsA("BasePart", true)
	return bp and bp.CFrame or nil
end

local function sortedHeads()
	local list = HeadsFolder:GetChildren()
	table.sort(list, function(a,b) return a.Name < b.Name end)
	return list
end

local function attachHead(pet, idx)
	local hf=headMountFolder(pet); if not hf then return end
	local prev=hf:FindFirstChild("CurrentHead")
	local prevRootSize=nil
	local prevMeshSize=nil
	if prev then
		if prev:IsA("BasePart") then prevRootSize=prev.Size end
		local pm=prev:FindFirstChild("Mesh",true) or prev:FindFirstChild("MeshPart",true)
		if pm and pm:IsA("BasePart") then prevMeshSize=pm.Size end
	end
	for _,ch in ipairs(hf:GetChildren()) do if ch.Name=="CurrentHead" then ch:Destroy() end end

	local list=sortedHeads(); if #list==0 then return end
	idx=math.clamp(idx or 1,1,#list)
	local src=list[idx]
	local new=src:Clone(); new.Name="CurrentHead"; new.Parent=hf

	local target=headPointCF(hf)
	if new:IsA("BasePart") then
		if target then new.CFrame=target end
		if prevRootSize then new.Size=prevRootSize end
	end
	local mesh=new:FindFirstChild("Mesh",true) or new:FindFirstChild("MeshPart",true)
	if mesh and mesh:IsA("BasePart") then
		if target then mesh.CFrame=target end
		if prevMeshSize then mesh.Size=prevMeshSize end
	end

	pet:SetAttribute("HeadIndex",idx)
	pet:SetAttribute("HeadId",src.Name)
end

local function mutateHead(pet)
	local list=sortedHeads()
	if #list<=1 then pet:SetAttribute("Mutated",true) return end
	local cur=pet:GetAttribute("HeadIndex") or 1
	local new=cur
	repeat new=math.random(1,#list) until new~=cur
	attachHead(pet,new)
	pet:SetAttribute("Mutated",true)
end

FeedRequest.OnServerEvent:Connect(function(plr, cageOrPart)
	dbg("recv", plr and plr.Name, cageOrPart and cageOrPart:GetFullName() or "nil")
	if not plr or not cageOrPart or not cageOrPart.Parent then dbg("bad args"); return end
	local cage
	if cageOrPart:IsA("Model") and cageOrPart.Parent == CagesFolder then cage = cageOrPart else cage = cageFromAny(cageOrPart) end
	if not cage then dbg("no cage for part"); return end
	local pet = petForCage(cage); if not pet then dbg("no pet for cage", cage:GetAttribute("CageId")); return end
	local inv = plr:FindFirstChild("Inventory"); if not inv then dbg("no inventory"); return end

	local cap = cageLevelCap(cage)
	local lvl = pet:GetAttribute("BodyLevel") or 1
	local room = math.max(0, math.min(60, cap) - lvl)
	dbg("cap", cap, "lvl", lvl, "room", room)
	if room <= 0 then dbg("no room"); return end

	local g1,g2,mu = invCounts(inv)
	dbg("counts", "G1", g1, "G2", g2, "Mut", mu)

	local used, inc
	if mu > 0 then used = "Mut"  inc = math.min(3, room)
	elseif g2 > 0 then used = "Grow2" inc = math.min(2, room)
	elseif g1 > 0 then used = "Grow1" inc = 1
	else dbg("no items"); return end

	if not takeOne(inv, used) then dbg("take failed", used); return end

	local newLvl = math.min(60, lvl + inc, cap)
	pet:SetAttribute("BodyLevel", newLvl)
	Sfx.playAt(pet, "FEED")
	if used == "Mut" then mutateHead(pet) end
	dbg("ok", "used", used, "inc", inc, "newLvl", newLvl)

	syncInv(plr, inv)
end)
