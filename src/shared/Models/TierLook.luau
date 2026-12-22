-- How a thing looks at each tier (shared/Tiers): its colors lean toward the tier's, and every tier
-- adds something to the biggest piece. One rule for all weapons and gear, so a new one needs nothing.
--   STEEL bolts, NEON a lit band, GOLD a row of studs, CRYSTAL shards, COSMIC a ring of floating cubes
-- Pieces are written as in ToolModels: { size, offset, color, material, shape?, rot?, name?, group? }.
local Tiers = require(script.Parent.Parent.Tiers)

local TierLook = {}

local METAL = { [1] = true, [3] = true } -- tiers whose plain pieces turn to metal

local function mix(a: { number }, b: { number }, share: number): { number }
	return { a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, a[3] + (b[3] - a[3]) * share }
end

-- a color as the tier wears it. Light stays light and dark stays dark, so the shape still reads.
function TierLook.paint(color: { number }, lit: boolean, tier: number): { number }
	local look = Tiers.get(tier)
	if lit then
		return mix(color, look.glow, look.blend)
	end
	local light = (color[1] * 0.3 + color[2] * 0.59 + color[3] * 0.11) / 255
	if light > 0.72 then
		return mix(color, look.trim, look.blend * 0.8)
	elseif light < 0.2 then
		return mix(color, look.main, look.blend * 0.25)
	end
	return mix(color, mix({ 0, 0, 0 }, look.main, 0.7 + 0.6 * light), look.blend)
end

local function frameOf(spec: any): CFrame
	local at, rot = spec[2], spec.rot or { 0, 0, 0 }
	return CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
end

-- the piece the additions sit on: the one with the most volume. Not a ball, which has no sides.
local function biggest(specs: { any }): any
	local best, most = nil, -1
	for _, spec in specs do
		local size = spec[1]
		local volume = size[1] * size[2] * size[3] * (if spec[5] == "Ball" then 0.01 else 1)
		if volume > most then
			best, most = spec, volume
		end
	end
	return best
end

function TierLook.dress(specs: { any }, tier: number): { any }
	if tier <= 0 then
		return specs
	end
	local look = Tiers.get(tier)
	local out = {}
	for i, spec in specs do
		local new = table.clone(spec)
		new[3] = TierLook.paint(spec[3], spec[4] == "Neon", tier)
		if METAL[tier] and spec[4] == "SmoothPlastic" then
			new[4] = "Metal"
		end
		out[i] = new
	end

	local base = biggest(specs)
	local frame, group = frameOf(base), base.group
	local size = Vector3.new(base[1][1], base[1][2], base[1][3])
	-- `long` runs along the piece, `a` and `b` across it
	local axes = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
	table.sort(axes, function(p, q)
		return p:Dot(size) > q:Dot(size)
	end)
	local long, a, b = axes[1], axes[2], axes[3]
	local length, wide, deep = long:Dot(size), a:Dot(size), b:Dot(size)
	local thin = math.clamp(deep * 0.16, 0.05, 0.4)

	local function add(at: Vector3, box: Vector3, color: { number }, material: string, turn: CFrame?)
		local cf = frame * CFrame.new(at) * (turn or CFrame.identity)
		local x, y, z = cf:ToEulerAnglesXYZ()
		table.insert(out, {
			{ box.X, box.Y, box.Z }, { cf.X, cf.Y, cf.Z }, color, material,
			rot = { math.deg(x), math.deg(y), math.deg(z) }, group = group, name = "Tier",
		})
	end

	local signs = { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }
	-- bolts near the corners of the two widest faces
	for _, s in signs do
		for _, side in { 1, -1 } do
			add(long * (s[1] * length * 0.38) + a * (s[2] * wide * 0.34) + b * (side * deep / 2),
				Vector3.one * thin, look.trim, "Metal")
		end
	end
	if tier >= 2 then -- a lit band around the middle
		local band = length * 0.13
		for _, side in { 1, -1 } do
			add(a * (side * wide / 2), long * band + a * thin * 0.7 + b * (deep + thin * 0.7), look.glow, "Neon")
			add(b * (side * deep / 2), long * band + b * thin * 0.7 + a * (wide - thin * 0.7), look.glow, "Neon")
		end
	end
	if tier >= 3 then -- studs along one edge
		for i = -2, 2 do
			add(long * (i * length * 0.19) + a * (wide / 2 + thin * 0.5),
				Vector3.one * thin * (if i == 0 then 1.9 else 1.35), look.trim, "Metal")
		end
	end
	if tier >= 4 then -- shards growing out of both ends
		for _, s in signs do
			local tall = deep * 0.55
			add(long * (s[1] * length * 0.47) + a * (s[2] * wide * 0.42), Vector3.new(tall * 0.42, tall, tall * 0.42), look.glow, "Neon",
				CFrame.Angles(math.rad(35 * s[1]), math.rad(20), math.rad(40 * s[2])))
		end
	end
	if tier >= 5 then -- cubes hanging in the air around it
		for i = 1, 8 do
			local turn = i / 8 * math.pi * 2
			add(a * (math.cos(turn) * (wide / 2 + deep * 0.55)) + b * (math.sin(turn) * deep * 1.15) + long * (length * 0.16 * math.sin(turn * 2)),
				Vector3.one * thin * (if i % 2 == 0 then 1.5 else 1), if i % 2 == 0 then look.glow else look.trim, "Neon",
				CFrame.Angles(turn, turn, 0))
		end
	end
	return out
end

return TierLook
