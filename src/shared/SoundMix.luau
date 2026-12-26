-- Keeps many sounds at once from getting hectic. Pure: Fx asks before every sound, and gets back how loud
-- to play it, or nil to leave it out.
--   local mix = SoundMix.new()
--   mix.ask("pickup", os.clock(), 0.3)   -- 0.8, or nil
-- What a sound counts as comes from its group in Sounds.luau, or its line in `Kinds`.
-- Every number is a loudness Nate has heard on a listening page or a limit from docs/reference/game-feel.md.
local Sounds = require(script.Parent.Sounds)

local SoundMix = {}

export type Kind = {
	most: number, -- how many of them ring at once
	skip: boolean?, -- one too many is left out; without it, it plays softer
	gap: number, -- seconds between two of the same sound; a faster one is part of the one before
	apart: number?, -- seconds between any two of this kind, so two rows at once take turns
	tire: number, -- share of its loudness a sound keeps for each one just before it in a row
	least: number, -- and never less than this
	hush: number?, -- share the small ones keep while this rings
}

SoundMix.Types = {
	big = { most = 2, gap = 0.05, tire = 1, least = 1, hush = 0.5 }, -- rare moments: always heard, and the small ones make room
	hit = { most = 4, gap = 0.04, tire = 0.933, least = 0.7 }, -- the player's own blows
	reward = { most = 2, gap = 0.05, tire = 1, least = 1 },
	machine = { most = 3, gap = 0.04, tire = 1, least = 1 },
	tick = { most = 3, skip = true, gap = 0.09, apart = 0.09, tire = 0.955, least = 0.63 }, -- what comes in rows
	tap = { most = 3, gap = 0.04, tire = 1, least = 1 }, -- buttons: an answer to a finger is never left out
} :: { [string]: Kind }

local GROUPS = {
	smash = "hit", weapons = "hit", claw = "machine", arrows = "machine",
	reveal = "reward", world = "reward", upgrade = "reward", menus = "reward",
}

SoundMix.Kinds = {
	pickup = "tick",
	coin_tick = "tick",
	card_count = "tick",
	reveal_fall = "tick",
	claw_motor = "tick",
	claw_over = "tick",
	claw_lift = "tick",
	circle_in = "tick",
	zapper_crawl = "tick",
	blaster_marble = "tick",
	up_cubes = "tick",
	squeak = "tick",
	chompers_bite = "tick",
	disc_cut = "tick",
	parts_pile = "tick",
	parts_land = "tick",
	weapon_ready = "tick",
	punch_air = "tick",
	dice_tumble = "tick",
	team_hit = "tick",
	cannon_turn = "tick",
	ride_wind = "tick",
	clock_tick = "tap",
	button = "tap",
	prompt = "tap",
	tab = "tap",
	switch = "tap",
	hover = "tap",
	step = "tick",
	talk = "tick",
	page = "tap",
	window_open = "tap",
	window_shut = "tap",
	core = "big",
	finish_boom = "big",
	boom = "big",
	nuke_boom = "big",
	nuke_alarm = "big",
	blackhole_snap = "big",
	anvil_land = "big",
	reveal_show = "big",
	reveal_5 = "big",
	reveal_6 = "big",
	reveal_7 = "big",
	reveal_dark = "big",
	news_win = "big",
	news_frenzy = "big",
	up_built = "big",
	charm_found = "big",
} :: { [string]: string }

-- seconds between two of one sound, where its kind's gap is not right
SoundMix.Gaps = {
	swing = 0.8, -- every other hammer swing
	pickup = 0.105,
	coin_tick = 0.1,
	squeak = 0.3,
	parts_land = 0.25, -- one for a hit, however many fall
	step = 0.2,
	hover = 0.08, -- a mouse swept across a row of buttons
} :: { [string]: number }

local RING = 0.3 -- seconds a sound counts as ringing, however long its tail
local HUSH = 1 -- seconds the small ones stay down after a big one
local SOFTER = 0.7 -- one more than there is room for
local CROWD = 3 -- sounds of any kind ringing: from here on, what may be left out is
local SAME = 2 -- of one sound at once
local REST = 0.9 -- seconds of quiet after which a sound is fresh again

local kinds: { [string]: string } = {}
for _, group in Sounds.Groups do
	for _, sound in group.list do
		kinds[sound.id] = SoundMix.Kinds[sound.id] or GROUPS[group.id] or "reward"
	end
end
for _, sound in Sounds.Trip do
	kinds[sound.id] = "reward"
end

function SoundMix.kind(id: string): string
	return kinds[id] or "reward"
end

function SoundMix.new()
	local ringing: { { id: string, kind: string, till: number } } = {}
	local last: { [string]: number } = {}
	local any: { [string]: number } = {} -- the last of each kind
	local row: { [string]: number } = {}
	local hush, low = 0, 1
	local mix = {}

	-- `long` is how many seconds the sound lasts
	function mix.ask(id: string, now: number, long: number): number?
		local name = SoundMix.kind(id)
		local kind = SoundMix.Types[name]
		local before = last[id]
		if before and now - before < (SoundMix.Gaps[id] or kind.gap) then
			return nil
		end
		if kind.apart and any[name] and now - any[name] < kind.apart then
			return nil
		end
		local same, others = 0, 0
		for i = #ringing, 1, -1 do
			local one = ringing[i]
			if one.till <= now then
				table.remove(ringing, i)
			elseif one.kind == name then
				others += 1
				same += if one.id == id then 1 else 0
			end
		end
		local loud = 1
		if others >= kind.most or same > SAME or kind.skip and #ringing >= CROWD then
			if kind.skip then
				return nil
			end
			loud = SOFTER
		end
		local count = if before and now - before < math.max(REST, (SoundMix.Gaps[id] or 0) + 0.4) then (row[id] or 0) + 1 else 0
		row[id], last[id], any[name] = count, now, now
		loud *= math.max(kind.least, kind.tire ^ count)
		if kind.hush then
			hush, low = now + HUSH, kind.hush
		elseif now < hush and (name == "tick" or name == "tap") then
			loud *= low
		end
		table.insert(ringing, { id = id, kind = name, till = now + math.min(long, RING) })
		return loud
	end

	return mix
end

return SoundMix
