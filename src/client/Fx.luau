-- Sounds and camera shake. What each sound is: Shared/Sounds.luau. Particles are in Particles.luau, what weapons shoot in Shots.luau.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundMix = require(Shared:WaitForChild("SoundMix"))
local Sounds = require(Shared:WaitForChild("Sounds"))

local Anim = require(script.Parent.Anim)

local Music = require(script.Parent.Music)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local Fx = {}

local clips: { [string]: Sound } = {} -- by address
local picks: { [string]: string } = table.clone(Sounds.Picks)
local studio = RunService:IsStudio()
local mix = SoundMix.new() -- what plays when many want to
local takes: { [string]: { Sound } } = {} -- the polished files of a sound
local turns: { [string]: number } = {}
local held: { [string]: number } = {} -- how many of a held sound are running

local KICK, MOST = 0.45, 0.5 -- studs of camera kick for a shake of 1, and the most one ever is
local BACK = 0.14 -- seconds to settle: short, so it reads as a blow and not as a sway
local LAST = 0.45 -- of the toy-break sound under the hit that finishes a toy
local CHUNK = 0.03 -- share of the toy in one hit that also cracks
local FADE = 0.09 -- seconds a held sound takes to come, go or change
local CROSS = 2 -- seconds one background takes to melt into the next
local side = 1

local function clip(address: string): Sound
	local s = clips[address]
	if not s then
		s = Instance.new("Sound")
		s.Name = string.match(address, "[^/]+$") or address
		s.SoundId = address
		s.Parent = SoundService
		clips[address] = s
		task.spawn(function()
			ContentProvider:PreloadAsync({ s })
		end)
	end
	return s
end

local function start(address: string, volume: number, speed: number)
	local level = Settings.get("sound")
	if level > 0 then
		local s = clip(address)
		s.Volume = volume * level
		s.PlaybackSpeed = speed
		SoundService:PlayLocalSound(s)
	end
end

-- the new version's Sound, or nil while the sound is still the old one
local function versionOf(id: string): Sound?
	local version = picks[id]
	local address = if version and version ~= "old" then Sounds.address(id, version, studio) else nil
	return if address then clip(address) else nil
end

-- the polished take whose turn it is, or nil while the sound has none that can be heard
local function takeOf(id: string): Sound?
	local list = takes[id]
	if not list or picks[id] ~= Sounds.Picks[id] then -- the picker in Studio is trying another version
		return nil
	end
	for _ = 1, #list do
		turns[id] = (turns[id] or 0) % #list + 1
		if list[turns[id]].IsLoaded then
			return list[turns[id]]
		end
	end
	return nil
end

-- Blocks being set down somewhere in the world (a room building itself in): quiet, heard from where they
-- land and gone with distance. A few voices and a gap between them, however many land, so it never turns
-- into a rattle.
local VOICES, APART_ = 4, 0.11
local BLOCK = "claw_touch" -- a soft knock
local voices: { { part: BasePart, sound: Sound, free: number } } = {}
local placed = 0

function Fx.block(position: Vector3)
	local level, sound, now = Settings.get("sound"), Sounds.get(BLOCK), os.clock()
	if level <= 0 or not sound or now - placed < APART_ then
		return
	end
	local voice
	for _, one in voices do
		if now >= one.free then
			voice = one
			break
		end
	end
	if not voice then
		if #voices >= VOICES then
			return
		end
		local part = Instance.new("Part")
		part.Name, part.Size, part.Transparency = "BlockSound", Vector3.one * 0.2, 1
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local s = Instance.new("Sound")
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance, s.RollOffMaxDistance = 8, 70
		s.Parent = part
		part.Parent = Workspace
		voice = { part = part, sound = s, free = 0 }
		table.insert(voices, voice)
	end
	local polished = takeOf(BLOCK)
	local new = polished or versionOf(BLOCK)
	local old = Sounds.Clips[sound.old[1][1]]
	voice.part.Position = position
	voice.sound.SoundId = if new and new.IsLoaded then new.SoundId else old[1]
	voice.sound.Volume = sound.volume * 0.3 * level * (if polished then Sounds.Lift else 1)
	voice.sound.PlaybackSpeed = 1.15 + math.random() * 0.5 -- never the same knock twice in a row
	voice.free, placed = now + 0.3, now
	voice.sound:Play()
end

