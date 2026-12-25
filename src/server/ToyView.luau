-- Turns a VoxelGrid into anchored parts and keeps them in step as voxels are carved out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aura = require(ReplicatedStorage.Shared.Aura)
local Config = require(ReplicatedStorage.Shared.Config)
local ToyStyle = require(ReplicatedStorage.Shared.ToyStyle)
local Traits = require(ReplicatedStorage.Shared.Traits)
local VoxelGrid = require(ReplicatedStorage.Shared.VoxelGrid)
local Build = require(script.Parent.Build)

local ToyView = {}
ToyView.__index = ToyView

-- `variant` is what the toy rolled; nil, or nil fields, for a plain toy
export type Variant = { trait: string?, size: string? }

-- how a box of voxels looks, with the toy's trait applied
function ToyView.style(self, box: any): ToyStyle.Style
	return ToyStyle.of(self.toy, box, self.look)
end

-- `cframe` is the centre of the toy's floor. `aura` adds the trait's glow and particles, and "label" also
-- a floating name: keep it to toys people look at closely, a full shelf of auras is too much for a phone.
function ToyView.new(parent: Instance, toy: any, cframe: CFrame, scale: number, interactive: boolean, variant: Variant?, aura: string?)
	local trait = variant and Traits.get(variant.trait)
	toy = Traits.dress(toy, variant and variant.trait)
	local self = setmetatable({
		toy = toy,
		grid = VoxelGrid.new(toy),
		look = trait and trait.look,
		aura = nil :: any,
		cframe = cframe,
		scale = scale,
		interactive = interactive,
		folder = Instance.new("Model"),
		body = Instance.new("Model"), -- the voxels only, so the glow never outlines the aura's own part
		partOf = {}, -- voxel key -> box record
	}, ToyView)
	self.folder.Name = toy.id
	self.body.Name = "Body"
	self.folder:SetAttribute("Rarity", toy.rarity) -- its highlight wears it (client/Highlighter)
	self:addBoxes(self.grid:allKeys())
	self.body.Parent = self.folder
	if aura and variant and (trait or Traits.size(variant.size)) then
		self.aura = Aura.new(self.folder, self.body, variant.trait, variant.size, aura == "label")
		self:fitAura()
	elseif not aura and not interactive and variant then
		-- shelves and belts: no glow, but the labels say what the toy is, to someone close
		local tallest = 0
		for _, v in self.grid.cells do
			tallest = math.max(tallest, v.y + 1)
		end
		local post = Instance.new("Part")
		post.Name, post.Transparency, post.Anchored = "Sign", 1, true
		post.CanCollide, post.CanTouch, post.CanQuery, post.CastShadow = false, false, false, false
		post.Size = Vector3.new(0.2, tallest * scale, 0.2)
		post.CFrame = cframe * CFrame.new(0, tallest * scale / 2, 0)
		if trait or Traits.size(variant.size) then
			post.Parent = self.folder
			Aura.sign(post, variant.trait, variant.size, 28)
		end
	end
	self.folder.Parent = parent
	return self
end

-- keeps the particles around what is left of the toy
function ToyView.fitAura(self)
	if not self.aura then
		return
	end
	local x0, y0, z0, x1, y1, z1 = math.huge, math.huge, math.huge, 0, 0, 0
	for _, v in self.grid.cells do
		x0, y0, z0 = math.min(x0, v.x), math.min(y0, v.y), math.min(z0, v.z)
		x1, y1, z1 = math.max(x1, v.x + 1), math.max(y1, v.y + 1), math.max(z1, v.z + 1)
	end
	if x1 > 0 then
		local w, h, d = x1 - x0, y1 - y0, z1 - z0
		self.aura.Size = Vector3.new(w, h, d) * self.scale
		self.aura.CFrame = self:position(x0, y0, z0, w, h, d)
	end
end

-- world position of the centre of a box of voxels
function ToyView.position(self, x: number, y: number, z: number, w: number, h: number, d: number): CFrame
	local grid, s = self.grid, self.scale
	return self.cframe * CFrame.new((x + w / 2 - grid.gx / 2) * s, (y + h / 2) * s, (z + d / 2 - grid.gz / 2) * s)
end

function ToyView.addBoxes(self, keys: { number })
	for _, box in self.grid:merge(keys, Config.MaxMergeEdge) do
		local style = self:style(box)
		local part = Build.part(self.body, {
			Name = style.kind,
			Size = Vector3.new(box.w, box.h, box.d) * self.scale,
			CFrame = self:position(box.x, box.y, box.z, box.w, box.h, box.d),
			Color = style.color,
			Material = style.material,
			Reflectance = style.reflectance,
			Transparency = style.transparency,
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

-- rebuilds the parts that voxels were just taken out of
function ToyView.rebuild(self, keys: { number })
	local touched = {}
	for _, key in keys do
		local record = self.partOf[key]
		if record then
			touched[record] = true
		end
	end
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
	self:fitAura()
end

-- Removes voxels, re-merging whatever is left of the parts they were in.
function ToyView.remove(self, keys: { number })
	local removed = self.grid:remove(keys)
	self:rebuild(keys)
	return removed
end

-- Removes voxels and everything that leaves hanging, and returns both. The parts are rebuilt once
-- for the two together, so a big blast makes and sends half as many.
function ToyView.carve(self, keys: { number })
	local removed = self.grid:remove(keys)
	local hanging = self.grid:floating()
	local fallen = self.grid:remove(hanging)
	local all = table.clone(keys)
	table.move(hanging, 1, #hanging, #all + 1, all)
	self:rebuild(all)
	return removed, fallen
end

-- a world point in voxel coordinates
function ToyView.toVoxel(self, position: Vector3): (number, number, number)
	local p = self.cframe:PointToObjectSpace(position) / self.scale
	return p.X + self.grid.gx / 2, p.Y, p.Z + self.grid.gz / 2
end

-- moves the whole toy, however much of it is left
function ToyView.shift(self, delta: Vector3)
	self.folder:PivotTo(self.folder:GetPivot() + delta)
	self.cframe += delta
end

function ToyView.destroy(self)
	self.folder:Destroy()
end

return ToyView
