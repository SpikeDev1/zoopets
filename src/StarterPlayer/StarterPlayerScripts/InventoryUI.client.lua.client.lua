local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
while not player do player = Players.LocalPlayer task.wait() end
local pgui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")

local Remotes = RS:WaitForChild("Remotes",10)
local InventorySync = Remotes and Remotes:WaitForChild("InventorySync",10)
if not InventorySync then return end

local gui = Instance.new("ScreenGui")
gui.Name = "InventoryUI"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.Parent = pgui

local holder = Instance.new("TextLabel")
holder.AnchorPoint = Vector2.new(1,1)
holder.Position = UDim2.new(1,-16,1,-16)
holder.Size = UDim2.new(0,220,0,60)
holder.BackgroundTransparency = 0.3
holder.BackgroundColor3 = Color3.fromRGB(20,20,20)
holder.Text = ""
holder.TextColor3 = Color3.new(1,1,1)
holder.TextXAlignment = Enum.TextXAlignment.Left
holder.TextYAlignment = Enum.TextYAlignment.Top
holder.Font = Enum.Font.Gotham
holder.TextSize = 16
holder.Parent = gui

local function render(d)
	if not d then return end
	holder.Text = string.format("Inv: %d/%d\nG1: %d  G2: %d  Mut: %d", d.Total or 0, d.Capacity or 0, d.Grow1 or 0, d.Grow2 or 0, d.Mut or 0)
end

InventorySync.OnClientEvent:Connect(render)print("Hello world!")
