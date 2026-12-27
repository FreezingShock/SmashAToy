-- Builds the arcade: one building with a central hall (spawn, belts, machines, shops) and six
-- player rooms, three a side. Every position comes from Shared/MapLayout.json, the same file the
-- three.js greybox walks (tools/greybox). Each room is a player's Arcade. A room nobody owns holds only
-- its shell, front and smash pad: `World.furnish` puts the rest in when somebody moves in, and
-- `World.strip` takes it out again when they leave.
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local ArcadeColors = require(Shared.ArcadeColors)
local ClawMachines = require(Shared.Models.ClawMachines)
local CannonMachines = require(Shared.Models.CannonMachines)
local DropMachines = require(Shared.Models.DropMachines)
local Layout = require(Shared.MapLayout)
local LightLooks = require(Shared.LightLooks)
local Rarity = require(Shared.Rarity)
local Rooms = require(Shared.Rooms)
local UpgradeBoard = require(Shared.Models.UpgradeBoard)
local Belts = require(script.Parent.Belts)
local Build = require(script.Parent.Build)
local Cabinet = require(script.Parent.Cabinet)
local BlueprintTable = require(script.Parent.BlueprintTable)
local CharmCabinet = require(script.Parent.CharmCabinet)
local Ceiling = require(script.Parent.Ceiling)
local Conveyor = require(script.Parent.Conveyor)
local Decor = require(script.Parent.Decor)
local Entrance = require(script.Parent.Entrance)
local Gold = require(script.Parent.Gold)
local GearStands = require(script.Parent.GearStands)
local Lights = require(script.Parent.Lights)
local Flush = require(Shared.Flush)
local PixelSign = require(script.Parent.PixelSign)
local RebirthStand = require(script.Parent.RebirthStand)
local SellStand = require(script.Parent.SellStand)
local PlayPrompts = require(script.Parent.PlayPrompts)
local ToyMachines = require(Shared.ToyMachines)
local UpgradeStand = require(script.Parent.UpgradeStand)
local KeeperShelf = require(script.Parent.KeeperShelf)
local Landmarks = require(script.Parent.Landmarks)
local ModelLoader = require(script.Parent.ModelLoader)
local Shops = require(script.Parent.Shops)
local Showcase = require(script.Parent.Showcase)
local SmashPad = require(script.Parent.SmashPad)
local Stations = require(script.Parent.Stations)
local SpawnPad = require(script.Parent.SpawnPad)
local Statues = require(script.Parent.Statues)
local Surfaces = require(script.Parent.Surfaces)
local WallSigns = require(script.Parent.WallSigns)
local WinterShell = require(script.Parent.WinterShell)
local MemorySwitches = require(game:GetService("ReplicatedStorage").Shared.MemorySwitches)

local World = {}

export type Plot = {
	index: number,
	level: number, -- room expansion, from 0; change it with World.setSize
	origin: CFrame, -- room centre on the floor; the door is toward +Z
	model: Model,
	owner: Player?,
	furnished: boolean,
	base: { [Instance]: true }, -- what a free room keeps
	padCFrame: CFrame,
	padPosition: Vector3,
	bayCFrame: CFrame, -- floor centre of the smash bay; moves with World.movePad
	padLevel: number, -- the room level the pad is centred for
	spawnCFrame: CFrame, -- every arrival but the first, teleports too: inside the door, centred, facing the back wall
	hallCFrame: CFrame, -- the hall's spawn, facing your own door (Dev's "hall")
	starterCFrame: CFrame, -- the very first visit: on the pad, the free toy straight ahead
	machine: Model,
	drop: Model, -- Toy Drop, the peg board machine
	cannon: Model, -- the Toy Cannon
	chute: Model, -- the Worker Chute, where new workers are rolled for
	toy: Folder,
	decor: Folder,
	sign: TextLabel,
	prompts: { claw: ProximityPrompt, clawOdds: ProximityPrompt, dropOdds: ProximityPrompt, cannonOdds: ProximityPrompt, clawUp: ProximityPrompt, drop: ProximityPrompt, dropUp: ProximityPrompt, cannon: ProximityPrompt, cannonUp: ProximityPrompt, chute: ProximityPrompt, sell: ProximityPrompt, shop: ProximityPrompt, rebirth: ProximityPrompt },
}

