-- Smash tools: what each one costs and how it breaks a toy. Damage is power x the hammer
-- upgrade's damage, so upgrades matter for every tool. Tools only change how fast a toy
-- breaks; what its parts sell for never changes.
--   interval  seconds before any tool can be used again
--   cooldown  seconds before this same tool can be used again
--   shape     weights for x, y, z distance: a bigger number makes the cut thinner that way
--   delay     seconds between using it and the hit (fuse or flight time)

local Tools = {}

export type Tool = {
	id: string,
	name: string,
	about: string,
	cost: number,
	power: number,
	interval: number,
	cooldown: number,
	reach: number,
	shape: { number },
	pieces: number,
	fling: number,
	delay: number,
	kind: string, -- "swing", "throw", "rocket", "zap" or "nuke"
	shake: number,
}

local ROUND = { 1, 1, 1 }

Tools.List = {
	{ id = "hammer", name = "Hammer", about = "Trusty and steady", cost = 0, power = 1, interval = 0.55,
		cooldown = 0, reach = 18, shape = ROUND, pieces = 10, fling = 1, delay = 0, kind = "swing", shake = 0.5 },
	{ id = "nunchucks", name = "Noodle Nunchucks", about = "Very fast little whacks", cost = 120, power = 0.55,
		interval = 0.25, cooldown = 0, reach = 18, shape = ROUND, pieces = 5, fling = 0.8, delay = 0, kind = "swing",
		shake = 0.25 },
	{ id = "bat", name = "Slugger Bat", about = "Wide hit that sends parts flying", cost = 350, power = 2.4,
		interval = 0.9, cooldown = 0, reach = 18, shape = { 0.4, 2, 1 }, pieces = 12, fling = 1.8, delay = 0,
		kind = "swing", shake = 0.9 },
	{ id = "saw", name = "Buzz Saw", about = "Hold to slice straight through", cost = 900, power = 0.4,
		interval = 0.15, cooldown = 0, reach = 18, shape = { 12, 0.3, 0.6 }, pieces = 4, fling = 0.7, delay = 0,
		kind = "swing", shake = 0.15 },
	{ id = "dynamite", name = "Boom Bundle", about = "Toss it, wait, boom", cost = 1800, power = 9,
		interval = 0.5, cooldown = 6, reach = 32, shape = ROUND, pieces = 16, fling = 1.7, delay = 1.3, kind = "throw",
		shake = 1.4 },
	{ id = "zapper", name = "Zap Rod", about = "Lightning drills from top to bottom", cost = 3500, power = 8,
		interval = 0.5, cooldown = 5, reach = 32, shape = { 3, 0.08, 3 }, pieces = 12, fling = 1.2, delay = 0.35,
		kind = "zap", shake = 1 },
	{ id = "rocket", name = "Pocket Rocket", about = "Fast, far and loud", cost = 7000, power = 16,
		interval = 0.5, cooldown = 10, reach = 40, shape = ROUND, pieces = 18, fling = 2, delay = 0.6, kind = "rocket",
		shake = 1.8 },
	{ id = "nuke", name = "Mini Nuke", about = "Flattens almost anything", cost = 20000, power = 80,
		interval = 1, cooldown = 45, reach = 40, shape = ROUND, pieces = 30, fling = 2.4, delay = 2.5, kind = "nuke",
		shake = 3 },
} :: { Tool }

local byId: { [string]: Tool } = {}
for _, tool in Tools.List do
	byId[tool.id] = tool
end

function Tools.get(id: any): Tool?
	return byId[id]
end

return Tools
