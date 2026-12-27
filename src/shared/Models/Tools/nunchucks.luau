-- Two fat sticks on a chain of three links: foam noodles, steel batons, light tubes, golden dragons'
-- tails, crystal wands and a pair of comets.
local Kit = require(script.Parent.Parent.ToolKit)

-- one stick, `mid` its middle; `out` is which way its free end points
local function stick(k: any, tier: number, mid: number, out: number)
	local function at(y: number): { number }
		return { 0, mid + out * y, 0 }
	end
	-- the capped end the chain is on, and the free end
	k:tube(at(-0.84), "y", 0.2, 0.5, "trim")
	if tier == 4 then
		k:box(at(-0.04), { 0.36, 1.44, 0.36 }, "body", "Glass")
		k:box(at(-0.04), { 0.37, 1.4, 0.37 }, "body", "Glass", { 0, 45, 0 })
		k:tube(at(0), "y", 1.42, 0.26, "glow")
		k:tube(at(0.66), "y", 0.12, 0.6, "trim")
		k:shard(at(0.7), { 0, out, 0 }, 0.3, 0.34, "glow2", nil, true)
		for i = 0, 2 do
			local turn = i * 2.1
			k:shard({ math.cos(turn) * 0.16, mid + out * 0.66, math.sin(turn) * 0.16 }, { math.cos(turn), out * 0.8, math.sin(turn) }, 0.26, 0.17, "glow", nil, true)
		end
		return
	end
	k:tube(at(-0.02), "y", 1.5, 0.44, "body")
	k:tube(at(-0.62), "y", 0.08, 0.52, "glow")
	if tier == 5 then
		for i = 0, 6 do
			local turn = i * 0.95
			k:box({ math.sin(turn) * 0.21, mid + (i - 3) * 0.17, math.cos(turn) * 0.21 }, { 0.2, 0.12, 0.09 }, if i % 2 == 0 then "glow" else "glow2", nil, { 0, math.deg(turn), 0 })
		end
		k:ball(at(0.72), 0.66, "glow2")
		k:tube(at(0.72), "y", 0.1, 0.84, "glow")
		k:ball(at(1.02), 0.26, "star")
		return
	end
	for _, y in { -0.36, 0, 0.36 } do
		k:tube(at(y), "y", if tier == 1 then 0.16 else 0.1, 0.51, if tier == 2 then "glow" elseif tier == 0 and y == 0 then "glow2" else "dark")
	end
	if tier == 2 then
		for _, y in { -0.18, 0.18, 0.54 } do
			k:tube(at(y), "y", 0.1, 0.51, "glow2")
		end
	elseif tier == 3 then
		k:around(at(0.18), "y", 4, 0.23, { 0.14, 0.1, 0.14 }, "glow2")
		k:around(at(-0.18), "y", 4, 0.23, { 0.14, 0.1, 0.14 }, "glow2")
	end
	k:ball(at(0.72), if tier == 0 then 0.62 else 0.6, if tier == 0 then "glow" else "trim")
	k:tube(at(0.66), "y", 0.1, 0.68, if tier == 0 then "trim" else "glow")
	if tier == 1 then
		k:tube(at(1), "y", 0.12, 0.24, "glow")
	elseif tier == 3 then
		k:around(at(0.86), "y", 4, 0.24, { 0.14, 0.12, 0.3 }, "body")
		k:ball(at(1), 0.24, "glow2")
	end
end

return function(tier: number): { any }
	local k = Kit.new(tier, {
		body = { 64, 214, 116 }, dark = { 30, 148, 84 }, trim = { 255, 246, 232 }, glow = { 255, 92, 176 }, glow2 = { 255, 226, 60 }, grip = { 30, 148, 84 },
	})
	stick(k, tier, 0, -1)
	-- links, each turned a quarter from the last
	local metal = if tier >= 2 then "glow" else "trim"
	for i, y in { 1.13, 1.43, 1.73 } do
		k.group = "link" .. i
		local across = i % 2 == 1
		for _, s in { -1, 1 } do
			k:box(if across then { s * 0.12, y, 0 } else { 0, y, s * 0.12 }, { 0.1, 0.36, 0.1 }, metal)
			k:box({ 0, y + s * 0.17, 0 }, if across then { 0.32, 0.1, 0.1 } else { 0.1, 0.1, 0.32 }, if tier >= 2 and i == 2 then "glow2" else metal)
		end
	end
	k.group = "stick"
	stick(k, tier, 2.85, 1)
	return k.list
end
