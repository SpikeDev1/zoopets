local RS=game:GetService("ReplicatedStorage")
local Remotes=RS:WaitForChild("Remotes")
local PlayAttackAnim=Remotes:WaitForChild("PlayAttackAnim")
local Config=require(RS:WaitForChild("Shared"):WaitForChild("Config"))

PlayAttackAnim.OnClientEvent:Connect(function(attacker,animId)
	if not attacker or not animId then return end
	local c=attacker.Character or attacker.CharacterAdded:Wait()
	local hum=c:FindFirstChildOfClass("Humanoid"); if not hum then return end
	local animator=hum:FindFirstChildOfClass("Animator") or Instance.new("Animator",hum)
	local a=Instance.new("Animation"); a.AnimationId=animId
	local ok,t=pcall(function() return animator:LoadAnimation(a) end)
	if ok and t then t:Play(0.05,1,Config.ATTACK_ANIM_SPEED) end
end)
