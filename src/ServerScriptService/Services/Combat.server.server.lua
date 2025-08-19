local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Remotes=RS:WaitForChild("Remotes")
local AttackRequest=Remotes:WaitForChild("AttackRequest")
local PlayAttackAnim=Remotes:WaitForChild("PlayAttackAnim")
local TestDamage=Remotes:WaitForChild("TestDamage")
local PlayFall=Remotes:WaitForChild("PlayFall")
local ClientKnock=Remotes:WaitForChild("ClientKnock")
local Prefabs=RS:WaitForChild("Mushrooms")
local Config=require(RS:WaitForChild("Shared"):WaitForChild("Config"))
local Inventory=require(game.ServerScriptService.Modules.Inventory)
local Pickup = require(game.ServerScriptService.Modules.PickupCore)
local Sfx = require(game.ReplicatedStorage.Shared.Sfx)

local lastAtk={}
local moveStore={}

local function getHRP(plr)
	local c=plr.Character
	return c and c:FindFirstChild("HumanoidRootPart") or nil
end

local function fallAnimId(plr)
	local c=plr.Character
	local h=c and c:FindFirstChildOfClass("Humanoid")
	if h and h.RigType==Enum.HumanoidRigType.R6 then return Config.FALL_ANIM_R6 end
	return Config.FALL_ANIM_R15
end

Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(function(char)
		local hum=char:WaitForChild("Humanoid")
		hum.BreakJointsOnDeath=false
		hum.MaxHealth=Config.DMG*3
		hum.Health=hum.MaxHealth
		char:SetAttribute("Stunned", false)
	end)
end)

local function knockPlayer(attacker, victim, speed)
	local aHRP = getHRP(attacker); local vHRP = getHRP(victim)
	if not aHRP or not vHRP then return end
	local v = vHRP.Position - aHRP.Position
	local dir = Vector3.new(v.X,0,v.Z)
	if dir.Magnitude < 1e-3 then
		local lf = aHRP.CFrame.LookVector
		dir = Vector3.new(lf.X,0,lf.Z)
	end
	if dir.Magnitude < 1e-3 then return end
	local smin = Config.KNOCK_SPIN_MIN or 180
	local smax = Config.KNOCK_SPIN_MAX or 360
	local sign = (math.random(0,1)==1) and 1 or -1
	local spinDeg = math.random(smin, smax)
	ClientKnock:FireClient(victim, dir.Unit, speed, spinDeg)
end

local function dropInventory(plr,pos)
	local inv=plr:FindFirstChild("Inventory"); if not inv then return end
	local items=inv:FindFirstChild("Items"); if not items then return end
	local folder=workspace:FindFirstChild("Mushrooms") or Instance.new("Folder",workspace); folder.Name="Mushrooms"
	local i=0
	for _,sv in ipairs(items:GetChildren()) do
		if sv:IsA("StringValue") then
			local t=sv.Value
			local prefab=Prefabs:FindFirstChild(t)
			if prefab then
				i+=1
				local ang=math.rad((i*57)%360)
				local off=Vector3.new(math.cos(ang),0,math.sin(ang))*7
				local m=prefab:Clone()
				m.Parent=folder
				m:SetAttribute("Type",t)
				m:SetAttribute("SpawnName",nil)
				m:SetAttribute("Locked",false)
				m:SetAttribute("LockedBy",nil)
				m:SetAttribute("DropOwnerId", plr.UserId)
				m:SetAttribute("PickupUnlockAt", workspace:GetServerTimeNow() + (Config.DROP_LOCK_SEC or 2.5))
				if not m.PrimaryPart then
					local pp=m:FindFirstChildWhichIsA("BasePart",true); if pp then m.PrimaryPart=pp end
				end
				local basePos=(pos or (plr.Character and plr.Character:GetPivot().Position or Vector3.new())) + off
				local rp=RaycastParams.new()
				rp.FilterType=Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances={m, plr.Character}
				local hit=workspace:Raycast(basePos+Vector3.new(0,10,0), Vector3.new(0,-1000,0), rp)
				local y=hit and hit.Position.Y or basePos.Y
				local size=m:GetExtentsSize()
				local cf=CFrame.new(Vector3.new(basePos.X, y + size.Y*0.1 + 0.02, basePos.Z)) * CFrame.Angles(0, math.random()*math.pi*2, 0)
				m:PivotTo(cf)
				for _,p in ipairs(m:GetDescendants()) do
					if p:IsA("BasePart") then
						p.Anchored=true
						p.CanCollide=true
						p.Massless=false
					end
				end
				if Pickup and Pickup.attachAutoPickup then
					Pickup.attachAutoPickup(m)
				end
			end
		end
	end
	Inventory.clearAll(plr)
