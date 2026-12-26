-- The background music. It follows the player from one part of the game to the next, fading one song out
-- as another comes in, and steps aside for big sounds and open windows. Which songs, where and how:
-- Shared/Songs.luau. A song that is left keeps its place and goes on from there later.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Songs = require(Shared:WaitForChild("Songs"))

local Settings = require(script.Parent.Settings)

local Music = {}

type Deck = { id: string, sound: Sound, song: Songs.Song, level: number, ending: boolean } -- level: how far it is faded in, 0 to 1

local decks: { [string]: Deck } = {} -- every song asked for so far
local group: SoundGroup? = nil
local filter: EqualizerSoundEffect? = nil

local current: Deck? = nil -- fading in or playing; every other deck fades out
local section: string? = nil
local wanted: string?, wantedSince = nil, 0
local lastSong: { [string]: string } = {} -- by section, the song it played last

local moment: Deck? = nil -- a piece for one scene; while it plays there is no song

local lastHit, lastClaw = -math.huge, -math.huge
local ducks: { { to: number, till: number } } = {}
local duck, behind = 1, 0 -- smoothed: share of the volume left by ducking, and how far behind a window

local function deckOf(id: string): Deck?
	local deck = decks[id]
	local address = Songs.address(id, RunService:IsStudio())
	if deck or not address then
		return deck
	end
	local song = Songs.get(id) :: Songs.Song
	local sound = Instance.new("Sound")
	sound.Name = "Music_" .. id
	sound.SoundId = address
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Looped = song.loop == true
	sound.Parent = SoundService
	local made: Deck = { id = id, sound = sound, song = song, level = 0, ending = false }
	decks[id] = made
	task.spawn(function()
		ContentProvider:PreloadAsync({ sound })
	end)
	return made
end

-- seconds of the song still to come
local function left(deck: Deck): number
	local length = deck.sound.TimeLength
	return if length > 0 and not deck.sound.Looped then length - deck.sound.TimePosition else math.huge
end

-- the song a section goes on with: the one it left off in, unless that was nearly over
local function choose(name: string): Deck?
	local last = lastSong[name]
	local deck = if last then decks[last] else nil
	if deck and not deck.ending and left(deck) > Songs.Leftover then
		return deck
	end
	return deckOf(Songs.after(name, last))
end

-- makes `deck` the song that plays. The old one goes on until this one has loaded.
local function start(deck: Deck, name: string)
	if deck ~= current then
		if deck.ending or left(deck) <= Songs.Leftover then
			deck.sound.TimePosition = 0
			deck.ending = false
		end
		deck.sound:Resume()
		current = deck
	end
	section = name
	lastSong[name] = deck.id
	deckOf(Songs.after(name, deck.id)) -- so the next one is ready in time
end

local function inRoom(): boolean
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if body then
		for i in Layout.rooms do
			if Rooms.contains(i, 0, body.Position) then
				return true
			end
		end
	end
	return false
end

function Music.init()
	local made = Instance.new("SoundGroup")
	made.Name = "Music"
	made.Volume = 1
	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.HighGain, equalizer.MidGain, equalizer.LowGain = 0, 0, 0
	equalizer.Parent = made
	made.Parent = SoundService
	group, filter = made, equalizer
end

-- the player's own tool hit a toy
function Music.hit()
	lastHit = os.clock()
end

-- a sound effect is playing (Fx.play tells of every one)
function Music.heard(name: string)
	local info = Songs.Ducks[name]
	if info then
		table.insert(ducks, { to = info[1], till = os.clock() + info[2] })
	end
end

-- Loads what a trip to the galaxy room plays, so it is there in time. Call it when the window opens.
function Music.prepare()
	deckOf(Songs.Sections.below.songs[1])
	for _, id in Songs.Moments do
		deckOf(id)
	end
end

-- Starts a piece of Songs.Moments from its beginning, at once: the scene it was made for starts now.
-- nil ends it early. The song of wherever the player is by then follows its last chord.
function Music.moment(id: string?)
	local deck = if id then deckOf(id) else nil
	if moment then
		moment = nil
		section = nil -- so the next song is chosen afresh
	end
	if deck and deck.sound.IsLoaded and Settings.get("music") > 0 then
		deck.ending = false
		deck.level = 1
		deck.sound.TimePosition = 0
		deck.sound:Resume()
		moment, current = deck, nil
	end
