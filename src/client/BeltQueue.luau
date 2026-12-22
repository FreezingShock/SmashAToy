-- Moves what the queue belts show, on this screen only: waiting toys glide to their places, the
-- front one falls into the hatch, the belt's slats run while anything is moving, and the next toy
-- rises out of the smash pad. The server says where things belong (server/Conveyor).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("MapLayout"))

local BeltQueue = {}

local SPEC = Layout.queueBelt
local SLAT_SPACING = 2.5

type Glide = { born: Vector3, shown: Vector3, from: Vector3, to: Vector3, start: number }
type Fall = { shown: CFrame, parts: { [BasePart]: { size: Vector3, offset: Vector3, rotation: CFrame } } }
-- where each part really stands (the server's place for it), and where this screen last put it
type Rise = { parts: { [BasePart]: { home: CFrame, shown: CFrame } } }
type Belt = { slats: { BasePart }, travelled: number, frame: CFrame? }

local glides: { [Instance]: Glide } = {}
local falls: { [Instance]: Fall } = {}
local rises: { [Instance]: Rise } = {}
local belts: { [Instance]: Belt } = {}
local folder: Folder
local last = 0

function BeltQueue.init()
	folder = Instance.new("Folder")
	folder.Name = "BeltSlats"
	folder.Parent = Workspace
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- past 1 and back, so a toy lands with a little bounce
local function overshoot(t: number): number
	local u = t - 1
	return 1 + 2.2 * u * u * u + 1.2 * u * u
end

local function shift(model: Instance, delta: Vector3)
	if delta.Magnitude > 1e-4 then
		(model :: Model):PivotTo((model :: Model):GetPivot() + delta)
	end
end

-- a waiting toy walks from where it was built to its place; true while it is moving
local function glide(model: Instance, now: number): boolean
	local at, born = model:GetAttribute("At"), model:GetAttribute("Born")
	if not at or not born then
		return false
	end
	local state = glides[model]
	if not state then
		state = { born = born, shown = born, from = born, to = born, start = -10 }
		glides[model] = state
	end
	if at ~= state.to then
		state.from, state.to, state.start = state.shown, at, now
	end
	local t = math.clamp((now - state.start) / Config.Conveyor.Step, 0, 1)
	local position = state.from:Lerp(state.to, smooth(t))
	shift(model, position - state.shown)
	state.shown = position
	return t < 1
end

-- the front toy slides over the mouth of the hatch, then tips down into it and shrinks away
local function fall(model: Instance, now: number)
	local since, at = model:GetAttribute("Since"), model:GetAttribute("At")
	if not since or not at then
		return
	end
	local state = falls[model]
	if not state then
		glide(model, now)
		local from = if glides[model] then glides[model].shown else model:GetAttribute("Born")
		local parts = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				parts[part] = { size = part.Size, offset = part.Position - from, rotation = part.CFrame.Rotation }
			end
		end
		state = { shown = CFrame.new(from), parts = parts }
		falls[model] = state
		glides[model] = nil
	end
	local t = math.clamp((now - since) / Config.Conveyor.Drop, 0, 1)
	local slide, drop = math.min(t / 0.45, 1), math.clamp((t - 0.4) / 0.6, 0, 1)
	local floor = state.shown.Position:Lerp(at, smooth(slide)) - Vector3.new(0, drop * drop * (SPEC.top + 6), 0)
	local size = 1 - 0.55 * drop
	for part, home in state.parts do
		part.Size = home.size * size
		part.CFrame = CFrame.new(floor + home.offset * size) * home.rotation
	end
end

-- The new toy starts under the pad and comes up into place. Every part is set from its own true
-- place, never nudged by a difference: a part that turns up or is rebuilt half way through was
-- never lowered, and nudging it up with the rest would leave it hanging over the pad for good.
local function rise(model: Instance, now: number)
	local start, height = model:GetAttribute("Rise"), model:GetAttribute("Height")
	if not start then
		return
	end
	local t = math.clamp((now - start) / Config.Conveyor.Rise, 0, 1)
	local state = rises[model]
	if not state then
		if t >= 1 then
			model:SetAttribute("Rise", nil)
			return -- old news: the toy is already up
		end
		state = { parts = {} }
		rises[model] = state
	end
	local lift = Vector3.new(0, if t >= 1 then 0 else -(height + 2) * (1 - overshoot(t)), 0)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local at = state.parts[part]
			if not at then
				at = { home = part.CFrame, shown = part.CFrame }
				state.parts[part] = at
			elseif (part.CFrame.Position - at.shown.Position).Magnitude > 0.01 then
				at.home = part.CFrame -- the server has moved it since
			end
			at.shown = at.home + lift
			part.CFrame = at.shown
		end
	end
	if t >= 1 then
		rises[model] = nil
		model:SetAttribute("Rise", nil) -- on this screen only: it is up
	end
end

local function run(conveyor: Instance, moving: boolean, dt: number)
	local frame = conveyor:GetAttribute("Frame")
	if not frame then
		return
	end
	local start = SPEC.back + SPEC.hatch
	local length = SPEC.front - start
	local belt = belts[conveyor]
	if not belt then
		belt = { slats = {}, travelled = 0, frame = nil }
		belts[conveyor] = belt
		for i = 1, math.floor(length / SLAT_SPACING) do
			local slat = Instance.new("Part")
			slat.Name = "BeltSlat"
			slat.Anchored = true
			slat.CanCollide = false
			slat.CanQuery = false
			slat.CanTouch = false
			slat.CastShadow = false
			slat.Color = Color3.fromRGB(70, 74, 100)
			slat.Size = Vector3.new(SPEC.width - 1, 0.05, 0.4)
			slat.Parent = folder
			belt.slats[i] = slat
		end
	end
	if moving then
		belt.travelled += dt * Config.Conveyor.Speed
	elseif belt.frame == frame then
		return
	end
	belt.frame = frame
	local gap = length / #belt.slats
	for i, slat in belt.slats do
		-- toward the hatch, which is at the low-z end
		local z = start + (i * gap - belt.travelled) % length
		slat.CFrame = frame * CFrame.new(0, SPEC.top + 0.02, z)
	end
end

local function forget(map: { [Instance]: any })
	for model in map do
		if not model:IsDescendantOf(Workspace) then
			map[model] = nil
		end
	end
end

function BeltQueue.update()
	local factories = Workspace:FindFirstChild("Factories")
	if not factories then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local dt = math.clamp(now - last, 0, 0.1)
	last = now
	for _, plot in factories:GetChildren() do
		local conveyor = plot:FindFirstChild("Conveyor")
		if conveyor then
			local moving = false
			local queue, falling = conveyor:FindFirstChild("Queue"), conveyor:FindFirstChild("Falling")
			for _, model in if queue then queue:GetChildren() else {} do
				moving = glide(model, now) or moving
			end
			for _, model in if falling then falling:GetChildren() else {} do
				fall(model, now)
				moving = true
			end
			run(conveyor, moving, dt)
		end
		local pad = plot:FindFirstChild("Toy")
		for _, model in if pad then pad:GetChildren() else {} do
			rise(model, now)
		end
	end
	forget(glides)
	forget(falls)
	forget(rises)
end

return BeltQueue
