local Players=game:GetService("Players")
local RunService=game:GetService("RunService")

local cam=workspace.CurrentCamera
local FarmsFolder=workspace:WaitForChild("Farms")
local MAX_DIST=60

local DIST_GATED={ PriceBillboard=true, CageTimer=true }
local FORCE_BLACK={ NameBillboard=true, PriceBillboard=true, CageTimer=true, SpawnTimer=true, FoodArenaBB=true }

local function distOK(pos) return pos and (cam.CFrame.Position-pos).Magnitude<=MAX_DIST end
local function blacken(bb) local tl=bb:FindFirstChild("Text"); if tl and tl:IsA("TextLabel") then tl.TextColor3=Color3.new(0,0,0) end end
local function bbPos(bb)
	if bb.Adornee and bb.Adornee:IsA("BasePart") then return bb.Adornee.Position end
	local p=bb.Parent
	if p and p:IsA("BasePart") then return p.Position end
	if p and p:IsA("Model") then local pp=p.PrimaryPart or p:FindFirstChildWhichIsA("BasePart",true); if pp then return pp.Position end end
	return nil
end

local function findNickPart(farm)
	local root=farm:FindFirstChild("Farm"); if root and root:IsA("Model") then farm=root end
	return farm:FindFirstChild("NicknameUser",true) or farm:FindFirstChild("Nickname",true)
end

local function ensureNameBillboard(farm)
	if not farm or not farm.Parent or farm:FindFirstChild("NameBillboard") then return end
	local part=findNickPart(farm); if not part or not part:IsA("BasePart") then task.delay(0.2,function() ensureNameBillboard(farm) end); return end
	local uid=farm:GetAttribute("OwnerId")
	local text=uid and ("User "..uid) or "User"
	if uid then pcall(function() local n=Players:GetNameFromUserIdAsync(uid); if n and #n>0 then text=n end end) end
	local bb=Instance.new("BillboardGui")
	bb.Name="NameBillboard"; bb.Size=UDim2.new(0,160,0,28); bb.AlwaysOnTop=true; bb.StudsOffset=Vector3.new(0,2,0); bb.Adornee=part; bb.Enabled=true; bb.Parent=farm
	local tl=Instance.new("TextLabel")
	tl.Name="Text"; tl.Size=UDim2.fromScale(1,1); tl.BackgroundTransparency=1; tl.TextScaled=true; tl.Font=Enum.Font.GothamBold; tl.TextColor3=Color3.new(0,0,0); tl.Text=text; tl.Parent=bb
end

for _,f in ipairs(FarmsFolder:GetChildren()) do if f:IsA("Model") then ensureNameBillboard(f) end end
FarmsFolder.ChildAdded:Connect(function(ch) if ch:IsA("Model") then task.defer(ensureNameBillboard,ch) end end)

RunService.RenderStepped:Connect(function()
	for _,bb in ipairs(workspace:GetDescendants()) do
		if bb:IsA("BillboardGui") then
			if FORCE_BLACK[bb.Name] then blacken(bb) end

			if bb.Name=="CageTimer" then
				local p = bb.Adornee
				if not (p and p:IsA("BasePart")) then p = bb.Parent end
				local occupied = p and p:GetAttribute("Occupied") == true
				if occupied then
					bb:Destroy() -- kill it permanently after cage appears
				else
					local pos = bbPos(bb)
					bb.Enabled = pos and distOK(pos) or false
				end

			elseif DIST_GATED[bb.Name] then
				local pos = bbPos(bb)
				bb.Enabled = pos and distOK(pos) or false

			else
				bb.Enabled = true
			end
		end
	end
end)
