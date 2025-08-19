local RunService=game:GetService("RunService")

local cam=workspace.CurrentCamera
local MAX_DIST=6000

local function near(pos)
	return pos and (cam.CFrame.Position-pos).Magnitude<=MAX_DIST
end

local function makeBB(part,name,size,offset,txt)
	if not part then return nil end
	local bb=part:FindFirstChild(name)
	if not bb then
		bb=Instance.new("BillboardGui")
		bb.Name=name
		bb.Size=size
		bb.AlwaysOnTop=true
		bb.StudsOffset=offset
		bb.Adornee=part
		bb.Parent=part
		local t=Instance.new("TextLabel")
		t.Name="Text"
		t.Size=UDim2.fromScale(1,1)
		t.BackgroundTransparency=1
		t.TextScaled=true
		t.Font=Enum.Font.GothamBold
		t.TextColor3=Color3.new(0,0,0)
		t.Text=txt or ""
		t.Parent=bb
	end
	return bb
end

local Center=workspace:WaitForChild("MushroomCenter")
local TimePart=Center:WaitForChild("TimeNextSpawnMushrooms")
local ArenaPart=Center:WaitForChild("NameFoodArena")
local Next=Center:FindFirstChild("NextWaveAt")

if not Next then
	Center.ChildAdded:Connect(function(ch)
		if ch.Name=="NextWaveAt" and ch:IsA("NumberValue") then Next=ch end
	end)
end

local spawnBB=makeBB(TimePart,"SpawnTimer",UDim2.new(0,300,0,40),Vector3.new(0,2,0),"")
local arenaBB=makeBB(ArenaPart,"FoodArenaBB",UDim2.new(0,180,0,30),Vector3.new(0,2,0),"Food Arena")

RunService.RenderStepped:Connect(function()
	if spawnBB and TimePart and Next then
		local now=workspace:GetServerTimeNow()
		local remain=math.max(0,math.ceil(Next.Value-now))
		local tl=spawnBB:FindFirstChild("Text")
		if tl then tl.Text="Spawn Food in "..tostring(remain).." seconds" end
		spawnBB.Enabled=near(TimePart.Position)
	end
	if arenaBB and ArenaPart then
		arenaBB.Enabled=near(ArenaPart.Position)
	end
end)
