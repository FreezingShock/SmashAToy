-- Builds the arcade: one building with a central hall (spawn, belts, machines, shops) and six
-- player rooms, three a side. Every position comes from Shared/MapLayout.json, the same file the
-- three.js greybox walks (tools/greybox). Each room is a player's factory.
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Models.Catalog)
local ClawMachines = require(Shared.Models.ClawMachines)
local ClawSign = require(Shared.Models.Claws.Sign)
local Layout = require(Shared.MapLayout)
local Rarity = require(Shared.Rarity)
local Rooms = require(Shared.Rooms)
local Build = require(script.Parent.Build)
local ModelLoader = require(script.Parent.ModelLoader)

local World = {}

export type Plot = {
	index: number,
	level: number, -- room expansion, from 0; change it with World.setSize
	origin: CFrame, -- room centre on the floor; the door is toward +Z
	model: Model,
	owner: Player?,
	padCFrame: CFrame,
	padPosition: Vector3,
	spawnCFrame: CFrame, -- first visit: inside the room, facing the claw
	padSpawnCFrame: CFrame, -- first visit with a starter toy: facing the smash pad
	hallCFrame: CFrame, -- later visits: in the hall, facing your own door
	doorCFrame: CFrame, -- "My room" button: just inside the door
	machine: Model,
	clawSign: Model,
	vending: { Model },
	covers: Folder,
	toy: Folder,
	loose: Folder,
	trophies: Folder,
	decor: Folder,
	sign: TextLabel,
	prompts: { claw: ProximityPrompt, clawUp: ProximityPrompt, sell: ProximityPrompt, shop: ProximityPrompt },
}

export type Hall = {
	model: Model,
	spawn: CFrame,
	toolShop: ProximityPrompt,
	leaderboard: TextLabel,
	statue: CFrame,
}

local PAD_TOP = Layout.smashBay.padTop
local WALL = Layout.wall
local HEIGHT, THICK = WALL.height, WALL.thickness
local HALF = Layout.roomSize / 2
-- every room has its full-size lot on the map from the start, so nothing else ever moves
local LOT_W, LOT_D = Rooms.size(Rooms.MAX)
local HALL_HALF = Layout.hall.concourseHalfWidth

local SHOP_ICONS: { [string]: string } = {
	["shop-tools"] = "hammer",
	["shop-decor"] = "decorate",
	["shop-boosts"] = "potion_luck",
	["shop-exchange"] = "toys",
}

local COLORS: { [string]: Color3 } = {
	white = Color3.fromRGB(240, 240, 245),
	red = Color3.fromRGB(255, 85, 85),
	blue = Color3.fromRGB(85, 140, 255),
	gold = Color3.fromRGB(255, 180, 40),
	green = Color3.fromRGB(85, 230, 110),
	["light-purple"] = Color3.fromRGB(255, 100, 235),
	aqua = Color3.fromRGB(75, 225, 225),
	yellow = Color3.fromRGB(255, 232, 90),
}
local DARK = Color3.fromRGB(34, 36, 52)
local STEEL = Color3.fromRGB(154, 167, 184)
local WOOD = Color3.fromRGB(150, 104, 70)
local WALL_COLOR = Color3.fromRGB(46, 40, 88)
local WALL_TRIM = Color3.fromRGB(92, 66, 150)
local HALL_FLOOR = Color3.fromRGB(52, 54, 82)
local HALL_TILE = Color3.fromRGB(66, 62, 104)
local ROOM_FLOOR = Color3.fromRGB(206, 200, 220)
local ROOM_TILE = Color3.fromRGB(178, 170, 200)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- a part placed relative to `frame`; `extra` overrides any property
local function block(
	parent: Instance,
	frame: CFrame,
	name: string,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	extra: { [string]: any }?
): Part
	local props: { [string]: any } = { Name = name, Size = size, CFrame = frame * CFrame.new(offset), Color = color }
	for key, value in extra or {} do
		props[key] = value
	end
	return Build.part(parent, props)
end

local function light(part: BasePart, range: number, brightness: number?)
	local point = Instance.new("PointLight")
	point.Range = range
	point.Brightness = brightness or 1
	point.Color = part.Color
	point.Shadows = false
	point.Parent = part
end

-- every second tile of a floor, laid just above it
local function checker(parent: Instance, frame: CFrame, width: number, depth: number, color: Color3)
	local tile = 8
	local columns, rows = math.floor(width / tile), math.floor(depth / tile)
	for i = 0, columns - 1 do
		for j = 0, rows - 1 do
			if (i + j) % 2 == 0 then
				block(
					parent,
					frame,
					"Tile",
					Vector3.new(tile, 0.04, tile),
					Vector3.new((i - (columns - 1) / 2) * tile, 0.02, (j - (rows - 1) / 2) * tile),
					color,
					{ CanCollide = false, CanQuery = false, CastShadow = false }
				)
			end
		end
	end
end

local function itemFrame(origin: CFrame, item: any): CFrame
	return origin * CFrame.new(item.x, 0, item.z) * CFrame.Angles(0, math.rad(item.yaw), 0)
end

local function item(list: { any }, id: string): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	error(`MapLayout.json has no item {id}`)
end

