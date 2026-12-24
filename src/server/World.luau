-- Builds the arcade: one building with a central hall (spawn, belts, machines, shops) and six
-- player rooms, three a side. Every position comes from Shared/MapLayout.json, the same file the
-- three.js greybox walks (tools/greybox). Each room is a player's Arcade.
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local ArcadeColors = require(Shared.ArcadeColors)
local ClawMachines = require(Shared.Models.ClawMachines)
local ClawSign = require(Shared.Models.Claws.Sign)
local CannonMachines = require(Shared.Models.CannonMachines)
local CannonSign = require(Shared.Models.Cannons.Sign)
local DropMachines = require(Shared.Models.DropMachines)
local DropSign = require(Shared.Models.Drops.Sign)
local Layout = require(Shared.MapLayout)
local Rarity = require(Shared.Rarity)
local Rooms = require(Shared.Rooms)
local UpgradeBoard = require(Shared.Models.UpgradeBoard)
local Sunlight = require(Shared.Sunlight)
local Belts = require(script.Parent.Belts)
local Build = require(script.Parent.Build)
local Cabinet = require(script.Parent.Cabinet)
local CharmCabinet = require(script.Parent.CharmCabinet)
local Canopy = require(script.Parent.Canopy)
local Ceiling = require(script.Parent.Ceiling)
local Conveyor = require(script.Parent.Conveyor)
local Decor = require(script.Parent.Decor)
local Entrance = require(script.Parent.Entrance)
local GearStands = require(script.Parent.GearStands)
local Lights = require(script.Parent.Lights)
local Flush = require(Shared.Flush)
local PixelSign = require(script.Parent.PixelSign)
local RebirthStand = require(script.Parent.RebirthStand)
local SellStand = require(script.Parent.SellStand)
local TicketStand = require(script.Parent.TicketStand)
local KeeperShelf = require(script.Parent.KeeperShelf)
local Landmarks = require(script.Parent.Landmarks)
local ModelLoader = require(script.Parent.ModelLoader)
local Shops = require(script.Parent.Shops)
local Showcase = require(script.Parent.Showcase)
local SmashPad = require(script.Parent.SmashPad)
local Stations = require(script.Parent.Stations)
local Statues = require(script.Parent.Statues)
local Surfaces = require(script.Parent.Surfaces)
local WallSigns = require(script.Parent.WallSigns)

local World = {}

