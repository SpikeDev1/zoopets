local Players=game:GetService("Players")
local pl=Players.LocalPlayer
local function equip()
	local bp=pl:WaitForChild("Backpack")
	local t=bp:FindFirstChild("bat")
	if t and pl.Character then t.Parent=pl.Character end
end
pl.CharacterAdded:Connect(function() task.wait(0.2) equip() end)