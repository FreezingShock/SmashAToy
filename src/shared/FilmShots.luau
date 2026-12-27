-- The shots the film kit can take, by id. Data only: server/Film.luau sets a shot up, client/Film.luau
-- plays and films it, and tools/film/videos/*.json cuts them together. How to use it: docs/guides/film.md
--
--   state    who is playing: a row of `States` below
--   toy      put on the pad first: { id, trait, size, smashed }
--   tool     the weapon in hand
--   anchor   what the camera and the places are measured from: pad, claw, drop, cannon, sell, rebirth, room
--   stand    where the player starts, { x, z } from the anchor, facing it
--   path     the camera (shared/FilmPath). Without one the game's own camera is filmed
--   keep     parts of the HUD that stay: health, coins, popups. The claw game's own screen always does
--   seconds  how long it runs. A shot that waits for something (`untilMark`) ends 2.5 s after it, or here
--   orNot    with `untilMark`: the take is kept when the mark never comes (the toy survived)
--   does     what the player does: { seconds, action, argument }. Screen: hold SECONDS, walk {x,z},
--            open WINDOW, close, rebirth. Server: play MACHINE, upgrade (the claw, to its next rarity), sell, smash SHARE, toy { id, ... },
--            build { ids of shared/Builds }, set { fields of the save }
--   aim      seconds the player looks around before pressing, when a story talks over the machine
--   prize    the pad gets the toy this claw shot won, so film that one first, in the same Play session.
--            `smashed` is how much of it is gone already
--   clean    the machine's own screen is hidden until the reveal
--   calm     the room round the pad goes dark: no glow, signs, damage numbers or snow (client/FilmCalm)
--   fits     the toy fills this share of the picture's height, whatever its size. The path is then written in
--            toys: `eye` is a direction as long as the push (1 = the distance worked out), `look` a height in toys
--   crew     the hired workers stay. Otherwise they are sent home, because they finish a toy in seconds;
--            a shot with a crew puts its toy down with `does`, so that there is something left to see
--   fill     smash a big toy first and bag all of it, so there is something to sell
local FilmShots = {}

export type Shot = {
	about: string,
	state: string,
	toy: { [string]: any }?,
	tool: string?,
	anchor: string,
	stand: { number }?,
	path: any?,
	keep: { string }?,
	seconds: number,
	untilMark: string?,
	orNot: boolean?,
	does: { { any } }?,
	set: { [string]: any }?,
	fill: boolean?,
	crew: boolean?,
	prize: string?,
	smashed: number?,
	clean: boolean?,
	aim: number?,
	calm: boolean?,
	fits: number?,
}

-- The camera ends up `Back` times as far as a path says, and up to half as far again for a tall toy. The
-- room is 48 studs from the pad to each wall, with furniture in the last 5: past that it films its insides.
-- How much farther back every camera stands than its path says, so that the toy, the player and the
-- Arcade round them all fit in a tall picture. Shots of the whole room are far enough already.
FilmShots.Back = 1.35
-- The same for a wide picture (record.py --landscape): the player, the toy and the Arcade round them.
FilmShots.BackWide = 1.6
FilmShots.Farthest = 42 -- studs from the pad's middle: past that the camera is inside a stand

-- Three players at three points of the game. `set` goes through the same limits as a loaded save.
FilmShots.States = {
	new = { preset = "fresh", set = { starter = true, built = { pad = true, sell = true, claw = true, rail = true } } },
	-- an Arcade with nothing in it yet and the coins for all of it
	empty = { preset = "late", set = { coins = 1e9, cannonTier = 0, built = { pad = true, sell = true } } },
	mid = { preset = "mid", set = {} },
	late = { preset = "max", set = { rebirths = 1, run = 1.5e9 } }, -- more than Prestige.goal, so R2 can press the button
	-- one step before the top machine, with the coins for it
	rising = { preset = "tier6", set = { coins = 1e9 } },
}

local COLOSSAL = { id = "dozer_dino", trait = "golden", size = "colossal" }

-- Four workers with four weapons, trained just enough that a toy takes them several hits (a full crew bursts
-- it in one). The save's own limits apply, so it is a crew a player can have.
local function crewOf(level: number): { [string]: any }
	local function one(kind: string, name: string, weapon: string, look: number): any
		return { kind = kind, name = name, weapon = weapon, look = look, level = 5, stars = 3 }
	end
	return {
		workers = { w1 = one("robot", "Bolt", "nunchucks", 6), w2 = one("ninja", "Pixel", "bat", 5), w3 = one("knight", "Biscuit", "hammer", 3), w4 = one("dragon", "Ember", "saw", 7) },
		crew = { "w3", "w4", "w1", "w2" },
		toolLevels = { hammer = level, bat = level, saw = level, nunchucks = level },
	}
end

-- a push from the player's shoulder toward the toy
local function shoulder(near: number, far: number, seconds: number): any
	return { fov = 58, keys = {
		{ t = 0, eye = { 6, 6.5, far }, look = { 0, 4.5, 0 } },
		{ t = seconds, eye = { 4, 5, near }, look = { 0, 4, 0 } },
	} }
end

local WIDE_ROOM = { fov = 74, keys = {
	{ t = 0, eye = { 23, 12, 33 }, look = { -9, 5, -4 } },
	{ t = 6, eye = { 20, 11, 31 }, look = { -9, 5, -4 } },
} }

-- the toy's face with a quick push, then back a little for the pieces
local FACE = { fov = 56, keys = {
	{ t = 0, eye = { 5, 4, 21 }, look = { 0, 6, 0 } },
	{ t = 1.2, eye = { 3, 4, 18 }, look = { 0, 6, 0 } },
	{ t = 2.4, eye = { 4, 5, 23 }, look = { 0, 6, 0 } },
	{ t = 7, eye = { 3, 5, 22 }, look = { 0, 5, 0 } },
} }

-- Shots that are cut next to each other as steps of one ladder: the camera stands still at one spot, so
-- that what changes is the weapon or the toy. The weapon starts at once.
local STILL = { fov = 56, keys = { { t = 0, eye = { 4, 5, 24 }, look = { 0, 6, 0 } } } }
local function rung(about: string, toy: any, tool: string, hold: number, seconds: number): any
	return { about = about, state = "late", toy = toy, tool = tool, anchor = "pad", stand = { -9, 7 }, seconds = seconds, does = { { 0.3, "hold", hold } }, path = STILL }
end
local function race(tool: string): any
	return { about = `the {tool} against a Colossal Horizon Hamster, until it is gone`, state = "late", toy = { id = "horizon_hamster", size = "colossal" }, tool = tool, anchor = "pad",
		stand = { -10, 8 }, seconds = 75, untilMark = "finish", orNot = true, does = { { 0.3, "hold", 74 } }, path = { fov = 60, keys = { { t = 0, eye = { 6, 7, 26 }, look = { 0, 8, 0 } } } } }
end
local SAME = { id = "comet_corgi", size = "large" } -- every weapon of the ladder hits this one

-- The close camera: high enough that only the floor and the dark are behind the toy, pushing in slowly.
local CLOSE = { fov = 50, keys = {
	{ t = 0, eye = { 0.3, 0.32, 0.9 }, look = { 0, 0.47, 0 } },
	{ t = 6, eye = { 0.26, 0.28, 0.82 }, look = { 0, 0.47, 0 } },
} }
local SIDE = { -11, 8 } -- the player beside the toy, out of a tall picture
local REACH = { hammer = { -5, 7 }, saw = { -5, 6 } } -- these have to stand near it
local function hit(about: string, toy: any, tool: string, seconds: number): any
	local swing = REACH[tool]
	return { about = about, state = "late", toy = toy, tool = tool, anchor = "pad", stand = swing or SIDE, seconds = seconds, calm = true, fits = 0.62,
		does = { { 0.8, "hold", if swing then seconds - 1.2 else 0.4 } }, path = CLOSE }
end

-- toys that take each other's place on the pad, one every `gap` seconds
local function parade(gap: number, toys: { any }): { any }
	local out = {}
	for i, toy in toys do
		out[i] = { 0.1 + (i - 1) * gap, "toy", toy }
	end
	return out
end

FilmShots.List = {
	S1 = { about = "first hammer hits on a small toy", state = "new", toy = { id = "sir_quackers" }, tool = "hammer",
		anchor = "pad", stand = { 0, 8 }, path = shoulder(13, 17, 5), seconds = 6, does = { { 0.6, "hold", 5 } } },
	S2 = { about = "the last hit, and it bursts", state = "mid", toy = { id = "boombox_bulldog", size = "large", smashed = 0.3 }, tool = "bat",
		anchor = "pad", stand = { 0, 8 }, keep = { "popups" }, seconds = 12, untilMark = "finish",
		path = { fov = 60, keys = { { t = 0, eye = { -9, 2.2, 15 }, look = { 0, 4.5, 0 } }, { t = 6, eye = { -6, 2, 12 }, look = { 0, 4, 0 } } } },
		does = { { 0.5, "hold", 11 } } },
	S3 = { about = "the buzz saw carves a toy", state = "mid", toy = { id = "gumdrop_hydra", size = "large" }, tool = "saw",
		anchor = "pad", stand = { 0, 7 }, seconds = 7, does = { { 0.5, "hold", 6 } },
		path = { fov = 55, keys = { { t = 0, eye = { 17, 6, 7 }, look = { 0, 4, 1 } }, { t = 7, eye = { 12, 4.5, 5 }, look = { 0, 4, 1 } } } } },
	S4 = { about = "an anvil lands on a big toy", state = "late", toy = { id = "volcano_tortoise", size = "large" }, tool = "anvil",
		anchor = "pad", stand = { 0, 11 }, seconds = 7, does = { { 0.6, "hold", 5 } }, set = { tools = { anvil = 7 } },
		path = { fov = 66, keys = { { t = 0, eye = { -13, 2, 19 }, look = { 0, 6, 0 } }, { t = 7, eye = { -11, 2, 17 }, look = { 0, 5, 0 } } } } },
	S5 = { about = "a black hole eats the pieces", state = "late", toy = COLOSSAL, tool = "blackhole",
		anchor = "pad", stand = { 0, 14 }, seconds = 8, does = { { 0.6, "hold", 6 } }, set = { tools = { blackhole = 3 } },
		path = { fov = 62, look = { 0, 7, 0 }, orbit = { from = -35, to = 20, far = 31, high = 9 } } },
	S6 = { about = "a Mini Nuke falls on a Colossal toy, from below", state = "late", toy = COLOSSAL, tool = "nuke",
		anchor = "pad", stand = { 0, 16 }, seconds = 7, does = { { 0.6, "hold", 0.4 } },
		path = { fov = 78, keys = { { t = 0, eye = { -5, 1.8, 18 }, look = { 0, 12, 0 } }, { t = 7, eye = { -5.5, 1.8, 19.5 }, look = { 0, 9, 0 } } } } },
	S7 = { about = "the same blast, wide", state = "late", toy = COLOSSAL, tool = "nuke",
		anchor = "pad", stand = { 0, 16 }, seconds = 7, does = { { 0.6, "hold", 0.4 } },
		path = { fov = 74, keys = { { t = 0, eye = { 10, 10, 18.5 }, look = { 0, 10, 0 } }, { t = 7, eye = { 8, 11, 20 }, look = { 0, 7, 0 } } } } },
	S8 = { about = "a Gold Core comes out and is picked up", state = "mid", toy = { id = "koi_pagoda", size = "large", smashed = 0.5 }, tool = "bat",
		anchor = "pad", stand = { 0, 8 }, seconds = 12, untilMark = "finish",
		path = { fov = 60, keys = { { t = 0, eye = { 8, 6, 20 }, look = { 0, 5, 0 } }, { t = 5, eye = { 6, 5, 17 }, look = { 0, 4, 0 } } } },
		does = { { 0.4, "hold", 9 } } },
	F1 = { about = "bare fists on a Colossal toy, framed as F2", state = "late", toy = COLOSSAL, tool = "fists",
		anchor = "pad", stand = { 0, 12 }, seconds = 6, does = { { 0.4, "hold", 5 } }, set = { tools = { fists = 1 } },
		path = { fov = 66, keys = { { t = 0, eye = { 14, 9, 28 }, look = { 0, 6, 0 } } } } },
	F2 = { about = "the nuke on the same toy, framed as F1", state = "late", toy = COLOSSAL, tool = "nuke",
		anchor = "pad", stand = { 0, 12 }, seconds = 7, does = { { 0.4, "hold", 0.4 } },
		path = { fov = 66, keys = { { t = 0, eye = { 14, 9, 28 }, look = { 0, 6, 0 } } } } },

	C1 = { about = "a whole claw game, to the reveal", state = "late", anchor = "claw", stand = { 0, 9 }, seconds = 45,
		untilMark = "shown", does = { { 0.5, "play", "claw" } } },
	C5 = { about = "a whole Toy Drop game, to the reveal", state = "late", anchor = "drop", stand = { 0, 9 }, seconds = 45,
		untilMark = "shown", does = { { 0.5, "play", "drop" } }, set = { capsules = 20 } },
	C6 = { about = "a whole Toy Cannon game, to the reveal", state = "late", anchor = "cannon", stand = { 0, 11 }, seconds = 60,
		untilMark = "shown", does = { { 0.5, "play", "cannon" } }, set = { fuses = 20 }, aim = 7 },

	-- win it, then smash that same toy: once as a new player, once later
	C2 = { about = "a new player's claw game, to the reveal", state = "new", anchor = "claw", stand = { 0, 9 }, seconds = 45,
		untilMark = "shown", does = { { 0.5, "play", "claw" } } },
	S9 = { about = "the hammer on the toy C2 won", state = "new", prize = "C2", tool = "hammer",
		anchor = "pad", stand = { 0, 8 }, path = shoulder(13, 17, 5), seconds = 6, does = { { 0.6, "hold", 5 } } },
	C3 = { about = "a better claw game, to the reveal", state = "mid", anchor = "claw", stand = { 0, 9 }, seconds = 45,
		untilMark = "shown", does = { { 0.5, "play", "claw" } } },
	S10 = { about = "the toy C3 won bursts", state = "mid", prize = "C3", tool = "bat",
		anchor = "pad", stand = { 0, 8 }, keep = { "popups" }, seconds = 12, untilMark = "finish",
		path = { fov = 60, keys = { { t = 0, eye = { -9, 2.2, 15 }, look = { 0, 4.5, 0 } }, { t = 6, eye = { -6, 2, 12 }, look = { 0, 4, 0 } } } },
		does = { { 0.5, "hold", 11 } } },

	-- roll the dice for a toy, then smash that same toy: how the game page's video opens
	C7 = { about = "the claw's dice thrown, then the reveal, without the machine's panels", state = "late", anchor = "claw", stand = { 0, 9 }, seconds = 60, clean = true,
		untilMark = "shown", does = { { 0.5, "play", "claw" } }, set = { diceKind = 8, diceCount = 5 } },
	C8 = { about = "a push toward the whole claw machine, standing in the Arcade", state = "late", anchor = "room", stand = { 20, 10 }, seconds = 5,
		path = { fov = 60, keys = { { t = 0, eye = { -22, 7, 27 }, look = { -41, 8, 22.5 } }, { t = 5, eye = { -26, 7, 23 }, look = { -41, 8, 22.5 } } } } },
	C9 = { about = "all three toy machines side by side", state = "late", anchor = "room", stand = { 20, 10 }, seconds = 5,
		path = { fov = 80, keys = { { t = 0, eye = { -18.5, 9, -5 }, look = { -41, 8, -1 } }, { t = 5, eye = { -20, 8.5, 2 }, look = { -41, 8, 1 } } } } },
	C10 = { about = "a push toward the Toy Cannon, standing in the Arcade", state = "late", anchor = "room", stand = { 20, 10 }, seconds = 5,
		path = { fov = 60, keys = { { t = 0, eye = { -20, 7, -12 }, look = { -41, 8, -23 } }, { t = 5, eye = { -24, 7, -15 }, look = { -41, 8, -23 } } } } },
	S12 = { about = "the toy C7 won bursts", state = "late", prize = "C7", smashed = 0.6, tool = "bat",
		anchor = "pad", stand = { 0, 8 }, keep = { "popups" }, seconds = 25, untilMark = "finish",
		path = { fov = 60, keys = { { t = 0, eye = { -9, 2.2, 15 }, look = { 0, 4.5, 0 } }, { t = 6, eye = { -6, 2, 12 }, look = { 0, 4, 0 } } } },
		does = { { 0.5, "hold", 24 } } },
	B1 = { about = "an empty Arcade builds itself, one thing after another", state = "empty", anchor = "room", stand = { 4, 14 }, seconds = 13,
		path = { fov = 74, keys = { { t = 0, eye = { 20, 15, 34 }, look = { -24, 3, -1 } }, { t = 13, eye = { 13, 13, 29 }, look = { -26, 4, -5 } } } },
		does = { { 0.3, "build", { "claw" } }, { 1.5, "build", { "rail", "bench" } }, { 2.7, "build", { "shelves" } }, { 3.9, "build", { "drop", "plants" } },
			{ 5.1, "build", { "chute", "art" } }, { 6.3, "build", { "zone1", "trim" } }, { 6.9, "build", { "zone2" } }, { 7.5, "build", { "zone3" } },
			{ 8.1, "build", { "zone4" } }, { 8.9, "build", { "cannon" } }, { 10.4, "toy", { id = "geode_dragon", size = "large" } } } },
	B2 = { about = "the same for a tall picture: empty for one second, then the camera follows what builds itself", state = "empty", anchor = "room", stand = { 20, 10 }, seconds = 12,
		path = { fov = 74, keys = { { t = 0, eye = { -4, 9, 32 }, look = { -36, 5, 20 } }, { t = 3, eye = { -7, 9, 30 }, look = { -38, 5, 19 } },
			{ t = 5.2, eye = { -20, 6, 8 }, look = { -40, 7, -1 } }, { t = 7.4, eye = { -2, 7, -21 }, look = { -8, 4, -40 } }, { t = 9.2, eye = { -8, 9, -8 }, look = { -40, 6, -22 } } } },
		does = { { 1, "build", { "claw" } }, { 2.6, "build", { "rail", "bench" } }, { 3.6, "build", { "shelves", "plants" } }, { 4.7, "build", { "drop", "art" } },
			{ 5.8, "build", { "chute", "trim" } }, { 6.4, "build", { "zone1" } }, { 6.8, "build", { "zone2" } }, { 7.2, "build", { "zone3" } },
			{ 7.6, "build", { "zone4" } }, { 8.8, "build", { "cannon" } } } },

	W2 = { about = "the crew at work, player walking past", state = "late", tool = "hammer", crew = true,
		anchor = "pad", stand = { -11, 17 }, seconds = 9, does = { { 0.1, "toy", { id = "gumdrop_hydra", size = "colossal" } }, { 1.5, "walk", { 11, 17 } } },
		path = { fov = 64, keys = { { t = 0, eye = { 13, 8, 31 }, look = { 0, 7, 0 } }, { t = 9, eye = { 8, 7, 28 }, look = { 0, 6, 0 } } } } },

	W1 = { about = "a whole ride of the Worker Chute, to the reveal", state = "late", anchor = "chute", stand = { 0, 9 }, seconds = 30,
		untilMark = "shown", does = { { 0.5, "play", "chute" } }, set = { workerTickets = 5 } },
	W3 = { about = "workers smashing in their own zones at the back wall", state = "late", crew = true, anchor = "room", stand = { 20, 10 }, seconds = 12,
		path = { fov = 60, keys = { { t = 0, eye = { -4, 9, -20 }, look = { -6, 4, -42 } }, { t = 12, eye = { 6, 9, -20 }, look = { 2, 4, -42 } } } } },
	W4 = { about = "two workers up close, each smashing a toy in its own zone", state = "late", crew = true, anchor = "room", stand = { 20, 10 }, seconds = 16,
		set = crewOf(12),
		path = { fov = 56, keys = { { t = 0, eye = { -1, 8, -24 }, look = { 8, 3, -43 } }, { t = 16, eye = { 4, 7.5, -25 }, look = { 9, 3, -43 } } } } },
	W5 = { about = "one worker up close in a tall picture, smashing in its own zone", state = "late", crew = true, anchor = "room", stand = { 20, 10 }, seconds = 16,
		set = crewOf(12),
		path = { fov = 52, keys = { { t = 0, eye = { 1, 5, -27 }, look = { 1, 4.5, -41 } }, { t = 16, eye = { 3, 5, -28 }, look = { 1, 4.5, -41 } } } } },
	W6 = { about = "the camera walks past all four workers, in a tall picture", state = "late", crew = true, anchor = "room", stand = { 20, 10 }, seconds = 16,
		set = crewOf(12),
		path = { fov = 60, keys = { { t = 0, eye = { -24, 7, -23 }, look = { -19, 3, -41 } }, { t = 16, eye = { 8, 7, -23 }, look = { 13, 3, -41 } } } } },
	E1 = { about = "the last picture: from the toy on the pad up and back, until the whole Arcade is in view", state = "late", crew = true, anchor = "room", stand = { -9, 17 }, seconds = 9,
		set = crewOf(12), does = { { 0.1, "toy", { id = "nebula_serpent", trait = "galaxy", size = "huge" } } },
		path = { keys = { { t = 0, eye = { 5, 3.5, 20 }, look = { 0, 7, 0 }, fov = 58 }, { t = 7, eye = { 25, 11.5, 35 }, look = { -7, 7.5, -8 }, fov = 76 } } } },
	U1 = { about = "the claw machine rebuilds itself into the next rarity", state = "rising", anchor = "claw", stand = { 0, 11 }, seconds = 14,
		does = { { 0.5, "upgrade" } } },

	T1 = { about = "a Legendary toy, turning past", state = "late", toy = { id = "geode_dragon", size = "large" }, anchor = "pad", stand = { 15, 4 }, seconds = 5,
		path = { fov = 52, look = { 0, 6, 0 }, orbit = { from = -32, to = 12, far = 21, high = 6 } } },
	T2 = { about = "a Mythic toy, turning past", state = "late", toy = { id = "moon_whale", size = "large" }, anchor = "pad", stand = { 15, 4 }, seconds = 5,
		path = { fov = 52, look = { 0, 6, 0 }, orbit = { from = 32, to = -12, far = 21, high = 6 } } },
	T3 = { about = "a Divine toy, turning past", state = "late", toy = { id = "world_tree", size = "huge" }, anchor = "pad", stand = { 15, 4 }, seconds = 5,
		path = { fov = 54, look = { 0, 7, 0 }, orbit = { from = -28, to = 16, far = 24, high = 5 } } },
	T4 = { about = "a Cosmic toy, turning past", state = "late", toy = { id = "orbit_elephant", size = "huge" }, anchor = "pad", stand = { 15, 4 }, seconds = 5,
		path = { fov = 54, look = { 0, 7, 0 }, orbit = { from = 28, to = -16, far = 24, high = 5 } } },
	T5 = { about = "a Singularity toy, turning past", state = "late", toy = { id = "horizon_hamster", size = "huge" }, anchor = "pad", stand = { 15, 4 }, seconds = 5,
		path = { fov = 54, look = { 0, 7, 0 }, orbit = { from = -28, to = 16, far = 24, high = 5 } } },
	S11 = { about = "a Mini Nuke on a Colossal Divine toy, wide", state = "late", toy = { id = "nebula_serpent", trait = "galaxy", size = "colossal" }, tool = "nuke",
		anchor = "pad", stand = { 0, 16 }, seconds = 7, does = { { 0.6, "hold", 0.4 } },
		path = { fov = 74, keys = { { t = 0, eye = { 13, 4, 19 }, look = { 0, 10, 0 } }, { t = 7, eye = { 11, 4.5, 20.5 }, look = { 0, 7, 0 } } } } },
	S13 = { about = "a Mini Nuke on the Horizon Hamster, face to the camera", state = "late", toy = { id = "horizon_hamster", size = "huge" }, tool = "nuke",
		anchor = "pad", stand = { -5, 12 }, seconds = 7, does = { { 1.6, "hold", 0.4 } },
		path = { fov = 60, keys = { { t = 0, eye = { 5, 4, 25 }, look = { 0, 8, 0 } }, { t = 7, eye = { 3, 4, 21 }, look = { 0, 8, 0 } } } } },

	-- Bop Bag Bear, the Keeper that rebuilds itself: with nothing else won, it walks onto the empty pad by itself
	K1 = { about = "the hammer on Bop Bag Bear", state = "late", tool = "hammer", set = { keepers = { bop_bear = true }, keeperOut = "bop_bear", keeperClock = 0 },
		anchor = "pad", stand = { -3, 8 }, seconds = 8, does = { { 2.2, "hold", 5 } },
		path = { fov = 56, keys = { { t = 0, eye = { 9, 5, 19 }, look = { 0, 6, 0 } }, { t = 7, eye = { 7, 5, 17 }, look = { 0, 6, 0 } } } } },
	K2 = { about = "the buzz saw on Bop Bag Bear", state = "late", tool = "saw", set = { keepers = { bop_bear = true }, keeperOut = "bop_bear", keeperClock = 0 },
		anchor = "pad", stand = { -4, 7 }, seconds = 8, does = { { 2.2, "hold", 5 } },
		path = { fov = 56, keys = { { t = 0, eye = { -10, 5, 18 }, look = { 0, 6, 0 } }, { t = 7, eye = { -8, 5, 16 }, look = { 0, 6, 0 } } } } },
	K3 = { about = "an anvil lands on Bop Bag Bear", state = "late", tool = "anvil", set = { keepers = { bop_bear = true }, keeperOut = "bop_bear", keeperClock = 0 },
		anchor = "pad", stand = { 0, 9 }, seconds = 8, does = { { 2.2, "hold", 5 } },
		path = { fov = 56, keys = { { t = 0, eye = { 7, 3, 20 }, look = { 0, 6, 0 } }, { t = 7, eye = { 6, 3, 18 }, look = { 0, 6, 0 } } } } },
	K5 = { about = "a Mini Nuke falls on Bop Bag Bear", state = "late", tool = "nuke", set = { keepers = { bop_bear = true }, keeperOut = "bop_bear", keeperClock = 0 },
		anchor = "pad", stand = { -5, 12 }, seconds = 8, does = { { 2.2, "hold", 0.4 } },
		path = { fov = 56, keys = { { t = 0, eye = { 5, 4, 24 }, look = { 0, 6, 0 } }, { t = 7, eye = { 4, 4, 22 }, look = { 0, 6, 0 } } } } },
	K4 = { about = "Bop Bag Bear puts itself back together, then stands there", state = "late", anchor = "pad", stand = { 15, 4 }, seconds = 14,
		does = { { 0.3, "set", { keepers = { bop_bear = true }, keeperOut = "bop_bear", keeperClock = 0 } } },
		path = { fov = 50, keys = { { t = 0, eye = { 4, 5, 22 }, look = { 0, 5, 0 } }, { t = 14, eye = { 1, 5, 14 }, look = { 0, 6.5, 0 } } } } },

	-- the same duck twice from the same spot: as it should be, and Colossal
	D1 = { about = "Sir Quackers at his normal size, the player beside him", state = "new", toy = { id = "sir_quackers" }, anchor = "pad", stand = { 7, 3 }, seconds = 6,
		path = { fov = 60, keys = { { t = 0, eye = { 3, 4, 20 }, look = { 1, 4, 0 } }, { t = 6, eye = { 2.5, 4, 18 }, look = { 1, 4, 0 } } } } },
	D2 = { about = "Sir Quackers, Colossal, from his feet up to his face", state = "new", toy = { id = "sir_quackers", size = "colossal" }, anchor = "pad", stand = { 12, 7 }, seconds = 6,
		path = { fov = 60, keys = { { t = 0, eye = { 3, 4, 20 }, look = { 1, 3, 0 } }, { t = 1.5, eye = { 3, 4, 20 }, look = { 1, 4, 0 } }, { t = 4.5, eye = { 4, 3, 22 }, look = { 0, 15, 0 } } } } },
	D3 = { about = "the starter hammer on the Colossal duck, from behind the player", state = "new", toy = { id = "sir_quackers", size = "colossal" }, tool = "hammer", anchor = "pad", stand = { 0, 11 }, seconds = 7,
		does = { { 0.6, "hold", 6 } }, path = { fov = 66, keys = { { t = 0, eye = { 6, 3, 24 }, look = { 0, 10, 0 } }, { t = 7, eye = { 5, 3, 22 }, look = { 0, 10, 0 } } } } },
	D4 = { about = "a Mini Nuke on the Colossal duck", state = "late", toy = { id = "sir_quackers", size = "colossal" }, tool = "nuke", anchor = "pad", stand = { -5, 13 }, seconds = 7,
		does = { { 1, "hold", 0.4 } }, path = { fov = 66, keys = { { t = 0, eye = { 6, 5, 26 }, look = { 0, 10, 0 } }, { t = 7, eye = { 4, 5, 24 }, look = { 0, 9, 0 } } } } },

	-- odd toys for stories: a second to see the toy's face, then the weapon, all in one take
	N1 = { about = "a Mini Nuke on the Doomsday Dodo", state = "late", toy = { id = "doomsday_dodo", size = "large" }, tool = "nuke", anchor = "pad", stand = { -9, 7 }, seconds = 7,
		does = { { 1, "hold", 0.4 } }, path = FACE },
	N2 = { about = "the black hole against the Gobble Hole, which is one", state = "late", toy = { id = "gobble_hole", size = "large" }, tool = "blackhole", anchor = "pad", stand = { -9, 7 }, seconds = 7,
		does = { { 1, "hold", 4 } }, path = FACE },
	N3 = { about = "the Boom Bundle on the Alarm Clock Rooster", state = "late", toy = { id = "alarm_rooster" }, tool = "dynamite", anchor = "pad", stand = { -9, 7 }, seconds = 7,
		does = { { 1, "hold", 5 } }, path = FACE },
	N4 = { about = "the Pogo Driller on the Endless Dachshund", state = "late", toy = { id = "endless_dachshund" }, tool = "drill", anchor = "pad", stand = { -8, 6 }, seconds = 7,
		does = { { 1, "hold", 5 } }, path = FACE },
	N5 = { about = "the Slicer Disc takes the top off the Nesting Pandas", state = "late", toy = { id = "nesting_pandas", size = "large" }, tool = "disc", anchor = "pad", stand = { -8, 6 }, seconds = 7,
		does = { { 1, "hold", 3 } }, path = FACE },
	N6 = { about = "the Zap Rod on the Blobfish King", state = "late", toy = { id = "blobfish_king", size = "large" }, tool = "zapper", anchor = "pad", stand = { -8, 6 }, seconds = 7,
		does = { { 1, "hold", 5 } }, path = FACE },
	N7 = { about = "wind-up teeth against the Mimic Chest, which has teeth", state = "late", toy = { id = "mimic_chest", size = "large" }, tool = "chompers", anchor = "pad", stand = { -8, 6 }, seconds = 7,
		does = { { 1, "hold", 1.5 } }, path = FACE },
	N8 = { about = "the Pocket Rocket on the Moo Saucer", state = "late", toy = { id = "moo_saucer" }, tool = "rocket", anchor = "pad", stand = { -8, 6 }, seconds = 7,
		does = { { 1, "hold", 5 } }, path = FACE },

	-- One toy, one weapon, close, in the calm room (client/FilmCalm): the shots every short video is cut from.
	-- The camera works out its own distance from the toy, so any toy fills the same share of the picture.
	H1 = hit("the hammer on Comet Corgi", SAME, "hammer", 3),
	H2 = hit("an anvil on Comet Corgi", SAME, "anvil", 4),
	H3 = hit("the black hole on Comet Corgi", SAME, "blackhole", 6),
	H4 = hit("a Mini Nuke on Comet Corgi", SAME, "nuke", 6),
	H5 = hit("an anvil on Toaster Pup", { id = "toaster_pup", size = "large" }, "anvil", 4),
	H6 = hit("the buzz saw on Gumdrop Hydra", { id = "gumdrop_hydra", size = "large" }, "saw", 5),
	H7 = hit("the black hole on Volcano Tortoise", { id = "volcano_tortoise", size = "large" }, "blackhole", 6),
	H8 = hit("a Mini Nuke on the Horizon Hamster", { id = "horizon_hamster", size = "huge" }, "nuke", 6),
	H9 = hit("the hammer on a Colossal Sir Quackers", { id = "sir_quackers", size = "colossal" }, "hammer", 4),
	H10 = hit("a Mini Nuke on a Colossal Sir Quackers", { id = "sir_quackers", size = "colossal" }, "nuke", 6),
	H11 = hit("an anvil on Prism Peacock", { id = "prism_peacock", size = "large" }, "anvil", 4),
	H12 = hit("the Boom Bundle on Magma Rex", { id = "magma_rex", size = "large" }, "dynamite", 5),
	H13 = { about = "an anvil on Bop Bag Bear, nobody in front", state = "late", tool = "anvil", set = { keepers = { bop_bear = true }, keeperOut = "bop_bear", keeperClock = 0 },
		anchor = "pad", stand = SIDE, seconds = 7, calm = true, fits = 0.62, does = { { 2.2, "hold", 0.4 } }, path = CLOSE },
	H14 = { about = "the one wide shot, for scale: a Mini Nuke on Comet Corgi", state = "late", toy = SAME, tool = "nuke", anchor = "pad", stand = { -6, 12 }, seconds = 6, calm = true,
		does = { { 0.8, "hold", 0.4 } }, path = { fov = 66, keys = { { t = 0, eye = { 9, 9, 28 }, look = { 0, 5, 0 } }, { t = 6, eye = { 8, 8, 25 }, look = { 0, 5, 0 } } } } },
	H15 = { about = "the toy C1 won, gone into the black hole", state = "late", prize = "C1", tool = "blackhole", anchor = "pad", stand = SIDE, seconds = 6, calm = true, fits = 0.62,
		does = { { 0.8, "hold", 0.4 } }, path = CLOSE },

	-- the ladder: one toy, one camera, a stronger weapon each time
	L1 = rung("ladder, step 1: one hit of the hammer", SAME, "hammer", 0.3, 3),
	L2 = rung("ladder, step 2: an anvil", SAME, "anvil", 0.4, 4),
	L3 = rung("ladder, step 3: a rocket", SAME, "rocket", 0.4, 4),
	L4 = rung("ladder, step 4: the black hole", SAME, "blackhole", 0.4, 6),
	L5 = rung("ladder, the top: a Mini Nuke", SAME, "nuke", 0.4, 7),
	-- will it survive: one weapon, one camera, another toy each time
	V1 = rung("an anvil on the Mimic Chest", { id = "mimic_chest", size = "large" }, "anvil", 0.4, 4),
	V2 = rung("an anvil on the Anchorhead Shark", { id = "anchorhead_shark" }, "anvil", 0.4, 4),
	V3 = rung("an anvil on the Magma Rex", { id = "magma_rex" }, "anvil", 0.4, 4),
	V4 = rung("an anvil on the Gobble Hole", { id = "gobble_hole" }, "anvil", 0.4, 4),
	-- the long video: how long each weapon needs for the same Colossal Horizon Hamster, a toy that lasts. Filmed wide; `untilMark` ends a take early
	Y1 = race("hammer"), Y2 = race("nunchucks"), Y3 = race("bat"), Y4 = race("drill"), Y5 = race("saw"), Y6 = race("blaster"), Y7 = race("dynamite"),
	Y8 = race("anvil"), Y9 = race("zapper"), Y10 = race("chompers"), Y11 = race("disc"), Y12 = race("rocket"), Y13 = race("blackhole"), Y14 = race("nuke"),
	A1 = { about = "a slow look around the whole Arcade", state = "late", crew = true, anchor = "room", stand = { 20, 10 }, seconds = 14, set = crewOf(12),
		path = { fov = 70, keys = { { t = 0, eye = { 26, 10, 36 }, look = { -30, 4, 14 } }, { t = 7, eye = { 24, 10, 34 }, look = { -30, 4, -14 } }, { t = 14, eye = { 14, 10, 30 }, look = { 4, 4, -36 } } } } },
	-- toys only, for an introduction
	Q1 = { about = "eight of the best toys, one after another on the same pad", state = "late", anchor = "pad", stand = { 15, 4 }, seconds = 12,
		does = parade(1.5, { { id = "horizon_hamster", size = "large" }, { id = "magma_rex", size = "large" }, { id = "prism_peacock", size = "large" }, { id = "anchorhead_shark", size = "large" },
			{ id = "loop_dragon", size = "large" }, { id = "comet_corgi", size = "large" }, { id = "nine_tail_fox", size = "large" }, { id = "eclipse_wolf", size = "large" } }), path = STILL },
	Q2 = { about = "one toy in six traits, one after another", state = "late", anchor = "pad", stand = { 15, 4 }, seconds = 9,
		does = parade(1.5, { { id = "comet_corgi" }, { id = "comet_corgi", trait = "golden" }, { id = "comet_corgi", trait = "fiery" }, { id = "comet_corgi", trait = "diamond" },
			{ id = "comet_corgi", trait = "rainbow" }, { id = "comet_corgi", trait = "galaxy" } }), path = STILL },
	Q3 = { about = "one toy from Tiny to Colossal, the camera never moves", state = "late", anchor = "pad", stand = { 12, 6 }, seconds = 9,
		does = parade(1.5, { { id = "sir_quackers", size = "tiny" }, { id = "sir_quackers", size = "small" }, { id = "sir_quackers" }, { id = "sir_quackers", size = "large" },
			{ id = "sir_quackers", size = "huge" }, { id = "sir_quackers", size = "colossal" } }),
		path = { fov = 60, keys = { { t = 0, eye = { 4, 4, 25 }, look = { 0, 7, 0 } } } } },
	O1 = { about = "a Mini Nuke on a Colossal Magma Rex from below: the pieces fly at the camera", state = "late", toy = { id = "magma_rex", size = "colossal" }, tool = "nuke",
		anchor = "pad", stand = { -10, 10 }, seconds = 6, does = { { 0.3, "hold", 0.4 } },
		path = { fov = 78, keys = { { t = 0, eye = { 4, 2, 19 }, look = { 0, 11, 0 } }, { t = 2.6, eye = { 3, 2, 17 }, look = { 0, 11, 0 } }, { t = 3.4, eye = { 3, 2, 12 }, look = { 0, 8, 0 } } } } },
	-- tall takes of the Arcade
	C11 = { about = "a push toward the whole claw machine, tall", state = "late", anchor = "room", stand = { 20, 10 }, seconds = 4,
		path = { fov = 66, keys = { { t = 0, eye = { -12, 8, 30 }, look = { -41, 9, 22.5 } }, { t = 4, eye = { -19, 8, 27 }, look = { -41, 9, 22.5 } } } } },
	E2 = { about = "from one toy up and back until the whole Arcade is in view, tall", state = "late", crew = true, anchor = "room", stand = { 9, 12 }, seconds = 6, set = crewOf(12),
		does = { { 0.1, "toy", { id = "comet_corgi" } } },
		path = { keys = { { t = 0, eye = { 4, 6, 28 }, look = { 0, 6, 0 }, fov = 56 }, { t = 4.5, eye = { 25, 11, 37 }, look = { -10, 5, -6 }, fov = 82 } } } },

	["$2"] = { about = "a full bag sold: the coin rain", state = "late", anchor = "sell", stand = { 0, 9 }, seconds = 9, keep = { "coins", "popups" },
		path = { fov = 60, keys = { { t = 0, eye = { 6, 4, 14.5 }, look = { 0, 5, 0 } }, { t = 8, eye = { 4, 4, 13 }, look = { 0, 5, 0 } } } },
		fill = true, does = { { 1, "sell" } } },
	["$3"] = { about = "the same sale through the player's own camera", state = "late", anchor = "sell", stand = { 0, 9 }, seconds = 9,
		keep = { "coins", "popups" }, fill = true, does = { { 1, "sell" } } },

	R1 = { about = "the REBIRTH window opens, before anything is pressed", state = "late", anchor = "rebirth", stand = { 0, 5 }, seconds = 6,
		does = { { 0.3, "open", "rebirth" }, { 5.4, "close" } } },
	R2 = { about = "a rebirth: the floor opens, the dive, the galaxy", state = "late", anchor = "rebirth", stand = { 0, 5 }, seconds = 24,
		does = { { 0.5, "rebirth" } } },

	P1 = { about = "the room, new player", state = "new", toy = { id = "sir_quackers" }, anchor = "room", stand = { 0, 20 }, path = WIDE_ROOM, seconds = 5, does = { { 0.4, "walk", { 0, 8 } } } },
	P2 = { about = "the same view, later", state = "mid", toy = { id = "boombox_bulldog", size = "large" }, anchor = "room", stand = { 0, 20 }, path = WIDE_ROOM, seconds = 5, does = { { 0.4, "walk", { 0, 8 } } } },
	P3 = { about = "the same view, after a rebirth", state = "late", anchor = "room", stand = { 0, 20 }, path = WIDE_ROOM, crew = true, seconds = 6, does = { { 0.1, "toy", COLOSSAL }, { 0.4, "walk", { 0, 8 } } } },

	M1 = { about = "the UPGRADES window, on purpose", state = "late", anchor = "room", stand = { 0, 14 }, seconds = 6, does = { { 0.5, "open", "upgrades" }, { 5, "close" } } },
	M2 = { about = "the toy BOOK, on purpose", state = "late", anchor = "room", stand = { 0, 14 }, seconds = 6, does = { { 0.5, "open", "book" }, { 5, "close" } } },
} :: { [string]: Shot }

-- the ones that carry the most videos, to film first
FilmShots.Sets = {
	first = { "S7", "S6", "$2", "C1", "P1", "P2", "P3", "W2", "R2" },
	smash = { "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8", "F1", "F2" },
	machines = { "C1", "C5", "C6" },
	-- every shot that tools/film/videos/ uses: one night of filming
	videos = { "S1", "P1", "S2", "S3", "S8", "P2", "S4", "S5", "S6", "S7", "W2", "P3", "M1", "$2", "$3", "C1", "C5", "C6", "R1", "R2", "C2", "S9", "C3", "S10" },
	-- the game page's 16:9 video, filmed with record.py --landscape
	page = { "B1", "U1", "C7", "C8", "C9", "S12", "$2", "C5", "C6", "T1", "T2", "T3", "T4", "T5", "S3", "S4", "S5", "S11", "W1", "W4", "R2", "E1" },
	-- one night for the ads: what introduces the game, the ladders, and eight toys that meet a weapon
	ads = { "Q1", "Q2", "Q3", "O1", "ladder", "survive", "odd", "tour" },
	ladder = { "L1", "L2", "L3", "L4", "L5" },
	-- wide, for the long video. The three claw wins are { shots = { "C1" }, takes = 3 }
	long = { "race", "A1" },
	race = { "Y1", "Y2", "Y3", "Y4", "Y5", "Y6", "Y7", "Y8", "Y9", "Y10", "Y11", "Y12", "Y13", "Y14" },
	-- the calm close shots, about five minutes a round. C1 comes first, because H15 smashes what it wins
	close = { "C1", "H15", "H1", "H2", "H3", "H4", "H5", "H6", "H7", "H8", "H9", "H10", "H11", "H12", "H13", "H14" },
	survive = { "V1", "V2", "V3", "V4" },
	tour = { "C11", "C9", "C10", "B2", "U1", "W5", "E2", "C7" },
	-- eight new toys on the pad
	odd = { "N1", "N2", "N3", "N4", "N5", "N6", "N7", "N8" },
	test = { "S1" },
}

-- ids from what was asked for: a set's name, or a list of ids and sets. Shots that share a state come
-- together, so the player is set up as few times as possible.
function FilmShots.pick(wanted: string | { string }): { string }
	local out, seen = {}, {}
	local function add(id: string)
		if FilmShots.Sets[id] then
			for _, one in FilmShots.Sets[id] do
				add(one)
			end
		elseif not seen[id] then
			assert(FilmShots.List[id], `no shot or set "{id}"`)
			seen[id] = true
			table.insert(out, id)
		end
	end
	if wanted == "all" then
		local ids = {}
		for id in FilmShots.List do
			table.insert(ids, id)
		end
		table.sort(ids)
		wanted = ids
	end
	for _, id in if type(wanted) == "table" then wanted else { wanted :: string } do
		add(id)
	end
	local order, place = { new = 1, empty = 2, mid = 3, rising = 4, late = 5 }, {}
	for i, id in out do
		place[id] = i
	end
	-- A rebirth goes last of its player: it leaves the save reset and the star room on the screen.
	local function resets(id: string): boolean
		for _, one in FilmShots.List[id].does or {} do
			if one[2] == "rebirth" then
				return true
			end
		end
		return false
	end
	table.sort(out, function(a, b)
		local one, two = order[FilmShots.List[a].state], order[FilmShots.List[b].state]
		if one ~= two then
			return one < two
		elseif resets(a) ~= resets(b) then
			return resets(b)
		end
		return place[a] < place[b]
	end)
	return out
end

return FilmShots
