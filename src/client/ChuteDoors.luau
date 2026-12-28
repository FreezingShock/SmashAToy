-- The rows of doors in a Worker Chute's tower, for whoever rides (ChuteGame) and for the others who watch
-- (Shows/Chute). `g` holds the machine's `origin`, the `folder` they are built in, and the `row` that hangs now.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorkerRoll = require(Shared:WaitForChild("WorkerRoll"))

local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local WorkerCard = require(script.Parent.WorkerCard)

local C = Theme.Colors
local K = Config.Chute
local HANG = 0.62 -- how far a door's card hangs under it

local ChuteDoors = {}

function ChuteDoors.rowY(floor: number): number
	return K.Top - (floor - 1) * K.Step
end

function ChuteDoors.across(share: number): number
	return (share * 2 - 1) * K.Half
end

local function box(g: any, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Material = name, size, color, material
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = g.folder
	return part
end

-- A slab as wide as the door is likely, a lit edge, and a card hanging under it with its picture.
local function makeDoor(g: any, door: any): any
	local info = WorkerRoll.DoorInfo[door.id]
	local color = WorkerCard.rgb(info.color)
	local wide = math.max(0.12, (door.to - door.from) * K.Half * 2 - 0.08)
	local out = { id = door.id, x = ChuteDoors.across((door.from + door.to) / 2), wide = wide, color = color, open = 0, parts = {} }
	local function add(name: string, size: Vector3, offset: CFrame, tint: Color3, material: Enum.Material): Part
		local part = box(g, name, size, tint, material)
		table.insert(out.parts, { part = part, offset = offset, color = tint })
		return part
	end
	add("Door", Vector3.new(wide, 0.2, 2.1), CFrame.new(0, -0.1, 0), color:Lerp(C.window, 0.25), Enum.Material.SmoothPlastic)
	add("DoorEdge", Vector3.new(wide, 0.1, 0.12), CFrame.new(0, -0.06, 1.08), color, Enum.Material.Neon)
	local card = add("DoorCard", Vector3.new(wide, HANG, 0.1), CFrame.new(0, -0.14 - HANG / 2, 1.04), color:Lerp(C.window, 0.62), Enum.Material.SmoothPlastic)
	if wide > 0.4 then
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back -- the front of the machine
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud, gui.LightInfluence = 80, 0
		gui.Parent = card
		local size = math.floor(math.min(HANG, wide) * 80 * 0.92)
		local icon = Icons.new(info.icon, size, gui)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	end
	return out
end

-- `slide` shifts the whole row, and what leaves on one side comes in on the other
function ChuteDoors.door(g: any, door: any, y: number, slide: number)
	local x = (door.x + slide + K.Half) % (K.Half * 2) - K.Half
	-- the hinge is at the back, so an open door hangs out of the way
	local hinge = CFrame.new(x, y, -1.05) * CFrame.Angles(math.rad(-96) * door.open, 0, 0) * CFrame.new(0, 0, 1.05)
	for _, piece in door.parts do
		piece.part.CFrame = g.origin * hinge * piece.offset
	end
end

function ChuteDoors.clear(row: any)
	for _, door in row.doors do
		for _, piece in door.parts do
			piece.part:Destroy()
		end
	end
end

function ChuteDoors.set(g: any, number: number, floor: any)
	if g.row then
		ChuteDoors.clear(g.row)
	end
	local row = { number = number, y = ChuteDoors.rowY(number), doors = {}, landed = nil :: any }
	for _, door in floor.doors do
		local made = makeDoor(g, door)
		table.insert(row.doors, made)
		if floor.x >= door.from and floor.x <= door.to and not row.landed then
			row.landed = made
		end
	end
	row.landed = row.landed or row.doors[#row.doors]
	g.row = row
end

function ChuteDoors.place(g: any, slide: number)
	for _, door in g.row.doors do
		ChuteDoors.door(g, door, g.row.y, slide)
	end
end

return ChuteDoors