-- where a room fixture stands at an expansion level
local function fixtureFrame(origin: CFrame, spec: any, level: number): CFrame
	local x, z = Rooms.position(spec, level)
	return origin * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
end

-- where a fixture of MapLayout.items (claw, sell, a rarity) stands in this room right now
function World.itemCFrame(plot: any, id: string): CFrame
	return fixtureFrame(plot.origin, item(Layout.items, id), plot.level)
end

-- a catalogued model, with shadows off on its small trim to keep the draw cost down
local function spawnModel(parent: Instance, id: string, at: CFrame): Model
	local model = ModelLoader.spawn(parent, id, at)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and math.max(part.Size.X, part.Size.Y, part.Size.Z) < 2 then
			part.CastShadow = false
		end
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return model
end

-- rooms ---------------------------------------------------------------------

-- the door wall and sign: the same at every size, as wide as the whole lot
local function buildFront(model: Model, origin: CFrame, accent: Color3): TextLabel
	local front = folder(model, "Front")
	local function part(name, size, offset, color, extra)
		return block(front, origin, name, size, offset, color, extra)
	end
	local door = Layout.door
	local side = LOT_W / 2 + THICK - door.width / 2
	local z = HALF + THICK / 2
	for _, sx in { -1, 1 } do
		part("FrontWall", Vector3.new(side, HEIGHT, THICK), Vector3.new(sx * (door.width / 2 + side / 2), HEIGHT / 2, z), WALL_COLOR)
		part("Jamb", Vector3.new(0.6, door.height, 1.4), Vector3.new(sx * (door.width / 2 + 0.3), door.height / 2, z), accent, NEON)
	end
	part("Lintel", Vector3.new(door.width, HEIGHT - door.height, THICK), Vector3.new(0, door.height + (HEIGHT - door.height) / 2, z), WALL_TRIM)
	part("LintelGlow", Vector3.new(door.width + 1.2, 0.5, 1.4), Vector3.new(0, door.height, z), accent, NEON)
	-- the ground behind the walls, seen only from above until the room grows over it
	part("Lot", Vector3.new(LOT_W + 2 * THICK, 0.8, LOT_D), Vector3.new(0, -0.65, HALF - LOT_D / 2), DARK)

	-- the sign faces the hall
	local board = part("Sign", Vector3.new(30, 6, 0.4), Vector3.new(0, door.height + 5, HALF + THICK + 0.25), DARK)
	local sign = Build.label(board, "OPEN FACTORY", accent)
	Build.icon(board, sign, "room")
	return sign
end

-- floor, back and side walls and lamps, rebuilt whenever the room grows
local function buildShell(shell: Folder, origin: CFrame, accent: Color3, level: number)
	local function part(name, size, offset, color, extra)
		return block(shell, origin, name, size, offset, color, extra)
	end
	local width, depth = Rooms.size(level)
	local edge, back = Rooms.bounds(level)
	local middle = (back + HALF) / 2
	local centre = origin * CFrame.new(0, 0, middle)
	part("Floor", Vector3.new(width, 1, depth), Vector3.new(0, -0.5, middle), ROOM_FLOOR)
	checker(shell, centre, width, depth, ROOM_TILE)

	part("BackWall", Vector3.new(width + 2 * THICK, HEIGHT, THICK), Vector3.new(0, HEIGHT / 2, back - THICK / 2), WALL_COLOR)
	for _, sx in { -1, 1 } do
		part("SideWall", Vector3.new(THICK, HEIGHT, depth), Vector3.new(sx * (edge + THICK / 2), HEIGHT / 2, middle), WALL_COLOR)
		-- neon lines high on the side walls
		part("Glow", Vector3.new(0.2, 0.6, depth), Vector3.new(sx * (edge - 0.1), 20, middle), accent, NEON)
	end
	part("Glow", Vector3.new(width, 0.6, 0.2), Vector3.new(0, 20, back + 0.1), accent, NEON)

	for _, z in { middle + depth / 4, middle - depth / 4 } do
		for _, sx in { -width / 4, width / 4 } do
			local lamp = part("Lamp", Vector3.new(4, 0.4, 4), Vector3.new(sx, HEIGHT - 2, z), Color3.fromRGB(255, 244, 220), {
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			})
			light(lamp, 52, 0.7)
		end
	end
end

