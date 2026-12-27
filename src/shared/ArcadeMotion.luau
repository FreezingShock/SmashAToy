--!strict
-- Pure: how the added pieces of an Arcade's looks move, and how a new look spreads over a room
-- (client/ArcadeShow plays both, tools/arcade films them). Seconds and studs, in the room's own space.
local Kit = require(script.Parent.ArcadePieces.Kit)

local Motion = {}

type Piece = Kit.Piece
local TAU = math.pi * 2
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

-- the kinds that change their place, and the ones that change their light
Motion.Places = { spin = true, bob = true, orbit = true, turn = true, sway = true } :: { [string]: boolean }

local function round(pivot: Vector3, angle: number, at: CFrame): CFrame
	return CFrame.new(pivot) * CFrame.Angles(0, angle, 0) * CFrame.new(-pivot) * at
end

-- where a piece is at a time
function Motion.place(piece: Piece, t: number): CFrame
	local at, phase = piece.at, piece.phase or 0
	if piece.move == "spin" then
		return CFrame.new(at.Position) * CFrame.Angles(0, t * 1.5, 0) * at.Rotation
	elseif piece.move == "bob" then
		return at + Vector3.new(0, math.sin(t * 1.3 + phase * TAU) * 0.35, 0)
	elseif piece.move == "orbit" then
		return round(piece.pivot :: Vector3, t * 0.14, at)
	elseif piece.move == "turn" then
		return round(piece.pivot :: Vector3, t * 0.5, at)
	elseif piece.move == "sway" then
		-- a square hung by its corner swings to and fro under it
		local across = at:VectorToWorldSpace(Vector3.new(1, -1, 0)).Unit
		local top = at.Position + Vector3.new(0, piece.size.Y * 0.7, 0)
		return CFrame.new(top) * CFrame.fromAxisAngle(across, math.sin(t * 1.4 + phase * TAU) * 0.2) * CFrame.new(-top) * at
	end
	return at
end

-- its color and how clear it is at a time
function Motion.light(piece: Piece, t: number): (Color3, number)
	local color, clear, phase = piece.color, piece.clear or 0, piece.phase or 0
	if piece.move == "shimmer" then
		local crest = 0.5 + 0.5 * math.cos(t * 1.8 - phase * TAU)
		if clear > 0.3 then
			return color, math.min(1, clear + 0.14 * (1 - crest))
		end
		return color:Lerp(WHITE, 0.4 * crest * crest), clear
	elseif piece.move == "chase" then
		local crest = 0.5 + 0.5 * math.cos(t * 2.6 - phase * TAU)
		return color:Lerp(BLACK, 0.55 * (1 - crest)), clear
	elseif piece.move == "beat" then
		local beat = math.abs(math.sin(t * 2.2 + phase * 5.1))
		return color:Lerp(BLACK, 0.6 * (1 - beat)), clear
	elseif piece.move == "twinkle" then
		local low = 0.5 + 0.5 * math.cos(t * 1.6 + phase * TAU)
		return color, clear + (1 - clear) * 0.85 * low * low
	end
	return color, clear
end

-- a new look ------------------------------------------------------------------------------------------------

Motion.Spread = { charge = 0.3, across = 1.5, flash = 0.3, grow = 0.42, after = 0.9 }
local S = Motion.Spread

-- The light spreads as a square, like everything here is made of blocks. How far it has to go from `from` to touch
-- a part of `size` at `at`; it climbs faster than it runs.
Motion.Climb = 0.6
function Motion.reach(from: Vector3, at: Vector3, size: Vector3): number
	local gap = at - from
	return math.max(0, math.abs(gap.X) - size.X / 2, (math.abs(gap.Y) - size.Y / 2) * Motion.Climb, math.abs(gap.Z) - size.Z / 2)
end
function Motion.when(reach: number, far: number): number
	return S.charge + S.across * (reach / math.max(far, 6)) ^ 0.85
end
function Motion.front(t: number, far: number): number
	return math.max(far, 6) * math.clamp((t - S.charge) / S.across, 0, 1) ^ (1 / 0.85)
end
function Motion.seconds(): number
	return S.charge + S.across + math.max(S.flash, S.grow) + S.after
end

-- the part of a box (its low and high corner) the light has covered; nil before it touches it
function Motion.covered(from: Vector3, front: number, low: Vector3, high: Vector3): (Vector3?, Vector3?)
	local out = Vector3.new(front, front / Motion.Climb, front)
	local a, b = low:Max(from - out), high:Min(from + out)
	if b.X - a.X < 0.05 or b.Y - a.Y < 0.05 or b.Z - a.Z < 0.05 then
		return nil, nil
	end
	return a, b
end

-- How a piece of winter goes when its part of the Arcade is upgraded, `u` from 0 to 1: snow sinks, spreads and turns
-- to water, icicles drop, bulbs flare and pop, and the rest shrinks. Returns its size, place, color and clearness.
Motion.Melt = 0.45 -- seconds
local WATER = Color3.fromRGB(150, 200, 240)
function Motion.melt(piece: Piece, u: number): (Vector3, CFrame, Color3, number)
	u = math.clamp(u, 0, 1)
	local size, at, clear = piece.size, piece.at, piece.clear or 0
	if piece.kind == "snow" then
		local flat = Vector3.new(size.X * (1 + 0.25 * u), size.Y * (1 - 0.85 * u), size.Z * (1 + 0.25 * u))
		return flat, at * CFrame.new(0, (flat.Y - size.Y) / 2, 0), piece.color:Lerp(WATER, u), clear + (1 - clear) * u * u
	elseif piece.kind == "ice" then
		return size, at - Vector3.new(0, 7 * u * u, 0), piece.color:Lerp(WATER, u), clear + (1 - clear) * u * u * u
	elseif piece.kind == "bulb" then
		return size * (if u < 0.5 then 1 + u else 1.5 * (1 - u) * 2), at, piece.color:Lerp(WHITE, math.min(1, u * 2)), clear
	end
	return size * (1 - u), at, piece.color, clear
end

-- how big a piece is while it pops in (0 to 1 of its time), a little past its size on the way
function Motion.grow(u: number): number
	u = math.clamp(u, 0, 1) - 1
	return math.max(0.04, 1 + u * u * (2.7 * u + 1.7))
end

return Motion
