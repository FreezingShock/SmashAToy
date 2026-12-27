-- Every sound in the game, by what is happening. Fx.play("hit_hammer") plays one.
-- Each but those of the rebirth trip has four new versions (A to D, one per style) and what it sounded like before (`old`).
-- `Picks` holds the version the game uses; a sound that is not in it still plays `old`.
-- The files are art/sounds/<id>_<style>.ogg, drawn by tools/sounds/make.py. How it all works, and how
-- to finish or remove the picker: docs/reference/sounds.md.
local SoundIds = require(script.Parent.SoundIds)

local Sounds = {}

export type Layer = { any } -- clip, speed, seconds after the start
export type Sound = {
	id: string,
	name: string,
	about: string,
	old: { Layer }, -- none: it was silent
	volume: number, -- of the new versions
	once: boolean?, -- played as a row of notes before; a new version is the whole row in one file
	stand: { any }?, -- { id, pitch, loudness }: the sound this one replaced, which plays until it is uploaded
	under: { number }?, -- { pitch, loudness } of a second, lower copy played with it, as shares of the first
}
export type Group = { id: string, name: string, icon: string, list: { Sound } }

-- the clips that come with Roblox, which every sound was made from before
Sounds.Clips = {
	smash = { "rbxasset://sounds/clickfast.wav", 1 },
	pickup = { "rbxasset://sounds/clickfast.wav", 0.35 },
	ping = { "rbxasset://sounds/electronicpingshort.wav", 0.6 },
}

-- A polished file is drawn this much softer and played this much louder, so its peaks fit.
-- tools/sounds/polish.py has the same number.
Sounds.Lift = 1.4

Sounds.Styles = { "A", "B", "C", "D" }
Sounds.StyleNames = { A = "ARCADE", B = "TOYBOX", C = "PUNCHY", D = "SILLY" }

-- Nate's choices, 2026-12-21. Fill SoundIds for them too, or live servers play `old`.
Sounds.Picks = {
	swing = "C",
	hit_hammer = "C",
	hit_fists = "C",
	fist_slam = "C",
	hit_nunchucks = "C",
	bat_crack = "C",
	hit_drill = "B",
	hit_saw = "C",
	hit_toy = "B",
	squeak = "B",
	pickup = "B",
	core = "C",
	blaster_fire = "D",
	blaster_marble = "B",
	dynamite_throw = "B",
	dynamite_stick = "B",
	dynamite_fuse = "B",
	boom = "B",
	anvil_call = "B",
	anvil_fall = "B",
	anvil_land = "C",
	zapper_charge = "C",
	zapper_strike = "C",
	zapper_crawl = "C",
	chompers_wind = "B",
	chompers_bite = "B",
	disc_throw = "B",
	disc_cut = "B",
	disc_catch = "B",
	rocket_launch = "A",
	blackhole_throw = "A",
	blackhole_hum = "B",
	blackhole_snap = "A",
	nuke_call = "C",
	nuke_alarm = "C",
	nuke_fall = "B",
	nuke_boom = "B",
	claw_start = "A",
	claw_motor = "C",
	claw_over = "C",
	claw_lined = "C",
	claw_lower = "C",
	claw_touch = "B",
	claw_missed = "B",
	claw_grab = "B",
	claw_lift = "C",
	claw_open = "B",
	claw_prize = "B",
	circle_in = "B",
	beat_good = "B",
	beat_perfect = "B",
	beat_miss = "B",
	arrow_stop = "B",
	arrow_none = "B",
	arrow_gold = "C",
	arrow_fizzle = "B",
	arrow_fly = "D",
	arrow_push = "C",
	brace_good = "C",
	brace_perfect = "C",
	brace_early = "C",
	reveal_fall = "C",
	reveal_land = "C",
	reveal_step = "C",
	reveal_dark = "B",
	reveal_show = "C",
	card_traits = "C",
	card_in = "C",
	card_count = "B",
	card_stamp = "C",
	card_plain = "C",
	up_crumble = "B",
	up_swirl = "B",
	up_word = "C",
	up_cubes = "B",
	up_built = "C",
	up_cheer = "C",
	button = "B",
	prompt = "B",
	coin_tick = "B",
	coin_total = "C",
	bought = "C",
	news_info = "C",
	news_good = "C",
	news_no = "C",
	news_coins = "C",
	news_win = "C",
	news_frenzy = "C",
} :: { [string]: string }

