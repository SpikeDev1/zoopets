local RS=game:GetService("ReplicatedStorage")
local PetsFolder=workspace:WaitForChild("Pets")
local Pricing=require(RS:WaitForChild("Shared"):WaitForChild("Pricing"))

local BodiesFolder=RS:WaitForChild("Bodies")

local function bodyMount(pet)
	local root=pet:FindFirstChild("PetRoot") or pet
	return (root and root:FindFirstChild("BodyAttachmentPlace")) or root
end

local function bodyPointCF(mount)
	local p=mount and mount:FindFirstChild("BodyPoint")
	if p and p:IsA("BasePart") then return p.CFrame end
	local bp=mount and mount:FindFirstChildWhichIsA("BasePart",true)
	return bp and bp.CFrame or nil
end

local function sortedBodies()
	local list=BodiesFolder:GetChildren()
	table.sort(list,function(a,b)
		local ia=a:GetAttribute("BodyIndex") or tonumber(a.Name:match("%d+")) or 0
		local ib=b:GetAttribute("BodyIndex") or tonumber(b.Name:match("%d+")) or 0
		return ia<ib
	end)
	return list
end

local function attachBody(pet,idx)
	local bm=bodyMount(pet); if not bm then return end
	for _,ch in ipairs(bm:GetChildren()) do if ch.Name=="CurrentBody" then ch:Destroy() end end
	local list=sortedBodies(); if #list==0 then return end
	idx=math.clamp(idx or 1,1,#list)
	local src=list[idx]
	local new=src:Clone(); new.Name="CurrentBody"; new.Parent=bm
	local target=bodyPointCF(bm)
	if new:IsA("BasePart") then
		if target then new.CFrame=target end
		local mesh=new:FindFirstChild("MeshPart",true) or new:FindFirstChild("Mesh",true)
		if mesh and mesh:IsA("BasePart") and target then mesh.CFrame=target end
	end
	for _,d in ipairs(new:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false end
	end
	pet:SetAttribute("BodyIndex",idx)
	pet:SetAttribute("BodyId",src.Name)
end

local function ensureBody(pet)
	local bm=bodyMount(pet); if not bm then return end
	if not bm:FindFirstChild("CurrentBody") then
		local idx=pet:GetAttribute("BodyIndex") or pet:GetAttribute("HeadIndex") or 1
		attachBody(pet,idx)
	end
end

local function bodyScaleForLevel(lv)
	lv=math.clamp(lv,1,60)
	return 0.1+((lv-1)/(60-1))*(1-0.1)
end

local function anyBasePart(obj)
	if obj:IsA("BasePart") then return obj end
	return obj:FindFirstChildWhichIsA("BasePart",true)
end

local function ensureBillboard(parent,txt,ador)
	local bb=parent:FindFirstChild("PriceBillboard")
	if not bb then
		bb=Instance.new("BillboardGui")
		bb.Name="PriceBillboard"
		bb.Size=UDim2.new(0,180,0,36)
		bb.AlwaysOnTop=true
		bb.StudsOffset=Vector3.new(0,8,0)
		bb.Parent=parent
		local tl=Instance.new("TextLabel")
		tl.Name="Text"
		tl.Size=UDim2.new(1,0,1,0)
		tl.BackgroundTransparency=1
		tl.TextScaled=true
		tl.Font=Enum.Font.GothamBold
		tl.TextColor3=Color3.fromRGB(0,0,0)
		tl.Parent=bb
	end
	bb.Adornee=ador
	bb.Text.Text=txt
	return bb
end

local function fmt(n)
	local s=tostring(math.floor((n or 0)+0.5))
	while true do
		local ns,k=s:gsub("^(-?%d+)(%d%d%d)","%1,%2")
		s=ns
		if k==0 then break end
	end
	return s
end

local function applyPet(pet)
	local root=pet:FindFirstChild("PetRoot") or pet
	local body=root:FindFirstChild("BodyAttachmentPlace") or root
	local lvl=pet:GetAttribute("BodyLevel") or 1
	local mut=pet:GetAttribute("Mutated") or false
	local f=bodyScaleForLevel(lvl)
	local pv=body:GetPivot()
	if body:IsA("Model") and body.ScaleTo then body:ScaleTo(f) end
	body:PivotTo(pv)
	local price=Pricing.petPrice(lvl,mut)
	local ador=anyBasePart(pet)
	if ador then ensureBillboard(pet,"$"..fmt(price),ador) end
end

local function headsMount(pet)
	local root=pet:FindFirstChild("PetRoot") or pet
	local body=root:FindFirstChild("BodyAttachmentPlace") or root
	return body:FindFirstChild("HeadAttachmentPlace")
end

local function headPointCF(hf)
	if not hf then return nil end
	local hp=hf:FindFirstChild("HeadPoint")
	if hp and hp:IsA("BasePart") then return hp.CFrame end
	local bp=hf:FindFirstChildWhichIsA("BasePart",true)
	return bp and bp.CFrame or nil
end

local function sortedHeads()
	local HeadsFolder=RS:WaitForChild("Heads")
	local list=HeadsFolder:GetChildren()
	table.sort(list,function(a,b) return a.Name<b.Name end)
	return list
end

local function mountCF(hf)
	local hp=hf:FindFirstChild("HeadPoint")
	if hp and hp:IsA("BasePart") then return hp.CFrame end
	if hf:IsA("BasePart") then return hf.CFrame end
	local bp=hf:FindFirstChildWhichIsA("BasePart",true)
	return bp and bp.CFrame or nil
end

local function ensurePrimaryToMeshOrFirst(model)
	if model.PrimaryPart then return end
	local mesh=model:FindFirstChild("Mesh",true)
	if mesh and mesh:IsA("BasePart") then
		model.PrimaryPart=mesh
	else
		local pp=model:FindFirstChildWhichIsA("BasePart",true)
		if pp then model.PrimaryPart=pp end
	end
end

local function attachHead(pet,idx)
	local hf=headsMount(pet); if not hf then return end
	for _,ch in ipairs(hf:GetChildren()) do if ch.Name=="CurrentHead" then ch:Destroy() end end

	local list=sortedHeads(); if #list==0 then return end
	idx=math.clamp(idx or 1,1,#list)
	local src=list[idx]
	local new=src:Clone(); new.Name="CurrentHead"; new.Parent=hf

	local target=mountCF(hf)
if new:IsA("BasePart") then
		if target then new.CFrame=target end
	end
		local mesh=new:FindFirstChild("Mesh",true)
		if mesh and mesh:IsA("BasePart") and target then
			mesh.CFrame=target
		end

	pet:SetAttribute("HeadIndex",idx)
	pet:SetAttribute("HeadId",src.Name)
end

local function ensureHead(pet)
	local hf=headsMount(pet); if not hf then return end
	if not hf:FindFirstChild("CurrentHead") then
		local idx=pet:GetAttribute("HeadIndex") or 1
		attachHead(pet,idx)
	end
end

local function hook(pet)
	if not pet:IsA("Model") then return end
	if pet:GetAttribute("BodyLevel")==nil then pet:SetAttribute("BodyLevel",1) end
	if pet:GetAttribute("Mutated")==nil then pet:SetAttribute("Mutated",false) end
	if pet:GetAttribute("HeadIndex")==nil then pet:SetAttribute("HeadIndex",1) end
	ensureBody(pet)
	ensureHead(pet)
	applyPet(pet)
	pet:GetAttributeChangedSignal("BodyLevel"):Connect(function() applyPet(pet) end)
	pet:GetAttributeChangedSignal("Mutated"):Connect(function() applyPet(pet) end)
end

for _,p in ipairs(PetsFolder:GetChildren()) do hook(p) end
PetsFolder.ChildAdded:Connect(hook)
