-- Particles, sounds and camera shake. Client only, pooled, and cheap.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Fx = {}

local POOL = 8
local pool = {}
local nextSlot = 1
local sounds: { [string]: Sound } = {}

local function sound(name: string, id: string, volume: number)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = volume
	s.Parent = SoundService
	sounds[name] = s
end

function Fx.init()
	local anchor = Instance.new("Part")
	anchor.Name = "FxAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Position = Vector3.new(0, -200, 0)
	anchor.Parent = Workspace
	for i = 1, POOL do
		local attachment = Instance.new("Attachment")
		attachment.Parent = anchor
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Lifetime = NumberRange.new(0.35, 0.8)
		emitter.Speed = NumberRange.new(10, 24)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = NumberSequence.new(0.5, 0)
		emitter.LightEmission = 0.3
		emitter.Parent = attachment
		pool[i] = { attachment = attachment, emitter = emitter }
	end
	sound("smash", "rbxasset://sounds/clickfast.wav", 1)
	sound("pickup", "rbxasset://sounds/clickfast.wav", 0.35)
	sound("ping", "rbxasset://sounds/electronicpingshort.wav", 0.6)
end

function Fx.play(name: string, pitch: number?)
	local s = sounds[name]
	if s then
		s.PlaybackSpeed = pitch or 1
		SoundService:PlayLocalSound(s)
	end
end

function Fx.burst(position: Vector3, color: Color3, count: number)
	local slot = pool[nextSlot]
	nextSlot = nextSlot % POOL + 1
	slot.attachment.WorldPosition = position
	slot.emitter.Color = ColorSequence.new(color)
	slot.emitter:Emit(math.clamp(count, 6, 30))
end

function Fx.shake(strength: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * strength
	TweenService:Create(humanoid, TweenInfo.new(0.2), { CameraOffset = Vector3.zero }):Play()
end

return Fx
