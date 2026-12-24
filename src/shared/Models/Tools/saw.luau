-- A round toy saw, held by a pistol grip and a handle on its left side. The blade is a wheel of its own on every
-- tier: a cookie cutter, a gear, a ring of light, a sun, a snowflake and a galaxy.
local Kit = require(script.Parent.Parent.ToolKit)

local Y, HUB = 1.06, { 0, 1.0, -1.86 }

return function(tier: number): { any }
	local k = Kit.new(tier, {
		body = { 255, 128, 40 }, dark = { 92, 52, 122 }, trim = { 255, 246, 232 }, glow = { 70, 228, 255 }, glow2 = { 255, 226, 60 }, grip = { 58, 44, 92 },
	})
	k:tube({ 0, -0.08, 0 }, "y", 1.2, 0.42, "grip")
	k:tube({ 0, -0.64, 0 }, "y", 0.16, 0.6, "trim")
	k:box({ 0, 0.42, -0.3 }, { 0.2, 0.26, 0.16 }, "glow2")
	-- the motor
	k:tube({ 0, Y, 0.06 }, "x", 0.96, 1.16, "body")
	k:box({ 0, Y + 0.02, -0.3 }, { 0.9, 1, 0.7 }, "body")
	for _, s in { -1, 1 } do
		k:tube({ s * 0.5, Y, 0.06 }, "x", 0.12, 0.96, "trim")
		k:tube({ s * 0.56, Y, 0.06 }, "x", 0.12, 0.62, "glow")
		k:tube({ s * 0.62, Y, 0.06 }, "x", 0.1, 0.3, "dark")
		-- a fork that holds the hub on both sides
		k:box({ s * 0.36, HUB[2], -1.2 }, { 0.16, 0.42, 1.5 }, "dark")
		k:tube({ s * 0.4, HUB[2], HUB[3] }, "x", 0.18, 0.52, "trim")
		k:tube({ s * 0.48, HUB[2], HUB[3] }, "x", 0.12, 0.28, "glow2")
	end
	-- a side handle for the other hand, as on a real one
	k:tube({ -0.62, Y, -0.36 }, "x", 0.18, 0.46, "dark")
	k:tube({ -1.02, Y, -0.36 }, "x", 0.76, 0.3, "grip")
	k:tube({ -0.72, Y, -0.36 }, "x", 0.1, 0.52, "glow")
	k:ball({ -1.44, Y, -0.36 }, 0.44, "trim")
	-- the guard over the back of the blade
	for i = 0, 3 do
		local turn = math.rad(-62 + i * 26)
		k:box({ 0, HUB[2] + math.cos(turn) * 1.3, HUB[3] - math.sin(turn) * 1.3 }, { 0.44, 0.16, 0.64 }, if i % 2 == 0 then "body" else "trim", nil, { -math.deg(turn), 0, 0 })
	end
	if tier == 4 then
		for _, s in { -1, 1 } do
			k:shard({ s * 0.3, Y + 0.4, 0.3 }, { s * 0.6, 0.8, 0.8 }, 0.5, 0.26, if s < 0 then "glow" else "glow2", nil, true)
		end
	elseif tier == 3 then
		k:around({ 0, Y, 0.06 }, "x", 6, 0.6, { 0.22, 0.12, 0.3 }, "glow2", nil, 0)
	elseif tier == 5 then
		k:ball({ 0, Y + 0.38, 0.5 }, 0.3, "star")
		k:ball({ 0, Y, 0.68 }, 0.22, "glow2")
	end

	k.group = "blade"
	local teeth = ({ [0] = 10, 12, 12, 12, 8, 12 })[tier]
	k:tube(HUB, "x", 0.16, 1.9, if tier == 5 then "dark" elseif tier == 2 then "dark" else "trim", if tier == 4 then "Glass" elseif tier <= 1 or tier == 3 then "Metal" else nil)
	k:tube(HUB, "x", 0.2, 1.44, if tier == 0 then "body" elseif tier == 5 then "glow" else "body")
	k:tube(HUB, "x", 0.24, 1.18, if tier == 5 then "body" elseif tier == 0 then "trim" else "dark")
	k:tube(HUB, "x", 0.3, 0.62, if tier == 0 then "glow2" else "glow")
	k:tube(HUB, "x", 0.62, 0.24, "dark")
	k:around(HUB, "x", teeth, 0.98, { 0.3, 0.32, 0.18 }, if tier == 0 then { "glow", "trim" } else { "glow", "glow2" }, nil, 0)
	if tier == 4 then
		for i = 1, 8 do
			local turn = (i + 0.5) / 8 * math.pi * 2
			k:shard({ 0, HUB[2] + math.cos(turn) * 0.86, HUB[3] + math.sin(turn) * 0.86 }, { 0, math.cos(turn), math.sin(turn) }, 0.24, 0.16, "trim", "Glass")
		end
	elseif tier == 5 then
		for i = 0, 11 do -- two arms of stars
			local turn, far = (i // 2) * 0.5 + (i % 2) * math.pi, 0.36 + (i // 2) * 0.09
			for _, s in { -1, 1 } do
				k:box({ s * 0.13, HUB[2] + math.cos(turn) * far, HUB[3] + math.sin(turn) * far }, { 0.08, 0.14, 0.14 }, if i % 4 < 2 then "star" else "glow2", nil, { math.deg(turn), 0, 0 })
			end
		end
	elseif tier >= 1 then
		k:around(HUB, "x", 6, 0.44, { 0.2, 0.2, 0.28 }, if tier == 3 then "glow2" else "glow")
	end
	return k.list
end
