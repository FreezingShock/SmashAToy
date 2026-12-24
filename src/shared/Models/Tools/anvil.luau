-- A cartoon anvil on a carrying bar. The one that lands is the same shape, much bigger.
-- Stages add rivets, lit cracks, a gold crown, crystals, then a ring of cubes.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local at = CFrame.new

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 96, 104, 152 }, second = { 66, 70, 112 }, trim = { 214, 222, 246 }, glow = { 255, 150, 50 }, glow2 = { 255, 214, 80 }, dark = { 40, 40, 64 },
	})
	-- the bar and two links up to the anvil
	k:tube("x", 1.7, 0.32, { 0, 0, 0 }, { 176, 112, 66 })
	k:both(function(s)
		k:tube("x", 0.14, 0.46, { s * 0.84, 0, 0 }, k.trim, k.hard)
		k:box({ 0.14, 0.8, 0.3 }, { s * 0.68, 0.4, 0 }, k.trim, k.hard)
	end)

	k:group("anvil")
	-- a stepped foot, a waist and a wide face
	k:box({ 1.6, 0.26, 1.7 }, { 0, 0.88, 0 }, k.second)
	k:box({ 1.28, 0.24, 1.36 }, { 0, 1.12, 0 }, k.body)
	k:box({ 0.72, 0.5, 0.8 }, { 0, 1.42, 0 }, k.second)
	k:box({ 1, 0.22, 1.2 }, { 0, 1.7, 0 }, k.body)
	k:box({ 1.26, 0.56, 1.9 }, { 0, 2.06, 0.2 }, k.body)
	k:box({ 1.34, 0.14, 1.98 }, { 0, 2.38, 0.2 }, k.trim, "Metal")
	-- the horn, thinner step by step and lifting at the end
	for i = 0, 3 do
		k:tube("z", 0.34, 0.66 - i * 0.15, { 0, 2.06 + i * 0.05, -0.88 - i * 0.27 }, if i % 2 == 0 then k.body else k.second)
	end
	k:ball(0.24, { 0, 2.22, -1.88 }, k.trim, "Metal")
	-- a badge on both sides: this is heavy
	k:both(function(s)
		k:tube("x", 0.1, 0.5, { s * 0.64, 2.05, 0.3 }, k.dark)
		k:put(at(s * 0.68, 2.05, 0.3) * CFrame.Angles(0, math.rad(90), 0), { 0.24, 0.24, 0.08 }, k.glow2, "Neon")
		k:put(at(s * 0.68, 2.05, 0.3) * CFrame.Angles(0, math.rad(90), math.rad(45)), { 0.24, 0.24, 0.1 }, k.glow2, "Neon")
	end)
	-- a warning band on the foot
	for i = -2, 2 do
		k:box({ 1.64, 0.14, 0.18 }, { 0, 0.88, i * 0.34 }, if tier >= 2 then k.glow else k.glow2, if tier >= 2 then "Neon" else nil)
	end

	if tier >= 1 then
		for _, x in { -0.5, 0.5 } do
			for _, z in { -0.62, 1.02 } do
				k:tube("y", 0.12, 0.22, { x, 2.46, z }, k.dark)
			end
		end
	end
	if tier >= 2 then -- it is hot inside
		k:both(function(s)
			k:box({ 0.08, 0.12, 0.62 }, { s * 0.62, 2.12, -0.38 }, k.glow, "Neon", { 35, 0, 0 })
			k:box({ 0.08, 0.12, 0.4 }, { s * 0.62, 1.96, 0.88 }, k.glow, "Neon", { -40, 0, 0 })
			k:box({ 0.08, 0.34, 0.12 }, { s * 0.36, 1.42, 0.14 }, k.glow, "Neon", { 20, 0, 0 })
		end)
		k.list[#k.list].light = { 7, 0.9 }
	end
	if tier == 3 or tier == 5 then -- a crown
		for i = 0, 5 do
			local turn = at(0, 2.6, 0.2) * CFrame.Angles(0, math.rad(i * 60), 0)
			k:put(turn * at(0, 0.02, -0.4), { 0.4, 0.34, 0.1 }, k.STAR, "Metal")
			k:put(turn * at(0, 0.26, -0.4), { 0.15, 0.15, 0.15 }, k.glow2, "Neon", "Ball")
		end
	end
	if tier == 4 then
		k:gem(Vector3.new(0, 2.44, 0.4), Vector3.new(0, 1, 0.1), 0.95)
		k:gem(Vector3.new(0.4, 2.42, 0.7), Vector3.new(0.6, 1, 0.4), 0.62, k.glow2)
		k:gem(Vector3.new(-0.4, 2.42, 0.1), Vector3.new(-0.6, 1, -0.2), 0.62, k.glow2)
	end
	if tier >= 5 then
		k:orbit(at(0, 1.66, 0.1) * CFrame.Angles(math.rad(10), 0, math.rad(14)), 1.32, 10, 0.18)
	end
	return k.list
end
