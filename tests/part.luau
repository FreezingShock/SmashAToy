-- A slow suite cut into parts that tools/test.sh runs side by side. PART=2/3 runs every third
-- piece, starting at the second; with no PART the suite runs whole. Every piece is in exactly one
-- part, whatever the count.
local process = require("@lune/process")

local k, n = string.match(process.env.PART or "", "^(%d+)/(%d+)$")

return function(piece: number): boolean
	return n == nil or (piece - 1) % tonumber(n) == tonumber(k) - 1
end
