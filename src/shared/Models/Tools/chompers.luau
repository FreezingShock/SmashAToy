-- Wind-up teeth, standing on the open hand on two big shoes: round gums, a full set of teeth, eyes on
-- top. The top jaw hinges at the back and the key turns at the side.
-- Stages add braces, lit gums, a crown, crystal teeth, then a mouth full of stars.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local at = CFrame.new
local Z = -0.12 -- the middle of the round front

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 255, 72, 120 }, second = { 206, 36, 88 }, trim = { 255, 206, 60 }, glow = { 255, 226, 90 }, glow2 = { 90, 226, 255 }, dark = { 62, 14, 44 },
	})
	local tooth = if tier == 5 then { 214, 240, 255 } elseif tier == 4 then k.glow2 elseif tier == 3 then { 255, 226, 110 } else k.WHITE
	local shine = if tier == 4 then "Neon" else nil

	-- a row of teeth round the front and down both sides
	local function teeth(y: number, tall: number, radius: number)
		for i = -3, 3 do
			local a = math.rad(i * 28)
			local fang = if math.abs(i) == 2 then 0.1 else 0
			k:put(at(0, y + (if tall < 0 then -fang / 2 else fang / 2), Z) * CFrame.Angles(0, a, 0) * at(0, 0, -radius), { 0.29, math.abs(tall) + fang, 0.2 }, tooth, shine)
		end
		k:both(function(s)
			for i = 0, 1 do
				k:box({ 0.2, math.abs(tall), 0.26 }, { s * radius, y, 0.17 + i * 0.32 }, tooth, shine)
			end
		end)
	end

	k:group("lower")
	k:both(function(s) -- the shoes
		k:box({ 0.56, 0.2, 0.8 }, { s * 0.42, 0.62, -0.14 }, k.trim)
		k:ball(0.5, { s * 0.42, 0.74, -0.44 }, k.trim)
		k:box({ 0.6, 0.09, 1 }, { s * 0.42, 0.53, -0.18 }, k.WHITE)
		k:tube("y", 0.24, 0.3, { s * 0.42, 0.82, 0.08 }, k.dark)
	end)
	k:tube("y", 0.36, 1.84, { 0, 1.08, Z }, k.body)
	k:box({ 1.84, 0.36, 0.72 }, { 0, 1.08, 0.3 }, k.body)
	k:tube("y", 0.1, 1.42, { 0, 1.28, Z }, k.dark)
	k:tube("y", 0.12, 0.72, { 0, 1.34, -0.26 }, { 255, 140, 164 }) -- the tongue
	k:box({ 0.72, 0.12, 0.62 }, { 0, 1.34, 0.06 }, { 255, 140, 164 })
	teeth(1.42, 0.34, 0.76)
	k:box({ 1.3, 0.5, 0.2 }, { 0, 1.5, 0.52 }, k.dark) -- the back of the mouth
	k:tube("x", 1.9, 0.34, { 0, 1.34, 0.66 }, k.second) -- the hinge

	k:group("jaw")
	teeth(1.8, -0.34, 0.77)
	k:tube("y", 0.16, 1.4, { 0, 1.88, Z }, k.dark)
	k:tube("y", 0.42, 1.86, { 0, 2.14, Z }, k.body)
	k:box({ 1.86, 0.42, 0.72 }, { 0, 2.14, 0.3 }, k.body)
	k:tube("y", 0.14, 1.5, { 0, 2.4, Z }, k.second)
	k:both(function(s)
		k:ball(0.74, { s * 0.4, 2.66, -0.4 }, k.WHITE)
		k:ball(0.36, { s * 0.36, 2.68, -0.62 }, if tier >= 2 then k.glow else k.INK, if tier >= 2 then "Neon" else nil)
		k:ball(0.13, { s * 0.36 - 0.08, 2.8, -0.77 }, k.WHITE, "Neon")
		k:box({ 0.62, 0.15, 0.2 }, { s * 0.42, 3.02, -0.52 }, k.dark, nil, { 0, 0, s * 20 })
	end)

	k:group("key")
	k:tube("x", 0.5, 0.18, { 1.16, 1.12, 0.3 }, k.trim, k.hard)
	k:ball(0.24, { 1.42, 1.12, 0.3 }, k.glow, "Neon")
	k:both(function(s)
		k:tube("x", 0.16, 0.5, { 1.42, 1.12 + s * 0.32, 0.3 }, k.trim, k.hard)
		k:tube("x", 0.2, 0.22, { 1.42, 1.12 + s * 0.32, 0.3 }, k.second)
	end)

	k:group("jaw")
	if tier == 1 or tier == 2 then -- braces
		for i = -2, 2 do
			k:put(at(0, 1.8, Z) * CFrame.Angles(0, math.rad(i * 28), 0) * at(0, 0, -0.88), { 0.4, 0.06, 0.05 }, k.dark)
			k:put(at(0, 1.8, Z) * CFrame.Angles(0, math.rad(i * 28), 0) * at(0, 0, -0.9), { 0.13, 0.13, 0.07 }, k.glow, "Neon")
		end
	end
	if tier >= 2 then -- a lit line round the gums
		k:tube("y", 0.07, 1.92, { 0, 2.16, Z }, k.glow, "Neon")
		k:group("lower")
		k:tube("y", 0.07, 1.9, { 0, 1.06, Z }, k.glow, "Neon")
		k:group("jaw")
	end
	if tier == 3 or tier == 5 then -- a crown
		for i = 0, 4 do
			local turn = at(0, 0, 0.32) * CFrame.Angles(0, math.rad(i * 72), 0)
			k:put(turn * at(0, 2.66, -0.32), { 0.4, 0.42, 0.1 }, k.STAR, "Metal")
			k:put(turn * at(0, 2.94, -0.32), { 0.15, 0.15, 0.15 }, k.glow2, "Neon", "Ball")
		end
	end
	if tier == 4 then
		k:gem(Vector3.new(0, 2.44, 0.3), Vector3.new(0, 1, 0.2), 0.9)
		k:gem(Vector3.new(0.4, 2.36, 0.4), Vector3.new(0.6, 1, 0.4), 0.6, k.glow2)
		k:gem(Vector3.new(-0.4, 2.36, 0.4), Vector3.new(-0.6, 1, 0.4), 0.6, k.glow2)
	end
	if tier >= 5 then
		k:group("lower")
		k:ball(0.5, { 0, 1.6, -0.1 }, k.glow2, "Neon", { light = { 8, 1.4 } }) -- something is burning in there
		k:orbit(at(0, 1.6, 0) * CFrame.Angles(math.rad(12), 0, math.rad(-10)), 1.62, 9, 0.17)
	end
	return k.list
end
