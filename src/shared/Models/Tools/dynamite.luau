-- A bundle of sticks that cannot wait: seven of them round an alarm clock with a face, and a curled
-- fuse. It hangs in front of the fist from a handle.
-- Stages add caps, lit bands, a gold bell on top, crystal sticks, then a halo of cubes.
-- Front is -Z. See ToolModels and BlastKit for the format.
local BlastKit = require(script.Parent.Parent.BlastKit)

local Z = -1.06 -- the middle of the bundle
local at = CFrame.new

return function(tier: number): { any }
	local k = BlastKit.new(tier, {
		body = { 255, 66, 66 }, second = { 214, 36, 62 }, trim = { 255, 236, 190 }, glow = { 255, 206, 60 }, glow2 = { 255, 120, 40 }, dark = { 50, 38, 64 },
	})
	k:group("stick")
	-- the handle in the fist, joined to the bundle above and below
	k:tube("y", 1.2, 0.34, { 0, 0, 0 }, k.dark)
	k:box({ 0.3, 0.2, 0.62 }, { 0, 0.52, -0.26 }, k.dark)
	k:box({ 0.3, 0.2, 0.62 }, { 0, -0.52, -0.26 }, k.dark)
	-- the sticks
	for i = 0, 6 do
		local a = i / 6 * math.pi * 2
		local x, z = if i == 6 then 0 else math.cos(a) * 0.47, if i == 6 then 0 else math.sin(a) * 0.47
		local tall = if i % 2 == 0 then 1.8 else 1.66
		k:tube("y", tall, 0.48, { x, 0, Z + z }, if tier == 4 then (if i % 2 == 0 then k.glow else k.glow2) elseif i % 2 == 0 then k.body else k.second, if tier == 4 then "Neon" else nil)
		k:tube("y", tall + 0.1, 0.34, { x, 0, Z + z }, k.trim)
	end
	-- straps
	for _, y in { 0.56, -0.56 } do
		k:tube("y", 0.24, 1.5, { 0, y, Z }, k.dark)
		k:tube("y", 0.09, 1.54, { 0, y, Z }, if tier >= 2 then k.glow else k.trim, if tier >= 2 then "Neon" else nil)
	end
	-- the clock, with a face
	k:tube("z", 0.3, 0.98, { 0, 0, Z - 0.72 }, k.dark)
	k:tube("z", 0.34, 0.82, { 0, 0, Z - 0.73 }, if tier >= 2 then k.glow else k.WHITE, if tier >= 2 then "Neon" else nil)
	k:both(function(s)
		k:box({ 0.12, 0.26, 0.1 }, { s * 0.17, 0.08, Z - 0.9 }, k.INK)
		k:box({ 0.24, 0.08, 0.1 }, { s * 0.19, 0.27, Z - 0.9 }, k.INK, nil, { 0, 0, s * 20 })
		k:tube("y", 0.16, 0.3, { s * 0.34, 0.52, Z - 0.72 }, k.glow2, if tier >= 2 then "Neon" else nil) -- the bells
	end)
	k:box({ 0.36, 0.13, 0.1 }, { 0, -0.18, Z - 0.9 }, k.INK)
	k:box({ 0.28, 0.06, 0.12 }, { 0, -0.15, Z - 0.9 }, k.WHITE)
	-- the fuse curls up and round
	local last = Vector3.new(0, 0.86, Z)
	for i, point in { Vector3.new(0.04, 1.16, Z), Vector3.new(0.2, 1.36, Z), Vector3.new(0.42, 1.4, Z), Vector3.new(0.58, 1.54, Z) } do
		local way = point - last
		k:put(CFrame.lookAt((last + point) / 2, point, Vector3.zAxis), { 0.13, 0.13, way.Magnitude + 0.07 }, if i % 2 == 0 then k.trim else { 214, 190, 150 })
		last = point
	end
	k:ball(0.34, { 0.62, 1.6, Z }, k.glow, "Neon", { light = { 7, 1 } })
	k:star(at(0.62, 1.6, Z), 0.3, k.WHITE)

	if tier >= 1 then -- buckles
		for _, y in { 0.56, -0.56 } do
			k:both(function(s)
				k:box({ 0.12, 0.32, 0.34 }, { s * 0.76, y, Z }, k.trim, k.hard)
			end)
		end
	end
	if tier >= 3 then -- wings, to get there sooner
		k:both(function(s)
			k:box({ 0.5, 0.36, 0.1 }, { s * 0.98, 0.16, Z }, k.trim, k.hard, { 0, 0, s * 24 })
			k:box({ 0.36, 0.26, 0.1 }, { s * 0.92, -0.16, Z }, k.trim, k.hard, { 0, 0, s * 14 })
		end)
	end
	if tier >= 4 then
		k:gem(Vector3.new(-0.4, 0.84, Z), Vector3.new(-0.5, 1, 0), 0.55, k.glow2)
		k:gem(Vector3.new(-0.1, 0.84, Z + 0.4), Vector3.new(0, 1, 0.4), 0.55)
	end
	if tier >= 5 then
		k:orbit(at(0, 0, Z - 0.1) * CFrame.Angles(math.rad(14), 0, math.rad(-20)), 1.26, 9, 0.16)
	end
	return k.list
end
