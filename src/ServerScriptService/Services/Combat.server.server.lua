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

-- angle/range tunables (falls back to sane defaults even if Config is odd)
local CONE_DEG  = (Config.CONE_DEG or 60)                -- a bit wider than 45 for reliability
local CONE_COS  = (Config.COS45 and type(Config.COS45)=="number")
	and Config.COS45 or math.cos(math.rad(CONE_DEG))
local ATK_RANGE = (Config.RANGE or 5)

local function flatten(v) return Vector3.new(v.X, 0, v.Z) end


local function expectedMaxHealth()
	return (Config.DMG or 34) * (Config.HITS_TO_KO or 3)
end

local function killRegen(char)
	local regen = char:FindFirstChild("Health")
	if regen and regen:IsA("Script") then regen:Destroy() end
	pcall(function()
		local h = char:FindFirstChildOfClass("Humanoid")
		if h then h.HealthRegenerationRate = 0 end
	end)
end

local function initChar(char)
	local hum = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	hum.BreakJointsOnDeath = false
	hum.MaxHealth = expectedMaxHealth()
	hum.Health    = hum.MaxHealth
	char:SetAttribute("Stunned", false)
	killRegen(char)
end

-- apply to existing + future characters
for _, p in ipairs(Players:GetPlayers()) do
	if p.Character then initChar(p.Character) end
	p.CharacterAdded:Connect(initChar)
end
Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(initChar)
end)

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

local function knockPlayer(attacker, victim, speed, isLethal)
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
	local spinDeg = math.random(smin, smax)

	-- add the 4th param: isLethal (boolean)
	ClientKnock:FireClient(victim, dir.Unit, speed, spinDeg, isLethal and true or false)
end

-- helper: build list of types to drop
local function buildDroppedList(plr)
	local inv   = plr:FindFirstChild("Inventory"); if not inv then return {} end
	local items = inv:FindFirstChild("Items")
	local list  = {}

	-- preferred: exact per-slot items
	if items then
		local ch = items:GetChildren()
		table.sort(ch, function(a,b) return a.Name < b.Name end)
		for _,sv in ipairs(ch) do
			if sv:IsA("StringValue") then
				table.insert(list, sv.Value) -- "Grow1" / "Grow2" / "Mut"
			end
		end
	end

	-- fallback: derive from counters if no slots present
	if #list == 0 then
		local c1 = inv:FindFirstChild("Grow1") and inv.Grow1.Value or 0
		local c2 = inv:FindFirstChild("Grow2") and inv.Grow2.Value or 0
		local cm = inv:FindFirstChild("Mut")   and inv.Mut.Value   or 0
		for i=1,c1 do table.insert(list, "Grow1") end
		for i=1,c2 do table.insert(list, "Grow2") end
		for i=1,cm do table.insert(list, "Mut")   end
	end

	return list
end

-- simple prefab fallback (visible cube/ball)
local function fallbackPrefabFor(t)
	local m = Instance.new("Model")
	m.Name = "Drop_"..t
	local p = Instance.new("Part")
	p.Name = "Handle"
	p.Anchored = true
	p.Size = Vector3.new(0.8, 0.5, 0.8)
	if t == "Mut" then p.Shape = Enum.PartType.Ball end
	p.Parent = m
	m.PrimaryPart = p
	return m
end