function Fx.init()
	for _, info in Sounds.Clips do
		clip(info[1])
	end
	for id in picks do
		versionOf(id)
	end
	local function polish(sound: Sounds.Sound)
		local list = {}
		for _, version in Sounds.takes(sound.id) do
			table.insert(list, clip(Sounds.address(sound.id, version, studio) :: string))
		end
		takes[sound.id] = if #list > 0 then list else nil
	end
	for _, group in Sounds.Groups do
		for _, sound in group.list do
			polish(sound)
		end
	end
	for _, sound in Sounds.Trip do
		polish(sound)
	end
end

-- which version of a sound to use from now on; its file starts loading
function Fx.pick(id: string, version: string)
	picks[id] = version
	versionOf(id)
end

-- whether the picked version can be heard; one that has not loaded plays the old sound instead
function Fx.ready(id: string): boolean
	local s = versionOf(id)
	return s == nil or s.IsLoaded
end

-- `name` is from Shared/Sounds.luau. `pitch` 1 is as recorded, 2 twice as high. `step` is which note
-- of a row this is.
-- `loud` multiplies the sound's own volume: 0.3 is a third as loud, and one that quiet leaves the music
-- be. A sound with `under` plays twice, the second copy lower, which is the weight under a hit; a polished
-- one has that in its file. False when it was left out, because it came too fast or too much is playing
-- (Shared/SoundMix.luau): callers never limit sounds themselves.
function Fx.play(name: string, pitch: number?, step: number?, loud: number?): boolean
	local speed, louder = pitch or 1, loud or 1
	local sound = Sounds.get(name)
	if not sound then
		warn(`[Fx] no sound called {name}`)
		return false
	end
	local polished = takeOf(name)
	local new = polished or versionOf(name)
	local heard = new ~= nil and new.IsLoaded
	if heard and sound.once and (step or 1) > 1 then
		return false -- the first note played the whole row
	end
	local share = mix.ask(name, os.clock(), if heard and (new :: Sound).TimeLength > 0 then (new :: Sound).TimeLength / speed else 0.3)
	if not share then
		return false
	end
	if sound.stand and not heard then
		-- not uploaded or loaded yet: the sound it replaced plays, counted above as this one
		local stand = sound.stand
		sound = Sounds.get(stand[1]) :: Sounds.Sound
		polished = takeOf(stand[1])
		new = polished or versionOf(stand[1])
		heard = new ~= nil and new.IsLoaded
		speed, louder = speed * (stand[2] or 1), louder * (stand[3] or 1)
	end
	louder *= share
	local volume, under = sound.volume * louder, sound.under
	if Settings.get("sound") > 0 and (loud or 1) >= 0.5 then
		Music.heard(name) -- big ones push the music down
	end
	if polished then
		start(polished.SoundId, volume * Sounds.Lift, if sound.once then 1 else speed)
		return true
	elseif heard and new then
		if under and not sound.once then
			start(new.SoundId, volume * under[2], speed * under[1])
		end
		start(new.SoundId, volume, if sound.once then 1 else speed)
		return true
	end
	local first = sound.old[1]
	if under and first then
		start(Sounds.Clips[first[1]][1], Sounds.Clips[first[1]][2] * volume * under[2], first[2] * speed * under[1])
	end
	for _, layer in sound.old do
		local info = Sounds.Clips[layer[1]]
		if layer[3] then
			task.delay(layer[3], start, info[1], info[2] * louder, layer[2] * speed)
		else
			start(info[1], info[2] * louder, layer[2] * speed)
		end
	end
	return true
end

export type Held = { set: (pitch: number?, loud: number?) -> (), stop: () -> () }

-- A sound that goes on until it is told to stop, like a drill: <id>_start once, <id>_loop round and round,
-- <id>_stop at the end. nil while its loop is not uploaded or loaded: play single sounds then, as before.
-- Always call stop, also when the player leaves the toy or drops the tool.
function Fx.hold(id: string): Held?
	local from = takeOf(id .. "_loop")
	local info = Sounds.get(id .. "_loop")
	if not from or not info or Settings.get("sound") <= 0 then
		return nil
	end
	local loop = from:Clone()
	loop.Name, loop.Looped, loop.Volume = id .. "_held", true, 0
	loop.Parent = SoundService
	loop:Play()
	local share, live = 1, true
	held[id] = (held[id] or 0) + 1
	local function fade(to: number, seconds: number)
		TweenService:Create(loop, TweenInfo.new(seconds), { Volume = to }):Play()
	end
	local function level(): number
		return info.volume * Sounds.Lift * Settings.get("sound") * share
	end
	fade(level(), FADE)
	if Sounds.get(id .. "_start") then
		Fx.play(id .. "_start")
	end
	return {
		set = function(pitch: number?, loud: number?)
			if live then
				share = loud or share
				loop.PlaybackSpeed = pitch or loop.PlaybackSpeed
				fade(level(), FADE)
			end
		end,
		stop = function()
			if live then
				live = false
				held[id] -= 1
				fade(0, FADE)
				task.delay(FADE + 0.05, loop.Destroy, loop)
				if Sounds.get(id .. "_stop") then
					Fx.play(id .. "_stop")
				end
			end
		end,
	}
