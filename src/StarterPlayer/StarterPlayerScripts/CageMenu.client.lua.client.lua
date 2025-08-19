local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")

local Remotes=RS:WaitForChild("Remotes")
local Show=Remotes:WaitForChild("ShowCageMenu")
local Hide=Remotes:WaitForChild("HideCageMenu")
local FeedRequest=Remotes:WaitForChild("FeedRequest")
local SellPet=Remotes:WaitForChild("SellPet")
local UpgradeCage=Remotes:WaitForChild("UpgradeCage")
local CageUpgraded=Remotes:WaitForChild("CageUpgraded")
local InventorySync=Remotes:FindFirstChild("InventorySync")
local Pricing=require(RS:WaitForChild("Shared"):WaitForChild("Pricing"))

local plr=Players.LocalPlayer
local camera=workspace.CurrentCamera
local CagesFolder=workspace:WaitForChild("Cages")
local PetsFolder=workspace:WaitForChild("Pets")

local sg,panel,btnFeed,btnSell,btnUpgrade,tooltip
local currentPlate,currentCage,currentPet
local followConn
local invConns={}
local lastCanAfford=false
local lastHasFood=false
local lastRoomOK=false
local lastHasPet=false

local ALIAS={
	Grow1={"Grow1","Small","MushroomSmall","Mushroom Small"},
	Grow2={"Grow2","Medium","MushroomMedium","Mushroom Medium"},
	Mut={"Mut","Magic","MushroomMagic","Mushroom Magic"},
}

local function fmt(n)
	local s=tostring(math.floor((n or 0)+0.5))
	while true do
		local ns,k=s:gsub("^(-?%d+)(%d%d%d)","%1,%2")
		s=ns
		if k==0 then break end
	end
	return s
end

local function isAlias(v,list)
	for _,n in ipairs(list) do if n==v then return true end end
	return false
end

local function moneyNow()
	local v=plr:FindFirstChild("Money")
	return v and v.Value or 0
end

local function cageFromPlate(plate)
	local a=plate
	while a and a.Parent do
		if a:IsA("Model") and a.Parent==CagesFolder then return a end
		a=a.Parent
	end
	return nil
end

local function petById(petId)
	if not petId or petId=="" then return nil end
	for _,p in ipairs(PetsFolder:GetChildren()) do
		if p:IsA("Model") and p:GetAttribute("PetId")==petId then return p end
	end
	return nil
end

local function petByCageId(cageId)
	if not cageId or cageId=="" then return nil end
	for _,p in ipairs(PetsFolder:GetChildren()) do
		if p:IsA("Model") and p:GetAttribute("CageId")==cageId then return p end
	end
	return nil
end

local function petForCageStrict(cage)
	if not cage then return nil end
	local pid=cage:GetAttribute("PetId")
	if pid and pid~="" then
		local p=petById(pid)
		if p then return p end
	end
	local cid=cage:GetAttribute("CageId")
	if cid and cid~="" then
		local p=petByCageId(cid)
		if p then return p end
	end
	return nil
end

local function cageLevelCap(cage)
	local lv=(cage and cage:GetAttribute("Level")) or 1
	return math.clamp(lv,1,20)*3
end

local function invCounts()
	local inv=plr:FindFirstChild("Inventory")
	if not inv then return 0,0,0 end
	local function intCount(name)
		local v=inv:FindFirstChild(name)
		return (v and v:IsA("IntValue")) and v.Value or 0
	end
	local g1=intCount("Grow1")
	local g2=intCount("Grow2")
	local mu=intCount("Mut")
	if g1==0 or g2==0 or mu==0 then
		local items=inv:FindFirstChild("Items")
		if items then
			for _,sv in ipairs(items:GetChildren()) do
				if sv:IsA("StringValue") then
					if isAlias(sv.Value,ALIAS.Grow1) then g1+=1
					elseif isAlias(sv.Value,ALIAS.Grow2) then g2+=1
					elseif isAlias(sv.Value,ALIAS.Mut) then mu+=1
					end
				end
			end
		end
	end
	return g1,g2,mu
end

local function setDisabled(btn,off,msg)
	btn.Active=not off
	btn.AutoButtonColor=not off
	btn.TextColor3= off and Color3.fromRGB(150,150,150) or Color3.new(1,1,1)
	btn:SetAttribute("DisabledMsg", msg or "")
end

