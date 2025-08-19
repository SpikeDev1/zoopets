local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local CagesFolder=workspace:WaitForChild("Cages")
local Remotes=RS:WaitForChild("Remotes")
local Show=Remotes:WaitForChild("ShowCageMenu")
local Hide=Remotes:WaitForChild("HideCageMenu")
local Sfx=require(game.ReplicatedStorage.Shared.Sfx)
local Ownership=require(game.ServerScriptService.Modules.Ownership)

local onPlate = {} -- [plate] = { [player]=true }



local function playerFromHit(hit)
	if not hit or hit.Name~="HumanoidRootPart" then return nil end
	local char=hit.Parent
	local hum=char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return nil end
	return Players:GetPlayerFromCharacter(char)
end

local function bind(cage)
	local fb=cage:FindFirstChild("FloorButton",true); if not fb then return end
	local plate=fb:FindFirstChild("Plate") or fb:FindFirstChildWhichIsA("BasePart"); if not plate then return end
	plate.CanTouch=true
	onPlate[plate]=onPlate[plate] or {}

	plate.Touched:Connect(function(hit)

		local plr=playerFromHit(hit); if not plr then return end
		local set=onPlate[plate]
		if set[plr] then return end
		set[plr]=true
		Sfx.playAt(plate, "BUTTON")
		local ok,cage=Ownership.playerOwnsCage(plr,plate)
		if not ok then return end
		Show:FireClient(plr, plate)
		-- optional: закрывать при респавне
		plr.CharacterAdded:Once(function() set[plr]=nil Hide:FireClient(plr) end)
	end)

	plate.TouchEnded:Connect(function(hit)
		local plr=playerFromHit(hit); if not plr then return end
		local set=onPlate[plate]; if not set[plr] then return end
		set[plr]=nil
		task.delay(0.1, function()
			if not set[plr] then Hide:FireClient(plr) end
		end)
	end)
end

for _,c in ipairs(CagesFolder:GetChildren()) do if c:IsA("Model") then bind(c) end end
CagesFolder.ChildAdded:Connect(function(c) if c:IsA("Model") then bind(c) end end)
