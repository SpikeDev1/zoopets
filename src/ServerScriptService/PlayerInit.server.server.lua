local Players = game:GetService("Players")
Players.PlayerAdded:Connect(function(plr)
	if plr:GetAttribute("CarryType") == nil then plr:SetAttribute("CarryType","None") end
end)
for _,p in ipairs(Players:GetPlayers()) do
	if p:GetAttribute("CarryType") == nil then p:SetAttribute("CarryType","None") end
end
