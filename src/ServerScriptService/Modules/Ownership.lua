local M={}
local CagesFolder=workspace:WaitForChild("Cages")
local PetsFolder=workspace:WaitForChild("Pets")

function M.cageFromAny(inst)
	local a=inst
	while a and a.Parent do
		if a:IsA("Model") and a.Parent==CagesFolder then return a end
		a=a.Parent
	end
	return nil
end

function M.petForCage(cage)
	if not cage then return nil end
	local pid=cage:GetAttribute("PetId")
	if pid and pid~="" then
		for _,p in ipairs(PetsFolder:GetChildren()) do
			if p:IsA("Model") and p:GetAttribute("PetId")==pid then return p end
		end
	end
	local cp=cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart",true)
	local best,bestD=nil,1e9
	for _,cand in ipairs(PetsFolder:GetChildren()) do
		if cand:IsA("Model") then
			local bp=cand:FindFirstChildWhichIsA("BasePart",true)
			if bp and cp then
				local d=(bp.Position-cp.Position).Magnitude
				if d<bestD then best,cand=bp.Magnitude,cand end
			end
		end
	end
	return best
end

function M.playerOwnsCage(plr,cageOrPart)
	local cage=M.cageFromAny(cageOrPart)
	if not cage then return false,nil end
	return cage:GetAttribute("OwnerId")==plr.UserId,cage
end

return M
