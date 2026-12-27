-- The claw machines' faces: the window is the mouth, the head sits on the roof behind the lights,
-- the hands hold on to the desk. Each body draws its own creature with these pieces.
--
-- Eyes move by three `anim` kinds of their own (PartAnim): "look" for what follows a gaze, "lid"
-- for what comes out of the head to blink, "joy" for the stars that take the pupils' place on a win.
-- Lids and stars wait inside the head, so a head is solid for HIDE studs behind an eye.
local Kit = require(script.Parent.Kit)

local Face = {}

type Rgb = { number }
type Eye = {
	x: number, y: number, z: number, -- the right eye; z is the face it sits on
	w: number, h: number,
	disc: boolean?, -- round: w is the diameter, h is ignored
	tilt: number?, -- degrees, inner corner down
	socket: Rgb?, white: Rgb?, glowing: boolean?,
	ring: Rgb?, ringSize: number?,
	pupil: Rgb?, pw: number, ph: number, -- pupil size
	cross: number?, -- how far the pupils rest toward the middle
	lid: Rgb, joy: Rgb?,
	lefty: number?, -- the left eye's size, for a goofy look
}

Face.Front = 3.4 -- the head's front: behind the lights along the roof edge
local HIDE = 1.35
local NEON = { material = "Neon" }

function Face.eyes(k: any, o: Eye)
	k.sides(function(side)
		local size = if side < 0 then o.lefty or 1 else 1
		local w, h = o.w * size, (if o.disc then o.w else o.h) * size
		local rot = { 0, 0, side * (o.tilt or 0) }
		local x, y = side * o.x, o.y
		-- `from` and `to`: studs in front of the head
		local function plate(name: string, px: number, py: number, wide: number, high: number, from: number, to: number, color: Rgb, extra: any?)
			local z, deep = o.z + (from + to) / 2, to - from
			if o.disc and wide == high then
				k.cyl(name, "z", px, py, z, deep, wide, color, Kit.with({ group = "Top" }, extra))
			else
				k.box(name, px, py, z, wide, high, deep, color, Kit.with({ group = "Top", rot = rot }, extra))
			end
		end
		plate("EyeSocket", x, y, w + 0.6, h + 0.6, -0.3, 0.24, o.socket or Kit.Dark)
		plate("Eye", x, y, w, h, -0.2, 0.5, o.white or Kit.White, if o.glowing then NEON else nil)
		local px = x - side * (o.cross or 0.2)
		local room = (w - o.pw * size) / 2 - (o.cross or 0.2)
		local look = { kind = "look", at = { px, y, o.z }, amp = room * 0.85, lift = math.max(0.1, (h - o.ph * size) / 2 * 0.75) }
		if o.ring then
			plate("Iris", px, y, o.ringSize :: number * size, o.ringSize :: number * size, 0.3, 0.6, o.ring, { anim = look })
		end
		plate("Pupil", px, y, o.pw * size, o.ph * size, 0.3, 0.74, o.pupil or Kit.Dark, { anim = look, rot = { 0, 0, 0 } })
		local glint = math.min(o.pw, o.ph, 1.5) * size * 0.42
		k.neon("Glint", px + o.pw * size * 0.2, y + o.ph * size * 0.24, o.z + 0.66, glint, glint, 0.34, Kit.White, { group = "Top", anim = look })
		-- waiting inside the head
		local lid = { kind = "lid", lift = HIDE }
		plate("Lid", x, y, w + 0.3, h + 0.3, -HIDE, 0.92 - HIDE, o.lid, { anim = lid })
		k.box("Lash", x, y - h * 0.12, o.z + 0.6 - HIDE, w * 0.8, 0.2, 0.8, Kit.Dark, { group = "Top", anim = lid, rot = rot })
		-- two squares, one on its corner, make a star with eight points
		local star = math.min(w, h) * 0.6
		for i = 0, 1 do
			k.box("JoyStar", x, y, o.z + 0.6 + i * 0.04 - HIDE, star, star, 0.5, o.joy or Kit.Gold,
				{ material = "Neon", group = "Top", rot = { 0, 0, i * 45 }, anim = { kind = "joy", lift = HIDE } })
		end
	end)
end

-- a gum over the window with teeth under it, and a few from below.
-- `top` and `low` are { x, width, height } on the right side; x = 0 stands alone in the middle.
function Face.teeth(k: any, o: { gum: Rgb, color: Rgb, top: { { number } }, low: { { number } }?, pointed: boolean?, material: string? })
	k.box("Gum", 0, 13.24, 4.3, 12.5, 0.5, 0.56, o.gum)
	local function tooth(x: number, wide: number, high: number, up: boolean)
		local way = if up then 1 else -1
		local root = if up then 4.12 else 13.02
		local extra = { group = if up then "Front" else "Top", material = o.material }
		if not o.pointed then
			k.box("Tooth", x, root + way * high / 2, 4.2, wide, high, 0.4, o.color, extra)
			return
		end
		k.box("Tooth", x, root + way * high * 0.3, 4.2, wide, high * 0.6, 0.44, o.color, extra)
		k.box("ToothTip", x, root + way * high * 0.78, 4.2, wide * 0.5, high * 0.44, 0.34, o.color, extra)
	end
	for i, row in { o.top, o.low or {} } do
		for _, t in row do
			tooth(t[1], t[2], t[3], i == 2)
			if t[1] ~= 0 then
				tooth(-t[1], t[2], t[3], i == 2)
			end
		end
	end
end

-- an arm down each side of the window, and a hand over the corner of the desk
function Face.arms(k: any, o: { arm: Rgb, joint: Rgb?, hand: Rgb, nail: Rgb?, wide: number?, nailMaterial: string?, short: boolean? })
	local wide = o.wide or 1.2
	k.sides(function(side)
		if not o.short then
			k.box("Shoulder", side * 6.7, 9.9, 2.4, 1.5, 1.7, 1.7, o.joint or o.arm)
			for i = 0, 2 do
				k.box("Arm", side * (7.05 + (i % 2) * 0.12), 8.4 - i * 1.4, 2.7 + i * 0.36, wide, 1.36, wide, if i % 2 == 1 and o.joint then o.joint else o.arm)
			end
		end
		-- the hand stays in the picture while the player looks into the pit
		k.box("Hand", side * 6.35, 4.62, 4.9, 1.9, 1.16, 2.1, o.hand, { group = "" })
		for i = -1, 1 do
			local x = side * 6.35 + i * 0.62
			k.box("Finger", x, 4.42, 6.1, 0.52, 0.86, 0.8, o.hand, { group = "" })
			k.box(if o.nail then "Nail" else "Knuckle", x, if o.nail then 4.12 else 4.5, 6.52, 0.34, if o.nail then 0.6 else 0.3, 0.3, o.nail or Kit.mix(o.hand, Kit.White, 0.4),
				{ group = "", material = o.nailMaterial })
		end
	end)
end

return Face
