-- Runs each player's equipped workers: who stands where, what each one does next, and what comes of it.
-- The server only publishes where a worker is going and what it is doing, as attributes; clients build
-- the avatars and animate them (client/WorkerView), so no worker parts, physics or per-frame positions
-- cross the network. A fight is messages instead (WorkerFight).
--
-- ReplicatedStorage.WorkerState.Plot<n>.<uid> (Configuration):
--   Kind, Outfit, Name, Level, Stars, Rarity, Trait   who it is (shared/Workers, shared/WorkerLooks)
--   Zone                    which smash zone is its own, 1 to 4
--   Weapon, WeaponTier      the tool in its hand ("fists" for none)
--   From, To, Start, Time   the current walk, in server time (To is where it stands after)
--   Act                     "idle", "walk", "fight", "play" (a machine), "sweep", or an emote:
--                           "dance", "wave", "cheer", "laugh", "point", "sit"
--   LookAt                  the point it turns to while standing
--   Status                  a line over its head: what it is doing, or why it cannot
--   Pay, PayAt, PaySeq      the last coins it earned; PaySeq counts them
--   Sold, SaleSeq           the coins for the last bag it sold
--   Prize, PrizeToy, PrizeTrait, PrizeRarity, PrizeSeq   the last toy it won at a machine, and PrizeRoll,
--                           the rare roll of that go or ""
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Layout = require(Shared.MapLayout)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Tiers = require(Shared.Tiers)
local WorkerJobs = require(Shared.WorkerJobs)
local Workers = require(Shared.Workers)

local Loose = require(script.Parent.Loose)
local SellStand = require(script.Parent.SellStand)
local Stations = require(script.Parent.Stations)
local StationWork = require(script.Parent.StationWork)
local ToolView = require(script.Parent.ToolView)
local WorkerFight = require(script.Parent.WorkerFight)
local World = require(script.Parent.World)

local K = Config.Workers

local Crew = {}

export type Prize = { name: string, rarity: string, toy: string?, trait: string? }

-- what the workers may do to the rest of the game; Features/Workers fills these in
export type Hooks = {
	-- a plain toy of `tier` for a zone
	zoneToy: (tier: number) -> any,
	-- coins for a zone's toy; returns what was paid
	pay: (session: any, coins: number) -> number,
	-- 1 and the player's sale bonuses
	rate: (session: any) -> number,
	-- a worker smashed a toy of its own
	smashed: (session: any, record: any) -> (),
	-- the toy on the player's pad as something to hit, or nil and why not
	padTarget: (session: any) -> (WorkerFight.Target?, string?),
	-- puts one loose part into the bag; returns whether any of it went in
	collect: (session: any, piece: any, to: Vector3) -> boolean,
	-- how full the bag is, 0 to 1, and whether anything is in it
	bag: (session: any) -> (number, boolean),
	sell: (session: any) -> number,
	-- why this machine cannot be played now, or nil
	machineBusy: (session: any, id: string) -> string?,
	-- one go at a machine, paid with the player's ticket, capsule or fuse
	machine: (session: any, id: string, luck: number) -> Prize?,
}

type Bot = {
	id: string,
	state: Configuration,
	position: Vector3, -- where the current leg ends
	path: { Vector3 }, -- legs still to walk
	arriveAt: number, -- server time the current leg ends
	readyAt: number, -- server time the current job ends
	done: (() -> ())?, -- runs when the current job ends
	lane: Vector3?, -- set inside a zone: the clear spot in front of it, the way in and out
	speed: number, -- studs a second
	target: any, -- the zone toy it is on (StationWork.Job)
	smashed: number, -- toys since the last stroll
	strollUntil: number,
	machine: string?, -- the toy machine it is walking to or playing
	idleSince: number?, -- since when it has had nothing to pick up
	-- WorkerFight.Fighter
	strike: number,
	side: number,
	sideAt: number,
}

local hooks: Hooks
local folder: Folder
local weapons: Folder

