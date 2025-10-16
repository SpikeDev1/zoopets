-- StarterPlayerScripts/TutorialUI.client.lua

local Players  = game:GetService("Players")
local RS       = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris   = game:GetService("Debris")

local plr      = Players.LocalPlayer

local Remotes  = RS:WaitForChild("Remotes")
local TutorialSync  = Remotes:WaitForChild("TutorialSync")
local TutorialEvent = Remotes:WaitForChild("TutorialEvent")

-- We'll also listen to ShowCageMenu to complete Task 2 when stepping on the red plate
local ShowCageMenu  = Remotes:FindFirstChild("ShowCageMenu")

-- UI root
local sg = Instance.new("ScreenGui")
sg.Name = "TutorialSG"
sg.IgnoreGuiInset = true
sg.DisplayOrder = 5000
sg.ResetOnSpawn = false
sg.Parent = plr:WaitForChild("PlayerGui")

-- Top task bar
local bar = Instance.new("Frame")
bar.Name = "TaskBar"
bar.Size = UDim2.new(0.5, 0, 0, 22)
bar.Position = UDim2.new(0.25, 0, 0, 0)
bar.BackgroundTransparency = 0.25
bar.BackgroundColor3 = Color3.fromRGB(10,10,10)
bar.Visible = false
bar.Parent = sg

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -20, 1, 0)
label.Position = UDim2.new(0, 10, 0, 0)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.TextColor3 = Color3.new(1,1,1)
label.Text = ""
label.Parent = bar

-- Center toast
local toast = Instance.new("TextLabel")
toast.Name = "TaskToast"
toast.AnchorPoint = Vector2.new(0.5, 0.5)
toast.Position = UDim2.fromScale(0.5, 0.35)
toast.Size = UDim2.new(0.6, 0, 0, 42)
toast.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
toast.BackgroundTransparency = 0.2
toast.BorderSizePixel = 0
toast.TextColor3 = Color3.new(1,1,1)
toast.TextScaled = true
toast.Font = Enum.Font.GothamBold
toast.Visible = false
toast.Parent = sg
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = toast
end

local function playToastSound()
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://3241682089"
	s.Volume = 1
	s.Parent = toast
	s:Play()
	Debris:AddItem(s, 5)
end

local function showCompletedToast(taskIndex: number)
	local msg = ("Task %d: Completed"):format(taskIndex)
	toast.TextTransparency = 1
	toast.BackgroundTransparency = 0.4
	toast.Text = msg
	toast.Visible = true
	playToastSound()

	-- fade in
	TweenService:Create(toast, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TextTransparency = 0,
		BackgroundTransparency = 0.2
	}):Play()

	-- hold then fade out
	task.delay(1.6, function()
		local tw = TweenService:Create(toast, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 1,
			BackgroundTransparency = 0.9
		})
		tw:Play()
		tw.Completed:Connect(function()
			toast.Visible = false
		end)
	end)
end

-- State
local curr = { t1=false, t2=false, t3=false, t4=false }
local prev = { t1=false, t2=false, t3=false, t4=false }

local TASK_TEXT = {
	"Take the mushroom to feed your pet.",
	"Step on the red area. To feed the pet.",
	"Feed the pet. It will grow.",
	"Get more food for your pets. Go to Food Arena.",
}

local function showNextTask()
	local text = nil
	if not curr.t1 then text = TASK_TEXT[1]
	elseif not curr.t2 then text = TASK_TEXT[2]
	elseif not curr.t3 then text = TASK_TEXT[3]
	elseif not curr.t4 then text = TASK_TEXT[4]
	end

	if text then
		bar.Visible = true
		label.Text = text
	else
		bar.Visible = false
	end
end

-- Detect new completions on every sync and show a toast
TutorialSync.OnClientEvent:Connect(function(state)
	prev.t1, prev.t2, prev.t3, prev.t4 = curr.t1, curr.t2, curr.t3, curr.t4

	curr.t1 = state.t1 and true or false
	curr.t2 = state.t2 and true or false
	curr.t3 = state.t3 and true or false
	curr.t4 = state.t4 and true or false

	-- show toasts for transitions false -> true
	if (not prev.t1) and curr.t1 then showCompletedToast(1) end
	if (not prev.t2) and curr.t2 then showCompletedToast(2) end
	if (not prev.t3) and curr.t3 then showCompletedToast(3) end
	if (not prev.t4) and curr.t4 then showCompletedToast(4) end

	showNextTask()
end)

-- Complete Task 2 when the cage menu pops (means we stepped on the red floor)
if ShowCageMenu then
	ShowCageMenu.OnClientEvent:Connect(function()
		if not curr.t2 then
			TutorialEvent:FireServer("stepped_floor")
		end
	end)
end
