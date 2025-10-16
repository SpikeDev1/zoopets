local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Players = game:GetService("Players")

local function initChar(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.MaxHealth = Config.DMG * 3
		hum.Health    = hum.MaxHealth
	end
end

Players.PlayerAdded:Connect(function(plr)
	if plr:GetAttribute("CarryType") == nil then plr:SetAttribute("CarryType", "None") end
	plr.CharacterAdded:Connect(initChar)
end)

for _,p in ipairs(Players:GetPlayers()) do
	if p:GetAttribute("CarryType") == nil then p:SetAttribute("CarryType", "None") end
	if p.Character then initChar(p.Character) end
end