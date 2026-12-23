-- The ceiling line in each room: the toys waiting to be smashed hang from it in claws, and its arm
-- drops the first one on the pad. The rail comes from the claw machine and passes over a hatch in the
-- floor, which opens and lifts each new toy out for a claw to take. Sizes come from MapLayout.queueLine and shared/QueueLine, measured
-- from the middle of the smash pad, so the whole thing moves with the pad when a room grows.
--
--   Conveyor.build(model, bayCFrame, accent)   once per room
--   Conveyor.show(plot, records, toys)         hangs the waiting toys on the line
--   Conveyor.onPick(plot, picked)              picked(player, record): somebody chose the next toy
--   Conveyor.entry(plot)                       the hatch, where a new toy joins: its floor and facing
--   Conveyor.scale(toy, size)                  studs per voxel of a toy while it waits
--   Conveyor.move(plot, delta)                 follows the pad; call show again afterwards
--   Conveyor.clear(plot)                       empties the line when the room is freed
--
-- A waiting toy is never moved by the server after it is built: it carries its `Place` (1 is next)
-- and client/BeltQueue takes it there, claw and all, so the line glides on every screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.MapLayout)
local QueueLine = require(Shared.QueueLine)
local Traits = require(Shared.Traits)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)
local ToyView = require(script.Parent.ToyView)

local Conveyor = {}

local DARK = Color3.fromRGB(34, 36, 52)
local MID = Color3.fromRGB(58, 62, 92)
local RUBBER = Color3.fromRGB(26, 27, 36)
local STEEL = Color3.fromRGB(154, 167, 184)
local YELLOW = Color3.fromRGB(255, 196, 61)

local EMPTY = "WIN A TOY" -- on the sign's plate while nothing waits

local SPEC = Layout.queueLine
local Neon, Metal = Enum.Material.Neon, Enum.Material.Metal

type Room = {
	model: Model,
	frame: CFrame, -- the middle of the pad, on the floor
	queue: Folder,
	count: TextLabel,
	prompts: { ProximityPrompt }, -- by place; none for the first
	shown: { [any]: any }, -- stash record -> its ToyView
	order: { any }, -- the records shown, by place
	ready: boolean, -- it has been filled once: toys that come later arrive by the hatch
}

local rooms: { [Model]: Room } = {}

