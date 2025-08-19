local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")

local plr=Players.LocalPlayer
local CagesFolder=workspace:WaitForChild("Cages")

local function ensureBillboard(cage)
	local bb=cage:FindFirstChild("NextPetBillboard")
	if bb then return bb end

	local ador
	-- крепим к базовой детали клетки
	local base=cage.PrimaryPart or cage:FindFirstChildWhichIsA("BasePart",true)
	if base then ador=base else return nil end

	bb=Instance.new("BillboardGui")
	bb.Name="NextPetBillboard"
	bb.Size=UDim2.new(0,160,0,30)
	bb.StudsOffset=Vector3.new(0,2,0) -- чуть выше пола, прямо над местом спавна
	bb.AlwaysOnTop=true
	bb.Active=false
	bb.Enabled=false
	bb.Adornee=ador
	bb.Parent=cage

	local tl=Instance.new("TextLabel")
	tl.Name="Text"
	tl.Size=UDim2.fromScale(1,1)
	tl.BackgroundTransparency=1
	tl.TextScaled=true
	tl.Font=Enum.Font.GothamBold
	tl.TextColor3=Color3.new(1,1,1)
	tl.TextStrokeTransparency=0.6
	tl.Text="Next pet in 20s"
	tl.Parent=bb

	return bb
end

local function updateOne(cage, now)
	local nv=cage:FindFirstChild("NextPetAt")
	local bb=ensureBillboard(cage)
	if not nv or nv.Value<=now then
		if bb then bb.Enabled=false end
		return
	end
	local remain=math.max(0, math.floor(nv.Value-now+0.5))
	if bb then
		bb.Enabled=true
		local tl=bb:FindFirstChild("Text")
		if tl then tl.Text=("Next pet in %ds"):format(remain) end
	end
end

-- обновляем всё раз в ~0.2с
RunService.RenderStepped:Connect(function()
	local now=workspace:GetServerTimeNow()
	for _,cage in ipairs(CagesFolder:GetChildren()) do
		if cage:IsA("Model") then
			updateOne(cage, now)
		end
	end
end)