export type Plot = {
	index: number,
	level: number, -- room expansion, from 0; change it with World.setSize
	origin: CFrame, -- room centre on the floor; the door is toward +Z
	model: Model,
	owner: Player?,
	padCFrame: CFrame,
	padPosition: Vector3,
	bayCFrame: CFrame, -- floor centre of the smash bay; moves with World.movePad
	padLevel: number, -- the room level the pad is centred for
	spawnCFrame: CFrame, -- every arrival but the first, teleports too: inside the door, centred, facing the back wall
	hallCFrame: CFrame, -- the hall's spawn, facing your own door (Dev's "hall")
	starterCFrame: CFrame, -- the very first visit: on the pad, the free toy straight ahead
	machine: Model,
	clawSign: Model,
	drop: Model, -- Toy Drop, the peg board machine
	dropSign: Model,
	cannon: Model, -- the Toy Cannon, covered until it is built
	cannonSign: Model,
	chute: Model, -- the Worker Chute, where new workers are rolled for
	toy: Folder,
	decor: Folder,
	sign: TextLabel,
	prompts: { claw: ProximityPrompt, clawUp: ProximityPrompt, drop: ProximityPrompt, dropUp: ProximityPrompt, cannon: ProximityPrompt, cannonUp: ProximityPrompt, chute: ProximityPrompt, sell: ProximityPrompt, shop: ProximityPrompt, rebirth: ProximityPrompt },
	gear: GearStands.Prompts, -- buying each gear where it stands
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
local WALL_COLOR = Color3.fromRGB(46, 40, 88)
local WALL_TRIM = Color3.fromRGB(92, 66, 150)
local HALL_FLOOR = Color3.fromRGB(46, 34, 92)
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
local function buildShell(shell: Folder, index: number, origin: CFrame, accent: Color3, level: number)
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

	part("BackWall", Vector3.new(width + 2 * THICK, HEIGHT, THICK), Vector3.new(0, HEIGHT / 2, back - THICK / 2), WALL_COLOR)
	for _, sx in { -1, 1 } do
		part("SideWall", Vector3.new(THICK, HEIGHT, depth), Vector3.new(sx * (edge + THICK / 2), HEIGHT / 2, middle), WALL_COLOR)
	end
	Surfaces.room(shell, origin, width, depth, accent, level)

	Ceiling.room(shell, origin, width, depth, HEIGHT, accent)
	Canopy.build(shell:FindFirstChild("Roof") :: Folder, Sunlight.room(index, level))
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

	local sign = Entrance.build(folder(model, "Front"), origin, accent)
	local shell = folder(model, "Shell")
	buildShell(shell, index, origin, accent, 0)

	-- the claw machine: its owner's client moves the claw and shows the toys in it
	local clawItem = item(Layout.items, "claw")
	local clawAt = itemFrame(origin, clawItem)
	local machine = spawnModel(model, "claw_machine", clawAt)
	machine.Name = "ClawMachine"
	machine:SetAttribute("Origin", clawAt)
	machine.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local clawPoint = machine:FindFirstChild("PromptPoint", true) :: BasePart
	local clawPrompt = Build.prompt(clawPoint, "Claw", "Play", "Claw Machine", "claw")
	local signAt = itemFrame(origin, item(Layout.items, "claw-sign"))
	local clawSign = spawnModel(model, "claw_sign", signAt)
	clawSign.Name = "ClawSign"
	clawSign:SetAttribute("Origin", signAt)
	local upPrompt = Build.prompt(clawSign:FindFirstChild("PromptPoint", true) :: BasePart, "ClawUpgrade", "Upgrade", "Claw Machine", "upgrades")
	upPrompt.HoldDuration = 0.5 -- it spends coins, so a stray tap does nothing

	-- a machine and its board: the owner's client moves its parts and shows the toys in it
	local function machinePair(id: string, name: string, title: string, icon: string): (Model, Model, ProximityPrompt, ProximityPrompt)
		local at = itemFrame(origin, item(Layout.items, id))
		local made = spawnModel(model, id .. "_machine", at)
		made.Name = name .. "Machine"
		made:SetAttribute("Origin", at)
		made.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		local playPrompt = Build.prompt(made:FindFirstChild("PromptPoint", true) :: BasePart, name, "Play", title, icon)
		local boardAt = itemFrame(origin, item(Layout.items, id .. "-sign"))
		local board = spawnModel(model, id .. "_sign", boardAt)
		board.Name = name .. "Sign"
		board:SetAttribute("Origin", boardAt)
		local buyPrompt = Build.prompt(board:FindFirstChild("PromptPoint", true) :: BasePart, name .. "Upgrade", "Upgrade", title, "upgrades")
		buyPrompt.HoldDuration = 0.5
		return made, board, playPrompt, buyPrompt
	end
	local drop, dropSign, dropPrompt, dropUpPrompt = machinePair("drop", "Drop", "Toy Drop", "capsule")
	local cannon, cannonSign, cannonPrompt, cannonUpPrompt = machinePair("cannon", "Cannon", "Toy Cannon", "fuse")

	local chuteAt = itemFrame(origin, item(Layout.items, "chute"))
	local chute = spawnModel(model, "worker_chute", chuteAt)
	chute.Name = "WorkerChute"
	chute:SetAttribute("Origin", chuteAt)
	chute.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local chutePrompt = Build.prompt(chute:FindFirstChild("PromptPoint", true) :: BasePart, "Chute", "Roll", "Worker Chute", "chute")

	local padCFrame, padPosition = SmashPad.build(model, origin, accent)
	local rebirthPrompt = RebirthStand.build(model:FindFirstChild("Bay") :: Model, origin)
	Stations.build(model, origin, accent)
	Conveyor.build(model, origin * CFrame.new(Layout.smashBay.x, 0, Layout.smashBay.z), accent)
	local _, sellPrompt = SellStand.build(model, itemFrame(origin, item(Layout.items, "sell")))
	local shopPrompt = buildBoard(model, origin, accent)
	local gear = GearStands.build(model, function(spec)
		return itemFrame(origin, spec)
	end, accent)
	TicketStand.build(model, function(spec)
		return itemFrame(origin, spec)
	end)
	local keeperPrompt = KeeperShelf.build(model, itemFrame(origin, item(Layout.items, "keepers")))
	local shelves = folder(model, "Shelves")
	buildShelves(shelves, origin, 0)
	CharmCabinet.build(model, itemFrame(origin, item(Layout.items, "charms")))
	Decor.room(folder(model, "Dressing"), origin, 0)
	machineSign(folder(model, "MachineSign"), origin, accent)
	WallSigns.build(model, function(spec)
		return itemFrame(origin, spec)
	end, accent)

	local function standing(x: number, z: number, lookAt: Vector3): CFrame
		local position = (origin * CFrame.new(x, 3.5, z)).Position
		return CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z))
	end
	local start = Layout.spawn
	local bayCFrame = origin * CFrame.new(Layout.smashBay.x, 0, Layout.smashBay.z)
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
		bayCFrame = bayCFrame,
		padLevel = 0,
		spawnCFrame = standing(start.x, start.z, (origin * CFrame.new(start.x, 0, -HALF)).Position),
		hallCFrame = CFrame.lookAt(hallAt, doorAt),
		starterCFrame = standing(Layout.smashBay.x, Layout.smashBay.z + 11, padPosition), -- close, so the toy is big on a phone
		machine = machine,
		clawSign = clawSign,
		drop = drop,
		dropSign = dropSign,
		cannon = cannon,
		cannonSign = cannonSign,
		chute = chute,
		toy = folder(model, "Toy"),
		decor = folder(model, "Decor"),
		sign = sign,
		prompts = { claw = clawPrompt, clawUp = upPrompt, drop = dropPrompt, dropUp = dropUpPrompt, cannon = cannonPrompt, cannonUp = cannonUpPrompt, chute = chutePrompt, sell = sellPrompt, shop = shopPrompt, rebirth = rebirthPrompt, keepers = keeperPrompt },
		gear = gear,
	}
