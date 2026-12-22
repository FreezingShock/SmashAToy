-- Server: owns every win, hit, coin and upgrade. Clients only send requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Bags = require(Shared.Bags)
local Codex = require(Shared.Codex)
local Config = require(Shared.Config)
local Cuts = require(Shared.Cuts)
local Economy = require(Shared.Economy)
local Catalog = require(Shared.Models.Catalog)
local Rooms = require(Shared.Rooms)
local Rules = require(Shared.Rules)
local Settings = require(Shared.Settings)
local Tools = require(Shared.Tools)
local Traits = require(Shared.Traits)
local VoxelGrid = require(Shared.VoxelGrid)
local Workers = require(Shared.Workers)

local BagView = require(script.BagView)
local Build = require(script.Build)
local Crew = require(script.Crew)
local Loose = require(script.Loose)
local Npcs = require(script.Npcs)
local Save = require(script.Save)
local ToolView = require(script.ToolView)
local ToyView = require(script.ToyView)
local World = require(script.World)

local Q = Config.Qte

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
		table.insert(machines, { id = id, model = object :: Model })
	end
end

-- sessions --------------------------------------------------------------

type Beat = { name: string, start: number, target: number, result: string? }
type Prize = { toy: any, trait: string?, size: string? }
type Game = {
	tier: number,
	phase: string, -- "aim" or "beats"
	start: number,
	prize: Prize?,
	beats: { Beat },
	index: number,
	shelf: { Prize },
}
type Session = {
	player: Player,
	plot: World.Plot,
	data: Rules.Data,
	canSave: boolean,
	game: Game?,
	pad: any, -- ToyView of the toy being smashed
	padInfo: { tier: number, mult: number, trait: string?, size: string?, perVoxel: number, core: number, unit: number, stocked: boolean?, softened: boolean?, misses: number? }?,
	crew: { [string]: any }, -- hired workers on the floor (see Crew)
	lastToy: string?, -- what the Stocker fetches again
	busyUntil: number, -- no tool can be used before this
	readyAt: { [string]: number }, -- per-tool cooldowns
	lastAction: number,
	dirty: boolean,
	hinted: number,
	waiting: number, -- codex rewards ready, to announce new ones
}
local sessions: { [Player]: Session } = {}
local rng = Random.new()

local function send(player: Player, kind: string, payload: any?)
	toClient:FireClient(player, kind, payload)
end

local function toast(player: Player, text: string, tone: string?)
	send(player, "toast", { text = text, tone = tone })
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

local function snapshot(session: Session)
	local data = session.data
	local waiting = Codex.waiting(data, book)
	if waiting > session.waiting then
		toast(session.player, "Set reward ready! Claim it in your BOOK.", "good")
	end
	session.waiting = waiting
	local stats, costs = {}, {}
	for key, level in data.upgrades :: any do
		stats[key] = Rules.stat(data, Economy, key)
		costs[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
	end
	-- the room is bought beside the upgrades, but saved on its own
	costs.room = { level = data.expansion, max = #Economy.RoomExpansions.cost, cost = Rules.expansionCost(data, Economy) }
	local tiers = {}
	for i, info in Economy.ToyTiers do
		local names = {}
		for _, toy in toysByTier[i] do
			table.insert(names, { name = toy.name, won = data.won[toy.id] or 0, bonus = Economy.ToyBonus[toy.rarity] })
		end
		tiers[i] = { rarity = info.rarity, value = info.value, unlockCost = info.unlockCost, toys = names }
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
				mult = record.mult,
				trait = record.trait,
				size = record.size,
				left = math.clamp(1 - record.removed / toyVoxels[toy.id], 0, 1),
			})
		end
	end
	send(session.player, "state", {
		coins = data.coins,
		bagValue = data.bagValue * Rules.sellMultiplier(data, Economy, toyBonus(session)),
		toyBonus = toyBonus(session),
		bagVoxels = data.bagVoxels,
		capacity = stats.bag,
		tier = data.tier,
		upgrades = costs,
		stats = stats,
		tiers = tiers,
		bag = Rules.equippedBag(data),
		bags = data.upgrades.bag + 1, -- bags 1 to this are owned
		stash = stash,
		stashMax = Rules.StashMax,
		tools = data.tools,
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
				left = pad.grid.count,
				total = pad.grid.total,
				trait = padInfo.trait,
				size = padInfo.size,
			}
			else nil,
		loose = Loose.count(session.player),
		pad = session.plot.padPosition,
		sell = session.plot.prompts.sell.Parent and (session.plot.prompts.sell.Parent :: BasePart).Position,
		claw = session.plot.prompts.claw.Parent and (session.plot.prompts.claw.Parent :: BasePart).Position,
		plot = session.plot.index,
		playing = session.game ~= nil,
	})
