-- A fat toy drill, held by a pistol grip under its middle and a handle on its left side. The bit is a cone with
-- a lit spiral that seems to climb as it turns.
local Kit = require(script.Parent.Parent.ToolKit)

local Y = 1.06 -- the middle of the barrel, clear of the arm behind the grip

return function(tier: number): { any }
	local k = Kit.new(tier, {
		body = { 60, 200, 124 }, dark = { 26, 108, 84 }, trim = { 255, 246, 232 }, glow = { 255, 206, 40 }, glow2 = { 255, 92, 80 }, grip = { 44, 52, 84 },
	})
	-- grip and trigger
	k:tube({ 0, -0.08, 0 }, "y", 1.2, 0.42, "grip")
	k:tube({ 0, -0.64, 0 }, "y", 0.16, 0.6, "trim")
	k:box({ 0, 0.42, -0.3 }, { 0.2, 0.26, 0.16 }, "glow2")
	-- barrel, rounded at the back
	k:tube({ 0, Y, -0.1 }, "z", 1.2, 1.12, "body")
	k:ball({ 0, Y, 0.48 }, 1.1, "body")
	k:tube({ 0, Y, 0.46 }, "z", 0.14, 1.22, "trim")
	k:tube({ 0, Y, -0.66 }, "z", 0.2, 1.26, "trim")
	k:tube({ 0, Y, -0.8 }, "z", 0.14, 1.06, "glow")
	k:tube({ 0, Y, 1.02 }, "z", 0.12, 0.46, "glow")
	-- lit windows on the sides
	for _, s in { -1, 1 } do
		k:tube({ s * 0.54, Y, -0.1 }, "x", 0.12, 0.62, "dark")
		k:tube({ s * 0.58, Y, -0.1 }, "x", 0.12, 0.42, "glow")
	end
	-- a side handle for the other hand, as on a real one
	k:tube({ -0.62, Y, -0.36 }, "x", 0.18, 0.46, "dark")
	k:tube({ -1.02, Y, -0.36 }, "x", 0.76, 0.3, "grip")
	k:tube({ -0.72, Y, -0.36 }, "x", 0.1, 0.52, "glow")
	k:ball({ -1.44, Y, -0.36 }, 0.44, "trim")

	if tier == 1 then
		k:around({ 0, Y, 0.18 }, "z", 6, 0.56, { 0.3, 0.14, 0.26 }, "trim", nil, 30)
	elseif tier == 2 then
		k:around({ 0, Y, -0.1 }, "z", 6, 0.56, { 0.12, 0.1, 0.84 }, { "glow2", "glow" }, nil, 30)
	elseif tier == 3 then
		k:around({ 0, Y, -0.66 }, "z", 6, 0.63, { 0.2, 0.14, 0.24 }, "glow2", nil, 30)
		k:around({ 0, Y, 0.46 }, "z", 6, 0.61, { 0.2, 0.14, 0.18 }, "glow2", nil, 30)
	elseif tier == 4 then
		for i, s in { -1, 1, -1, 1 } do
			local back = if i > 2 then 0.75 else 0.35
			k:shard({ s * 0.36, Y + 0.24, back }, { s * 0.8, 0.45, 1 }, 0.36, 0.24, if i > 2 then "glow2" else "glow", nil, true)
		end
	elseif tier == 5 then
		k:ball({ 0.3, Y + 0.34, 0.66 }, 0.22, "star")
		k:ball({ -0.36, Y + 0.2, 0.74 }, 0.16, "glow2")
		k:ball({ -0.1, Y - 0.32, 0.86 }, 0.18, "star")
		k.group, k.name = "orbit", "Tier"
		k:around({ 0, Y, 0.1 }, "z", 14, 1.02, { 0.46, 0.09, 0.14 }, { "glow2", "glow" })
		k:ball({ 0, Y + 1.02, 0.1 }, 0.28, "star")
		k:ball({ 0, Y - 1.02, 0.1 }, 0.28, "star")
		k.name = nil
	end

	k.group = "bit"
	k:tube({ 0, Y, -0.96 }, "z", 0.3, 0.8, "dark")
	local cone = if tier == 4 then "trim" elseif tier == 5 then "body" else "trim"
	for i = 0, 5 do
		k:tube({ 0, Y, -1.22 - i * 0.28 }, "z", 0.3, 0.86 - i * 0.14, cone, if tier <= 1 or tier == 3 then "Metal" else nil)
	end
	for i = 0, 11 do
		local along = i / 11
		local far, turn = 0.42 - along * 0.35, i * 0.86
		k:box({ math.sin(turn) * far, Y + math.cos(turn) * far, -1.14 - along * 1.5 }, { 0.36 - along * 0.2, 0.16, 0.2 },
			if tier >= 2 and i % 2 == 1 then "glow2" else "glow", nil, { 0, 0, -math.deg(turn) })
	end
	k:shard({ 0, Y, -2.7 }, { 0, 0, -1 }, 0.3, 0.14, "glow")
	return k.list
end