-- One version each, made to the second for the rebirth trip by tools/music/rebirth.py. Not in the picker.
Sounds.Trip = {
	{ id = "rebirth_apart", name = "Body comes apart", about = "", old = { { "ping", 0.42 } }, volume = 0.39 },
	{ id = "rebirth_open", name = "Pad opens", about = "Starts as the light cracks the pad", old = { { "smash", 0.18 } }, volume = 0.5 },
	{ id = "rebirth_dive", name = "Dive", about = "Down the shaft", old = { { "pickup", 0.6 } }, volume = 0.44 },
	{ id = "rebirth_title", name = "REBIRTH", about = "The big words land", old = { { "ping", 0.5 } }, volume = 0.55 },
	{ id = "rebirth_arrive", name = "Galaxy lights up", about = "", old = { { "smash", 0.22 } }, volume = 0.47 },
	{ id = "star_run", name = "Light runs up the branch", about = "Higher with each step", old = { { "ping", 0.85 } }, volume = 0.25 },
	{ id = "star_gather", name = "Voxels rush together", about = "Just before the upgrade bursts open", old = { { "ping", 0.78 } }, volume = 0.33 },
	{ id = "star_buy_1", name = "Small upgrade", about = "", old = { { "ping", 1.1 } }, volume = 0.44 },
	{ id = "star_buy_2", name = "Middle upgrade", about = "", old = { { "ping", 1.1 } }, volume = 0.5 },
	{ id = "star_buy_3", name = "Biggest upgrades", about = "", old = { { "ping", 1.1 }, { "smash", 0.2 } }, volume = 0.55 },
	{ id = "star_wake", name = "Next upgrade lights up", about = "Higher with each one", old = { { "ping", 1.7 } }, volume = 0.25 },
	{ id = "rebirth_hatch", name = "Hatch opens", about = "Far above, the only light", old = { { "ping", 1.2 } }, volume = 0.39 },
	{ id = "rebirth_rise", name = "Rising", about = "Up through the hatch", old = { { "ping", 0.36 } }, volume = 0.33 },
	{ id = "rebirth_rebuild", name = "Body rebuilds", about = "", old = { { "pickup", 0.9 } }, volume = 0.41 },
	{ id = "rebirth_shut", name = "Pad slams shut", about = "", old = { { "smash", 0.16 } }, volume = 0.55 },
} :: { Sound }

