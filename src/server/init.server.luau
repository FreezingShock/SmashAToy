-- Server: owns every win, hit, coin and upgrade. Clients only send requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Bags = require(Shared.Bags)
local AttackPose = require(Shared.AttackPose)
local Breaking = require(Shared.Breaking)
local Codex = require(Shared.Codex)
local Config = require(Shared.Config)
local Cuts = require(Shared.Cuts)
local Frenzy = require(Shared.Frenzy)
local Economy = require(Shared.Economy)
local Catalog = require(Shared.Models.Catalog)
local Rooms = require(Shared.Rooms)
local Rules = require(Shared.Rules)
local Settings = require(Shared.Settings)
local Tiers = require(Shared.Tiers)
local Sounds = require(Shared.Sounds)
local Tools = require(Shared.Tools)
local Tour = require(Shared.Tour)
local Traits = require(Shared.Traits)
local VoxelGrid = require(Shared.VoxelGrid)
local Workers = require(Shared.Workers)

local BagView = require(script.BagView)
local Build = require(script.Build)
local Checkout = require(script.Checkout)
local ClawGame = require(script.ClawGame)
local ClawUpgrade = require(script.ClawUpgrade)
local Conveyor = require(script.Conveyor)
local Crew = require(script.Crew)
local Loose = require(script.Loose)
local Mood = require(script.Mood)
local Npcs = require(script.Npcs)
local ProfileStore = require(script.Vendor.ProfileStore)
local Save = require(script.Save)
local Teleport = require(script.Teleport)
local ToolView = require(script.ToolView)
local ToyView = require(script.ToyView)
local World = require(script.World)

local saves = Save.new(ProfileStore)
-- tells the client to label the screen; always nil outside Studio
ReplicatedStorage:SetAttribute("TestSave", saves.test)

-- toys ------------------------------------------------------------------

local toys: { [string]: any } = {}
local toyVoxels: { [string]: number } = {} -- solid voxels that can be smashed off
local toysByTier: { { any } } = {}
for i = 1, #Economy.ToyTiers do
	toysByTier[i] = {}
end
for _, module in Shared.Toys:GetChildren() do
	local ok, result = pcall(function()
		local toy = require(module) :: any
		assert(toy.format == 1, "unknown toy format")
		local rarity = assert(Config.Rarity[toy.rarity], "unknown rarity")
		local grid = VoxelGrid.new(toy)
		assert(grid.total > 0, "toy is empty")
		toys[toy.id] = toy
		toyVoxels[toy.id] = math.max(1, grid.total - grid.coreTotal)
		table.insert(toysByTier[rarity.tier], toy)
		return true
	end)
	if not ok then
		warn(`[Toys] skipped {module.Name}: {result}`)
	end
end
for tier, list in toysByTier do
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	if #list == 0 then
		warn(`[Toys] no toys for tier {tier}: its shelf stays shut`)
	end
end

local allToys = {}
for _, toy in toys do
	table.insert(allToys, toy)
end
local book = Codex.build(Economy, allToys, Tools.List, Catalog.List)

-- remotes ---------------------------------------------------------------

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = ReplicatedStorage
	return event
end
local toClient = remote("ToClient")
local toServer = remote("ToServer")

-- a model line-up built in Studio for looking over is not part of play
local lineup = workspace:FindFirstChild("LineUp")
if lineup then
	lineup:Destroy()
end

local plots, hall = World.build()

-- every machine standing in the world, for the collection book
local machines: { { id: string, model: Model } } = {} -- rooms can grow, so positions are read live
for _, object in Workspace:GetDescendants() do
	local id = object:GetAttribute("ModelId")
	if id then
		-- the book lists one machine per rarity, whatever stage is standing there
		id = string.gsub(id, "^(claw_%a+)_%d$", "%1_1")
		table.insert(machines, { id = id, model = object :: Model })
	end
end

-- sessions --------------------------------------------------------------

type Session = {
	player: Player,
	plot: World.Plot,
	data: Rules.Data,
	save: Save.Session,
	canSave: boolean,
	game: ClawGame.Round?, -- while playing the claw
	morphing: boolean, -- while the claw machine turns into its next stage
	pit: { any }, -- the toys in the claw machine
	pitTier: number,
	pits: { [number]: { any } }, -- one pit per rarity, so switching never rerolls one
	pad: any, -- ToyView of the toy being smashed
	padInfo: { tier: number, power: number, mult: number, trait: string?, size: string?, perVoxel: number, core: number, unit: number, stocked: boolean?, softened: boolean?, misses: number?, lastHit: number? }?,
	mood: any, -- the face of the toy on the pad
	frenzy: Frenzy.State,
	crew: { [string]: any }, -- hired workers on the floor (see Crew)
	stations: { [number]: any }, -- the toys on the worker stations (see StationWork)
	lastToy: string?, -- what the Stocker fetches again
	busyUntil: number, -- no tool can be used before this
	risingUntil: number, -- the toy coming up through the pad cannot be hit yet
	feedAt: number?, -- when the next queued toy goes down the hatch
	held: boolean, -- the only queued toy was just put away, so leave it there
	landsAt: number, -- when the last thrown tool has hit
	readyAt: { [string]: number }, -- per-tool cooldowns
	lastAction: number,
	dirty: boolean,
	hinted: number,
	waiting: number, -- codex rewards ready, to announce new ones
	passes: { [string]: boolean }, -- owned game passes, by Store id
	restricted: boolean, -- Roblox does not allow this player paid random items
}
local sessions: { [Player]: Session } = {}

local function send(player: Player, kind: string, payload: any?)
	toClient:FireClient(player, kind, payload)
end

-- `info` says what it is about, for its picture and color: src/shared/Notices.luau
local function toast(player: Player, text: string, tone: string?, info: { [string]: any }?)
	send(player, "toast", { text = text, tone = tone, info = info })
end

local function character(player: Player): (Model?, BasePart?)
	local model = player.Character
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not model or not humanoid or humanoid.Health <= 0 then
		return nil, nil
	end
	return model, model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(player: Player, position: Vector3, distance: number): boolean
	local _, root = character(player)
	return root ~= nil and (root.Position - position).Magnitude <= distance
end

local function toyBonus(session: Session): number
	return Rules.toyBonus(session.data, Economy, toys)
end

-- the toy bonus with passes and boosts on top: what every sale is paid with
local function saleBonus(session: Session): number
	return (1 + toyBonus(session)) * Checkout.perk(session, "sell") - 1
end

