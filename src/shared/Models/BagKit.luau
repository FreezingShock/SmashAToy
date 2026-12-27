-- Builds the bags in shared/Models/Packs: small helpers for round, toy-like pieces, and the bar on
-- every bag that shows how full it is. Pieces are written as in ToolModels, with two more fields:
--   anim  how it moves by itself (BagPose.moved): { kind = "turn", at, axis, speed (degrees a second) },
--         { kind = "bob", amp, speed, phase }, { kind = "pulse", amp, speed, phase }, which grows and shrinks
--   part  what it is to the bar: "fill" (with cell and cells), "cap" (rides on the end of the fill)
--         or "pane" (invisible, holds the words)
-- In a file of Packs, x runs to the right for whoever looks at the bag; b.done() turns that into the game's space.
-- A bag's front is towards -Z, its back is flat at z 0.9 and its lowest piece is near y 0. It is worn at about half
-- this size, so 4 wide covers a back; the bar may be wider than that, as long as it stays in front of z -0.8 where
-- swinging arms do not reach.
local BagKit = {}

type Color = { number }
BagKit.Colors = {
	steel = { 186, 196, 220 }, dark = { 72, 78, 104 }, ink = { 34, 30, 58 }, white = { 250, 250, 255 }, cream = { 255, 240, 205 },
	pink = { 255, 92, 190 }, gold = { 255, 196, 50 }, red = { 235, 60, 78 }, green = { 78, 224, 96 }, cyan = { 80, 232, 255 },
	orange = { 255, 146, 44 }, blue = { 62, 130, 246 }, violet = { 142, 92, 246 }, lime = { 150, 255, 70 }, wood = { 160, 98, 54 },
}

function BagKit.shade(color: Color, share: number): Color
	return { math.min(255, color[1] * share), math.min(255, color[2] * share), math.min(255, color[3] * share) }
end