export type Hall = {
	model: Model,
	spawn: CFrame,
	shopOffers: { Shops.Offer }, -- every counter and stand in the walk-in shops
	leaderboard: TextLabel,
	statue: CFrame,
}

local WALL = Layout.wall
local HEIGHT, THICK = WALL.height, WALL.thickness
local HALF = Layout.roomSize / 2
-- every room has its full-size lot on the map from the start, so nothing else ever moves
local LOT_W, LOT_D = Rooms.size(Rooms.MAX)
local HALL_HALF = Layout.hall.concourseHalfWidth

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
local WALL_COLOR = LightLooks.Paint.wall
local WALL_TRIM = Color3.fromRGB(92, 66, 150)
local HALL_FLOOR = LightLooks.Paint.carpet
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

-- The main doors at the west end: two shut glass leaves in a dark frame, a lit inner line round each,
-- brass pulls and kick plates, and a window either side of the ARCADE sign above them. `frame` is the
-- wall's, +Z into the hall. Every part is named EntryDoors*, which the snow takes for building.
local function entryDoors(hall: Instance, frame: CFrame)
	local glass = { Material = Enum.Material.Glass }
	local function piece(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, extra: { [string]: any }?)
		block(hall, frame, name, Vector3.new(w, h, d), Vector3.new(x, y, z), color, extra)
	end
	piece("EntryDoors", 29, 17, 0.4, 0, 8.5, 0.3, Color3.fromRGB(70, 140, 200), glass)
	-- the frame: each depth its own, so no two faces share a plane
	piece("EntryDoorsSill", 29, 0.5, 0.8, 0, 0.25, 0.7, WALL_TRIM)
	piece("EntryDoorsLintel", 29, 0.8, 0.7, 0, 11.4, 0.65, WALL_TRIM)
	piece("EntryDoorsHead", 29, 0.8, 0.6, 0, 16.6, 0.6, WALL_TRIM)
	for _, x in { -14.1, 0, 14.1 } do
		local high = if x == 0 then 10.5 else 15.7
		piece("EntryDoorsPost", 0.9, high, 0.5, x, 0.5 + high / 2, 0.55, WALL_TRIM)
	end
	for _, s in { -1, 1 } do
		-- the window beside the sign
		piece("EntryDoorsMullion", 0.5, 4.4, 0.45, s * 9, 14, 0.525, WALL_TRIM)
		-- the leaf: kick plate, waist rail, pull and the inner line
		piece("EntryDoorsKick", 12.9, 2.1, 0.3, s * 7.05, 1.55, 0.65, COLORS.gold, { Material = Enum.Material.Metal })
		for i, y in { 3.1, 10.5 } do
			piece("EntryDoorsLine" .. i, 11.6, 0.18, 0.2, s * 7.05, y, 0.6, COLORS.aqua, NEON)
		end
		for _, x in { 1.34, 12.76 } do
			piece("EntryDoorsLineSide", 0.18, 7.22, 0.2, s * x, 6.8, 0.6, COLORS.aqua, NEON)
		end
		piece("EntryDoorsPull", 0.4, 3.6, 0.35, s * 2.4, 6.2, 1.15, COLORS.gold, { Material = Enum.Material.Metal })
		for _, y in { 4.8, 7.6 } do
			piece("EntryDoorsMount", 0.3, 0.3, 0.55, s * 2.4, y, 0.77, WALL_TRIM)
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