local function buildBay(model: Model, origin: CFrame, accent: Color3): (CFrame, Vector3)
	local bay = Layout.smashBay
	local frame = origin * CFrame.new(bay.x, 0, bay.z)
	local pad = folder(model, "Bay")
	local function part(name, size, offset, color, extra)
		return block(pad, frame, name, size, offset, color, extra)
	end
	local edge = bay.size / 2
	for _, s in { -1, 1 } do
		part("Line", Vector3.new(bay.size, 0.06, 0.5), Vector3.new(0, 0.07, s * edge), accent, NEON)
		part("Line", Vector3.new(0.5, 0.06, bay.size), Vector3.new(s * edge, 0.07, 0), accent, NEON)
	end
	part("PadBase", Vector3.new(bay.padSize, PAD_TOP - 0.2, bay.padSize), Vector3.new(0, (PAD_TOP - 0.2) / 2, 0), DARK)
	part("PadTop", Vector3.new(bay.padSize - 1.4, 0.2, bay.padSize - 1.4), Vector3.new(0, PAD_TOP - 0.1, 0), Color3.fromRGB(110, 114, 132), {
		Material = Enum.Material.DiamondPlate,
	})
	local corner = bay.padSize / 2 - 0.6
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part("Hazard", Vector3.new(1.4, PAD_TOP, 1.4), Vector3.new(sx * corner, PAD_TOP / 2 + 0.01, sz * corner), Color3.fromRGB(255, 196, 61))
		end
	end
	-- invisible: keeps loose parts near the pad, players walk through (collision groups)
	for _, spec in {
		{ Vector3.new(bay.fenceW, bay.fenceH, 1), Vector3.new(0, bay.fenceH / 2, -bay.fenceD / 2) },
		{ Vector3.new(bay.fenceW, bay.fenceH, 1), Vector3.new(0, bay.fenceH / 2, bay.fenceD / 2) },
		{ Vector3.new(1, bay.fenceH, bay.fenceD), Vector3.new(-bay.fenceW / 2, bay.fenceH / 2, 0) },
		{ Vector3.new(1, bay.fenceH, bay.fenceD), Vector3.new(bay.fenceW / 2, bay.fenceH / 2, 0) },
	} do
		part("DebrisFence", spec[1] :: Vector3, spec[2] :: Vector3, accent, {
			Transparency = 1,
			CanQuery = false,
			CollisionGroup = "Fence",
		})
	end
	-- toys face -Z in their data, so the pad is turned to face the door
	return frame * CFrame.new(0, PAD_TOP, 0) * CFrame.Angles(0, math.pi, 0), (frame * CFrame.new(0, PAD_TOP, 0)).Position
end

local function buildCounter(model: Model, origin: CFrame, accent: Color3): ProximityPrompt
	local frame = itemFrame(origin, item(Layout.items, "sell"))
	local counter = folder(model, "Sell")
	local function part(name, size, offset, color, extra)
		return block(counter, frame, name, size, offset, color, extra)
	end
	part("Counter", Vector3.new(10, 3.4, 4), Vector3.new(0, 1.7, 0), WOOD, { Material = Enum.Material.WoodPlanks })
	part("CounterTop", Vector3.new(10.6, 0.4, 4.6), Vector3.new(0, 3.6, 0), DARK)
	part("BuyerBody", Vector3.new(2.6, 3, 1.4), Vector3.new(0, 4.4, -3.4), Color3.fromRGB(70, 150, 110))
	part("BuyerHead", Vector3.new(1.8, 1.8, 1.8), Vector3.new(0, 6.8, -3.4), Color3.fromRGB(245, 205, 160))
	part("BuyerCap", Vector3.new(2.1, 0.5, 2.1), Vector3.new(0, 7.9, -3.4), accent)
	for _, sx in { -0.4, 0.4 } do
		part("Eye", Vector3.new(0.25, 0.25, 0.1), Vector3.new(sx, 7, -2.5), DARK)
	end
	for _, sx in { -4.5, 4.5 } do
		part("Post", Vector3.new(0.4, 11, 0.4), Vector3.new(sx, 5.5, -4), DARK)
	end
	local board = part("SellSign", Vector3.new(9.4, 2.2, 0.4), Vector3.new(0, 10.5, -3.9), DARK)
	Build.icon(board, Build.label(board, "SELL PARTS", Color3.fromRGB(120, 230, 140)), "deal")
	local point = part("SellPoint", Vector3.new(1, 1, 1), Vector3.new(0, 3, 2.6), DARK, { Transparency = 1, CanCollide = false })
	return Build.prompt(point, "Sell", "Sell bag", "Parts buyer")
end

local function buildBoard(model: Model, origin: CFrame, accent: Color3): ProximityPrompt
	local frame = itemFrame(origin, item(Layout.items, "upgrades"))
	local upgrades = folder(model, "Upgrades")
	local function part(name, size, offset, color, extra)
		return block(upgrades, frame, name, size, offset, color, extra)
	end
	local board = part("UpgradeBoard", Vector3.new(10, 7, 0.6), Vector3.new(0, 5.5, 0), DARK)
	Build.icon(board, Build.label(board, "UPGRADES", accent), "up")
	for _, sx in { -4, 4 } do
		part("BoardLeg", Vector3.new(0.6, 2, 0.6), Vector3.new(sx, 1, 0), DARK)
	end
	local point = part("ShopPoint", Vector3.new(1, 1, 1), Vector3.new(0, 3, 1.6), DARK, { Transparency = 1, CanCollide = false })
	return Build.prompt(point, "Shop", "Browse", "Upgrades")
end

local function buildShelves(shelves: Folder, origin: CFrame, level: number)
	local spec = item(Layout.items, "trophies")
	local frame = fixtureFrame(origin, spec, level)
	local width = Rooms.shelfWidth(spec, level)
	for _, y in { 3, 7, 11 } do
		block(shelves, frame, "Shelf", Vector3.new(width, 0.4, spec.d + 1), Vector3.new(0, y, 0), WOOD, {
			Material = Enum.Material.WoodPlanks,
		})
	end
	for x = -width / 2, width / 2, 12 do
		block(shelves, frame, "ShelfPost", Vector3.new(0.6, spec.h + 1, spec.d), Vector3.new(x, (spec.h + 1) / 2, 0), DARK)
	end
	local board = block(shelves, frame, "ShelfSign", Vector3.new(20, 2.4, 0.3), Vector3.new(0, spec.h + 3, -0.8), DARK)
	Build.icon(board, Build.label(board, "TOY COLLECTION", Color3.fromRGB(255, 196, 61)), "trophy")
