local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Config=require(RS.Shared.Config)
local Inventory=require(game.ServerScriptService.Modules.Inventory)
local Remotes=RS:WaitForChild("Remotes")
local PickupStart=Remotes:WaitForChild("PickupStart")
local PickupCancel=Remotes:WaitForChild("PickupCancel")
local Sfx=require(game.ReplicatedStorage.Shared.Sfx)

local M={}
local function getHRP(plr)
	local c=plr.Character; return c and c:FindFirstChild("HumanoidRootPart") or nil
end
local function getPP(model)
	if not model or not model.Parent then return nil end
	local pp=model.PrimaryPart
	if pp and pp.Parent then return pp end
	local b=model:FindFirstChildWhichIsA("BasePart",true)
	if b then model.PrimaryPart=b return b end
	return nil
end
local function distOK(plr,model)
	local hrp=getHRP(plr); local pp=getPP(model)
	if not hrp or not pp then return false end
	return (hrp.Position-pp.Position).Magnitude<=Config.AUTO_RADIUS+0.2
end
local function canStart(plr,model)
	if not plr or not plr.Parent then return false end
	if not model or not model.Parent then return false end
	if model:GetAttribute("Locked") then return false end
	local _,_,_,total,cap=Inventory.totals(plr)
	if total>=cap then return false end
	local dropOwner  = model:GetAttribute("DropOwnerId")
	local unlockAt   = model:GetAttribute("PickupUnlockAt")
	if dropOwner and unlockAt and plr.UserId == dropOwner then
		if workspace:GetServerTimeNow() < unlockAt then
			return false  -- original owner is temporarily blocked
		end
	end
	return true
end
local function performCollect(plr,model,Spawns)
	local t=model:GetAttribute("Type")
	if Inventory.add(plr,t) then
		local spawnName=model:GetAttribute("SpawnName")
		local sp=spawnName and Spawns:FindFirstChild(spawnName)
		if sp then sp:SetAttribute("HasMushroom",false) end
		Sfx.playAt(model, "PICKUP")
		model:Destroy()
	else
		model:SetAttribute("Locked",false); model:SetAttribute("LockedBy",nil)
	end
end
function M.startPickup(plr,model,Spawns)
	if not canStart(plr,model) then return end
	model:SetAttribute("Locked",true); model:SetAttribute("LockedBy",plr.UserId)
	PickupStart:FireClient(plr,model,Config.HOLD)
	local t0=workspace:GetServerTimeNow()
	while workspace:GetServerTimeNow()-t0<Config.HOLD do
		if not plr.Parent or not model.Parent then PickupCancel:FireClient(plr,model) return end
		if model:GetAttribute("LockedBy")~=plr.UserId then PickupCancel:FireClient(plr,model) return end
		if not distOK(plr,model) then PickupCancel:FireClient(plr,model) model:SetAttribute("Locked",false) model:SetAttribute("LockedBy",nil) return end
		local _,_,_,total,cap=Inventory.totals(plr)
		if total>=cap then PickupCancel:FireClient(plr,model) model:SetAttribute("Locked",false) model:SetAttribute("LockedBy",nil) return end
		task.wait(0.05)
	end
	performCollect(plr,model,Spawns)
end
function M.attachAutoPickup(model,Spawns)
	model:SetAttribute("Locked",false); model:SetAttribute("LockedBy",nil)
	task.spawn(function()
		while model and model.Parent do
			if model:GetAttribute("Locked") then break end
			local pp=getPP(model); if not pp then break end
			local best,bestD2
			for _,plr in ipairs(Players:GetPlayers()) do
				if canStart(plr,model) then
					local hrp=getHRP(plr)
					if hrp then
						local d=(hrp.Position-pp.Position).Magnitude
						if d<=Config.AUTO_RADIUS then
							local d2=d*d
							if not bestD2 or d2<bestD2 then bestD2=d2 best=plr end
						end
					end
				end
			end
			if best and not model:GetAttribute("Locked") then M.startPickup(best,model,Spawns) end
			task.wait(Config.CHECK_STEP)
		end
	end)
end
return M
