-- The moving slats and arrows on the conveyor loop (local parts, so they cost the server
-- nothing). They travel at the speed the belt carries you and turn with it at the corners.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local BeltPath = require(Shared:WaitForChild("BeltPath"))
local Ui = require(script.Parent.Ui)

local Belts = {}

local SLAT_SPACING, ARROW_SPACING = 4, 16 -- studs, rounded so the loop closes evenly
local NEAR = 220 -- farther items are left where they are, to spare phones

type Item = { start: number, parts: { BasePart }, offsets: { CFrame } }
local items: { Item } = {}

local function piece(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = size
	part.Parent = parent
	return part
end

function Belts.init()
	local width = Layout.beltLoop.width
	local folder = Instance.new("Folder")
	folder.Name = "BeltArrows"
	folder.Parent = Workspace

	local slats = math.floor(BeltPath.length / SLAT_SPACING)
	for i = 0, slats - 1 do
		local slat = piece(folder, "BeltSlat", Vector3.new(width - 0.8, 0.06, 0.5), Color3.fromRGB(62, 66, 88), Enum.Material.Metal)
		table.insert(items, { start = i * BeltPath.length / slats, parts = { slat }, offsets = { CFrame.new(0, 0.22, 0) } })
	end

	-- two bars make a chevron; its tip is at -Z, which is the way of travel
	local reach, depth = width * 0.3, width * 0.3
	local arm = math.sqrt(reach * reach + depth * depth)
	local turn = math.atan2(depth, reach)
	local arrows = math.floor(BeltPath.length / ARROW_SPACING)
	for i = 0, arrows - 1 do
		local item: Item = { start = i * BeltPath.length / arrows + 2, parts = {}, offsets = {} }
		for _, side in { -1, 1 } do
			table.insert(item.parts, piece(folder, "BeltArrow", Vector3.new(arm, 0.06, 0.7), Ui.Colors.gold, Enum.Material.Neon))
			table.insert(item.offsets, CFrame.new(side * reach / 2, 0.27, 0) * CFrame.Angles(0, -side * turn, 0))
		end
		table.insert(items, item)
	end
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}
local placed = false

function Belts.update(now: number)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local travelled = now * Layout.beltLoop.speed
	table.clear(parts)
	table.clear(frames)
	for _, item in items do
		local x, z, dx, dz = BeltPath.at(item.start + travelled)
		if not placed or (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 < NEAR * NEAR then
			local frame = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + dx, 0, z + dz))
			for i, part in item.parts do
				table.insert(parts, part)
				table.insert(frames, frame * item.offsets[i])
			end
		end
	end
	placed = true
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Belts
