local M={}
M.cages={}
M.pets={}

local function key(id)
	return tostring(id)
end

function M.registerCage(model)
	local id=model:GetAttribute("CageId")
	if not id then return end
	M.cages[key(id)]={id=id,model=model,petId=model:GetAttribute("PetId"),farmId=model:GetAttribute("FarmId"),level=model:GetAttribute("Level") or 1,prefab=model:GetAttribute("PrefabId") or "Cage"}
end

function M.registerPet(model)
	local id=model:GetAttribute("PetId")
	if not id then return end
	M.pets[key(id)]={id=id,model=model,cageId=model:GetAttribute("CageId"),level=model:GetAttribute("BodyLevel") or 1,mut=model:GetAttribute("Mutated") or false,head=model:GetAttribute("HeadIndex") or 1,prefab=model:GetAttribute("PrefabId") or "Pet"}
end

function M.link(cageId,petId)
	local c=M.cages[key(cageId)]
	local p=M.pets[key(petId)]
	if c then c.petId=petId end
	if p then p.cageId=cageId end
end

function M.snapshot()
	local cages={}
	local pets={}
	for _,c in pairs(M.cages) do
		if c.model and c.model.Parent then
			local cf=c.model:GetPivot()
			local rx,ry,rz=cf:ToOrientation()
			cages[#cages+1]={id=c.id,petId=c.petId,farmId=c.farmId,level=c.level,prefab=c.prefab,cf={p={cf.X,cf.Y,cf.Z},r={rx,ry,rz}}}
		end
	end
	for _,p in pairs(M.pets) do
		if p.model and p.model.Parent then
			local cf=p.model:GetPivot()
			local rx,ry,rz=cf:ToOrientation()
			pets[#pets+1]={id=p.id,cageId=p.cageId,level=p.level,mut=p.mut,head=p.head,prefab=p.prefab,cf={p={cf.X,cf.Y,cf.Z},r={rx,ry,rz}}}
		end
	end
	return {cages=cages,pets=pets}
end

return M