end

local function refreshPlot(session: Session)
	World.setSize(session.plot, session.data.expansion)
	World.setStage(session.plot, Rules.storeStage(session.data, Config.StoreStages))
	World.setUnlocked(session.plot, session.data.tier)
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
	-- bag space per voxel: a whole toy always fills its tier's target, however detailed it is
	local unit = Economy.ToyTiers[tier].voxels / view.grid.total
	session.padInfo = { tier = tier, mult = mult, trait = trait, size = size, perVoxel = perVoxel, core = core, unit = unit, stocked = stocked }
	-- restore a half-smashed toy by taking the same number of voxels off the top
	removed = math.min(removed, view.grid.total - view.grid.coreTotal - 1)
	if removed > 0 then
		view:remove(view.grid:nearest(view.grid.gx / 2, view.grid.gy, view.grid.gz / 2, removed))
		-- the rebuilt cut is not exactly the old one: anything left in the air drops as parts
		spill(session, view:remove(view.grid:floating()), session.plot.padPosition, 6, 1)
	end
	savePad(session)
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
		value = info.core,
		core = true,
		home = session.plot.padPosition,
	})
	send(session.player, "core", { position = position.Position, color = color })
	toast(session.player, `{Traits.title(view.toy.name, info.trait, info.size)} smashed! Grab the Core.`, "good")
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
	local n = Rules.voxelsPerSwing(session.data, Economy, info.tier, view.grid.total, tool.power / Traits.health(info.size))
	local removed = view:remove(Cuts.pick(view.grid, tool.cut, aim, n, tool.shape, math.random))
	spill(session, removed, at, tool.pieces, tool.fling, toward)

	local loose = view.grid:floating()
	if #loose > 0 then
		spill(session, view:remove(loose), at, tool.pieces, tool.fling, toward)
	end

	local first = removed[1]
	-- teeth wander, so their dust comes from where they bit
	local shown = if first and tool.bites then view:position(first.x, first.y, first.z, 1, 1, 1).Position else at
	send(session.player, "hit", {
		tool = tool.id,
		position = shown,
		color = if first
			then view:style({ x = first.x, y = first.y, z = first.z, w = 2, h = 2, d = 1, p = first.p }).color
			else Color3.new(1, 1, 1),
		count = #removed + #loose,
	})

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
	canBash = function(session: Session)
		return bashable(session) > 0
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
		local n = math.min(left, Rules.voxelsPerSwing(session.data, Economy, info.tier, view.grid.total, power / Traits.health(info.size)))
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
		savePad(session)
		session.dirty = true
		return true
	end,
	canStock = function(session: Session)
		if session.pad or session.game or not restockToy(session) then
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
		local earned = Rules.sell(session.data, Economy, toyBonus(session), share)
		if earned > 0 then
			toast(session.player, `Penny sold your bag for {earned} coins.`, "good")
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
	session.busyUntil = now + tool.interval * 0.9
	if tool.cooldown > 0 then
		session.readyAt[tool.id] = now + tool.cooldown * 0.98
		send(session.player, "cooldown", { tool = tool.id, seconds = tool.cooldown })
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
	if tool.delay == 0 then
		strike(session, tool, where, hit.Position)
		return
	end
	send(session.player, "launch", { tool = tool.id, from = root.Position, to = hit.Position, delay = tool.delay })
	for bite = 1, tool.bites or 1 do
		task.delay(tool.delay + (bite - 1) * (tool.biteGap or 0), function()
			-- only the toy that was aimed at can be hit
			if sessions[session.player] == session and session.pad == view then
				strike(session, tool, where, hit.Position)
			end
		end)
	end
end

-- claw machine ------------------------------------------------------------

local function slotX(index: number, count: number): number
	return Rules.slotX(index, count, Q.SlotSpacing)