-- an invisible part to hang a prompt on, `offset` from `frame`
local function point(parent: Instance, frame: CFrame, name: string, offset: Vector3): Part
	return block(parent, frame, name, Vector3.new(1, 1, 1), offset, DARK, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
end

-- rooms ---------------------------------------------------------------------

-- floor, back and side walls and the roof, rebuilt whenever the room grows
local function buildShell(shell: Folder, origin: CFrame, accent: Color3, level: number)
	local function part(name, size, offset, color, extra)
		return block(shell, origin, name, size, offset, color, extra)
	end
	local width, depth = Rooms.size(level)
	local edge, back = Rooms.bounds(level)
	local middle = (back + HALF) / 2
	local centre = origin * CFrame.new(0, 0, middle)
	local tiles, tile = Surfaces.roomTiles()
	part("Floor", Vector3.new(width, 1, depth), Vector3.new(0, -0.5, middle), tiles, { Material = tile })
	Surfaces.roomFloor(shell, centre, width, depth, accent)

	part("BackWall", Vector3.new(width + 2 * THICK, HEIGHT, THICK), Vector3.new(0, HEIGHT / 2, back - THICK / 2), LightLooks.paint(WALL_COLOR))
	for _, sx in { -1, 1 } do
		part("SideWall", Vector3.new(THICK, HEIGHT, depth), Vector3.new(sx * (edge + THICK / 2), HEIGHT / 2, middle), LightLooks.paint(WALL_COLOR))
	end
	Surfaces.room(shell, origin, width, depth, accent, level)

	Ceiling.room(shell, origin, width, depth, HEIGHT, accent)
	Showcase.room(shell, origin, level, accent)
end

local function buildBoard(model: Model, origin: CFrame, accent: Color3): ProximityPrompt
	local frame = itemFrame(origin, item(Layout.items, "upgrades"))
	local upgrades = folder(model, "Upgrades")
	local sign = Build.model(upgrades, "UpgradesSign")
	sign.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local rgb = { math.round(accent.R * 255), math.round(accent.G * 255), math.round(accent.B * 255) }
	ModelLoader.dress(sign, UpgradeBoard.parts(rgb), frame)
	sign:SetAttribute("Origin", frame) -- client/ClawIdle moves nothing on a model without it
	local point = block(sign, frame, "ShopPoint", Vector3.new(1, 1, 1), Vector3.new(0, 3, 1.6), DARK, { Transparency = 1, CanCollide = false })
	return Build.prompt(point, "Shop", "Browse", "Upgrades", "upgrades")
end

-- The machines stand along the wall beside the door, out of sight from it: this hangs from the ceiling in
-- the corner of the view, clear of the toys' rail, and points at them. It hangs low enough to be on a
-- desktop screen from the arrival spot, under the toy's bar.
local SIGN_Y = 11.5
local function machineSign(parent: Instance, origin: CFrame, accent: Color3)
	local at = origin * CFrame.new(-17.5, SIGN_Y, 8) * CFrame.Angles(0, math.rad(24), 0)
	PixelSign.new(parent, { name = "MachineSign", at = at, size = Vector3.new(15, 2.9, 0.5), title = "< TOY MACHINES", rim = accent, color = Color3.fromRGB(255, 221, 51),
		step = 0.25, back = "panel" })
	for _, x in { -5.5, 5.5 } do
		block(parent, at, "SignRod", Vector3.new(0.4, HEIGHT - SIGN_Y - 1.4, 0.4), Vector3.new(x, (HEIGHT - SIGN_Y + 1.4) / 2, 0), Color3.fromRGB(46, 40, 84), { CanCollide = false })
	end
end

local function buildShelves(shelves: Folder, origin: CFrame, level: number)
	local spec = item(Layout.items, "trophies")
	Cabinet.build(shelves, fixtureFrame(origin, spec, level), Rooms.shelfWidth(spec, level))
end

local function buildPlot(root: Folder, index: number): Plot
	local room = Layout.rooms[index]
	local origin = CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0)
	local accent = ArcadeColors.of(index)
	local model = Build.model(root, "Plot" .. index)

	local front = folder(model, "Front")
	local sign = Entrance.build(front, origin, accent)
	-- the lintel and marquee over the doorway: low enough to catch the camera of someone walking in
	Ceiling.low(front, origin * CFrame.new(0, (Layout.door.height + Layout.wall.height) / 2, Layout.roomSize / 2 + 1.8),
		Vector3.new(37, Layout.wall.height - Layout.door.height + 1, 4))
	local shell = folder(model, "Shell")
	buildShell(shell, origin, accent, 0)

	local padCFrame, padPosition = SmashPad.build(model, origin, accent)
	local rebirthPrompt = RebirthStand.build(model:FindFirstChild("Bay") :: Model, origin)
	local toy, decor = folder(model, "Toy"), folder(model, "Decor")

	local function standing(x: number, z: number, lookAt: Vector3): CFrame
		local position = (origin * CFrame.new(x, 3.5, z)).Position
		return CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z))
	end
	local start = Layout.spawn
	local bayCFrame = origin * CFrame.new(Layout.smashBay.x, 0, Layout.smashBay.z)
	local zSide = if room.z < 0 then -1 else 1
	local hallAt = Vector3.new(room.x / 8, 3.5, zSide * 8)
	local doorAt = (origin * CFrame.new(0, 3.5, HALF)).Position

	local base: { [Instance]: true } = {}
	for _, child in model:GetChildren() do
		base[child] = true
	end
	return {
		index = index,
		level = 0,
		origin = origin,
		model = model,
		owner = nil,
		furnished = false,
		base = base,
		padCFrame = padCFrame,
		padPosition = padPosition,
		bayCFrame = bayCFrame,
		padLevel = 0,
		spawnCFrame = standing(start.x, start.z, (origin * CFrame.new(start.x, 0, -HALF)).Position),
		hallCFrame = CFrame.lookAt(hallAt, doorAt),
		starterCFrame = standing(Layout.smashBay.x, Layout.smashBay.z + 11, padPosition), -- close, so the toy is big on a phone
		toy = toy,
		decor = decor,
		sign = sign,
		prompts = { rebirth = rebirthPrompt },
	} :: any -- the machines come with `World.furnish`
