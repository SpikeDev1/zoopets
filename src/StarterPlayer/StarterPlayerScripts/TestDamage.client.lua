local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local TestDamage=RS:WaitForChild("Remotes"):WaitForChild("TestDamage")
UIS.InputEnded:Connect(function(input,gp)
	if gp then return end
	if input.KeyCode==Enum.KeyCode.P then
		TestDamage:FireServer()
	end
end)