end

-- pushes apart any faces of a room that lie in the same plane, after it has been rebuilt
local function settle(plot: Plot)
	local parts = {}
	for _, name in { "Front", "Shell", "Shelves", "Charms", "Dressing", "Decor", "Sell", "ClawMachine", "ClawSign", "DropMachine", "DropSign", "CannonMachine", "CannonSign", "WorkerChute", "Gear", "WallSigns" } do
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

-- turns the price button of a machine's sign green or red as the owner's coins change; without a
-- price it stays gold
function World.tintSign(sign: Model, afford: boolean?, priced: boolean)
	-- this runs with every state sent, so the parts are only walked when the answer changes
	if not priced or sign:GetAttribute("Afford") == (afford ~= false) then
		return
	end
	sign:SetAttribute("Afford", afford ~= false)
	local face, glow = ClawSign.button(afford)
	for _, part in sign:GetDescendants() do
		local rgb = if part.Name == "Price" then face elseif part.Name == "PriceGlow" then glow else nil
		if rgb and part:IsA("BasePart") then
			part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
	end
end

-- grey button and red price while the coins fall short
function World.priceFace(prompt: ProximityPrompt, priced: boolean, afford: boolean?)
	prompt:SetAttribute("PromptAfford", afford ~= false)
	prompt:SetAttribute("PromptFace", if priced and afford == false then "grey" else nil)
end

-- a prompt that buys: what you get on its button, the price beside it (nil when nothing is for sale)
function World.priceButton(prompt: ProximityPrompt, words: string, price: string?, afford: boolean?)
	World.priceFace(prompt, price ~= nil, afford)
	prompt:SetAttribute("PromptPriced", true)
	prompt:SetAttribute("PromptPrice", price)
	prompt:SetAttribute("PromptIcon", if price then "up" else nil)
	prompt.ActionText = words
