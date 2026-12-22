-- Particles, sounds and camera shake. Client only, pooled, and cheap.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent.Settings)

local Fx = {}

local POOL = 8
local pool = {}
local nextSlot = 1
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
	local level = Settings.get("sound")
	if s and level > 0 then
		s.Volume = volumes[name] * level
		s.PlaybackSpeed = pitch or 1
		SoundService:PlayLocalSound(s)
	end
end

function Fx.burst(position: Vector3, color: Color3, count: number)
	local amount = Settings.get("particles")
	if amount <= 0 then
		return
	end
	local slot = pool[nextSlot]
	nextSlot = nextSlot % POOL + 1
	slot.attachment.WorldPosition = position
	slot.emitter.Color = ColorSequence.new(color)
	slot.emitter:Emit(math.ceil(math.clamp(count, 6, 30) * amount))
end

local function glow(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Parent = Workspace
	return part
end

-- what flies (or falls) while a delayed tool is on its way. Looks only; the server hits.
function Fx.launch(tool: any, from: Vector3, to: Vector3, delay: number)
	if tool.kind == "zap" then
		local warning = glow(Vector3.new(0.2, 30, 0.2), CFrame.new(to + Vector3.new(0, 15, 0)), Color3.fromRGB(110, 220, 255))
		if Settings.on("calm") then
			-- the thin marker only, with no bright bolt
			warning.Transparency = 0.7
			task.delay(delay, function()
				warning:Destroy()
			end)
			return
		end
		task.delay(delay, function()
			warning.Size = Vector3.new(1.8, 30, 1.8)
			TweenService:Create(warning, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			task.delay(0.3, function()
				warning:Destroy()
			end)
		end)
		return
	end
	local nuke = tool.kind == "nuke"
	local start = if nuke then to + Vector3.new(0, 45, 0) else from
	local size = if nuke then 3.5 else 1.2
	local color = if nuke then Color3.fromRGB(255, 205, 66) else Color3.fromRGB(230, 64, 64)
	local shot = glow(Vector3.one * size, CFrame.new(start), color, Enum.PartType.Ball)
	-- a thrown bundle lands early and sits burning its fuse; a rocket flies the whole time
	local flight = if tool.kind == "throw" then delay * 0.45 else delay
	TweenService:Create(shot, TweenInfo.new(flight, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
		CFrame = CFrame.new(to),
	}):Play()
	Fx.play("ping", if nuke then 0.4 else 0.8)
	task.delay(delay, function()
		shot:Destroy()
	end)
end

function Fx.explode(tool: any, position: Vector3)
	if not Settings.on("calm") then
		local radius = math.clamp(tool.power * 0.9, 6, if tool.kind == "nuke" then 40 else 14)
		local ball = glow(Vector3.one, CFrame.new(position), Color3.fromRGB(255, 180, 60), Enum.PartType.Ball)
		ball.Transparency = 0.15
		TweenService:Create(ball, TweenInfo.new(0.45, Enum.EasingStyle.Quad), {
			Size = Vector3.one * radius,
			Transparency = 1,
			Color = Color3.fromRGB(255, 80, 40),
		}):Play()
		task.delay(0.5, function()
			ball:Destroy()
		end)
	end
	Fx.burst(position, Color3.fromRGB(255, 150, 50), 30)
	Fx.burst(position + Vector3.new(0, 3, 0), Color3.fromRGB(90, 90, 100), 30)
	Fx.play("smash", 0.25)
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
