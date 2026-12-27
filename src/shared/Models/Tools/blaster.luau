-- A gumball machine turned into a gun: a glass dome of marbles over a round body, and a wide lit mouth.
-- Stages add a pressure tank, lit seams, a golden top, crystals, then a second feed and orbiting marbles.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local Y = 1.08 -- the middle of the barrel
local TOP = 2.42 -- the middle of the dome
local at = CFrame.new
local MARBLES = { { 255, 79, 216 }, { 124, 255, 91 }, { 255, 221, 51 }, { 61, 245, 255 }, { 255, 130, 60 }, { 180, 120, 255 } }

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 255, 78, 92 }, second = { 196, 40, 78 }, trim = { 255, 244, 224 }, glow = { 90, 226, 255 }, glow2 = { 255, 221, 51 }, dark = { 44, 40, 66 },
	})
	k:grip(0.62)
	k:box({ 0.12, 0.42, 0.12 }, { 0, 0.4, -0.46 }, k.glow2, "Neon", { 14, 0, 0 })
	-- the body: a fat drum with rounded ends
	k:tube("z", 1.7, 1.02, { 0, Y, -0.1 }, k.body)
	k:ball(1.02, { 0, Y, 0.75 }, k.body)
	k:tube("z", 0.2, 1.1, { 0, Y, 0.62 }, k.trim, k.hard)
	k:tube("z", 0.2, 1.1, { 0, Y, -0.66 }, k.trim, k.hard)
	k:box({ 0.34, 0.5, 0.5 }, { 0, Y - 0.08, 1.34 }, k.dark) -- the stock
	k:box({ 0.44, 0.86, 0.22 }, { 0, Y - 0.12, 1.66 }, k.second)
	-- the coin dial at the side
	k:both(function(s)
		k:tube("x", 0.12, 0.62, { s * 0.5, Y, 0.02 }, k.trim, k.hard)
		k:tube("x", 0.16, 0.44, { s * 0.5, Y, 0.02 }, k.glow, "Neon")
		k:box({ 0.12, 0.46, 0.12 }, { s * 0.56, Y, 0.02 }, k.dark, nil, { 35, 0, 0 })
	end)
	-- the barrel flares into a wide mouth
	k:group("barrel")
	k:tube("z", 0.8, 0.78, { 0, Y, -1.1 }, k.second)
	k:tube("z", 0.22, 0.98, { 0, Y, -1.44 }, k.body)
	k:tube("z", 0.24, 1.2, { 0, Y, -1.64 }, k.body)
	k:tube("z", 0.16, 1.42, { 0, Y, -1.82 }, k.trim, k.hard)
	k:tube("z", 0.2, 1.14, { 0, Y, -1.85 }, k.glow, "Neon")
	k:tube("z", 0.24, 0.9, { 0, Y, -1.87 }, k.dark)
	k:group(nil)
	-- the dome
	k:tube("y", 0.34, 0.6, { 0, 1.66, 0 }, k.dark)
	k:tube("y", 0.16, 1.12, { 0, 1.84, 0 }, k.trim, k.hard)
	k:ball(1.44, { 0, TOP, 0 }, { 206, 240, 255 }, nil, { clear = 0.68 })
	k:tube("y", 0.2, 0.94, { 0, TOP + 0.62, 0 }, k.body)
	k:tube("y", 0.14, 0.7, { 0, TOP + 0.76, 0 }, k.trim, k.hard)
	k:ball(0.34, { 0, TOP + 0.92, 0 }, k.glow2, if tier >= 2 then "Neon" else nil)
	k:group("marbles")
	for i, spot in { { 0.3, -0.24, 0.12 }, { -0.28, -0.24, 0.2 }, { 0.02, -0.26, -0.32 }, { 0.26, 0.12, -0.2 }, { -0.28, 0.12, -0.16 }, { 0, 0.18, 0.28 } } do
		k:ball(0.42, { spot[1], TOP + spot[2], spot[3] }, MARBLES[i], "Neon")
	end
	k:group(nil)

	if tier >= 1 then -- a pressure tank under the barrel
		k:tube("z", 0.86, 0.36, { 0, Y - 0.66, -1.06 }, k.trim, k.hard)
		k:ball(0.36, { 0, Y - 0.66, -1.49 }, k.trim, k.hard)
		k:tube("z", 0.12, 0.42, { 0, Y - 0.66, -0.9 }, k.dark)
	end
	if tier >= 2 then
		k:tube("z", 0.09, 1.1, { 0, Y, -0.36 }, k.glow, "Neon", { light = { 7, 0.8 } })
		k:tube("z", 0.09, 1.1, { 0, Y, 0.4 }, k.glow2, "Neon")
		k:group("barrel")
		k:tube("z", 0.09, 0.86, { 0, Y, -1.2 }, k.glow2, "Neon")
		k:group(nil)
	end
	if tier >= 3 then -- a crown on the lid
		for i = 0, 5 do
			k:put(at(0, TOP + 0.86, 0) * CFrame.Angles(0, math.rad(i * 60), 0) * at(0, 0, -0.36) * CFrame.Angles(math.rad(-16), 0, 0), { 0.2, 0.36, 0.09 }, k.trim, k.hard)
		end
	end
	if tier >= 4 then
		k:gem(Vector3.new(0.4, Y + 0.34, 0.92), Vector3.new(0.7, 0.8, 0.6), 0.6)
		k:gem(Vector3.new(-0.4, Y + 0.34, 0.92), Vector3.new(-0.7, 0.8, 0.6), 0.6, k.glow2)
		k:gem(Vector3.new(0, Y + 0.44, 1.02), Vector3.new(0, 1, 0.7), 0.75)
	end
	if tier >= 5 then
		for i = 1, 8 do -- marbles that got out
			local a = i / 8 * math.pi * 2
			k:put(at(0, TOP, 0) * CFrame.Angles(math.rad(16), 0, math.rad(-14)) * CFrame.Angles(0, a, 0) * at(1.12, 0, 0), { 0.24, 0.24, 0.24 }, MARBLES[i % #MARBLES + 1], "Neon", "Ball", { name = "Tier" })
		end
	end
	return k.list
end
