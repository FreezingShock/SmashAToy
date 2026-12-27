-- A toy drawn on this client only, from the fewest parts that look right. The pit and the
-- reveal use it; the toy on the smash pad is the server's (server/ToyView).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aura = require(Shared:WaitForChild("Aura"))
local Keepers = require(Shared:WaitForChild("Keepers"))
local ToyStyle = require(Shared:WaitForChild("ToyStyle"))
local Traits = require(Shared:WaitForChild("Traits"))
local VoxelGrid = require(Shared:WaitForChild("VoxelGrid"))

local NONE = { 0, 0, 0, 0, 0, 0 }

local ToyModel = {}
ToyModel.__index = ToyModel

local library: { [string]: any } = {}
local boxes: { [string]: { any } } = {}
local shelfBoxes: { [string]: { any } } = {}

function ToyModel.data(id: string): any
	if not library[id] then
		library[id] = require(Keepers.module(id) or Shared:WaitForChild("Toys"):WaitForChild(id)) :: any
	end
	return library[id]
end

-- `cframe` is the centre of the toy's floor. The toy's face looks along +Z. `aura` adds the trait's
-- glow, and "label" also its floating name, `wide` studs across. `small` builds it from fewer parts, for a
-- toy that is only seen at shelf size (VoxelGrid.display).
function ToyModel.new(parent: Instance, id: string, scale: number, cframe: CFrame, trait: string?, size: string?, aura: string?, wide: number?, small: boolean?)
	local toy = Traits.dress(ToyModel.data(id), trait)
	local from = if small then shelfBoxes else boxes
	local key = if toy == library[id] then id else `{id}:{trait}`
	if not from[key] then
		local grid = VoxelGrid.new(toy)
		from[key] = if small then VoxelGrid.display(grid, toy.palette) else VoxelGrid.shell(grid, toy.palette)
	end
	local self = setmetatable({
		id = id,
		cframe = cframe,
		scale = scale, -- as it was built; `stretch` leaves these three
		tall = toy.grid[2] * scale,
		wide = math.max(toy.grid[1], toy.grid[3]) * scale,
		height = toy.grid[2] * scale, -- as it stands now
		model = Instance.new("Model"),
		body = Instance.new("Model"), -- the voxels only, for glows
		aura = nil :: BasePart?,
		mute = false, -- its floating name is put away
		plain = nil :: { size: UDim2, offset: Vector3 }?, -- the label as it is when nobody aims at it
		parts = {} :: { BasePart },
		offsets = {} :: { CFrame },
		looks = {} :: { { color: Color3, material: Enum.Material } },
		frames = {} :: { CFrame },
		-- of the parts as they were built, for `stretch` and the claw's grip; the first `solid` are its voxels
		solid = 0,
		sizes = {} :: { Vector3 },
		plain = {} :: { Vector3 },
	}, ToyModel)
	self.model.Name = id
	self.body.Name = "Body"
	local info = Traits.get(trait)
	local look = info and info.look
	local turn = CFrame.Angles(0, math.pi, 0)
	for i, box in from[key] do
		local style = ToyStyle.of(toy, box, look)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		local grow = box.grow or NONE -- how far each side stands out, to lie on top of the box under it
		part.Size = Vector3.new(box.w + grow[1] + grow[4], box.h + grow[2] + grow[5], box.d + grow[3] + grow[6]) * scale
		part.Color, part.Material = style.color, style.material
		part.Reflectance, part.Transparency = style.reflectance, style.transparency
		local offset = turn * CFrame.new(
			(box.x + (box.w + grow[4] - grow[1]) / 2 - toy.grid[1] / 2) * scale,
			(box.y + (box.h + grow[5] - grow[2]) / 2) * scale,
			(box.z + (box.d + grow[6] - grow[3]) / 2 - toy.grid[3] / 2) * scale
		)
		part.CFrame = cframe * offset
		part.Parent = self.body
		self.parts[i], self.offsets[i] = part, offset
		self.looks[i] = { color = style.color, material = style.material }
	end
	self.solid = #self.parts
	self.body.Parent = self.model
	if aura and (info or Traits.size(size)) then
		local holder = Aura.new(self.model, self.body, trait, size, aura == "label", wide)
		local offset = CFrame.new(0, self.height / 2, 0)
		holder.Size = Vector3.new(toy.grid[1], toy.grid[2], toy.grid[3]) * scale
		holder.CFrame = cframe * offset
		table.insert(self.parts, holder)
		table.insert(self.offsets, offset)
		self.aura = holder
	end
	for i, part in self.parts do
		self.sizes[i], self.plain[i] = part.Size, self.offsets[i].Position
	end
	self.model.Parent = parent
	return self
end

-- The same as `move` for a whole shelf at once: adds the toy's parts and places to two lists from `n` on
-- and returns the new end, so that one BulkMoveTo moves every toy.
function ToyModel.gather(self, cframe: CFrame, parts: { BasePart }, frames: { CFrame }, n: number): number
	self.cframe = cframe
	for i, offset in self.offsets do
		n += 1
		parts[n], frames[n] = self.parts[i], cframe * offset
	end
	return n