local function build(model: Model, frame: CFrame, accent: Color3): (TextLabel, { ProximityPrompt })
	local function part(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
		return Build.part(model, { Name = name, Size = size, CFrame = frame * at, Color = color, Material = material or Enum.Material.SmoothPlastic,
			CanCollide = solid == true, CanQuery = solid == true, CastShadow = solid == true })
	end
	local rail = SPEC.rail

	-- the rail: a beam with a steel track under it and a neon line down each side
	local function run(name: string, piece: any, side: number, y: number, wide: number, tall: number, color: Color3, material: Enum.Material?)
		local x0, z0, ax, az = QueueLine.at(piece.from)
		local x1, z1, bx, bz = QueueLine.at(piece.to)
		local a = Vector3.new(x0 - az * side, y, z0 + ax * side)
		local b = Vector3.new(x1 - bz * side, y, z1 + bx * side)
		-- pieces of a bend run on a little, so no gap opens on its outside
		local extra = if piece.bend then (math.abs(side) + wide / 2) * 0.13 else 0
		part(name, Vector3.new(wide, tall, (b - a).Magnitude + extra), CFrame.lookAt((a + b) / 2, b), color, material)
	end
	for _, piece in QueueLine.pieces() do
		run("Rail", piece, 0, rail, 1.5, 0.7, MID, Metal)
		run("RailTrack", piece, 0, rail - 0.45, 0.9, 0.2, STEEL, Metal)
		for _, s in { -1, 1 } do
			run("RailGlow", piece, s * 0.85, rail, 0.2, 0.3, accent, Neon)
		end
	end
	-- hangers up to the ceiling
	local gaps = math.floor(QueueLine.Length / 6.5)
	for i = 0, gaps do
		local x, z, dx, dz = QueueLine.at(1 + (QueueLine.Length - 2) * i / gaps)
		local along = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + dx, 0, z + dz))
		part("Hanger", Vector3.new(0.5, 2.1, 0.5), along + Vector3.new(0, rail + 1.7, 0), DARK)
		part("HangerPlate", Vector3.new(1.9, 0.3, 1.1), along + Vector3.new(0, rail + 0.5, 0), YELLOW)
	end

	-- the box the rail starts from, over the claw machine's front
	local start = SPEC.path[1]
	local box = CFrame.new(start[1] - 1.9, rail - 0.3, start[2])
	part("RailBox", Vector3.new(3.8, 3.8, 5), box, DARK)
	part("RailMouth", Vector3.new(0.1, 2.6, 3.6), box * CFrame.new(1.95, 0, 0), RUBBER)
	for _, s in { -1, 1 } do
		part("RailBoxGlow", Vector3.new(4, 0.2, 5.2), box * CFrame.new(0, s * 2, 0), accent, Neon)
		part("RailBoxRod", Vector3.new(0.5, 1, 0.5), box * CFrame.new(0, 2.5, s * 1.8), DARK)
	end

	-- the hub the arm slides out of, over the first place
	local hub = CFrame.new(QueueLine.Hub) * CFrame.Angles(0, 0, math.pi / 2)
	for _, disc in { { 0.9, 1, 3.4, YELLOW }, { 1.5, 0.2, 2.4, accent } } do
		local p = part("Hub", Vector3.new(disc[2], disc[3], disc[3]), hub + Vector3.new(0, disc[1], 0), disc[4], if disc[1] > 1 then Neon else Metal)
		p.Shape = Enum.PartType.Cylinder
	end
	-- names the first place, for whoever stands on the pad
	PixelSign.new(model, { name = "NextSign", at = frame * CFrame.new(SPEC.x + 1.95, rail + 0.9, SPEC.first) * CFrame.Angles(0, math.pi / 2, 0), size = Vector3.new(3.4, 1.2, 0.2),
		title = "NEXT", color = YELLOW, rim = accent, step = 0.1 })

	-- the hatch: a striped rim round a dark shaft, two doors over it and the lift that brings toys up.
	-- Its doors and lift are moved by the client.
	local dock, size, top = CFrame.new(SPEC.dockX, 0, SPEC.dockZ), SPEC.dockSize, SPEC.dockTop
	local rim, half = 0.7, size / 2
	local inner = size - rim * 2
	part("Shaft", Vector3.new(inner, 0.06, inner), dock * CFrame.new(0, 0.1, 0), RUBBER)
	for _, s in { -1, 1 } do
		local at = s * (half - rim / 2)
		part("HatchRim", Vector3.new(size, top - 0.3, rim), dock * CFrame.new(0, (top - 0.3) / 2, at), DARK, nil, true)
		part("HatchRim", Vector3.new(rim, top - 0.3, inner), dock * CFrame.new(at, (top - 0.3) / 2, 0), DARK, nil, true)
		local stripes = 8
		for i = 0, stripes - 1 do
			local along = (i + 0.5) * size / stripes - half
			local color = if (i + (s + 1) // 2) % 2 == 0 then YELLOW else DARK
			part("HatchStripe", Vector3.new(size / stripes, 0.2, rim), dock * CFrame.new(along, top - 0.2, at), color)
		end
		for i = 0, stripes - 3 do
			local along = (i + 0.5) * inner / (stripes - 2) - inner / 2
			local color = if (i + (s + 1) // 2) % 2 == 0 then DARK else YELLOW
			part("HatchStripe", Vector3.new(rim, 0.2, inner / (stripes - 2)), dock * CFrame.new(at, top - 0.2, along), color)
		end
		part("HatchLine", Vector3.new(size + 0.24, 0.16, 0.12), dock * CFrame.new(0, 0.55, s * (half + 0.06)), accent, Neon)
		part("HatchLine", Vector3.new(0.12, 0.16, size), dock * CFrame.new(s * (half + 0.06), 0.55, 0), accent, Neon)

		-- a door: a steel plate with a neon stripe and a claw-red handle, hinged on its outer side
		local door = Build.model(model, "HatchDoor")
		door.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		door:SetAttribute("Side", s)
		local hinge = Vector3.new(s * inner / 2, top - 0.2, 0)
		local wide = inner / 2 - 0.09
		local function leaf(name: string, dims: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material): Part
			local p = part(name, dims, dock * CFrame.new(hinge + Vector3.new(-s * x, y, z)), color, material)
			p.Parent = door
			return p
		end
		door.PrimaryPart = leaf("Hinge", Vector3.new(0.12, 0.12, inner - 0.3), 0.08, -0.16, 0, DARK, Metal)
		leaf("Leaf", Vector3.new(wide, 0.2, inner - 0.1), wide / 2 + 0.04, 0.02, 0, STEEL, Metal)
		leaf("LeafGlow", Vector3.new(0.16, 0.06, inner - 0.7), wide - 0.35, 0.12, 0, accent, Neon)
		leaf("LeafHandle", Vector3.new(0.35, 0.24, 1.5), wide - 0.9, 0.2, 0, Color3.fromRGB(255, 77, 94), Enum.Material.SmoothPlastic)
		door:SetAttribute("Hinge", dock * CFrame.new(hinge + Vector3.new(-s * 0.08, -0.16, 0))) -- its pivot, shut
	end
	part("HatchLift", Vector3.new(inner - 0.5, 0.2, inner - 0.5), dock * CFrame.new(0, 0.3, 0), YELLOW, Enum.Material.DiamondPlate)
	-- how many more wait than the line can hold, on a screen turned to the room's middle. It stands on the
	-- workers' side of the hatch: on the other side it covers the Toy Cannon and its board (tests/map).
	local screen = dock * CFrame.new(size / 2 + 7.2, 0, -size / 2 - 1.7) * CFrame.Angles(0, math.rad(36), 0)
	part("ScreenPost", Vector3.new(0.5, 4.6, 0.5), screen * CFrame.new(0, 2.3, 0), DARK, nil, true)
	local count = PixelSign.new(model, { name = "Screen", at = frame * screen * CFrame.new(0, 6.2, 0), size = Vector3.new(6.4, 3.2, 0.5),
		title = "TOY LINE", rim = accent, plate = YELLOW, back = "panel" }).says :: TextLabel
	count.Text = EMPTY

	-- a spot on the floor beside each waiting toy but the first: stand there to send it next
	local prompts = {}
	for place = 2, SPEC.shown do
		local at = CFrame.new(SPEC.x - 2.9, 0, QueueLine.pose(place).Z)
		for _, disc in { { 2.8, 0.1, YELLOW, Neon }, { 2.3, 0.12, DARK, Enum.Material.SmoothPlastic } } do
			local p = part("PickSpot", Vector3.new(0.04, disc[1], disc[1]), at * CFrame.new(0, disc[2], 0) * CFrame.Angles(0, 0, math.pi / 2), disc[3] :: any, disc[4] :: any)
			p.Shape = Enum.PartType.Cylinder
		end
		local point = part("PickPoint", Vector3.one * 0.2, at * CFrame.new(0, 3, 0), DARK)
		point.Transparency = 1
		local prompt = Build.prompt(point, "NextToy", "Send next", "", "nextToy")
		prompt.MaxActivationDistance = 3.6
		prompt.Enabled = false
		prompts[place] = prompt
	end
	return count, prompts
end

function Conveyor.build(model: Model, bayCFrame: CFrame, accent: Color3)
	local line = Instance.new("Model")
	line.Name = "Conveyor"
	line.Parent = model
	local count, prompts = build(line, bayCFrame, accent)
	local queue = Instance.new("Folder")
	queue.Name = "Queue"
	queue.Parent = line
	line:SetAttribute("Frame", bayCFrame) -- the client hangs the claws and the arm from it
	rooms[model] = { model = line, frame = bayCFrame, queue = queue, count = count, prompts = prompts, shown = {}, order = {}, ready = false }
end

function Conveyor.onPick(plot: { model: Model }, picked: (Player, any) -> ())
	local room = rooms[plot.model]
	for place, prompt in room.prompts do
		prompt.Triggered:Connect(function(player)
			local record = room.order[place]
			if record then
				picked(player, record)
			end
		end)
	end
end

function Conveyor.entry(plot: { model: Model }): CFrame
	return rooms[plot.model].frame * QueueLine.pose(QueueLine.Dock)
end

function Conveyor.scale(toy: any, sizeId: string?): number
	local size = Traits.size(sizeId)
	return Traits.scale(toy.grid, Config.Conveyor.ToySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3]),
		if size then size.shelf else 1, Config.Conveyor.ToyMax, Config.Conveyor.ToyMax)