local function snapshot(session: Session)
	local data = session.data
	local waiting = Codex.waiting(data, book)
	if waiting > session.waiting then
		toast(session.player, "Set reward ready! Claim it in your BOOK.", "good", { kind = "reward" })
	end
	session.waiting = waiting
	local stats, costs = {}, {}
	for key, upgrade in Economy.Upgrades do
		local level = (data.upgrades :: any)[key]
		stats[key] = Rules.stat(data, Economy, key)
		costs[key] = { level = level, max = #upgrade.cost, cost = Rules.nextCost(data, Economy, key) }
	end
	-- the room is bought beside the upgrades, but saved on its own
	if Economy.RoomExpansions.open then
		costs.room = { level = data.expansion, max = #Economy.RoomExpansions.cost, cost = Rules.expansionCost(data, Economy) }
	end
	local tiers = {}
	for i, info in Economy.ToyTiers do
		local names = {}
		for _, toy in toysByTier[i] do
			table.insert(names, { id = toy.id, name = toy.name, won = data.won[toy.id] or 0, bonus = Economy.ToyBonus[toy.rarity] })
		end
		tiers[i] = { rarity = info.rarity, value = info.value, stage = Rules.clawStage(data, Economy, i),
			playCost = Rules.playCost(data.coins, Economy, i), toys = names }
	end
	local pad, padInfo = session.pad, session.padInfo
	local stash = {}
	for i, record in data.stash do
		local toy = toys[record.id]
		-- a toy that is no longer in the game keeps its slot in the save, but cannot be shown
		if toy then
			table.insert(stash, {
				slot = i,
				id = toy.id,
				name = toy.name,
				rarity = toy.rarity,
				power = Breaking.power(toy, Config.Rarity[toy.rarity].tier, record.trait, record.size),
				mult = record.mult,
				trait = record.trait,
				size = record.size,
				left = math.clamp(1 - record.removed / toyVoxels[toy.id], 0, 1),
			})
		end
	end
	Conveyor.show(session.plot, data.stash, toys)
	send(session.player, "state", {
		coins = data.coins,
		bagValue = data.bagValue * Rules.sellMultiplier(data, Economy, saleBonus(session)),
		toyBonus = toyBonus(session),
		bagVoxels = data.bagVoxels,
		capacity = stats.bag,
		tier = data.tier,
		clawStage = data.clawStage,
		upgrades = costs,
		stats = stats,
		tiers = tiers,
		bag = Rules.equippedBag(data),
		bags = data.upgrades.bag + 1, -- bags 1 to this are owned
		stash = stash,
		stashMax = Rules.StashMax,
		tools = data.tools,
		toolLevels = data.toolLevels,
		settings = data.settings,
		won = data.won,
		seen = data.seen,
		claimed = data.claimed,
		grabs = data.grabs,
		workers = data.workers,
		resting = data.resting,
		toy = if pad and padInfo
			then {
				id = pad.toy.id,
				name = pad.toy.name,
				rarity = pad.toy.rarity,
				power = padInfo.power,
				left = pad.grid.count,
				total = pad.grid.total,
				core = pad.grid.coreCount, -- the toy is smashed when only these are left
				lastHit = padInfo.lastHit, -- voxels the player's last hit took off
				trait = padInfo.trait,
				size = padInfo.size,
			}
			else nil,
		loose = Loose.count(session.player),
		pad = session.plot.padPosition,
		sell = session.plot.prompts.sell.Parent and (session.plot.prompts.sell.Parent :: BasePart).Position,
		claw = session.plot.prompts.claw.Parent and (session.plot.prompts.claw.Parent :: BasePart).Position,
		plot = session.plot.index,
		expansion = Rules.roomLevel(session.data, Economy),
		playing = session.game ~= nil,
		store = Checkout.state(session),
	})
end

-- a grown room's pad moves to the new middle, with the toy on it, once no swing is in the air
local function settlePad(session: Session)
	local now = os.clock()
	if not World.padDue(session.plot) or now < session.busyUntil or now < session.landsAt then
		return
	end
	local delta = World.movePad(session.plot)
	if session.pad then
		session.pad:shift(delta)
	end
	Loose.shift(session.player, delta)
	session.dirty = true
end

local function refreshPlot(session: Session)
	World.setSize(session.plot, Rules.roomLevel(session.data, Economy))
	settlePad(session)
	World.setStage(session.plot, Rules.storeStage(session.data, Config.StoreStages))
end

-- mini copies of the toys the player has won, each in its best trait and size, rarest first, on the room's shelves
local function refreshTrophies(session: Session)
	local plot = session.plot
	plot.trophies:ClearAllChildren()
	local ids = {}
	for id, count in session.data.won do
		if count > 0 and toys[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ta, tb = Config.Rarity[toys[a].rarity].tier, Config.Rarity[toys[b].rarity].tier
		if ta ~= tb then
			return ta > tb
		end
		return a < b
	end)
	for i, id in ids do
		local at = World.trophyCFrame(plot, i)
		if not at then
			break
		end
		local toy = toys[id]
		local trait, size = Traits.best(session.data.finds[id])
		local sizeInfo = Traits.size(size)
		local scale = Traits.scale(toy.grid, Config.TrophySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3]),
			if sizeInfo then sizeInfo.shelf else 1, Config.TrophyMax, Config.TrophyMax)
		ToyView.new(plot.trophies, toy, at, scale, false, { trait = trait, size = size })
	end
end

-- smash pad ---------------------------------------------------------------

-- what the save keeps about the toy on the pad
local function savePad(session: Session)
	local view, info = session.pad, session.padInfo
	if view and info then
		session.data.pad = {
			id = view.toy.id,
			mult = info.mult,
			removed = view.grid.total - view.grid.count,
			trait = info.trait,
			size = info.size,
			stocked = info.stocked,
		}
	end
end

-- `toward` tosses the pieces to that spot instead of flinging them away from the hit. `rate` is the
-- share of full value they are worth (less than 1 when a worker breaks them).
local function spill(
	session: Session,
	voxels: { VoxelGrid.Voxel },
	from: Vector3,
	maxPieces: number,
	fling: number,
	toward: Vector3?,
	rate: number?
)
	local view, info = session.pad, session.padInfo
	if not info then
		return
	end
	for _, chunk in VoxelGrid.chunk(voxels, maxPieces) do
		local style = view:style(chunk)
		local cf = view:position(chunk.x, chunk.y, chunk.z, chunk.w, chunk.h, chunk.d)
		local away = cf.Position - from
		local flat = Vector3.new(away.X, 0, away.Z)
		local direction = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local velocity = direction * math.random(8, 18) * fling + Vector3.new(0, math.random(14, 30) * math.sqrt(fling), 0)
		if toward then
			velocity = Loose.lob(cf.Position, toward)
		end
		Loose.add(session.player, session.plot.loose, {
			cframe = cf,
			size = (Vector3.new(chunk.w, chunk.h, chunk.d) * view.scale * 0.92):Min(Vector3.one * Config.Debris.MaxEdge),
			color = style.color,
			material = style.material,
			reflectance = style.reflectance,
			velocity = velocity,
			voxels = chunk.voxels * info.unit,
			value = chunk.voxels * info.perVoxel * (rate or 1),
			core = false,
			home = session.plot.padPosition,
		})
	end
