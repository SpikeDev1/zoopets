local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Remotes = RS:WaitForChild("Remotes")
local Ev = Remotes:WaitForChild("ClientKnock")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("Config"))

Ev.OnClientEvent:Connect(function(dirUnit, speed, spinDeg, isLethal)
	local pl   = Players.LocalPlayer
	local char = pl.Character or pl.CharacterAdded:Wait()
	local hum  = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	local hrp  = char:FindFirstChild("HumanoidRootPart"); if not hrp then return end

	local hdir = Vector3.new(dirUnit.X, 0, dirUnit.Z)
	if hdir.Magnitude < 1e-3 then return end

	-- Always do quick horizontal impulse
	local mass = hrp.AssemblyMass or hrp:GetMass()
	hrp:ApplyImpulse(hdir.Unit * speed * mass)

	-- Only do ragdoll-ish physics on lethal
	if isLethal == true then
		hum:ChangeState(Enum.HumanoidStateType.Physics)

		if spinDeg and type(spinDeg)=="number" then
			local axis = Vector3.new(0,1,0):Cross(hdir).Unit
			hrp:ApplyAngularImpulse(axis * mass * (Config.KNOCK_TILT_POWER or 150))
		end

		-- Sync recovery with server: when "Stunned" becomes false, leave Physics
		local function tryRecover()
			if char:GetAttribute("Stunned") == false then
				-- ensure we’re back to a walkable state
				pcall(function()
					hum.PlatformStand = false
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
					hum:ChangeState(Enum.HumanoidStateType.Running)
				end)
				return true
			end
			return false
		end

		-- immediate check (in case attribute already replicated)
		if not tryRecover() then
			-- listen once for server clearing the stun
			local conn; conn = char:GetAttributeChangedSignal("Stunned"):Connect(function()
				if tryRecover() then
					conn:Disconnect()
				end
			end)
			-- safety fallback: if for some reason attr never flips, recover after 4s
			task.delay(4, function()
				if conn then conn:Disconnect() end
				tryRecover()
			end)
		end
	end
end)
