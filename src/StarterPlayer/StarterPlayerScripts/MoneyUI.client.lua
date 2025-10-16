local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Remotes=RS:WaitForChild("Remotes")
local MoneySync=Remotes:WaitForChild("MoneySync")

local pl=Players.LocalPlayer
local sg=Instance.new("ScreenGui")
sg.Name="MoneyHUD"
sg.IgnoreGuiInset=true
sg.ResetOnSpawn=false
sg.DisplayOrder=5
sg.Parent=pl:WaitForChild("PlayerGui")

local frame=Instance.new("Frame",sg)
frame.AnchorPoint = Vector2.new(0, 1)                  -- bottom-left anchor
frame.Position    = UDim2.new(0, 2, 1, -2)             -- closer to corner (8px from edges)
frame.Size=UDim2.new(0,220,0,44)
frame.BackgroundColor3=Color3.fromRGB(20,20,20)
frame.BackgroundTransparency=0.2


-- Add a UIScale to shrink the whole widget (frame + text) by 20%
local uiScale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
uiScale.Scale = 0.8                                     -- -20%
uiScale.Parent = frame


local corner=Instance.new("UICorner",frame); corner.CornerRadius=UDim.new(0,8)

local label=Instance.new("TextLabel",frame)
label.Size=UDim2.new(1,-16,1,-8)
label.Position=UDim2.new(0,8,0,4)
label.BackgroundTransparency=1
label.TextScaled=true
label.Font=Enum.Font.GothamBold
label.TextColor3=Color3.new(1,1,1)
label.Text="Money: $1"

local function fmt(n)
	local s=tostring(n)
	local k
	while true do
		s,k=s:gsub("^(-?%d+)(%d%d%d)","%1,%2")
		if k==0 then break end
	end
	return s
end

MoneySync.OnClientEvent:Connect(function(amount)
	label.Text="$"..fmt(amount or 0)
end)