end

local function hang(room: Room, toy: any, record: any, place: number, enters: boolean): any
	local where, scale = room.frame * QueueLine.pose(place), Conveyor.scale(toy, record.size)
	local view = ToyView.new(room.queue, toy, where, scale, false, { trait = record.trait, size = record.size })
	view.folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- what screens move it by, and how they know its parts have streamed in
	view.folder.PrimaryPart = Build.part(view.folder, { Name = "Root", Size = Vector3.one * 0.1, CFrame = where, Transparency = 1, CanCollide = false, CanQuery = false })
	view.folder:SetAttribute("Stand", where) -- where its floor is on the server
	view.folder:SetAttribute("Tall", view.grid.gy * scale)
	view.folder:SetAttribute("Place", place)
	if enters then
		view.folder:SetAttribute("Enters", Workspace:GetServerTimeNow())
	end
	return view
end

function Conveyor.show(plot: { model: Model }, records: { any }, toys: { [string]: any })
	local room = rooms[plot.model]
	if not room then
		return
	end
	local order, waiting = {}, 0
	for _, record in records do
		if toys[record.id] then -- a toy this build lacks keeps its place in the save, unseen
			if #order >= SPEC.shown then
				waiting += 1
			else
				table.insert(order, record)
			end
		end
	end
	for record, view in room.shown do
		if not table.find(order, record) then
			view:destroy()
			room.shown[record] = nil
		end
	end
	for place, record in order do
		local view = room.shown[record]
		if view then
			if view.folder:GetAttribute("Place") ~= place then
				view.folder:SetAttribute("Place", place)
			end
		else
			-- the back of the line comes in by the hatch; one put in between just hangs there
			room.shown[record] = hang(room, toys[record.id], record, place, room.ready and place == #order)
		end
	end
	room.order, room.ready = order, true
	for place, prompt in room.prompts do
		local record = order[place]
		prompt.Enabled = record ~= nil
		if record then
			local toy = toys[record.id]
			prompt.ObjectText = Traits.title(toy.name, record.trait, record.size)
			prompt:SetAttribute("PromptRarity", toy.rarity)
		end
	end
	room.count.Text = if waiting > 0 then `+{waiting} WAITING` elseif #order > 0 then `{#order} WAITING` else EMPTY
end

function Conveyor.clear(plot: { model: Model })
	local room = rooms[plot.model]
	if not room then
		return
	end
	room.queue:ClearAllChildren()
	table.clear(room.shown)
	room.order, room.ready = {}, false
	for _, prompt in room.prompts do
		prompt.Enabled = false
	end
	room.count.Text = EMPTY
end

function Conveyor.move(plot: { model: Model }, delta: Vector3)
	local room = rooms[plot.model]
	if not room or delta.Magnitude == 0 then
		return
	end
	Conveyor.clear(plot)
	room.model:PivotTo(room.model:GetPivot() + delta)
	room.frame += delta
	room.model:SetAttribute("Frame", room.frame)
end

return Conveyor