end

-- Everything in a room but what a free one keeps, the machines first, as a new owner needs them. `pause` is
-- called between the steps, to spread the work over frames.
local function furnishings(plot: Plot, pause: () -> ())
	local model, origin = plot.model, plot.origin
	local accent = ArcadeColors.of(plot.index)

	-- the claw machine: its owner's client moves the claw and shows the toys in it
	local clawItem = item(Layout.items, "claw")
	local clawAt = itemFrame(origin, clawItem)
	local machine = spawnModel(model, "claw_machine", clawAt)
	machine.Name = "ClawMachine"
	machine:SetAttribute("Origin", clawAt)
	machine.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local clawPoint = machine:FindFirstChild("PromptPoint", true) :: BasePart
	-- a play starts at the machine, and the stand beside it upgrades it (Nate)
	local clawPlay, clawOdds = PlayPrompts.build("claw", clawPoint)
	pause()

	-- the other two: the owner's client moves their parts and shows the toys in them
	local function machinePair(id: string, name: string): (Model, ProximityPrompt, ProximityPrompt)
		local at = itemFrame(origin, item(Layout.items, id))
		local made = spawnModel(model, id .. "_machine", at)
		made.Name = name .. "Machine"
		made:SetAttribute("Origin", at)
		made.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		return made, PlayPrompts.build(id, made:FindFirstChild("PromptPoint", true) :: BasePart)
	end
	local drop, dropPlay, dropOdds = machinePair("drop", "Drop")
	pause()
	local cannon, cannonPlay, cannonOdds = machinePair("cannon", "Cannon")
	pause()

	local chuteAt = itemFrame(origin, item(Layout.items, "chute"))
	local chute = spawnModel(model, "worker_chute", chuteAt)
	chute.Name = "WorkerChute"
	chute:SetAttribute("Origin", chuteAt)
	chute.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local chutePrompt = Build.prompt(chute:FindFirstChild("PromptPoint", true) :: BasePart, "Chute", "Roll", "Worker Chute", "chute")
	pause()

	local _, sellPrompt = SellStand.build(model, itemFrame(origin, item(Layout.items, "sell")))
	local shopPrompt = buildBoard(model, origin, accent)
	pause()
	Stations.build(model, origin, accent)
	pause()
	Conveyor.build(model, origin * CFrame.new(Layout.smashBay.x, 0, Layout.smashBay.z), accent)
	pause()
	GearStands.build(model, function(spec)
		return itemFrame(origin, spec)
	end, accent)
	pause()
	local upgrade = UpgradeStand.build(model, function(spec)
		return itemFrame(origin, spec)
	end)
	local keeperPrompt = KeeperShelf.build(model, itemFrame(origin, item(Layout.items, "keepers")))
	pause()
	local shelves = folder(model, "Shelves")
	buildShelves(shelves, origin, 0)
	pause()
	local blueprintPrompt = BlueprintTable.build(model, itemFrame(origin, item(Layout.items, "blueprint")))
	CharmCabinet.build(model, itemFrame(origin, item(Layout.items, "charms")))
	pause()
	Decor.room(folder(model, "Dressing"), origin, 0)
	pause()
	machineSign(folder(model, "MachineSign"), origin, accent)
	WallSigns.build(model, function(spec)
		return itemFrame(origin, spec)
	end, accent)

	plot.machine, plot.drop, plot.cannon, plot.chute = machine, drop, cannon, chute
	local rebirth = plot.prompts.rebirth
	plot.prompts = { claw = clawPlay, clawOdds = clawOdds, drop = dropPlay, dropOdds = dropOdds, cannon = cannonPlay, cannonOdds = cannonOdds, clawUp = upgrade.claw, dropUp = upgrade.drop, cannonUp = upgrade.cannon, chute = chutePrompt, sell = sellPrompt, shop = shopPrompt, rebirth = rebirth, keepers = keeperPrompt, blueprint = blueprintPrompt }
