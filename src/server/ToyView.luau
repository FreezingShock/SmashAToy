-- Turns a VoxelGrid into anchored parts and keeps them in step as voxels are carved out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local VoxelGrid = require(ReplicatedStorage.Shared.VoxelGrid)
local Build = require(script.Parent.Build)

local ToyView = {}
ToyView.__index = ToyView

local MATERIALS = {
	Trim = Enum.Material.SmoothPlastic,
	Rubber = Enum.Material.Plastic,
	Glass = Enum.Material.Glass,
	Plastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Gem = Enum.Material.Neon,
	Neon = Enum.Material.Neon,
}

function ToyView.style(toy: any, paletteIndex: number): (Color3, Enum.Material, string)
	local entry = toy.palette[paletteIndex]
	local c = entry.color
	return Color3.fromRGB(c[1], c[2], c[3]), MATERIALS[entry.kind] or Enum.Material.SmoothPlastic, entry.kind
end

-- `cframe` is the centre of the toy's floor
function ToyView.new(parent: Instance, toy: any, cframe: CFrame, scale: number, interactive: boolean)
	local self = setmetatable({
		toy = toy,
		grid = VoxelGrid.new(toy),
		cframe = cframe,
		scale = scale,
		interactive = interactive,
		folder = Instance.new("Model"),
		partOf = {}, -- voxel key -> box record
	}, ToyView)
	self.folder.Name = toy.id
	self.folder.Parent = parent
	self:addBoxes(self.grid:allKeys())
	return self
end

-- world position of the centre of a box of voxels
function ToyView.position(self, x: number, y: number, z: number, w: number, h: number, d: number): CFrame
	local grid, s = self.grid, self.scale
	return self.cframe * CFrame.new((x + w / 2 - grid.gx / 2) * s, (y + h / 2) * s, (z + d / 2 - grid.gz / 2) * s)
end

function ToyView.addBoxes(self, keys: { number })
	for _, box in self.grid:merge(keys, Config.MaxMergeEdge) do
		local color, material, kind = ToyView.style(self.toy, box.p)
		local part = Build.part(self.folder, {
			Name = kind,
			Size = Vector3.new(box.w, box.h, box.d) * self.scale,
			CFrame = self:position(box.x, box.y, box.z, box.w, box.h, box.d),
			Color = color,
			Material = material,
			Transparency = if kind == "Glass" then 0.35 else 0,
			CanCollide = self.interactive,
			CanQuery = self.interactive,
			CastShadow = self.interactive,
			CollisionGroup = if self.interactive then "Toy" else "Default",
		})
		local record = { part = part, keys = box.keys }
		for _, key in box.keys do
			self.partOf[key] = record
		end
	end
end

-- Removes voxels, re-merging whatever is left of the parts they were in.
function ToyView.remove(self, keys: { number })
	local touched = {}
	for _, key in keys do
		local record = self.partOf[key]
		if record then
			touched[record] = true
		end
	end
	local removed = self.grid:remove(keys)
	local rest = {}
	for record in touched do
		record.part:Destroy()
		for _, key in record.keys do
			self.partOf[key] = nil
			if self.grid.cells[key] then
				table.insert(rest, key)
			end
		end
	end
	self:addBoxes(rest)
	return removed
end

-- a world point in voxel coordinates
function ToyView.toVoxel(self, position: Vector3): (number, number, number)
	local p = self.cframe:PointToObjectSpace(position) / self.scale
	return p.X + self.grid.gx / 2, p.Y, p.Z + self.grid.gz / 2
end

function ToyView.destroy(self)
	self.folder:Destroy()
end

return ToyView