end

-- where trophy number `i` (from 1) stands, or nil when the shelves are full
function World.trophyCFrame(plot: Plot, i: number): CFrame?
	local spec = item(Layout.items, "trophies")
	local width = Rooms.shelfWidth(spec, plot.level)
	local perRow, rows = math.floor(width / 6), 3 -- two toys in each 12-stud bay between posts
	if i > perRow * rows then
		return nil
	end
	local column, row = (i - 1) % perRow, (i - 1) // perRow
	local along = -width / 2 + 3 + column * 6
	local frame = fixtureFrame(plot.origin, spec, plot.level)
	return frame * CFrame.new(along, 3.2 + row * 4, 0) * CFrame.Angles(0, math.pi, 0)
end

local function buildPlot(root: Folder, index: number): Plot
	local room = Layout.rooms[index]
	local origin = CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0)
	local accent = COLORS[room.color]
	local model = Build.model(root, "Plot" .. index)

	local sign = buildFront(model, origin, accent)
	local shell = folder(model, "Shell")
	buildShell(shell, origin, accent, 0)

	-- the claw machine: its owner's client moves the claw and shows the toys in it
	local clawItem = item(Layout.items, "claw")
	local clawAt = itemFrame(origin, clawItem)
	local machine = spawnModel(model, "claw_machine", clawAt)
	machine.Name = "ClawMachine"
	machine:SetAttribute("Origin", clawAt)
	local clawPoint = machine:FindFirstChild("PromptPoint", true) :: BasePart
	local clawPrompt = Build.prompt(clawPoint, "Claw", "Play", "Claw machine")
	local signAt = itemFrame(origin, item(Layout.items, "claw-sign"))
	local clawSign = spawnModel(model, "claw_sign", signAt)
	clawSign.Name = "ClawSign"
	clawSign:SetAttribute("Origin", signAt)
	local upPrompt = Build.prompt(clawSign:FindFirstChild("PromptPoint", true) :: BasePart, "ClawUpgrade", "Upgrade", "Claw machine")
	upPrompt.HoldDuration = 0.5 -- it spends coins, so a stray tap does nothing

	-- the seven rarity machines stand along the back and left walls
	local vending = {}
	local row = folder(model, "Vending")
	for i, rarity in Rarity.Order do
		local first = Catalog.vending(rarity)[1]
		if first then
			vending[i] = spawnModel(row, first.id, itemFrame(origin, item(Layout.items, string.lower(rarity))))
		end
	end

	local padCFrame, padPosition = buildBay(model, origin, accent)
	local sellPrompt = buildCounter(model, origin, accent)
	local shopPrompt = buildBoard(model, origin, accent)
	local shelves = folder(model, "Shelves")
	buildShelves(shelves, origin, 0)

	local function standing(x: number, z: number, lookAt: Vector3): CFrame
		local position = (origin * CFrame.new(x, 3.5, z)).Position
		return CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z))
	end
	local start = Layout.firstSpawn
	local zSide = if room.z < 0 then -1 else 1
	local hallAt = Vector3.new(room.x / 8, 3.5, zSide * 8)
	local doorAt = (origin * CFrame.new(0, 3.5, HALF)).Position

	return {
		index = index,
		level = 0,
		origin = origin,
		model = model,
		owner = nil,
		padCFrame = padCFrame,
		padPosition = padPosition,
		spawnCFrame = standing(start.x, start.z, clawAt.Position),
		padSpawnCFrame = standing(start.x, start.z, padPosition),
		hallCFrame = CFrame.lookAt(hallAt, doorAt),
		doorCFrame = standing(0, HALF - 8, (origin * CFrame.new(0, 0, 0)).Position),
		machine = machine,
		clawSign = clawSign,
		vending = vending,
		covers = folder(model, "Covers"),
		toy = folder(model, "Toy"),
		loose = folder(model, "Loose"),
		trophies = folder(model, "Trophies"),
		decor = folder(model, "Decor"),
		sign = sign,
		prompts = { claw = clawPrompt, clawUp = upPrompt, sell = sellPrompt, shop = shopPrompt },
	}
end

-- builds the claw machine as one rarity's machine at one stage
function World.skinClaw(plot: Plot, rarity: string, stage: number)
	local id = ClawMachines.id(rarity, stage)
	if plot.machine:GetAttribute("Look") == id then
		return
	end
	ModelLoader.dress(plot.machine, ClawMachines.parts(rarity, stage), plot.machine:GetAttribute("Origin"), id)
	plot.machine:SetAttribute("Rarity", rarity)
	plot.machine:SetAttribute("Stage", stage)
	plot.machine:SetAttribute("Look", id) -- last: clients look at the new parts when it changes
end

