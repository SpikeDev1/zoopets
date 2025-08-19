local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Remotes = RS:WaitForChild("Remotes")
local Ev = Remotes:WaitForChild("ClientKnock")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("Config"))

Ev.OnClientEvent:Connect(function(dirUnit, speed)
	local pl = Players.LocalPlayer
	local char = pl.Character or pl.CharacterAdded:Wait()
	local hum = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	local hrp = char:FindFirstChild("HumanoidRootPart"); if not hrp then return end

	local hdir = Vector3.new(dirUnit.X, 0, dirUnit.Z)
	if hdir.Magnitude < 1e-3 then return end

	hum:ChangeState(Enum.HumanoidStateType.Physics)

	local mass = hrp.AssemblyMass or hrp:GetMass()
	hrp:ApplyImpulse(hdir.Unit * (speed) * mass)

	local up = Vector3.new(0,1,0)
	local axis = up:Cross(hdir).Unit

	hrp:ApplyAngularImpulse(axis * mass * (Config.KNOCK_TILT_POWER or 150))

	task.delay(4, function()
		if hum.Parent then hum:ChangeState(Enum.HumanoidStateType.Running) end
	end)
end)
