local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")

local Remotes=RS:WaitForChild("Remotes")
local UpgradeCage=Remotes:WaitForChild("UpgradeCage")
local CageUpgraded=Remotes:WaitForChild("CageUpgraded")
local Pricing=require(RS:WaitForChild("Shared"):WaitForChild("Pricing"))
local Money=require(game.ServerScriptService.Modules.PlayerMoney)
local Sfx=require(game.ReplicatedStorage.Shared.Sfx)

local CagesFolder=workspace:WaitForChild("Cages")

local function cageFromAny(inst)
	local a=inst
	while a and a.Parent do
		if a:IsA("Model") and a.Parent==CagesFolder then return a end
		a=a.Parent
	end
	return nil
end

local function cageUpgradeCost(level)
	local petLv=math.clamp(level,1,60)
	local costA=6*Pricing.petPrice(petLv,false)
	local costB=3*Pricing.petPrice(petLv,true)
	return math.min(costA,costB)
end

UpgradeCage.OnServerEvent:Connect(function(plr, plateOrCage)
	if not plr or not plateOrCage or not plateOrCage.Parent then return end
	local cage
	if plateOrCage:IsA("Model") and plateOrCage.Parent==CagesFolder then
		cage=plateOrCage
	else
		cage=cageFromAny(plateOrCage)
	end
	if not cage then return end

	local lv=cage:GetAttribute("Level") or 1
	if lv>=20 then return end

	local price=cageUpgradeCost(lv)
	local have=Money.get(plr)
	if have<price then return end

	Money.add(plr,-price)
	cage:SetAttribute("Level",lv+1)
	Sfx.playAt(cage, "UPGRADE")
	CageUpgraded:FireClient(plr,cage)
end)