-- shows how far the claw machine is on the sign beside it
function World.setClawSign(plot: Plot, progress: ClawSign.Progress)
	local here, _, price = ClawSign.words(progress)
	local key = `{here} {price}`
	if plot.clawSign:GetAttribute("Look") == key then
		return
	end
	ModelLoader.dress(plot.clawSign, ClawSign.parts(progress), plot.clawSign:GetAttribute("Origin"))
	plot.clawSign:SetAttribute("Look", key)
	plot.prompts.clawUp.ObjectText = if progress.cost then `Claw machine: {price:lower()}` else "Claw machine: top stage"
end

-- moves the walls out to an expansion level, and everything standing against them
function World.setSize(plot: Plot, level: number)
	level = Rooms.clamp(level)
	if plot.level == level then
		return
	end
	local old = plot.level
	plot.level = level
	local accent = COLORS[Layout.rooms[plot.index].color]
	local shell = plot.model:FindFirstChild("Shell") :: Folder
	shell:ClearAllChildren()
	buildShell(shell, plot.origin, accent, level)
	local shelves = plot.model:FindFirstChild("Shelves") :: Folder
	shelves:ClearAllChildren()
	buildShelves(shelves, plot.origin, level)

	local function move(model: Model, spec: any)
		local shift = fixtureFrame(plot.origin, spec, level) * fixtureFrame(plot.origin, spec, old):Inverse()
		model:PivotTo(shift * model:GetPivot())
	end
	move(plot.machine, item(Layout.items, "claw"))
	plot.machine:SetAttribute("Origin", World.itemCFrame(plot, "claw"))
	move(plot.clawSign, item(Layout.items, "claw-sign"))
	plot.clawSign:SetAttribute("Origin", World.itemCFrame(plot, "claw-sign"))
	for i, rarity in Rarity.Order do
		if plot.vending[i] then
			move(plot.vending[i], item(Layout.items, string.lower(rarity)))
		end
	end
	-- covers and decorations are placed from the walls, so the next refresh rebuilds them
	plot.covers:SetAttribute("Tier", nil)
	plot.covers:ClearAllChildren()
	plot.decor:SetAttribute("Stage", nil)
	plot.decor:ClearAllChildren()
	plot.model:SetAttribute("Expansion", level)
end

-- rarities above `tier` stand under dark covers; pass nil to uncover everything
function World.setUnlocked(plot: Plot, tier: number?)
	if plot.covers:GetAttribute("Tier") == tier then
		return
	end
	plot.covers:SetAttribute("Tier", tier)
	plot.covers:ClearAllChildren()
	-- a covered machine cannot be looked at, so the codex does not count it
	for i, model in plot.vending do
		model:SetAttribute("Covered", tier ~= nil and i > tier)
	end
	if not tier then
		return
	end
	for i, rarity in Rarity.Order do
		if i > tier and plot.vending[i] then
			local spec = item(Layout.items, string.lower(rarity))
			local frame = fixtureFrame(plot.origin, spec, plot.level)
			local cover = block(plot.covers, frame, "Cover", Vector3.new(spec.w + 0.4, spec.h + 0.4, spec.d + 0.8), Vector3.new(0, (spec.h + 0.4) / 2, 0), Color3.fromRGB(24, 22, 38), {
				Material = Enum.Material.Fabric,
			})
			local c = Rarity.Info[rarity].color
			local plate = block(plot.covers, frame, "CoverSign", Vector3.new(spec.w - 1, 3, 0.2), Vector3.new(0, 8, cover.Size.Z / 2 + 0.1), DARK)
			Build.icon(plate, Build.label(plate, `{string.upper(rarity)}\nLOCKED`, Color3.fromRGB(c[1], c[2], c[3])), "lock")
		end
	end
end

-- decorations added as the factory grows (stage 0 to 4)
function World.setStage(plot: Plot, stage: number)
	if plot.decor:GetAttribute("Stage") == stage then
		return
	end
	plot.decor:SetAttribute("Stage", stage)
	plot.decor:ClearAllChildren()
	local accent = COLORS[Layout.rooms[plot.index].color]
	local function piece(size: Vector3, x: number, y: number, z: number, color: Color3, extra: { [string]: any }?): Part
		return block(plot.decor, plot.origin, "Decor", size, Vector3.new(x, y, z), color, extra)
	end
	local edge, back = Rooms.bounds(plot.level)
	local width, depth = Rooms.size(plot.level)
	if stage >= 1 then -- lamp posts in the corners
		for _, x in { 3 - edge, edge - 3 } do
			for _, z in { back + 3, HALF - 3 } do
				piece(Vector3.new(0.6, 10, 0.6), x, 5, z, DARK)
				local bulb = piece(Vector3.new(1.8, 1.8, 1.8), x, 10.6, z, Color3.fromRGB(255, 236, 170), {
					Shape = Enum.PartType.Ball,
					Material = Enum.Material.Neon,
				})
				light(bulb, 18)
			end
		end
	end
	if stage >= 2 then -- conveyor behind the sell counter, with crates
		local sell = item(Layout.items, "sell")
		local x, z = sell.x, sell.z - 14
		piece(Vector3.new(2.4, 0.6, 9), x, 1.6, z, DARK)
		for dz = -3, 3, 2 do
			piece(Vector3.new(2.4, 0.2, 0.3), x, 2, z + dz, STEEL, NEON)
		end
		for i, dz in { -3, 0, 3 } do
			piece(Vector3.new(1.4, 1.4, 1.4), x, 2.7, z + dz, if i == 2 then accent else Color3.fromRGB(176, 130, 80))
		end
	end
	if stage >= 3 then -- neon trim
		for _, x in { 0.2 - edge, edge - 0.2 } do
			piece(Vector3.new(0.3, 0.5, depth - 2), x, 1, (back + HALF) / 2, accent, NEON)
		end
		piece(Vector3.new(width - 2, 0.5, 0.3), 0, 1, back + 0.2, accent, NEON)
		for _, x in { -7, 7 } do
			piece(Vector3.new(0.5, 0.08, 21), x, 0.09, HALF - 11, accent, NEON)
		end
	end
	if stage >= 4 then -- golden arch inside the door
		local gold = { Material = Enum.Material.Foil }
		for _, x in { -9.5, 9.5 } do
			piece(Vector3.new(2, 16, 2), x, 8, HALF - 3, Color3.fromRGB(255, 200, 60), gold)
		end
		local top = piece(Vector3.new(21, 3, 2), 0, 17.5, HALF - 3, Color3.fromRGB(255, 200, 60), gold)
		top.CFrame *= CFrame.Angles(0, math.pi, 0)
		Build.label(top, "SMASH A TOY", DARK)
	end