end

local function setPad(session: Session, toy: any, mult: number, removed: number, trait: string?, size: string?, stocked: boolean?)
	if session.pad then
		session.pad:destroy()
	end
	session.lastToy = toy.id
	local tier = Config.Rarity[toy.rarity].tier
	local sizeInfo = Traits.size(size)
	local scale = Traits.scale(toy.grid, Config.VoxelSize, if sizeInfo then sizeInfo.scale else 1,
		Config.MaxToyWidth, Config.MaxToyHeight)
	local view = ToyView.new(session.plot.toy, toy, session.plot.padCFrame, scale, true, { trait = trait, size = size }, "glow")
	local worth = mult * Traits.value(trait, size)
	local perVoxel, core = Rules.toyValues(Economy, tier, worth, view.grid.total, view.grid.coreTotal)
	session.pad = view
	-- bag space per voxel: a whole toy fills its tier's target, however detailed it is; a Colossal one more
	local unit = Economy.ToyTiers[tier].voxels / view.grid.total * (if size == "colossal" then Economy.ColossalBulk else 1)
	session.padInfo = { tier = tier, power = Breaking.power(toy, tier, trait, size), mult = mult, trait = trait, size = size, perVoxel = perVoxel, core = core, unit = unit, stocked = stocked }
	-- restore a half-smashed toy by taking the same number of voxels off the top
	removed = math.min(removed, view.grid.total - view.grid.coreTotal - 1)
	if removed > 0 then
		view:remove(view.grid:nearest(view.grid.gx / 2, view.grid.gy, view.grid.gz / 2, removed))
		-- the rebuilt cut is not exactly the old one: anything left in the air drops as parts
		spill(session, view:remove(view.grid:floating()), session.plot.padPosition, 6, 1)
	end
	session.mood = Mood.new(view)
	session.mood:rest()
	savePad(session)
end

-- brings the toy just set down up through the pad, `after` seconds from now
local function deliver(session: Session, after: number)
	local view = session.pad
	if not view then
		return
	end
	view.folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- it moves as one on screen
	view.folder:SetAttribute("Height", view.grid.gy * view.scale)
	view.folder:SetAttribute("Rise", Workspace:GetServerTimeNow() + after)
	local seconds = after + Config.Conveyor.Rise
	session.risingUntil = os.clock() + seconds
	session.busyUntil = math.max(session.busyUntil, session.risingUntil)
end

-- whether a toy is standing in line for the pad
local function queued(session: Session): boolean
	for _, record in session.data.stash do
		if toys[record.id] then
			return true
		end
	end
	return false
end

-- an empty pad takes the toy at the front of the queue, after a moment to grab the Core
local function feedPad(session: Session)
	if session.pad or session.held or session.game or World.padDue(session.plot) or not queued(session) then
		session.feedAt = nil
		return
	end
	local now = os.clock()
	session.feedAt = session.feedAt or now + Config.Conveyor.Wait
	if now < session.feedAt then
		return
	end
	session.feedAt = nil
	for i, record in session.data.stash do
		if toys[record.id] then
			-- out of the line and onto the pad in one step, so a save never sees it twice or not at all
			table.remove(session.data.stash, i)
			Conveyor.drop(session.plot, record)
			setPad(session, toys[record.id], record.mult, record.removed, record.trait, record.size)
			deliver(session, Config.Conveyor.Drop)
			session.dirty = true
			return
		end
	end
end

-- takes the toy off the pad, keeping its record so it can be put back
local function clearPad(session: Session)
	if session.pad then
		session.pad:destroy()
	end
	session.pad, session.padInfo = nil, nil
	session.data.pad = nil
end

