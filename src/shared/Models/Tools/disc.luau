-- A throwing disc with hooked teeth, layers like a target and a lit heart, held by a lug on its rim.
-- Stages add spokes, a lit rim, gold blades, crystal teeth, then a ring of cubes.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local MIDDLE = CFrame.new(0, 0, -1.72)

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 255, 88, 74 }, second = { 255, 176, 44 }, trim = { 240, 244, 255 }, glow = { 61, 236, 255 }, glow2 = { 255, 240, 120 }, dark = { 44, 44, 72 },
	})
	k:group(nil)
	k:tube("y", 0.9, 0.4, { 0, 0, 0 }, k.dark)
	k:tube("y", 0.12, 0.5, { 0, 0.44, 0 }, k.trim, k.hard)
	k:tube("y", 0.12, 0.5, { 0, -0.44, 0 }, k.trim, k.hard)
	k:box({ 0.3, 0.18, 0.5 }, { 0, 0, -0.34 }, k.dark)

	k:group("disc")
	local x, z = MIDDLE.X, MIDDLE.Z
	k:tube("y", 0.2, 2.1, { x, 0, z }, k.trim, "Metal")
	k:tube("y", 0.26, 1.78, { x, 0, z }, k.body)
	k:tube("y", 0.3, 1.5, { x, 0, z }, k.glow, "Neon")
	k:tube("y", 0.34, 1.32, { x, 0, z }, k.second)
	k:tube("y", 0.44, 0.76, { x, 0, z }, k.dark)
	k:tube("y", 0.5, 0.52, { x, 0, z }, k.glow, "Neon", { light = { 7, 0.8 } })
	k:ball(0.62, { x, 0, z }, k.WHITE, "Neon")
	-- hooked teeth
	for i = 1, 10 do
		local turn = MIDDLE * CFrame.Angles(0, math.rad(i * 36 + 18), 0)
		local color, material = if tier >= 4 then (if i % 2 == 0 then k.glow else k.glow2) else (if i % 2 == 0 then k.second else k.trim), if tier >= 4 then "Neon" else k.hard
		k:put(turn * CFrame.new(0, 0, -1.08) * CFrame.Angles(0, math.rad(34), 0), { 0.3, 0.14, 0.44 }, color, material)
	end
	-- holes with light in them
	for i = 1, 5 do
		k:put(MIDDLE * CFrame.Angles(0, math.rad(i * 72), 0) * CFrame.new(0, 0, -0.52) * CFrame.Angles(0, 0, math.rad(90)), { 0.4, 0.2, 0.2 }, k.dark, nil, "Cylinder")
	end

	if tier >= 1 then
		for i = 1, 5 do
			k:put(MIDDLE * CFrame.Angles(0, math.rad(i * 72 + 36), 0) * CFrame.new(0, 0, -0.52), { 0.12, 0.38, 0.32 }, k.trim, k.hard)
		end
	end
	if tier >= 2 then
		k:tube("y", 0.08, 2.2, { x, 0, z }, k.glow2, "Neon")
	end
	if tier >= 3 then -- small blades standing up like a turbine
		for i = 1, 5 do
			k:put(MIDDLE * CFrame.Angles(0, math.rad(i * 72), 0) * CFrame.new(0, 0.2, -0.82) * CFrame.Angles(0, math.rad(30), 0), { 0.08, 0.24, 0.32 }, k.trim, k.hard)
		end
	end
	if tier >= 5 then
		k:orbit(MIDDLE, 1.52, 10, 0.15)
	end
	return k.list
end
