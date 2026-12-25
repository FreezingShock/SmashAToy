-- The background music: every song, which part of the game it belongs to, and how it steps aside for
-- other sounds. The files are art/music/<id>.ogg, played by tools/music/make.py. What plays them in the
-- game is src/client/Music.luau. How to add one: docs/reference/music.md.
local SongIds = require(script.Parent.SongIds)

local Songs = {}

export type Song = {
	id: string,
	name: string,
	loop: boolean?, -- made without a beginning or an end
	gain: number?, -- times Songs.Volume, for scenes where the music leads
	tail: number?, -- for a moment: how long before its end the next song may come in
}
export type Section = {
	songs: { string }, -- in turn; a song another section also has keeps playing on the way there
	wait: number, -- seconds the player has to stay before the music follows
}
-- what the player is doing right now
export type Now = { title: boolean, claw: boolean, smashing: boolean, inRoom: boolean, below: boolean }

Songs.List = {
	{ id = "token_lounge", name = "Token Lounge" },
	{ id = "neon_after_closing", name = "Neon After Closing" },
	{ id = "corner_booth", name = "Corner Booth" },
	{ id = "slow_quarters", name = "Slow Quarters" },
	{ id = "loose_change", name = "Loose Change" },
	{ id = "happy_little_pieces", name = "Happy Little Pieces" },
	{ id = "steady_hands", name = "Steady Hands" },
	-- from tools/music/rebirth.py
	{ id = "deep_shelf", name = "Deep Shelf", loop = true, gain = 1.4 },
	{ id = "ascension", name = "Ascension", gain = 1.8, tail = 4.5 },
} :: { Song }

Songs.Sections = {
	title = { songs = { "neon_after_closing", "token_lounge" }, wait = 0 },
	hall = { songs = { "token_lounge", "neon_after_closing" }, wait = 2.5 },
	room = { songs = { "corner_booth", "slow_quarters" }, wait = 2.5 },
	smash = { songs = { "loose_change", "happy_little_pieces" }, wait = 2.5 },
	claw = { songs = { "steady_hands", "slow_quarters" }, wait = 0.5 },
	below = { songs = { "deep_shelf" }, wait = 0 }, -- the galaxy room under the smash pad
} :: { [string]: Section }

-- Pieces made to fit one scene, which Music.moment starts on the dot. Everything else stops for them.
Songs.Moments = { "ascension" }

Songs.Volume = 0.6 -- with the setting on 100%; the songs are all recorded equally loud
Songs.FadeIn = 3
Songs.FadeOut = 2.5
Songs.Overlap = 2.5 -- the next song starts this long before the end, over the last chord
Songs.Leftover = 35 -- a song with less than this to go is not picked up again; the next one starts
-- smashing and claw games come in bursts, so their music stays this long after the last hit or game
Songs.Linger = { smash = 14, claw = 10 }

-- Loud or important sounds push the music down: to which share of its volume, and for how long.
-- Fx.play sends every sound here by its name in Sounds.luau.
Songs.Ducks = {
	core = { 0.5, 1.2 },
	boom = { 0.4, 1.2 },
	anvil_land = { 0.5, 0.8 },
	zapper_strike = { 0.5, 0.8 },
	blackhole_snap = { 0.45, 1 },
	nuke_alarm = { 0.45, 1.5 },
	nuke_fall = { 0.35, 1.5 },
	nuke_boom = { 0.15, 3 },
	reveal_fall = { 0.45, 1.5 },
	reveal_step = { 0.4, 1.5 },
	reveal_dark = { 0.1, 2.5 }, -- the lights go out, and so does the band
	reveal_show = { 0.3, 2.5 },
	star_buy_1 = { 0.6, 0.8 },
	star_buy_2 = { 0.5, 1.5 },
	star_buy_3 = { 0.3, 3 },
	up_crumble = { 0.45, 1.5 },
	up_built = { 0.4, 1.8 },
	news_win = { 0.5, 1.5 },
	news_frenzy = { 0.5, 1.2 },
} :: { [string]: { number } }

-- Behind an open window or a conversation the music sounds like it is in the next room.
Songs.Behind = { volume = 0.7, high = -16, mid = -5 } -- share, and decibels off the top and the middle

local byId: { [string]: Song } = {}
for _, song in Songs.List do
	byId[song.id] = song
end

function Songs.get(id: string): Song?
	return byId[id]
end

function Songs.section(now: Now): string
	if now.title then
		return "title"
	elseif now.below then
		return "below"
	elseif now.claw then
		return "claw"
	elseif now.smashing then
		return "smash"
	end
	return if now.inRoom then "room" else "hall"
end

-- the song after `last` in a section, or its first
function Songs.after(section: string, last: string?): string
	local list = Songs.Sections[section].songs
	return list[(table.find(list, last or "") or 0) % #list + 1]
end

-- Where a song's audio is: uploaded, or in Studio the local copy.
function Songs.address(id: string, studio: boolean): string?
	local uploaded = SongIds[id]
	if uploaded then
		return "rbxassetid://" .. uploaded
	end
	return if studio then `rbxasset://sounds/smashatoy/music/{id}.ogg` else nil
end

return Songs
