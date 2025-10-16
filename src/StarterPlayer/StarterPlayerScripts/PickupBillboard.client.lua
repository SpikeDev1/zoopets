local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Remotes = RS:WaitForChild("Remotes")
local PickupStart = Remotes:WaitForChild("PickupStart")
local PickupCancel = Remotes:WaitForChild("PickupCancel")

local billboard, frame, fill, conn

local function getHRP()
	local c = player.Character or player.CharacterAdded:Wait()
	return c:WaitForChild("HumanoidRootPart")
end

local function ensureBillboard()
	if billboard and billboard.Parent ~= nil then return end
	local hrp = getHRP()
	billboard = Instance.new("BillboardGui")
	billboard.Name = "PickupBillboard"
	billboard.Adornee = hrp
	billboard.Size = UDim2.new(0, 120, 0, 14)
	billboard.StudsOffset = Vector3.new(0, 4.5, 0)
	billboard.AlwaysOnTop = true
	billboard.ResetOnSpawn = false
	billboard.Parent = player:WaitForChild("PlayerGui")

	frame = Instance.new("Frame")
	frame.Size = UDim2.new(1,0,1,0)
	frame.BackgroundColor3 = Color3.fromRGB(20,20,20)
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = billboard

	fill = Instance.new("Frame")
	fill.Size = UDim2.new(0,0,1,0)
	fill.BackgroundColor3 = Color3.fromRGB(0,170,255)
	fill.BorderSizePixel = 0
	fill.Parent = frame

	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0,6)
	c1.Parent = frame
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0,6)
	c2.Parent = fill
end

local function stop()
	if conn then conn:Disconnect() conn = nil end
	if frame then
		frame.Visible = false
		fill.Size = UDim2.new(0,0,1,0)
	end
end

local function start(dur)
	ensureBillboard()
	stop()
	frame.Visible = true
	local t0 = time()
	conn = RunService.Heartbeat:Connect(function()
		local p = math.clamp((time() - t0)/dur, 0, 1)
		fill.Size = UDim2.new(p,0,1,0)
		if p >= 1 then stop() end
	end)
end

PickupStart.OnClientEvent:Connect(function(_, dur)
	start(dur or 1.2)
end)

PickupCancel.OnClientEvent:Connect(function()
	stop()
end)

player.CharacterAdded:Connect(function()
	stop()
	billboard = nil
	frame, fill = nil, nil
end)
