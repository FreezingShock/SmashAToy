--!strict
-- Makes up the strikes of a close-up weapon as they are needed. Strike number `n` always comes out
-- the same, so every player nearby sees the same combo. Pure; client/Attack plays it.
--
-- The weapon's part of it is `combo` in Shared/Attacks/<tool>:
--   length  strikes in a combo; the last one is the finisher
--   per     strikes from one place before the player jumps to another part of the toy
--   touch   the arms and weapon at the moment of the hit
--   lift, side, coil   degrees the arm draws back up, sideways, and the weapon draws back
--   turn    degrees the chest is turned at the hit: hands side by side on a handle point it across
--           the chest, so a two-handed swing ends side on, as a batter's does
--   twist, lean        degrees the waist turns and bends into it
--   hold    true for a weapon that is pushed in and kept there, not swung
--   whip    true for a weapon on a chain
--   punch   true for the empty hands: the two take turns, and the finisher is both at once
-- Angles follow AttackPose: positive x leans the body back, positive y turns it left.
local Combo = {}

export type Turn = { number }
export type Strike = {
	place: number, -- which stop of the combo this is, from 1
	angle: number, -- degrees round the toy from where the player really stands
	high: boolean, -- wants the upper part of the toy
	fresh: boolean, -- the first strike from this place
	last: boolean, -- the finisher
	kind: string,
	lean: Turn, -- how the whole body is turned at the hit
	flip: Turn, -- extra turns on the way in, all undone by the hit
	air: Turn, -- where it lands with no toy about: studs from the middle of the body
	move: { any }, -- keys for AttackPose.sample
	hand: string?, -- punches only: "right", "left" or "both"
}

-- the same number from 0 to 1 every time for the same strike and purpose
local function roll(n: number, salt: number): number
	local x = math.sin(n * 127.1 + salt * 311.7 + 17.3) * 43758.5453
	return x - math.floor(x)
end

local function between(n: number, salt: number, low: number, high: number): number
	return low + (high - low) * roll(n, salt)
end

