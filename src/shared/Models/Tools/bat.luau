-- A plump slugger: a foam bat, a riveted steel one, a cage of light, a gold trophy, a crystal club
-- and a rocketing comet.
local Kit = require(script.Parent.Parent.ToolKit)

return function(tier: number): { any }
	local k = Kit.new(tier, {
		body = { 255, 142, 46 }, dark = { 204, 84, 26 }, trim = { 255, 244, 222 }, glow = { 80, 255, 214 }, glow2 = { 255, 226, 60 }, grip = { 74, 60, 178 },
	})
	k:handle(-1.4, 0.42, 0.36, 0.66)
	-- the neck swells into the barrel
	k:tube({ 0, 0.58, 0 }, "y", 0.34, 0.5, "trim")
	k:tube({ 0, 0.84, 0 }, "y", 0.3, 0.6, "body")
	k:tube({ 0, 1.1, 0 }, "y", 0.3, 0.74, "body")

	if tier == 4 then
		k:tube({ 0, 1.34, 0 }, "y", 0.2, 1, "trim")
		k:box({ 0, 2.3, 0 }, { 0.78, 1.8, 0.78 }, "body", "Glass")
		k:box({ 0, 2.3, 0 }, { 0.8, 1.7, 0.8 }, "body", "Glass", { 0, 45, 0 })
		k:tube({ 0, 2.3, 0 }, "y", 1.9, 0.6, "glow")
		for i = 0, 7 do
			local turn, up = i * 2.4, 1.62 + i * 0.2
			k:shard({ math.cos(turn) * 0.34, up, math.sin(turn) * 0.34 }, { math.cos(turn), 0.75, math.sin(turn) }, 0.42 + (i % 3) * 0.08, 0.24,
				if i % 2 == 0 then "glow2" else "glow", nil, true)
		end
		k:shard({ 0, 3.1, 0 }, { 0, 1, 0 }, 0.6, 0.5, "glow2", nil, true)
		return k.list
	elseif tier == 5 then
		k:tube({ 0, 1.34, 0 }, "y", 0.16, 0.96, "glow2")
		k:tube({ 0, 2.2, 0 }, "y", 1.6, 1, "body")
		k:ball({ 0, 3, 0 }, 1.12, "body")
		for i = 0, 11 do -- a galaxy winding up the barrel
			local turn, up = i * 0.72, 1.56 + i * 0.13
			k:box({ math.sin(turn) * 0.49, up, math.cos(turn) * 0.49 }, { 0.34, 0.16, 0.1 }, if i % 3 == 2 then "star" elseif i % 2 == 0 then "glow" else "glow2", nil, { 0, math.deg(turn), 0 })
		end
		k:tube({ 0, 2.98, 0 }, "y", 0.12, 1.22, "glow")
		k:star({ 0, 3.55, 0 }, "y", 0.5, 0.14, "star")
		k.group, k.name = "orbit", "Tier"
		k:around({ 0, 2.3, 0 }, "y", 14, 0.98, { 0.44, 0.12, 0.09 }, { "glow2", "glow" })
		k:ball({ 0.98, 2.3, 0 }, 0.32, "star")
		k:ball({ -0.98, 2.3, 0 }, 0.26, "glow2")
		return k.list
	end

	k:tube({ 0, 1.36, 0 }, "y", 0.3, 0.88, "body")
	k:tube({ 0, 2.3, 0 }, "y", 1.7, 1.02, "body")
	k:ball({ 0, 3.12, 0 }, 1.02, "body")
	k:tube({ 0, 1.56, 0 }, "y", 0.16, 1.1, "trim")
	k:tube({ 0, 3.06, 0 }, "y", 0.16, 1.1, "trim")
	k:tube({ 0, 1.74, 0 }, "y", 0.09, 1.08, "glow")
	k:tube({ 0, 2.88, 0 }, "y", 0.09, 1.08, "glow")
	for _, s in { -1, 1 } do
		k:ball({ 0, 2.32, s * 0.42 }, 0.46, if tier == 0 then "glow2" else "glow") -- a lamp on each side
	end
	if tier == 0 then
		k:tube({ 0, 3.6, 0 }, "y", 0.1, 0.5, "glow2")
	elseif tier == 1 then -- blunt studs, three rows
		for row = 0, 2 do
			k:around({ 0, 1.98 + row * 0.34, 0 }, "y", 6, 0.55, { 0.2, 0.2, 0.2 }, "trim", nil, 30 * (row % 2))
		end
		k:tube({ 0, 3.62, 0 }, "y", 0.12, 0.44, "glow")
	elseif tier == 2 then -- bars of light from band to band
		k:around({ 0, 2.31, 0 }, "y", 8, 0.53, { 0.14, 0.12, 0.98 }, { "glow", "glow2" }, nil, 22.5)
		k:tube({ 0, 3.6, 0 }, "y", 0.12, 0.6, "glow2")
	elseif tier == 3 then -- laurels, rubies and a crown
		k:around({ 0, 2.05, 0 }, "y", 8, 0.54, { 0.16, 0.12, 0.3 }, "trim")
		k:around({ 0, 2.58, 0 }, "y", 8, 0.54, { 0.16, 0.12, 0.3 }, "trim")
		k:around({ 0, 3.06, 0 }, "y", 6, 0.56, { 0.2, 0.14, 0.2 }, "glow2")
		k:around({ 0, 3.62, 0 }, "y", 5, 0.32, { 0.2, 0.14, 0.4 }, "trim")
		k:ball({ 0, 3.62, 0 }, 0.42, "glow2")
	end
	return k.list
end
