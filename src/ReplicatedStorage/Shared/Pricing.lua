local M = {}

local BASE = 10
local GROWTH = (50000000 / BASE)^(1/59)

function M.petPrice(level, mut)
	local lv = math.clamp(level or 1, 1, 60)
	local v = BASE * (GROWTH^(lv - 1))
	if mut then v = v * 2 end
	return math.floor(v + 0.5)
end

return M