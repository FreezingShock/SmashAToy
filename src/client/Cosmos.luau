-- The rebirth area: a dark room so big it looks like space, under everybody's Smash Zone. It is made
-- on the screen of the one player who is down there, while they are, far away from the arcade, and
-- thrown away after: nobody else ever loads it. client/Rebirth flies the camera through it, and
-- client/RebirthTree puts the upgrades' buttons over it.
--
-- Everything is in the room's own space: the tree hangs in the plane z 0 round the middle, the camera
-- looks at it along -Z, the hatch it came through is in the ceiling right above.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Prestige = require(Shared:WaitForChild("Prestige"))

local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local ToyModel = require(script.Parent.ToyModel)

local Cosmos = {}
Cosmos.__index = Cosmos

Cosmos.Origin = CFrame.new(6000, 300, 0) -- nothing else is out here
Cosmos.Column, Cosmos.Row = 8.2, 5.9 -- studs between the tree's columns and rows
Cosmos.Hatch = Vector3.new(0, 186, 62) -- the middle of the hatch, in the ceiling
Cosmos.HatchSize = 28 -- as wide as the smash pad it opens under

-- Graphics settings cut what is further away than about this, so nothing is; the room looks endless
-- because what is in it gets smaller and closer together, not because it is.
local FAR = 430
local FLOOR = -64
-- Walls and floor are neon in black: neon takes no light and reflects none, so nothing shows where they are.
local BLACK = Color3.new()
local WHITE = Color3.new(1, 1, 1)
local MAGENTA, VIOLET, CYAN, GOLD = Color3.fromRGB(255, 82, 206), Color3.fromRGB(138, 78, 255), Color3.fromRGB(70, 200, 255), Color3.fromRGB(255, 226, 150)

-- the drifting toys: where, how big a voxel is, and how they turn. The first ones pass close by on the way down.
local TOYS = {
	{ id = "moonpop_rocket", at = Vector3.new(-30, 122, 2), voxel = 1.1, tilt = Vector3.new(-0.2, 0.4, -0.35), turn = 0.16 },
	{ id = "boba_axolotl", at = Vector3.new(33, 88, -8), voxel = 1.15, tilt = Vector3.new(-0.25, -0.35, 0.22), turn = -0.12 },
	{ id = "cauldron_cat", at = Vector3.new(-66, 46, -62), voxel = 1.6, tilt = Vector3.new(0.12, 0.5, 0.2), turn = 0.1 },
	{ id = "arcade_ape", at = Vector3.new(76, 42, -84), voxel = 1.9, tilt = Vector3.new(0.1, -0.5, -0.16), turn = 0.09 },
	{ id = "sir_quackers", at = Vector3.new(-92, -30, -80), voxel = 2.1, tilt = Vector3.new(-0.12, 0.65, -0.2), turn = -0.08 },
	{ id = "melon_piglet", at = Vector3.new(92, -32, -66), voxel = 1.9, tilt = Vector3.new(-0.12, -0.65, 0.22), turn = 0.11 },
}
Cosmos.Toys = TOYS

export type Budget = { stars: number, motes: number, galaxy: number, clouds: number, toys: number, rocks: number }
-- how much there is of everything: on a computer, on a phone, and on a device that runs slowly
Cosmos.Budgets = {
	full = { stars = 330, motes = 1, galaxy = 640, clouds = 64, toys = 6, rocks = 46 },
	phone = { stars = 180, motes = 0.6, galaxy = 300, clouds = 34, toys = 5, rocks = 26 },
	slow = { stars = 100, motes = 0.35, galaxy = 150, clouds = 16, toys = 3, rocks = 12 },
}

-- where a node hangs, in the room
function Cosmos.place(node: any): Vector3
	return Vector3.new(node.x * Cosmos.Column, node.y * Cosmos.Row, 0)
end

-- The galaxy's voxels drift down its arms into the glowing middle and start again at the ends, while
-- the arms themselves turn. Neither has a beginning, so the swirl never jumps.
local DISC = CFrame.new(0, 74, -285) * CFrame.Angles(math.rad(42), 0, math.rad(-14))
local SPIN = 0.05 -- radians a second
local FLOW = 1 / 95 -- how much of an arm a voxel drifts along in a second
local WIND = 4.9 -- radians an arm winds round
local THIN = 0.92 -- from here out a voxel is still growing
local CLIMB = 0.24 -- how much of a tower a beam climbs in a second
local TWINKLE = 26 -- stars given a new brightness in one drawing