end

-- The background of a place, one at a time: the last one melts into it over CROSS seconds. nil: none.
-- Quiet and always there, so SoundMix does not count it. Follows the Sound effects setting.
local around: { id: string, sound: Sound, volume: number }? = nil

local function backdrop(one: any, share: number, seconds: number)
	TweenService:Create(one.sound, TweenInfo.new(seconds), { Volume = one.volume * share }):Play()
end

function Fx.loop(id: string?, level: number?)
	local info = if id then Sounds.get(id) else nil
	local from = if id then takeOf(id) else nil
	local was = around
	if was and was.id == id and info then
		was.volume = info.volume * Sounds.Lift * (level or 1)
		backdrop(was, Settings.get("sound"), CROSS)
		return
	end
	if was then
		around = nil
		backdrop(was, 0, CROSS)
		task.delay(CROSS + 0.1, was.sound.Destroy, was.sound)
	end
	if not id or not info or not from then
		return -- not uploaded or not loaded: call again later
	end
	local loop = from:Clone()
	loop.Name, loop.Looped, loop.Volume = id .. "_around", true, 0
	loop.Parent = SoundService
	loop:Play()
	local now = { id = id, sound = loop, volume = info.volume * Sounds.Lift * (level or 1) }
	around = now
	backdrop(now, Settings.get("sound"), CROSS)
end

Settings.changed(function(id)
	if id == "sound" and around then
		backdrop(around, Settings.get("sound"), FADE)
	end
end)

-- bits flying off a toy; `count` is how hard the hit was
function Fx.burst(position: Vector3, color: Color3, count: number)
	Particles.play("chips", position, { color = color, amount = math.clamp(count, 6, 30) / 16 })
end

-- where the view sits between shakes: client/FirstView raises it for a new player on a phone
Fx.rest = Vector3.zero

-- One sharp kick down and to the side, then straight back. Alternates sides, so a held button does
-- not push the view one way. A weaker blow never cuts a stronger one short. Off with Reduce Motion.
function Fx.shake(strength: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local far = math.min(strength * KICK, MOST) * Settings.get("shake")
	if not humanoid or far <= 0 or Anim.reduced() then
		return
	end
	local now = humanoid.CameraOffset
	if now and (now - Fx.rest).Magnitude > far then
		return
	end
	side = -side
	humanoid.CameraOffset = Fx.rest + Vector3.new(side * 0.5, -0.866, 0) * far
	TweenService:Create(humanoid, TweenInfo.new(BACK, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CameraOffset = Fx.rest }):Play()
end

-- the toy breaking, by what came off it (ToyStyle.breaks): "metal", "glass", "rubber", or nil for plastic
local function breaking(material: string?): string
	return if material and Sounds.get("break_" .. material) then "break_" .. material else "hit_toy"
end

-- One of the player's own blows landing on a toy: the kick and the sound. `share` is how much of the
-- toy came off, `big` a double hit. `calm` is CombatCam.calm(): no kick, because a jolt with every
-- blow of a combo the camera is showing made Nate sick. `watched` is any other fight camera: less.
function Fx.hit(info: any, share: number?, big: boolean?, calm: boolean?, watched: boolean?, material: string?)
	if not calm then
		Fx.shake(info.shake * (if big then 1.3 else 1) * (if watched then 0.6 else 1))
	end
	local name = if Sounds.get("hit_" .. info.id) then "hit_" .. info.id else breaking(material)
	-- a heavier blow sounds lower
	local pitch = (0.96 + math.random() * 0.08) * (if big then 0.9 else 1)
	if (held[info.id] or 0) == 0 then -- a drill that runs has its bites in its own sound
		Fx.play(name, pitch, nil, if big then 1.2 else 1)
	end
	-- a real chunk coming off is heard as the toy breaking, under the weapon
	if name ~= breaking(material) and (big or (share or 0) >= CHUNK) then
		Fx.play(breaking(material), pitch * 0.85, nil, 0.6)
	end
end

-- the blow that finishes a toy
function Fx.finish(material: string?)
	Fx.shake(1.2)
	Fx.play(breaking(material), 0.72, nil, LAST * 2)
	Fx.play("core")
end

return Fx
