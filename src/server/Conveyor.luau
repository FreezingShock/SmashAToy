-- The queue belt in each room: the toys waiting to be smashed stand on it, the front one drops into
-- the hatch at the back end, and the pad brings it up. Sizes come from MapLayout.queueBelt, measured
-- from the middle of the smash pad, so the whole thing moves with the pad when a room grows.
--
--   Conveyor.build(model, bayCFrame, accent)   once per room
--   Conveyor.show(plot, records, toys)         stands the waiting toys on the belt
--   Conveyor.drop(plot, record)                sends that waiting toy down the hatch
--   Conveyor.move(plot, delta)                 follows the pad; call show again afterwards
--   Conveyor.clear(plot)                       empties the belt when the room is freed
--
-- A queued toy is never moved by the server after it is built: it carries an `At` attribute (where
-- its floor centre belongs) and client/BeltQueue walks it there, so the belt glides on every screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Fonts = require(Shared.Fonts)
local Layout = require(Shared.MapLayout)
local Traits = require(Shared.Traits)
local Build = require(script.Parent.Build)
local ToyView = require(script.Parent.ToyView)

local Conveyor = {}

local DARK = Color3.fromRGB(34, 36, 52)
local RUBBER = Color3.fromRGB(26, 27, 36)
local STEEL = Color3.fromRGB(154, 167, 184)
local YELLOW = Color3.fromRGB(255, 196, 61)
local BLACK = Color3.fromRGB(8, 8, 12)

local SPEC = Layout.queueBelt
local DECK = SPEC.top -- the height toys ride at

type Room = {
	model: Model,
	frame: CFrame, -- floor, level with the pad's middle, on the belt's centre line
	queue: Folder,
	falling: Folder,
	count: TextLabel,
	board: BillboardGui,
	shown: { [any]: any }, -- stash record -> its ToyView
}

local rooms: { [Model]: Room } = {}

