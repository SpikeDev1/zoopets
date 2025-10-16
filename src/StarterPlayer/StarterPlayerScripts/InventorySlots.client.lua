local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local ContentProvider=game:GetService("ContentProvider")

local Remotes=RS:WaitForChild("Remotes")
local InventorySync=Remotes:WaitForChild("InventorySync")

local player=Players.LocalPlayer
local pgui=player:WaitForChild("PlayerGui")

local gui=Instance.new("ScreenGui")
gui.Name="InventorySlotsUI"
gui.IgnoreGuiInset=true
gui.DisplayOrder=900
gui.ResetOnSpawn=false
gui.Parent=pgui

local holder=Instance.new("Frame")
holder.AnchorPoint=Vector2.new(0.5,1)
holder.Position=UDim2.new(0.5,0,1,-16)
holder.Size=UDim2.new(0,400,0,88)
holder.BackgroundTransparency=1
holder.Parent=gui

local layout=Instance.new("UIListLayout")
layout.FillDirection=Enum.FillDirection.Horizontal
layout.HorizontalAlignment=Enum.HorizontalAlignment.Center
layout.VerticalAlignment=Enum.VerticalAlignment.Bottom
layout.Padding=UDim.new(0,8)
layout.Parent=holder

local ICONS={Grow1="rbxassetid://112342845329364",Grow2="rbxassetid://138683585422682",Mut="rbxassetid://78992776859216"}
local LABELS={Grow1="Small",Grow2="Medium",Mut="Magic"}

do
	local ids={}
	for _,id in pairs(ICONS) do table.insert(ids,id) end
	pcall(function() ContentProvider:PreloadAsync(ids) end)
end

local slots={}
local function ensureSlots(cap)
	for i=1,cap do
		if not slots[i] then
			local cell=Instance.new("Frame")
			cell.Size=UDim2.new(0,70,0,70)
			cell.BackgroundColor3=Color3.fromRGB(28,28,28)
			cell.BorderSizePixel=0
			cell.Parent=holder
			local corner=Instance.new("UICorner"); corner.CornerRadius=UDim.new(0,10); corner.Parent=cell
			local img=Instance.new("ImageLabel")
			img.Name="Icon"
			img.Size=UDim2.new(0,44,0,44)
			img.Position=UDim2.new(0.5,-22,0,6)
			img.BackgroundTransparency=1
			img.ScaleType=Enum.ScaleType.Fit
			img.ZIndex=2
			img.Visible=false
			img.ImageTransparency=1
			img.Parent=cell
			local txt=Instance.new("TextLabel")
			txt.Name="Caption"
			txt.Size=UDim2.new(1,0,0,16)
			txt.Position=UDim2.new(0,0,1,-18)
			txt.BackgroundTransparency=1
			txt.Font=Enum.Font.Gotham
			txt.TextScaled=true
			txt.TextColor3=Color3.fromRGB(235,235,235)
			txt.ZIndex=2
			txt.Parent=cell
			slots[i]=cell
		end
		slots[i].Visible=true
	end
	for i=cap+1,#slots do if slots[i] then slots[i].Visible=false end end
end

local function packFromCounts(d,cap)
	local g1=d.Grow1 or 0
	local g2=d.Grow2 or 0
	local mu=d.Mut or 0
	local total=d.Total or (g1+g2+mu)
	local out={}
	local function push(t,c) for _=1,math.min(c,cap-#out) do table.insert(out,t) end end
	push("Mut",mu); push("Grow2",g2); push("Grow1",g1)
	return out
end

local function render(d)
	if not d then return end
	local cap=d.Capacity or 5
	ensureSlots(cap)
	local src=(d.Slots and #d.Slots>0) and d.Slots or packFromCounts(d,cap)
	for i=1,cap do
		local t=src[i]
		local cell=slots[i]
		local icon=cell.Icon
		local capLabel=cell.Caption
		if t and ICONS[t] then
			cell.BackgroundColor3=Color3.fromRGB(40,40,40)
			icon.Image=ICONS[t]
			icon.Visible=true
			icon.ImageTransparency=0
			capLabel.Text=LABELS[t]
		else
			cell.BackgroundColor3=Color3.fromRGB(28,28,28)
			icon.Image=""
			icon.Visible=false
			icon.ImageTransparency=1
			capLabel.Text=""
		end
	end
end

InventorySync.OnClientEvent:Connect(render)
