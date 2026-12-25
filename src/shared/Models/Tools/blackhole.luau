-- A black hole on a stick: a cradle of claws holds up a ball of nothing with a disc of light round it.
-- The disc is thin rings that run from white-hot to blue, as gas falling into a real one does; its
-- outer rings take the stage's colors. Stages add a cage, more claws, gems, jets and little planets.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local Y = 2.2 -- the middle of the hole
local at = CFrame.new
local TILT = CFrame.Angles(math.rad(-20), 0, math.rad(12))

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 98, 74, 206 }, second = { 60, 44, 140 }, trim = { 255, 226, 150 }, glow = { 186, 100, 255 }, glow2 = { 80, 196, 255 }, dark = { 32, 26, 62 },
	})
	local big = 0.8 + tier * 0.05
	-- the stick
	k:tube("y", 1.5, 0.4, { 0, 0, 0 }, k.dark)
	k:tube("y", 0.12, 0.5, { 0, 0.3, 0 }, k.trim, k.hard)
	k:tube("y", 0.12, 0.5, { 0, -0.32, 0 }, k.trim, k.hard)
	k:ball(0.56, { 0, -0.86, 0 }, k.body)
	k:tube("y", 0.1, 0.62, { 0, -0.86, 0 }, k.glow, "Neon")
	-- the cup
	k:tube("y", 0.24, 0.8, { 0, 0.78, 0 }, k.second)
	k:tube("y", 0.26, 1.2, { 0, 0.98, 0 }, k.body)
	k:tube("y", 0.1, 1.28, { 0, 1.02, 0 }, k.trim, k.hard)
	k:tube("y", 0.12, 0.86, { 0, 1.08, 0 }, k.glow, "Neon")
	k.list[#k.list].light = { 8, 1 + tier * 0.15 }
	local claws = if tier >= 3 then 5 else 4
	for i = 1, claws do
		local turn = at(0, 0, 0) * CFrame.Angles(0, (i + 0.5) / claws * math.pi * 2, 0)
		k:put(turn * at(0, 1.18, -0.62) * CFrame.Angles(math.rad(-34), 0, 0), { 0.2, 0.46, 0.2 }, k.body)
		k:put(turn * at(0, 1.44, -0.72) * CFrame.Angles(math.rad(24), 0, 0), { 0.15, 0.3, 0.15 }, k.trim, k.hard)
		k:put(turn * at(0, 1.6, -0.65), { 0.15, 0.15, 0.15 }, k.glow, "Neon", "Ball")
	end
	-- the hole: black neon gives nothing back, whatever light falls on it
	k:group("orb")
	k:ball(big, { 0, Y, 0 }, { 0, 0, 0 }, "Neon")
	-- light bent round it, seen from the front and the back
	k:hoop(at(0, Y, 0) * CFrame.Angles(math.rad(90), 0, 0), big * 0.56, 13, 0.07, 0.07, if tier == 4 then { 255, 176, 40 } else { 255, 232, 186 }, "Neon")
	k:hoop(at(0, Y, 0) * CFrame.Angles(math.rad(90), 0, 0), big * 0.68, 13, 0.05, 0.05, k.glow, "Neon", { clear = 0.35 })
	-- the disc
	k:group("ring")
	local bands: { any } = if tier == 4 then { { 255, 176, 40 }, { 255, 84, 20 }, k.glow, { 144, 60, 255 }, { 0, 232, 140 }, k.glow2 } -- no white: it all shines together
		else { { 255, 250, 226 }, { 255, 196, 84 }, { 255, 106, 60 }, { 255, 70, 170 }, k.glow, k.glow2 }
	local flat = at(0, Y, 0) * TILT * CFrame.Angles(0, 0, math.rad(90))
	for i, color in bands do
		k:put(flat, { 0.13 - i * 0.016, big * 1.3 + i * 0.2, big * 1.3 + i * 0.2 }, color, "Neon", "Cylinder", { clear = math.max(0, (i - 2) * 0.13) })
	end
	local edge = big * 0.65 + 0.68
	for i = 1, 5 + tier do -- lumps caught in it, so that you can see it turn
		local a = i * 2.39996
		local size = 0.1 + (i % 3) * 0.035
		k:put(at(0, Y, 0) * TILT * CFrame.Angles(0, a, 0) * at(edge + (i % 3) * 0.08, 0, 0) * CFrame.Angles(a, 0, a), { size, size, size * 1.7 }, bands[i % #bands + 1], "Neon", nil, { name = "Tier" })
	end
	k:group(nil)

	if tier >= 1 then -- bolts round the cup
		for i = 1, 6 do
			k:put(CFrame.Angles(0, i / 6 * math.pi * 2, 0) * at(0, 0.95, -0.61), { 0.14, 0.14, 0.1 }, k.trim, k.hard)
		end
	end
	if tier >= 2 then -- light runs up the stick
		k:tube("y", 0.08, 0.46, { 0, 0.12, 0 }, k.glow2, "Neon")
		k:tube("y", 0.08, 0.46, { 0, -0.14, 0 }, k.glow2, "Neon")
		k:tube("y", 0.08, 0.86, { 0, 0.72, 0 }, k.glow2, "Neon")
	end
	if tier >= 4 then
		for i = 1, 5 do
			local turn = CFrame.Angles(0, i / 5 * math.pi * 2, 0)
			k:put(turn * at(0, 0.86, -0.7) * CFrame.Angles(math.rad(-62), 0, 0), { 0.16, 0.5, 0.16 }, if tier == 4 then k.Prism[i] elseif i % 2 == 0 then k.glow2 else k.glow, "Neon", nil, { clear = 0.12 })
		end
	end
	if tier >= 5 then -- jets out of both poles, and three planets
		k:group("ring")
		for _, s in { 1, -1 } do
			for i = 1, 2 do
				local long = if s > 0 then 0.55 else 0.3
				k:put(at(0, Y, 0) * TILT * at(0, s * (big * 0.55 + long * (i - 0.5)), 0) * CFrame.Angles(0, 0, math.rad(90)), { long, 0.24 - i * 0.07, 0.24 - i * 0.07 },
					if i == 1 then k.WHITE else k.glow2, "Neon", "Cylinder", { clear = 0.15 + i * 0.15, name = "Tier" })
			end
		end
		for i, color in { { 255, 150, 90 }, { 110, 232, 255 }, { 255, 120, 214 } } do
			local a = i / 3 * math.pi * 2
			k:put(at(0, Y, 0) * TILT * CFrame.Angles(0, a, 0) * at(edge + 0.36, 0.05, 0), { 0.26, 0.26, 0.26 }, color, "SmoothPlastic", "Ball", { name = "Tier" })
		end
		k:group(nil)
	end
	return k.list
end
