-- A fat little bomb that is far too happy about it, standing on its tail in the hand.
-- Stages add riveted straps, a lit core, a crown, crystals, then a ring of cubes.
-- Front is -Z, its nose is up. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local at = CFrame.new

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 255, 206, 50 }, second = { 246, 140, 36 }, trim = { 255, 248, 220 }, glow = { 124, 255, 91 }, glow2 = { 255, 74, 66 }, dark = { 44, 40, 62 },
	})
	k:tube("y", 1, 0.42, { 0, -0.1, 0 }, k.dark)
	k:tube("y", 0.12, 0.54, { 0, -0.58, 0 }, k.trim, k.hard)
	k:tube("y", 0.16, 0.8, { 0, 0.44, 0 }, k.trim, k.hard)

	k:group("bomb")
	-- the tail: four fins in a hoop
	k:tube("y", 0.4, 0.74, { 0, 0.78, 0 }, k.dark)
	for i = 0, 3 do
		k:put(CFrame.Angles(0, math.rad(45 + i * 90), 0) * at(0, 0.84, -0.62), { 0.13, 0.52, 0.62 }, k.second)
	end
	k:hoop(at(0, 0.72, 0), 0.92, 8, 0.12, 0.26, k.trim, k.hard)
	-- the body
	k:ball(1.62, { 0, 1.62, 0 }, k.second)
	k:tube("y", 0.7, 1.7, { 0, 1.92, 0 }, k.body)
	k:ball(1.7, { 0, 2.26, 0 }, k.body)
	k:tube("y", 0.14, 1.78, { 0, 1.58, 0 }, k.dark)
	k:tube("y", 0.07, 1.82, { 0, 1.58, 0 }, k.glow, "Neon")
	-- the nose lamp
	k:tube("y", 0.18, 0.78, { 0, 3.02, 0 }, k.dark)
	k:tube("y", 0.12, 0.6, { 0, 3.14, 0 }, k.trim, k.hard)
	k:ball(0.46, { 0, 3.28, 0 }, k.glow2, "Neon", { light = { 7, 1 } })
	-- the face
	k:both(function(s)
		k:eye(at(s * 0.31, 2.22, -0.8) * CFrame.Angles(0, math.rad(-18 * s), 0), 0.44, tier >= 2)
		k:box({ 0.46, 0.12, 0.14 }, { s * 0.33, 2.53, -0.84 }, k.dark, nil, { 0, -16 * s, 20 * s })
		-- a lit window onto the core
		k:tube("x", 0.14, 0.56, { s * 0.83, 2.02, 0 }, k.dark)
		k:tube("x", 0.18, 0.38, { s * 0.84, 2.02, 0 }, k.glow, "Neon")
	end)
	k:box({ 0.72, 0.26, 0.16 }, { 0, 1.86, -0.83 }, k.dark)
	k:box({ 0.62, 0.1, 0.18 }, { 0, 1.91, -0.84 }, k.WHITE)
	k:box({ 0.24, 0.08, 0.18 }, { 0.08, 1.78, -0.84 }, { 255, 110, 130 })
	-- the danger sign on its back
	k:tube("z", 0.1, 0.84, { 0, 2.02, 0.84 }, k.dark)
	for i = 0, 2 do
		k:put(at(0, 2.02, 0.9) * CFrame.Angles(0, 0, math.rad(i * 120)) * at(0, 0.22, 0), { 0.26, 0.24, 0.06 }, k.glow, "Neon")
	end

	if tier >= 1 then -- riveted straps
		for i = 1, 8 do
			k:put(CFrame.Angles(0, math.rad(i * 45 + 22.5), 0) * at(0, 1.4, -0.82), { 0.15, 0.15, 0.12 }, k.trim, k.hard)
		end
	end
	if tier >= 2 then -- the core shines through the seams
		for i = 0, 3 do
			k:put(CFrame.Angles(0, math.rad(45 + i * 90), 0) * at(0, 1.98, -0.83), { 0.09, 0.62, 0.1 }, k.glow, "Neon")
		end
	end
	if tier >= 3 then -- a crown round the lamp
		for i = 0, 5 do
			k:put(CFrame.Angles(0, math.rad(i * 60), 0) * at(0, 3.18, -0.44) * CFrame.Angles(math.rad(-12), 0, 0), { 0.26, 0.4, 0.1 }, k.trim, k.hard)
			k:put(CFrame.Angles(0, math.rad(i * 60), 0) * at(0, 3.42, -0.49), { 0.13, 0.13, 0.13 }, k.glow2, "Neon", "Ball")
		end
	end
	if tier >= 4 then
		k:gem(Vector3.new(0.6, 2.6, 0.32), Vector3.new(0.8, 0.8, 0.5), 0.6)
		k:gem(Vector3.new(-0.6, 2.64, 0.3), Vector3.new(-0.7, 1, 0.5), 0.72, k.glow2)
		k:gem(Vector3.new(0.05, 2.62, 0.72), Vector3.new(0.1, 0.8, 1), 0.6, k.glow2)
	end
	if tier >= 5 then
		k:orbit(at(0, 1.9, 0) * CFrame.Angles(math.rad(14), 0, math.rad(18)), 1.4, 10, 0.17)
	end
	return k.list
end