function BagKit.new()
	local b = { list = {} :: { any }, bar = nil :: any }

	local function put(size: { number }, x: number, y: number, z: number, color: Color, o: any?, shape: string?, base: CFrame?): any
		local spec: any = { size, { x, y, z }, color, "SmoothPlastic", shape }
		o = o or {}
		if o.lit then
			spec[4] = "Neon"
		elseif o.metal then
			spec[4] = "Metal"
		elseif o.glass then
			spec[4] = "Glass"
		end
		spec.clear, spec.anim, spec.light, spec.name = o.clear, o.anim, o.light, o.name
		spec.part, spec.cell, spec.cells = o.part, o.cell, o.cells
		if o.anim and o.anim.kind == "turn" or o.loose then
			spec.name = "Tier" -- what floats round it does not count in its size on a podium
		end
		if o.rot or base then
			local r = o.rot or { 0, 0, 0 }
			local cf = CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3])) * (base or CFrame.identity)
			local rx, ry, rz = cf:ToEulerAnglesXYZ()
			spec.rot = { math.deg(rx), math.deg(ry), math.deg(rz) }
		end
		table.insert(b.list, spec)
		return spec
	end

	function b.box(w: number, h: number, d: number, x: number, y: number, z: number, color: Color, o: any?)
		return put({ w, h, d }, x, y, z, color, o)
	end
	-- slopes down to -Z before it is turned
	function b.wedge(w: number, h: number, d: number, x: number, y: number, z: number, color: Color, o: any?)
		return put({ w, h, d }, x, y, z, color, o, "Wedge")
	end
	function b.ball(size: number, x: number, y: number, z: number, color: Color, o: any?)
		return put({ size, size, size }, x, y, z, color, o, "Ball")
	end
	-- a cylinder along "x", "y" or "z"; `rot` turns it from there
	function b.cyl(axis: string, long: number, wide: number, x: number, y: number, z: number, color: Color, o: any?)
		local base = if axis == "y" then CFrame.Angles(0, 0, math.pi / 2) elseif axis == "z" then CFrame.Angles(0, math.pi / 2, 0) else nil
		return put({ long, wide, wide }, x, y, z, color, o, "Cylinder", base)
	end

	-- the same piece on both sides: b.pair("box", ...) as b.box(...), which makes the right one
	function b.pair(kind: string, ...: any)
		local from = #b.list;
		(b :: any)[kind](...)
		for i = from + 1, #b.list do
			local twin = table.clone(b.list[i])
			local at, r, anim = twin[2], twin.rot, twin.anim
			twin[2] = { -at[1], at[2], at[3] }
			twin.rot = r and { r[1], -r[2], -r[3] }
			if anim then
				anim = table.clone(anim)
				anim.at = anim.at and { -anim.at[1], anim.at[2], anim.at[3] }
				anim.phase = (anim.phase or 0) + 0.37
				twin.anim = anim
			end
			table.insert(b.list, twin)
		end
	end

	-- a slab with round corners of radius r, seen from the front
	function b.slab(w: number, h: number, d: number, x: number, y: number, z: number, r: number, color: Color, o: any?)
		b.box(w - 2 * r, h, d, x, y, z, color, o)
		b.box(w, h - 2 * r, d - 0.03, x, y, z, color, o)
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				b.cyl("z", d - 0.06, 2 * r, x + sx * (w / 2 - r), y + sy * (h / 2 - r), z, color, o)
			end
		end
	end

	-- a ring of n straight pieces round a point. axis: the way it faces; `tilt` turns the whole ring.
	-- colors take turns. arc: the share of the circle, from `from` degrees
	function b.ring(axis: string, radius: number, thick: number, deep: number, x: number, y: number, z: number, n: number, colors: { Color }, o: any?)
		o = o or {}
		local share, from = o.arc or 1, o.from or 0
		local face = if axis == "y" then CFrame.Angles(math.pi / 2, 0, 0) elseif axis == "x" then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
		local tilt = o.tilt or { 0, 0, 0 }
		face = CFrame.Angles(math.rad(tilt[1]), math.rad(tilt[2]), math.rad(tilt[3])) * face
		local step = share * 2 * math.pi / n
		local long = 2 * radius * math.tan(step / 2) * (o.gap or 1.06)
		for i = 1, n do
			local at = face * CFrame.Angles(0, 0, math.rad(from) + (i - 0.5) * step) * CFrame.new(radius, 0, 0)
			local rx, ry, rz = at:ToEulerAnglesXYZ()
			local own = table.clone(o)
			own.rot = { math.deg(rx), math.deg(ry), math.deg(rz) }
			if o.speed then
				local way = face.ZVector
				own.anim = { kind = "turn", at = { x, y, z }, axis = { way.X, way.Y, way.Z }, speed = o.speed }
			end
			put({ thick, long, deep }, x + at.X, y + at.Y, z + at.Z, colors[(i - 1) % #colors + 1], own)
		end
	end

	-- a cube standing on its corner, lit
	function b.gem(size: number, x: number, y: number, z: number, color: Color, o: any?)
		o = table.clone(o or {})
		o.rot = o.rot or { 0, 0, 45 }
		if o.lit == nil then
			o.lit = true
		end
		return b.box(size, size, size * (o.flat or 1), x, y, z, color, o)
	end

	-- an eight-pointed star facing the front
	function b.star(size: number, x: number, y: number, z: number, color: Color, heart: Color?, o: any?)
		o = table.clone(o or {})
		o.lit = true
		b.box(size * 0.7, size * 0.7, 0.16, x, y, z, color, o)
		o.rot = { 0, 0, 45 }
		b.box(size * 0.7, size * 0.7, 0.2, x, y, z, color, o)
		if heart then
			b.cyl("z", 0.28, size * 0.42, x, y, z, heart, { anim = o.anim, part = o.part })
		end
	end

	-- a cone of shrinking discs along +axis
	function b.cone(axis: string, wide: number, tall: number, x: number, y: number, z: number, steps: number, color: Color, o: any?)
		for i = 1, steps do
			local at = (i - 0.5) / steps * tall
			local size = wide * (1 - ((i - 0.5) / steps) ^ 1.6)
			b.cyl(axis, tall / steps + 0.02, size, x + (if axis == "x" then at else 0), y + (if axis == "y" then at else 0), z + (if axis == "z" then at else 0), color, o)
		end
	end

	-- toy pieces poking out of the top
	function b.loot(y: number, z: number, wide: number, colors: { Color })
		for i, color in colors do
			local x = ((i - 0.5) / #colors - 0.5) * wide
			local odd = i % 2 == 0
			b.box(0.62, 0.62, 0.62, x, y + (if odd then 0.22 else 0), z + (if odd then 0.2 else -0.1), color, { rot = { 18 * i, 25 * i, if odd then 14 else -12 } })
			b.cyl("y", 0.16, 0.34, x, y + (if odd then 0.6 else 0.38), z + (if odd then 0.2 else -0.1), BagKit.shade(color, 1.12), { rot = { 8, 0, if odd then 14 else -12 } })
		end
	end

	-- The bar. y is its middle, z the face of the bag it is fixed to.
	--   w, h     the opening              fill   a color, or one for each cell     deep  the color when empty
	--   frame    the plate behind it      rail   the rails above and below, or false for none
	--   ends     the blocks left and right, or false        cells  how many pieces the fill is in: 1 slides
	--   cell     "box", "coin" or "gem"                    glow   a lit line round it
	function b.gauge(g: any)
		local w, h, x, y, z = g.w or 5, g.h or 1.4, g.x or 0, g.y, g.z
		local frame, rail = g.frame, if g.rail == nil then BagKit.shade(g.frame, 1.15) else g.rail
		if g.glow then
			b.box(w + 0.86, h + 0.86, 0.22, x, y, z - 0.12, g.glow, { lit = true })
		end
		b.box(w + 0.6, h + 0.6, 0.4, x, y, z - 0.2, frame)
		b.box(w, h, 0.1, x, y, z - 0.42, g.deep or BagKit.shade(if type(g.fill[1]) == "table" then g.fill[1] else g.fill, 0.2))
		if rail then
			for _, s in { -1, 1 } do
				b.box(w + 0.62, 0.3, 0.5, x, y + s * (h / 2 + 0.16), z - 0.43, rail, { metal = g.metal })
			end
		end
		local ends = if g.ends == nil then rail else g.ends
		if ends then
			for _, s in { -1, 1 } do
				b.box(0.34, h + 0.72, 0.56, x + s * (w / 2 + 0.18), y, z - 0.43, ends, { metal = g.metal })
			end
		end
		local n = g.cells or 1
		local wide = w / n
		for i = 1, n do
			local color = if type(g.fill[1]) == "table" then g.fill[(i - 1) % #g.fill + 1] else g.fill
			local at = x - w / 2 + (i - 0.5) * wide
			local o = { lit = true, part = "fill", cell = i, cells = n }
			if g.cell == "coin" then
				b.cyl("z", 0.2, math.min(wide, h) * 0.94, at, y, z - 0.52, color, o)
				b.cyl("z", 0.24, math.min(wide, h) * 0.6, at, y, z - 0.52, g.heart or BagKit.shade(color, 0.8), { part = "fill", cell = i, cells = n })
			elseif g.cell == "gem" then
				b.gem(math.min(wide, h) * 0.86, at, y, z - 0.52, color, { flat = 0.3, part = "fill", cell = i, cells = n })
			else
				b.box(if n > 1 then wide - 0.12 else wide, h - 0.14, 0.18, at, y, z - 0.5, color, o)
			end
		end
		b.box(w, h, 0.05, x, y, z - 0.97, { 255, 255, 255 }, { clear = 1, part = "pane" })
		b.bar = { way = 1, x = x - w / 2, y = y, z = z, w = w, h = h, cells = n, pop = g.cell ~= nil }
	end

	-- pieces that ride on the end of the fill are placed as if the bar were empty: x 0 is the end
	function b.cap(kind: string, ...: any)
		local from = #b.list
		local made = (b :: any)[kind](...)
		for i = from + 1, #b.list do
			b.list[i].part = "cap"
			b.list[i][2][1] += b.bar.x
		end
		return made
	end

	-- the finished pieces, and where the bar is. Seen from its front, a model's +X is on the left, so all of it is mirrored.
	function b.done(): ({ any }, any)
		for _, spec in b.list do
			local at, r, anim = spec[2], spec.rot, spec.anim
			at[1] = -at[1]
			spec.rot = r and { r[1], -r[2], -r[3] }
			if anim and anim.kind == "turn" then
				anim = table.clone(anim)
				anim.at = { -anim.at[1], anim.at[2], anim.at[3] }
				anim.axis = { anim.axis[1], -anim.axis[2], -anim.axis[3] }
				spec.anim = anim
			end
		end
		b.bar.x, b.bar.way = -b.bar.x, -1
		return b.list, b.bar
	end

	return b
end

return BagKit
