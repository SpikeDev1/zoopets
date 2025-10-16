local M={}
M.WEIGHT={Grow1=6,Grow2=3,Mut=1}
M.INTERVAL=5
M.AUTO_RADIUS=8
M.HOLD=1.2
M.DEFAULT_CAP=5
M.CHECK_STEP=0.08
M.DMG=134 --134
M.RANGE=6
M.COS45=math.cos(math.rad(45))
M.ATK_CD=0.05
M.KNOCK_V=70
M.KNOCK_VY=30
M.ATTACK_ANIM_R15="rbxassetid://522635514"
M.ATTACK_ANIM_R6="rbxassetid://121344201336173"
M.ATTACK_ANIM_SPEED=3
M.STUN_DURATION=1
M.KNOCK_DIST=20
M.KNOCK_SPEED_H = 70
M.STUN_RAGDOLL_DELAY = 0
M.KNOCK_POWER = 1.0
M.FALL_ANIM_R15 = "rbxassdetid://913384386"
M.FALL_ANIM_R6  = "rbxassetid://180436148"
M.KNOCK_SPIN_MIN = 90
M.KNOCK_SPIN_MAX = 180
M.KNOCK_TILT_POWER = 1
M.BATTLE_RADIUS = 50
M.START_MONEY = 20
M.SFX = {
	PICKUP  = {id="rbxassetid://7109757838",        vol=1},
	STUN    = {id="rbxassetid://9114395530",        vol=1},
	BUTTON  = {id="rbxassetid://452267918",         vol=0.6},
	FEED    = {id="rbxassetid://112485797063762",   vol=1},
	UPGRADE = {id="rbxassetid://89481514209130",    vol=1},
	SELL    = {id="rbxassetid://14810387808",       vol=1},
	HIT     = {id="rbxassetid://1489924400",        vol=0.75},
}
M.SFX_DEFAULT_VOL = 1
M.SFX_MAX_DIST    = 160
M.DROP_LOCK_SEC = 2.5  -- stunned player can’t re-pick their own drops for this long
M.DROP_ANY_LOCK_SEC = 0.35     -- NEW: brief delay for everyone so items are visible
M.HITS_TO_KO = 3     -- set to 2 if you want two-hit KO while testing
M.REGEN_DISABLE = true
M.CONE_DEG = 76

return M