end

local furnishedListeners: { (plot: Plot) -> () } = {}
local allPlots: { Plot } = {}

-- `run` is called for every room that is furnished, now and from now on: what connects to its prompts or
-- stands someone in it
function World.whenFurnished(run: (plot: Plot) -> ())
	table.insert(furnishedListeners, run)
	for _, plot in allPlots do
		if plot.furnished then
			run(plot)
		end
	end
end

-- Puts the machines, stands and dressing into a room. Yields when `pause` does.
function World.furnish(plot: Plot, pause: (() -> ())?)
	if plot.furnished then
		return
	end
	furnishings(plot, pause or function() end)
	World.firstMachines(plot)
	plot.furnished = true
	for _, run in furnishedListeners do
		run(plot)
	end
	Flush.separate(plot.model:GetDescendants(), 0) -- whatever was left level with its neighbour would flicker
	plot.model:SetAttribute("Furnished", true) -- last: a screen builds it in from here (client/Builds)
end

-- every room at once, for the suites that look round them with nobody in (and nothing to spread it over)
function World.furnishAll()
	for _, plot in allPlots do
		World.furnish(plot)
	end
end

-- takes it all out again: what the room was before anyone moved in
function World.strip(plot: Plot)
	plot.model:SetAttribute("Furnished", nil)
	plot.furnished = false
	for _, child in plot.model:GetChildren() do
		if not plot.base[child] then
			child:Destroy()
		end
	end
	plot.toy:ClearAllChildren()
	plot.decor:ClearAllChildren()
	plot.decor:SetAttribute("Stage", nil)
	plot.machine, plot.drop, plot.cannon, plot.chute = nil :: any, nil :: any, nil :: any, nil :: any
	plot.prompts = { rebirth = plot.prompts.rebirth } :: any
end

-- pushes apart any faces of a room that lie in the same plane, after it has been rebuilt
local function settle(plot: Plot)
	local parts = {}
	for _, name in { "Front", "Shell", "Shelves", "Charms", "Dressing", "Decor", "Sell", "ClawMachine", "DropMachine", "CannonMachine", "WorkerChute", "Gear", "WallSigns" } do
		local folderOf = plot.model:FindFirstChild(name)
		for _, part in if folderOf then folderOf:GetDescendants() else {} do
			table.insert(parts, part)
		end
	end
	Flush.separate(parts, 0)
end

-- builds the claw machine as one rarity's machine at one stage
function World.skinClaw(plot: Plot, rarity: string, stage: number)
	plot.prompts.claw:SetAttribute("PromptRarity", rarity) -- the prompt wears the machine's rarity
	plot.prompts.clawOdds:SetAttribute("PromptRarity", rarity)
	UpgradeStand.dress(plot.model, "claw", rarity, stage, ToyMachines.reach(ClawMachines.parts(rarity, stage)))
	local id = ClawMachines.id(rarity, stage)
	if plot.machine:GetAttribute("Look") == id then
		return
	end
	ModelLoader.dress(plot.machine, ClawMachines.parts(rarity, stage), plot.machine:GetAttribute("Origin"), id)
	local clawParts = 0
	for _, part in (plot.machine:FindFirstChild("Claw") :: Instance):GetDescendants() do
		clawParts += if part:IsA("BasePart") then 1 else 0
	end
	plot.machine:SetAttribute("ClawParts", clawParts) -- a client can tell when the claw has fully loaded
	plot.machine:SetAttribute("Rarity", rarity)
	plot.machine:SetAttribute("Stage", stage)
	settle(plot)
	plot.machine:SetAttribute("Look", id) -- last: clients look at the new parts when it changes
end