end

-- shows how far the claw machine is on the sign beside it
function World.setClawSign(plot: Plot, progress: ClawSign.Progress)
	local here, _, _, price = ClawSign.words(progress)
	local key = `{here} {price} {progress.bonus}`
	if plot.clawSign:GetAttribute("Look") == key then
		World.tintSign(plot.clawSign, progress.afford, progress.cost ~= nil)
		World.priceFace(plot.prompts.clawUp, progress.cost ~= nil, progress.afford)
		return
	end
	ModelLoader.dress(plot.clawSign, ClawSign.parts(progress), plot.clawSign:GetAttribute("Origin"))
	plot.clawSign:SetAttribute("Afford", nil) -- the new parts have their own colors
	plot.clawSign:SetAttribute("Look", key)
	-- the price on the sign and on its prompt both wear the coin
	local tag = plot.clawSign:FindFirstChild("Price", true)
	for _, label in if tag and progress.cost then tag:GetDescendants() else {} do
		if label:IsA("TextLabel") then
			Build.price(tag :: BasePart, label, "coin")
		end
	end
	World.tintSign(plot.clawSign, progress.afford, progress.cost ~= nil)
	World.priceButton(plot.prompts.clawUp, if progress.cost then ClawSign.buys(progress) else "Top stage", if progress.cost then price else nil, progress.afford)
	plot.prompts.clawUp.ObjectText = progress.bonus or "Claw Machine"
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

-- shows how far one of them is on the board beside it
local function setBoard(board: Model, prompt: ProximityPrompt, models: any, progress: any, name: string)
	local here, following, price = models.words(progress)
	local key = `{here} {following} {price} {progress.claw}`
	if board:GetAttribute("Look") == key then
		World.tintSign(board, progress.afford, progress.cost ~= nil)
		World.priceFace(prompt, progress.cost ~= nil, progress.afford)
		return
	end
	ModelLoader.dress(board, models.parts(progress), board:GetAttribute("Origin"))
	board:SetAttribute("Afford", nil)
	board:SetAttribute("Look", key)
	local tag = board:FindFirstChild("Price", true)
	for _, label in if tag and progress.cost then tag:GetDescendants() else {} do
		if label:IsA("TextLabel") then
			Build.price(tag :: BasePart, label, "coin")
		end
	end
	World.tintSign(board, progress.afford, progress.cost ~= nil)
	World.priceButton(prompt, if progress.cost then models.buys(progress) elseif progress.tier == 7 then "Top stage" else "Needs a better claw",
		if progress.cost then price else nil, progress.afford)
	prompt.ObjectText = progress.bonus or name
end

function World.skinDrop(plot: Plot, rarity: string, stage: number)
	skin(plot, plot.drop, plot.prompts.drop, DropMachines, rarity, stage)
end

function World.setDropSign(plot: Plot, progress: DropSign.Progress)
	setBoard(plot.dropSign, plot.prompts.dropUp, DropSign, progress, "Toy Drop")
end

-- `rarity` nil: under its cover, before it is built
function World.skinCannon(plot: Plot, rarity: string?, stage: number)
	skin(plot, plot.cannon, plot.prompts.cannon, CannonMachines, rarity or CannonMachines.Covered, stage)
	plot.prompts.cannon:SetAttribute("PromptRarity", rarity)
	plot.prompts.cannon.ActionText = if rarity then "Play" else "Not built yet"
end

function World.setCannonSign(plot: Plot, progress: CannonSign.Progress)
	setBoard(plot.cannonSign, plot.prompts.cannonUp, CannonSign, progress, "Toy Cannon")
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
	buildShell(shell, plot.index, plot.origin, accent, level)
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
	TicketStand.shift(plot.model, shiftOf)
	WallSigns.shift(plot.model, shiftOf)
	KeeperShelf.shift(plot.model, shiftOf(item(Layout.items, "keepers")))
	Stations.setLevel(plot, level)
	move(plot.model:FindFirstChild("Charms") :: Model, item(Layout.items, "charms"))
	move(plot.machine, item(Layout.items, "claw"))
	plot.machine:SetAttribute("Origin", World.itemCFrame(plot, "claw"))
	move(plot.clawSign, item(Layout.items, "claw-sign"))
	plot.clawSign:SetAttribute("Origin", World.itemCFrame(plot, "claw-sign"))
	for id, made in { drop = plot.drop, ["drop-sign"] = plot.dropSign, cannon = plot.cannon, ["cannon-sign"] = plot.cannonSign, chute = plot.chute } do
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

