local RS=game:GetService("ReplicatedStorage")
local remotes=RS:FindFirstChild("Remotes") or Instance.new("Folder",RS)
remotes.Name="Remotes"
local function ensure(name)
	local ev=remotes:FindFirstChild(name)
	if not ev then ev=Instance.new("RemoteEvent"); ev.Name=name; ev.Parent=remotes end
	return ev
end


ensure("PickupStart")
ensure("PickupCancel")
ensure("InventorySync")
ensure("AttackRequest"); 
ensure("TestDamage")
ensure("PlayFall")
ensure("PlayAttackAnim")
ensure("ClientKnock")
ensure("ShowCageMenu")
ensure("HideCageMenu")
ensure("FeedRequest")
ensure("SellPet")
ensure("MoneySync")
ensure("UpgradeCage")
ensure("CageUpgraded")