function Crew.init(given: Hooks)
	hooks = given
	folder = Instance.new("Folder")
	folder.Name = "WorkerState"
	folder.Parent = ReplicatedStorage
	weapons = Instance.new("Folder")
	weapons.Name = "WorkerWeapons"
	weapons.Parent = ReplicatedStorage
end

-- the weapon's model for clients to copy into a worker's hand, made the first time one is lent
local function stockWeapon(tool: any, tier: number)
	local name = `{tool.id}_{tier}`
	if not tool.bare and not weapons:FindFirstChild(name) then
		local model = ToolView.new(tool, tier, true)
		model.Name = name
		model.Parent = weapons
	end
end

local function bay(plot: any, x: number, z: number): Vector3
	return (plot.bayCFrame * CFrame.new(x, 0, z)).Position
end

local function spot(plot: any, id: string, x: number, z: number): Vector3
	return (World.itemCFrame(plot, id) * CFrame.new(x, 0, z)).Position
end

-- walking round the smash pad ----------------------------------------------

local KEEP = Layout.smashBay.padSize / 2 + 1 -- nothing walks closer to the middle of the pad
local CORNER = KEEP + 1

-- whether the straight line a-b (bay-local) passes through the pad
local function crossesPad(a: Vector3, b: Vector3): boolean
	local low, high = 0, 1
	for _, axis in { "X", "Z" } do
		local from, delta = (a :: any)[axis], (b :: any)[axis] - (a :: any)[axis]
		if math.abs(delta) < 1e-6 then
			if math.abs(from) >= KEEP then
				return false
			end
		else
			local first, second = (-KEEP - from) / delta, (KEEP - from) / delta
			low = math.max(low, math.min(first, second))
			high = math.min(high, math.max(first, second))
		end
	end
	return low < high - 1e-6
end

-- waypoints from `from` to `to` that go round the pad, ending at `to`
function Crew.route(plot: any, from: Vector3, to: Vector3): { Vector3 }
	local frame = plot.bayCFrame
	local a, b = frame:PointToObjectSpace(from), frame:PointToObjectSpace(to)
	if not crossesPad(a, b) then
		return { to }
	end
	local corners = {
		Vector3.new(CORNER, 0, CORNER),
		Vector3.new(-CORNER, 0, CORNER),
		Vector3.new(-CORNER, 0, -CORNER),
		Vector3.new(CORNER, 0, -CORNER),
	}
	local best: { Vector3 }? = nil
	local bestLength = math.huge
	local function consider(via: { Vector3 })
		local previous, length = a, 0
		for _, point in via do
			if crossesPad(previous, point) then
				return
			end
			length += (point - previous).Magnitude
			previous = point
		end
		if crossesPad(previous, b) then
			return
		end
		length += (b - previous).Magnitude
		if length < bestLength then
			best, bestLength = via, length
		end
	end
	for i, corner in corners do
		consider({ corner })
		consider({ corner, corners[i % 4 + 1] })
		consider({ corner, corners[(i + 2) % 4 + 1] })
	end
	local out = {}
	for _, point in best or {} do
		table.insert(out, frame:PointToWorldSpace(point))
	end
	table.insert(out, to)
	return out
end

-- the bots ------------------------------------------------------------------

local function room(plot: any): Folder
	local name = "Plot" .. plot.index
	local found = folder:FindFirstChild(name)
	if not found then
		found = Instance.new("Folder")
		found.Name = name
		found.Parent = folder
	end
	return found :: Folder
end

local function set(bot: Bot, name: string, value: any)
	if bot.state:GetAttribute(name) ~= value then
		bot.state:SetAttribute(name, value)
	end
end

local function say(bot: Bot, text: string)
	set(bot, "Status", text)
end

local function startLeg(bot: Bot, now: number)
	local to = table.remove(bot.path, 1) :: Vector3
	local seconds = math.max(0.05, (to - bot.position).Magnitude / bot.speed)
	local state = bot.state
	state:SetAttribute("From", bot.position)
	state:SetAttribute("To", to)
	state:SetAttribute("Start", now)
	state:SetAttribute("Time", seconds)
	set(bot, "Act", "walk")
	bot.position = to
	bot.arriveAt = now + seconds
