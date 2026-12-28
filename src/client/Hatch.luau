-- The smash pad as a hatch, on this client only. The pad's own parts split down the middle and swing
-- down as two doors over a lit shaft cut through the room's floor. Nothing on the server moves: the
-- real parts are only not drawn, and `destroy` shows them again exactly as they were.
local Workspace = game:GetService("Workspace")

local Particles = require(script.Parent.Particles)

local Hatch = {}
Hatch.__index = Hatch

local HALF = 14 -- half the pad
local ABOVE = 4 -- nothing higher than this belongs to the doors: not the banner, not the lamps
local DEEP = 130 -- of the shaft
local RINGS, GAP = 9, 13 -- rings of light down the shaft, and the studs between them
local OPEN = math.rad(91)
local BLACK, WHITE = Color3.new(), Color3.new(1, 1, 1)
local HUES = { Color3.fromRGB(255, 82, 206), Color3.fromRGB(138, 78, 255), Color3.fromRGB(70, 200, 255) }

type Leaf = { side: number, parts: { BasePart }, at: { CFrame }, now: { CFrame }, colors: { Color3 }? }

local function bar(parent: Instance, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "HatchPart"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Material, part.Color, part.Size, part.CFrame = Enum.Material.Neon, color, size, at
	part.Parent = parent
	return part
end

local function copy(part: BasePart, parent: Instance): BasePart
	local new = part:Clone()
	new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery = true, false, false, false
	new.LocalTransparencyModifier = 0
	new.Parent = parent
	return new
end

-- how far a part reaches along the bay's own three directions
local function reach(part: BasePart, turned: CFrame): Vector3
	local size, right, up, back = part.Size / 2, turned.XVector, turned.YVector, turned.ZVector
	return Vector3.new(
		math.abs(right.X) * size.X + math.abs(up.X) * size.Y + math.abs(back.X) * size.Z,
		math.abs(right.Y) * size.X + math.abs(up.Y) * size.Y + math.abs(back.Y) * size.Z,
		math.abs(right.Z) * size.X + math.abs(up.Z) * size.Y + math.abs(back.Z) * size.Z
	)
end

-- `at` is the middle of the smash bay on the floor, `plot` the room's model. A `quiet` shaft has no
-- rings: on the way up the open pad is the only light. Nothing is there until `build` has said true.
function Hatch.new(at: CFrame, plot: Instance, quiet: boolean?)
	local folder = Instance.new("Folder")
	folder.Name = "Hatch"
	folder.Parent = Workspace
	local self = setmetatable({
		at = at,
		folder = folder,
		hidden = {} :: { [Instance]: number },
		leaves = {} :: { Leaf },
		seams = {} :: { BasePart }, -- the line of light where the doors part
		rings = {} :: { Part },
		ringAt = {} :: { CFrame },
		ringNow = {} :: { CFrame },
		light = nil :: PointLight?,
		loop = nil :: any,
		listener = nil :: RBXScriptConnection?,
		cracked = 0,
		opened = -1, -- not placed yet
		veil = nil :: Part?,
		walls = {} :: { Part },
		work = nil :: thread?,
		enough = 0, -- when this frame's share of the building is used up
	}, Hatch)
	self.work = coroutine.create(function()
		Hatch.fill(self, plot, quiet)
	end)
	return self
end

-- Works on it for up to `seconds`, and says whether it is finished. The pad's parts are swapped for
-- copies in the same place, so a hatch that is half done looks like the pad.
function Hatch.build(self: any, seconds: number): boolean
	if self.work then
		self.enough = os.clock() + seconds
		local ok, problem = coroutine.resume(self.work)
		if not ok then
			error(problem, 0)
		end
		if coroutine.status(self.work) == "dead" then
			self.work = nil
		end
	end
	return self.work == nil
end

function Hatch.fill(self: any, plot: Instance, quiet: boolean?)
	local at, folder = self.at, self.folder
	local function rest()
		if os.clock() > self.enough then
			coroutine.yield()
		end
	end
	for _, side in { -1, 1 } do
		table.insert(self.leaves, { side = side, parts = {}, at = {}, now = {} })
	end

	-- the doors: every part of the pad goes with the side it stands on, and the ones across the middle are cut
	local function join(leaf: Leaf, part: BasePart, frame: CFrame)
		table.insert(leaf.parts, part)
		table.insert(leaf.at, CFrame.new(-leaf.side * HALF, 0, 0) * frame) -- from the hinge
		table.insert(leaf.now, at * frame)
	end
	local bay = plot:FindFirstChild("Bay")
	for _, part in if bay then bay:GetDescendants() else {} do
		rest()
		if part:IsA("BasePart") then
			local frame = at:ToObjectSpace(part.CFrame)
			local p, r = frame.Position, reach(part, frame)
			if math.abs(p.X) <= HALF + 0.1 and math.abs(p.Z) <= HALF + 0.1 and p.Y < ABOVE and p.Y - r.Y > -0.5 and r.X <= HALF + 0.1 then
				self:hide(part)
				if math.abs(p.X) >= r.X - 0.01 then
					join(self.leaves[if p.X < 0 then 1 else 2], copy(part, folder), frame)
				elseif part.Name ~= "Target" then -- the painted rings are the only thing that can't be cut
					for _, leaf in self.leaves do
						local half = copy(part, folder)
						half.Size = Vector3.new(part.Size.X / 2, part.Size.Y, part.Size.Z)
						join(leaf, half, frame * CFrame.new(leaf.side * part.Size.X / 4, 0, 0))
					end
				end
			end
		end
	end
	for _, leaf in self.leaves do
		local seam = bar(folder, Vector3.new(0.3, 1.2, HALF * 2 - 1), at, HUES[2]:Lerp(WHITE, 0.5))
		seam.Transparency = 1
		join(leaf, seam, CFrame.new(leaf.side * 0.16, 0.66, 0))
		table.insert(self.seams, seam)
	end

	-- the hole: every flat layer of floor under the pad is laid again round it, the room's own and the
	-- ones the front and the hall run underneath
	local hall = plot.Parent and plot.Parent:FindFirstChild("Hall")
	for _, layers in { plot:GetDescendants(), if hall then hall:GetChildren() else {} } do
		for i, part in layers do
			if i % 40 == 0 then
				rest()
			end
			if part:IsA("BasePart") and part.Size.Y < 2 and part.Transparency < 1 and math.min(part.Size.X, part.Size.Z) > HALF and not self.hidden[part] then
				local frame = at:ToObjectSpace(part.CFrame)
				local p, r = frame.Position, reach(part, frame)
				local over = math.abs(p.X) < HALF + r.X - 0.01 and math.abs(p.Z) < HALF + r.Z - 0.01
				if over and p.Y + r.Y < 0.5 and p.Y > -3 then
					self:hide(part)
					self:lay(part, p, r)
				end
			end
		end
	end

	-- the shaft: black, with rings of light that rush past
	self.walls = {}
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local wide = if side.X ~= 0 then Vector3.new(1, DEEP, HALF * 2 + 2) else Vector3.new(HALF * 2 + 2, DEEP, 1)
		table.insert(self.walls, bar(folder, wide, at * CFrame.new(side * (HALF + 0.55) + Vector3.new(0, -DEEP / 2 - 0.06, 0)), BLACK))
	end
	bar(folder, Vector3.new(HALF * 2 + 2, 1, HALF * 2 + 2), at * CFrame.new(0, -DEEP, 0), BLACK)
	local random = Random.new(5)
	for i = 1, if quiet then 0 else RINGS do
		rest()
		local hue = HUES[i % #HUES + 1]
		local y = -i * GAP
		local function add(size: Vector3, place: Vector3, color: Color3)
			local frame = CFrame.new(place)
			table.insert(self.rings, bar(folder, size, at * frame, color))
			table.insert(self.ringAt, frame)
			table.insert(self.ringNow, at * frame)
		end
		for _, s in { -1, 1 } do
			add(Vector3.new(HALF * 2 - 1, 0.5, 0.4), Vector3.new(0, y, s * (HALF - 0.3)), hue)
			add(Vector3.new(0.4, 0.5, HALF * 2 - 1), Vector3.new(s * (HALF - 0.3), y, 0), hue)
		end
		-- and voxels drifting between them, close to the walls
		for _ = 1, 7 do
			local turn, out = random:NextNumber(0, math.pi * 2), random:NextNumber(7.5, 11.5)
			add(Vector3.one * random:NextNumber(0.4, 1.3), Vector3.new(math.cos(turn) * out, y + random:NextNumber(1, GAP - 1), math.sin(turn) * out),
				hue:Lerp(WHITE, random:NextNumber(0, 0.6)))
		end
	end

	local lamp = bar(folder, Vector3.one, at * CFrame.new(0, -5, 0), BLACK)
	lamp.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = HUES[2]:Lerp(HUES[1], 0.3), 46, 0, false
	light.Parent = lamp
	self.light = light
	self.lamp = lamp
	self:open(0)
end

export type Hatch = typeof(Hatch.new(CFrame.identity, Instance.new("Folder")))

function Hatch.hide(self: any, part: any)
	if self.hidden[part] == nil then
		self.hidden[part] = part.LocalTransparencyModifier
		part.LocalTransparencyModifier = 1
	end
end

-- a toy on the pad is out of the way too, also one that arrives meanwhile
function Hatch.clear(self: any, toys: Instance?)
	if not toys then
		return
	end
	local function one(object: Instance)
		if object:IsA("BasePart") then
			self:hide(object)
		end
	end
	for _, object in toys:GetDescendants() do
		one(object)
	end
	self.listener = toys.DescendantAdded:Connect(one)
end

-- a flat part again, in up to four pieces round the hole
function Hatch.lay(self: any, part: BasePart, middle: Vector3, r: Vector3)
	local x0, x1, z0, z1 = middle.X - r.X, middle.X + r.X, middle.Z - r.Z, middle.Z + r.Z
	local inX0, inX1 = math.max(x0, -HALF), math.min(x1, HALF)
	for _, box in { { x0, math.min(x1, -HALF), z0, z1 }, { math.max(x0, HALF), x1, z0, z1 }, { inX0, inX1, z0, math.min(z1, -HALF) }, { inX0, inX1, math.max(z0, HALF), z1 } } do
		local wide, long = box[2] - box[1], box[4] - box[3]
		if wide > 0.02 and long > 0.02 then
			local piece = copy(part, self.folder)
			piece.Size = Vector3.new(wide, part.Size.Y, long)
			piece.CFrame = self.at * CFrame.new((box[1] + box[2]) / 2, middle.Y, (box[3] + box[4]) / 2)
		end
	end
end

function Hatch.shine(self: any)
	self.light.Brightness = 1.5 * self.cracked + 3.5 * self.opened
end

-- the light between the doors before they move, 0 to 1
function Hatch.crack(self: any, amount: number)
	for _, seam in self.seams do
		seam.Transparency = 1 - amount
	end
	self.cracked = amount
	self:shine()
end

-- the light the room below ended in, over the hole: 1 is all of it, 0 none
function Hatch.shroud(self: any, amount: number)
	if not self.veil then
		self.veil = bar(self.folder, Vector3.new(HALF * 2, 0.1, HALF * 2), self.at * CFrame.new(0, 1.6, 0), Color3.fromRGB(255, 244, 214))
	end
	self.veil.Transparency = 1 - math.clamp(amount, 0, 1)
end

-- the doors come out of the dark: 0 is black, 1 as they are
function Hatch.dawn(self: any, amount: number)
	for _, leaf in self.leaves do
		if not leaf.colors then
			leaf.colors = {}
			for i, part in leaf.parts do
				leaf.colors[i] = part.Color
			end
		end
		for i, part in leaf.parts do
			part.Color = BLACK:Lerp(leaf.colors[i], amount)
		end
	end
end

-- the doors: 0 is shut, 1 hangs open
function Hatch.open(self: any, amount: number)
	if amount == self.opened then
		return -- they hang still, and there are many parts to them
	end
	for _, leaf in self.leaves do
		local hinge = self.at * CFrame.new(leaf.side * HALF, 0, 0) * CFrame.Angles(0, 0, leaf.side * OPEN * amount)
		for i, frame in leaf.at do
			leaf.now[i] = hinge * frame
		end
		Workspace:BulkMoveTo(leaf.parts, leaf.now, Enum.BulkMoveMode.FireCFrameChanged)
	end
	self.opened = amount
	self:shine()
	if amount > 0.05 and not self.loop then
		self.loop = Particles.attach("hatch_glow", self.lamp)
	end
end

-- the rings, `far` studs further up than they started; they come round again without end
function Hatch.rush(self: any, far: number)
	local whole = RINGS * GAP
	local low = 1.5 + 30 * (1 - self.opened) -- clear of the doors while they swing
	for i, frame in self.ringAt do
		local y = (frame.Position.Y + far) % -whole -- from the bottom to just under the floor
		self.ringNow[i] = self.at * CFrame.new(frame.Position.X, y - low, frame.Position.Z)
	end
	Workspace:BulkMoveTo(self.rings, self.ringNow, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The shaft ends in the room below: its walls and rings leave the hatch and rush up past the camera,
-- so the room opens up behind their lower end. `carry` is the move from here to there, `top` the
-- height there where a ring is out of sight. The hatch can be destroyed meanwhile. The result has its
-- own `rush` and `destroy`, and is `over` when all of it has gone by.
function Hatch.tail(self: any, parent: Instance, carry: CFrame, far: number, top: number): any
	local folder = Instance.new("Folder")
	folder.Name = "ShaftEnd"
	folder.Parent = parent
	local at = carry * self.at
	local parts, frames, now = {}, {}, {}
	for i, frame in self.ringAt do
		table.insert(parts, self.rings[i])
		table.insert(frames, at * CFrame.new(frame.Position.X, (frame.Position.Y + far) % -(RINGS * GAP) - 1.5, frame.Position.Z))
	end
	for _, wall in self.walls do
		table.insert(parts, wall)
		table.insert(frames, carry * wall.CFrame)
	end
	for _, part in parts do
		part.Parent = folder
	end
	self.rings, self.ringAt, self.ringNow, self.walls = {}, {}, {}, {}
	local tail = { over = false }
	function tail.rush(more: number)
		local up = Vector3.new(0, more, 0)
		for i, frame in frames do
			now[i] = frame + up
			if now[i].Y - parts[i].Size.Y / 2 > top then
				parts[i].Transparency = 1
			end
		end
		Workspace:BulkMoveTo(parts, now, Enum.BulkMoveMode.FireCFrameChanged)
		tail.over = at.Y - DEEP + more > top
	end
	function tail.destroy()
		folder:Destroy()
	end
	tail.rush(0)
	return tail
end

function Hatch.destroy(self: any)
	if self.listener then
		self.listener:Disconnect()
		self.listener = nil
	end
	if self.loop then
		self.loop.stop()
		self.loop = nil
	end
	for part, before in self.hidden do
		part.LocalTransparencyModifier = before
	end
	table.clear(self.hidden)
	self.folder:Destroy()
end

return Hatch