-- every ordinary voxel is gone: pop the core and clear the pad
local function finishToy(session: Session)
	local view, info = session.pad, session.padInfo
	if not info then
		return
	end
	local coreVoxels = view.grid:remove(view.grid:allKeys())
	local first = coreVoxels[1]
	local color = Color3.fromRGB(120, 240, 255)
	local position = session.plot.padCFrame * CFrame.new(0, 2, 0)
	if first then
		color = view:style({ x = first.x, y = first.y, z = first.z, w = 1, h = 1, d = 1, p = first.p }).color
		position = view:position(first.x, first.y, first.z, 1, 1, 1)
	end
	Loose.add(session.player, session.plot.loose, {
		cframe = position,
		size = Vector3.new(1.3, 1.3, 1.3),
		color = color,
		material = Enum.Material.Neon,
		velocity = Vector3.new(0, 34, 8),
		voxels = math.max(1, #coreVoxels) * info.unit,
		value = info.core * Rules.stat(session.data, Economy, "core"),
		core = true,
		home = session.plot.padPosition,
	})
	send(session.player, "core", { position = position.Position, color = color, toy = view.toy.id, trait = info.trait, size = info.size, rarity = view.toy.rarity,
		name = Traits.title(view.toy.name, info.trait, info.size) })
	view:destroy()
	session.pad, session.padInfo = nil, nil
	session.data.pad = nil
end

-- where pulled pieces land: toward the player, but never past the debris fence
local function pullSpot(session: Session): Vector3?
	local _, root = character(session.player)
	if not root then
		return nil
	end
	local pad = session.plot.padPosition
	local offset = Vector3.new(root.Position.X - pad.X, 0, root.Position.Z - pad.Z)
	if offset.Magnitude > Config.PullRange then
		offset = offset.Unit * Config.PullRange
	end
	return pad + offset
end

-- shows an attack to everyone close enough to see it, except whoever made it
local function tellNearby(session: Session, kind: string, payload: { [string]: any })
	local _, root = character(session.player)
	if not root then
		return
	end
	payload.who = session.player
	for player in sessions do
		if player ~= session.player and near(player, root.Position, Config.Attack.Tell) then
			send(player, kind, payload)
		end
	end
end

-- the part of a hit that changes the toy
local function strike(session: Session, tool: Tools.Tool, aim: Cuts.Aim, at: Vector3)
	local view, info = session.pad, session.padInfo
	if not view or not info then
		return
	end
	local toward = if tool.pull then pullSpot(session) else nil
	if toward then
		Loose.gather(session.player, toward)
	end
	local level = Rules.toolLevel(session.data, tool.id)
	local big = math.random() < (Rules.toolPerk(Economy, tool, level))
	local n = Rules.voxelsPerSwing(Rules.toolDamage(Economy, tool, level) * Checkout.perk(session, "power") * (if big then 2 else 1),
		info.power, view.grid.total)
	local before = view.grid.count
	local removed = view:remove(Cuts.pick(view.grid, tool.cut, aim, n, tool.shape, math.random))
	spill(session, removed, at, tool.pieces, tool.fling, toward)

	local loose = view.grid:floating()
	if #loose > 0 then
		spill(session, view:remove(loose), at, tool.pieces, tool.fling, toward)
	end
	if view.grid.count < before then
		info.lastHit = before - view.grid.count
	end

	local first = removed[1]
	-- teeth wander, so their dust comes from where they bit
	local shown = if first and tool.bites then view:position(first.x, first.y, first.z, 1, 1, 1).Position else at
	local shows: { [string]: any } = {
		tool = tool.id,
		position = shown,
		color = if first
			then view:style({ x = first.x, y = first.y, z = first.z, w = 2, h = 2, d = 1, p = first.p }).color
			else Color3.new(1, 1, 1),
		count = #removed + #loose,
		big = big,
	}
	send(session.player, "hit", shows)
	tellNearby(session, "hit", table.clone(shows))

	local rules = table.clone(Config.Frenzy)
	rules.Seconds = Rules.stat(session.data, Economy, "frenzy")
	local started = Frenzy.add(session.frenzy, rules, (#removed + #loose) / view.grid.total, os.clock())
	if started then
		-- everything is ready at once, to open the frenzy with a bang
		table.clear(session.readyAt)
	end
	send(session.player, "frenzy", {
		meter = session.frenzy.meter,
		full = Config.Frenzy.Full,
		seconds = if started then rules.Seconds else 0,
	})
	if view.grid.count > view.grid.coreCount and session.mood then
		session.mood:hit((view.grid.count - view.grid.coreCount) / (view.grid.total - view.grid.coreTotal))
	end

	if view.grid.count - view.grid.coreCount <= 0 then
		finishToy(session)
	else
		savePad(session)
	end
	session.dirty = true
end

-- workers ------------------------------------------------------------------

-- the ordinary voxels the Basher must leave on the toy
local function bashFloor(view: any): number
	return math.ceil((view.grid.total - view.grid.coreTotal) * Workers.SmashFloor)
end

-- the voxels the Basher may still take before it must leave the toy to the player
local function bashable(session: Session): number
	local view, info = session.pad, session.padInfo
	if not view or not info or info.softened then
		return 0
	end
	return view.grid.count - view.grid.coreCount - bashFloor(view)
end

-- the toys the Stocker may fetch: the last one on the pad, else the best tier already won
local function restockToy(session: Session): any
	local data = session.data
	local last = session.lastToy and toys[session.lastToy]
	if last and (data.won[last.id] or 0) > 0 then
		return last
	end
	for tier = math.min(data.tier, #toysByTier), 1, -1 do
		for _, toy in toysByTier[tier] do
			if (data.won[toy.id] or 0) > 0 then
				return toy
			end
		end
	end
	return nil
end

Crew.init({
	stationToy = function(tier: number)
		local list = toysByTier[tier]
		return if list and #list > 0 then list[math.random(#list)] else nil
	end,
	canBash = function(session: Session)
		return os.clock() >= session.risingUntil and bashable(session) > 0
	end,
	bash = function(session: Session, from: Vector3, power: number, rate: number)
		local view, info = session.pad, session.padInfo
		local left = bashable(session)
		if not view or not info or left <= 0 then
			return false
		end
		-- chips from the top down, so little is left hanging to fall off
		local px, pz = math.random(0, view.grid.gx), math.random(0, view.grid.gz)
		local py = view.grid.gy
		local n = math.min(left, Rules.voxelsPerSwing(Economy.Weapon.damage[Rules.bestLevel(session.data) + 1] * power,
			info.power, view.grid.total))
		local at = view:position(px, py, pz, 1, 1, 1).Position
		-- a hit can drop a whole hanging piece, so shrink it until it stays above the floor
		local keys = view.grid:nearest(px, py, pz, n)
		while view.grid:ordinaryAfter(keys) < bashFloor(view) do
			if #keys <= 1 then
				-- try elsewhere next swing; after several dead ends the toy is soft enough
				info.misses = (info.misses or 0) + 1
				info.softened = info.misses >= 8
				return false
			end
			keys = view.grid:nearest(px, py, pz, #keys // 2)
		end
		info.misses = 0
		spill(session, view:remove(keys), at, 3, 0.6, nil, rate)
		local loose = view.grid:floating()
		if #loose > 0 then
			spill(session, view:remove(loose), at, 3, 0.6, nil, rate)
		end
		-- the toy minds a worker too, but only the player's own hits fill the smash meter
		if session.mood then
			session.mood:hit((view.grid.count - view.grid.coreCount) / (view.grid.total - view.grid.coreTotal))
		end
		savePad(session)
		session.dirty = true
		return true
	end,
	canStock = function(session: Session)
		-- the line comes first: the Stocker only fetches when nothing is waiting
		if session.pad or session.game or (queued(session) and not session.held) or not restockToy(session) then
			return false
		end
		-- an uncollected Core waits for its owner, which also stops an idle player farming toys
		for _, piece in Loose.list(session.player) do
			if piece.core then
				return false
			end
		end
		return true
	end,
	stock = function(session: Session, rate: number)
		local toy = restockToy(session)
		setPad(session, toy, rate, 0, nil, nil, true)
		session.dirty = true
	end,
	collect = function(session: Session, voxels: number, value: number)
		return Rules.collect(session.data, Economy, voxels, value)
	end,
	bagFull = function(session: Session)
		return session.data.bagVoxels >= Rules.stat(session.data, Economy, "bag") - 1
	end,
	sell = function(session: Session, share: number)
		local earned = Rules.sell(session.data, Economy, saleBonus(session), share)
		if earned > 0 then
			toast(session.player, `{Workers.List[2].name} sold your bag`, "good", { kind = "sale", amount = earned })
			session.dirty = true
		end
		return earned
	end,
})

local function swing(session: Session, payload: any)
	if type(payload) ~= "table" or session.game then
		return
	end
	local tool = Tools.get(payload.tool)
	if not tool or not Rules.ownsTool(session.data, tool) then
		return
	end
	local view = session.pad
	local now = os.clock()
	-- the 0.9 allows for uneven delivery of the client's messages
	if not view or now < session.busyUntil or now < (session.readyAt[tool.id] or 0) then
		return
	end
	local model, root = character(session.player)
	if not model or not root or (root.Position - session.plot.padPosition).Magnitude > tool.reach then
		return
	end
	-- the tool has to be in the character's hand
	local held = model:FindFirstChildOfClass("Tool")
	if not held or held:GetAttribute("SmashTool") ~= tool.id then
		return
	end
	local frenzied = Frenzy.left(session.frenzy, now) > 0
	session.busyUntil = now + tool.interval * 0.9 * (if frenzied then Config.Frenzy.Interval else 1)
	if tool.cooldown > 0 then
		local seconds = tool.cooldown * Checkout.perk(session, "recharge")
			* select(2, Rules.toolPerk(Economy, tool, Rules.toolLevel(session.data, tool.id))) * (if frenzied then Config.Frenzy.Cooldown else 1)
		session.readyAt[tool.id] = now + seconds * 0.98
		send(session.player, "cooldown", { tool = tool.id, seconds = seconds })
	end

	-- aim is only a hint: a point away from the toy falls back to the side facing the player
	local aim = payload.aim
	local target = root.Position
	if typeof(aim) == "Vector3" and aim == aim and (aim - session.plot.padPosition).Magnitude < Config.MaxToyHeight + 8 then
		target = aim
	end
	local px, py, pz = view:toVoxel(target)
	px = math.clamp(px, 0, view.grid.gx)
	py = math.clamp(py, 0, view.grid.gy)
	pz = math.clamp(pz, 0, view.grid.gz)
	local hit = view.cframe * CFrame.new(
		(px - view.grid.gx / 2) * view.scale,
		py * view.scale,
		(pz - view.grid.gz / 2) * view.scale
	)

	local fromX, _, fromZ = view:toVoxel(root.Position)
	local where: Cuts.Aim = { x = px, y = py, z = pz, fromX = fromX, fromZ = fromZ }
	local function land()
		-- only the toy that was aimed at can be hit
		if sessions[session.player] == session and session.pad == view then
			strike(session, tool, where, hit.Position)
		end
	end
	-- the player's own screen started the swing one trip ago, so the wait is that much shorter
	local pace = if frenzied then Config.Frenzy.Interval else 1
	local windUp = AttackPose.get(tool.id).hit * pace
	-- the pad stays put until the last bite has landed
	session.landsAt = os.clock() + windUp + tool.delay + ((tool.bites or 1) - 1) * (tool.biteGap or 0)
	tellNearby(session, "attack", { tool = tool.id, to = hit.Position, speed = 1 / pace })
	task.delay(math.max(0, windUp - session.player:GetNetworkPing()), function()
		if tool.delay == 0 then
			land()
			return
		end
		if sessions[session.player] ~= session then
			return
		end
		local shot = { tool = tool.id, from = root.Position, to = hit.Position, delay = tool.delay }
		send(session.player, "launch", shot)
		tellNearby(session, "launch", table.clone(shot))
		for bite = 1, tool.bites or 1 do
			task.delay(tool.delay + (bite - 1) * (tool.biteGap or 0), land)
		end
	end)
end

-- claw machine ------------------------------------------------------------

ClawGame.init({
	toysByTier = toysByTier,
	toys = toys,
	send = send,
	toast = toast,
	tellOthers = function(player: Player, text: string, info: { [string]: any }?)
		for other in sessions do
			if other ~= player then
				toast(other, text, "good", info)
			end
		end
	end,
	near = near,
	alive = function(session: Session)
		return sessions[session.player] == session
	end,
	win = function(session: Session, toy: any, mult: number, trait: string?, size: string?): number
		-- the Stocker may have put a toy down while the claw was playing
		if session.pad and session.padInfo and session.padInfo.stocked then
			clearPad(session)
		end
		-- with a line waiting the new toy joins the back of it; a pad held empty takes it straight
		local lined = not session.held and queued(session) and #session.data.stash < Rules.StashMax
		session.held = false
		if session.pad or lined then
			table.insert(session.data.stash, { id = toy.id, mult = mult, removed = 0, trait = trait, size = size })
		else
			setPad(session, toy, mult, 0, trait, size)
			deliver(session, 0.2)
		end
		refreshTrophies(session)
		return Rules.sellMultiplier(session.data, Economy, saleBonus(session))
	end,
})

ClawUpgrade.init({
	send = send,
	toast = toast,
	alive = function(session: Session)
		return sessions[session.player] == session
	end,
	refresh = refreshPlot,
})

-- accept the client's press time only if it is close to the server's clock
local function pressTime(stamp: any): number?
	local now = Workspace:GetServerTimeNow()
	if type(stamp) ~= "number" or stamp ~= stamp or stamp > now + 0.15 or stamp < now - Config.Claw.Latency then
		return nil
	end
	return stamp
end

-- puts every unlocked tool in the backpack, in shop order so hotbar numbers stay put
local function giveTools(session: Session)
	local backpack = session.player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local model = session.player.Character
	for _, info in Tools.List do
		local held = model and model:FindFirstChild(info.name)
		if Rules.ownsTool(session.data, info) and not held and not backpack:FindFirstChild(info.name) then
			ToolView.new(info, Tiers.of(Rules.toolLevel(session.data, info.id), #Economy.Weapon.cost)).Parent = backpack
		end
	end
end

-- a weapon that reached a new tier is built again in its new look; the client takes it back in hand
local function remakeTool(session: Session, info: any)
	for _, place in { session.player.Character, session.player:FindFirstChildOfClass("Backpack") } do
		local old = place and place:FindFirstChild(info.name)
		if old then
			old:Destroy()
		end
	end
	giveTools(session)
end

-- above the handlers: a local function declared below `handlers.buy` is not visible inside it
local function wearBag(session: Session)
	BagView.wear(session.player.Character, Bags.List[Rules.equippedBag(session.data)])
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.play = function(session, tier)
	if not ClawUpgrade.busy(session) then
		ClawGame.play(session, tier)
	end
end

handlers.noshow = function(session)
	ClawGame.refuse(session)
end

handlers.drop = function(session, payload)
	if type(payload) == "table" and pressTime(payload.time) then
		ClawGame.drop(session, payload)
	end
end

handlers.settle = function(session, payload)
	if type(payload) == "table" and pressTime(payload.time) then
		ClawGame.settle(session, payload)
	end
end

handlers.press = function(session, payload)
	if type(payload) == "table" and pressTime(payload.time) then
		ClawGame.press(session, payload)
	end
end

handlers.swing = swing

-- too few coins, and how many are missing (no cost: there is nothing left to buy)
local function short(session: Session, cost: number?)
	if cost and cost > session.data.coins then
		toast(session.player, "You still need", "warn", { kind = "broke", amount = math.ceil(cost - session.data.coins) })
	else
		toast(session.player, "You can't buy that right now.", "warn")
	end
end

-- a press is never dropped without a word
local function playing(session: Session): boolean
	if session.game then
		toast(session.player, "Finish your claw turn first.", "warn", { kind = "claw" })
	end
	return session.game ~= nil
end

-- a request names the thing, or is { id, tier = true } to buy every level up to its next tier
local function wanted(payload: any): (string?, boolean)
	if type(payload) == "table" then
		return if type(payload.id) == "string" then payload.id else nil, payload.tier == true
	end
	return if type(payload) == "string" then payload else nil, false
end

-- Pays for levels and tells the client, which shows it happen. Returns true if a new tier was reached.
local function climb(session: Session, kind: string, id: string, step: Rules.Step, toTier: boolean): (boolean, boolean)
	local before = Tiers.of(step.level, step.max)
	local count, price = Rules.climb(session.data, step, toTier)
	if count == 0 then
		short(session, price)
		return false, false
	end
	local level = step.level + count
	local tier = Tiers.of(level, step.max)
	send(session.player, "bought", { key = kind, id = id, level = level, from = before, tier = tier })
	refreshPlot(session)
	session.dirty = true
	return true, tier > before
end

handlers.buy = function(session, payload)
	local key, toTier = wanted(payload)
	if not key or not Economy.Upgrades[key] or playing(session) then
		return
	end
	if climb(session, "gear", key, Rules.gearStep(session.data, Economy, key), toTier) and key == "bag" then
		wearBag(session)
	end
end

handlers.upgradeTool = function(session, payload)
	local id, toTier = wanted(payload)
	local tool = Tools.get(id)
	if not tool or not Rules.ownsTool(session.data, tool) or playing(session) then
		return
	end
	local _, changed = climb(session, "weapon", tool.id, Rules.weaponStep(session.data, Economy, tool.id), toTier)
	if changed then
		remakeTool(session, tool)
	end
end

handlers.expand = function(session)
	if not Economy.RoomExpansions.open or session.game or ClawUpgrade.busy(session) then
		return
	end
	if Rules.expand(session.data, Economy) then
		refreshPlot(session)
		refreshTrophies(session)
		ClawGame.stock(session, session.pitTier) -- the machine moved with the wall
		send(session.player, "bought", { key = "room" })
		local width, depth = Rooms.size(session.data.expansion)
		toast(session.player, `Room expanded to {width} x {depth}!`, "good", { kind = "room" })
		session.dirty = true
	else
		short(session, Rules.expansionCost(session.data, Economy))
	end
end

handlers.buyTool = function(session, id)
	local tool = Tools.get(id)
	if not tool or session.game or Rules.ownsTool(session.data, tool) then
		return
	end
	if Rules.buyTool(session.data, tool) then
		giveTools(session)
		send(session.player, "bought", { key = "tool", tool = tool.id })
		toast(session.player, `{tool.name} unlocked!`, "good", { kind = "tool", tool = tool.id })
		session.dirty = true
	else
		short(session, tool.cost)
	end
end

handlers.hire = function(session, payload)
	local id, toTier = wanted(payload)
	local info = Workers.get(id)
	if not info or playing(session) then
		return
	end
	local hired = Workers.level(session.data, info.id) > 0
	if not hired and session.data.tier < info.tier then
		short(session, nil)
		return
	end
	local done = climb(session, "worker", info.id, Workers.step(session.data, info.id), toTier and hired)
	if done and not hired then
		toast(session.player, `{info.name} joined your crew!`, "good", { kind = "hired", worker = info.id })
	end
end

handlers.restWorker = function(session, id)
	local info = Workers.get(id)
	if not info or Workers.level(session.data, info.id) == 0 then
		return
	end
	session.data.resting[info.id] = if session.data.resting[info.id] then nil else true
	session.dirty = true
end

handlers.equipBag = function(session, index)
	if type(index) ~= "number" or playing(session) then
		return
	end
	if Rules.equipBag(session.data, Economy, index) then
		wearBag(session)
		session.dirty = true
	elseif index >= 1 and index <= session.data.upgrades.bag + 1 then
		toast(session.player, "That bag is too small for what you carry. Sell first.", "warn", { kind = "bagFull", bag = index })
	end
end

-- puts a toy from the inventory on the pad; the toy already there goes into its slot
handlers.placeToy = function(session, slot)
	if type(slot) ~= "number" or playing(session) then
		return
	end
	local record = session.data.stash[slot]
	if not record or not toys[record.id] then
		return
	end
	local current = session.data.pad
	clearPad(session)
	-- a fetched toy is a loan: it is never kept in the inventory
	if current and not current.stocked then
		session.data.stash[slot] = current
	else
		table.remove(session.data.stash, slot)
	end
	setPad(session, toys[record.id], record.mult, record.removed, record.trait, record.size)
	deliver(session, 0.2)
	session.held = false
	session.dirty = true
end

handlers.storeToy = function(session)
	local current = session.data.pad
	if playing(session) or not session.pad or not current then
		return
	end
	if current.stocked then
		clearPad(session)
		session.dirty = true
		return
	end
	if #session.data.stash >= Rules.StashMax then
		toast(session.player, "Smash a toy to make room.", "warn", { kind = "shelfFull" })
		return
	end
	table.insert(session.data.stash, current)
	clearPad(session)
	-- it goes to the back of the line; alone there, it stays until picked or another is won
	session.held = #session.data.stash == 1
	session.dirty = true
end

handlers.claim = function(session, id)
	if type(id) ~= "string" then
		return
	end
	local coins = Codex.claim(session.data, book, id)
	if coins then
		session.data.coins += coins
		send(session.player, "bought", { key = "codex" })
		toast(session.player, "Coins from your book", "good", { kind = "prize", amount = coins })
		session.dirty = true
	end
end

-- the title screen's camera is about to fly past a spot: send that part of the map
handlers.tour = function(session, index)
	local spot = type(index) == "number" and Tour.spots(session.plot.index, Rules.roomLevel(session.data, Economy))[index]
	if spot then
		pcall(function()
			session.player:RequestStreamAroundAsync(spot.focus, 5)
		end)
	end
end

-- the "My room" button, the guide card and characters who offer the way home
handlers.goRoom = function(session)
	Teleport.go(session.player, session.plot.doorCFrame)
end

Teleport.init({
	send = send,
	body = function(player)
		return (character(player))
	end,
	allowed = function(player)
		local session = sessions[player]
		return session ~= nil and not session.game
	end,
})

handlers.setting = function(session, payload)
	if type(payload) == "table" and Settings.valid(payload.id, payload.value) then
		session.data.settings[payload.id] = payload.value
		session.dirty = true
	end
end

-- the sound picker's choices (client/SoundLab.luau). Studio only; kept among the settings, which hold
-- on to ids the menu does not know.
handlers.soundPicks = function(session, picks)
	if not RunService:IsStudio() or type(picks) ~= "table" then
		return
	end
	for id, version in picks do
		if Sounds.valid(id, version) then
			session.data.settings["snd_" .. id] = table.find(Sounds.Styles, version) or 0
			session.dirty = true
		end
	end
end

-- a price in the Robux shop
handlers.buyRobux = function(session, id)
	if not session.game then
		Checkout.request(session, id)
	end
end

handlers.ready = function(session)
	ClawGame.stock(session, session.pitTier)
	session.dirty = true
end

toServer.OnServerEvent:Connect(function(player, kind, payload)
	local session = sessions[player]
	local handler = type(kind) == "string" and handlers[kind]
	if not session or not handler then
		return
	end
	-- simple flood guard; QTE presses are limited by the game state itself
	local now = os.clock()
	if kind ~= "press" and kind ~= "drop" and kind ~= "settle" and kind ~= "swing" and kind ~= "noshow" and now - session.lastAction < 0.08 then
		return
	end
	session.lastAction = now
	handler(session, payload)
end)

-- players -----------------------------------------------------------------

-- new players start in their room beside something to do; later they arrive in the hall
local function arrival(session: Session): CFrame
	local plot = session.plot
	if next(session.data.won) then
		return plot.hallCFrame
	end
	return if session.pad then plot.padSpawnCFrame else plot.spawnCFrame
end

-- a free first toy, once, so a new player can smash before learning the claw
local function giveStarter(session: Session)
	local data = session.data
	local fresh = data.grabs == 0 and data.coins == 0 and data.bagVoxels == 0 and next(data.won) == nil
	if Config.StarterToy and fresh and not data.starter and not data.pad then
		data.starter = true
		setPad(session, toysByTier[1][1], 1, 0)
	end
end

local function onCharacter(session: Session, model: Model)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local function group(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Players"
		end
	end
	for _, part in model:GetDescendants() do
		group(part)
	end
	model.DescendantAdded:Connect(group)
	-- a short delay, so the engine's own spawn placement does not override ours
	task.delay(0.1, function()
		if model.Parent then
			local at = arrival(session)
			model:PivotTo(at)
			-- turning the character does not turn the camera, so the client does that
			send(session.player, "face", at)
			giveTools(session)
			wearBag(session)
			Teleport.stand(session.player, at)
		end
	end)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			ClawGame.cancel(session)
			send(session.player, "cancel")
			if sessions[session.player] == session then -- not while leaving
				Teleport.died(session.player)
			end
		end)
	end
end

local VIP_COLOR = Color3.fromRGB(255, 217, 46)
local signColors: { [any]: Color3 } = {} -- every room's own sign color
for _, plot in plots do
	signColors[plot] = plot.sign.TextColor3
end
local function paintSign(session: Session)
	local vip = Checkout.perk(session, "sign") > 1
	session.plot.sign.Text = (if vip then "★ " else "") .. `{string.upper(session.player.DisplayName)}'S FACTORY` .. (if vip then " ★" else "")
	session.plot.sign.TextColor3 = if vip then VIP_COLOR else signColors[session.plot]
end

Checkout.init({
	sessions = sessions,
	send = send,
	toast = toast,
	save = function(session)
		-- receipts share the data table, so a write holding the newest one holds the goods too
		local newest = session.data.receipts[#session.data.receipts]
		return session.save.commit(function(saved)
			return newest == nil or table.find(saved.receipts or {}, newest) ~= nil
		end)
	end,
	refresh = function(session)
		giveTools(session)
		paintSign(session)
	end,
})

-- loose parts still on the floor go into the bag, so leaving never costs money
local function bankLoose(player: Player, data: Rules.Data)
	local voxels, value = Loose.drain(player)
	Rules.bank(data, Economy, voxels, value)
end

-- one step of a player leaving: a step that fails is reported, and the save and the room still get their turn
local function leaveStep(name: string, run: () -> ())
	local ok, problem = pcall(run)
	if not ok then
		warn(`[Leave] {name}: {problem}`)
	end
end

local function removePlayer(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	local plot = session.plot
	Teleport.forget(player)
	leaveStep("conversation", function()
		Npcs.forget(player)
	end)
	leaveStep("claw game", function()
		ClawGame.cancel(session)
	end)
	leaveStep("loose parts", function()
		bankLoose(player, session.data)
	end)
	leaveStep("save", session.save.close)
	leaveStep("workers", function()
		Crew.clear(session)
	end)
	leaveStep("toy", function()
		if session.pad then
			session.pad:destroy()
		end
	end)
	leaveStep("queue belt", function()
		Conveyor.clear(plot)
	end)
	leaveStep("trophies", function()
		plot.trophies:ClearAllChildren()
		plot.loose:ClearAllChildren()
	end)
	leaveStep("room size", function()
		World.setSize(plot, 0)
		World.movePad(plot)
	end)
	leaveStep("room stage", function()
		World.setStage(plot, 0)
	end)
	leaveStep("claw machine", function()
		ClawUpgrade.reset(plot)
	end)
	leaveStep("streaming", function()
		-- Roblox forgets a player who has left, and errors when asked to; one whose save moved away is still here
		if player:IsDescendantOf(game) then
			plot.machine:RemovePersistentPlayer(player)
		end
	end)
	leaveStep("sign", function()
		plot.sign.Text = "OPEN FACTORY"
		plot.sign.TextColor3 = signColors[plot]
		plot.model:SetAttribute("Owner", nil)
	end)
	plot.owner = nil -- last, so nobody moves into a room that is still being cleared
end

local joining: { [Player]: boolean } = {}

local function addPlayer(player: Player)
	if sessions[player] or joining[player] then
		return
	end
	joining[player] = true
	local save, problem = saves.open(player, {
		onClosing = function(data)
			local session = sessions[player]
			if session then
				leaveStep("claw game", function()
					ClawGame.cancel(session) -- shutting down mid-game gives the fee back
				end)
			end
			leaveStep("loose parts", function()
				bankLoose(player, data)
			end)
		end,
		onLost = function()
			if sessions[player] then
				removePlayer(player)
				player:Kick("Your save was opened on another server. Please join again.")
			end
		end,
	})
	joining[player] = nil
	if not save then
		if player.Parent then
			player:Kick(problem)
		end
		return
	end
	if not player.Parent then
		save.close()
		return
	end
	local plot: World.Plot? = nil
	for _, candidate in plots do
		if not candidate.owner then
			plot = candidate
			break
		end
	end
	if not plot then
		save.close()
		player:Kick("Every factory on this server is taken. Please join again.")
		return
	end
	plot.owner = player
	plot.model:SetAttribute("Owner", player.UserId)
	plot.machine:AddPersistentPlayer(player) -- always loaded for its owner, however far away they are
	local session: Session = {
		player = player,
		plot = plot,
		data = save.data,
		save = save,
		canSave = save.persists(),
		game = nil,
		morphing = false,
		pit = {},
		pitTier = 0,
		pits = {},
		pad = nil,
		padInfo = nil,
		mood = nil,
		frenzy = Frenzy.new(),
		busyUntil = 0,
		landsAt = 0,
		risingUntil = 0,
		feedAt = nil,
		held = false,
		crew = {},
		stations = {},
		readyAt = {},
		lastAction = 0,
		dirty = true,
		hinted = 0,
		waiting = 0,
		passes = {},
		restricted = true,
	}
	sessions[player] = session
	paintSign(session)
	task.spawn(Checkout.join, session)
	Rules.restorePad(session.data, function(id)
		return toys[id] ~= nil
	end)
	local pad = session.data.pad
	if pad then
		setPad(session, toys[pad.id], pad.mult, pad.removed, pad.trait, pad.size, pad.stocked)
	end
	giveStarter(session)
	refreshPlot(session) -- first, because a bigger room moves the machine
	ClawGame.stock(session, session.data.tier)
	ClawUpgrade.sign(session)
	refreshTrophies(session)

	player.CharacterAdded:Connect(function(model)
		onCharacter(session, model)
	end)
	if player.Character then
		task.spawn(onCharacter, session, player.Character)
	end
	if saves.test then
		toast(player, `Test save "{saves.test}". Your real save is untouched.`, "warn", { kind = "save" })
	end
	if not session.canSave then
		toast(player, "Saving is off here, so progress will reset when you leave.", "warn", { kind = "save" })
	end
end

Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(removePlayer)
for _, player in Players:GetPlayers() do
	task.spawn(addPlayer, player)
end

-- pickup and state updates, 10 times a second
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	local step = elapsed
	elapsed = 0
	Npcs.step()
	for player, session in sessions do
		local _, root = character(player)
		local before = Loose.count(player)
		if root then
			for _, machine in machines do
				local away = root.Position - machine.model:GetPivot().Position
				if
					not session.data.seen[machine.id]
					and Vector3.new(away.X, 0, away.Z).Magnitude <= Config.Codex.SeeRange
				then
					session.data.seen[machine.id] = true
					session.dirty = true
					local entry = Catalog.get(machine.id)
					toast(player, `{if entry then (string.gsub(entry.name, " I$", "")) else machine.id}`, "good", { kind = "found", machine = machine.id })
				end
			end
		end
		settlePad(session)
		feedPad(session)
		Checkout.tick(session, step)
		local full = false
		local picked = Loose.step(player, step, root and root.Position, function(voxels, value)
			local taken, takenValue = Rules.collect(session.data, Economy, voxels, value)
			if taken == 0 then
				full = true
			end
			return taken, takenValue
		end, Bags.List[Rules.equippedBag(session.data)].reach * Checkout.perk(session, "reach") * Rules.stat(session.data, Economy, "magnet"))
		if #picked > 0 then
			send(player, "pickup", { count = #picked })
			session.dirty = true
		end
		Crew.step(session)
		if Loose.count(player) ~= before then
			session.dirty = true
		end
		if full and os.clock() - session.hinted > 4 then
			session.hinted = os.clock()
			toast(player, "Sell your parts at the counter.", "warn", { kind = "bagFull", bag = Rules.equippedBag(session.data) })
		end
		if session.dirty then
			session.dirty = false
			snapshot(session)
		end
	end
end)

-- selling, at the counter, the hall cart or in a conversation
local function sell(session: Session)
	local earned = Rules.sell(session.data, Economy, saleBonus(session))
	if earned > 0 then
		send(session.player, "sold", { coins = earned, total = session.data.coins })
	else
		toast(session.player, "Smash a toy and collect the parts.", "warn", { kind = "bagEmpty", bag = Rules.equippedBag(session.data) })
	end
	session.dirty = true
end

-- characters and their conversations (Npcs.luau); not while the claw game is running
local function screen(kind: string): (Player) -> ()
	return function(player)
		send(player, kind)
	end
end
Npcs.init(plots, hall, {
	context = function(player)
		local session = sessions[player]
		if not session or session.game or ClawUpgrade.busy(session) or not character(player) then
			return nil
		end
		local data = session.data
		local won = 0
		for id, count in data.won do
			if count > 0 and toys[id] then
				won += 1
			end
		end
		local bonus = toyBonus(session)
		return {
			name = player.DisplayName,
			coins = data.coins,
			bag = math.floor(data.bagValue * Rules.sellMultiplier(data, Economy, saleBonus(session)) + 1e-6),
			voxels = data.bagVoxels,
			won = won,
			toys = #allToys,
			bonus = math.round(bonus * 1000) / 10,
		}
	end,
	position = function(player)
		local _, root = character(player)
		return root and root.Position
	end,
	send = send,
	sell = function(player)
		local session = sessions[player]
		if session then
			sell(session)
		end
	end,
	actions = {
		openUpgrades = screen("openUpgrades"),
		openTools = screen("openTools"),
		openBags = screen("openBags"),
		openBook = screen("openBook"),
		goRoom = function(player)
			local session = sessions[player]
			if session then
				handlers.goRoom(session, nil)
			end
		end,
	},
})

handlers.choose = function(session, payload)
	Npcs.choose(session.player, payload)
end

handlers.leaveTalk = function(session)
	Npcs.stop(session.player)
end

-- what each room's prompts do
for _, plot in plots do
	ClawUpgrade.reset(plot)
	local function owner(player: Player): Session?
		local session = sessions[player]
		return if session and session.plot == plot then session else nil
	end
	plot.prompts.sell.Triggered:Connect(function(player)
		local session = owner(player)
		if session then
			sell(session)
		end
	end)
	plot.prompts.claw.Triggered:Connect(function(player)
		local session = owner(player)
		if session and not session.game then
			send(player, "openMachine")
		end
	end)
	plot.prompts.clawUp.Triggered:Connect(function(player)
		local session = owner(player)
		if session then
			ClawUpgrade.buy(session)
		end
	end)
	plot.prompts.shop.Triggered:Connect(function(player)
		local session = owner(player)
		if session and not session.game then
			send(player, "openUpgrades")
		end
	end)
end

-- the walk-in shops: the counter opens the buy screen, a stand opens it on that item
for _, offer in hall.shopOffers do
	local message = if offer.kind == "bag" then "openBags" else "openTools"
	offer.prompt.Triggered:Connect(function(player)
		local session = sessions[player]
		if session and not session.game then
			send(player, message, { item = offer.item })
		end
	end)
end

-- the rarest toy in the game stands at the far end of the hall
do
	local tier = #toysByTier
	local toy = toysByTier[tier][1]
	local scale = Config.StatueSize / math.max(toy.grid[1], toy.grid[2], toy.grid[3])
	ToyView.new(hall.model, toy, hall.statue, scale, false)
end

local function refreshLeaderboard()
	local rows = {}
	for player, session in sessions do
		table.insert(rows, { name = player.DisplayName, coins = session.data.coins })
	end
	table.sort(rows, function(a, b)
		return a.coins > b.coins
	end)
	local lines = { "RICHEST SMASHERS" }
	for i, row in rows do
		table.insert(lines, `{i}. {row.name}   {row.coins} coins`)
	end
	for _ = #rows + 1, #plots do
		table.insert(lines, "-")
	end
	hall.leaderboard.Text = table.concat(lines, "\n")
end

task.spawn(function()
	while true do
		refreshLeaderboard()
		task.wait(2)
	end
end)