end

-- the way into a zone is from its front
local function laneOf(plot: any, point: Vector3): Vector3?
	for _, station in Stations.get(plot) do
		if (station.standPosition - point).Magnitude < 0.5 then
			return station.standPosition + station.toyCFrame.LookVector * 3
		end
	end
	return nil
end

-- true when the bot stands at `to` and may work; otherwise it starts walking there
local function at(bot: Bot, plot: any, to: Vector3, now: number): boolean
	if (bot.position - to).Magnitude < 0.5 then
		return true
	end
	local lane = laneOf(plot, to)
	local path = Crew.route(plot, bot.lane or bot.position, lane or to)
	if bot.lane then
		table.insert(path, 1, bot.lane)
	end
	if lane then
		table.insert(path, to)
	end
	bot.path, bot.lane = path, lane
	startLeg(bot, now)
	return false
end

-- drops what it is doing and stops where it is; nothing it was working on comes of it
local function halt(bot: Bot, now: number)
	if now < bot.arriveAt then
		local state = bot.state
		local from, start, seconds = state:GetAttribute("From"), state:GetAttribute("Start"), state:GetAttribute("Time")
		bot.position = from:Lerp(bot.position, math.clamp((now - start) / seconds, 0, 1))
	end
	bot.path, bot.done, bot.machine = {}, nil, nil
	bot.arriveAt, bot.readyAt = 0, 0
end

-- does `act` for `seconds`, facing `look`, then `done`
local function work(bot: Bot, act: string, seconds: number, look: Vector3?, now: number, done: (() -> ())?)
	if look then
		set(bot, "LookAt", look)
	end
	set(bot, "Act", act)
	bot.readyAt = now + seconds
	bot.done = done
end

local function count(bot: Bot, name: string)
	bot.state:SetAttribute(name, (bot.state:GetAttribute(name) or 0) + 1) -- last: clients show it when this changes
end

local function newBot(plot: any, uid: string): Bot
	-- a new worker comes in through the door
	local home = (plot.origin * CFrame.new(math.random(-3, 3), 0, Layout.roomSize / 2 - 3)).Position
	local state = Instance.new("Configuration")
	state.Name = uid
	for name, value in { From = home, To = home, Start = 0, Time = 0, LookAt = plot.padPosition, Act = "idle", Status = "Clocking in" } :: { [string]: any } do
		state:SetAttribute(name, value)
	end
	return { id = uid, state = state, position = home, path = {}, arriveAt = 0, readyAt = 0, speed = K.Walk, smashed = 0, strollUntil = 0,
		strike = math.random(0, 5000), side = 0, sideAt = 0 }
end