end

local function setStun(plr, on)
	local char=plr.Character; if not char then return end
	local hum=char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	if on then
		moveStore[char]={ws=hum.WalkSpeed,useJP=hum.UseJumpPower,jp=hum.JumpPower,jh=hum.JumpHeight}
		hum.WalkSpeed=0
		if hum.UseJumpPower then hum.JumpPower=0 else hum.JumpHeight=0 end
		char:SetAttribute("Stunned", true)
	else
		local s=moveStore[char] or {}
		hum.WalkSpeed=s.ws or 16
		if s.useJP then hum.JumpPower=s.jp or 50 else hum.JumpHeight=s.jh or 7.2 end
		char:SetAttribute("Stunned", false)
		moveStore[char]=nil
	end
end

local function stun(attacker, victim, opts)
	opts = opts or {}
	local vChar = victim.Character; if not vChar then return end
	local vHum  = vChar:FindFirstChildOfClass("Humanoid"); if not vHum then return end
	if vChar:GetAttribute("Stunned") then return end

	local aHRP = getHRP(attacker)
	local vHRP = getHRP(victim)

	knockPlayer(attacker, victim, Config.KNOCK_SPEED_H)

	local doDrop = opts.drop
	if doDrop == nil then doDrop = attacker ~= victim end
	if doDrop and vHRP then
		dropInventory(victim, vHRP.Position)
	end

	task.delay(Config.STUN_RAGDOLL_DELAY or 1, function()
		if not vChar.Parent or not vHum.Parent then return end
		if vChar:GetAttribute("Stunned") then return end
		-- if you currently use ragdoll, keep it here; if not, remove
		-- enableRagdoll(vChar)
		PlayFall:FireClient(victim)
		task.delay(Config.STUN_DURATION, function()
			if vHum.Parent then
				-- disableRagdoll(vChar)
				vHum.Health = vHum.MaxHealth
			end
		end)
	end)
end


local function findTarget(att)
	local ahrp=getHRP(att); if not ahrp then return nil end
	local best,bestD=nil,1e9
	for _,p in ipairs(Players:GetPlayers()) do
		if p~=att then
			local c=p.Character; local h=c and c:FindFirstChild("Humanoid")
			local r=c and c:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health>0 and not (c:GetAttribute("Stunned")) then
				local v=r.Position-ahrp.Position
				local d=v.Magnitude
				if d<=Config.RANGE then
					local dir=d>0 and v.Unit or Vector3.new()
					if dir:Dot(ahrp.CFrame.LookVector)>=Config.COS45 and d<bestD then best=p; bestD=d end
				end
			end
		end
	end
	return best
end


local function centerPos()
	local c=workspace:WaitForChild("MushroomCenter")
	local p=c:IsA("BasePart") and c or c:FindFirstChildWhichIsA("BasePart",true)
	return p and p.Position or Vector3.zero
end

local function inBattle(plr)
	local hrp=getHRP(plr); if not hrp then return false end
	return (hrp.Position-centerPos()).Magnitude<= (Config.BATTLE_RADIUS or 30)
end

AttackRequest.OnServerEvent:Connect(function(plr)
	local now=time()
	if not inBattle(plr) then return end
	if lastAtk[plr] and now-lastAtk[plr]<Config.ATK_CD then return end
	lastAtk[plr]=now
	local hum=plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local animId=(hum and hum.RigType==Enum.HumanoidRigType.R6) and Config.ATTACK_ANIM_R6 or Config.ATTACK_ANIM_R15
	PlayAttackAnim:FireAllClients(plr,animId)
	local tgt=findTarget(plr); if not tgt then return end
	local tch=tgt.Character; if not tch then return end
	local th=tch:FindFirstChildOfClass("Humanoid")
	local thrp=getHRP(tgt); local ahrp=getHRP(plr)
	if not th or not thrp or not ahrp then return end
	local newHP=th.Health-Config.DMG
	if newHP<=0 then
		stun(plr,tgt, { drop = true })
	else
		th.Health=newHP
		knockPlayer(plr, tgt, (Config.KNOCK_SPEED_H or 65)*(Config.KNOCK_POWER or 1))
	end
end)


TestDamage.OnServerEvent:Connect(function(plr)
	local char=plr.Character; if not char then return end
	local hum=char:FindFirstChildOfClass("Humanoid"); if not hum or hum.Health<=0 then return end
	if hum.MaxHealth~=Config.DMG*3 then hum.MaxHealth=Config.DMG*3 end
	local newHP=hum.Health-Config.DMG
	if newHP<=0 then
		stun(plr,plr, { drop = false })
	else
		hum.Health=newHP
	end
end)
