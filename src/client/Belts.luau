-- The moving slats and arrows on the conveyor loop (local parts, so they cost the server
-- nothing). They travel at the speed the belt carries you and turn with it at the corners.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local BeltPath = require(Shared:WaitForChild("BeltPath"))
local FloorArrow = require(Shared:WaitForChild("FloorArrow"))
local Ui = require(script.Parent.Ui)

local Belts = {}

local SLAT_SPACING, ARROW_SPACING = 4, 16 -- studs, rounded so the loop closes evenly
local NEAR = 220 -- farther items are left where they are, to spare phones
local BEHIND = 8 -- studs past the camera's own plane before an item counts as out of sight

-- `x, z` is where its parts stand now
type Item = { start: number, parts: { BasePart }, offsets: { CFrame }, x: number?, z: number? }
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

	-- one solid arrow, turned so its tip is at -Z, which is the way of travel
	local shape = FloorArrow.pieces(width * 0.14, width * 0.3, width * 0.24, width * 0.3, 0.06)
	local arrows = math.floor(BeltPath.length / ARROW_SPACING)
	for i = 0, arrows - 1 do
		local item: Item = { start = i * BeltPath.length / arrows + 2, parts = {}, offsets = {} }
		for _, spec in shape do
			local size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
			local part = piece(folder, "BeltArrow", size, Ui.Colors.gold, Enum.Material.Neon)
			if spec.shape then
				part.Shape = Enum.PartType.Wedge
			end
			table.insert(item.parts, part)
			table.insert(item.offsets, CFrame.Angles(0, math.pi, 0) * CFrame.new(spec.pos[1], 0.27, spec.pos[3])
				* CFrame.Angles(math.rad(spec.rot[1]), math.rad(spec.rot[2]), math.rad(spec.rot[3])))
		end
		table.insert(items, item)
	end
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}

function Belts.update(now: number)
	local camera = Workspace.CurrentCamera.CFrame
	local eye, look = camera.Position, camera.LookVector
	local travelled = now * Layout.beltLoop.speed
	table.clear(parts)
	table.clear(frames)
	-- what is far off or behind the camera cannot be seen
	local function seen(x: number, z: number): boolean
		local dx, dz = x - eye.X, z - eye.Z
		return dx * dx + dz * dz < NEAR * NEAR and dx * look.X - eye.Y * look.Y + dz * look.Z > -BEHIND
	end
	for _, item in items do
		local x, z, dx, dz = BeltPath.at(item.start + travelled)
		-- moved if it can be seen where it stands now or where it is going, so none is left behind in view
		if not item.x or seen(x, z) or seen(item.x, item.z :: number) then
			item.x, item.z = x, z
			local frame = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + dx, 0, z + dz))
			for i, part in item.parts do
				table.insert(parts, part)
				table.insert(frames, frame * item.offsets[i])
			end
		end
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Belts