Sounds.Groups = {
	{ id = "smash", name = "SMASHING", icon = "hammer", list = {
		{ id = "swing", name = "Tool swing", about = "Hammer, bat and nunchucks cutting the air", old = {}, volume = 0.45 },
		{ id = "swing_light", name = "Nunchucks swing", about = "Quicker and lighter than the hammer's", old = {}, stand = { "swing" }, volume = 0.45 },
		{ id = "team_hit", name = "Hit together", about = "Two players' blows land at once", old = {}, stand = { "news_good", 1.35 }, volume = 0.42 },
		{ id = "punch_air", name = "Punch thrown", about = "A puff of air before the hit", old = {}, volume = 0.3 },
		{ id = "weapon_out", name = "Weapon taken out", about = "A knock of its handle", old = {}, volume = 0.4 },
		{ id = "hit_hammer", name = "Hammer hit", about = "The hammer lands on a toy", old = { { "smash", 0.65 } }, volume = 1, under = { 0.6, 0.6 } },
		{ id = "hit_fists", name = "Punch", about = "Knuckles on a toy", old = { { "smash", 1.2 } }, volume = 0.75, under = { 0.7, 0.45 } },
		{ id = "fist_slam", name = "Double fist slam", about = "The punching combo's last blow", old = { { "smash", 0.4 } }, volume = 1, under = { 0.65, 0.55 } },
		{ id = "hit_nunchucks", name = "Nunchucks hit", about = "One quick whack", old = { { "smash", 0.65 } }, volume = 0.8, under = { 0.75, 0.35 } },
		{ id = "bat_crack", name = "Bat hit", about = "The crack of the bat", old = { { "smash", 1.5 } }, volume = 1, under = { 0.65, 0.45 } },
		{ id = "hit_drill", name = "Drill bite", about = "Each bite while you hold it", old = { { "smash", 0.65 } }, volume = 0.6 },
		{ id = "hit_saw", name = "Saw bite", about = "Each slice while you hold it", old = { { "smash", 0.65 } }, volume = 0.55 },
		{ id = "drill_start", name = "Drill starts", about = "It spins up", old = {}, volume = 0.6 },
		{ id = "drill_loop", name = "Drill runs", about = "Round and round while the button is held", old = {}, volume = 0.6 },
		{ id = "drill_stop", name = "Drill stops", about = "It winds down", old = {}, volume = 0.6 },
		{ id = "saw_start", name = "Saw starts", about = "It spins up", old = {}, volume = 0.55 },
		{ id = "saw_loop", name = "Saw runs", about = "Round and round while the button is held", old = {}, volume = 0.55 },
		{ id = "saw_stop", name = "Saw stops", about = "It winds down", old = {}, volume = 0.55 },
		{ id = "hit_toy", name = "Toy breaks", about = "Blocks come off after a bat or a shot", old = { { "smash", 0.65 } }, volume = 0.9, under = { 0.7, 0.45 } },
		{ id = "break_metal", name = "Metal breaks", about = "A chunk of a metal toy comes off", old = {}, stand = { "hit_toy" }, volume = 0.9 },
		{ id = "break_glass", name = "Glass breaks", about = "A chunk of a glass toy comes off", old = {}, stand = { "hit_toy" }, volume = 0.9 },
		{ id = "break_rubber", name = "Rubber breaks", about = "A chunk of a rubber toy comes off", old = {}, stand = { "hit_toy" }, volume = 0.9 },
		{ id = "squeak", name = "Scared squeak", about = "The toy squeaks when hit, higher as it breaks", old = { { "ping", 1.9 } }, volume = 0.4 },
		{ id = "pickup", name = "Pick up a part", about = "A loose part goes in the bag", old = { { "pickup", 1.8 } }, volume = 0.4 },
		{ id = "core", name = "Core drops", about = "The toy is finished and its Core pops out", old = { { "ping", 0.7 } }, volume = 0.8 },
		{ id = "core_grab", name = "Core picked up", about = "It reaches the bag", old = {}, stand = { "coin_total" }, volume = 0.7 },
		{ id = "finish_boom", name = "Finishing blow", about = "Under the slow motion", old = {}, stand = { "core", 0.45 }, volume = 1 },
		{ id = "parts_land", name = "Parts land", about = "Once for each hit, however many fall", old = {}, stand = { "up_cubes" }, volume = 0.35 },
		{ id = "parts_pile", name = "Parts pile up", about = "Loose parts gather into one", old = {}, stand = { "up_cubes", 0.7 }, volume = 0.3 },
	} },
	{ id = "weapons", name = "WEAPONS", icon = "rocket", list = {
		{ id = "blaster_fire", name = "Marble Blaster fires", about = "", old = { { "smash", 1.3 }, { "smash", 0.45, 0.02 } }, volume = 0.9 },
		{ id = "blaster_marble", name = "Marble hits", about = "Marbles bouncing off the toy", old = { { "ping", 1.5 } }, volume = 0.45 },
		{ id = "dynamite_throw", name = "Boom Bundle thrown", about = "", old = { { "ping", 0.6 } }, volume = 0.6 },
		{ id = "dynamite_stick", name = "Boom Bundle lands", about = "It sticks to the toy", old = { { "smash", 0.9 } }, volume = 0.7 },
		{ id = "dynamite_fuse", name = "Fuse ticking", about = "Ticks that close up before the bang", old = { { "pickup", 1.4 } }, volume = 0.6, once = true },
		{ id = "boom", name = "Explosion", about = "Boom Bundle and Pocket Rocket go off", old = { { "smash", 0.25 }, { "smash", 0.16, 0.06 } }, volume = 1, under = { 0.7, 0.55 } },
		{ id = "anvil_call", name = "Anvil called", about = "", old = { { "ping", 0.5 } }, volume = 0.6 },
		{ id = "anvil_fall", name = "Anvil falling", about = "A whistle on the way down", old = { { "ping", 2.2 } }, volume = 0.5, once = true },
		{ id = "anvil_land", name = "Anvil lands", about = "", old = { { "smash", 0.2 }, { "ping", 0.32, 0.02 }, { "ping", 0.45, 0.09 } }, volume = 1, under = { 0.7, 0.5 } },
		{ id = "zapper_charge", name = "Zap Rod charges", about = "", old = { { "ping", 0.7 } }, volume = 0.6, once = true },
		{ id = "zapper_strike", name = "Lightning strikes", about = "", old = { { "smash", 2.2 }, { "smash", 0.5, 0.04 } }, volume = 1 },
		{ id = "zapper_crawl", name = "Sparks crawl", about = "Little zaps running over the toy", old = { { "pickup", 2 } }, volume = 0.4 },
		{ id = "chompers_wind", name = "Chompers wind up", about = "The key turns", old = { { "pickup", 1.5 } }, volume = 0.6 },
		{ id = "chompers_bite", name = "Chompers bite", about = "", old = { { "pickup", 0.8 } }, volume = 0.7 },
		{ id = "disc_throw", name = "Slicer Disc thrown", about = "", old = { { "ping", 1.8 } }, volume = 0.6 },
		{ id = "disc_cut", name = "Slicer Disc cuts", about = "Four quick cuts across the toy", old = { { "smash", 1.9 } }, volume = 0.6 },
		{ id = "disc_catch", name = "Slicer Disc caught", about = "", old = { { "pickup", 0.9 } }, volume = 0.6 },
		{ id = "rocket_launch", name = "Pocket Rocket fires", about = "", old = { { "smash", 0.4 }, { "ping", 0.5, 0.08 } }, volume = 1 },
		{ id = "blackhole_throw", name = "Black Hole thrown", about = "", old = { { "ping", 0.9 } }, volume = 0.6 },
		{ id = "blackhole_hum", name = "Black Hole pulls", about = "A drone that climbs until it shuts", old = { { "ping", 0.3 } }, volume = 0.7, once = true },
		{ id = "blackhole_snap", name = "Black Hole snaps shut", about = "", old = { { "smash", 0.18 } }, volume = 1 },
		{ id = "nuke_call", name = "Mini Nuke called", about = "", old = { { "ping", 0.5 } }, volume = 0.6 },
		{ id = "nuke_alarm", name = "Nuke alarm", about = "", old = { { "ping", 1.1 } }, volume = 0.6, once = true },
		{ id = "nuke_fall", name = "Nuke falling", about = "", old = { { "ping", 2.4 } }, volume = 0.5, once = true },
		{ id = "nuke_boom", name = "Nuke explosion", about = "", old = { { "smash", 0.25 }, { "smash", 0.16, 0.06 } }, volume = 1, under = { 0.65, 0.6 } },
		{ id = "weapon_ready", name = "Weapon ready", about = "Its wait is over", old = {}, volume = 0.35 },
	} },
	{ id = "claw", name = "CLAW MACHINE", icon = "claw", list = {
		{ id = "claw_start", name = "Game starts", about = "", old = { { "ping", 1.5 } }, volume = 0.6 },
		{ id = "claw_motor", name = "Claw moving", about = "A tick for every bit of rail", old = { { "pickup", 0.5 } }, volume = 0.4 },
		{ id = "claw_over", name = "Over a toy", about = "The claw passes above a toy", old = { { "pickup", 1.9 } }, volume = 0.35 },
		{ id = "claw_lined", name = "Lined up", about = "Right over the middle of a toy", old = { { "ping", 1.9 } }, volume = 0.5 },
		{ id = "claw_lower", name = "Claw goes down", about = "", old = { { "ping", 0.75 } }, volume = 0.6 },
		{ id = "claw_touch", name = "Claw touches", about = "", old = { { "smash", 0.6 } }, volume = 0.8 },
		{ id = "claw_missed", name = "Nothing there", about = "", old = { { "smash", 0.35 } }, volume = 0.8 },
		{ id = "claw_grab", name = "Claw grabs", about = "", old = { { "smash", 0.5 } }, volume = 0.9 },
		{ id = "claw_lift", name = "Lifting", about = "Clicks that rise with the toy", old = { { "pickup", 0.7 } }, volume = 0.4 },
		{ id = "claw_open", name = "Claw lets go", about = "", old = { { "smash", 1.1 } }, volume = 0.8 },
		{ id = "claw_prize", name = "Toy drops in the hole", about = "", old = { { "ping", 0.6 } }, volume = 0.8 },
		{ id = "ticket_in", name = "Ticket goes in", about = "", old = {}, stand = { "coin_total", 1.6 }, volume = 0.6 },
		{ id = "capsule_in", name = "Capsule goes in", about = "", old = {}, stand = { "coin_total", 1.6 }, volume = 0.6 },
		{ id = "fuse_in", name = "Fuse goes in", about = "", old = {}, stand = { "coin_total", 1.6 }, volume = 0.6 },
		{ id = "shaft_ride", name = "Up the shaft", about = "The camera rides with the toy", old = {}, volume = 0.5 },
		{ id = "chute_whoosh", name = "Through the chute", about = "A toy leaves its machine", old = {}, stand = { "claw_lift" }, volume = 0.6 },
		{ id = "chute_pop", name = "Out of the chute", about = "It pops out onto the rail", old = {}, stand = { "reveal_land" }, volume = 0.8 },
		{ id = "rail_move", name = "Rail moves on", about = "Every toy goes one place further", old = {}, stand = { "claw_motor" }, volume = 0.45 },
		{ id = "ride_wind", name = "Worker falls", about = "Worker Chute, between two floors", old = {}, volume = 0.4 },
		{ id = "ride_land", name = "Worker lands on a door", about = "", old = {}, stand = { "claw_touch" }, volume = 0.55 },
		{ id = "ride_fan", name = "Up on the fan", about = "", old = {}, stand = { "up_swirl" }, volume = 0.6 },
		{ id = "ride_door", name = "The door opens", about = "", old = {}, stand = { "claw_open", 1.1 }, volume = 0.5 },
		{ id = "ride_dive", name = "Down the pipe", about = "To the reveal", old = {}, stand = { "reveal_fall" }, volume = 0.6 },
		{ id = "circle_in", name = "Toy changes", about = "The toy in the claw turns into another one", old = { { "pickup", 1 } }, volume = 0.4 },
		{ id = "beat_good", name = "Nice grab", about = "The claw comes down near the middle of a toy", old = { { "ping", 0.85 }, { "smash", 0.9 } }, volume = 0.7 },
		{ id = "beat_perfect", name = "Dead center", about = "The claw comes down on the middle of a toy", old = { { "ping", 1 }, { "smash", 0.9 } }, volume = 0.8 },
		{ id = "beat_miss", name = "Down the hole", about = "The toy lands at the bottom of the prize hole", old = { { "smash", 0.4 } }, volume = 0.8 },
		{ id = "clock_tick", name = "Time running out", about = "The last three seconds of any machine", old = {}, volume = 0.45 },
		{ id = "drop_out", name = "Capsule let go", about = "Toy Drop", old = {}, stand = { "claw_open", 1.2 }, volume = 0.6 },
		{ id = "drop_peg", name = "Capsule hits a peg", about = "Higher with each row", old = {}, stand = { "claw_touch" }, volume = 0.5 },
		{ id = "drop_cups", name = "Cups slide", about = "A die moves the toys along", old = {}, stand = { "claw_motor", 0.8 }, volume = 0.6 },
		{ id = "cannon_charge", name = "Power building", about = "A step higher for each bit of power", old = {}, stand = { "claw_motor" }, volume = 0.45 },
		{ id = "cannon_fire", name = "Toy Cannon fires", about = "", old = {}, stand = { "fist_slam" }, volume = 1 },
		{ id = "cannon_bonk", name = "Ball hits the bumper", about = "", old = {}, stand = { "claw_touch", 1.4 }, volume = 0.7 },
		{ id = "cannon_turn", name = "Cannon turns", about = "A click for each step of the barrel", old = {}, volume = 0.3 },
	} },
	{ id = "arrows", name = "ARROWS", icon = "up", list = {
		{ id = "arrow_stop", name = "Card stops", about = "It lands on an arrow", old = { { "ping", 1.1 } }, volume = 0.6 },
		{ id = "arrow_none", name = "Slot stops on X", about = "", old = { { "ping", 0.7 } }, volume = 0.6 },
		{ id = "arrow_gold", name = "Special card", about = "Gold, big and the rare ones", old = { { "ping", 1.9 } }, volume = 0.7 },
		{ id = "arrow_fizzle", name = "X fizzles", about = "", old = { { "pickup", 0.6 } }, volume = 0.6 },
		{ id = "arrow_fly", name = "Arrow flies", about = "It leaves for the claw", old = { { "pickup", 1.5 } }, volume = 0.5 },
		{ id = "arrow_push", name = "Arrow pushes the claw", about = "", old = { { "smash", 0.8 } }, volume = 0.8 },
		{ id = "dice_tumble", name = "Dice tumble", about = "Rattling in the air", old = {}, volume = 0.45 },
		{ id = "roll_charge", name = "Rare roll charges", about = "Before it bursts open", old = {}, stand = { "circle_in" }, volume = 0.6 },
		{ id = "brace_good", name = "Braced", about = "A ball pushed in time in Toy Drop", old = { { "ping", 1.2 } }, volume = 0.7 },
		{ id = "brace_perfect", name = "Rock solid", about = "Pushed at the perfect moment, or a magnet card", old = { { "ping", 1.5 } }, volume = 0.8 },
		{ id = "brace_early", name = "Pushed too soon", about = "", old = { { "smash", 0.5 } }, volume = 0.7 },
	} },
	{ id = "reveal", name = "PRIZE REVEAL", icon = "gift", list = {
		{ id = "reveal_fall", name = "Toy falling", about = "Notes that climb on the way down", old = { { "pickup", 0.6 } }, volume = 0.45 },
		{ id = "reveal_land", name = "Toy lands", about = "", old = { { "smash", 0.35 } }, volume = 1 },
		{ id = "reveal_step", name = "Rarity climbs", about = "One note for each rarity", old = { { "ping", 0.6 } }, volume = 0.7 },
		{ id = "reveal_dark", name = "Lights go out", about = "", old = { { "smash", 0.22 } }, volume = 0.9 },
		{ id = "reveal_show", name = "The big reveal", about = "Epic, and any big moment; the other rarities have their own", old = { { "ping", 1 }, { "ping", 1.26, 0.07 }, { "ping", 1.5, 0.14 }, { "ping", 2, 0.21 }, { "smash", 0.3 } }, volume = 1 },
		{ id = "reveal_1", name = "Reveal: Common", about = "", old = {}, stand = { "reveal_show", 1.02 }, volume = 1 },
		{ id = "reveal_2", name = "Reveal: Uncommon", about = "", old = {}, stand = { "reveal_show", 1.04 }, volume = 1 },
		{ id = "reveal_3", name = "Reveal: Rare", about = "", old = {}, stand = { "reveal_show", 1.06 }, volume = 1 },
		{ id = "reveal_5", name = "Reveal: Legendary", about = "", old = {}, stand = { "reveal_show", 1.1 }, volume = 1 },
		{ id = "reveal_6", name = "Reveal: Mythic", about = "", old = {}, stand = { "reveal_show", 1.12 }, volume = 1 },
		{ id = "reveal_7", name = "Reveal: Divine and up", about = "", old = {}, stand = { "reveal_show", 1.14 }, volume = 1 },
		{ id = "card_traits", name = "Trait and size appear", about = "", old = { { "ping", 1.26 } }, volume = 0.6 },
		{ id = "card_in", name = "Card slides in", about = "", old = { { "smash", 0.9 } }, volume = 0.6 },
		{ id = "card_count", name = "Value counting up", about = "", old = { { "pickup", 1.2 } }, volume = 0.35 },
		{ id = "card_stamp", name = "Total stamped", about = "", old = { { "smash", 0.7 }, { "ping", 1.5 } }, volume = 0.9 },
		{ id = "card_plain", name = "Next line", about = "", old = { { "ping", 1 } }, volume = 0.5 },
	} },
	{ id = "upgrade", name = "CLAW UPGRADE", icon = "level", list = {
		{ id = "up_crumble", name = "Old machine crumbles", about = "", old = { { "smash", 0.4 } }, volume = 0.9 },
		{ id = "up_swirl", name = "Cubes swirl", about = "Notes that climb", old = { { "ping", 0.6 } }, volume = 0.6 },
		{ id = "up_word", name = "New name appears", about = "", old = { { "ping", 1.8 } }, volume = 0.8 },
		{ id = "up_cubes", name = "Cubes land", about = "Clicks as the new machine builds", old = { { "pickup", 0.9 } }, volume = 0.4 },
		{ id = "up_built", name = "Machine finished", about = "", old = { { "ping", 1.2 } }, volume = 0.9 },
		{ id = "up_cheer", name = "Extra cheers", about = "For the bigger upgrades", old = { { "ping", 1.2 } }, volume = 0.6 },
	} },
	{ id = "world", name = "WORLD", icon = "map", list = {
		{ id = "step", name = "Footstep", about = "Barely there", old = {}, volume = 0.078 },
		{ id = "jump", name = "Jump", about = "", old = {}, volume = 0.14 },
		{ id = "land", name = "Landing", about = "", old = {}, volume = 0.2 },
		{ id = "sprint_on", name = "Start sprinting", about = "", old = {}, volume = 0.17 },
		{ id = "talk", name = "Someone talks", about = "A small hum every few letters", old = {}, volume = 0.13 },
		{ id = "teleport_out", name = "Teleport away", about = "", old = {}, volume = 0.42 },
		{ id = "teleport_in", name = "Teleport arrives", about = "", old = {}, volume = 0.42 },
		{ id = "courier", name = "Worker delivers", about = "Two knocks and two notes", old = {}, volume = 0.3 },
		{ id = "whisper", name = "Private message", about = "", old = {}, volume = 0.3 },
	} },
	{ id = "menus", name = "COINS AND MENUS", icon = "coins", list = {
		{ id = "button", name = "Button press", about = "Every button in the menus", old = {}, volume = 0.35 },
		{ id = "window_open", name = "Window opens", about = "", old = {}, volume = 0.31 },
		{ id = "window_shut", name = "Window shuts", about = "", old = {}, volume = 0.25 },
		{ id = "tab", name = "Changing tabs", about = "", old = {}, volume = 0.25 },
		{ id = "switch", name = "Setting on or off", about = "", old = {}, volume = 0.38 },
		{ id = "hover", name = "Hovering", about = "Computer only, barely there", old = {}, volume = 0.17 },
		{ id = "sale_pour", name = "Bag empties", about = "Blocks tumble onto the counter", old = {}, volume = 0.44 },
		{ id = "chest_shake", name = "Chest shakes", about = "Just before it opens", old = {}, volume = 0.4 },
		{ id = "chest_open", name = "Chest opens", about = "Timed chests and daily rewards", old = {}, volume = 0.55 },
		{ id = "stamp", name = "Stamped", about = "A day ticked off, a set complete", old = {}, volume = 0.45 },
		{ id = "ticket", name = "Ticket won", about = "", old = {}, volume = 0.4 },
		{ id = "page", name = "Book page", about = "Opening a card or a page in the BOOK", old = {}, volume = 0.22 },
		{ id = "charm_found", name = "Charm found", about = "", old = {}, volume = 0.55 },
		{ id = "prompt", name = "Walk-up button", about = "Using a sign, a shop or a person", old = { { "ping", 1.35 } }, volume = 0.5 },
		{ id = "coin_tick", name = "Coins counting", about = "Coins landing in the counter", old = { { "pickup", 1.5 } }, volume = 0.4 },
		{ id = "coin_total", name = "Coins done", about = "The last coin lands", old = { { "ping", 1.9 } }, volume = 0.7 },
		{ id = "bought", name = "Something bought", about = "", old = { { "ping", 1.1 } }, volume = 0.7 },
		{ id = "news_info", name = "News: heads up", about = "", old = { { "ping", 1 } }, volume = 0.55 },
		{ id = "news_good", name = "News: nice", about = "New in your book, level up, lucky win", old = { { "ping", 1.35 } }, volume = 0.6 },
		{ id = "news_no", name = "News: you can't", about = "Not enough coins, bag full, locked", old = { { "ping", 0.65 } }, volume = 0.6 },
		{ id = "news_coins", name = "News: coins earned", about = "", old = { { "ping", 1.6 } }, volume = 0.65 },
		{ id = "news_win", name = "News: big win", about = "New tool, bigger room, new worker", old = { { "ping", 1.4 } }, volume = 0.8 },
		{ id = "news_frenzy", name = "Frenzy starts", about = "", old = { { "ping", 1.4 } }, volume = 0.9 },
		{ id = "meter_hot", name = "Almost a frenzy", about = "The smash meter is nearly full", old = {}, volume = 0.5 },
		{ id = "frenzy_tick", name = "Frenzy's last seconds", about = "Three ticks", old = {}, volume = 0.45 },
		{ id = "frenzy_over", name = "Frenzy over", about = "", old = {}, volume = 0.55 },
	} },
} :: { Group }

