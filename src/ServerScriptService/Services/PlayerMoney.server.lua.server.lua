local DataStoreService=game:GetService("DataStoreService")
local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Remotes=RS:WaitForChild("Remotes")
local MoneySync=Remotes:WaitForChild("MoneySync")
local Config=require(RS:WaitForChild("Shared"):WaitForChild("Config"))

local DSName="PlayerMoneyV1"
local store
pcall(function() store=DataStoreService:GetDataStore(DSName) end)

local function loadMoney(userId)
	if not store then return Config.START_MONEY or 1 end
	local ok,val=pcall(function() return store:GetAsync("money_"..userId) end)
	if ok and typeof(val)=="number" then return math.max(0,math.floor(val)) end
	return Config.START_MONEY or 1
end

local function saveMoney(userId,amount)
	if not store then return end
	pcall(function() store:SetAsync("money_"..userId, amount) end)
end

local function setMoney(plr,amount)
	local v=plr:FindFirstChild("Money")
	if not v then v=Instance.new("IntValue",plr) v.Name="Money" end
	v.Value=amount
	MoneySync:FireClient(plr,amount)
end

Players.PlayerAdded:Connect(function(plr)
	setMoney(plr, loadMoney(plr.UserId))
end)

Players.PlayerRemoving:Connect(function(plr)
	local v=plr:FindFirstChild("Money")
	if v then saveMoney(plr.UserId,v.Value) end
end)

game:BindToClose(function()
	for _,plr in ipairs(Players:GetPlayers()) do
		local v=plr:FindFirstChild("Money")
		if v then saveMoney(plr.UserId,v.Value) end
	end
end)

return {
	get=function(plr) local v=plr:FindFirstChild("Money") return v and v.Value or 0 end,
	add=function(plr,delta)
		local v=plr:FindFirstChild("Money"); if not v then return end
		v.Value=v.Value+delta
		MoneySync:FireClient(plr,v.Value)
	end,
	set=setMoney,
}
