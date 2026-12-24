-- What is piled up on the player's own stands beside the toy machines (server/PlayStand): one small
-- ticket, capsule or fuse for each play up to MOST, a big one turning over them, and the big one that
-- goes into the machine when a play starts. The deck they lie on floats, and all of it bobs together:
-- only on this screen, and only while the stand is near and in view.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Booth = require(Shared:WaitForChild("Models"):WaitForChild("Cannons"):WaitForChild("Booth"))
local Config = require(Shared:WaitForChild("Config"))
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local PlayStandModels = require(Shared:WaitForChild("Models"):WaitForChild("PlayStandModels"))
local PlayStands = require(Shared:WaitForChild("PlayStands"))
local TicketModels = require(Shared:WaitForChild("Models"):WaitForChild("TicketModels"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Pace = require(script.Parent.Pace)
local Settings = require(script.Parent.Settings)

local PlayStand = {}

local MOST = 30 -- shown, however many there are
local PER_STACK = 10 -- tickets
local LAYER = 0.17 -- one ticket's height
local FLIGHT, SINK = 0.75, 0.35 -- seconds to the machine, and going down into it
local PARTY = 1.3 -- seconds the machine is lit after it
local NEAR, LIGHT_NEAR = 90, 45 -- studs from the camera at which a stand still moves; the second on a slow device
local FAST, SLOW, LIGHT_TICK = 30, 1 / 30, 1 / 15 -- every frame this near, seconds between two moves further off
local BOB, TILT, DIP = 0.14, 1.4, 0.3 -- studs, degrees, and how far the deck gives when a play lands on it
local FLOAT = 2.7 -- the big one's middle over the deck
local BULBS = 14
local EDGE, DEEP = Color3.fromRGB(196, 40, 150), Color3.fromRGB(168, 32, 130)
local PINK, GOLD = Color3.fromRGB(255, 92, 190), Color3.fromRGB(255, 214, 74)
local CYAN, WHITE = Color3.fromRGB(80, 232, 255), Color3.fromRGB(255, 255, 255)
local RED, CREAM, INK = Color3.fromRGB(235, 64, 84), Color3.fromRGB(255, 240, 200), Color3.fromRGB(92, 98, 124)
local UNLIT = Color3.fromRGB(90, 60, 150)

-- Each kind: its picture in ITEMS and how big it floats, how high its middle is, where it goes into the
-- machine (from the machine's Origin), and the front edge that lights up: how wide, and the height and
-- depth of its bar and its bulbs.
type Look = { picture: string, big: number, middle: number, slot: Vector3, wide: number, bar: { number }, bulbs: { number } }
local desk = Config.Drop.Floor
local muzzle = Booth.Pivot + Vector3.new(0, math.sin(math.rad(Booth.Rise)), -math.cos(math.rad(Booth.Rise))) * Booth.Reach
local LOOKS: { [string]: Look } = {
	-- the gold slot on every claw machine's desk
	tickets = { picture = "claw", big = 0.55, middle = 1.26, slot = Vector3.new(4.3, 4.1, 5.2), wide = 11.4, bar = { 3.5, 6.38 }, bulbs = { 4.27, 6.4 } },
	-- the glass tube of capsules on Toy Drop's desk
	capsules = { picture = "capsule", big = 0.55, middle = 1.55, slot = Vector3.new(3.6, desk + 1.7, 3.5), wide = 10.2, bar = { 3.02, 4.46 }, bulbs = { desk - 0.4, 4.42 } },
	-- the mouth of the cannon
	fuses = { picture = "fuse", big = 0.5, middle = 1.7, slot = muzzle, wide = 12, bar = { Config.Cannon.Deck - 0.35, 7.06 }, bulbs = { Config.Cannon.Deck + 0.14, 6.9 } },
}

type Stack = { id: string, look: Look, count: number, shown: number, items: { Model }, stand: Model?, big: Model?, popped: number, away: boolean, parts: { BasePart }, rest: { CFrame }, top: number, moved: number, riding: number }
local stacks: { [string]: Stack } = {}
for _, stand in PlayStands.List do
	stacks[stand.id] = { id = stand.id, look = LOOKS[stand.id], count = 0, shown = 0, items = {}, stand = nil, big = nil, popped = 0, away = false, parts = {}, rest = {}, top = 1, moved = 0, riding = 0 }
end
type Flight = { id: string, model: Model, look: Look, from: CFrame, to: CFrame, front: CFrame, age: number, landed: boolean, lights: Model? }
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

local function find(id: string): Model?
	for _, model in CollectionService:GetTagged(PlayStands.Tag) do
		if model:GetAttribute("Stand") == id and mine(model) and model:GetAttribute("Origin") then
			return model :: Model
		end
	end
	return nil
end

-- where the number `i` lies on the stand
local function spot(id: string, at: CFrame, i: number): CFrame
	local turn = math.rad(((i * 37) % 17) - 8)
	if id == "tickets" then -- three stacks of ten side by side, each a little askew
		local stack, level = (i - 1) // PER_STACK, (i - 1) % PER_STACK
		return at * CFrame.new((stack - 1) * 1.12, 0.08 + level * LAYER, 0) * CFrame.Angles(0, turn, 0)
	elseif id == "capsules" then -- four by four
		local layer, place = (i - 1) // 16, (i - 1) % 16
		return at * CFrame.new((place % 4 - 1.5) * 0.76, 0.33 + layer * 0.66, (1.5 - place // 4) * 0.76) * CFrame.Angles(0, turn * 2, 0)
	end
	-- fuses lie like logs, a row between the two under it
	local row, place = (i - 1) // 7, (i - 1) % 7
	return at * CFrame.new((place - 3) * 0.44 + (if row % 2 == 1 then 0.12 else -0.1), 0.2 + row * 0.4, 0) * CFrame.Angles(0, turn / 4, 0)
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

local function small(id: string, cf: CFrame, i: number): Model
	local model = Instance.new("Model")
	model.Name = "Stub"
	if id == "tickets" then
		model.PrimaryPart = part(model, "Edge", Vector3.new(0.95, 0.15, 1.7), cf, if i % 2 == 0 then EDGE else DEEP)
	elseif id == "capsules" then
		model.PrimaryPart = part(model, "Middle", Vector3.new(0.64, 0.1, 0.64), cf, WHITE)
		part(model, "Low", Vector3.new(0.58, 0.28, 0.58), cf * CFrame.new(0, -0.18, 0), if i % 3 == 0 then GOLD else PINK)
		part(model, "High", Vector3.new(0.58, 0.28, 0.58), cf * CFrame.new(0, 0.18, 0), CYAN)
	else
		model.PrimaryPart = part(model, "Stick", Vector3.new(0.38, 0.38, 2), cf, RED)
		part(model, "Band", Vector3.new(0.4, 0.4, 0.24), cf * CFrame.new(0, 0, 0.55), CREAM)
		part(model, "Wick", Vector3.new(0.12, 0.12, 0.4), cf * CFrame.new(0, 0, 1.15), INK)
	end
	return model
end

-- the one of ITEMS, upright, its middle at `cf`
local function large(look: Look, cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Ticket"
	model.PrimaryPart = part(model, "Middle", Vector3.one * 0.1, cf, PINK)
	for _, piece in TicketModels.List[look.picture]() do
		local size, at, color = piece[1], piece[2], piece[3]
		part(model, "Voxels", Vector3.new(size[1], size[2], size[3]) * look.big, cf * CFrame.new(Vector3.new(at[1], at[2] - look.middle, at[3]) * look.big),
			Color3.fromRGB(color[1], color[2], color[3]), if piece[4] == "Neon" then Enum.Material.Neon else nil)
	end
	return model
end

-- the middle of the deck's top, at rest
local function top(stand: Instance): CFrame
	return (stand:GetAttribute("Origin") :: CFrame) * CFrame.new(0, PlayStandModels.Top, 0)
end

-- how the deck has moved by now: up and down, rocking a little, and giving when something lands on it
local function bob(stack: Stack, now: number): CFrame
	if Anim.reduced() then
		return CFrame.identity
	end
	local phase = stack.look.slot.X
	local since = now - stack.popped - 0.3
	local dip = if since > 0 and since < 0.9 then -DIP * math.exp(-5 * since) * math.sin(since * 12) else 0
	return CFrame.new(0, math.sin(now * 1.9 + phase) * BOB + dip, 0)
		* CFrame.Angles(math.rad(math.sin(now * 1.3 + phase) * TILT * 0.5), 0, math.rad(math.sin(now * 1.05 + phase) * TILT))
end

-- the big one turning over the pile
local function floating(at: CFrame, now: number): CFrame
	if Anim.reduced() then
		now = 0
	end
	return at * CFrame.new(0, FLOAT + math.sin(now * 2) * 0.1, 0) * CFrame.Angles(0, math.pi + 0.3 + math.sin(now) * 0.35, 0)
end

-- Everything that rides on the deck, with its place on it. The deck's own parts are read as the server
-- set them, before they first move here, and only once.
local decks: { [BasePart]: CFrame } = {}
local function board(stack: Stack)
	table.clear(stack.parts)
	table.clear(stack.rest)
	local stand = stack.stand
	if not stand then
		return
	end
	local back = top(stand):Inverse()
	local deck = stand:FindFirstChild("Deck")
	for _, d in if deck then deck:GetDescendants() else {} do
		if d:IsA("BasePart") then
			decks[d] = decks[d] or back * d.CFrame
			table.insert(stack.parts, d)
			table.insert(stack.rest, decks[d])
		end
	end
	stack.top = math.huge
	for i, model in stack.items do
		local own = spot(stack.id, CFrame.identity, i)
		local pivot = model:GetPivot():Inverse()
		if i == stack.shown then
			stack.top = #stack.parts + 1 -- from here on it is the newest, which drops onto the pile
		end
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				table.insert(stack.parts, d)
				table.insert(stack.rest, own * (pivot * d.CFrame))
			end
		end
	end
end

local function place(stack: Stack, now: number)
	local stand = stack.stand
	if not stand then
		return
	end
	local at = top(stand) * bob(stack, now)
	local since = now - stack.popped
	local above = if since < 0.35 and not Anim.reduced() then (1 - since / 0.35) ^ 2 * 2 else 0
	local frames = table.create(#stack.parts)
	for i, rest in stack.rest do
		frames[i] = if above > 0 and i >= stack.top then at * CFrame.new(0, above, 0) * rest else at * rest
	end
	Workspace:BulkMoveTo(stack.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if stack.big then
		stack.big:PivotTo(floating(at, now))
	end
end

local function clear(stack: Stack)
	for _, model in stack.items do
		model:Destroy()
	end
	table.clear(stack.items)
	stack.shown = 0
	if stack.big then
		stack.big:Destroy()
		stack.big = nil
	end
end

local function pile(stack: Stack)
	local now = find(stack.id)
	if now ~= stack.stand then
		clear(stack)
		stack.stand = now
	end
	local stand = stack.stand
	if not stand then
		return
	end
	local at = top(stand)
	local want = math.min(stack.count, MOST)
	for i = stack.shown + 1, want do
		local model = small(stack.id, spot(stack.id, at, i), i)
		model.Parent = stand
		stack.items[i] = model
		stack.popped = os.clock()
	end
	for i = stack.shown, want + 1, -1 do
		stack.items[i]:Destroy()
		stack.items[i] = nil
	end
	stack.shown = want
	for i, model in stack.items do
		if stack.id == "tickets" then
			face(model, i == want or i % PER_STACK == 0)
		end
	end
	if want > 0 and not stack.big and not stack.away then
		local big = large(stack.look, floating(at, os.clock()))
		big.Parent = stand
		stack.big = big
	elseif want == 0 and stack.big then
		stack.big:Destroy()
		stack.big = nil
	end
	board(stack)
	place(stack, os.clock())
end

local function draw()
	for _, stack in stacks do
		pile(stack)
	end
end

function PlayStand.setState(state: any)
	for id, stack in stacks do
		stack.count = state[id] or 0
	end
	draw()
end

-- Hands over the big one and says where it is: the caller moves it and destroys it. The stand is without
-- one until `back`. Nil when there is no stand.
function PlayStand.take(id: string): (Model?, CFrame?)
	local stack = stacks[id]
	if not stack.stand then
		return nil, nil
	end
	local now = os.clock()
	local from = floating(top(stack.stand) * bob(stack, now), now)
	local model = stack.big or large(stack.look, from)
	stack.big, stack.away = nil, true
	model.Parent = Workspace
	return model, from
end

-- a new one pops up, if there are any left
function PlayStand.back(id: string)
	stacks[id].away = false
	pile(stacks[id])
end

-- one of them paid for a play: it flies from the stand into the machine
function PlayStand.feed(id: string)
	local stack = stacks[id]
	local stand = stack.stand
	local machine = stand and stand.Parent and stand.Parent:FindFirstChild(PlayStands.get(id).machine)
	local front = machine and machine:GetAttribute("Origin") :: CFrame?
	local model, from = nil, nil
	if front then
		model, from = PlayStand.take(id)
	end
	if not model or not from or not front then
		return
	end
	local slot = front * CFrame.new(stack.look.slot + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, math.pi / 2, 0)
	table.insert(flying, { id = id, model = model, look = stack.look, from = from, to = slot, front = front, age = if Anim.reduced() then FLIGHT + SINK else 0, landed = false })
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
			part(lights, `Bulb{i}`, Vector3.new(0.3, 0.22, 0.22), one.front * CFrame.new((i - (BULBS + 1) / 2) * one.look.wide / BULBS, one.look.bulbs[1], one.look.bulbs[2]), UNLIT)
		end
		lights.Parent = Workspace
		one.lights = lights
	end
	local bar = (lights :: Model):FindFirstChild("Bar") :: Part
	local full = math.clamp(since / 0.35, 0.02, 1)
	bar.Size = Vector3.new(one.look.wide * full, 0.34, 0.12)
	bar.CFrame = one.front * CFrame.new(one.look.wide / 2 * (1 - full), one.look.bar[1], one.look.bar[2])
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
				PlayStand.back(one.id)
				Fx.play("coin_total", 1.6)
				Fx.burst((one.front * CFrame.new(one.look.slot)).Position, GOLD, 24)
			end
			light(one, down - SINK)
		else
			if one.lights then
				one.lights:Destroy()
			end
			table.remove(flying, i)
		end
	end
	local light = Pace.light()
	local camera = Workspace.CurrentCamera.CFrame
	local now = os.clock()
	for _, stack in stacks do
		local stand = stack.stand
		if not stand then
			continue
		end
		local off = top(stand).Position - camera.Position
		local far = off.Magnitude
		if far > (if light then LIGHT_NEAR else NEAR) or off:Dot(camera.LookVector) < -4 then
			continue
		end
		if now - stack.moved < (if light then LIGHT_TICK elseif far > FAST then SLOW else 0) then
			continue
		end
		stack.moved = now
		place(stack, now)
	end
end

-- the deck's parts come and go with its look and with streaming
local function watch()
	for _, stack in stacks do
		if stack.items[1] and not stack.items[1].Parent then
			clear(stack)
			pile(stack)
		end
		local deck = stack.stand and stack.stand:FindFirstChild("Deck")
		local count = 0
		for _, d in if deck then deck:GetDescendants() else {} do
			count += if d:IsA("BasePart") then 1 else 0
			if d:IsA("BasePart") and not decks[d] then
				count = -math.huge
			end
		end
		if count ~= stack.riding then
			stack.riding = math.max(count, 0)
			board(stack)
		end
	end
	for part in decks do
		if not part:IsDescendantOf(Workspace) then
			decks[part] = nil
		end
	end
end

function PlayStand.init()
	CollectionService:GetInstanceAddedSignal(PlayStands.Tag):Connect(draw)
	CollectionService:GetInstanceRemovedSignal(PlayStands.Tag):Connect(draw)
	local since = 0
	RunService.RenderStepped:Connect(FrameCost.wrap("playstand", function(dt: number)
		step(dt)
		since += dt
		if since >= 0.5 then
			since = 0
			watch()
		end
	end))
end

-- for the tests
function PlayStand.shown(id: string): number
	return stacks[id].shown
end
function PlayStand.inFlight(): number
	return #flying
end

return PlayStand
