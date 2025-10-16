-- ServerScriptService/Services/InviteReward.server.lua
-- Track "invite session" per player; award $500 once 2 friends join this experience.

local Players        = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS             = game:GetService("ReplicatedStorage")

local Remotes        = RS:WaitForChild("Remotes")
local InviteStarted  = Remotes:FindFirstChild("InviteStarted") or Instance.new("RemoteEvent", Remotes)
InviteStarted.Name   = "InviteStarted"

local GetInviteState = Remotes:FindFirstChild("GetInviteRewardState") or Instance.new("RemoteFunction", Remotes)
GetInviteState.Name  = "GetInviteRewardState"

local InviteProgress = Remotes:FindFirstChild("InviteRewardProgress") or Instance.new("RemoteEvent", Remotes)
InviteProgress.Name  = "InviteRewardProgress"

local InviteGranted  = Remotes:FindFirstChild("InviteRewardGranted") or Instance.new("RemoteEvent", Remotes)
InviteGranted.Name   = "InviteRewardGranted"

local Money          = require(game.ServerScriptService.Modules.PlayerMoney)

local REWARD_AMOUNT  = 500
local TIME_WINDOW_S  = 60 * 30 -- 30 minutes session; adjust as you like
local STORE_NAME     = "Invite500_v1"

local store
pcall(function() store = DataStoreService:GetDataStore(STORE_NAME) end)

-- pending[inviterId] = { startedAt=number, progress=0..2, credited=false, counted = { [friendUserId]=true } }
local pending = {}

local function getPlayerById(uid)
	for _,p in ipairs(Players:GetPlayers()) do
		if p.UserId == uid then return p end
	end
	return nil
end

local function isFriends(a: Player?, b: Player?)
	if not a or not b then return false end
	-- Player:IsFriendsWith works on server; wrap in pcall for safety
	local ok, res = pcall(function() return a:IsFriendsWith(b.UserId) end)
	return ok and res == true
end

local function alreadyClaimed(uid)
	if not store then return false end
	local ok, data = pcall(function() return store:GetAsync("u"..uid) end)
	return ok and data == true
end

local function setClaimed(uid)
	if not store then return end
	pcall(function() store:SetAsync("u"..uid, true) end)
end

local function countExistingFriends(inviter: Player)
	local rec = pending[inviter.UserId]; if not rec then return end
	for _,other in ipairs(Players:GetPlayers()) do
		if other ~= inviter and isFriends(inviter, other) and not rec.counted[other.UserId] then
			rec.counted[other.UserId] = true
			rec.progress += 1
			InviteProgress:FireClient(inviter, rec.progress)
			if rec.progress >= 2 then break end
		end
	end
end

local function tryAward(inviterId)
	local rec = pending[inviterId]; if not rec or rec.credited then return end
	if rec.progress < 2 then return end

	local plr = getPlayerById(inviterId)
	if not plr then return end

	-- One-time guard (optional; remove if you want repeatable)
	if alreadyClaimed(inviterId) then
		rec.credited = true
		return
	end

	rec.credited = true
	Money.add(plr, REWARD_AMOUNT)
	setClaimed(inviterId)
	InviteGranted:FireClient(plr, REWARD_AMOUNT)
end

-- When the inviter taps the button
InviteStarted.OnServerEvent:Connect(function(plr)
	if not plr then return end
	local uid = plr.UserId
	local now = os.time()

	-- If already credited globally, do nothing (button will hide client-side)
	if alreadyClaimed(uid) then return end

	-- Start/refresh a pending session
	pending[uid] = pending[uid] or { startedAt = now, progress = 0, credited = false, counted = {} }
	local rec = pending[uid]
	rec.startedAt = now

	-- Count any friends already present in-server (makes feature feel instant)
	countExistingFriends(plr)
	tryAward(uid)
end)

-- Progress check hook when ANY player joins
local function onPlayerAdded(newPlr)
	-- For each pending inviter, see if this new player is a friend
	for inviterId, rec in pairs(pending) do
		-- session expiry?
		if (os.time() - (rec.startedAt or 0)) > TIME_WINDOW_S then
			pending[inviterId] = nil
		else
			local inviter = getPlayerById(inviterId)
			if inviter and not rec.credited and isFriends(inviter, newPlr) and not rec.counted[newPlr.UserId] then
				rec.counted[newPlr.UserId] = true
				rec.progress += 1
				InviteProgress:FireClient(inviter, rec.progress)
				tryAward(inviterId)
			end
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)

Players.PlayerRemoving:Connect(function(plr)
	-- optional: clear tiny state for leavers; keep progress ephemeral to this server
	pending[plr.UserId] = nil
end)

-- Client asks whether the reward is already claimed and current progress
GetInviteState.OnServerInvoke = function(plr)
	local uid = plr.UserId
	local rec = pending[uid]
	return {
		claimed = alreadyClaimed(uid),
		progress = rec and rec.progress or 0
	}
end
