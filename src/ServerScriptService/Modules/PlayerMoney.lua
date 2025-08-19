local RS=game:GetService("ReplicatedStorage")
local Remotes=RS:WaitForChild("Remotes")
local MoneySync=Remotes:WaitForChild("MoneySync")

local M={}

function M.get(plr)
	local v=plr:FindFirstChild("Money")
	return v and v.Value or 0
end

function M.set(plr,amount)
	local v=plr:FindFirstChild("Money")
	if not v then v=Instance.new("IntValue") v.Name="Money" v.Parent=plr end
	v.Value=amount
	MoneySync:FireClient(plr,amount)
end

function M.add(plr,delta)
	local v=plr:FindFirstChild("Money")
	if not v then
		M.set(plr,delta)
	else
		v.Value=v.Value+delta
		MoneySync:FireClient(plr,v.Value)
	end
end

return M
