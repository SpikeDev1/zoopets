local RS=game:GetService("ReplicatedStorage")
local Remotes=RS:WaitForChild("Remotes")
local AttackRequest=Remotes:WaitForChild("AttackRequest")
local Config=require(RS:WaitForChild("Shared"):WaitForChild("Config"))
local tool=script.Parent
local hum,animator,track

local function idFor(h)
	return (h and h.RigType==Enum.HumanoidRigType.R15) and Config.ATTACK_ANIM_R15 or Config.ATTACK_ANIM_R6
end

local function loadTrack()
	if not hum then return end
	animator=hum:FindFirstChildOfClass("Animator") or Instance.new("Animator",hum)
	local a=tool:FindFirstChild("AttackAnim") or Instance.new("Animation")
	a.Name="AttackAnim"; a.AnimationId=idFor(hum); a.Parent=tool
	local ok,t=pcall(function() return animator:LoadAnimation(a) end)
	track=ok and t or nil
end

local function centerPos()
	local c=workspace:WaitForChild("MushroomCenter")
	local p=c:IsA("BasePart") and c or c:FindFirstChildWhichIsA("BasePart",true)
	return p and p.Position or Vector3.zero
end

local function inBattle()
	local char=tool.Parent
	local hrp=char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	return (hrp.Position-centerPos()).Magnitude<= (Config.BATTLE_RADIUS or 30)
end

tool.Equipped:Connect(function()
	hum=(tool.Parent and tool.Parent:FindFirstChildOfClass("Humanoid")) or nil
	loadTrack()
end)

tool.Unequipped:Connect(function()
	hum,animator,track=nil,nil,nil
end)

tool.Activated:Connect(function()
	if not inBattle() then return end
	if track then track:Play(0.05,1,Config.ATTACK_ANIM_SPEED) end
	AttackRequest:FireServer()
end)
