-- lune run tests/music          (from the game folder)
-- The background music: every song has its file, the right one plays in each part of the game, songs
-- fade into each other, keep their place, follow the setting and make way for big sounds and windows.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Songs, SongIds, Sounds, Layout, Rooms = load("Songs"), load("SongIds"), load("Sounds"), load("MapLayout"), load("Rooms")

-- the list ---------------------------------------------------------------------------
local files, inSection = {}, {}
for _, file in fs.readDir(`{root}/art/music`) do
	files[file] = true
end
for name, section in Songs.Sections do
	check(#section.songs >= 2 or Songs.get(section.songs[1]).loop, `{name} has a song to go on to`)
	for _, id in section.songs do
		check(Songs.get(id), `{name}: no song {id}`)
		inSection[id] = true
	end
end
for _, id in Songs.Moments do
	check(Songs.get(id), `Moments: no song {id}`)
	inSection[id] = true
end
for _, song in Songs.List do
	check(files[song.id .. ".ogg"], `no file for {song.id}: run tools/music/make.py`)
	check(inSection[song.id], `{song.id} never plays`)
	files[song.id .. ".ogg"] = nil
end
check(next(files) == nil, `{next(files)} belongs to no song`)
for id in SongIds do
	check(Songs.get(id), `SongIds: no song {id}`)
end
for id in Songs.Ducks do
	check(Sounds.get(id), `Ducks: no sound {id}`)
end
check(Songs.address("token_lounge", false) == nil or SongIds.token_lounge, "live servers never look for a file on the player's computer")

-- playing ----------------------------------------------------------------------------
Mock.studio = true
local LENGTH = 200
local service = Mock.game:GetService("SoundService")
local function setup(sound: any)
	sound.TimeLength = if sound.Name == "Music_ascension" then 13 else LENGTH
end
local Music, Fx, Settings = Mock.require(client:FindFirstChild("Music")), Mock.require(client:FindFirstChild("Fx")), Mock.require(client:FindFirstChild("Settings"))
Settings.set("music", 1)
Music.init()
local body
local character = Mock.Instance.new("Model")
body = Mock.Instance.new("Part", character)
body.Name = "HumanoidRootPart"
player.Character = character
local room = Layout.rooms[1]
local HALL, ROOM = roblox.Vector3.new(0, 3, 0), roblox.Vector3.new(room.x, 3, room.z)
body.Position = HALL

local state = { title = true, window = false, hush = false }
local loudest, quietest = 0, 1
local function songs(): { any }
	local out = {}
	for _, sound in service:GetChildren() do
		if string.find(sound.Name, "^Music_") then
			setup(sound)
			table.insert(out, sound)
		end
	end
	return out
end
local function run(seconds: number)
	loudest, quietest = 0, math.huge
	local dt = 1 / 30
	for _ = 1, math.round(seconds / dt) do
		Mock.step(dt, dt)
		local power = 0
		songs()
		Music.update(dt, state)
		for _, sound in songs() do
			if sound.Playing then
				sound.TimePosition += dt
				if sound.TimePosition >= sound.TimeLength then
					sound.Playing, sound.TimePosition = sound.Looped == true, 0
				end
				power += sound.Volume ^ 2
			end
		end
		loudest, quietest = math.max(loudest, math.sqrt(power)), math.min(quietest, math.sqrt(power))
	end
end
local function sound(id: string): any
	return service:FindFirstChild("Music_" .. id)
end
local function on(): number
	local n = 0
	for _, s in songs() do
		n += if s.Playing then 1 else 0
	end
	return n
end

run(0.5)
check(Music.playing() == "corner_booth", "the title screen has music")
check(sound("corner_booth").Volume < Songs.Volume * 0.5, "which fades in")
run(4)
check(math.abs(sound("corner_booth").Volume - Songs.Volume) < 1e-6, "to full")
body.Position = ROOM
state.title = false
run(8)
local song, section = Music.playing()
check(song == "corner_booth" and section == "room" and on() == 1, "into the Arcade the same song plays on")

body.Position = HALL
run(3)
check(Music.playing() == "corner_booth", "stepping out for a moment does not change the song")
body.Position = ROOM
run(3)
body.Position = HALL
run(3)
check(Music.playing() == "corner_booth", "nor does going in and out")
run(1.5)
check(Music.playing() == "token_lounge" and on() == 2, "staying in the hall does, and the two overlap")
run(4)
check(on() == 1 and quietest > Songs.Volume * 0.5 and loudest < Songs.Volume * 1.25, `with no hole or bump: {quietest} to {loudest}`)

local before = sound("corner_booth").TimePosition
body.Position = ROOM
run(5)
check(Music.playing() == "corner_booth" and sound("corner_booth").TimePosition > before, "back in, the Arcade's song goes on where it left off")

-- an Arcade built out as far as it goes is still the Arcade
local width, depth = Rooms.size(Rooms.MAX)
body.Position = roblox.Vector3.new(room.x + width / 2 - 2, 3, room.z - (depth - Layout.roomSize / 2) + 2)
run(8)
check(Music.playing() == "corner_booth", "to its far corner")

-- one after another, each to its end
for _, want in { "loose_change", "slow_quarters", "happy_little_pieces", "steady_hands", "corner_booth" } do
	local now = Music.playing() :: string
	run(30)
	check(Music.playing() == now, `{now} is not cut short`)
	sound(now).TimePosition = LENGTH - 6
	run(5)
	check(Music.playing() == want and sound(now).Playing, `{want} starts over the last chord of {now}`)
	check(math.abs(sound(now).Volume - Songs.Volume) < 1e-6, "which is left to ring out")
	run(6)
	check(not sound(now).Playing and on() == 1, "and is then put away")
end
check(sound("corner_booth").TimePosition < 12, "the first one comes round again, from its start")
-- one that was nearly over is not picked up again
sound("corner_booth").TimePosition = LENGTH - 20
body.Position = HALL
run(8)
body.Position = ROOM
run(8)
check(Music.playing() == "loose_change", "a song with little left makes way for the next")
sound("loose_change").TimePosition = LENGTH - 6
run(12)
check(Music.playing() == "slow_quarters", "and on down the list")

-- the other sounds
Fx.init()
run(1)
Fx.play("nuke_boom")
run(0.6)
local volume = sound("slow_quarters").Volume
check(volume < Songs.Volume * 0.2, `an explosion pushes the music down: {volume}`)
run(6)
check(sound("slow_quarters").Volume == Songs.Volume, "and it comes back")
Fx.play("button")
run(0.3)
check(sound("slow_quarters").Volume == Songs.Volume, "a button does not")
state.window = true
run(1)
local equalizer = service:FindFirstChild("Music"):FindFirstChildOfClass("EqualizerSoundEffect")
check(equalizer.HighGain == Songs.Behind.high and sound("slow_quarters").Volume < Songs.Volume, "a window muffles it")
state.window = false
run(1)
check(equalizer.HighGain == 0, "until it shuts")
state.hush = true
run(1)
check(sound("slow_quarters").Volume == 0, "the sound picker gets silence")
state.hush = false
run(3)

-- the galaxy room and the way back up
Music.prepare()
check(sound("deep_shelf").Looped and not sound("ascension").Looped, "the galaxy room's piece goes round, the way up does not")
state.below = true
run(5)
check(Music.playing() == "deep_shelf" and on() == 1, "the galaxy room has its own music")
state.window = true
run(1)
check(equalizer.HighGain == 0, "which the upgrades do not muffle")
state.window = false
sound("deep_shelf").TimePosition = LENGTH - 3
run(6)
check(Music.playing() == "deep_shelf" and on() == 1 and quietest > Songs.Volume * Songs.get("deep_shelf").gain * 0.99, "and which never ends")
state.below = false
Music.moment("ascension")
run(0.1)
check(Music.playing() == "ascension" and sound("ascension").Volume == Songs.Volume * Songs.get("ascension").gain, "the way up starts at once")
run(4)
check(on() == 1, "alone")
run(5)
check(Music.playing() == "slow_quarters" and sound("ascension").Playing, "the Arcade's song comes in over its last chord")
run(4)
check(on() == 1 and sound("slow_quarters").Volume == Songs.Volume, "and goes on")
Music.moment("ascension")
run(1)
Music.moment(nil)
run(1)
check(Music.playing() == "slow_quarters" and sound("ascension").Volume < Songs.Volume * Songs.get("ascension").gain * 0.95, "skipping the scene ends its music early")
run(4)
check(on() == 1, "for good")
sound("deep_shelf").IsLoaded = false
state.below = true
run(4)
check(on() == 0, "a piece that has not loaded leaves silence, not the hall's songs")
sound("deep_shelf").IsLoaded = true
run(4)
check(Music.playing() == "deep_shelf", "until it has")
state.below = false
run(8)

-- the setting
Settings.set("music", 0)
Music.moment("ascension")
run(1)
check(on() == 0, "with the music off, the way up is silent too")
Settings.set("music", 1)
run(5)
local place = sound("slow_quarters").TimePosition
Settings.set("music", 0)
run(5)
check(on() == 0, "switched off, nothing plays")
Settings.set("music", 0.5)
run(4)
check(math.abs(sound("slow_quarters").Volume - Songs.Volume / 2) < 1e-6 and sound("slow_quarters").TimePosition < place + 5, "and on again it goes on from there, at the chosen volume")
check(Settings.get("sound") == 0.5, "sound effects have their own setting")

print(`music: {passed} checks passed`)
process.exit(0)
