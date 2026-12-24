-- A toy mallet with a fat drum of a head. Every tier is another hammer: squeaky toy, piston, neon
-- drum, crowned gold, crystal cluster, and a planet with a ring.
local Kit = require(script.Parent.Parent.ToolKit)

local Y = 1.95 -- the middle of the head

return function(tier: number): { any }
	local k = Kit.new(tier, {
		body = { 255, 74, 84 }, dark = { 176, 34, 62 }, trim = { 255, 246, 232 }, glow = { 255, 214, 40 }, glow2 = { 60, 222, 255 }, grip = { 64, 92, 214 },
	})
	k:handle(-1.72, 0.62, 0.36, 0.62)
	k:tube({ 0, 0.86, 0 }, "y", 0.6, 0.46, "trim")
	k:tube({ 0, 1.06, 0 }, "y", 0.2, 0.7, "dark")
	k:tube({ 0, 0.68, 0 }, "y", 0.12, 0.62, "glow")

	if tier == 4 then -- shards bursting from a lit heart, flat at both striking ends
		k:ball({ 0, Y, 0 }, 1.5, "body", "Glass")
		k:ball({ 0, Y, 0 }, 1.1, "glow")
		for _, s in { -1, 1 } do
			k:tube({ 0, Y, s * 0.72 }, "z", 0.5, 1.25, "body")
			k:tube({ 0, Y, s * 1.02 }, "z", 0.16, 1.5, "trim")
			k:tube({ 0, Y, s * 1.2 }, "z", 0.24, 1.28, "glow2")
			k:shard({ 0, Y + 0.5, s * 0.5 }, { 0, 1, s * 0.5 }, 0.72, 0.36, "glow", nil, true)
			k:shard({ s * 0.5, Y + 0.2, 0.2 }, { s, 0.5, 0.35 }, 0.6, 0.32, "glow2", nil, true)
			k:shard({ s * 0.5, Y - 0.15, -0.25 }, { s, -0.25, -0.4 }, 0.5, 0.28, "trim", "Glass", true)
			k:shard({ s * 0.34, Y + 0.5, -0.1 }, { s * 0.6, 1, 0 }, 0.5, 0.26, "body", nil, true)
		end
		k:shard({ 0, Y + 0.55, 0 }, { 0, 1, 0 }, 0.95, 0.42, "glow2", nil, true)
		return k.list
	elseif tier == 5 then -- a planet between two star plates, with its ring and moons
		k:ball({ 0, Y, 0 }, 1.9, "body")
		for _, band in { { 0.34, 1.86 }, { -0.4, 1.8 } } do
			k:tube({ 0, Y + band[1], 0 }, "y", 0.14, band[2], "glow")
		end
		for _, s in { -1, 1 } do
			k:tube({ 0, Y, s * 0.86 }, "z", 0.36, 1.3, "dark")
			k:tube({ 0, Y, s * 1.06 }, "z", 0.16, 1.56, "trim")
			k:tube({ 0, Y, s * 1.2 }, "z", 0.2, 1.3, "dark")
			k:star({ 0, Y, s * 1.3 }, "z", 0.66, 0.1, "star")
			k:ball({ s * 0.8, Y + 0.32, -0.3 }, 0.3, "glow2")
			k:ball({ s * 0.84, Y - 0.24, 0.24 }, 0.22, "star")
		end
		k.group, k.name = "orbit", "Tier"
		k:around({ 0, Y, 0 }, "y", 20, 1.62, { 0.54, 0.2, 0.09 }, { "glow2", "glow" })
		k:ball({ 1.62, Y, 0 }, 0.42, "star")
		k:ball({ -1.62, Y, 0 }, 0.34, "glow2")
		return k.list
	end

	-- a drum with a soft pad at each end
	k:tube({ 0, Y, 0 }, "z", 1.3, 1.36, if tier == 0 then "glow2" else "body", if tier == 0 then "SmoothPlastic" else nil)
	for _, s in { -1, 1 } do
		k:tube({ 0, Y, s * 0.62 }, "z", 0.18, 1.5, if tier == 0 then "trim" else "dark")
		k:tube({ 0, Y, s * 0.94 }, "z", 0.5, 1.74, "body")
		k:tube({ 0, Y, s * 0.94 }, "z", 0.14, 1.84, if tier == 0 then "dark" else "glow")
		k:tube({ 0, Y, s * 1.24 }, "z", 0.16, 1.46, "trim")
		k:tube({ 0, Y, s * 1.33 }, "z", 0.08, 1, if tier == 3 then "glow2" else "glow")
		k:star({ s * 0.7, Y, 0 }, "x", 0.62, 0.12, "glow")
	end
	k:tube({ 0, Y + 0.72, 0 }, "y", 0.14, 0.56, "trim")
	k:ball({ 0, Y + 0.84, 0 }, 0.4, "glow")
	if tier == 1 then -- pistons down both sides
		for _, s in { -1, 1 } do
			for _, up in { -1, 1 } do
				k:tube({ s * 0.56, Y + up * 0.56, 0 }, "z", 1.24, 0.24, "trim")
				k:tube({ s * 0.56, Y + up * 0.56, 0 }, "z", 0.4, 0.34, "dark")
			end
		end
		k:around({ 0, Y, 1.24 }, "z", 8, 0.61, { 0.13, 0.13, 0.24 }, "dark")
		k:around({ 0, Y, -1.24 }, "z", 8, 0.61, { 0.13, 0.13, 0.24 }, "dark")
	elseif tier == 2 then -- light tubes round the drum
		k:around({ 0, Y, 0 }, "z", 8, 0.7, { 0.12, 0.12, 1.02 }, { "glow", "glow2" }, nil, 22.5)
		k:tube({ 0, Y, 0.36 }, "z", 0.08, 1.42, "glow2")
		k:tube({ 0, Y, -0.36 }, "z", 0.08, 1.42, "glow2")
	elseif tier == 3 then -- a crown on top, rubies round the pads
		k:tube({ 0, Y + 0.86, 0 }, "y", 0.26, 0.94, "body")
		k:around({ 0, Y + 1.12, 0 }, "y", 6, 0.4, { 0.22, 0.14, 0.4 }, "trim")
		k:around({ 0, Y + 1.36, 0 }, "y", 6, 0.4, { 0.18, 0.18, 0.18 }, "glow2")
		for _, s in { -1, 1 } do
			k:around({ 0, Y, s * 0.94 }, "z", 6, 0.94, { 0.22, 0.12, 0.22 }, "glow2", nil, 30)
		end
	end
	return k.list
end
