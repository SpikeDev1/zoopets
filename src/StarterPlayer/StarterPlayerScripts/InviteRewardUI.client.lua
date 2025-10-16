-- StarterPlayerScripts/InviteRewardUI.client.lua
-- Right-middle "Free $500" invite button (orange, white text)
-- Prompts invites client-side; server tracks progress and awards on 2 friend joins.

local Players      = game:GetService("Players")
local SocialService= game:GetService("SocialService")
local RS           = game:GetService("ReplicatedStorage")
local plr          = Players.LocalPlayer

local Remotes      = RS:WaitForChild("Remotes")
local InviteStarted = Remotes:FindFirstChild("InviteStarted") or Instance.new("RemoteEvent", Remotes)
InviteStarted.Name = "InviteStarted"

local GetInviteState = Remotes:FindFirstChild("GetInviteRewardState") or Instance.new("RemoteFunction", Remotes)
GetInviteState.Name  = "GetInviteRewardState"

local InviteProgress = Remotes:FindFirstChild("InviteRewardProgress") or Instance.new("RemoteEvent", Remotes)
InviteProgress.Name  = "InviteRewardProgress"

local InviteGranted  = Remotes:FindFirstChild("InviteRewardGranted") or Instance.new("RemoteEvent", Remotes)
InviteGranted.Name   = "InviteRewardGranted"

-- UI
local sg = Instance.new("ScreenGui")
sg.Name = "InviteRewardSG"
sg.ResetOnSpawn = false
sg.IgnoreGuiInset = true
sg.DisplayOrder = 1500
sg.Parent = plr:WaitForChild("PlayerGui")

local btn = Instance.new("TextButton")
btn.Name = "InviteButton"
btn.BackgroundColor3 = Color3.fromRGB(255,140,0) -- orange
btn.TextColor3 = Color3.new(1, 0.909804, 0.698039)               -- white
btn.AutoButtonColor = true
btn.TextScaled = true
btn.Font = Enum.Font.GothamBlack
btn.Text = "Free $500"
btn.TextWrapped = true
btn.AnchorPoint = Vector2.new(1, 0.8)
btn.Position = UDim2.new(1, -12, 0.1, 0)         -- right-middle, 12px inset
btn.Size = UDim2.fromOffset(200, 56)
btn.Parent = sg

-- internal padding so text doesn’t touch edges
local pad = Instance.new("UIPadding", btn)
pad.PaddingLeft  = UDim.new(0, 14)
pad.PaddingRight = UDim.new(0, 14)
pad.PaddingTop   = UDim.new(0, 8)
pad.PaddingBottom= UDim.new(0, 8)

-- cap the scaled text so it never overgrows into the border
local sizeLimit = Instance.new("UITextSizeConstraint", btn)
sizeLimit.MaxTextSize = 32
sizeLimit.MinTextSize = 14

local corner = Instance.new("UICorner", btn)
corner.CornerRadius = UDim.new(0, 10)

local stroke = Instance.new("UIStroke", btn)
stroke.Thickness = 2
stroke.Color = Color3.fromRGB(190, 117, 0)
stroke.Transparency = 0.2

-- Small shadow
local shadow = Instance.new("Frame")
shadow.BackgroundTransparency = 1
shadow.Size = UDim2.fromScale(1,1)
shadow.Parent = btn
local uiGrad = Instance.new("UIGradient", shadow)
uiGrad.Rotation = 90
uiGrad.Transparency = NumberSequence.new{
	NumberSequenceKeypoint.new(0, 0.2),
	NumberSequenceKeypoint.new(1, 1)
}

-- Mobile-friendly scaling
local scale = Instance.new("UIScale", btn)
scale.Scale = 0.8

-- State
local claimed = false
local progress = 0

local function refreshFromServer()
	local ok, state = pcall(function()
		return GetInviteState:InvokeServer()
	end)
	if not ok or type(state) ~= "table" then return end
	claimed = state.claimed and true or false
	progress = tonumber(state.progress) or 0
	if claimed then
		btn.Visible = false
	else
		btn.Visible = true
		btn.Text = progress > 0 and ("Free $500  ("..progress.."/2)") or "Free $500"
	end
end

btn.MouseButton1Click:Connect(function()
	-- Prompt invites (safe-pcall; in Studio this may error)
	pcall(function()
		SocialService:PromptGameInvite(plr)
	end)
	-- Tell server we started an invite session in this server
	InviteStarted:FireServer()
	-- Optimistic progress refresh
	refreshFromServer()
end)

InviteProgress.OnClientEvent:Connect(function(newProgress)
	progress = tonumber(newProgress) or progress
	if not claimed and btn.Visible then
		btn.Text = ("Free $500  (%d/2)"):format(progress)
	end
end)

InviteGranted.OnClientEvent:Connect(function(amount)
	claimed = true
	btn.Visible = false
	-- Optional quick toast
	local StarterGui = game:GetService("StarterGui")
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Reward",
			Text  = ("You received $%d for inviting friends!"):format(tonumber(amount) or 500),
			Duration = 4
		})
	end)
end)

-- Initial state
refreshFromServer()
