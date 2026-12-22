-- How each thing's cubes behave while it changes (Shared/Morph). The steps, the word and the timing
-- are the same for everything; a style only decides how the big blocks travel and which way a new
-- level runs over the model. To give something its own, add a style and name it when you start the show.
--   orbit  where a block is while it flies, in the machine's space (about 22 tall, front toward +Z)
--   hop    how a block comes in to land, added to the straight way; `u` runs from 0 to 1
--   wave   for a new level: when a spot is reached, 0 first to 1 last; x, y and z run from 0 to 1
local MorphStyles = {}

-- one block's own numbers: angle in radians, height in studs, radius in studs, pick from 0 to 1
export type Lane = { angle: number, height: number, radius: number, pick: number }
export type Style = {
	orbit: (lane: Lane, age: number, t: number) -> Vector3,
	hop: (lane: Lane, u: number) -> Vector3,
	wave: (x: number, y: number, z: number) -> number,
}

local PI = math.pi
local FLAT = 0.48 -- a ring is this much flatter front to back, so the camera sees all of it

local function ring(turn: number, wide: number, y: number): Vector3
	return Vector3.new(math.cos(turn) * wide, y, 1.6 + math.sin(turn) * wide * FLAT)
end

local function drop(_: Lane, u: number): Vector3
	return Vector3.new(0, math.sin(u * PI) * 2.6, 0)
end

local function upward(_: number, y: number, _: number): number
	return y
end

MorphStyles.List = {
	-- claw machines: a helix that speeds up
	swirl = {
		orbit = function(lane, age, t)
			return ring(lane.angle + age * 1.2 + age * age * 1.1, lane.radius, lane.height + math.sin(t * 2.4 + lane.angle) * 0.7)
		end,
		hop = drop,
		wave = upward,
	},
	-- the claw: hoisted up and swinging under the ceiling, then lowered
	claw = {
		orbit = function(lane, age, t)
			local swing = math.sin(t * 3.4 + lane.angle) * 1.8
			return ring(lane.angle + age * 1.1, lane.radius * 0.8 + swing, 12 + lane.height * 0.4 + math.sin(t * 5 + lane.angle * 2) * 0.5)
		end,
		hop = function(lane, u)
			return Vector3.new(math.sin(u * PI * 3 + lane.angle) * 1.1 * (1 - u), math.sin(u * PI) * 4.5, 0)
		end,
		wave = function(_, y)
			return 1 - y
		end,
	},
	-- the bag: sucked into a funnel that empties again
	bag = {
		orbit = function(lane, age, t)
			local deep = 0.5 + 0.5 * math.sin(t * 2.6 + lane.pick * 5)
			return ring(lane.angle + age * (3.4 - 2 * deep), 2 + lane.radius * 0.95 * deep, 2.5 + 14 * deep)
		end,
		hop = function(lane, u)
			local out = math.sin(u * PI)
			return Vector3.new(math.cos(lane.angle) * 3 * out, out * 3.4, math.sin(lane.angle) * 3 * out)
		end,
		wave = upward,
	},
	-- the buyer: a fountain of coins
	buyer = {
		orbit = function(lane, age, t)
			local u = (t * 0.85 + lane.pick) % 1
			return ring(lane.angle + age * 0.5, 1.5 + (lane.radius - 0.5) * u, 3 + 52 * u * (1 - u))
		end,
		hop = function(_, u)
			return Vector3.new(0, math.abs(math.sin(u * PI * 2)) * 3 * (1 - u * 0.5), 0)
		end,
		wave = function(x)
			return x
		end,
	},
	-- the magnet: two clumps on its poles that trade places
	magnet = {
		orbit = function(lane, _, t)
			local side = if lane.pick < 0.5 then -1 else 1
			local trade = math.sin(math.clamp(math.sin(t * 2.6) * 1.8, -1, 1) * PI / 2)
			return Vector3.new(side * trade * 8 + math.cos(lane.angle + t * 4) * 2.6, 10 + math.sin(lane.angle * 2 + t * 4) * 4,
				1.6 + side * math.sqrt(1 - math.min(trade * trade, 1)) * 5 + math.sin(lane.angle + t * 4) * 1.6)
		end,
		hop = function(lane, u) -- pulled in from the side, and it snaps
			return Vector3.new((if lane.pick < 0.5 then -1 else 1) * (1 - u) * u * 14, 0, 0)
		end,
		wave = function(x, y)
			return y * 0.6 + math.abs(x - 0.5) * 0.8
		end,
	},
	-- the core cracker: a shell that cracks open and breathes round its middle
	core = {
		orbit = function(lane, age, t)
			local tilt = math.acos(1 - 2 * lane.pick)
			local wide = 8 + 2.4 * math.sin(t * 5.2)
			local turn = lane.angle + age * 1.3
			return Vector3.new(math.sin(tilt) * math.cos(turn) * wide, 10 + math.cos(tilt) * wide * 0.85, 1.6 + math.sin(tilt) * math.sin(turn) * wide * 0.6)
		end,
		hop = function(lane, u)
			local out = math.sin(u * PI) * 3
			return Vector3.new(math.cos(lane.angle) * out, (lane.pick - 0.3) * out, math.sin(lane.angle) * out * 0.6)
		end,
		wave = function(x, y, z)
			return math.min(1, 1.6 * math.sqrt((x - 0.5) ^ 2 + (y - 0.5) ^ 2 + (z - 0.5) ^ 2))
		end,
	},
	-- the battery: jumps from spot to spot like a spark
	frenzy = {
		orbit = function(lane, _, t)
			local beat = t * 5 + lane.pick
			local step, u = math.floor(beat), math.min(1, (beat % 1) * 2.6)
			u = u * u * (3 - 2 * u)
			local function spot(n: number): Vector3
				local turn = lane.angle + n * 0.85
				return ring(turn, lane.radius * (0.75 + 0.25 * math.sin(n * 2.4 + lane.angle)), lane.height + 2.6 * math.sin(n * 1.9 + lane.angle * 3))
			end
			return spot(step):Lerp(spot(step + 1), u)
		end,
		hop = function(lane, u)
			return Vector3.new((1 - u) * (if math.floor(u * 6) % 2 == 0 then 1.4 else -1.4) * math.cos(lane.angle), math.sin(u * PI) * 3, 0)
		end,
		wave = function(x, y, z) -- struck in patches
			return (math.sin(x * 9.1 + y * 5.3 + z * 7.7) * 43.7) % 1
		end,
	},
	-- weapons: a slash that tilts as it goes round
	weapon = {
		orbit = function(lane, age, t)
			local turn = lane.angle * 0.7 + age * 1.6 + age * age * 1.2
			local at = ring(turn, lane.radius, 10 + (lane.height - 10) * 0.35)
			return at + Vector3.new(0, math.cos(turn) * 4.5 * math.sin(t * 1.7), 0)
		end,
		hop = drop,
		wave = function(x, y)
			return (x + y) / 2
		end,
	},
	-- workers: a round dance, each hopping on its own beat
	worker = {
		orbit = function(lane, age, t)
			return ring(lane.angle + age * 1.5, lane.radius, 2 + lane.height * 0.6 + 3.5 * math.abs(math.sin(t * 4 + lane.pick * 6)))
		end,
		hop = drop,
		wave = upward,
	},
} :: { [string]: Style }

function MorphStyles.get(name: string?): Style
	return MorphStyles.List[name or "swirl"] or MorphStyles.List.swirl
end

return MorphStyles
