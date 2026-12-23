-- Sounds and camera shake. What each sound is: Shared/Sounds.luau. Particles are in Particles.luau, what weapons shoot in Shots.luau.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds"))

local Music = require(script.Parent.Music)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local Fx = {}

local clips: { [string]: Sound } = {} -- by address
local picks: { [string]: string } = table.clone(Sounds.Picks)
local studio = RunService:IsStudio()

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

local function start(address: string, volume: number, speed: number, share: number?)
	local level = Settings.get("sound")
	if level > 0 then
		local s = clip(address)
		s.Volume = volume * level * (share or 1)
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

function Fx.init()
	for _, info in Sounds.Clips do
		clip(info[1])
	end
	for id in picks do
		versionOf(id)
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
-- of a row this is. `share` makes it quieter: 0.3 is a third as loud.
function Fx.play(name: string, pitch: number?, step: number?, share: number?)
	local speed = pitch or 1
	local sound = Sounds.get(name)
	if not sound then
		warn(`[Fx] no sound called {name}`)
		return
	end
	if Settings.get("sound") > 0 and not share then
		Music.heard(name) -- big ones push the music down
	end
	local new = versionOf(name)
	if new and new.IsLoaded then
		if not sound.once then
			start(new.SoundId, sound.volume, speed, share)
		elseif (step or 1) == 1 then
			start(new.SoundId, sound.volume, 1, share)
		end
		return
	end
	for _, layer in sound.old do
		local info = Sounds.Clips[layer[1]]
		if layer[3] then
			task.delay(layer[3], start, info[1], info[2], layer[2] * speed, share)
		else
			start(info[1], info[2], layer[2] * speed, share)
		end
	end
end

-- bits flying off a toy; `count` is how hard the hit was
function Fx.burst(position: Vector3, color: Color3, count: number)
	Particles.play("chips", position, { color = color, amount = math.clamp(count, 6, 30) / 16 })
end

function Fx.shake(strength: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	strength *= Settings.get("shake")
	if not humanoid or strength <= 0 then
		return
	end
	humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * strength
	TweenService:Create(humanoid, TweenInfo.new(0.2), { CameraOffset = Vector3.zero }):Play()
end

return Fx
