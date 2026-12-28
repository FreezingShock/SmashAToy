-- A shark of a rocket launcher: a fat tube with eyes and teeth, the rocket's nose in its mouth.
-- Stages add rails, lit coils, golden fins and a crown star, crystals, then side pods and orbiting cubes.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local Y = 1.18 -- the middle of the tube
local at = CFrame.new

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 58, 176, 214 }, second = { 30, 108, 186 }, trim = { 255, 244, 224 }, glow = { 255, 150, 44 }, glow2 = { 255, 226, 90 }, dark = { 38, 42, 70 },
	})
	k:grip(0.62)
	k:box({ 0.12, 0.44, 0.12 }, { 0, 0.36, -0.46 }, k.glow, "Neon", { 14, 0, 0 }) -- the trigger
	k:box({ 0.36, 0.7, 0.36 }, { 0, 0.3, -1.12 }, k.dark) -- the front grip
	k:box({ 0.44, 0.14, 0.44 }, { 0, -0.06, -1.12 }, k.trim, k.hard)
	-- the tube, wider at both ends
	k:tube("z", 3, 1.16, { 0, Y, -0.1 }, k.body)
	k:tube("z", 0.5, 1.4, { 0, Y, -1.68 }, k.second)
	k:tube("z", 0.16, 1.52, { 0, Y, -1.9 }, k.trim, k.hard)
	k:tube("z", 0.2, 1.24, { 0, Y, -1.93 }, k.glow, "Neon")
	k:tube("z", 0.24, 1.04, { 0, Y, -1.95 }, k.dark)
	k:tube("z", 0.22, 1.26, { 0, Y, 0.55 }, k.trim, k.hard)
	k:tube("z", 0.34, 1.3, { 0, Y, 1.46 }, k.second)
	k:tube("z", 0.3, 1.42, { 0, Y + 0.02, 1.7 }, k.dark)
	k:tube("z", 0.34, 1.14, { 0, Y + 0.02, 1.72 }, k.glow, "Neon")
	k:tube("z", 0.38, 0.8, { 0, Y + 0.02, 1.74 }, k.dark)
	-- a pale belly, eyes and a grin
	k:box({ 0.7, 0.2, 1.9 }, { 0, Y - 0.52, -0.3 }, k.trim)
	k:both(function(s)
		k:eye(at(s * 0.62, Y + 0.24, -1.16) * CFrame.Angles(0, math.rad(-90 * s), 0), 0.46, tier >= 2)
		k:box({ 0.12, 0.12, 0.52 }, { s * 0.66, Y + 0.52, -1.14 }, k.dark, nil, { 16, 0, s * -20 })
		for i = 0, 2 do
			k:box({ 0.12, 0.2, 0.2 }, { s * 0.58, Y - 0.2, -1.28 + i * 0.26 }, k.WHITE, nil, { 45, 0, 0 })
		end
		-- fins at the back
		k:box({ 0.5, 0.12, 0.72 }, { s * 0.78, Y, 1.1 }, k.glow2, if tier >= 2 then "Neon" else nil, { 0, s * -22, 0 })
	end)
	k:box({ 0.12, 0.62, 0.78 }, { 0, Y + 0.78, 1 }, k.glow2, if tier >= 2 then "Neon" else nil, { -22, 0, 0 })
	-- the sight
	k:box({ 0.2, 0.34, 0.5 }, { 0, Y + 0.68, -0.4 }, k.dark)
	k:tube("z", 0.86, 0.42, { 0, Y + 0.98, -0.42 }, k.second)
	k:tube("z", 0.1, 0.5, { 0, Y + 0.98, -0.82 }, k.trim, k.hard)
	k:tube("z", 0.12, 0.32, { 0, Y + 0.98, -0.84 }, k.glow, "Neon")
	-- the rocket waiting in the mouth
	k:group("nose")
	k:tube("z", 0.5, 0.8, { 0, Y, -2.02 }, k.trim)
	k:ball(0.8, { 0, Y, -2.28 }, { 240, 62, 74 })
	k:ball(0.3, { 0, Y, -2.68 }, k.glow, "Neon")
	k:group(nil)

	if tier >= 1 then -- rails with bolts
		k:both(function(s)
			k:tube("z", 1.5, 0.2, { s * 0.64, Y - 0.12, 0 }, k.trim, k.hard)
			k:box({ 0.22, 0.3, 0.2 }, { s * 0.64, Y - 0.12, 0.72 }, k.dark)
			k:box({ 0.22, 0.3, 0.2 }, { s * 0.64, Y - 0.12, -0.62 }, k.dark)
		end)
	end
	if tier >= 2 then -- coils that light the tube
		for i = 0, 2 do
			k:tube("z", 0.09, 1.23, { 0, Y, -0.42 + i * 0.32 }, if i == 1 then k.glow2 else k.glow, "Neon")
		end
		k.list[#k.list].light = { 7, 0.8 }
	end
	if tier >= 3 then -- a star on the back fin and swept wings
		k:star(at(0, Y + 1.24, 1.16), 0.34)
		k:both(function(s)
			k:box({ 0.46, 0.1, 0.4 }, { s * 0.8, Y + 0.16, 1.14 }, k.trim, k.hard, { 0, s * -34, s * 18 })
		end)
	end
	if tier >= 4 then -- crystals out of its back
		k:gem(Vector3.new(0.2, Y + 0.55, 0.3), Vector3.new(0.4, 1, 0.5), 0.7)
		k:gem(Vector3.new(-0.24, Y + 0.52, 0.12), Vector3.new(-0.7, 1, 0.3), 0.55, k.glow2)
		k:gem(Vector3.new(0.5, Y + 0.3, 0.32), Vector3.new(1, 0.6, 0.4), 0.45, k.glow2)
	end
	if tier >= 5 then -- a small tube on each side, and a ring of cubes
		k:both(function(s)
			k:tube("z", 1.1, 0.42, { s * 0.92, Y - 0.12, -0.5 }, k.second)
			k:tube("z", 0.14, 0.5, { s * 0.92, Y - 0.12, -1.06 }, k.trim, k.hard)
			k:tube("z", 0.18, 0.34, { s * 0.92, Y - 0.12, -1.08 }, k.glow2, "Neon")
		end)
		k:orbit(at(0, Y, -1.5) * CFrame.Angles(math.rad(76), 0, 0), 1.12, 9, 0.15)
	end
	return k.list
end
