-- Building blocks of the winter props: boughs, snow clumps, bulbs and presents.
--
-- Every winter prop is drawn twice from one recipe. Plain, it is few enough parts for a phone. With
-- `fine` set it has the needles, leaflets and snow crumbs too, for tools/winter/bake.py to turn into
-- one mesh (docs/reference/winter-props.md). Whatever glows, moves or holds words never goes into the
-- mesh: `live` says which.
local Kit = require(script.Parent.Kit)
local Winter = require(script.Parent.Parent.Parent.Winter)

local Frost = {}

export type Look = { [string]: any }

Frost.SNOWY = { material = "Snow", collide = false }
Frost.BARK = { 104, 70, 52 }
Frost.BARK_DARK = { 78, 52, 44 }
Frost.NIGHT = { 30, 28, 52 }
Frost.COAL = { 26, 24, 38 }

-- the same numbers every time, so a rebuilt model is the same model
function Frost.dice(seed: number): (number?, number?) -> number
	local state = seed * 7919 % 233280 + 1
	return function(low: number?, high: number?): number
		state = (state * 9301 + 49297) % 233280
		local roll = state / 233280
		if not low then
			return roll
		end
		return low + roll * ((high :: number) - low)
	end
end

function Frost.pick(list: { any }, roll: (number?, number?) -> number): any
	return list[math.min(#list, math.floor(roll() * #list) + 1)]
end

-- whether a part stays a part of its own when the rest is baked into a mesh
function Frost.live(part: any): boolean
	return part.material == "Neon" or part.anim ~= nil or part.text ~= nil or part.light ~= nil or (part.transparency or 0) > 0
end

-- A box from one point to another in the upright plane at compass angle `turn` through (x, z):
-- `r` is studs out from that line. `up` lifts it square to its own length.
function Frost.ray(s: any, name: string, x: number, z: number, turn: number, r0: number, y0: number, r1: number, y1: number,
	width: number, thick: number, color: { number }, extra: Look?, up: number?)
	local dr, dy = r1 - r0, y1 - y0
	local long = math.sqrt(dr * dr + dy * dy)
	local lift = math.atan2(dy, dr)
	local t = math.rad(turn)
	local r = (r0 + r1) / 2 - math.sin(lift) * (up or 0)
	local y = (y0 + y1) / 2 + math.cos(lift) * (up or 0)
	local props: Look = table.clone(extra or Kit.SOFT)
	props.rot = { 0, turn, math.deg(lift) }
	return s.box(name, x + r * math.cos(t), y, z - r * math.sin(t), long, thick, width, color, props)
end

-- A heap of snow on a flat top: a slab, and lumps on it that never share its faces.
function Frost.cap(s: any, x: number, y: number, z: number, w: number, d: number, seed: number, lumps: number?, thick: number?)
	local roll = Frost.dice(seed)
	local deep = thick or 0.3
	s.box("SnowCap", x, y + deep / 2 - 0.04, z, w + 0.3, deep, d + 0.3, Winter.SNOW[1], Frost.SNOWY)
	for i = 1, lumps or 2 do
		local lw, ld = w * roll(0.3, 0.55), d * roll(0.35, 0.6)
		local h = roll(0.16, 0.34)
		s.box("SnowLump", x + roll(-1, 1) * (w - lw) / 2, y + deep + h / 2 - 0.08, z + roll(-1, 1) * (d - ld) / 2, lw, h + i * 0.03, ld,
			Winter.SNOW[i % 2 + 1], Frost.SNOWY)
	end
end

-- Icicles along a level edge from (x0, z0) to (x1, z1), hanging from y.
function Frost.icicles(s: any, x0: number, z0: number, x1: number, z1: number, y: number, count: number, long: number, seed: number)
	local roll = Frost.dice(seed)
	for i = 1, count do
		local t = (i - 0.5 + roll(-0.3, 0.3)) / count
		local x, z, h = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, long * roll(0.45, 1)
		s.box("Icicle", x, y - h * 0.3, z, 0.26, h * 0.6, 0.26, Winter.ICE[2], { material = "Ice", collide = false })
		s.box("IcicleTip", x, y - h * 0.78, z, 0.13, h * 0.44, 0.13, Winter.WHITE, { material = "Ice", collide = false })
	end
end

-- a fairy light; server/Decor tags `bulb` for the twinkle
function Frost.bulb(s: any, x: number, y: number, z: number, size: number, index: number)
	s.box("Bulb", x, y, z, size, size * 1.25, size, Winter.BULBS[index % #Winter.BULBS + 1], { material = "Neon", collide = false, role = "bulb" })
end

-- One evergreen bough: three lengths of needles that droop and narrow, with snow lying along the top.
-- Fine, the snow is broken into crumbs and the needles stand out down both sides.
function Frost.bough(s: any, x: number, z: number, turn: number, y: number, from: number, reach: number, droop: number, width: number,
	color: { number }, snow: { number }?, fine: boolean?, roll: (number?, number?) -> number)
	local function at(a: number): (number, number)
		return from + (reach - from) * a, y - droop * a ^ 1.5
	end
	local cuts = if fine then { 0, 0.3, 0.55, 0.8, 1 } elseif reach - from > 3 then { 0, 0.55, 1 } else { 0, 1 } -- a short one plain is a single piece
	for i = 1, #cuts - 1 do
		local r0, y0 = at(cuts[i])
		local r1, y1 = at(math.min(1, cuts[i + 1] + 0.05))
		local wide = width * (1 - 0.62 * ((cuts[i] + cuts[i + 1]) / 2) ^ 1.3) * (if fine then 0.62 else 1)
		Frost.ray(s, "Bough", x, z, turn, r0, y0, r1, y1, wide, 0.56 - i * 0.05, color)
	end
	if fine then
		local t = math.rad(turn)
		local steps = math.max(4, math.floor((reach - from) / 0.42))
		for i = 1, steps do
			local a = i / steps
			local r, yy = at(a)
			local spine = width * (0.31 - 0.18 * a)
			for _, side in { -1, 1 } do
				local long = width * (0.42 - 0.2 * a) * roll(0.75, 1.2)
				local out = spine + long * 0.36
				local shade = roll(0.86, 1.18)
				s.box("Needle", x + r * math.cos(t) + side * out * math.sin(t), yy - 0.1 - roll(0, 0.16), z - r * math.sin(t) + side * out * math.cos(t),
					0.27, 0.22, long, { math.min(255, color[1] * shade), math.min(255, color[2] * shade), math.min(255, color[3] * shade) },
					{ collide = false, rot = { side * 18, turn + side * 32, 0 } })
			end
		end
		local r1, y1 = at(1)
		Frost.ray(s, "Needle", x, z, turn, r1 - 0.2, y1, r1 + 0.4, y1 - 0.4, width * 0.2, 0.22, color)
	end
	if snow then
		if fine then
			local a = roll(0.2, 0.3)
			while a < 0.92 do
				local b = math.min(0.97, a + roll(0.12, 0.22))
				local r0, y0 = at(a)
				local r2, y2 = at(b)
				Frost.ray(s, "BoughSnow", x, z, turn + roll(-3, 3), r0, y0, r2, y2, width * (0.62 - 0.36 * a) * roll(0.75, 1.1), roll(0.26, 0.42),
					Winter.SNOW[math.floor(roll(1, 3.99))], Frost.SNOWY, 0.36)
				a = b - 0.01 + (if roll() < 0.25 then 0.06 else 0)
			end
		else
			local r0, y0 = at(0.3)
			local r1, y1 = at(0.92)
			Frost.ray(s, "BoughSnow", x, z, turn, r0, y0 - droop * 0.05, r1, y1, width * 0.44, 0.3, snow, Frost.SNOWY, 0.4)
		end
	end
end

-- a wrapped present standing on (x, y, z)
function Frost.present(s: any, x: number, y: number, z: number, w: number, h: number, yaw: number, color: { number }, ribbon: { number })
	local t = math.rad(yaw)
	local look = { collide = false, rot = { 0, yaw, 0 } }
	s.box("Present", x, y + h / 2, z, w, h, w, color, { collide = w >= 1.6, rot = { 0, yaw, 0 } })
	s.box("Lid", x, y + h - 0.13, z, w + 0.16, 0.3, w + 0.16, color, look)
	s.box("Ribbon", x, y + h / 2 + 0.03, z, w * 0.2, h + 0.06, w + 0.24, ribbon, look)
	s.box("Ribbon", x, y + h / 2 + 0.015, z, w + 0.22, h + 0.05, w * 0.2, ribbon, look)
	for _, side in { -1, 1 } do
		s.box("Bow", x + side * w * 0.17 * math.cos(t), y + h + w * 0.13, z - side * w * 0.17 * math.sin(t), w * 0.32, w * 0.15, w * 0.24, ribbon,
			{ collide = false, rot = { 0, yaw, side * 28 } })
	end
end

return Frost