-- who it is, for the clients
local function describe(session: any, bot: Bot, record: any, tool: any)
	local kind = Workers.kind(record.kind)
	set(bot, "Kind", record.kind)
	set(bot, "Outfit", record.look or 1)
	set(bot, "Name", record.name or kind.name)
	set(bot, "Level", record.level)
	set(bot, "Stars", record.stars or 1)
	set(bot, "Rarity", kind.rarity)
	set(bot, "Trait", record.trait)
	local tier = Tiers.of(Rules.toolLevel(session.data, tool.id), #Economy.Weapon.cost)
	stockWeapon(tool, tier)
	set(bot, "WeaponTier", tier)
	set(bot, "Weapon", tool.id)
	if not bot.state.Parent then
		bot.state.Parent = room(session.plot) -- only once clients can tell what it looks like
	end
end

-- what each job does -----------------------------------------------------------

type Turn = {
	session: any, bot: Bot, record: any, stats: any, tool: any, now: number,
	zone: number, -- which smash zone is this worker's own
}

-- places round the room worth a visit, and what a worker does there
local STROLLS = {
	{ act = "dance", say = "Dancing", to = function(plot): (Vector3, Vector3)
		return bay(plot, KEEP + 5, KEEP + 4), plot.padPosition
	end },
	{ act = "point", say = "Admiring your collection", to = function(plot): (Vector3, Vector3)
		return spot(plot, "trophies", math.random(-14, 14), 8), spot(plot, "trophies", 0, 0)
	end },
	{ act = "cheer", say = "Cheering you on", to = function(plot): (Vector3, Vector3)
		return bay(plot, KEEP + 4, -6), plot.padPosition
	end },
	{ act = "sit", say = "Taking a breather", to = function(plot): (Vector3, Vector3)
		return bay(plot, -(KEEP + 4), KEEP + 5), plot.padPosition
	end },
	{ act = "wave", say = "Saying hi", to = function(plot): (Vector3, Vector3)
		return (plot.origin * CFrame.new(6, 0, Layout.roomSize / 2 - 9)).Position, (plot.origin * CFrame.new(0, 0, Layout.roomSize / 2)).Position
	end },
	{ act = "laugh", say = "Telling jokes", to = function(plot): (Vector3, Vector3)
		return spot(plot, "sell", 7, 11), spot(plot, "sell", 0, 0)
	end },
}

local function stroll(turn: Turn)
	local bot, plot = turn.bot, turn.session.plot
	local pick = STROLLS[math.random(#STROLLS)]
	local to, look = pick.to(plot)
	say(bot, pick.say)
	bot.strollUntil = turn.now + K.Stroll
	if (bot.position - to).Magnitude >= 0.5 then
		at(bot, plot, to, turn.now)
		-- the emote waits for the walk: Crew.step calls it when the last leg is done
		bot.done = function()
			work(bot, pick.act, K.Stroll / 2, look, Workspace:GetServerTimeNow())
		end
	else
		work(bot, pick.act, K.Stroll / 2, look, turn.now)
	end
end

-- breaking its own toys in its own zone, with a stroll now and then
local function zone(turn: Turn, why: string?)
	local session, bot = turn.session, turn.bot
	local plot = session.plot
	local station = Stations.get(plot)[turn.zone]
	if not station then
		say(bot, why or "Looking for a free zone")
		stroll(turn)
		return
	end
	if bot.smashed >= K.Toys then
		bot.smashed = 0
		stroll(turn)
		return
	end
	if not at(bot, plot, station.standPosition, turn.now) then
		say(bot, why or "Off to the smash zone")
		return
	end
	local job = StationWork.toy(session, turn.zone, turn.stats.luck, hooks.zoneToy)
	set(bot, "LookAt", station.lookAt)
	if not job then
		say(bot, why or "Here comes a toy")
		set(bot, "Act", if bot.target then "cheer" else "idle")
		return
	end
	bot.target = job
	local view = job.view
	say(bot, why or (if job.gold then "A golden toy!" else `Smashing {view.toy.name}`))
	local worth = job.pay * turn.stats.pay * hooks.rate(session)
	local target: WorkerFight.Target = {
		view = view,
		power = job.power,
		worth = worth / math.max(1, view.grid.total - view.grid.coreTotal),
		ring = K.Ring,
		zone = turn.zone,
		longest = K.Longest,
		alive = function()
			return session.stations[turn.zone] == job
		end,
		broke = function(_, _, hit)
			if view.grid.count - view.grid.coreCount > 0 then
				return
			end
			StationWork.remove(session, turn.zone)
			bot.smashed += 1
			local coins = hooks.pay(session, worth)
			hooks.smashed(session, turn.record)
			bot.state:SetAttribute("Pay", coins)
			bot.state:SetAttribute("PayAt", Vector3.new(station.lookAt.X, hit.Y + 1, station.lookAt.Z))
			count(bot, "PaySeq")
		end,
	}
	work(bot, "fight", WorkerFight.swing(session, bot, turn.tool, target, turn.stats), station.lookAt, turn.now)
end

local JOBS: { [string]: (Turn) -> () } = {}

function JOBS.smash(turn)
	zone(turn)
end

-- smashing the toy on the player's pad; the parts are the player's, at full value
function JOBS.pad(turn)
	local session, bot = turn.session, turn.bot
	local target, why = hooks.padTarget(session)
	if not target then
		zone(turn, why)
		return
	end
	local plot = session.plot
	-- round the pad's edge, one place for each worker
	local x = if turn.zone % 2 == 0 then KEEP + 0.8 else -(KEEP + 0.8)
	if not at(bot, plot, bay(plot, x, if turn.zone > 2 then -5 else 4), turn.now) then
		say(bot, "Coming to help")
		return
	end
	say(bot, "Smashing your toy")
	work(bot, "fight", WorkerFight.swing(session, bot, turn.tool, target, turn.stats), plot.padPosition, turn.now)
end

-- the nearest part that has landed; a Core is left for the player a while
local function nextPiece(session: any, from: Vector3): any
	local best, bestDistance = nil, math.huge
	local now = os.clock()
	for _, piece in Loose.list(session.player, session.plot.padPosition) do
		if now > piece.lands + (if piece.core then K.CoreWait else 0.6) then
			local distance = (piece.position - from).Magnitude
			if distance < bestDistance then
				best, bestDistance = piece, distance
			end
		end
	end
	return best
end

-- picks up the player's parts, and sells them when the bag is full or the floor is clean
function JOBS.collect(turn)
	local session, bot, now = turn.session, turn.bot, turn.now
	local plot = session.plot
	local full, any = hooks.bag(session)
	local piece = if full < K.SellAt then nextPiece(session, bot.position) else nil
	if piece then
		bot.idleSince = nil
		say(bot, "Picking up your parts")
		-- stand at the part, or at the pad's edge and reach in
		local frame = plot.bayCFrame
		local target = frame:PointToObjectSpace(piece.position)
		local x, z = target.X, target.Z
		if session.pad and math.abs(x) < KEEP and math.abs(z) < KEEP then
			if math.abs(x) > math.abs(z) then
				x = math.sign(x) * KEEP
			else
				z = if z < 0 then -KEEP else KEEP
			end
		end
		if not at(bot, plot, frame:PointToWorldSpace(Vector3.new(x, 0, z)), now) then
			return
		end
		local centre = piece.position
		work(bot, "sweep", K.Sweep / turn.stats.swing, centre, now, function()
			local reach = K.Reach * turn.stats.reach
			for _, other in table.clone(Loose.list(session.player)) do
				local near = other == piece or ((other.position - centre) * Vector3.new(1, 0, 1)).Magnitude <= reach
					and (not other.core or os.clock() > other.lands + K.CoreWait)
				if near and not hooks.collect(session, other, bot.position) then
					break -- the bag is full
				end
			end
		end)
		return
	end
	bot.idleSince = bot.idleSince or now
	if any and (full >= K.SellAt or now - (bot.idleSince :: number) > K.SellWait) then
		say(bot, "Selling your parts")
		if at(bot, plot, spot(plot, "sell", SellStand.CashierWait.X, SellStand.CashierWait.Z), now) then
			-- stepping into the sell area sells, as it does for the player; counting the coins comes after
			bot.idleSince = nil
			local earned = hooks.sell(session)
			if earned > 0 then
				bot.state:SetAttribute("Sold", earned)
				count(bot, "SaleSeq")
			end
			work(bot, "play", 1.2, spot(plot, "sell", SellStand.CashierWork.X, SellStand.CashierWork.Z), now)
		end
		return
	end
	if any then
		say(bot, "Watching for parts")
		if at(bot, plot, bay(plot, KEEP + 4, KEEP + 2), now) then
			set(bot, "LookAt", plot.padPosition)
			set(bot, "Act", "idle")
		end
		return
	end
	zone(turn, "Nothing to pick up")
end

local MACHINES = { claw = "Playing the claw", drop = "Dropping a capsule", cannon = "Firing the cannon" }

-- one go after another at a toy machine, while the player has something to play it with
local function machine(id: string): (Turn) -> ()
	return function(turn)
		local session, bot = turn.session, turn.bot
		local plot = session.plot
		local why = hooks.machineBusy(session, id)
		if why then
			zone(turn, why)
			return
		end
		bot.machine = id
		if not at(bot, plot, spot(plot, id, 0, if id == "cannon" then 9 else 6.5), turn.now) then
			say(bot, "Off to win you a toy")
			return
		end
		say(bot, MACHINES[id])
		-- the ticket is only used when the go is over, so one that is cut short costs nothing
		work(bot, "play", K.Play[id] / turn.stats.spin, spot(plot, id, 0, 0), turn.now, function()
			local prize = hooks.machine(session, id, turn.stats.luck)
			if prize then
				bot.state:SetAttribute("Prize", prize.name)
				bot.state:SetAttribute("PrizeRarity", prize.rarity)
				bot.state:SetAttribute("PrizeRoll", prize.roll or "")
				bot.state:SetAttribute("PrizeToy", prize.toy)
				bot.state:SetAttribute("PrizeTrait", prize.trait)
				count(bot, "PrizeSeq")
				work(bot, "cheer", 2.5, nil, Workspace:GetServerTimeNow())
			end
		end)
	end
end
JOBS.claw, JOBS.drop, JOBS.cannon = machine("claw"), machine("drop"), machine("cannon")

-- what the worker adds, with the rebirth area's crew perk and its favourite job on top
local function statsOf(data: any, record: any, job: string): any
	local stats = table.clone(Workers.stats(record))
	local pace = 1 + Prestige.perk(data, "crew")
	if Workers.kind(record.kind).favorite == job then
		stats.pay *= Workers.Favorite
	end
	for _, name in { "speed", "swing", "spin" } do
		stats[name] *= pace
	end
	return stats
end

-- called about ten times a second for each player
function Crew.step(session: any)
	local data, plot = session.data, session.plot
	local now = Workspace:GetServerTimeNow()
	local here: { [string]: boolean } = {}
	local states: { any } = {}
	local taken: { [string]: string } = {} -- jobs for one, and who has them
	for index, member in Workers.crew(data) do
		local record = member.worker
		here[member.id] = true
		local job = WorkerJobs.of(record)
		local double = job.one and taken[job.id]
		taken[job.id] = record.name or job.name
		local tool = WorkerJobs.weapon(data, record)
		local bot: Bot = session.crew[member.id]
		if not bot then
			bot = newBot(plot, member.id)
			session.crew[member.id] = bot
		end
		describe(session, bot, record, tool)
		set(bot, "Zone", index)
		local stats = statsOf(data, record, job.id)
		bot.speed = K.Walk * stats.speed
		states[index] = bot
		-- the player sat down at a machine, or used the last ticket: the worker gets out of the way at once
		if bot.machine and hooks.machineBusy(session, bot.machine) then
			halt(bot, now)
		end
		if now < bot.arriveAt then
			continue
		end
		if #bot.path > 0 then
			startLeg(bot, now)
			continue
		end
		if now < bot.readyAt then
			continue
		end
		local done = bot.done
		if done then
			bot.done = nil
			done()
			if now < bot.readyAt then
				continue -- that led straight to something else, like a cheer
			end
		end
		bot.machine = nil
		local turn = { session = session, bot = bot, record = record, stats = stats, tool = tool, now = now, zone = index }
		if double then
			zone(turn, `{double} has the {job.name}`)
		else
			JOBS[job.id](turn)
		end
	end
	for uid, bot in session.crew do
		if not here[uid] then
			bot.state:Destroy()
			session.crew[uid] = nil
		end
	end
	-- a zone wears its worker's name, and lights up while it swings there
	for index = 1, #Stations.get(plot) do
		local bot = states[index]
		if not bot then
			StationWork.remove(session, index)
			Stations.setState(plot, index, "locked")
		else
			local fighting = bot.state:GetAttribute("Act") == "fight" and session.stations[index] ~= nil
			Stations.setState(plot, index, if fighting then "working" else "idle", bot.state:GetAttribute("Name"))
		end
	end
end

-- the room is being freed
function Crew.clear(session: any)
	session.crew = {}
	room(session.plot):ClearAllChildren()
	StationWork.clear(session)
end

return Crew
