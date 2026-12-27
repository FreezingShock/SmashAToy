-- Where a film camera is at a moment of a shot. Pure numbers, used by client/Film.luau.
-- Points are { x, y, z } in the space of the shot's anchor: +Z is the side the player stands on, +X is
-- the player's right as they face it. A path is one of:
--   { keys = { { t = 0, eye = {..}, look = {..}, fov = 50 }, { t = 3, ... } } }     eased from key to key
--   { orbit = { from = 20, to = 110, far = 24, high = 9, farTo = 18, highTo = 6 }, look = {..}, fov = 50 }
--       degrees round the anchor, 0 on +Z
local FilmPath = {}

export type Point = { number }
export type Key = { t: number, eye: Point, look: Point, fov: number? }
export type Path = {
	keys: { Key }?,
	orbit: { from: number, to: number, far: number, high: number, farTo: number?, highTo: number? }?,
	look: Point?,
	fov: number?,
}

FilmPath.Fov = 55

local function vector(p: Point): Vector3
	return Vector3.new(p[1], p[2], p[3])
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- eye, look and field of view, `t` seconds into a shot that lasts `length`
function FilmPath.at(path: Path, t: number, length: number): (Vector3, Vector3, number)
	local orbit = path.orbit
	if orbit then
		-- an even turn, so any piece cut out of it moves at the same speed
		local along = math.clamp(t / math.max(length, 1e-3), 0, 1)
		local angle = math.rad(orbit.from + (orbit.to - orbit.from) * along)
		local far = orbit.far + ((orbit.farTo or orbit.far) - orbit.far) * along
		local high = orbit.high + ((orbit.highTo or orbit.high) - orbit.high) * along
		return Vector3.new(math.sin(angle) * far, high, math.cos(angle) * far), vector(path.look or { 0, 4, 0 }), path.fov or FilmPath.Fov
	end
	local keys = assert(path.keys, "a film path needs keys or an orbit")
	local before, after = keys[1], keys[#keys]
	for i, key in keys do
		if key.t <= t then
			before, after = key, keys[i + 1] or key
		end
	end
	if t < keys[1].t then
		after = keys[1]
	end
	local along = if after.t > before.t then ease((t - before.t) / (after.t - before.t)) else 0
	local fov = before.fov or path.fov or FilmPath.Fov
	local fovTo = after.fov or path.fov or FilmPath.Fov
	return vector(before.eye):Lerp(vector(after.eye), along), vector(before.look):Lerp(vector(after.look), along), fov + (fovTo - fov) * along
end

-- The camera for a toy of any size: it looks from the same side as `eye` and `look` say, as far off as it takes
-- for the toy to be `share` of the picture's height, or almost its width. The heights of a fitted path are in
-- toys, not studs: a look of { 0, 0.5, 0 } is the middle of the toy.
function FilmPath.fit(eye: Vector3, look: Vector3, size: Vector3, fov: number, aspect: number, share: number): (Vector3, Vector3)
	local at = Vector3.new(look.X, look.Y * size.Y, look.Z)
	local tan = math.tan(math.rad(fov / 2))
	local wide = math.max(size.X, size.Z)
	local far = math.max(size.Y / (2 * tan * share), wide / (2 * tan * aspect * FilmPath.Width)) + wide / 2
	-- `eye` is a direction, and its length a slow push: 1 is the distance worked out here
	return at + eye * far, at
end
FilmPath.Width = 1.05 -- of the picture's width, for a toy that is wider than tall: its edges may touch

-- What is wrong with a path, or nil: keys out of order or numbers missing.
function FilmPath.check(path: Path): string?
	if path.orbit then
		return nil
	end
	if not path.keys or #path.keys == 0 then
		return "no keys and no orbit"
	end
	for i, key in path.keys do
		if #key.eye ~= 3 or #key.look ~= 3 then
			return `key {i} needs three numbers for eye and look`
		elseif i > 1 and key.t <= path.keys[i - 1].t then
			return `key {i} is not after the one before`
		end
	end
	return nil
end

return FilmPath