-- decorations added as the Arcade grows (stage 0 to 4)
function World.setStage(plot: Plot, stage: number)
	if plot.decor:GetAttribute("Stage") == stage then
		return
	end
	plot.decor:SetAttribute("Stage", stage)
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
	if stage >= 3 then -- neon trim
		for _, x in { 0.2 - edge, edge - 0.2 } do
			piece(Vector3.new(0.3, 0.5, depth - 2), x, 1, (back + HALF) / 2, accent, NEON).Name = "WallTrim"
		end
		piece(Vector3.new(width - 2, 0.5, 0.3), 0, 1, back + 0.2, accent, NEON).Name = "WallTrim"
		for _, x in { -7, 7 } do
			piece(Vector3.new(0.5, 0.08, 21), x, 0.09, HALF - 11, accent, NEON)
		end
	end
	if stage >= 4 then -- golden arch inside the door
		local gold = { Material = Enum.Material.Foil }
		-- its posts stand in the gap between the door and what is beside it (tests/gear_stands)
		for _, x in { -9.1, 9.1 } do
			piece(Vector3.new(1.8, 16, 2), x, 8, HALF - 3, Color3.fromRGB(255, 200, 60), gold).Name = "Arch"
		end
		local top = piece(Vector3.new(21, 3, 2), 0, 17.5, HALF - 3, Color3.fromRGB(255, 200, 60), gold)
		top.Name = "Arch"
		top.CFrame *= CFrame.Angles(0, math.pi, 0)
		Build.label(top, "SMASH A TOY", DARK)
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

	part("Floor", Vector3.new((maxX + THICK) * 2, 1, HALL_HALF * 2), Vector3.new(0, -0.5, 0), HALL_FLOOR)
	for _, s in { -1, 1 } do
		-- floor under the doorways and between the rooms
		part("Floor", Vector3.new(roomEdge * 2, 0.9, zEdge - HALL_HALF), Vector3.new(0, -0.55, s * (HALL_HALF + zEdge) / 2), HALL_FLOOR)
		part("EndWall", Vector3.new(THICK, HEIGHT, HALL_HALF * 2), Vector3.new(s * (maxX + THICK / 2), HEIGHT / 2, 0), WALL_COLOR)
		-- close the hall where it runs past the end rooms
		local len = maxX - roomEdge
		for _, sz in { -1, 1 } do
			-- flush with the Arcade fronts, and stopping at the end wall's face
			part("Wall", Vector3.new(len, HEIGHT, THICK), Vector3.new(s * (roomEdge + len / 2), HEIGHT / 2, sz * (HALL_HALF - THICK / 2)), WALL_COLOR)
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
	block(hall, west, "EntryDoors", Vector3.new(29, 17, 0.4), Vector3.new(0, 8.5, 0.3), Color3.fromRGB(90, 170, 220), {
		Material = Enum.Material.Glass,
	})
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
		shopOffers = shopOffers,
		leaderboard = leaderboard,
		-- toys face -Z in their data; the statue looks back toward spawn (-X)
		statue = statueFrame * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, math.pi / 2, 0),
	}
end

function World.build(): ({ Plot }, Hall)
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
	local default = Workspace:FindFirstChildOfClass("SpawnLocation")
	if default then
		default:Destroy()
	end

	Lights.apply(Lighting)

	local root = folder(Workspace, "Factories")
	local hall = buildHall(root)
	local plots = {}
	for i = 1, #Layout.rooms do
		plots[i] = buildPlot(root, i)
	end
	return plots, hall
end

return World