local function build(model: Model, frame: CFrame, accent: Color3)
	local width, hatch, back, front = SPEC.width, SPEC.hatch, SPEC.back, SPEC.front
	local function part(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, extra: { [string]: any }?): Part
		local props: { [string]: any } = { Name = name, Size = size, CFrame = frame * CFrame.new(x, y, z), Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(model, props)
	end
	local function decor(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
		return part(name, size, x, y, z, color, {
			Material = material or Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
	end
	local Neon, Metal = Enum.Material.Neon, Enum.Material.Metal

	-- the belt: rubber deck on a dark frame, a glowing rail each side, rollers at both ends and legs
	local start = back + hatch -- where the deck meets the hatch
	local length, middle = front - start, (front + start) / 2
	part("BeltFrame", Vector3.new(width - 0.6, 0.5, length), 0, DECK - 0.45, middle, DARK)
	part("BeltDeck", Vector3.new(width - 0.8, 0.2, length), 0, DECK - 0.1, middle, RUBBER)
	for _, s in { -1, 1 } do
		part("BeltSide", Vector3.new(0.4, 0.55, length), s * (width / 2 - 0.2), DECK - 0.1, middle, STEEL, { Material = Metal })
		decor("BeltRail", Vector3.new(0.18, 0.14, length), s * (width / 2 - 0.2), DECK + 0.24, middle, accent, Neon)
		for z = start + 1.5, front - 1, (length - 3) / 4 do
			part("BeltLeg", Vector3.new(0.5, DECK - 0.6, 0.5), s * (width / 2 - 0.7), (DECK - 0.6) / 2, z, DARK)
		end
	end
	for _, z in { start + 0.2, front } do
		local roller = decor("Roller", Vector3.new(width - 0.7, DECK - 0.3, DECK - 0.3), 0, DECK - 0.5, z, STEEL, Metal)
		roller.Shape = Enum.PartType.Cylinder
	end

	-- the hatch: a hazard-striped mouth in the floor, open flaps, and a hood with the way it leads
	local at, half = back + hatch / 2, hatch / 2
	decor("HatchHole", Vector3.new(width - 0.2, 0.06, hatch - 0.8), 0, 0.09, at, BLACK)
	-- a glowing lip round the mouth, so the middle reads as a dark drop
	for _, s in { -1, 1 } do
		decor("HatchLip", Vector3.new(0.18, 0.1, hatch - 0.72), s * (width / 2 - 0.2), 0.14, at, accent, Neon)
		decor("HatchLip", Vector3.new(width - 0.58, 0.1, 0.18), 0, 0.14, at + s * (half - 0.45), accent, Neon)
	end
	local stripes = 6
	for i = 0, stripes - 1 do
		local color = if i % 2 == 0 then YELLOW else DARK
		local x = -(width + 1) / 2 + (width + 1) / stripes * (i + 0.5)
		decor("Hazard", Vector3.new((width + 1) / stripes, 0.14, 0.5), x, 0.14, back + 0.15, color)
		local z = back + hatch / stripes * (i + 0.5)
		for _, s in { -1, 1 } do
			decor("Hazard", Vector3.new(0.5, 0.14, hatch / stripes), s * (width / 2 + 0.25), 0.14, z, color)
		end
	end
	for _, s in { -1, 1 } do
		local flap = decor("Flap", Vector3.new(0.25, 2.4, hatch - 0.8), s * (width / 2 + 0.55), 1.2, at, STEEL, Metal)
		flap.CFrame *= CFrame.Angles(0, 0, -s * math.rad(18))
		part("HoodPost", Vector3.new(0.5, 8, 0.5), s * (width / 2 + 0.3), 4, back + 0.3, DARK)
		decor("PostGlow", Vector3.new(0.14, 6, 0.14), s * (width / 2 + 0.3), 4, back + 0.62, accent, Neon)
	end
	decor("Hood", Vector3.new(width + 1.4, 0.5, half + 1), 0, 8.2, back + half / 2 + 0.3, DARK)
	decor("HoodGlow", Vector3.new(width + 1.4, 0.18, 0.18), 0, 7.95, back + half + 0.8, accent, Neon)
	-- the sign faces the toys coming down the belt
	local sign = decor("HatchSign", Vector3.new(width + 0.6, 1.6, 0.3), 0, 9.3, back + 0.4, DARK)
	Build.label(sign, "TO SMASH PAD", YELLOW)

	-- how many more are waiting than the belt can hold
	local anchor = decor("WaitingPoint", Vector3.new(0.2, 0.2, 0.2), 0, 7, front, DARK)
	anchor.Transparency = 1
	local board = Instance.new("BillboardGui")
	board.Name = "Waiting"
	board.Size = UDim2.fromScale(7, 2.2)
	board.MaxDistance = 90
	board.LightInfluence = 0
	board.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = DARK
	label.BackgroundTransparency = 0.15
	label.FontFace = Fonts.name
	label.TextScaled = true
	label.TextColor3 = YELLOW
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = accent
	stroke.Thickness = 2
	stroke.Parent = label
	label.Parent = board
	board.Parent = anchor
	return board, label
end

function Conveyor.build(model: Model, bayCFrame: CFrame, accent: Color3)
	local belt = Instance.new("Model")
	belt.Name = "Conveyor"
	belt.Parent = model
	local frame = bayCFrame * CFrame.new(SPEC.x, 0, 0)
	local board, label = build(belt, frame, accent)
	local queue = Instance.new("Folder")
	queue.Name = "Queue"
	queue.Parent = belt
	local falling = Instance.new("Folder")
	falling.Name = "Falling"
	falling.Parent = belt
	belt:SetAttribute("Frame", frame) -- the client lays the moving slats along it
	rooms[model] = { model = belt, frame = frame, queue = queue, falling = falling, count = label, board = board, shown = {} }
end

-- the floor centre of the toy in place `i`, 1 being next into the hatch
local function slot(room: Room, i: number): Vector3
	return (room.frame * CFrame.new(0, DECK, SPEC.first + (i - 1) * SPEC.spacing)).Position
end

local function stand(room: Room, toy: any, record: any, i: number): any
	local size = Traits.size(record.size)
	local scale = Traits.scale(toy.grid, Config.Conveyor.ToySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3]),
		if size then size.shelf else 1, Config.Conveyor.ToyMax, Config.Conveyor.ToyMax)
	-- toys face -Z in their data: turn them to look across the belt at the pad
	local where = CFrame.new(slot(room, i)) * room.frame.Rotation * CFrame.Angles(0, -math.pi / 2, 0)
	local view = ToyView.new(room.queue, toy, where, scale, false, { trait = record.trait, size = record.size })
	view.folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	view.folder:SetAttribute("Born", where.Position)
	view.folder:SetAttribute("At", where.Position)
	return view
end

function Conveyor.show(plot: { model: Model }, records: { any }, toys: { [string]: any })
	local room = rooms[plot.model]
	if not room then
		return
	end
	local wanted, place, waiting = {}, 0, 0
	for _, record in records do
		local toy = toys[record.id]
		if toy then -- a toy this build lacks keeps its place in the save, unseen
			if place >= SPEC.shown then
				waiting += 1
			else
				place += 1
				wanted[record] = true
				local view = room.shown[record]
				if view then
					view.folder:SetAttribute("At", slot(room, place))
				else
					room.shown[record] = stand(room, toy, record, place)
				end
			end
		end
	end
	for record, view in room.shown do
		if not wanted[record] then
			view:destroy()
			room.shown[record] = nil
		end
	end
	room.board.Enabled = waiting > 0
	room.count.Text = `+{waiting} WAITING`
end

function Conveyor.drop(plot: { model: Model }, record: any)
	local room = rooms[plot.model]
	local view = room and room.shown[record]
	if not room or not view then
		return
	end
	room.shown[record] = nil
	view.folder.Parent = room.falling
	view.folder:SetAttribute("Since", Workspace:GetServerTimeNow())
	view.folder:SetAttribute("At", (room.frame * CFrame.new(0, DECK, SPEC.back + SPEC.hatch / 2)).Position)
	task.delay(Config.Conveyor.Drop + 0.2, view.destroy, view)
end

function Conveyor.clear(plot: { model: Model })
	local room = rooms[plot.model]
	if not room then
		return
	end
	room.queue:ClearAllChildren()
	room.falling:ClearAllChildren()
	table.clear(room.shown)
	room.board.Enabled = false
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
