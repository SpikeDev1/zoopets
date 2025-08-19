local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("Config"))

local function centerPos()
	local c = workspace:WaitForChild("MushroomCenter")
	local p = c:IsA("BasePart") and c or c:FindFirstChildWhichIsA("BasePart", true)
	return p and p.Position or Vector3.zero
end

local function inBattle(plr)
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	return (hrp.Position - centerPos()).Magnitude <= (Config.BATTLE_RADIUS or 30)
end

local function setToolVisible(tool, visible)
	for _,d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = visible and 0 or 1
			d.CanCollide = false
			d.CastShadow = visible
		elseif d:IsA("ParticleEmitter") or d:IsA("Trail") then
			d.Enabled = visible
		end
	end
end

local function findBat(char)
	for _,t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") and t.Name == "bat" then return t end
	end
	return nil
end

local function updatePlayer(plr)
	local char = plr.Character
	if not char then return end
	local bat = findBat(char)
	if not bat then return end
	setToolVisible(bat, inBattle(plr))
end

Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(function(char)
		char.ChildAdded:Connect(function(child)
			if child:IsA("Tool") and child.Name == "bat" then updatePlayer(plr) end
		end)
		char.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") and child.Name == "bat" then updatePlayer(plr) end
		end)
	end)
end)

RunService.Heartbeat:Connect(function()
	for _,plr in ipairs(Players:GetPlayers()) do
		updatePlayer(plr)
	end
end)
