-- StarterPlayerScripts/PetRespawnUI.client.lua
-- Shows "Next Pet in X sec" above a cage while a respawn timer is active.

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local RS          = game:GetService("ReplicatedStorage")
local plr         = Players.LocalPlayer

local Remotes     = RS:WaitForChild("Remotes")
local RespawnEv   = Remotes:FindFirstChild("CageRespawnSync") -- optional, server may create it

local CagesFolder = workspace:WaitForChild("Cages")

local MAX_DIST    = 60     -- distance culling
local TEXT_COLOR  = Color3.fromRGB(0,0,0)

-- state: cage -> { gui=BillboardGui, up=RBXScriptConnection, hb=RBXScriptConnection }
local active = {}

local function hrpPosition()
	local char = plr.Character
	local hrp  = char and char:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position or nil
end

local function cagePart(cage: Instance)
	if not cage or not cage.Parent then return nil end
	if cage:IsA("Model") and cage.PrimaryPart then return cage.PrimaryPart end
	if cage:IsA("Model") then
		return cage:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function makeBillboard(cage: Instance)
	local bb = Instance.new("BillboardGui")
	bb.Name = "NextPetBillboard"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.new(0, 180, 0, 32)
	bb.StudsOffset = Vector3.new(0, 6.5, 0)
	bb.Enabled = true
	bb.ResetOnSpawn = false
	bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Text"
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.TextColor3 = TEXT_COLOR
	lbl.Text = ""
	lbl.Parent = bb

	local ador = cagePart(cage)
	bb.Adornee = ador
	bb.Parent = plr:WaitForChild("PlayerGui") -- local-only UI

	return bb
end

local function destroyTimer(cage: Instance)
	local rec = active[cage]
	if not rec then return end
	if rec.up then rec.up:Disconnect() end
	if rec.hb then rec.hb:Disconnect() end
	if rec.gui then rec.gui:Destroy() end
	active[cage] = nil
end

local function startTimer(cage: Instance, whenAbs: number)
	if not cage or not cage.Parent or type(whenAbs) ~= "number" then return end

	-- Reuse if exists
	local rec = active[cage]
	if not rec then
		rec = { gui = makeBillboard(cage) }
		active[cage] = rec
	else
		-- ensure Adornee still correct
		rec.gui.Adornee = cagePart(cage)
	end

	local gui = rec.gui
	local label = gui:FindFirstChild("Text")
	local cageRef = cage

	-- Update text every frame
	if rec.hb then rec.hb:Disconnect() end
	rec.hb = RunService.Heartbeat:Connect(function()
		if not cageRef or not cageRef.Parent then
			destroyTimer(cageRef)
			return
		end
		local now = workspace:GetServerTimeNow()
		local left = math.ceil(whenAbs - now)

		-- distance culling
		local myPos = hrpPosition()
		local cp    = cagePart(cageRef)
		local distOK = true
		if myPos and cp then
			distOK = (myPos - cp.Position).Magnitude <= MAX_DIST
		end
		gui.Enabled = distOK

		if left <= 0 then
			-- done
			destroyTimer(cageRef)
			return
		end

		if label then
			label.Text = ("Next Pet in %d sec"):format(left)
		end
	end)

	-- Keep billboard anchored to cage primarypart if it changes
	if rec.up then rec.up:Disconnect() end
	rec.up = cage:GetPropertyChangedSignal("PrimaryPart"):Connect(function()
		local ador = cagePart(cage)
		if active[cage] and active[cage].gui then
			active[cage].gui.Adornee = ador
		end
	end)
end

-- Read attribute and legacy NumberValue, prefer attribute
local function refreshFromCage(cage: Instance)
	if not cage or not cage.Parent then return end
	local whenAttr = cage:GetAttribute("PetRespawnAt")
	if typeof(whenAttr) == "number" and whenAttr > workspace:GetServerTimeNow() then
		startTimer(cage, whenAttr)
		return
	end

	-- legacy fallback (NumberValue)
	local nv = cage:FindFirstChild("NextPetAt")
	if nv and nv:IsA("NumberValue") and nv.Value > workspace:GetServerTimeNow() then
		startTimer(cage, nv.Value)
		return
	end

	-- Nothing active
	destroyTimer(cage)
end

-- Monitor current cages
for _, cage in ipairs(CagesFolder:GetChildren()) do
	if cage:IsA("Model") then
		-- attribute change
		cage:GetAttributeChangedSignal("PetRespawnAt"):Connect(function()
			refreshFromCage(cage)
		end)
		-- legacy NumberValue added/changed
		cage.ChildAdded:Connect(function(ch)
			if ch.Name == "NextPetAt" and ch:IsA("NumberValue") then
				refreshFromCage(cage)
				ch.Changed:Connect(function()
					refreshFromCage(cage)
				end)
			end
		end)
		-- initial read
		refreshFromCage(cage)
	end
end

-- New cages later
CagesFolder.ChildAdded:Connect(function(cage)
	if not cage:IsA("Model") then return end
	cage:GetAttributeChangedSignal("PetRespawnAt"):Connect(function()
		refreshFromCage(cage)
	end)
	cage.ChildAdded:Connect(function(ch)
		if ch.Name == "NextPetAt" and ch:IsA("NumberValue") then
			refreshFromCage(cage)
			ch.Changed:Connect(function()
				refreshFromCage(cage)
			end)
		end
	end)
	task.defer(function() refreshFromCage(cage) end)
end)

-- Remote push (optional but instant)
if RespawnEv then
	RespawnEv.OnClientEvent:Connect(function(cage, whenOrNil)
		if typeof(cage) ~= "Instance" or not cage.Parent then return end
		if whenOrNil == nil then
			destroyTimer(cage)
		elseif typeof(whenOrNil) == "number" then
			startTimer(cage, whenOrNil)
		end
	end)
end

-- Cleanup if cage removed
CagesFolder.ChildRemoved:Connect(function(cage)
	if active[cage] then destroyTimer(cage) end
end)