end

-- the hall ------------------------------------------------------------------

local function buildShop(hall: Model, spec: any): Folder
	local frame = itemFrame(CFrame.identity, spec)
	local shop = folder(hall, spec.id)
	local accent = COLORS[spec.color]
	local w, d, h = spec.w, spec.d, spec.h
	local function part(name, size, offset, color, extra)
		return block(shop, frame, name, size, offset, color, extra)
	end
	part("Counter", Vector3.new(w, 3.4, 3), Vector3.new(0, 1.7, d / 2 - 1.5), WOOD, { Material = Enum.Material.WoodPlanks })
	part("CounterGlow", Vector3.new(w, 0.3, 0.2), Vector3.new(0, 3, d / 2 + 0.1), accent, NEON)
	part("BackWall", Vector3.new(w, h, 1), Vector3.new(0, h / 2, -d / 2 + 0.5), WALL_TRIM)
	for _, sx in { -1, 1 } do
		part("Post", Vector3.new(1, h, 1), Vector3.new(sx * (w / 2 - 0.5), h / 2, d / 2 - 0.5), DARK)
	end
	part("Roof", Vector3.new(w + 1, 1, d + 1), Vector3.new(0, h + 0.5, 0), accent)
	-- striped awning
	for i = 0, 9 do
		part("Awning", Vector3.new(w / 10, 1.2, 0.3), Vector3.new((i - 4.5) * w / 10, h - 0.6, d / 2 + 0.4), if i % 2 == 0 then accent else COLORS.white, { CanCollide = false })
	end
	for _, y in { 5, 8 } do
		part("Shelf", Vector3.new(w - 3, 0.3, 1.6), Vector3.new(0, y, -d / 2 + 1.8), DARK)
		for i = -3, 3 do
			part("Stock", Vector3.new(1.3, 1.3, 1.3), Vector3.new(i * 2.3, y + 0.85, -d / 2 + 1.8), if (i + y) % 2 == 0 then accent else STEEL, { CastShadow = false })
		end
	end
	part("Keeper", Vector3.new(2.6, 3, 1.4), Vector3.new(0, 4, 0), accent)
	part("KeeperHead", Vector3.new(1.8, 1.8, 1.8), Vector3.new(0, 6.4, 0), Color3.fromRGB(245, 205, 160))
	for _, sx in { -0.4, 0.4 } do
		part("Eye", Vector3.new(0.25, 0.25, 0.1), Vector3.new(sx, 6.6, 0.95), DARK)
	end
	local board = part("ShopSign", Vector3.new(w - 2, 3, 0.4), Vector3.new(0, h + 2.6, d / 2 - 0.5), DARK)
	local name = Build.label(board, string.upper(spec.label), accent)
	if SHOP_ICONS[spec.id] then
		Build.icon(board, name, SHOP_ICONS[spec.id])
	end
	return shop
end

