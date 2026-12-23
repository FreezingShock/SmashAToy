-- The stack of claw tickets on the player's own stand (server/TicketStand), one voxel stub for each
-- ticket up to MOST, and the stub that flies into the claw machine when a ticket pays for a play.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Machine = require(script.Parent.Machine)

local TicketStand = {}

local TAG = "TicketStand"
local MOST = 30 -- stubs shown, however many there are
local PER_STACK = 10
local FLIGHT = 0.6 -- seconds
local PINK, DEEP = Color3.fromRGB(255, 92, 190), Color3.fromRGB(196, 40, 150)

local count = 0
local shown = 0
local stubs: { Part } = {}
local stand: Model? = nil
local flying: { { part: Part, from: CFrame, to: Vector3, age: number } } = {}
local popped = 0 -- when the newest stub arrived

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
	return at * CFrame.new((stack - 1) * 1.15, 0.09 + level * 0.18, 0) * CFrame.Angles(0, turn, 0)
end

local function stub(cf: CFrame, i: number): Part
	local part = Instance.new("Part")
	part.Name = "Stub"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Size = Vector3.new(1, 0.16, 1.7)
	part.Color = if i % 2 == 0 then PINK else DEEP
	part.Material = Enum.Material.SmoothPlastic
	part.CastShadow = false
	part.CFrame = cf
	return part
end

local function clear()
	for _, part in stubs do
		part:Destroy()
	end
	table.clear(stubs)
	shown = 0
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
		local part = stub(spot(at, i), i)
		part.Parent = stand
		stubs[i] = part
		popped = os.clock()
	end
	for i = shown, want + 1, -1 do
		stubs[i]:Destroy()
		stubs[i] = nil
	end
	shown = want
	-- the wall can move
	for i, part in stubs do
		part.CFrame = spot(at, i)
	end
end

function TicketStand.setState(state: any)
	count = state.tickets or 0
	draw()
end

-- a ticket paid for a play: one stub leaves the stack and goes into the machine
function TicketStand.feed()
	local from = stand and (stand:GetAttribute("At") :: CFrame)
	local machine = Machine.find(nil)
	if not from or not machine then
		return
	end
	local box = machine:GetBoundingBox()
	local part = stub(spot(from, math.min(count, MOST - 1) + 1), 1)
	part.Parent = Workspace
	table.insert(flying, { part = part, from = part.CFrame, to = box.Position, age = if Anim.reduced() then FLIGHT else 0 })
	Fx.play("coin_tick", 1.2)
end

local function step(dt: number)
	for i = #flying, 1, -1 do
		local one = flying[i]
		one.age += dt
		local t = math.clamp(one.age / FLIGHT, 0, 1)
		if t >= 1 then
			one.part:Destroy()
			table.remove(flying, i)
			Fx.play("coin_total", 1.6)
		else
			local along = t * t * (3 - 2 * t)
			local place = one.from.Position:Lerp(one.to, along) + Vector3.new(0, math.sin(t * math.pi) * 3, 0)
			one.part.CFrame = CFrame.new(place) * one.from.Rotation * CFrame.Angles(t * 7, t * 4, 0)
		end
	end
	-- the newest stub drops onto the stack
	local top = stubs[shown]
	local since = os.clock() - popped
	if top and stand and since < 0.35 and not Anim.reduced() then
		top.CFrame = spot(stand:GetAttribute("At") :: CFrame, shown) * CFrame.new(0, (1 - since / 0.35) ^ 2 * 2, 0)
	elseif top and stand and since < 0.6 then
		top.CFrame = spot(stand:GetAttribute("At") :: CFrame, shown)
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

return TicketStand
