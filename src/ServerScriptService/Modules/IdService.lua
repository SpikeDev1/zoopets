local HttpService=game:GetService("HttpService")
local M={}
function M.new(prefix)
	local g=HttpService:GenerateGUID(false)
	return (prefix and (prefix.."_") or "")..g
end
return M