local function ensureTooltip()
	if tooltip then return tooltip end
	tooltip=Instance.new("TextLabel")
	tooltip.Name="Tooltip"
	tooltip.Size=UDim2.fromOffset(220,28)
	tooltip.AutomaticSize=Enum.AutomaticSize.X
	tooltip.BackgroundColor3=Color3.fromRGB(10,10,10)
	tooltip.BackgroundTransparency=0.15
	tooltip.TextColor3=Color3.new(1,1,1)
	tooltip.TextScaled=true
	tooltip.Font=Enum.Font.Gotham
	tooltip.Visible=false
	tooltip.ZIndex=200
	tooltip.Parent=sg
	local corner=Instance.new("UICorner")
	corner.CornerRadius=UDim.new(0,6)
	corner.Parent=tooltip
	return tooltip
end

local function showTooltipFor(btn)
	local tip=ensureTooltip()
	local msg=btn:GetAttribute("DisabledMsg")
	if not msg or msg=="" then tip.Visible=false return end
	tip.Text=msg
	tip.Visible=true
	local ap=btn.AbsolutePosition
	local as=btn.AbsoluteSize
	tip.Position=UDim2.fromOffset(ap.X+as.X+8, ap.Y+(as.Y-28)/2)
end

local function hideTooltip()
	if tooltip then tooltip.Visible=false end
end

local function hookHover(btn)
	btn.MouseEnter:Connect(function()
		if not btn.Active then showTooltipFor(btn) end
	end)
	btn.MouseLeave:Connect(function()
		hideTooltip()
	end)
end

local function upgradeCostForCage(cage)
	if not cage then return 0 end
	local lv=cage:GetAttribute("Level") or 1
	local petLv=math.clamp(lv,1,60)
	local costA=6*Pricing.petPrice(petLv,false)
	local costB=3*Pricing.petPrice(petLv,true)
	return math.min(costA,costB)
end

local function refreshUpgradeText()
	if not btnUpgrade then return end
	local price=upgradeCostForCage(currentCage)
	btnUpgrade.Text="Upgrade Cage "..fmt(price).."$"
end

local function disconnect(list)
	for _,c in ipairs(list) do if c then c:Disconnect() end end
	table.clear(list)
end

local function hookInventorySignals()
	disconnect(invConns)
	local inv=plr:FindFirstChild("Inventory")
	if not inv then return end
	for _,name in ipairs({"Grow1","Grow2","Mut","Total"}) do
		local v=inv:FindFirstChild(name)
		if v and v:IsA("IntValue") then
			table.insert(invConns, v.Changed:Connect(function() end))
		end
	end
	local items=inv:FindFirstChild("Items")
	if items then
		table.insert(invConns, items.ChildAdded:Connect(function() end))
		table.insert(invConns, items.ChildRemoved:Connect(function() end))
	end
end

local function computeRoom()
	if not currentCage or not currentPet then return 0 end
	local cap=cageLevelCap(currentCage)
	local lvl=currentPet:GetAttribute("BodyLevel") or 1
	return math.max(0, math.min(60,cap)-lvl)
end

local function updateCurrentPet()
	if not currentCage then currentPet=nil return end
	currentPet=petForCageStrict(currentCage)
end

local function updateButtons()
	if not panel or not panel.Visible then return end
	updateCurrentPet()
	refreshUpgradeText()
	local price=upgradeCostForCage(currentCage)
	local afford=(moneyNow()>=price) and currentCage~=nil and (currentCage:GetAttribute("Level") or 1)<20
	local g1,g2,mu=invCounts()
	local hasFood=(g1+g2+mu)>0
	local hasPet=currentPet~=nil
	local room=computeRoom()
	local roomOK=room>0
	if not hasPet then
		setDisabled(btnFeed,true,"No pet")
		setDisabled(btnSell,true,"No pet")
	else
		if not roomOK then
			setDisabled(btnFeed,true,"Cage too small")
		elseif not hasFood then
			setDisabled(btnFeed,true,"No food")
		else
			setDisabled(btnFeed,false,"")
		end
		setDisabled(btnSell,false,"")
	end
	if not afford then
		setDisabled(btnUpgrade,true,"Not enough money")
	else
		setDisabled(btnUpgrade,false,"")
	end
	lastCanAfford=afford
	lastHasFood=hasFood
	lastRoomOK=roomOK
	lastHasPet=hasPet
	if tooltip and tooltip.Visible then
		if not btnUpgrade.Active and tooltip.Text=="Not enough money" then showTooltipFor(btnUpgrade)
		elseif not btnFeed.Active and (tooltip.Text=="No food" or tooltip.Text=="Cage too small" or tooltip.Text=="No pet") then
			showTooltipFor(btnFeed)
		elseif not btnSell.Active and tooltip.Text=="No pet" then
			showTooltipFor(btnSell)
		else
			hideTooltip()
		end
	end