local byId: { [string]: Sound } = {}
for _, sound in Sounds.Trip do
	byId[sound.id] = sound
	Sounds.Picks[sound.id] = "C"
end
for _, group in Sounds.Groups do
	for _, sound in group.list do
		byId[sound.id] = sound
	end
end

function Sounds.get(id: string): Sound?
	return byId[id]
end

-- "old", one of the styles, or a polished take: P1, P2...
function Sounds.valid(id: any, version: any): boolean
	return type(id) == "string" and byId[id] ~= nil and type(version) == "string"
		and (version == "old" or table.find(Sounds.Styles, version) ~= nil or string.match(version, "^P%d$") ~= nil)
end

-- The polished takes of a sound that are uploaded, as versions: { "P1", "P2", "P3" }. They take turns.
function Sounds.takes(id: string): { string }
	local takes = {}
	while SoundIds[`{id}_P{#takes + 1}`] do
		table.insert(takes, `P{#takes + 1}`)
	end
	return takes
end

-- Where a version's audio is: uploaded, or in Studio the copy that tools/studio/sounds.sh puts there.
function Sounds.address(id: string, version: string, studio: boolean): string?
	local uploaded = SoundIds[`{id}_{version}`]
	if uploaded then
		return "rbxassetid://" .. uploaded
	end
	return if studio then `rbxasset://sounds/smashatoy/{id}_{version}.ogg` else nil
end

-- choices as text, to paste in a chat or back into the picker: "hit_hammer=C pickup=A"
function Sounds.encode(picks: { [string]: string }): string
	local words = {}
	for _, group in Sounds.Groups do
		for _, sound in group.list do
			if picks[sound.id] then
				table.insert(words, `{sound.id}={picks[sound.id]}`)
			end
		end
	end
	return table.concat(words, " ")
end

-- skips anything it does not know
function Sounds.decode(text: string): { [string]: string }
	local picks = {}
	for id, version in string.gmatch(text, "([%w_]+)=(%w+)") do
		if Sounds.valid(id, version) then
			picks[id] = version
		end
	end
	return picks
end

return Sounds