local function buildDrum(hall: Model, spec: any)
	local frame = itemFrame(CFrame.identity, spec)
	local drum = folder(hall, "PrizeDrum")
	block(drum, frame, "Base", Vector3.new(spec.w, 2, spec.d), Vector3.new(0, 1, 0), DARK)
	for _, sx in { -1, 1 } do
		block(drum, frame, "Arm", Vector3.new(1, 8, 2), Vector3.new(sx * 4, 6, 0), STEEL, { Material = Enum.Material.Metal })
	end
	block(drum, frame, "Wheel", Vector3.new(6, 9, 9), Vector3.new(0, 8, 0), COLORS.gold, { Shape = Enum.PartType.Cylinder })
	local rim = { COLORS.red, COLORS.blue, COLORS.green, COLORS["light-purple"], COLORS.aqua, COLORS.yellow }
	for i = 0, 11 do
		local angle = i / 12 * math.pi * 2
		block(drum, frame, "Peg", Vector3.new(6.4, 1, 1), Vector3.new(0, 8 + math.sin(angle) * 4.6, math.cos(angle) * 4.6), rim[i % #rim + 1], NEON)
	end
	-- readable from the spawn side (-X)
	local sign = block(drum, CFrame.new(spec.x - 6, 0, spec.z) * CFrame.Angles(0, -math.pi / 2, 0), "DrumSign", Vector3.new(12, 3, 0.4), Vector3.new(0, 15, 0), DARK)
	Build.icon(sign, Build.label(sign, "PRIZE DRUM\nSOON", COLORS.gold), "drum")
end

local function buildBelt(hall: Model, belt: any)
	local belts = hall:FindFirstChild("Belts") or folder(hall, "Belts")
	local length, middle = belt.x1 - belt.x0, (belt.x0 + belt.x1) / 2
	local frame = CFrame.new(middle, 0, belt.z)
	local surface = block(belts, frame, "Belt", Vector3.new(length, 0.2, belt.width), Vector3.new(0, 0.1, 0), Color3.fromRGB(26, 27, 36), {
		Material = Enum.Material.DiamondPlate,
	})
	-- an anchored part with a velocity carries whoever stands on it
	surface.AssemblyLinearVelocity = Vector3.new(belt.dir * belt.speed, 0, 0)
	for _, s in { -1, 1 } do
		block(belts, frame, "Rail", Vector3.new(length, 0.4, 0.5), Vector3.new(0, 0.2, s * (belt.width / 2 + 0.25)), COLORS.yellow, NEON)
	end
end

local function buildHall(root: Folder): Hall
	local hall = Build.model(root, "Hall")
	local maxX = Layout.hall.maxX
	local rooms = Layout.rooms
	local zEdge = math.abs(rooms[1].z) - HALF + LOT_D + THICK
	local roomEdge = math.abs(rooms[1].x) + LOT_W / 2 + THICK
	local at = CFrame.identity
	local function part(name, size, offset, color, extra)
		return block(hall, at, name, size, offset, color, extra)
	end

	part("Floor", Vector3.new((maxX + THICK) * 2, 1, HALL_HALF * 2), Vector3.new(0, -0.5, 0), HALL_FLOOR)
	checker(hall, at, maxX * 2, HALL_HALF * 2, HALL_TILE)
	for _, s in { -1, 1 } do
		-- floor under the doorways and between the rooms
		part("Floor", Vector3.new(roomEdge * 2, 0.9, zEdge - HALL_HALF), Vector3.new(0, -0.55, s * (HALL_HALF + zEdge) / 2), HALL_FLOOR)
		part("EndWall", Vector3.new(THICK, HEIGHT, HALL_HALF * 2), Vector3.new(s * (maxX + THICK / 2), HEIGHT / 2, 0), WALL_COLOR)
		part("EndGlow", Vector3.new(0.3, 0.6, HALL_HALF * 2), Vector3.new(s * (maxX - 0.15), 20, 0), COLORS["light-purple"], NEON)
		-- close the hall where it runs past the end rooms
		local len = maxX - roomEdge
		for _, sz in { -1, 1 } do
			part("Wall", Vector3.new(len + THICK, HEIGHT, THICK), Vector3.new(s * (roomEdge + len / 2), HEIGHT / 2, sz * (HALL_HALF + THICK / 2)), WALL_COLOR)
		end
		-- and the slivers between neighbouring rooms
		for i = 1, 2 do
			local x = (rooms[i].x + rooms[i + 1].x) / 2
			local gap = math.abs(rooms[i + 1].x - rooms[i].x) - LOT_W - 2 * THICK
			part("Filler", Vector3.new(gap, HEIGHT, zEdge - HALL_HALF), Vector3.new(x, HEIGHT / 2, s * (HALL_HALF + zEdge) / 2), WALL_TRIM)
		end
	end
	-- open roof beams, so the camera never snaps inward
	for x = -maxX + 4, maxX - 4, 36 do
		part("Beam", Vector3.new(1.5, 1.5, zEdge * 2), Vector3.new(x, HEIGHT + 2, 0), DARK, { CanCollide = false, CanQuery = false, CastShadow = false })
		for _, z in { -24, 24 } do
			local lamp = part("Lamp", Vector3.new(5, 0.4, 5), Vector3.new(x, HEIGHT + 1, z), Color3.fromRGB(230, 225, 255), {
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
			light(lamp, 50, 0.8)
		end
	end

	-- entry facade at the west end, leaderboard at the east end
	local west = CFrame.new(-maxX, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	for _, x in { -16, 16 } do
		block(hall, west, "EntryPillar", Vector3.new(3, 18, 3), Vector3.new(x, 9, 1.5), WALL_TRIM)
		block(hall, west, "PillarGlow", Vector3.new(0.6, 18, 0.2), Vector3.new(x, 9, 3.1), COLORS.aqua, NEON)
	end
	local name = block(hall, west, "Welcome", Vector3.new(35, 7, 1), Vector3.new(0, 20, 2), DARK)
	Build.label(name, "SMASH A TOY", COLORS.yellow)
	local doors = block(hall, west, "EntryDoors", Vector3.new(29, 17, 0.4), Vector3.new(0, 8.5, 0.3), Color3.fromRGB(90, 170, 220), {
		Material = Enum.Material.Glass,
	})
	Build.label(doors, "ARCADE", COLORS.white)

	local east = CFrame.new(maxX, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	block(hall, east, "BoardFrame", Vector3.new(42, 18, 0.6), Vector3.new(0, 13, 0.4), COLORS.gold)
	local board = block(hall, east, "Leaderboard", Vector3.new(40, 16, 0.4), Vector3.new(0, 13, 0.9), DARK)
	local leaderboard = Build.label(board, "RICHEST SMASHERS", COLORS.gold)
	Build.icon(board, leaderboard, "trophy")

	-- the hall's own machines, not open yet: each one shows off a rarity cabinet
	local machines = folder(hall, "Machines")
	local n = 0
	for _, spec in Layout.hallItems do
		if spec.kind == "machine" then
			n += 1
			local rarity = Rarity.Order[(n - 1) % #Rarity.Order + 1]
			local frame = itemFrame(at, spec)
			local first = Catalog.vending(rarity)[1]
			if first then
				spawnModel(machines, first.id, frame)
			end
			local plate = block(machines, frame, "MachineName", Vector3.new(8, 2, 0.3), Vector3.new(0, spec.h + 1, 2), DARK)
			Build.label(plate, `{string.upper(spec.label)} - SOON`, COLORS.yellow)
		end
	end

	local toolShop
	for _, spec in Layout.hallItems do
		if spec.kind == "shop" then
			local shop = buildShop(hall, spec)
			if spec.id == "shop-tools" then
				local point = block(shop, itemFrame(at, spec), "ToolShopPoint", Vector3.new(1, 1, 1), Vector3.new(0, 3, spec.d / 2 + 1), DARK, {
					Transparency = 1,
					CanCollide = false,
				})
				toolShop = Build.prompt(point, "ToolShop", "Browse", "Tool shop")
			else
				local soon = block(shop, itemFrame(at, spec), "Soon", Vector3.new(7, 1.6, 0.2), Vector3.new(0, 1.8, spec.d / 2 + 0.1), DARK)
				Build.label(soon, "OPENING SOON", COLORS.white)
			end
		elseif spec.kind == "drum" then
			buildDrum(hall, spec)
		elseif spec.kind == "bench" then
			local frame = itemFrame(at, spec)
			block(hall, frame, "Bench", Vector3.new(spec.w, 0.5, spec.d), Vector3.new(0, spec.h - 0.25, 0), WOOD, { Material = Enum.Material.WoodPlanks })
			block(hall, frame, "BenchBase", Vector3.new(spec.w - 1, spec.h - 0.5, spec.d - 1), Vector3.new(0, (spec.h - 0.5) / 2, 0), DARK)
		end
	end

	local statueSpec = item(Layout.hallItems, "statue")
	local statueFrame = itemFrame(at, statueSpec)
	block(hall, statueFrame, "Plinth", Vector3.new(statueSpec.w, 3, statueSpec.d), Vector3.new(0, 1.5, 0), WALL_TRIM, {
		Material = Enum.Material.Marble,
	})
	block(hall, statueFrame, "PlinthGlow", Vector3.new(statueSpec.w + 0.4, 0.4, statueSpec.d + 0.4), Vector3.new(0, 3, 0), COLORS.gold, NEON)

	for _, belt in Layout.belts do
		buildBelt(hall, belt)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Size = Vector3.new(Layout.atrium.spawnSize, 0.2, Layout.atrium.spawnSize)
	spawn.CFrame = CFrame.new(0, 0.15, 0)
	spawn.Color = COLORS.aqua
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.4
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = hall

	return {
		model = hall,
		spawn = spawn.CFrame + Vector3.new(0, 3.5, 0),
		toolShop = assert(toolShop, "MapLayout.json has no shop-tools"),
		leaderboard = leaderboard,
		-- toys face -Z in their data; the statue looks back toward spawn (-X)
		statue = statueFrame * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, math.pi / 2, 0),
	}
end

function World.build(): ({ Plot }, Hall)
	PhysicsService:RegisterCollisionGroup("Debris")
	PhysicsService:RegisterCollisionGroup("Players")
	PhysicsService:RegisterCollisionGroup("Fence")
	PhysicsService:RegisterCollisionGroup("Toy")
	-- loose parts fall through the toy, so none can come to rest out of reach on top of it
	PhysicsService:CollisionGroupSetCollidable("Debris", "Toy", false)
	PhysicsService:CollisionGroupSetCollidable("Debris", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("Fence", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("Fence", "Default", false)

	-- the Studio baseplate would z-fight with the floors
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local default = Workspace:FindFirstChildOfClass("SpawnLocation")
	if default then
		default:Destroy()
	end

	-- raised ambient light keeps the dark palette readable on phones
	Lighting.Ambient = Color3.fromRGB(118, 110, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 122, 160)

	local root = folder(Workspace, "Factories")
	local hall = buildHall(root)
	local plots = {}
	for i = 1, #Layout.rooms do
		plots[i] = buildPlot(root, i)
	end
	return plots, hall
end

return World
