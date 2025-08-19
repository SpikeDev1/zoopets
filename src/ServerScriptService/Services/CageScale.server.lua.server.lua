local CagesFolder = workspace:WaitForChild("Cages")

local function cageScaleForLevel(lv)
	lv = math.clamp(lv, 1, 20)
	return 0.2 + ((lv-1)/(20-1)) * (1 - 0.2)
end

local function beginExclude(cage: Instance)
	local temp = workspace:FindFirstChild("NoScaleTemp") or Instance.new("Folder", workspace)
	temp.Name = "NoScaleTemp"
	local out = {}

	for _,d in ipairs(cage:GetDescendants()) do
		if d.Name == "FloorButton" or d:GetAttribute("NoScale") == true then
			local rec = {inst = d, parent = d.Parent, cf = nil}
			if d:IsA("Model") then
				rec.cf = d:GetPivot()
			elseif d:IsA("BasePart") then
				rec.cf = d.CFrame
			end
			table.insert(out, rec)
			d.Parent = temp
		end
	end
	return out
end

local function endExclude(list)
	for _,r in ipairs(list) do
		if r.inst then
			r.inst.Parent = r.parent
			if r.cf then
				if r.inst:IsA("Model") then
					r.inst:PivotTo(r.cf)
				elseif r.inst:IsA("BasePart") then
					r.inst.CFrame = r.cf
				end
			end
		end
	end
end

local function scaleCage(cage: Instance)
	if not (cage:IsA("Model") and cage.ScaleTo) then return end
	local f = cageScaleForLevel(cage:GetAttribute("Level") or 1)
	local excl = beginExclude(cage)
	cage:ScaleTo(f)
	endExclude(excl)
end

local function hook(cage: Instance)
	if not cage:IsA("Model") then return end
	scaleCage(cage)
	cage:GetAttributeChangedSignal("Level"):Connect(function()
		scaleCage(cage)
	end)
end

for _,c in ipairs(CagesFolder:GetChildren()) do hook(c) end
CagesFolder.ChildAdded:Connect(hook)