end

function ToyModel.move(self, cframe: CFrame)
	self.cframe = cframe
	for i, offset in self.offsets do
		self.frames[i] = cframe * offset
	end
	Workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- `by` times the size it was built in, standing where it stands. The next `move` shows it.
function ToyModel.stretch(self, by: number)
	if math.abs(self.height - self.tall * by) < 1e-4 then
		return
	end
	self.height = self.tall * by
	for i, size in self.sizes do
		self.parts[i].Size = size * by
		self.offsets[i] = CFrame.new(self.plain[i] * by) * self.offsets[i].Rotation
	end
end

-- Only what is under `share` of its height shows, or with `above` only what is over it: two of these make one toy turn
-- into another. nil shows all of it.
function ToyModel.cut(self, share: number?, above: boolean?)
	for i = 1, self.solid do
		local under = share == nil or self.plain[i].Y <= self.tall * share
		self.parts[i].LocalTransparencyModifier = if share == nil or under ~= (above == true) then 0 else 1
	end
end

-- one flat color for the whole toy, or its own colors again
function ToyModel.paint(self, color: Color3?)
	for i, look in self.looks do
		local part = self.parts[i]
		part.Color = color or look.color
		part.Material = if color then Enum.Material.SmoothPlastic else look.material
	end
	-- a dark toy keeps its trait secret
	for _, effect in if self.aura then self.aura:GetChildren() else {} do
		(effect :: any).Enabled = color == nil and not (self.mute and effect.Name == "Label")
	end
end

-- its own colors, `by` (0 to 1) of the way to black: the toys round the one to look at
function ToyModel.shade(self, by: number)
	for i, look in self.looks do
		self.parts[i].Color = look.color:Lerp(Color3.new(0, 0, 0), by)
	end
end

-- a lit plate under the toy in a rarity's color, `wide` studs across: it says at a glance which toys of a
-- machine are rarer than the rest, or not won yet
function ToyModel.base(self, color: Color3, wide: number)
	local plate = Instance.new("Part")
	plate.Name = "Base"
	plate.Shape = Enum.PartType.Cylinder
	plate.Anchored = true
	plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = false, false, false, false
	plate.Size = Vector3.new(0.08, wide, wide)
	plate.Color, plate.Material, plate.Transparency = color, Enum.Material.Neon, 0.25
	-- a white one glows like a spotlight, and reads as the toy picked
	if math.max(color.R, color.G, color.B) - math.min(color.R, color.G, color.B) < 0.15 then
		plate.Color, plate.Material = color:Lerp(Color3.new(0, 0, 0), 0.45), Enum.Material.SmoothPlastic
	end
	local offset = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2)
	plate.CFrame = self.cframe * offset
	plate.Parent = self.model
	table.insert(self.parts, plate)
	table.insert(self.offsets, offset)
	table.insert(self.sizes, plate.Size)
	table.insert(self.plain, offset.Position)
end

-- leaves that plate where it is: the toy goes up without it
function ToyModel.unbase(self)
	local last = #self.parts
	if last > 0 and self.parts[last].Name == "Base" then
		self.parts[last], self.offsets[last], self.frames[last], self.sizes[last], self.plain[last] = nil, nil, nil, nil, nil
	end
end

-- the trait's floating name, out of the way while the claw is busy
function ToyModel.label(self, on: boolean)
	self.mute = not on
	local gui = self.aura and self.aura:FindFirstChild("Label")
	if gui then
		(gui :: BillboardGui).Enabled = on
	end
end

-- moves the label this many studs to the right on screen, off whatever would cut it
function ToyModel.lean(self, right: number)
	local gui = self.aura and self.aura:FindFirstChild("Label") :: BillboardGui?
	if gui and math.abs(gui.StudsOffset.X - right) > 0.01 then
		gui.StudsOffset = Vector3.new(right, gui.StudsOffset.Y, gui.StudsOffset.Z)
	end
end

-- A toy that keeps moving goes without the outline of its trait (client/Auras): it would be traced again
-- every few frames, for every toy, and trail behind them all the same.
function ToyModel.restless(self, on: boolean)
	if self.aura then
		self.aura:SetAttribute("Restless", on or nil)
	end
end

-- the toy that is being aimed at wears its label bigger, in front of the others
function ToyModel.focus(self, on: boolean)
	local gui = self.aura and self.aura:FindFirstChild("Label") :: BillboardGui?
	if gui then
		self.said = self.said or { size = gui.Size, offset = gui.StudsOffset }
		local grow = if on then 1.3 else 1
		gui.Size = UDim2.fromScale(self.said.size.X.Scale * grow, self.said.size.Y.Scale * grow)
		gui.StudsOffset = Vector3.new(0, self.said.offset.Y * grow, if on then 1 else 0)
	end
end

function ToyModel.destroy(self)
	self.model:Destroy()
end

return ToyModel