-- builds Toy Drop or the Toy Cannon as one rarity's machine at one stage
local function skin(plot: Plot, machine: Model, prompt: ProximityPrompt, models: any, rarity: string, stage: number)
	prompt:SetAttribute("PromptRarity", rarity)
	local id = models.id(rarity, stage)
	if machine:GetAttribute("Look") == id then
		return
	end
	local parts = models.parts(rarity, stage)
	ModelLoader.dress(machine, parts, machine:GetAttribute("Origin"), id)
	machine:SetAttribute("Parts", #parts) -- a client can tell when the machine has fully loaded
	machine:SetAttribute("Rarity", rarity)
	machine:SetAttribute("Stage", stage)
	settle(plot)
	machine:SetAttribute("Look", id)
end

function World.skinDrop(plot: Plot, rarity: string, stage: number)
	plot.prompts.dropOdds:SetAttribute("PromptRarity", rarity)
	UpgradeStand.dress(plot.model, "drop", rarity, stage, ToyMachines.reach(DropMachines.parts(rarity, stage)))
	skin(plot, plot.drop, plot.prompts.drop, DropMachines, rarity, stage)
end

function World.skinCannon(plot: Plot, rarity: string, stage: number)
	plot.prompts.cannonOdds:SetAttribute("PromptRarity", rarity)
	UpgradeStand.dress(plot.model, "cannon", rarity, stage, ToyMachines.reach(CannonMachines.parts(rarity, stage)))
	skin(plot, plot.cannon, plot.prompts.cannon, CannonMachines, rarity, stage)
end

-- each machine at its very first step with its stand, as a free room and Studio's map preview show them.
-- What an owner has not built is hidden by their screen (client/Unbuilt), never drawn another way
function World.firstMachines(plot: Plot)
	World.skinClaw(plot, "Common", 1)
	World.skinDrop(plot, "Common", 1)
	World.skinCannon(plot, CannonMachines.Order[1], 1)
end

-- moves the walls out to an expansion level, and everything standing against them
function World.setSize(plot: Plot, level: number)
	level = Rooms.clamp(level)
	if plot.level == level then
		return
	end
	local old = plot.level
	plot.level = level
	local accent = ArcadeColors.of(plot.index)
	local shell = plot.model:FindFirstChild("Shell") :: Folder
	shell:ClearAllChildren()
	buildShell(shell, plot.origin, accent, level)
	local shelves = plot.model:FindFirstChild("Shelves") :: Folder
	shelves:ClearAllChildren()
	buildShelves(shelves, plot.origin, level)
	Decor.room(plot.model:FindFirstChild("Dressing") :: Folder, plot.origin, level)

	local function shiftOf(spec: any): CFrame
		return fixtureFrame(plot.origin, spec, level) * fixtureFrame(plot.origin, spec, old):Inverse()
	end
	local function move(model: Model, spec: any)
		model:PivotTo(shiftOf(spec) * model:GetPivot())
	end
	GearStands.shift(plot.model, shiftOf)
	UpgradeStand.shift(plot.model, shiftOf)
	WallSigns.shift(plot.model, shiftOf)
	KeeperShelf.shift(plot.model, shiftOf(item(Layout.items, "keepers")))
	Stations.setLevel(plot, level)
	move(plot.model:FindFirstChild("Charms") :: Model, item(Layout.items, "charms"))
	move(plot.machine, item(Layout.items, "claw"))
	plot.machine:SetAttribute("Origin", World.itemCFrame(plot, "claw"))
	for id, made in { drop = plot.drop, cannon = plot.cannon, chute = plot.chute } do
		move(made, item(Layout.items, id))
		made:SetAttribute("Origin", World.itemCFrame(plot, id))
	end
	local stand = plot.model:FindFirstChild("Sell") :: Model
	move(stand, item(Layout.items, "sell"))
	stand:SetAttribute("Origin", World.itemCFrame(plot, "sell"))
	-- decorations are placed from the walls, so the next refresh rebuilds them
	plot.decor:SetAttribute("Stage", nil)
	plot.decor:ClearAllChildren()
	plot.model:SetAttribute("Expansion", level)
	settle(plot)
end

-- true while a room that has grown or shrunk still has its pad in the old middle
function World.padDue(plot: Plot): boolean
	return plot.padLevel ~= plot.level
end

-- Moves the smash pad to the middle of the room and returns how far it went, so the caller can
-- bring the toy and loose parts along. Call it when nobody is mid-swing.
function World.movePad(plot: Plot): Vector3
	local x, z = Rooms.padPosition(plot.level)
	local delta = (plot.origin * CFrame.new(x, 0, z)).Position - plot.bayCFrame.Position
	local bay = plot.model:FindFirstChild("Bay") :: Model
	bay:PivotTo(bay:GetPivot() + delta)
	Conveyor.move(plot, delta)
	plot.padLevel = plot.level
	plot.bayCFrame += delta
	plot.padCFrame += delta
	plot.padPosition += delta
	return delta
end

-- decorations added as the Arcade grows (stage 0 to 4), and those that have a button of their own
function World.setStage(plot: Plot, stage: number, trim: boolean?, arch: boolean?, stand: boolean?)
	local look = `{stage}{if trim then " trim" else ""}{if arch then " arch" else ""}{if stand then " stand" else ""}`
	if plot.decor:GetAttribute("Stage") == look then
		return
	end
	plot.decor:SetAttribute("Stage", look)
	plot.decor:ClearAllChildren()
	local accent = ArcadeColors.of(plot.index)
	local function piece(size: Vector3, x: number, y: number, z: number, color: Color3, extra: { [string]: any }?): Part
		return block(plot.decor, plot.origin, "Decor", size, Vector3.new(x, y, z), color, extra)
	end
	local edge, back = Rooms.bounds(plot.level)
	local width, depth = Rooms.size(plot.level)
	if stage >= 1 then -- a lamp post in the one corner nothing else stands in, clear of its column
		local x, z = edge - 4.6, back + 4.6
		piece(Vector3.new(0.6, 10, 0.6), x, 5, z, DARK)
		local bulb = piece(Vector3.new(1.8, 1.8, 1.8), x, 10.6, z, Color3.fromRGB(255, 236, 170), {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
		})
		light(bulb, 18)
	end
	if stage >= 2 then -- more money at the sell stand
		SellStand.extra(plot.decor, World.itemCFrame(plot, "sell"))
	end
	if trim then
		for _, x in { 0.2 - edge, edge - 0.2 } do
			piece(Vector3.new(0.3, 0.5, depth - 2), x, 1, (back + HALF) / 2, accent, NEON).Name = "WallTrim"
		end
		piece(Vector3.new(width - 2, 0.5, 0.3), 0, 1, back + 0.2, accent, NEON).Name = "WallTrim"
	end
	if arch then -- golden, round the door on both sides (server/Gold)
		Gold.arch(plot.decor, plot.origin)
	end
	if stand then -- golden, round the owner's statue across the belt
		Gold.stand(plot.decor, Statues.frame(plot.index))
	end
	settle(plot)
end

-- the hall ------------------------------------------------------------------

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

	part("Floor", Vector3.new((maxX + THICK) * 2, 1, HALL_HALF * 2), Vector3.new(0, -0.5, 0), LightLooks.paint(HALL_FLOOR))
	for _, s in { -1, 1 } do
		-- floor under the doorways and between the rooms
		part("Floor", Vector3.new(roomEdge * 2, 0.9, zEdge - HALL_HALF), Vector3.new(0, -0.55, s * (HALL_HALF + zEdge) / 2), LightLooks.paint(HALL_FLOOR))
		part("EndWall", Vector3.new(THICK, HEIGHT, HALL_HALF * 2), Vector3.new(s * (maxX + THICK / 2), HEIGHT / 2, 0), LightLooks.paint(WALL_COLOR))
		-- close the hall where it runs past the end rooms
		local len = maxX - roomEdge
		for _, sz in { -1, 1 } do
			-- flush with the Arcade fronts, and stopping at the end wall's face
			part("Wall", Vector3.new(len, HEIGHT, THICK), Vector3.new(s * (roomEdge + len / 2), HEIGHT / 2, sz * (HALL_HALF - THICK / 2)), LightLooks.paint(WALL_COLOR))
		end
		-- and the slivers between neighbouring rooms
		for i = 1, 2 do
			local x = (rooms[i].x + rooms[i + 1].x) / 2
			local gap = math.abs(rooms[i + 1].x - rooms[i].x) - LOT_W - 2 * THICK
			local front = HALL_HALF - THICK -- flush with the Arcade fronts either side
			part("Filler", Vector3.new(gap, HEIGHT, zEdge - front), Vector3.new(x, HEIGHT / 2, s * (front + zEdge) / 2), WALL_TRIM)
		end
	end
	for _, child in hall:GetChildren() do
		if child.Name == "Floor" then
			(child :: BasePart).Material = Enum.Material.Carpet
		end
	end
	Surfaces.hallFloor(hall, maxX, HALL_HALF)
	Surfaces.hall(hall, maxX, roomEdge, HALL_HALF)
	Ceiling.hall(hall, maxX, roomEdge, HALL_HALF, HEIGHT)

	-- entry facade at the west end, leaderboard at the east end
	local west = CFrame.new(-maxX, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	for _, x in { -16, 16 } do
		block(hall, west, "EntryPillar", Vector3.new(3, 18, 3), Vector3.new(x, 9, 1.5), WALL_TRIM)
		block(hall, west, "PillarGlow", Vector3.new(0.6, 18, 0.2), Vector3.new(x, 9, 3.1), COLORS.aqua, NEON)
	end
	PixelSign.new(hall, { name = "Welcome", at = west * CFrame.new(0, 20, 2), size = Vector3.new(35, 7, 1), title = "SMASH A TOY", color = COLORS.yellow, rim = COLORS.aqua, step = 0.5 })
	entryDoors(hall, west)
	PixelSign.new(hall, { name = "DoorSign", at = west * CFrame.new(0, 13.6, 0.75), size = Vector3.new(15, 3.4, 0.4), title = "ARCADE", rim = COLORS["light-purple"], step = 0.25 })

	local east = CFrame.new(maxX, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	local leaderboard = PixelSign.new(hall, { name = "Leaderboard", at = east * CFrame.new(0, 13, 0.6), size = Vector3.new(42, 18, 1), title = "RICHEST SMASHERS", icon = "trophy",
		color = COLORS.yellow, rim = COLORS.gold, step = 0.5, list = true }).says :: TextLabel

	Landmarks.build(hall)

	local shopOffers = {}
	for _, spec in Layout.hallItems do
		if spec.kind == "shop" and spec.stock then
			local _, offers = Shops.build(hall, spec, itemFrame(at, spec))
			table.move(offers, 1, #offers, #shopOffers + 1, shopOffers)
		end
	end

	local statueSpec = item(Layout.hallItems, "statue")
	local statueFrame = itemFrame(at, statueSpec)
	block(hall, statueFrame, "Plinth", Vector3.new(statueSpec.w, 3, statueSpec.d), Vector3.new(0, 1.5, 0), WALL_TRIM, {
		Material = Enum.Material.Marble,
	})
	block(hall, statueFrame, "PlinthGlow", Vector3.new(statueSpec.w + 0.4, 0.4, statueSpec.d + 0.4), Vector3.new(0, 3, 0), COLORS.gold, NEON)

	Statues.build(hall)
	Decor.hall(hall)
	Belts.build(hall)
	Showcase.hall(hall)

	local spawn = SpawnPad.build(hall)

	return {
		model = hall,
		spawn = spawn.CFrame + Vector3.new(0, 3.5, 0),
		shopOffers = shopOffers,
		leaderboard = leaderboard,
		-- toys face -Z in their data; the statue looks back toward spawn (-X)
		statue = statueFrame * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, math.pi / 2, 0),
	}
end

-- `empty` leaves the rooms bare until `World.furnish`, as the game does; without it every room is furnished,
-- as Studio's map preview and the render tools want it
function World.build(empty: boolean?): ({ Plot }, Hall)
	PhysicsService:RegisterCollisionGroup("Players")
	PhysicsService:RegisterCollisionGroup("Toy")
	-- characters nobody has to walk round (workers): a Humanoid makes a torso solid again, so
	-- players pass through them by group
	PhysicsService:RegisterCollisionGroup("Extras")
	PhysicsService:CollisionGroupSetCollidable("Extras", "Players", false)

	-- the Studio baseplate would z-fight with the floors
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	SpawnPad.clearDefaults()

	Lights.apply(Lighting)

	local root = folder(Workspace, "Factories")
	local hall = buildHall(root)
	local plots = {}
	for i = 1, #Layout.rooms do
		plots[i] = buildPlot(root, i)
		allPlots[i] = plots[i]
		if not empty then
			World.furnish(plots[i])
		end
	end
	if not MemorySwitches.skip("winter") then
		WinterShell.build(hall.model) -- last: it lies round everything else
	end
	return plots, hall
end

return World