end

-- the song that is playing and the part of the game it is for
function Music.playing(): (string?, string?)
	local deck = moment or current
	return deck and deck.id, if moment then nil else section
end

local function toward(value: number, goal: number, step: number): number
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

local function follow(state: { title: boolean, claw: boolean, below: boolean? })
	local now = os.clock()
	if state.claw then
		lastClaw = now
	end
	-- of a hit and a claw game that are both just over, the later one counts
	local clawing = state.claw or (now - lastClaw < Songs.Linger.claw and lastClaw > lastHit)
	local name = Songs.section({ title = state.title, claw = clawing, smashing = now - lastHit < Songs.Linger.smash, inRoom = inRoom(), below = state.below == true })
	if name ~= wanted then
		wanted, wantedSince = name, now
	end
	if name ~= section and (section == nil or now - wantedSince >= Songs.Sections[name].wait) then
		-- a song both parts share plays on
		local shared = current and not current.ending and table.find(Songs.Sections[name].songs, current.id)
		local deck = if shared then current else choose(name)
		if deck and deck.sound.IsLoaded then
			start(deck, name)
		elseif name == "below" then
			current = nil -- better no music down there than the hall's
		end
	elseif section and current and left(current) <= Songs.Overlap then
		local deck = deckOf(Songs.after(section, current.id))
		if deck and deck.sound.IsLoaded then
			current.ending = true
			start(deck, section)
		end
	end
end

-- every frame. `window`: a window or a conversation is open. `hush`: no music at all for now. `below`: in
-- the galaxy room, whose own windows do not muffle anything.
function Music.update(dt: number, state: { title: boolean, claw: boolean, window: boolean, hush: boolean, below: boolean? })
	local setting = Settings.get("music")
	if setting <= 0 then -- switched off: every song holds its place
		for _, deck in decks do
			if deck.sound.Playing then
				deck.level, deck.sound.Volume = 0, 0
				deck.sound:Pause()
			end
		end
		Music.moment(nil)
		return
	end
	if moment and (not moment.sound.Playing or left(moment) <= (moment.song.tail or Songs.Overlap)) then
		moment.ending = true
		Music.moment(nil)
	end
	if not moment then
		follow(state)
	end

	local goal, now = if state.hush then 0 else 1, os.clock()
	for i = #ducks, 1, -1 do
		if ducks[i].till <= now then
			table.remove(ducks, i)
		else
			goal = math.min(goal, ducks[i].to)
		end
	end
	duck = toward(duck, goal, dt * (if goal < duck then 6 else 0.7)) -- away quickly, back slowly
	behind = toward(behind, if state.window and not state.title and not state.below and not moment then 1 else 0, dt * 3)
	local equalizer = filter
	if equalizer and equalizer.HighGain ~= Songs.Behind.high * behind then
		equalizer.HighGain, equalizer.MidGain = Songs.Behind.high * behind, Songs.Behind.mid * behind
	end

	local volume = Songs.Volume * setting * duck * (1 - (1 - Songs.Behind.volume) * behind)
	for _, deck in decks do
		local sound = deck.sound
		if deck == moment then
			deck.level = 1
		elseif deck == current then
			if not sound.Playing then -- the setting came back on, or the last song had nothing to follow it
				if left(deck) <= 0.1 then
					sound.TimePosition = 0
				end
				sound:Resume()
			end
			deck.level = toward(deck.level, 1, dt / Songs.FadeIn)
		elseif not deck.ending then -- a song that is ending rings out by itself
			deck.level = toward(deck.level, 0, dt / Songs.FadeOut)
		elseif not sound.Playing or left(deck) <= 0.1 then
			deck.level = 0
		end
		sound.Volume = volume * (deck.song.gain or 1) * math.sin(deck.level * math.pi / 2) -- so two half-faded songs are as loud as one
		if deck.level <= 0 and deck ~= current and deck ~= moment and sound.Playing then
			sound:Pause()
		end
	end
end

return Music
