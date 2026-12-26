-- A ray gun out of a comic: a round body with a fin, rings that shrink toward the muzzle, and a ball
-- of lightning held between three prongs.
-- Stages add heat sinks, lit rings, a golden sweep, crystal prongs, then a cage of floating sparks.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local Y = 1.08
local at = CFrame.new

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 255, 206, 50 }, second = { 255, 122, 48 }, trim = { 255, 246, 226 }, glow = { 84, 208, 255 }, glow2 = { 255, 90, 206 }, dark = { 52, 40, 88 },
	})
	k:grip(0.62)
	k:box({ 0.12, 0.42, 0.12 }, { 0, 0.4, -0.46 }, k.glow2, "Neon", { 14, 0, 0 })
	-- a teardrop body
	k:ball(1.3, { 0, Y + 0.02, 0.1 }, k.body)
	k:tube("z", 0.7, 1.08, { 0, Y, -0.42 }, k.body)
	k:tube("z", 0.16, 1.2, { 0, Y, -0.78 }, k.trim, k.hard)
	k:tube("z", 0.5, 0.74, { 0, Y, 0.86 }, k.second)
	k:tube("z", 0.16, 0.86, { 0, Y, 1.12 }, k.trim, k.hard)
	k:tube("z", 0.2, 0.6, { 0, Y, 1.16 }, k.glow, "Neon")
	k:box({ 0.14, 0.7, 0.8 }, { 0, Y + 0.72, 0.5 }, k.second, nil, { -26, 0, 0 }) -- the fin
	-- a jar of lightning on each side
	k:both(function(s)
		k:tube("x", 0.14, 0.72, { s * 0.6, Y, 0.1 }, k.dark)
		k:tube("x", 0.18, 0.5, { s * 0.61, Y, 0.1 }, k.glow, "Neon")
		k:box({ 0.2, 0.36, 0.1 }, { s * 0.63, Y + 0.05, 0.1 }, k.WHITE, "Neon", { 28, 0, 0 })
	end)
	-- the barrel and its rings
	k:tube("z", 1.5, 0.32, { 0, Y, -1.5 }, k.dark)
	k:group("coils")
	for i = 0, 3 do
		local wide = 0.98 - i * 0.13
		k:tube("z", 0.14, wide, { 0, Y, -1.02 - i * 0.32 }, if i % 2 == 0 then k.second else k.trim)
		if tier >= 2 then
			k:tube("z", 0.06, wide + 0.06, { 0, Y, -1.02 - i * 0.32 }, if i % 2 == 0 then k.glow else k.glow2, "Neon")
		end
	end
	k:group(nil)
	-- three prongs hold the ball
	for i = 0, 2 do
		local turn = at(0, Y, 0) * CFrame.Angles(0, 0, math.rad(i * 120))
		k:put(turn * at(0, 0.3, -2.32) * CFrame.Angles(math.rad(24), 0, 0), { 0.13, 0.13, 0.52 }, k.trim, k.hard)
		k:put(turn * at(0, 0.43, -2.7), { 0.12, 0.12, 0.42 }, if tier >= 4 then k.glow2 else k.trim, if tier >= 4 then "Neon" else k.hard)
		k:put(turn * at(0, 0.42, -2.94), { 0.2, 0.2, 0.2 }, k.glow, "Neon", "Ball")
	end
	k:group("ball")
	k:ball(0.4, { 0, Y, -2.72 }, k.WHITE, "Neon", { light = { 8, 1 + tier * 0.1 } })
	k:ball(0.62, { 0, Y, -2.72 }, k.glow, "Neon", { clear = 0.5 })
	k:group(nil)

	if tier >= 1 then -- heat sinks
		for i = 0, 2 do
			k:box({ 0.72, 0.09, 0.4 }, { 0, Y - 0.5 - i * 0.0, -0.2 - i * 0.0 + (i - 1) * 0.52 }, k.trim, k.hard)
		end
	end
	if tier >= 3 then -- swept wings
		k:both(function(s)
			k:box({ 0.7, 0.1, 0.42 }, { s * 0.62, Y + 0.34, 0.82 }, k.trim, k.hard, { 0, s * -30, s * 24 })
			k:put(at(s * 0.94, Y + 0.49, 1.02), { 0.18, 0.18, 0.18 }, k.glow2, "Neon", "Ball")
		end)
	end
	if tier >= 4 then
		k:gem(Vector3.new(0.3, Y + 0.56, 0), Vector3.new(0.5, 1, 0.2), 0.6)
		k:gem(Vector3.new(-0.3, Y + 0.56, 0), Vector3.new(-0.5, 1, 0.2), 0.6, k.glow2)
		k:gem(Vector3.new(0, Y + 0.6, -0.3), Vector3.new(0, 1, -0.2), 0.5, k.glow2)
	end
	if tier >= 5 then
		k:orbit(at(0, Y, -2.72) * CFrame.Angles(math.rad(80), 0, 0), 0.86, 8, 0.13)
		k:orbit(at(0, Y, -1.5) * CFrame.Angles(math.rad(90), 0, 0), 0.92, 6, 0.12)
	end
	return k.list
end