-- the first strike of the combo after the one `n` is in
function Combo.after(spec: any, n: number): number
	return (n // spec.length + 1) * spec.length
end

-- Where a strike comes from: in front, one side, behind, the other side, then the finisher from
-- the front again, over the top.
local function placeOf(spec: any, n: number): (number, number, boolean, boolean, boolean)
	local combo, step = n // spec.length, n % spec.length
	local stops = math.ceil(spec.length / spec.per)
	local stop = step // spec.per
	local way = if roll(combo, 1) < 0.5 then -1 else 1
	local final = stop == stops - 1
	local angle
	if final then
		angle = between(combo, 2, -25, 25)
	elseif stop == 0 then
		angle = between(combo, 3, -30, 30)
	else
		-- the stops between are spread over the way round
		angle = way * (360 * stop / (stops - 1) + between(combo * 8 + stop, 4, -20, 20))
	end
	return stop + 1, (angle + 180) % 360 - 180, final, step % spec.per == 0, step == spec.length - 1
end

-- where in the toy the next strike will come from, so the spot can be looked for in time
function Combo.place(spec: any, n: number): (number, boolean)
	local _, angle, final = placeOf(spec, n)
	return angle, final
end

-- Where the body really goes. It stays on one side of the toy for a few stops, starting with the
-- side the player is on, then blinks to another: the camera only has to move when the side changes.
-- It goes by time, not by strikes, so clicking for each one has the same rhythm as holding.
Combo.Stay = 3.6 -- seconds on each side
local SPREAD, ONWARD = 0.2, 45 -- how much of the way round one side takes; degrees to the next side
-- The order of the sides: round one way, back past the front and round the other. Each is next to the
-- one before, and none is far from the player's own side, so letting go is never a big jump home.
local ORDER = { 0, 1, 2, 1, 0, -1, -2, -1 }

-- whether the strike after the one at `now` goes on to the next side. `began` is when this side did,
-- `gap` the seconds between strikes.
function Combo.onward(began: number, now: number, gap: number): boolean
	return now + gap * 1.5 - began > Combo.Stay
end

-- degrees round the toy from the player: strike `n` on the side numbered `side` from 0, and the middle of that side
function Combo.route(spec: any, n: number, side: number): (number, number)
	local _, angle = placeOf(spec, n)
	local middle = ORDER[side % #ORDER + 1] * ONWARD
	return middle + angle * SPREAD, middle
end

-- degrees from strike `n` to each stop of the `more` strikes after it on its side, its own (0) first
function Combo.coming(spec: any, n: number, more: number): { number }
	local here = Combo.route(spec, n, 0)
	local list = { 0 }
	for next = n + 1, n + more do
		if next % spec.length % spec.per == 0 then
			table.insert(list, (Combo.route(spec, next, 0)) - here)
		end
	end
	return list
end

-- each kind: the way the weapon travels (degrees: 0 from the right, 90 from above, 180 from the
-- left, -90 from below), the lean of the body and the turns it makes when it has room for them
local Kinds: { [string]: { path: number, lean: Turn, flip: Turn } } = {
	smash = { path = 90, lean = { -12, 0, 0 }, flip = { -360, 0, 0 } },
	cross = { path = 10, lean = { -4, 0, 16 }, flip = { 0, -360, 0 } },
	back = { path = 170, lean = { -4, 0, -16 }, flip = { 0, 360, 0 } },
	chop = { path = 50, lean = { -10, 0, 24 }, flip = { 0, 0, 360 } },
	slash = { path = 130, lean = { -10, 0, -24 }, flip = { 0, 0, -360 } },
	rise = { path = -80, lean = { 18, 0, 0 }, flip = { 360, 0, 0 } },
	dive = { path = 90, lean = { -58, 0, 0 }, flip = { -360, 0, 0 } },
	wheel = { path = 75, lean = { -14, 0, 68 }, flip = { 0, 0, 360 } },
	kick = { path = 105, lean = { -14, 0, -68 }, flip = { 0, 0, -360 } },
	-- punches: no tipping and no flips, so the player always faces what they hit
	straight = { path = 90, lean = { 0, 0, 0 }, flip = { 0, 0, 0 } },
	hook = { path = 0, lean = { 0, 0, 0 }, flip = { 0, 0, 0 } },
	upper = { path = -90, lean = { 0, 0, 0 }, flip = { 0, 0, 0 } },
	haymaker = { path = 45, lean = { 0, 0, 0 }, flip = { 0, 0, 0 } },
	slam = { path = 90, lean = { 0, 0, 0 }, flip = { 0, 0, 0 } },
}
local SWINGS = { "smash", "cross", "back", "chop", "slash", "rise", "wheel", "kick" }

local function kindOf(spec: any, combo: number, step: number, last: boolean): string
	if last then
		return if spec.punch then "slam" else "dive"
	end
	-- a walk through the list that never repeats itself
	local stride = if roll(combo, 5) < 0.5 then 1 else 5
	local list = spec.kinds or SWINGS
	return list[(math.floor(roll(combo, 6) * #list) + step * stride) % #list + 1]
end

local function plus(a: Turn?, x: number, y: number, z: number): Turn
	local v = a or { 0, 0, 0 }
	return { (v[1] or 0) + x, (v[2] or 0) + y, (v[3] or 0) + z }
end

local function legs(n: number, side: number, deep: number): { [string]: Turn }
	local lead = between(n, 7, 20, 36) * deep
	local trail = -between(n, 8, 16, 30) * deep
	local right = side < 0
	return {
		rightLeg = { if right then lead else trail, 0, 0 }, leftLeg = { if right then trail else lead, 0, 0 },
		rightKnee = { -between(n, 9, 14, 40) * deep }, leftKnee = { -between(n, 10, 14, 40) * deep },
	}
end

-- a swing: drawn back along its path, through the toy, and on out the other side
local function swing(data: any, n: number, path: number, last: boolean): { any }
	local spec, hit = data.combo, data.hit
	local angle = math.rad(path + between(n, 11, -12, 12))
	local up, side = math.sin(angle), math.cos(angle)
	local force = between(n, 12, 0.88, 1.12) * (if last then 1.12 else 1)
	local touch = spec.touch
	local elbow = (touch.rightElbow or { 0 })[1]
	local turn = spec.turn or 0
	local coil = spec.coil * (if up > -0.3 then 1 else -0.3)

	local back: any = {
		right = plus(touch.right, spec.lift * up * force * (if up < 0 then 0.8 else 1), 0, side * spec.side * force),
		rightElbow = { elbow + between(n, 13, 22, 40) },
		tool = plus(touch.tool, coil * force, 0, -18 * side),
		waist = { spec.lean * up, turn * 0.3 - spec.twist * side * force, 0 },
		head = { 0, spec.twist * side * 0.7 - turn * 0.3, 0 },
		body = { 0, 0, 0 },
		hop = { 0, if up < 0 then -0.35 else 0.2, 0 },
	}
	local at: any = {
		right = touch.right, rightElbow = touch.rightElbow, tool = touch.tool,
		waist = { -spec.lean * (0.6 + 0.4 * up), turn + spec.twist * 0.35 * side, 0 },
		head = { 5, -spec.twist * 0.25 * side - turn * 0.8, 0 },
		body = { 0, 0, 0 },
		hop = { 0, if up < 0 then 0.15 else -0.25, 0 },
	}
	local on: any = {
		right = plus(touch.right, -22 * up, 0, -side * spec.side * 0.7),
		rightElbow = { elbow + 14 },
		waist = { -spec.lean * up, turn + spec.twist * 0.75 * side, 0 },
	}
	if not spec.whip then
		on.tool = plus(touch.tool, -26, 0, 0) -- the wrists let the head carry on past the hit
	end
	for name, turn in legs(n, side, 1) do
		at[name] = turn
	end
	for name, turn in legs(n + 1000, -side, 0.6) do
		back[name] = turn
	end
	if spec.whip then
		back.left, back.leftElbow = { 60, 0, -10 }, { 90 }
		if roll(n, 14) < 0.3 then
			-- once right round before it lands
			back.flail = { 95 - 230, 0 }
			at.flail = { 95 - 360, 0 }
			on.flail = { 95 - 540, 0 }
		else
			back.flail = { 95 + 140 * (if up >= -0.3 then 1 else -1), side * 45 }
			at.flail = { 95, 0 }
			on.flail = { if up >= -0.3 then 0 else 185, -side * 35 }
		end
	end
	local ready: any = {
		-- as it is carried, so that it never cuts into the player on the way back
		right = data.carry.right, rightElbow = data.carry.rightElbow, tool = data.carry.tool, waist = { -4, 0, 0 }, head = { 0, 0, 0 },
		body = { 0, 0, 0 }, hop = { 0, -0.1, 0 }, rightLeg = { 10, 0, 0 }, leftLeg = { -10, 0, 0 }, rightKnee = { -12 }, leftKnee = { -12 },
	}
	local windUp = hit * (if spec.whip then 0.45 else 0.55)
	return {
		{ windUp, back, "out" },
		{ hit, at, if spec.whip then "smooth" else "into" },
		{ hit + 0.09, on, "out" },
		{ hit + 0.09 + math.max(0.12, hit), ready },
	}
end

-- a push: braced behind a tool that does its own work
local function push(data: any, n: number): { any }
	local touch = data.combo.touch
	local lean = between(n, 11, 0.8, 1.25)
	local side = if roll(n, 15) < 0.5 then -1 else 1
	local at = table.clone(touch)
	at.waist = plus(nil, -data.combo.lean * lean, data.combo.twist, 0)
	at.head = { 10, -10, 0 }
	at.hop = { 0, -0.2, 0 }
	for name, turn in legs(n, side, 1) do
		at[name] = turn
	end
	return {
		{ data.hit, at },
		{ data.hit + 0.08, { right = plus(touch.right, between(n, 12, 5, 13), 0, 0), hop = { 0, -0.2, -0.22 } } },
		{ data.hit + 0.18, { right = touch.right, hop = { 0, -0.2, 0 } } },
	}
end

-- the same pose with the other arm and leg
local function mirror(pose: any): any
	local swap = {
		right = "left", left = "right", rightElbow = "leftElbow", leftElbow = "rightElbow",
		rightLeg = "leftLeg", leftLeg = "rightLeg", rightKnee = "leftKnee", leftKnee = "rightKnee",
	}
	local out = {}
	for name, value in pose do
		local copy = table.clone(value)
		if name ~= "hop" and not string.find(name, "Elbow") and not string.find(name, "Knee") then
			copy[2], copy[3] = -(value[2] or 0), -(value[3] or 0)
		end
		out[swap[name] or name] = copy
	end
	return out
end

-- where each punch is drawn back to and where it lands, thrown with the right hand. `side` is how
-- hard the hips turn into it.
local Punches = {
	straight = { back = { 40, 0, 10 }, backElbow = 110, at = { 90, 0, -12 }, atElbow = 4, twist = 0.8 },
	hook = { back = { 66, 0, 52 }, backElbow = 84, at = { 84, 0, -30 }, atElbow = 26, twist = 1.1 },
	upper = { back = { 20, 0, 10 }, backElbow = 100, at = { 80, 0, -10 }, atElbow = 30, twist = 0.7 },
	haymaker = { back = { 92, 0, 56 }, backElbow = 70, at = { 88, 0, -22 }, atElbow = 10, twist = 1.2 },
}

-- A punch: the fist goes from the chin straight at the toy and the other one guards; the finisher
-- is both at once. The back stays upright and the head stays on the toy.
local function punch(data: any, n: number, kind: string, hand: string): { any }
	local spec, hit = data.combo, data.hit
	local force = between(n, 12, 0.9, 1.1)
	local back: any, at: any, on: any
	if hand == "both" then
		back = {
			right = { 40, 0, 6 }, left = { 40, 0, -6 }, rightElbow = { 112 }, leftElbow = { 112 },
			waist = { 3, 0, 0 }, head = { 0, 0, 0 }, body = { 0, 0, 0 }, hop = { 0, 0, 0 },
		}
		at = {
			right = { 90, 0, -10 }, left = { 90, 0, 10 }, rightElbow = { 4 }, leftElbow = { 4 },
			waist = { -4, 0, 0 }, head = { 0, 0, 0 }, body = { 0, 0, 0 }, hop = { 0, 0, 0 },
		}
		on = {
			right = { 94, 0, -8 }, left = { 94, 0, 8 }, rightElbow = { 8 }, leftElbow = { 8 },
			waist = { -6, 0, 0 },
		}
		for name, turn in legs(n, 1, 0.9) do
			at[name] = turn
		end
		for name, turn in legs(n + 1000, -1, 0.5) do
			back[name] = turn
		end
	else
		local shape = Punches[kind]
		local guard, guardElbow = { 58, 0, 16 }, { 118 }
		local turned = spec.twist * shape.twist * force
		back = {
			right = shape.back, rightElbow = { shape.backElbow * force }, left = guard, leftElbow = guardElbow,
			waist = { 2, -turned, 0 }, head = { 0, turned, 0 }, body = { 0, 0, 0 }, hop = { 0, 0, 0 },
		}
		at = {
			right = shape.at, rightElbow = { shape.atElbow }, left = { 46, 0, 8 }, leftElbow = { 126 },
			waist = { -3, turned * 0.7, 0 }, head = { 0, -turned * 0.7, 0 }, body = { 0, 0, 0 }, hop = { 0, 0, 0 },
		}
		on = {
			right = plus(shape.at, 3, 0, -6), rightElbow = { shape.atElbow + 6 },
			waist = { -4, turned, 0 }, head = { 0, -turned, 0 },
		}
		for name, turn in legs(n, -1, 0.7) do
			at[name] = turn
		end
		for name, turn in legs(n + 1000, 1, 0.4) do
			back[name] = turn
		end
		if hand == "left" then
			back, at, on = mirror(back), mirror(at), mirror(on)
		end
	end
	local ready: any = {
		right = { 56, 0, -12 }, rightElbow = { 112 }, left = { 56, 0, 12 }, leftElbow = { 112 },
		waist = { -2, 0, 0 }, head = { 0, 0, 0 }, body = { 0, 0, 0 }, hop = { 0, -0.05, 0 },
		rightLeg = { 12, 0, 0 }, leftLeg = { -12, 0, 0 }, rightKnee = { -16 }, leftKnee = { -16 },
	}
	return {
		{ hit * 0.55, back, "out" },
		{ hit, at, "into" },
		{ hit + 0.06, on, "out" },
		{ hit + 0.06 + math.max(0.14, hit), ready },
	}
end

function Combo.strike(data: any, n: number): Strike
	local spec = data.combo
	local place, angle, final, fresh, last = placeOf(spec, n)
	-- a held tool keeps one stance for as long as it stays in one place
	local pose = if spec.hold then n // spec.per * spec.per else n
	local kind = kindOf(spec, n // spec.length, if spec.hold then place else n % spec.length, if spec.hold then final else last)
	local info = Kinds[kind]
	-- a quick weapon has no time for a whole turn
	local share = if data.hit < 0.15 then 0.5 else 1
	local flips = fresh and (place > 1 or roll(n, 16) < 0.5) or last
	local side = math.cos(math.rad(info.path))
	local hand: string? = nil
	if spec.punch then
		hand = if last then "both" elseif n % 2 == 0 then "right" else "left"
		if hand == "left" then -- the whole punch is the other way round
			info = {
				path = 180 - info.path,
				lean = { info.lean[1], -info.lean[2], -info.lean[3] },
				flip = { info.flip[1], -info.flip[2], -info.flip[3] },
			}
		end
		side = if hand == "left" then -0.7 else 0.7
	end
	return {
		hand = hand, place = place, angle = angle, high = not spec.punch and (final or kind == "wheel" or kind == "kick"), fresh = fresh, last = last, kind = kind,
		lean = {
			info.lean[1] + between(pose, 17, -6, 6), between(pose, 18, -10, 10), info.lean[3] + between(pose, 19, -6, 6),
		},
		flip = if flips then { info.flip[1] * share, info.flip[2] * share, info.flip[3] * share } else { 0, 0, 0 },
		air = if spec.punch
			then { side * -0.4, between(pose, 21, 0.6, 1.3), -between(pose, 22, 2.8, 3.6) }
			elseif last and not spec.hold
			then { 0, -2.6, -4.6 }
			elseif spec.hold then { (if n % 2 == 0 then 1.5 else -1.5), between(n, 21, -0.2, 1.4), -between(pose, 22, 4, 5.4) } -- carving at nothing
			else { -side * 0.8 + between(pose, 20, -0.6, 0.6), between(pose, 21, -0.4, 1.7), -between(pose, 22, 3.6, 5.6) },
		move = if spec.punch then punch(data, n, kind, hand :: string)
			elseif spec.hold then push(data, n)
			else swing(data, n, info.path, last),
	}
end

-- Back to where the player stands: how the body turns on the way down (undone by the landing), and
-- the pose, which ends standing still. `Combo.Home` is how long it takes.
Combo.Home = 0.5

-- Seconds from the start of a strike until a combo on a toy is over, if nothing follows. Someone who
-- clicks for every strike leaves gaps; the body, the camera and the combo wait for them, so that
-- clicking looks as calm as holding. `interval` is the weapon's, as fast as it swings right now.
function Combo.wait(interval: number): number
	return math.max(0.9, interval + 0.45)
end
Combo.Lands = 0.3 -- seconds until the feet are down

-- `punching` walks back upright, with no flip.
function Combo.home(n: number, punching: boolean?): (Turn, { any })
	if punching then
		local still = {
			hop = { 0, 0, 0 }, waist = { 0, 0, 0 }, head = { 0, 0, 0 }, body = { 0, 0, 0 },
			rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 },
		}
		return { 0, 0, 0 }, { { Combo.Lands, still }, { Combo.Home, still } }
	end
	local pick = roll(n, 23)
	local flip = if pick < 0.4 then { 360, 0, 0 } elseif pick < 0.7 then { 0, 360, 0 } else { -360, 0, 0 }
	return flip, {
		{ 0.14, {
			hop = { 0, 0, 0 }, waist = { -22, 0, 0 }, head = { 0, 0, 0 }, body = { 0, 0, 0 },
			rightLeg = { 62, 0, 0 }, leftLeg = { 50, 0, 0 }, rightKnee = { -88 }, leftKnee = { -80 },
		}, "out" },
		{ Combo.Lands, {
			hop = { 0, -0.55, 0 }, waist = { -18, 0, 0 },
			rightLeg = { 44, 0, 0 }, leftLeg = { 12, 0, 0 }, rightKnee = { -74 }, leftKnee = { -58 },
		} },
		{ Combo.Home, {
			hop = { 0, 0, 0 }, waist = { 0, 0, 0 },
			rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 },
		} },
	}
end

return Combo