local function dropInventory(victimPlr, pos)
	-- get inventory; if missing, still hard-clear via module so we don't dupe
	local inv = victimPlr:FindFirstChild("Inventory")
	local InventoryMod = require(game.ServerScriptService.Modules.Inventory)

	-- Build a robust list of what to drop:
	-- 1) Items list; 2) per-type counters; 3) TOTAL fallback -> Grow1
	local toDrop = {}
	if inv then
		local items = inv:FindFirstChild("Items")
		if items then
			for _, sv in ipairs(items:GetChildren()) do
				if sv:IsA("StringValue") and sv.Value ~= "" then
					table.insert(toDrop, sv.Value) -- "Grow1"/"Grow2"/"Mut"
				end
			end
		end
		if #toDrop == 0 then
			local c1 = inv:FindFirstChild("Grow1") and inv.Grow1.Value or 0
			local c2 = inv:FindFirstChild("Grow2") and inv.Grow2.Value or 0
			local cm = inv:FindFirstChild("Mut")   and inv.Mut.Value   or 0
			for i=1,c1 do table.insert(toDrop, "Grow1") end
			for i=1,c2 do table.insert(toDrop, "Grow2") end
			for i=1,cm do table.insert(toDrop, "Mut")   end
		end
		if #toDrop == 0 then
			local total = inv:FindFirstChild("Total") and inv.Total.Value or 0
			for i=1,total do table.insert(toDrop, "Grow1") end
		end
	end

	-- Spawn visible drops (use prefab if present, else a simple part)
	local folder = workspace:FindFirstChild("Mushrooms") or Instance.new("Folder", workspace)
	folder.Name = "Mushrooms"

	local now = workspace:GetServerTimeNow()
	local i = 0
	for _, t in ipairs(toDrop) do
		local prefab = RS:FindFirstChild("Mushrooms") and RS.Mushrooms:FindFirstChild(t)
		local m = (prefab and prefab:Clone()) or (function()
			local mdl = Instance.new("Model"); mdl.Name = "Drop_" .. t
			local p = Instance.new("Part"); p.Name = "Handle"; p.Anchored = true
			p.Size = Vector3.new(0.8, 0.5, 0.8); if t == "Mut" then p.Shape = Enum.PartType.Ball end
			p.Parent = mdl; mdl.PrimaryPart = p; return mdl
		end)()

		i += 1
		local ang = math.rad((i * 57) % 360)
		local off = Vector3.new(math.cos(ang), 0, math.sin(ang)) * 7

		m:SetAttribute("Type", t)
		m:SetAttribute("SpawnName", nil)
		m:SetAttribute("Locked", false)
		m:SetAttribute("LockedBy", nil)

		-- pick-up locks: short global + longer owner lock
		m:SetAttribute("DropOwnerId", victimPlr.UserId)
		m:SetAttribute("PickupAnyUnlockAt", now + (Config.DROP_ANY_LOCK_SEC or 0.35))
		m:SetAttribute("PickupUnlockAt",    now + (Config.DROP_LOCK_SEC     or 2.5))

		if not m.PrimaryPart then
			local pp = m:FindFirstChildWhichIsA("BasePart", true)
			if pp then m.PrimaryPart = pp end
		end

		local basePos = (pos or (victimPlr.Character and victimPlr.Character:GetPivot().Position or Vector3.new())) + off
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { m, victimPlr.Character }
		local hit = workspace:Raycast(basePos + Vector3.new(0, 10, 0), Vector3.new(0, -1000, 0), rp)
		local y = hit and hit.Position.Y or basePos.Y
		local size = m:GetExtentsSize()
		local cf = CFrame.new(Vector3.new(basePos.X, y + size.Y * 0.1 + 0.02, basePos.Z))
			* CFrame.Angles(0, math.random() * math.pi * 2, 0)

		m.Parent = folder
		m:PivotTo(cf)

		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = true
				p.Massless = false
			end
		end

		if Pickup and Pickup.attachAutoPickup then
			Pickup.attachAutoPickup(m)
		end
	end

	-- ALWAYS clear and resync the victim’s inventory (even if nothing spawned)
	InventoryMod.clearAll(victimPlr)
	local sync = RS.Remotes:FindFirstChild("InventorySync")
	if sync then sync:FireClient(victimPlr) end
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
	print("stun")

	local vChar = victim.Character; if not vChar then return end
	local vHum  = vChar:FindFirstChildOfClass("Humanoid"); if not vHum then return end
	if vChar:GetAttribute("Stunned") then return end
	
	setStun(victim, true)
	
	local aHRP = getHRP(attacker)
	local vHRP = getHRP(victim)
	local list = buildDroppedList(victim)

	-- 🔊 play stun sfx at victim
	if Sfx and Sfx.playAt then
		Sfx.playAt(vHRP or vChar, "STUN")
	end

	local doDrop = opts.drop
	if doDrop == nil then doDrop = attacker ~= victim end
	if doDrop and vHRP then
		print(("PvP stun drop %s → %s #toDrop=%d"):format(attacker.Name, victim.Name, #list))
		dropInventory(victim, vHRP.Position)
	end
	

	knockPlayer(attacker, victim, Config.KNOCK_SPEED_H, true)

	task.delay(Config.STUN_DURATION, function()
		if vHum.Parent and vChar.Parent then
			vHum.Health = vHum.MaxHealth
			setStun(victim, false) -- restores WalkSpeed/Jump and clears Stunned attr
		end
	end)
end


local function findTarget(att)
	local ahrp = getHRP(att); if not ahrp then return nil end

	local best, bestD = nil, math.huge
	local fwd = flatten(ahrp.CFrame.LookVector)
	local fwdMag = fwd.Magnitude
	if fwdMag < 1e-4 then fwd = Vector3.new(0,0,-1) else fwd = fwd / fwdMag end

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= att then
			local c = p.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health > 0 and not (c:GetAttribute("Stunned")) then
				local toB = flatten(r.Position - ahrp.Position)
				local d = toB.Magnitude
				if d <= ATK_RANGE then
					local dir = (d > 1e-4) and (toB / d) or fwd
					local dot = dir:Dot(fwd)
					if dot >= CONE_COS and d < bestD then
						best = p; bestD = d
					end
				end
			end
		end
	end

	return best
end


-- Put near your other locals
local function findBattleAnchor()
	-- Try several anchors; pick the first that exists on the **server**
	return workspace:FindFirstChild("BattleZone")
		or workspace:FindFirstChild("NameFoodArena")
		or workspace:FindFirstChild("MushroomCenter")
end

local function centerPos()
	local c = findBattleAnchor()
	if not c then return nil end
	if c:IsA("BasePart") then return c.Position end
	local p = c:FindFirstChildWhichIsA("BasePart", true)
	return p and p.Position or nil
end

local function distXZ(a: Vector3, b: Vector3)
	return (Vector3.new(a.X, 0, a.Z) - Vector3.new(b.X, 0, b.Z)).Magnitude
end

local function inBattle(plr)
	local hrp = getHRP(plr); if not hrp then return false end
	local c = centerPos()
	if not c then
		-- Fail-open for now so you can keep testing even if the anchor is missing
		-- print("[PVP] inBattle: no anchor found, allowing attacks")
		return true
	end
	local r = Config.BATTLE_RADIUS or 30
	return distXZ(hrp.Position, c) <= r
end

local RunService = game:GetService("RunService")

AttackRequest.OnServerEvent:Connect(function(plr)
	local now = time()
	print("AttackRequest")

	if not inBattle(plr) then return end
	local cd = (Config.ATK_CD or 0.7)
	if RunService:IsStudio() then cd = math.min(cd, 0.25) end
	if lastAtk[plr] and now - lastAtk[plr] < cd then
		print(("[PVP] deny: cooldown (%.2fs < %.2fs)"):format(now - lastAtk[plr], cd))
		return
	end
	lastAtk[plr] = now

	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local animId = (hum and hum.RigType == Enum.HumanoidRigType.R6) and Config.ATTACK_ANIM_R6 or Config.ATTACK_ANIM_R15
	PlayAttackAnim:FireAllClients(plr, animId)

	local tgt = findTarget(plr); if not tgt then print("[PVP] deny: no target in cone/range") return end
	local tch = tgt.Character; if not tch then return end
	local th  = tch:FindFirstChildOfClass("Humanoid"); if not th then return end

	-- enforce expected MaxHealth before applying damage
	local expMax = expectedMaxHealth()
	if math.abs((th.MaxHealth or expMax) - expMax) > 0.01 then
		th.MaxHealth = expMax
		if th.Health > expMax then th.Health = expMax end
		print(("[PVP] corrected victim MaxHealth → %.1f"):format(expMax))
	end
	
	local dmg = Config.DMG or 34
	local hpBefore = th.Health
	local newHP = hpBefore - dmg
	print(("[PVP] %s → %s : HP %.1f - %d = %.1f"):format(plr.Name, tgt.Name, hpBefore, dmg, newHP))
	
	-- 🔊 play hit confirm at victim position
	local thrp = getHRP(tgt)
	if Sfx and Sfx.playAt and thrp then
		Sfx.playAt(thrp, "HIT")   -- matches M.SFX.HIT in Config
	end
	
	if newHP <= 0.001 then
		print("[PVP] lethal → stun+drop")
		stun(plr, tgt, { drop = true })
	else
		th.Health = newHP
		knockPlayer(plr, tgt, (Config.KNOCK_SPEED_H or 65) * (Config.KNOCK_POWER or 1), false)
	end
end)



TestDamage.OnServerEvent:Connect(function(plr)
	local char = plr.Character; if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid"); if not hum or hum.Health <= 0 then return end

	local expMax = expectedMaxHealth()
	if hum.MaxHealth ~= expMax then hum.MaxHealth = expMax end

	local newHP = hum.Health - (Config.DMG or 34)
	if newHP <= 0.001 then
		stun(plr, plr, { drop = true })
	else
		hum.Health = newHP
	end
end)
