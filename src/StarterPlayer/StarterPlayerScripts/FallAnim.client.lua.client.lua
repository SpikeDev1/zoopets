local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Remotes=RS:WaitForChild("Remotes")
local PlayFall=Remotes:WaitForChild("PlayFall")

local active={}

PlayFall.OnClientEvent:Connect(function(victim,animId)
	if not victim or not animId then return end
	local char=victim.Character or victim.CharacterAdded:Wait()
	local hum=char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	local animator=hum:FindFirstChildOfClass("Animator") or Instance.new("Animator",hum)
	local t0=os.clock()
	while char:GetAttribute("Stunned")~=true and os.clock()-t0<0.5 do task.wait() end
	if char:GetAttribute("Stunned")~=true then return end
	local a=Instance.new("Animation"); a.AnimationId=animId
	local ok,track=pcall(function() return animator:LoadAnimation(a) end)
	if not ok or not track then return end
	if active[char] then
		if active[char].Conn then active[char].Conn:Disconnect() end
		if active[char].Track then active[char].Track:Stop(0.05) end
	end
	track:Play(0.05,1,1)
	local conn
	conn=char:GetAttributeChangedSignal("Stunned"):Connect(function()
		if char:GetAttribute("Stunned")~=true then
			track:Stop(0.1)
			if conn then conn:Disconnect() end
			active[char]=nil
		end
	end)
	active[char]={Track=track,Conn=conn}
end)