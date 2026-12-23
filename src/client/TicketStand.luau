-- The stack of claw tickets on the player's own stand (server/TicketStand), one voxel stub for each
-- ticket up to MOST, and the stub that flies into the claw machine when a ticket pays for a play.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TicketModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("TicketModels"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Settings = require(script.Parent.Settings)

local TicketStand = {}

local TAG = "TicketStand"
local MOST = 30 -- stubs shown, however many there are
local PER_STACK = 10
local LAYER = 0.17 -- one stub's height
local FLIGHT, SINK = 0.75, 0.35 -- seconds to the slot, and going down into it
local PARTY = 1.3 -- seconds the machine is lit after it
local NEAR = 90 -- studs from the camera at which the big ticket still turns
local BIG = 0.55 -- the big ticket against the one in ITEMS
local SLOT = Vector3.new(4.3, 4.1, 5.2) -- the gold slot on every claw machine's desk, from its Origin
local BULBS = 14
local EDGE, DEEP = Color3.fromRGB(196, 40, 150), Color3.fromRGB(168, 32, 130)
local PINK, GOLD = Color3.fromRGB(255, 92, 190), Color3.fromRGB(255, 214, 74)
local UNLIT = Color3.fromRGB(90, 60, 150)

local count = 0
local shown = 0
local stubs: { Model } = {}
local stand: Model? = nil
local big: Model? = nil
local popped = 0 -- when the newest stub arrived
type Flight = { model: Model, from: CFrame, to: CFrame, front: CFrame, age: number, landed: boolean, lights: Model? }
local flying: { Flight } = {}

local function mine(model: Instance): boolean
	local node: Instance? = model.Parent
	while node do
		local owner = node:GetAttribute("Owner")
		if owner ~= nil then
			return owner == Players.LocalPlayer.UserId
		end
		node = node.Parent
	end
	return false
end

local function find(): Model?
	for _, model in CollectionService:GetTagged(TAG) do
		if mine(model) and model:GetAttribute("At") then
			return model :: Model
		end
	end
	return nil
end

-- where stub `i` lies: three stacks of ten side by side, each a little askew
local function spot(at: CFrame, i: number): CFrame
	local stack, level = (i - 1) // PER_STACK, (i - 1) % PER_STACK
	local turn = math.rad(((i * 37) % 17) - 8)
	return at * CFrame.new((stack - 1) * 1.12, 0.08 + level * LAYER, 0) * CFrame.Angles(0, turn, 0)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local new = Instance.new("Part")
	new.Name = name
	new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch = true, false, false, false
	new.CastShadow = false
	new.Size, new.Color, new.Material, new.CFrame = size, color, material or Enum.Material.SmoothPlastic, cf
	new.Parent = parent
	return new
end

-- one ticket lying down. Only the top of each stack shows its face, so the others are a single part
local function face(model: Model, on: boolean)
	local top = model:FindFirstChild("Face")
	if on and not top then
		local at = model:GetPivot()
		part(model, "Face", Vector3.new(0.8, 0.155, 1.1), at * CFrame.new(0, 0.01, 0), PINK)
		part(model, "Star", Vector3.new(0.4, 0.165, 0.4), at * CFrame.new(0, 0.01, 0), GOLD)
	elseif top and not on then
		top:Destroy();
		(model:FindFirstChild("Star") :: Instance):Destroy()
	end
end

local function stub(cf: CFrame, i: number): Model
	local model = Instance.new("Model")
	model.Name = "Stub"
	model.PrimaryPart = part(model, "Edge", Vector3.new(0.95, 0.15, 1.7), cf, if i % 2 == 0 then EDGE else DEEP)
	return model
end

-- the ticket of ITEMS, upright, its middle at `cf`
local function ticket(cf: CFrame, scale: number): Model
	local model = Instance.new("Model")
	model.Name = "Ticket"
	model.PrimaryPart = part(model, "Middle", Vector3.one * 0.1, cf, PINK)
	for _, piece in TicketModels.List.claw() do
		local size, at, color = piece[1], piece[2], piece[3]
		part(model, "Voxels", Vector3.new(size[1], size[2], size[3]) * scale,
			cf * CFrame.new(Vector3.new(at[1], at[2] - 1.26, at[3]) * scale), Color3.fromRGB(color[1], color[2], color[3]))
	end
	return model
end

-- the big one turning over the stack
local function floating(at: CFrame): CFrame
	local still = Anim.reduced()
	local now = if still then 0 else os.clock()
	return at * CFrame.new(0, 3.6 + math.sin(now * 2) * 0.12, 0) * CFrame.Angles(0, math.pi + 0.3 + math.sin(now) * 0.3, 0)
end

local function clear()
	for _, model in stubs do
		model:Destroy()
	end
	table.clear(stubs)
	shown = 0
	if big then
		big:Destroy()
		big = nil
	end
end

local function draw()
	local now = find()
	if now ~= stand then
		clear()
		stand = now
	end
	if not stand then
		return
	end
	local at = stand:GetAttribute("At") :: CFrame
	local want = math.min(count, MOST)
	for i = shown + 1, want do
		local model = stub(spot(at, i), i)
		model.Parent = stand
		stubs[i] = model
		popped = os.clock()
	end
	for i = shown, want + 1, -1 do
		stubs[i]:Destroy()
		stubs[i] = nil
	end
	shown = want
	for i, model in stubs do
		model:PivotTo(spot(at, i)) -- the wall can move
		face(model, i == want or i % PER_STACK == 0)
	end
	if want > 0 and not big then
		big = ticket(floating(at), BIG)
		big.Parent = stand
	elseif want == 0 and big then
		big:Destroy()
		big = nil
	end
end

function TicketStand.setState(state: any)
	count = state.tickets or 0
	draw()
end

-- a ticket paid for a play: it flies from the stand into the slot on the machine's desk
function TicketStand.feed()
	local machine = stand and (stand.Parent :: Instance):FindFirstChild("ClawMachine")
	local front = machine and machine:GetAttribute("Origin") :: CFrame?
	if not stand or not front then
		return
	end
	local from = floating(stand:GetAttribute("At") :: CFrame)
	local model = ticket(from, BIG)
	model.Parent = Workspace
	local slot = front * CFrame.new(SLOT + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, math.pi / 2, 0)
	table.insert(flying, { model = model, from = from, to = slot, front = front, age = if Anim.reduced() then FLIGHT + SINK else 0, landed = false })
	Fx.play("coin_tick", 1.2)
end

-- the machine takes it: bulbs chase along the desk while a gold bar fills
local function light(one: Flight, since: number)
	local lights = one.lights
	if not lights then
		lights = Instance.new("Model")
		lights.Name = "TicketLights"
		part(lights, "Bar", Vector3.new(0.1, 0.34, 0.12), one.front, GOLD, Enum.Material.Neon)
		for i = 1, BULBS do
			part(lights, `Bulb{i}`, Vector3.new(0.3, 0.22, 0.22), one.front * CFrame.new((i - (BULBS + 1) / 2) * 0.8, 4.27, 6.4), UNLIT)
		end
		lights.Parent = Workspace
		one.lights = lights
	end
	local bar = (lights :: Model):FindFirstChild("Bar") :: Part
	local full = math.clamp(since / 0.35, 0.02, 1)
	bar.Size = Vector3.new(11.4 * full, 0.34, 0.12)
	bar.CFrame = one.front * CFrame.new(5.7 * (1 - full), 3.5, 6.38)
	-- a slow, steady glow for players who turned flashing down
	local calm = Settings.get("calm") > 0 or Anim.reduced()
	for i = 1, BULBS do
		local bulb = (lights :: Model):FindFirstChild(`Bulb{i}`) :: Part
		local on = calm or (i + math.floor(since * 12)) % 3 == 0
		bulb.Color = if on then GOLD else UNLIT
		bulb.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function step(dt: number)
	for i = #flying, 1, -1 do
		local one = flying[i]
		one.age += dt
		local down = one.age - FLIGHT
		if down < 0 then
			local t = one.age / FLIGHT
			local along = t * t * (3 - 2 * t)
			one.model:PivotTo(one.from:Lerp(one.to, along) * CFrame.new(0, math.sin(t * math.pi) * 1.6, 0) * CFrame.Angles(0, along * math.pi * 2, 0))
		elseif down < SINK then
			one.model:PivotTo(one.to * CFrame.new(0, -2.4 * (down / SINK) ^ 2, 0))
		elseif down < SINK + PARTY then
			if not one.landed then
				one.landed = true
				one.model:Destroy()
				Fx.play("coin_total", 1.6)
				Fx.burst((one.front * CFrame.new(SLOT)).Position, GOLD, 24)
			end
			light(one, down - SINK)
		else
			if one.lights then
				one.lights:Destroy()
			end
			table.remove(flying, i)
		end
	end
	local at = stand and stand:GetAttribute("At") :: CFrame?
	if not at or (at.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude > NEAR then
		return
	end
	if big then
		big:PivotTo(floating(at))
	end
	-- the newest stub drops onto the stack
	local top = stubs[shown]
	local since = os.clock() - popped
	if top and since < 0.35 and not Anim.reduced() then
		top:PivotTo(spot(at, shown) * CFrame.new(0, (1 - since / 0.35) ^ 2 * 2, 0))
	elseif top and since < 0.6 then
		top:PivotTo(spot(at, shown))
	end
end

function TicketStand.init()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(draw)
	RunService.RenderStepped:Connect(step)
end

-- for the tests
function TicketStand.shownStubs(): number
	return shown
end
function TicketStand.inFlight(): number
	return #flying
end

return TicketStand
