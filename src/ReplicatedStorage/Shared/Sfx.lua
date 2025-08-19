local Debris = game:GetService("Debris")
local RS     = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("Config"))

local M = {}

local function partFromTarget(t)
	if typeof(t) == "Instance" then
		if t:IsA("BasePart") then return t end
		if t:IsA("Model") then
			return t.PrimaryPart or t:FindFirstChildWhichIsA("BasePart", true)
		end
	end
	return nil
end

local function ensureAttachment(part)
	local att = part:FindFirstChild("SFX_Att")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "SFX_Att"
		att.Parent = part
	end
	return att
end

function M.playAt(target, keyOrId, opts)
	local id, vol = nil, nil
	if typeof(keyOrId) == "string" and keyOrId:match("^rbxassetid://") then
		id = keyOrId
	else
		local def = Config.SFX[keyOrId]
		if def then id = def.id; vol = def.vol end
	end
	if not id then return end

	local part = partFromTarget(target)
	if not part then return end
	local att = ensureAttachment(part)

	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume  = (opts and opts.volume) or vol or Config.SFX_DEFAULT_VOL
	s.RollOffMode = Enum.RollOffMode.Inverse
	s.MaxDistance = (opts and opts.maxDist) or Config.SFX_MAX_DIST
	s.Parent = att
	s:Play()
	Debris:AddItem(s, (opts and opts.life) or 6)
end

return M
