local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Config=require(RS.Shared.Config)
local Inventory=require(game.ServerScriptService.Modules.Inventory)
local Remotes=RS:WaitForChild("Remotes")
local PickupStart=Remotes:WaitForChild("PickupStart")
local PickupCancel=Remotes:WaitForChild("PickupCancel")
local Sfx=require(RS.Shared.Sfx)

local M={}

local function getHRP(plr)
	local c = plr and plr.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

-- Call this right after you grant the item to the player:
local function playPickupSfx(plr, worldModel)
	-- Prefer HRP (reliable after model is destroyed)
	local hrp = getHRP(plr)
	if Sfx and Sfx.playAt then
		if hrp then
			Sfx.playAt(hrp, "PICKUP")
			return
		end
		-- Fallback: at the model if HRP is missing
		local pp = worldModel and (worldModel.PrimaryPart or worldModel:FindFirstChildWhichIsA("BasePart", true))
		if pp then Sfx.playAt(pp, "PICKUP") end
		return
	end

	-- Hard fallback if your Sfx module isn’t available:
	local id  = (Config.SFX and Config.SFX.PICKUP and Config.SFX.PICKUP.id) or "rbxassetid://7109757838"
	local vol = (Config.SFX and Config.SFX.PICKUP and Config.SFX.PICKUP.vol) or (Config.SFX_DEFAULT_VOL or 1)
	local max = (Config.SFX_MAX_DIST or 160)
	local parent = hrp or (worldModel and worldModel.PrimaryPart)

	if parent then
		local att = Instance.new("Attachment")
		att.Name = "PickupSFX_Att"
		att.Parent = parent
		local snd = Instance.new("Sound")
		snd.SoundId = id
		snd.Volume = vol
		snd.RollOffMaxDistance = max
		snd.Parent = att
		snd:Play()
	end
end

local DEFAULT_SPAWNS = workspace:FindFirstChild("MushroomSpawns")

local function freeSpawnFlag(model: Instance, spawnsFolder: Instance?)
	if not model then return end
	local spawnName = model:GetAttribute("SpawnName")
	if not spawnName or spawnName == "" then return end

	local folder = spawnsFolder or DEFAULT_SPAWNS
	if not folder then return end

	local sp = folder:FindFirstChild(spawnName)
	if sp and sp:IsA("BasePart") then
		-- Support both schemas your code uses in different places
		sp:SetAttribute("HasMushroom", false)
		sp:SetAttribute("Occupied",    false)
	end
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

local function canStart(plr, model)
	if not plr or not plr.Parent then return false end
	if not model or not model.Parent then return false end
	if model:GetAttribute("Locked") then return false end

	-- in PickupCore.canStart(plr, model)
	local now = workspace:GetServerTimeNow()
	local anyUnlock = model:GetAttribute("PickupAnyUnlockAt")
	if anyUnlock and now < anyUnlock then return false end

	local dropOwner = model:GetAttribute("DropOwnerId")
	local ownerUnlock = model:GetAttribute("PickupUnlockAt")
	if dropOwner and ownerUnlock and plr.UserId == dropOwner and now < ownerUnlock then
		return false
	end

	-- ... keep your capacity / distance checks here ...
	return true
end

local function getSpawnsFolder()
	-- arena spawns live here, may not exist in Studio or early in the load
	return workspace:FindFirstChild("MushroomSpawns")
end

local function performCollect(plr,model,Spawns)
	local t=model:GetAttribute("Type")
	if Inventory.add(plr,t) then
		local spawnName=model:GetAttribute("SpawnName")
		
		-- AFTER (safe)
		local spawnName = model:GetAttribute("SpawnName")
		local isTutorial = (model:GetAttribute("Tutorial") == true)

		-- Only free arena spawn points; tutorial items don’t belong to MushroomSpawns
		if not isTutorial and spawnName then
			local Spawns = getSpawnsFolder()
			local sp = Spawns and Spawns:FindFirstChild(spawnName) or nil
			if not sp and spawnName ~= "" then
				-- last-chance: try a deep search if someone passed a path/name from elsewhere
				local ok, inst = pcall(function() return workspace:FindFirstChild(spawnName, true) end)
				if ok and inst and inst:IsA("BasePart") then sp = inst end
			end
			if sp then
				sp:SetAttribute("Occupied", false)
			end
		end
		
		if sp then sp:SetAttribute("HasMushroom",false) end
		playPickupSfx(plr, model)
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
