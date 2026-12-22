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

local function fade(part: Part, seconds: number, goal: { [string]: any })
	goal.Transparency = 1
	TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad), goal):Play()
	task.delay(seconds + 0.05, function()
		part:Destroy()
	end)
end

local Launch: { [string]: (Vector3, Vector3, number) -> () } = {}

-- a handful of marbles
Launch.shot = function(from, to, delay)
	local colors = { Color3.fromRGB(255, 79, 216), Color3.fromRGB(124, 255, 91), Color3.fromRGB(61, 245, 255) }
	for i = 1, 7 do
		local marble = glow(Vector3.one * 0.6, CFrame.new(from), colors[i % #colors + 1], Enum.PartType.Ball)
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6
		TweenService:Create(marble, TweenInfo.new(delay, Enum.EasingStyle.Linear), { CFrame = CFrame.new(to + spread) }):Play()
		task.delay(delay, function()
			marble:Destroy()
		end)
	end
	Fx.play("smash", 1.3)
end

-- an anvil and its growing shadow
Launch.drop = function(_, to, delay)
	local anvil = glow(Vector3.new(5, 3, 7), CFrame.new(to + Vector3.new(0, 36, 0)), Color3.fromRGB(96, 104, 130))
	anvil.Material = Enum.Material.Metal
	local shadow = glow(Vector3.new(1, 0.1, 1), CFrame.new(to), Color3.fromRGB(20, 18, 34))
	shadow.Material = Enum.Material.SmoothPlastic
	shadow.Transparency = 0.5
	TweenService:Create(shadow, TweenInfo.new(delay), { Size = Vector3.new(6, 0.1, 8) }):Play()
	TweenService:Create(anvil, TweenInfo.new(delay, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(to) }):Play()
	task.delay(delay, function()
		shadow:Destroy()
		fade(anvil, 0.5, { CFrame = anvil.CFrame + Vector3.new(0, 4, 0) })
	end)
end

Launch.disc = function(from, to, delay)
	local disc = glow(Vector3.new(4, 0.3, 4), CFrame.new(from.X, to.Y, from.Z), Color3.fromRGB(255, 221, 51))
	local past = to + (to - Vector3.new(from.X, to.Y, from.Z)).Unit * 7
	TweenService:Create(disc, TweenInfo.new(delay * 1.6, Enum.EasingStyle.Linear), {
		CFrame = CFrame.new(past) * CFrame.Angles(0, math.pi * 0.9, 0),
	}):Play()
	Fx.play("ping", 1.8)
	task.delay(delay * 1.6, function()
		disc:Destroy()
	end)
end

-- the teeth hop onto the toy and chatter until their bites are over
Launch.chomp = function(from, to, delay)
	local jaws = glow(Vector3.new(1.6, 1.2, 1.4), CFrame.new(from), Color3.fromRGB(230, 64, 110))
	jaws.Material = Enum.Material.SmoothPlastic
	TweenService:Create(jaws, TweenInfo.new(delay, Enum.EasingStyle.Back), { CFrame = CFrame.new(to) }):Play()
	task.delay(delay, function()
		for i = 1, 18 do
			if not jaws.Parent then
				return
			end
			local hop = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 3
			TweenService:Create(jaws, TweenInfo.new(0.12), { CFrame = CFrame.new(to + hop) }):Play()
			Fx.play("pickup", 0.8 + (i % 2) * 0.3)
			task.wait(0.25)
		end
		jaws:Destroy()
	end)
end

-- a dark ball that swells inside a spinning ring
Launch.void = function(_, to, delay)
	local core = glow(Vector3.one, CFrame.new(to), Color3.fromRGB(16, 10, 32), Enum.PartType.Ball)
	core.Material = Enum.Material.SmoothPlastic
	local ring = glow(Vector3.new(12, 0.2, 12), CFrame.new(to), Color3.fromRGB(190, 90, 255))
	ring.Transparency = 0.6
	TweenService:Create(core, TweenInfo.new(delay), { Size = Vector3.one * 7 }):Play()
	TweenService:Create(ring, TweenInfo.new(delay), {
		Size = Vector3.new(1, 0.2, 1),
		CFrame = CFrame.new(to) * CFrame.Angles(0, math.pi, 0),
		Transparency = 0,
	}):Play()
	Fx.play("ping", 0.35)
	task.delay(delay, function()
		ring:Destroy()
		fade(core, 0.2, { Size = Vector3.one * 0.2 })
	end)
end

-- what flies (or falls) while a delayed tool is on its way. Looks only; the server hits.
function Fx.launch(tool: any, from: Vector3, to: Vector3, delay: number)
	local own = Launch[tool.kind]
	if own then
		own(from, to, delay)
		return
	end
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

local BLASTS = { throw = true, rocket = true, zap = true, nuke = true }

-- only the tools that go bang leave a fireball
function Fx.explode(tool: any, position: Vector3)
	if not BLASTS[tool.kind] then
		return
	end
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