end

local function buildUI()
	sg=Instance.new("ScreenGui")
	sg.Name="CageMenuSG"
	sg.IgnoreGuiInset=true
	sg.DisplayOrder=1000

	panel=Instance.new("Frame")
	panel.Name="Panel"
	panel.Parent=sg
	panel.AnchorPoint=Vector2.new(0,0.5)
	panel.Size=UDim2.fromOffset(240,172)
	panel.BackgroundColor3=Color3.fromRGB(20,20,20)
	panel.BackgroundTransparency=0.2
	panel.Visible=false
	panel.ZIndex=50

	local layout=Instance.new("UIListLayout")
	layout.FillDirection=Enum.FillDirection.Vertical
	layout.HorizontalAlignment=Enum.HorizontalAlignment.Center
	layout.VerticalAlignment=Enum.VerticalAlignment.Center
	layout.Padding=UDim.new(0,6)
	layout.Parent=panel

	local function makeButton(text)
		local b=Instance.new("TextButton")
		b.Size=UDim2.new(0.9,0,0,32)
		b.Text=text
		b.Font=Enum.Font.GothamBold
		b.TextScaled=true
		b.BackgroundColor3=Color3.fromRGB(40,40,40)
		b.TextColor3=Color3.new(1,1,1)
		b.ZIndex=60
		b.Parent=panel
		return b
	end

	btnSell=makeButton("Sell Pet")
	btnUpgrade=makeButton("Upgrade Cage")
	btnFeed=makeButton("Fid")

	btnFeed.MouseButton1Click:Connect(function()
		if currentPlate and lastHasFood and lastRoomOK and lastHasPet then FeedRequest:FireServer(currentPlate) end
	end)
	btnSell.MouseButton1Click:Connect(function()
		if currentPlate and lastHasPet then SellPet:FireServer(currentPlate) end
	end)
	btnUpgrade.MouseButton1Click:Connect(function()
		if currentPlate and lastCanAfford then UpgradeCage:FireServer(currentPlate) end
	end)

	local function hover(btn)
		btn.MouseEnter:Connect(function() if not btn.Active then showTooltipFor(btn) end end)
		btn.MouseLeave:Connect(function() hideTooltip() end)
	end
	hover(btnFeed); hover(btnUpgrade); hover(btnSell)
end

local function followCharacter()
	if followConn then followConn:Disconnect() end
	followConn=RunService.RenderStepped:Connect(function()
		if not panel.Visible then return end
		local char=plr.Character
		if not char then return end
		local hrp=char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local v3,onScreen=camera:WorldToViewportPoint(hrp.Position)
		if onScreen then
			panel.Position=UDim2.fromOffset(v3.X+90,v3.Y)
		else
			panel.Visible=false
		end
		updateButtons()
	end)
end

Show.OnClientEvent:Connect(function(plate)
	currentPlate=plate
	currentCage=cageFromPlate(plate)
	updateCurrentPet()
	if not sg then buildUI() end
	sg.Parent=plr:WaitForChild("PlayerGui")
	panel.Visible=true
	for _,c in ipairs(invConns) do if c then c:Disconnect() end end
	invConns={}
	hookInventorySignals()
	updateButtons()
	followCharacter()
end)

Hide.OnClientEvent:Connect(function()
	currentPlate=nil
	currentCage=nil
	currentPet=nil
	panel.Visible=false
	hideTooltip()
	if followConn then followConn:Disconnect() followConn=nil end
	for _,c in ipairs(invConns) do if c then c:Disconnect() end end
	invConns={}
end)

CageUpgraded.OnClientEvent:Connect(function()
	updateButtons()
end)

if InventorySync then
	InventorySync.OnClientEvent:Connect(function()
		updateButtons()
	end)
end

plr.ChildAdded:Connect(function(ch)
	if ch.Name=="Money" then
		ch.Changed:Connect(updateButtons)
		updateButtons()
	end
	if ch.Name=="Inventory" then
		for _,c in ipairs(invConns) do if c then c:Disconnect() end end
		invConns={}
		hookInventorySignals()
		updateButtons()
	end
end)
