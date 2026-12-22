-- Sounds and camera shake. Particles are in Particles.luau, what weapons shoot in Shots.luau.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local Fx = {}

local sounds: { [string]: Sound } = {}
local volumes: { [string]: number } = {} -- each sound at full effects volume

local function sound(name: string, id: string, volume: number)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = volume
	s.Parent = SoundService
	sounds[name] = s
	volumes[name] = volume
end

function Fx.init()
	sound("smash", "rbxasset://sounds/clickfast.wav", 1)
	sound("pickup", "rbxasset://sounds/clickfast.wav", 0.35)
	sound("ping", "rbxasset://sounds/electronicpingshort.wav", 0.6)
end

function Fx.play(name: string, pitch: number?)
	local s = sounds[name]
	local level = Settings.get("sound")
	if s and level > 0 then
		s.Volume = volumes[name] * level
		s.PlaybackSpeed = pitch or 1
		SoundService:PlayLocalSound(s)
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