local function piece(parent: Instance, size: Vector3, at: CFrame, color: Color3, neon: boolean?, clear: number?): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = clear or 0
	part.Size = size
	part.CFrame = Cosmos.Origin * at
	part.Parent = parent
	return part
end

-- from the bright middle of the galaxy to the ends of its arms
local function galaxyColor(share: number, pick: number): Color3
	if share < 0.16 then
		return GOLD:Lerp(WHITE, 0.4)
	elseif share < 0.45 then
		return GOLD:Lerp(MAGENTA, (share - 0.16) / 0.29)
	end
	local cool = if pick < 0.5 then VIOLET else CYAN
	return MAGENTA:Lerp(cool, math.min(1, (share - 0.45) / 0.3))
end

-- A toy made of night sky: its own colors sink into the galaxy's, in slanted bands, so it can still be
-- recognized in the dark. It leaves its stand behind, because it floats.
local SKY = { Color3.fromRGB(72, 44, 190), Color3.fromRGB(150, 48, 224), Color3.fromRGB(232, 70, 190), Color3.fromRGB(110, 70, 235), Color3.fromRGB(40, 132, 232) }
local function undress(model: any, voxel: number)
	local parts, offsets = {}, {}
	for i, part in model.parts do
		local at = model.offsets[i].Position / voxel
		if at.Y < 0.75 then
			part:Destroy()
			continue
		end
		local band = (at.Y * 0.55 + at.X * 0.4 + at.Z * 0.25) % #SKY
		local low = math.floor(band)
		local sky = SKY[low + 1]:Lerp(SKY[(low + 1) % #SKY + 1], band - low)
		local r, g, b = part.Color.R, part.Color.G, part.Color.B
		local light = r * 0.3 + g * 0.59 + b * 0.11
		-- light spots stay light and dark ones dark: that is what the face is drawn with
		part.Color = sky:Lerp(part.Color, 0.28):Lerp(if light > 0.5 then WHITE else BLACK, math.abs(light - 0.5) * 0.9)
		table.insert(parts, part)
		table.insert(offsets, model.offsets[i])
	end
	model.parts, model.offsets = parts, offsets
	table.clear(model.frames)
end

-- The stepped line of voxels between two places of the tree, clear of the buttons at its ends.
local STEP = 1.1
local function trail(from: Vector3, to: Vector3, clearFrom: number, clearTo: number): { Vector3 }
	local out = {}
	local across, up = to.X - from.X, to.Y - from.Y
	local count = math.max(1, math.floor(math.max(math.abs(across), math.abs(up)) / STEP + 0.5))
	for i = 0, count do
		local t = i / count
		local x = from.X + across * t
		local y = from.Y + up * t
		-- the longer way is even, the other jumps by whole voxels
		if math.abs(across) >= math.abs(up) then
			y = math.floor(y / STEP + 0.5) * STEP
		else
			x = math.floor(x / STEP + 0.5) * STEP
		end
		local at = Vector3.new(x, y, 0)
		if (at - from).Magnitude > clearFrom and (at - to).Magnitude > clearTo then
			table.insert(out, at)
		end
	end
	return out
end

type Link = { from: string, to: string, color: Color3, parts: { Part }, at: { Vector3 }, lit: number }

type Flight = { part: Part, from: Vector3, to: Vector3, turn: Vector3, size: number, start: number, seconds: number, burst: boolean }

-- Builds the room. `rest` is called between its pieces, so the frames it takes can be spread out.
function Cosmos.new(parent: Instance, budget: Budget, rest: (() -> ())?)
	local pause = rest or function() end
	local random = Random.new(11)
	local folder = Instance.new("Folder")
	folder.Name = "Cosmos"
	folder.Parent = parent

	local self = setmetatable({
		folder = folder,
		budget = budget,
		toys = {} :: { any },
		swirl = {} :: { Part }, -- the galaxy
		swirlAt = {} :: { any },
		swirlNow = {} :: { CFrame },
		painted = 0, -- the last of its voxels whose color was brought up to date
		angle = 0,
		flow = 0,
		dark = 0, -- how far the lights are dimmed
		towers = {} :: { any },
		beams = {} :: { Part }, -- climbing the towers
		cubes = {} :: { Part }, -- turning on top of them
		beamNow = {} :: { CFrame },
		cubeNow = {} :: { CFrame },
		stars = {} :: { any },
		twinkled = 0,
		loops = {} :: { any },
		speed = 1, -- of the galaxy: an upgrade gives it a push
		rocks = {} :: { Part },
		rockAt = {} :: { any },
		rockNow = {} :: { CFrame },
		links = {} :: { Link },
		lights = {} :: { { part: Part, color: Color3, keep: number } }, -- everything that goes dark on the way out
		doors = {} :: { Part },
		beam = nil :: Part?,
		glow = nil :: Part?,
		lastDraw = 0,
		sparks = {} :: { Part }, -- the voxels of an upgrade arriving, made once and used again
		flights = {} :: { Flight },
	}, Cosmos)
	-- `keep`: how much of its light stays when the room is dimmed behind the buttons
	local function lit(part: Part, keep: number?): Part
		table.insert(self.lights, { part = part, color = part.Color, keep = keep or 0 })
		return part
	end

	-- the walls: too dark to see where they are
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local wide = if side.X ~= 0 then Vector3.new(4, 700, FAR * 2.2) else Vector3.new(FAR * 2.2, 700, 4)
		piece(folder, wide, CFrame.new(side * (FAR + 14) + Vector3.new(0, 120, 0)), BLACK, true)
	end
	piece(folder, Vector3.new(FAR * 2.2, 2, FAR * 2.2), CFrame.new(0, FLOOR - 1, 0), BLACK, true)

	-- lines of light in the floor run to the horizon, closer together the further they are
	for i = -7, 7 do
		lit(piece(folder, Vector3.new(0.5, 0.3, FAR * 2), CFrame.new(i * 44, FLOOR + 0.1, 0), VIOLET:Lerp(BLACK, 0.72), true))
	end
	for i = 0, 11 do
		lit(piece(folder, Vector3.new(FAR * 2, 0.3, 0.5), CFrame.new(0, FLOOR + 0.12, 30 - i * 38), VIOLET:Lerp(BLACK, 0.7 + i * 0.024), true))
	end
	pause()

	-- Rows of towers on both sides. Beams of light climb the two sides you can see, out of the dark and
	-- into the crown, and a cube turns above it.
	for row = 0, 6 do
		pause()
		for _, side in { -1, 1 } do
			local x, z = side * (104 + row * 9), 6 - row * 62
			local high = 92 + (row % 3) * 26
			local hue = if side < 0 then MAGENTA else CYAN
			local faded = hue:Lerp(BLACK, row * 0.06)
			-- it stands in the dark: black at the foot, lighter step by step
			for step = 0, 3 do
				local color = BLACK:Lerp(Color3.fromRGB(24, 17, 54), step / 3)
				piece(folder, Vector3.new(13, high / 4, 13), CFrame.new(x, FLOOR + high * (step + 0.5) / 4, z), color, step == 0)
			end
			piece(folder, Vector3.new(17, 6, 17), CFrame.new(x, FLOOR + high - 9, z), Color3.fromRGB(30, 21, 66))
			piece(folder, Vector3.new(20, 6, 20), CFrame.new(x, FLOOR + high - 3, z), Color3.fromRGB(38, 26, 82))
			local at = CFrame.new(x, FLOOR, z)
			for _, face in { CFrame.new(-side * 6.6, 0, 0), CFrame.new(0, 0, 6.6) * CFrame.Angles(0, math.pi / 2, 0) } do
				-- the groove it climbs in, always faintly lit
				lit(piece(folder, Vector3.new(0.5, high - 12, 1.2), at * face * CFrame.new(0, (high - 12) / 2, 0), faded:Lerp(BLACK, 0.72), true))
				for k = 0, 1 do
					local beam = lit(piece(folder, Vector3.new(1, 11, 2.6), at * face, faded:Lerp(WHITE, 0.6), true), 0.7)
					table.insert(self.beams, beam)
					table.insert(self.towers, { at = at * face, high = high, phase = k / 2 - row * 0.13 + (if side < 0 then 0 else 0.25) })
				end
			end
			lit(piece(folder, Vector3.new(20.4, 0.8, 20.4), at * CFrame.new(0, high - 5, 0), faded:Lerp(BLACK, 0.3), true))
			table.insert(self.cubes, lit(piece(folder, Vector3.one * 7, at, faded:Lerp(WHITE, 0.65), true), 0.7))
			table.insert(self.cubes, lit(piece(folder, Vector3.one * 10.5, at, faded, true, 0.6)))
			self.cubeNow[#self.cubes - 1] = at * CFrame.new(0, high + 13, 0)
		end
	end
	pause()

	-- stars: small ones everywhere, a few big ones with a cross of light
	for i = 1, budget.stars do
		pause()
		local way = random:NextNumber(0, math.pi * 2)
		local lift = random:NextNumber(-0.1, 1)
		local far = random:NextNumber(0.72, 0.98) * FAR
		-- most of them are where the camera looks
		if i % 3 ~= 0 then
			way = -math.pi / 2 + random:NextNumber(-1.15, 1.15)
		end
		local flat = math.sqrt(math.max(0.05, 1 - lift * lift * 0.72))
		local at = Vector3.new(math.cos(way) * flat * far, math.max(FLOOR + 14, lift * 330), math.sin(way) * flat * far)
		local size = random:NextNumber(0.9, 2.1)
		local tint = ({ WHITE, WHITE, GOLD, CYAN, MAGENTA })[random:NextInteger(1, 5)]
		local color = WHITE:Lerp(tint, 0.6)
		local parts = { piece(folder, Vector3.one * size, CFrame.new(at), color, true) }
		if i % 14 == 0 then
			parts[1].Size *= 1.8
			table.insert(parts, piece(folder, Vector3.new(size * 9, size * 1.1, size * 1.1), CFrame.new(at), color, true))
			table.insert(parts, piece(folder, Vector3.new(size * 1.1, size * 9, size * 1.1), CFrame.new(at), color, true))
		end
		-- each has its own pace, from a slow glow to a quick glint
		table.insert(self.stars, { parts = parts, color = color, pace = random:NextNumber(0.7, 3.2), phase = random:NextNumber(0, 7) })
	end
	pause()

	-- and hundreds more as particles, which cost next to nothing: they come and go by themselves
	for _, sky in { { name = "cosmos_sky", at = Vector3.new(0, 70, -260) }, { name = "cosmos_dust", at = Vector3.new(0, 20, -40) }, { name = "cosmos_dust", at = Vector3.new(0, 110, 20) } } do
		local anchor = piece(folder, Vector3.one, CFrame.new(sky.at), BLACK, false, 1)
		table.insert(self.loops, Particles.attach(sky.name, anchor, { amount = budget.motes }))
	end

	-- a band of glassy voxels glows across the sky, thickest in the middle
	for i = 1, budget.clouds do
		pause()
		local t = random:NextNumber(-1, 1)
		local off = random:NextNumber(-1, 1) * (1 - math.abs(t) * 0.5)
		local at = Vector3.new(t * 330, 74 - t * 66 + off * 62, -FAR + 30 + random:NextNumber(0, 34))
		local color = (if t < 0 then MAGENTA else CYAN):Lerp(VIOLET, 1 - math.abs(t) * random:NextNumber(0.5, 1))
		local size = random:NextNumber(20, 54) * (1.2 - math.abs(off) * 0.6)
		lit(piece(folder, Vector3.new(size, size, 8), CFrame.new(at), color:Lerp(BLACK, 0.4), true, random:NextNumber(0.94, 0.975)))
	end

	-- the galaxy: three arms of voxels, seen at a slant (moved and colored in `drift`)
	for i = 1, budget.galaxy do
		pause()
		local part = piece(folder, Vector3.one * random:NextNumber(2.6, 5.4), DISC, MAGENTA, true)
		table.insert(self.swirl, part)
		table.insert(self.swirlAt, {
			start = (i - 0.5) / budget.galaxy, arm = (i % 3) * math.pi * 2 / 3,
			loose = random:NextNumber(-1, 1), lift = random:NextNumber(-16, 16), size = part.Size.X, pick = random:NextNumber(), thin = false,
		})
	end
	-- its middle: a packed ball of white-hot voxels that the bloom turns into a sun, in rings of glow
	for i = 1, 34 do
		pause()
		local way = random:NextUnitVector() * (12 * random:NextNumber() ^ 0.5)
		piece(folder, Vector3.one * random:NextNumber(5, 9), DISC * CFrame.new(way * Vector3.new(1, 0.6, 1)) * CFrame.Angles(0, i, 0), WHITE:Lerp(GOLD, random:NextNumber(0, 0.5)), true)
	end
	-- soft light over the whole disc, lying in its plane
	for _, glow in { { 90, 0.1, GOLD }, { 210, 0.35, MAGENTA }, { 400, 0.5, VIOLET } } do
		local plane = piece(folder, Vector3.new(glow[1], 0.2, glow[1]), DISC, BLACK, false, 1)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Glow"
		gui.Face = Enum.NormalId.Top
		gui.LightInfluence, gui.Brightness = 0, 2
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 1
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.fromScale(1, 1)
		picture.Image = Particles.picture("glow")
		picture.ImageColor3, picture.ImageTransparency = glow[3], glow[2]
		picture.Parent = gui
		gui.Parent = plane
	end
	pause()

	-- loose rocks, some of them gems, drift round the tree
	for i = 1, budget.rocks do
		pause()
		local at = Vector3.new(random:NextNumber(-120, 120), random:NextNumber(-44, 130), random:NextNumber(-120, -26))
		local gem = i % 4 == 0
		local color = if gem then ({ MAGENTA, CYAN, VIOLET, GOLD })[random:NextInteger(1, 4)] else Color3.fromRGB(66, 50, 122):Lerp(Color3.fromRGB(40, 58, 128), random:NextNumber())
		local size = random:NextNumber(1.1, 3.6) * (if gem then 0.6 else 1)
		local part = piece(folder, Vector3.one * size, CFrame.new(at), color, gem)
		if gem then
			lit(part)
		end
		table.insert(self.rocks, part)
		table.insert(self.rockAt, { at = at, turn = random:NextUnitVector() * random:NextNumber(0.1, 0.5), sway = random:NextNumber(0, 6) })
	end

	-- giant toys, each with a ring of voxels
	for i = 1, budget.toys do
		pause()
		local spec = TOYS[i]
		local model = ToyModel.new(folder, spec.id, spec.voxel, Cosmos.Origin * CFrame.new(spec.at))
		undress(model, spec.voxel)
		local ring = { parts = {}, at = {}, now = {} }
		local radius = model.height * 0.72
		local many = if budget.toys >= 6 then 22 else 12
		for k = 1, many do
			local angle = k / many * math.pi * 2
			local color = (if i % 2 == 0 then CYAN else MAGENTA):Lerp(VIOLET, (k % 3) / 3)
			local at = CFrame.new(math.cos(angle) * radius, 0, math.sin(angle) * radius) * CFrame.Angles(0, -angle, 0)
			ring.parts[k] = lit(piece(folder, Vector3.one * spec.voxel * (if k % 3 == 0 then 1.5 else 0.9), CFrame.new(spec.at), color, true))
			ring.at[k] = at
		end
		-- the only lamps in the room: one in front of each toy, or it would be a shadow
		local lamp = Instance.new("PointLight")
		lamp.Color = (if i % 2 == 0 then CYAN else MAGENTA):Lerp(WHITE, 0.45)
		lamp.Range, lamp.Brightness, lamp.Shadows = 60, 2.2, false
		lamp.Parent = piece(folder, Vector3.one, CFrame.new(spec.at + Vector3.new(-math.sign(spec.at.X) * 14, 16, 26)), BLACK, false, 1)
		table.insert(self.toys, { model = model, spec = spec, ring = ring, phase = i * 1.7 })
		pause()
	end

	-- the tree's branches
	for _, node in Prestige.Tree do
		for _, from in node.from do
			local parentNode = Prestige.get(from) :: any
			local link: Link = { from = from, to = node.id, color = Prestige.Arms[node.arm].color, parts = {}, at = {}, lit = 0 }
			for _, at in trail(Cosmos.place(parentNode), Cosmos.place(node), if parentNode.big then 3.6 else 2.7, if node.big then 3.6 else 2.7) do
				table.insert(link.at, at)
				table.insert(link.parts, piece(folder, Vector3.one * 0.55, CFrame.new(at), Color3.fromRGB(98, 84, 168)))
			end
			table.insert(self.links, link)
		end
	end

	for i = 1, if budget.toys >= 6 then 72 elseif budget.toys >= 5 then 44 else 24 do
		self.sparks[i] = piece(folder, Vector3.one * 0.5, CFrame.new(0, FLOOR - 20, 0), WHITE, true, 1)
	end

	-- the ceiling, with the hatch in it, and the light that falls through when it opens
	local half, middle = Cosmos.HatchSize / 2, Cosmos.Hatch
	for _, side in { -1, 1 } do
		piece(folder, Vector3.new(FAR * 1.1 - half, 4, FAR * 2.2), CFrame.new(side * (half + (FAR * 1.1 - half) / 2), middle.Y + 2, 0), BLACK, true)
		local deep = FAR * 1.1 - half
		piece(folder, Vector3.new(half * 2, 4, deep - side * middle.Z), CFrame.new(0, middle.Y + 2, middle.Z + side * (half + (deep - side * middle.Z) / 2)), BLACK, true)
	end
	for _, side in { -1, 1 } do
		table.insert(self.doors, piece(folder, Vector3.new(half, 3, half * 2), CFrame.new(side * half / 2, middle.Y + 1.5, middle.Z), BLACK, true))
	end
	self.beam = piece(folder, Vector3.new(half * 2 - 1, 240, half * 2 - 1), CFrame.new(middle - Vector3.new(0, 120, 0)), Color3.fromRGB(255, 244, 214), true, 1)
	self.glow = piece(folder, Vector3.new(half * 2, 1, half * 2), CFrame.new(middle + Vector3.new(0, 44, 0)), Color3.fromRGB(255, 246, 224), true, 1)

	self:update(0, 0)
	self:dim(0) -- colors the galaxy and the stars
	return self
end

export type Room = typeof(Cosmos.new(Instance.new("Folder"), Cosmos.Budgets.slow))

-- Which branches are lit: the ones that lead to an upgrade the player owns, and faintly the ones to
-- something they could buy.
function Cosmos.paint(self: Room, data: any)
	for _, link in self.links do
		local to = Prestige.get(link.to) :: any
		local state = Prestige.stateOf(data, to)
		local full = state == "owned"
		local half = not full and data.tree[link.from] == true
		link.lit = if full then 1 elseif half then 0.4 else 0
		for i in link.parts do
			self:bead(link, i, link.lit)
		end
	end
end

-- how one voxel of a branch looks when it is lit by `share`; above 1 it swells, as the light passes
function Cosmos.bead(_: Room, link: Link, i: number, share: number)
	local part = link.parts[i]
	local neon = share > 0.2
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = if share > 1 then link.color:Lerp(WHITE, share - 1) else Color3.fromRGB(98, 84, 168):Lerp(link.color, share)
	part.Size = Vector3.one * (0.55 + 0.35 * math.min(share, 1) + math.max(0, share - 1) * 0.9)
end

-- voxels rush together from all round to a place in the tree
function Cosmos.gather(self: Room, to: Vector3, color: Color3, seconds: number)
	self:launch(to, color, seconds, false, 13)
end

-- and burst out of it, toward the camera too
function Cosmos.burst(self: Room, from: Vector3, color: Color3, big: boolean)
	self:launch(from, color, if big then 1.3 else 0.95, true, if big then 34 else 20)
end

function Cosmos.launch(self: Room, at: Vector3, color: Color3, seconds: number, burst: boolean, reach: number)
	local now = os.clock()
	table.clear(self.flights)
	local count = #self.sparks
	for i, part in self.sparks do
		-- spread evenly over a ball, so every side has some
		local up = 1 - 2 * (i - 0.5) / count
		local round = i * 2.39996
		local flat = math.sqrt(1 - up * up)
		local way = Vector3.new(math.cos(round) * flat, up, math.sin(round) * flat * 0.6)
		local far = at + way * reach * (0.55 + (i * 7 % 10) / 20)
		part.Color = color:Lerp(WHITE, (i % 4) / 5)
		part.Transparency = 0
		self.flights[i] = {
			part = part, from = if burst then at + way * 2 else far, to = if burst then far else at + way * 1.4,
			turn = way * 7, size = 0.6 + (i % 5) * 0.22, start = now + (if burst then 0 else (i % 6) * 0.02), seconds = seconds * (0.75 + (i % 4) * 0.08), burst = burst,
		}
	end
end

local function fly(self: Room, now: number)
	local parts, frames = {}, {}
	for i, flight in self.flights do
		local t = math.clamp((now - flight.start) / flight.seconds, 0, 1)
		local at = flight.from:Lerp(flight.to, if flight.burst then Motion.out(t) else Motion.into(t))
		if flight.burst then
			at -= Vector3.new(0, 7 * t * t, 0)
		end
		table.insert(parts, flight.part)
		table.insert(frames, Cosmos.Origin * CFrame.new(at) * CFrame.Angles(flight.turn.X * t, flight.turn.Y * t, flight.turn.Z * t))
		flight.part.Size = Vector3.one * flight.size * (if flight.burst then 1 - t * t else 0.4 + 0.6 * math.min(1, t * 4))
		if t >= 1 then
			flight.part.Transparency = 1
			self.flights[i] = nil
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- one voxel of the galaxy in the color of the place it has drifted to
local function tint(self: Room, i: number)
	local spec = self.swirlAt[i]
	local share = (1 - (spec.start + self.flow) % 1) ^ 0.72
	self.swirl[i].Color = galaxyColor(share, spec.pick):Lerp(BLACK, math.min(1, 0.14 + share * 0.12 + self.dark * 0.8 + 0.2 * self.dark ^ 6))
end

local function twinkle(self: Room, i: number, now: number)
	local star = self.stars[i]
	local wave = 0.5 + 0.5 * math.sin(now * star.pace + star.phase)
	local color = star.color:Lerp(BLACK, 1 - (0.16 + 0.84 * wave * wave) * (1 - self.dark * 0.7))
	for _, part in star.parts do
		part.Color = color
	end
end

-- dims every light in the room: 0 is as it was, 1 is black
function Cosmos.dim(self: Room, amount: number)
	self.dark = amount
	local last = math.max(0, amount * 2 - 1) ^ 2 -- what shines through a dimmed room goes too, toward the end
	for _, entry in self.lights do
		entry.part.Color = entry.color:Lerp(BLACK, amount * (1 - entry.keep) + entry.keep * last)
	end
	for i in self.swirl do
		tint(self, i)
	end
	for i in self.stars do
		twinkle(self, i, self.lastDraw)
	end
end

-- the hatch: 0 is shut, and looks like the rest of the ceiling; 1 is open
function Cosmos.open(self: Room, amount: number)
	local half, middle = Cosmos.HatchSize / 2, Cosmos.Hatch
	for i, side in { -1, 1 } do
		local hinge = CFrame.new(side * half, middle.Y, middle.Z)
		self.doors[i].CFrame = Cosmos.Origin * hinge * CFrame.Angles(0, 0, side * amount * math.rad(96)) * CFrame.new(-side * half / 2, 1.5, 0)
	end
	(self.beam :: Part).Transparency = 1 - 0.13 * amount
	;(self.glow :: Part).Transparency = if amount > 0.01 then 0 else 1
end

local function drift(self: Room)
	local turned = Cosmos.Origin * DISC * CFrame.Angles(0, -self.angle, 0)
	for i, spec in self.swirlAt do
		local share = (1 - (spec.start + self.flow) % 1) ^ 0.72
		local angle = spec.arm + share * WIND + spec.loose * (0.34 - share * 0.16)
		local r = share * 205 + 5
		self.swirlNow[i] = turned * CFrame.new(math.cos(angle) * r, spec.lift * (1 - share), math.sin(angle) * r)
		-- it starts at the end of an arm from nothing, so nobody sees one appear
		local thin = share > THIN
		if thin or spec.thin then
			self.swirl[i].Size = Vector3.one * (spec.size * (if thin then math.max(0.02, (1 - share) / (1 - THIN)) else 1))
			spec.thin = thin
		end
	end
	Workspace:BulkMoveTo(self.swirl, self.swirlNow, Enum.BulkMoveMode.FireCFrameChanged)
	-- colors change so slowly that a few at a time are enough
	for _ = 1, math.ceil(#self.swirl / 30) do
		self.painted = self.painted % #self.swirl + 1
		tint(self, self.painted)
	end
end

local function climb(self: Room, now: number)
	for i, spec in self.towers do
		local t = (now * CLIMB + spec.phase) % 1
		-- from under the floor to inside the crown, so it is out of sight when it starts again
		self.beamNow[i] = Cosmos.Origin * spec.at * CFrame.new(0, -8 + t * (spec.high + 2), 0)
	end
	Workspace:BulkMoveTo(self.beams, self.beamNow, Enum.BulkMoveMode.FireCFrameChanged)
	local frames = {}
	for i = 1, #self.cubes, 2 do
		local at = Cosmos.Origin * self.cubeNow[i] * CFrame.new(0, math.sin(now * 0.9 + i) * 1.6, 0)
		frames[i] = at * CFrame.Angles(0.62, now * 0.8 + i, 0.78)
		frames[i + 1] = at * CFrame.Angles(-0.62, i - now * 0.5, 0.78)
	end
	Workspace:BulkMoveTo(self.cubes, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- everything that drifts. `step` is the shortest time between two drawings: slow devices skip some
function Cosmos.update(self: Room, now: number, dt: number, step: number?)
	fly(self, now)
	self.angle = (self.angle + dt * SPIN * self.speed) % (math.pi * 2)
	self.flow = (self.flow + dt * FLOW * self.speed) % 1
	self.speed += (1 - self.speed) * Motion.follow(1.1, dt)
	if step and now - self.lastDraw < step then
		return
	end
	self.lastDraw = now
	drift(self)
	climb(self, now)
	for _ = 1, math.min(TWINKLE, #self.stars) do
		self.twinkled = self.twinkled % #self.stars + 1
		twinkle(self, self.twinkled, now)
	end
	for i, rock in self.rockAt do
		local float = Vector3.new(math.sin(now * 0.21 + rock.sway) * 2, math.cos(now * 0.27 + rock.sway) * 2.4, 0)
		self.rockNow[i] = Cosmos.Origin * CFrame.new(rock.at + float) * CFrame.Angles(rock.turn.X * now, rock.turn.Y * now, rock.turn.Z * now)
	end
	Workspace:BulkMoveTo(self.rocks, self.rockNow, Enum.BulkMoveMode.FireCFrameChanged)
	for _, toy in self.toys do
		local spec, model, ring = toy.spec, toy.model, toy.ring
		local float = Vector3.new(0, math.sin(now * 0.5 + toy.phase) * 2.2, 0)
		local at = Cosmos.Origin * CFrame.new(spec.at + float) * CFrame.Angles(spec.tilt.X, spec.tilt.Y + math.sin(now * spec.turn + toy.phase) * 0.7, spec.tilt.Z)
		model:move(at * CFrame.new(0, -model.height / 2, 0))
		local round = at * CFrame.Angles(0.28, now * 0.35, 0.18)
		for k, offset in ring.at do
			ring.now[k] = round * offset
		end
		Workspace:BulkMoveTo(ring.parts, ring.now, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- destroys up to `count` things from the inside out, `top` itself last, and says how many are left to do
local function take(top: Instance, count: number, whole: boolean): number
	local inside = top:GetChildren()
	for i = #inside, 1, -1 do
		if count <= 0 then
			return 0
		end
		count = take(inside[i], count, true)
	end
	if whole and count > 0 then
		top:Destroy()
		count -= 1
	end
	return count
end

-- Takes the room down a little at a time, `count` things in one call, where nobody sees it any more.
-- A toy is hundreds of things, not one.
function Cosmos.shed(self: Room, count: number)
	for _, loop in self.loops do
		loop.stop()
	end
	table.clear(self.loops)
	take(self.folder, count, false)
end

function Cosmos.destroy(self: Room)
	for _, loop in self.loops do
		loop.stop()
	end
	self.folder:Destroy()
end

return Cosmos