end

local function showPrizes(session: Session, list: { Prize })
	local plot = session.plot
	plot.prizes:ClearAllChildren()
	local origin = plot.machine:GetAttribute("Origin") :: CFrame
	for i, prize in list do
		local toy, sizeInfo = prize.toy, Traits.size(prize.size)
		local scale = Traits.scale(toy.grid, Config.PrizeSize / math.max(toy.grid[1], toy.grid[2], toy.grid[3]),
			if sizeInfo then sizeInfo.shelf else 1, Config.PrizeMaxWidth, Config.PrizeMaxHeight)
		local at = origin * CFrame.new(slotX(i, #list), 4, 0) * CFrame.Angles(0, math.pi, 0)
		local view = ToyView.new(plot.prizes, toy, at, scale, false, prize, "label")
		view.folder.Name = "Slot" .. i -- how the client finds the one the claw picks up
	end
end

local function endGame(session: Session)
	session.game = nil
	session.plot.prizes:ClearAllChildren()
	session.dirty = true
end

local function finishGame(session: Session, game_: Game)
	local data = session.data
	local results = {}
	for _, beat in game_.beats do
		table.insert(results, beat.result or "Miss")
	end
	local grade, mult = Rules.grade(Economy, results, #game_.beats, data.grabs == 0)
	data.grabs += 1
	local prize = game_.prize :: Prize
	local toy, trait, size = prize.toy, prize.trait, prize.size
	local title = Traits.title(toy.name, trait, size)
	local special = Traits.get(trait) ~= nil or Traits.size(size) ~= nil
	local won = grade ~= "Slip"
	local scrap = 0
	if won then
		if Rules.recordWin(data, toy.id, if special then Traits.key(trait, size) else nil) then
			local percent = math.round(Economy.ToyBonus[toy.rarity] * 1000) / 10
			toast(session.player, `New toy! Every sale now pays {percent}% more.`, "good")
		end
		if Traits.oneIn(trait, size) >= Economy.AnnounceOneIn then
			for other in sessions do
				if other ~= session.player then
					toast(other, `{session.player.DisplayName} won a {title}!`, "good")
				end
			end
		end
	else
		scrap = Economy.ToyTiers[game_.tier].value * mult
		data.bagValue += scrap
	end
	send(session.player, "result", {
		grade = grade,
		mult = mult * Traits.value(trait, size),
		name = title,
		trait = trait,
		size = size,
		rarity = toy.rarity,
		won = won,
		scrap = math.floor(scrap * Rules.sellMultiplier(data, Economy, toyBonus(session))),
	})
	-- let the claw animation land before the toy appears on the pad
	task.delay(1.6, function()
		if sessions[session.player] ~= session or session.game ~= game_ then
			return
		end
		if won then
			-- the Stocker may have put a toy down while the claw was playing
			if session.pad and session.padInfo and session.padInfo.stocked then
				clearPad(session)
			end
			if session.pad then
				table.insert(session.data.stash, { id = toy.id, mult = mult, removed = 0, trait = trait, size = size })
				toast(session.player, `{title} is in your inventory.`, "good")
			else
				setPad(session, toy, mult, 0, trait, size)
			end
			refreshTrophies(session)
		end
		endGame(session)
	end)
end

local function startBeat(session: Session, game_: Game)
	local index = game_.index
	local beat = game_.beats[index]
	beat.start = Workspace:GetServerTimeNow()
	local offset = math.random(85, 135) / 100 -- where on the bar the target sits
	beat.target = beat.start + Q.Lead * offset
	send(session.player, "beat", {
		index = index,
		count = #game_.beats,
		name = beat.name,
		start = beat.start,
		target = beat.target,
		duration = Q.Lead * 2,
		perfect = Rules.stat(session.data, Economy, "claw"),
		good = Rules.goodWindow(session.data, Economy),
	})
	task.delay(Economy.Qte.beatGap, function()
		if sessions[session.player] ~= session or session.game ~= game_ then
			return
		end
		if not beat.result then
			beat.result = "Miss"
			send(session.player, "judge", { index = index, result = "Miss" })
		end
		if index < #game_.beats then
			game_.index += 1
			startBeat(session, game_)
		else
			finishGame(session, game_)
		end
	end)
end

local function drop(session: Session, pressedAt: number)
	local game_ = session.game
	if not game_ or game_.phase ~= "aim" then
		return
	end
	game_.phase = "beats"
	local list = game_.shelf
	local x = Rules.clawX(pressedAt - game_.start, Q.ClawRange, Q.ClawPeriod)
	local best = Rules.nearestSlot(x, #list, Q.SlotSpacing)
	local prize = list[best]
	game_.prize = prize
	local beats = { { name = "DROP", start = 0, target = 0 }, { name = "GRIP", start = 0, target = 0 } }
	for i = 1, Economy.ToyTiers[game_.tier].carryBeats do
		table.insert(beats, { name = "CARRY", start = 0, target = 0 })
	end
	game_.beats = beats
	game_.index = 1
	send(session.player, "dropped", {
		x = x,
		slot = slotX(best, #list),
		index = best,
		name = Traits.title(prize.toy.name, prize.trait, prize.size),
		beats = #beats,
	})
	task.delay(Q.Intro, function()
		if sessions[session.player] == session and session.game == game_ then
			startBeat(session, game_)
		end
	end)
end

local function play(session: Session, tier: any)
	if type(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > session.data.tier then
		return
	end
	if session.game or #toysByTier[tier] == 0 then
		return
	end
	-- a toy the Stocker fetched never stands in the way of the claw
	local fetched = session.padInfo ~= nil and session.padInfo.stocked == true
	if session.pad and not fetched and #session.data.stash >= Rules.StashMax then
		toast(session.player, "Your toy shelf is full. Smash one first.", "warn")
		return
	end
	local prompt = session.plot.prompts.claw.Parent :: BasePart
	if not near(session.player, prompt.Position, 16) then
		return
	end
	if session.pad and session.padInfo and session.padInfo.stocked then
		clearPad(session)
	end
	-- every toy on the shelf rolls its own trait and size, in the open, so there is something to aim for
	local shelf: { Prize } = {}
	for _, toy in Rules.pickPrizes(toysByTier[tier], Q.Slots, math.random) do
		local trait, size = Traits.roll(function()
			return rng:NextNumber()
		end)
		table.insert(shelf, { toy = toy, trait = trait, size = size })
	end
	local game_: Game = {
		tier = tier,
		phase = "aim",
		start = Workspace:GetServerTimeNow(),
		prize = nil,
		shelf = shelf,
		beats = {},
		index = 0,
	}
	session.game = game_
	session.dirty = true
	showPrizes(session, game_.shelf)
	send(session.player, "aim", {
		start = game_.start,
		duration = Economy.Qte.aimTime,
		origin = session.plot.machine:GetAttribute("Origin"),
		claw = session.plot.machine:FindFirstChild("Claw"),
	})
	task.delay(Economy.Qte.aimTime, function()
		if sessions[session.player] == session and session.game == game_ then
			drop(session, Workspace:GetServerTimeNow())
		end
	end)
end

-- accept the client's press time only if it is close to the server's clock
local function pressTime(stamp: any): number?
	local now = Workspace:GetServerTimeNow()
	if type(stamp) ~= "number" or stamp ~= stamp or stamp > now + 0.15 or stamp < now - Q.Latency then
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
			ToolView.new(info).Parent = backpack
		end
	end
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.play = play

handlers.drop = function(session, stamp)
	local time = pressTime(stamp)
	if time then
		drop(session, time)
	end
end

handlers.press = function(session, payload)
	local game_ = session.game
	if not game_ or game_.phase ~= "beats" or type(payload) ~= "table" then
		return
	end
	local beat = game_.beats[game_.index]
	if payload.index ~= game_.index or not beat or beat.result or beat.start == 0 then
		return
	end
	local time = pressTime(payload.time)
	if not time then
		return
	end
	beat.result = Rules.judge(
		time - beat.target,
		Rules.stat(session.data, Economy, "claw"),
		Rules.goodWindow(session.data, Economy)
	)
	send(session.player, "judge", { index = game_.index, result = beat.result })
end

handlers.swing = swing

handlers.buy = function(session, key)
	if type(key) ~= "string" or not Economy.Upgrades[key] or session.game then
		return
	end
	if Rules.buy(session.data, Economy, key) then
		send(session.player, "bought", { key = key })
		if key == "bag" then
			wearBag(session)
		end
		refreshPlot(session)
		session.dirty = true
	else
		toast(session.player, "Not enough coins yet.", "warn")
	end
end

handlers.expand = function(session)
	if session.game then
		return
	end
	if Rules.expand(session.data, Economy) then
		refreshPlot(session)
		refreshTrophies(session)
		send(session.player, "bought", { key = "room" })
		local width, depth = Rooms.size(session.data.expansion)
		toast(session.player, `Room expanded to {width} x {depth}!`, "good")
		session.dirty = true
	else
		toast(session.player, "Not enough coins yet.", "warn")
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
		toast(session.player, `{tool.name} unlocked!`, "good")
		session.dirty = true
	else
		toast(session.player, "Not enough coins yet.", "warn")
	end
end

handlers.unlock = function(session, tier)
	if type(tier) ~= "number" or session.game then
		return
	end
	if Rules.unlockTier(session.data, Economy, tier) then
		send(session.player, "bought", { key = "tier" })
		toast(session.player, `{Economy.ToyTiers[tier].rarity} toys unlocked!`, "good")
		refreshPlot(session)
		session.dirty = true
	else
		toast(session.player, "Not enough coins yet.", "warn")
	end
end

handlers.hire = function(session, id)
	if session.game then
		return
	end
	local info = Workers.get(id)
	if not info then
		return
	end
	local hired = Workers.level(session.data, info.id) > 0
	if Workers.buy(session.data, info.id) then
		send(session.player, "bought", { key = "worker" })
		toast(session.player, if hired then `{info.name} levelled up!` else `{info.name} joined your crew!`, "good")
		session.dirty = true
	else
		toast(session.player, "Not enough coins yet.", "warn")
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

local function wearBag(session: Session)
	BagView.wear(session.player.Character, Bags.List[Rules.equippedBag(session.data)])
end

handlers.equipBag = function(session, index)
	if type(index) ~= "number" or session.game then
		return
	end
	if Rules.equipBag(session.data, Economy, index) then
		wearBag(session)
		session.dirty = true
	elseif index >= 1 and index <= session.data.upgrades.bag + 1 then
		toast(session.player, "That bag is too small for what you carry. Sell first.", "warn")
	end
end

-- puts a toy from the inventory on the pad; the toy already there goes into its slot
handlers.placeToy = function(session, slot)
	if type(slot) ~= "number" or session.game then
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
	session.dirty = true
end

handlers.storeToy = function(session)
	local current = session.data.pad
	if session.game or not session.pad or not current then
		return
	end
	if current.stocked then
		clearPad(session)
		session.dirty = true
		return
	end
	if #session.data.stash >= Rules.StashMax then
		toast(session.player, "Your toy shelf is full.", "warn")
		return
	end
	table.insert(session.data.stash, current)
	clearPad(session)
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
		toast(session.player, `+{coins} coins from your book!`, "good")
		session.dirty = true
	end
end

-- the "My room" button
handlers.goRoom = function(session)
	local model = character(session.player)
	if model and not session.game then
		model:PivotTo(session.plot.doorCFrame)
		send(session.player, "face", session.plot.doorCFrame)
	end
end

handlers.setting = function(session, payload)
	if type(payload) == "table" and Settings.valid(payload.id, payload.value) then
		session.data.settings[payload.id] = payload.value
		session.dirty = true
	end
end

handlers.ready = function(session)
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
	if kind ~= "press" and kind ~= "drop" and kind ~= "swing" and now - session.lastAction < 0.08 then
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
		end
	end)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			if session.game then
				endGame(session)
				send(session.player, "cancel")
			end
		end)
	end
end

local joining: { [Player]: boolean } = {}

local function addPlayer(player: Player)
	if sessions[player] or joining[player] then
		return
	end
	joining[player] = true
	local ok, saved = Save.load(player.UserId)
	joining[player] = nil
	if not player.Parent then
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
		player:Kick("Every factory on this server is taken. Please join again.")
		return
	end
	plot.owner = player
	plot.model:SetAttribute("Owner", player.UserId)
	plot.sign.Text = `{string.upper(player.DisplayName)}'S FACTORY`
	local session: Session = {
		player = player,
		plot = plot,
		data = Rules.sanitize(saved, Economy),
		canSave = ok,
		game = nil,
		pad = nil,
		padInfo = nil,
		busyUntil = 0,
		crew = {},
		readyAt = {},
		lastAction = 0,
		dirty = true,
		hinted = 0,
		waiting = 0,
	}
	sessions[player] = session
	local pad = session.data.pad
	if pad and toys[pad.id] then
		setPad(session, toys[pad.id], pad.mult, pad.removed, pad.trait, pad.size, pad.stocked)
	else
		session.data.pad = nil
	end
	giveStarter(session)
	refreshPlot(session)
	refreshTrophies(session)

	player.CharacterAdded:Connect(function(model)
		onCharacter(session, model)
	end)
	if player.Character then
		task.spawn(onCharacter, session, player.Character)
	end
	if not ok then
		toast(player, "Saving is off here, so progress will reset when you leave.", "warn")
	end
end

-- loose parts still on the floor go into the bag, so leaving never costs money
local function bankLoose(session: Session)
	local voxels, value = Loose.drain(session.player)
	session.data.bagVoxels += voxels
	session.data.bagValue += value
end

local function removePlayer(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	Npcs.forget(player)
	Crew.clear(session)
	bankLoose(session)
	if session.canSave then
		Save.store(player.UserId, session.data)
	end
	local plot = session.plot
	if session.pad then
		session.pad:destroy()
	end
	plot.prizes:ClearAllChildren()
	plot.trophies:ClearAllChildren()
	plot.loose:ClearAllChildren()
	World.setSize(plot, 0)
	World.setStage(plot, 0)
	World.setUnlocked(plot, nil)
	plot.sign.Text = "OPEN FACTORY"
	plot.model:SetAttribute("Owner", nil)
	plot.owner = nil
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
					and not machine.model:GetAttribute("Covered")
					and Vector3.new(away.X, 0, away.Z).Magnitude <= Config.Codex.SeeRange
				then
					session.data.seen[machine.id] = true
					session.dirty = true
					local entry = Catalog.get(machine.id)
					toast(player, `New in your book: {if entry then entry.name else machine.id}`, "good")
				end
			end
		end
		local full = false
		local picked = Loose.step(player, step, root and root.Position, function(voxels, value)
			local taken, takenValue = Rules.collect(session.data, Economy, voxels, value)
			if taken == 0 then
				full = true
			end
			return taken, takenValue
		end, Bags.List[Rules.equippedBag(session.data)].reach)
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
			toast(player, "Bag full! Sell your parts at the counter.", "warn")
		end
		if session.dirty then
			session.dirty = false
			snapshot(session)
		end
	end
end)

-- selling, at the counter, the hall cart or in a conversation
local function sell(session: Session)
	local earned = Rules.sell(session.data, Economy, toyBonus(session))
	if earned > 0 then
		send(session.player, "sold", { coins = earned })
	else
		toast(session.player, "Your bag is empty. Smash a toy and collect the parts.", "warn")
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
		if not session or session.game or not character(player) then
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
			bag = math.floor(data.bagValue * Rules.sellMultiplier(data, Economy, bonus) + 1e-6),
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
		openShop = screen("openShop"),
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

for _, plot in plots do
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
	plot.prompts.shop.Triggered:Connect(function(player)
		local session = owner(player)
		if session and not session.game then
			send(player, "openShop")
		end
	end)
	-- every vending machine opens the prize window, where rarities are unlocked and played
	for _, prompt in plot.vendingPrompts do
		prompt.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openMachine")
			end
		end)
	end
end

hall.toolShop.Triggered:Connect(function(player)
	local session = sessions[player]
	if session and not session.game then
		send(player, "openTools")
	end
end)

for _, prompt in hall.soon do
	prompt.Triggered:Connect(function(player)
		toast(player, `{prompt.ObjectText} opens soon.`, "warn")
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

-- autosave every two minutes, and save everyone on shutdown
task.spawn(function()
	while true do
		task.wait(120)
		for player, session in sessions do
			if session.canSave then
				Save.store(player.UserId, session.data)
				task.wait(1)
			end
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player, session in sessions do
		if session.canSave then
			pending += 1
			task.spawn(function()
				bankLoose(session)
				Save.store(player.UserId, session.data)
				pending -= 1
			end)
		end
	end
	while pending > 0 do
		task.wait()
	end
end)
