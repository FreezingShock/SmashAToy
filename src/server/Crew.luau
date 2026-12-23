-- Runs each player's hired workers. The server only keeps where a worker is going and what it
-- is doing, and publishes that as attributes; clients build and animate the characters, so no
-- worker parts, physics or per-frame positions cross the network.
--
-- ReplicatedStorage.WorkerState.Plot<n>.<id> (Configuration):
--   Model, Level            which Shared/Cast character to show
--   From, To, Start, Time   the current walk, in server time (To is where it stands after)
--   Act                     "idle", "walk", "work" or "rest"
--   Look                    the point it turns to while standing
--   Status                  a line over its head: what it is doing, or why it cannot
--   Pay, PayAt, PayColor    the last coins it earned at a station; PaySeq counts them
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.MapLayout)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Workers = require(Shared.Workers)

local Loose = require(script.Parent.Loose)
local SellStand = require(script.Parent.SellStand)
local Stations = require(script.Parent.Stations)
local StationWork = require(script.Parent.StationWork)
local World = require(script.Parent.World)

local Crew = {}

export type Hooks = {
	-- one Basher hit from `from`; returns false if there is nothing left for it to do
	bash: (session: any, from: Vector3, power: number, rate: number) -> boolean,
	canBash: (session: any) -> boolean,
	canStock: (session: any) -> boolean,
	stock: (session: any, rate: number) -> (),
	-- puts voxels into the bag; returns what it accepted
	collect: (session: any, voxels: number, value: number) -> (number, number),
	bagFull: (session: any) -> boolean,
	sell: (session: any, share: number) -> number,
	-- a plain toy of `tier` for a worker's station
	stationToy: (tier: number) -> any,
}

type Bot = {
	state: Configuration,
	position: Vector3, -- where the current leg ends
	path: { Vector3 }, -- legs still to walk
	arriveAt: number, -- server time the current leg ends
	readyAt: number, -- server time the current job ends
	done: (() -> ())?, -- runs when the current job ends
	wait: number?, -- when the worker began waiting for its job
	lane: Vector3?, -- set at a station: the clear spot in front of it, the way in and out
	station: number?, -- the station this worker has
	pace: number, -- how many times faster than usual it works (the rebirth area)
	round: number, -- counts the Sweeper's visits to other stations
}

local hooks: Hooks
local folder: Folder

function Crew.init(given: Hooks)
	hooks = given
	folder = Instance.new("Folder")
	folder.Name = "WorkerState"
	folder.Parent = ReplicatedStorage
end

-- where a layout item stands in this room; follows the room if it grows
local function itemCFrame(plot: any, id: string): CFrame
	local grown = (World :: any).itemCFrame
	if grown then
		return grown(plot, id)
	end
	for _, item in Layout.items do
		if item.id == id then
			return plot.origin * CFrame.new(item.x, 0, item.z) * CFrame.Angles(0, math.rad(item.yaw), 0)
		end
	end
	error(`MapLayout.json has no item {id}`)
end

local function bay(plot: any, x: number, z: number): Vector3
	return (plot.bayCFrame * CFrame.new(x, 0, z)).Position
end

local function spot(plot: any, id: string, x: number, z: number): Vector3
	return (itemCFrame(plot, id) * CFrame.new(x, 0, z)).Position
end

-- walking round the smash pad ----------------------------------------------

local KEEP = Layout.smashBay.padSize / 2 + 1 -- nothing walks closer to the middle of the pad
local CORNER = KEEP + 1

local HOMES = {
	sweeper = function(plot)
		return bay(plot, -(KEEP + 3), KEEP + 3)
	end,
	cashier = function(plot)
		return spot(plot, "sell", SellStand.CashierWait.X, SellStand.CashierWait.Z)
	end,
	basher = function(plot)
		return bay(plot, KEEP + 1.7, 2)
	end,
	stocker = function(plot)
		return spot(plot, "claw", -8, 3)
	end,
}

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

local function publish(bot: Bot, act: string)
	if bot.state:GetAttribute("Act") ~= act then
		bot.state:SetAttribute("Act", act)
	end
end

local function startLeg(bot: Bot, speed: number, now: number)
	local to = table.remove(bot.path, 1) :: Vector3
	local seconds = math.max(0.05, (to - bot.position).Magnitude / speed / bot.pace)
	local state = bot.state
	state:SetAttribute("From", bot.position)
	state:SetAttribute("To", to)
	state:SetAttribute("Start", now)
	state:SetAttribute("Time", seconds)
	publish(bot, "walk")
	bot.position = to
	bot.arriveAt = now + seconds
end

-- where the Sweeper stands to tidy a station: on the floor in front of its pad
local function scrapSpot(station: any): Vector3
	local front = station.toyCFrame.Position + station.toyCFrame.LookVector * 4
	return Vector3.new(front.X, station.standPosition.Y, front.Z)
end

-- the way into a station is from its front
local function laneOf(plot: any, point: Vector3): Vector3?
	for _, station in Stations.get(plot) do
		if (station.standPosition - point).Magnitude < 0.5 then
			return station.standPosition + station.toyCFrame.LookVector * 7
		elseif (scrapSpot(station) - point).Magnitude < 0.5 then
			return point + station.toyCFrame.LookVector * 3
		end
	end
	return nil
end

local function walk(bot: Bot, plot: any, to: Vector3, speed: number, now: number)
	local lane = laneOf(plot, to)
	local path = Crew.route(plot, bot.lane or bot.position, lane or to)
	if bot.lane then
		table.insert(path, 1, bot.lane)
	end
	if lane then
		table.insert(path, to)
	end
	bot.path, bot.lane = path, lane
	startLeg(bot, speed, now)
end

local function work(bot: Bot, seconds: number, look: Vector3, now: number, done: () -> ())
	bot.state:SetAttribute("Look", look)
	publish(bot, "work")
	bot.readyAt = now + seconds / bot.pace
	bot.done = done
end

local function say(bot: Bot, text: string)
	if bot.state:GetAttribute("Status") ~= text then
		bot.state:SetAttribute("Status", text)
	end
end

local function earn(session: any, bot: Bot, pay: any)
	if not pay or pay.coins < 1 then
		return
	end
	Rules.earn(session.data, pay.coins)
	session.dirty = true
	local state = bot.state
	state:SetAttribute("Pay", pay.coins)
	state:SetAttribute("PayAt", pay.at)
	state:SetAttribute("PayColor", pay.color)
	state:SetAttribute("PaySeq", (state:GetAttribute("PaySeq") or 0) + 1)
end

local function newBot(plot: any, info: Workers.Info): Bot
	local home = HOMES[info.id](plot)
	local state = Instance.new("Configuration")
	state.Name = info.id
	state:SetAttribute("Model", info.cast)
	state:SetAttribute("From", home)
	state:SetAttribute("To", home)
	state:SetAttribute("Start", 0)
	state:SetAttribute("Time", 0)
	state:SetAttribute("Look", plot.padPosition)
	state:SetAttribute("Act", "idle")
	state:SetAttribute("Status", "Clocking in")
	state.Parent = room(plot)
	return { state = state, position = home, path = {}, arriveAt = 0, readyAt = 0, round = 0, pace = 1 }
end

-- true when the bot stands at `to` and may work; otherwise it starts walking there
local function at(bot: Bot, plot: any, to: Vector3, speed: number, now: number): boolean
	if (bot.position - to).Magnitude < 0.5 then
		return true
	end
	walk(bot, plot, to, speed, now)
	return false
end

-- where a worker belongs when it has nothing to fetch or sell: its station, else its corner
local function home(bot: Bot, plot: any, id: string): Vector3
	local station = bot.station and Stations.get(plot)[bot.station]
	return if station then station.standPosition else HOMES[id](plot)
end

-- the Sweeper has no station when three others do: it tidies up round theirs in turn
local function tidy(session: any, bot: Bot, info: Workers.Info, level: number, now: number, why: string?)
	local plot = session.plot
	local busy = StationWork.busy(session)
	if #busy == 0 then
		say(bot, why or "Waiting for something to sweep")
		if at(bot, plot, HOMES[info.id](plot), info.speed[level], now) then
			publish(bot, "idle")
		end
		return
	end
	local index = busy[bot.round % #busy + 1]
	local station = Stations.get(plot)[index]
	say(bot, why or "Sweeping up scraps")
	if not at(bot, plot, scrapSpot(station), info.speed[level], now) then
		return
	end
	work(bot, Workers.Station.swing[level], station.lookAt, now, function()
		earn(session, bot, StationWork.scraps(session, index))
		bot.round += 1
	end)
end

-- nothing to do for the player: break a toy at the station. `why` says what is missing.
local function spare(session: any, bot: Bot, info: Workers.Info, level: number, now: number, why: string?)
	local plot = session.plot
	local index = bot.station
	local station = index and Stations.get(plot)[index]
	if not index or not station then
		tidy(session, bot, info, level, now, why)
		return
	end
	say(bot, why or `Smashing at station {index}`)
	if not at(bot, plot, station.standPosition, info.speed[level], now) then
		return
	end
	if StationWork.ready(session, index, level, hooks.stationToy) then
		work(bot, Workers.Station.swing[level], station.lookAt, now, function()
			earn(session, bot, StationWork.hit(session, index))
		end)
	else
		bot.state:SetAttribute("Look", station.lookAt)
		say(bot, why or "Next toy is on its way")
		publish(bot, "idle")
	end
end

-- the nearest ordinary piece that has landed; the Core is left for the player
local function nextPiece(session: any, from: Vector3): any
	local best, bestDistance = nil, math.huge
	local now = os.clock()
	for _, piece in Loose.list(session.player, session.plot.padPosition) do
		if not piece.core and now > piece.lands + 0.6 then
			local distance = (piece.position - from).Magnitude
			if distance < bestDistance then
				best, bestDistance = piece, distance
			end
		end
	end
	return best
end

local JOBS: { [string]: (any, Bot, Workers.Info, number, number) -> () } = {}

JOBS.sweeper = function(session, bot, info, level, now)
	local plot, speed = session.plot, info.speed[level]
	local piece = if hooks.bagFull(session) then nil else nextPiece(session, bot.position)
	if not piece then
		spare(session, bot, info, level, now, if hooks.bagFull(session) then "Bag is full: sell it!" else nil)
		return
	end
	say(bot, "Sweeping up your parts")
	-- stand at the piece, or at the pad's edge and reach in with the broom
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
	if not at(bot, plot, frame:PointToWorldSpace(Vector3.new(x, 0, z)), speed, now) then
		return
	end
	local centre = piece.position
	work(bot, info.work[level], centre, now, function()
		local reach = (info.reach :: { number })[level]
		local list = table.clone(Loose.list(session.player))
		for _, other in list do
			local near = other == piece
				or (not other.core and ((other.position - centre) * Vector3.new(1, 0, 1)).Magnitude <= reach)
			if near and Loose.take(session.player, other, function(voxels, value)
				return hooks.collect(session, voxels, value)
			end, bot.position) then
				session.dirty = true
			end
		end
	end)
end

-- sells only a full bag, and only after a pause, so you can sell at full price first
JOBS.cashier = function(session, bot, info, level, now)
	local plot, speed = session.plot, info.speed[level]
	if not hooks.bagFull(session) then
		bot.wait = nil
		spare(session, bot, info, level, now, "Waiting for a full bag")
		return
	end
	say(bot, "Selling your bag")
	if not at(bot, plot, HOMES.cashier(plot), speed, now) then
		return
	end
	bot.wait = bot.wait or now
	if now - (bot.wait :: number) < info.work[level] then
		publish(bot, "idle")
		return
	end
	bot.wait = nil
	work(bot, 1.2, spot(plot, "sell", SellStand.CashierWork.X, SellStand.CashierWork.Z), now, function()
		-- the player may have sold it themselves while the cashier counted
		if hooks.bagFull(session) then
			hooks.sell(session, (info.rate :: { number })[level])
		end
	end)
end

JOBS.basher = function(session, bot, info, level, now)
	local plot, speed = session.plot, info.speed[level]
	if not hooks.canBash(session) then
		spare(session, bot, info, level, now, if session.pad then "Your turn: finish the toy!" else "No toy on your pad")
		return
	end
	say(bot, "Smashing your toy")
	if not at(bot, plot, bay(plot, KEEP + 0.8, 2), speed, now) then
		return
	end
	-- the swing lands at the end of the job, so the animation and the break line up
	work(bot, info.work[level], plot.padPosition, now, function()
		if hooks.canBash(session) then
			hooks.bash(session, bot.position, (info.power :: { number })[level], (info.rate :: { number })[level])
		end
	end)
end

-- waits for an empty pad, fetches from the claw machine, carries it over
JOBS.stocker = function(session, bot, info, level, now)
	local plot, speed = session.plot, info.speed[level]
	if not hooks.canStock(session) then
		bot.wait = nil
		spare(session, bot, info, level, now, if session.pad then "Pad is busy" else "No won toy to fetch")
		return
	end
	bot.wait = bot.wait or now
	if now - (bot.wait :: number) < info.work[level] then
		spare(session, bot, info, level, now, "Fetching your toy soon")
		return
	end
	say(bot, "Fetching your toy")
	local drop = bay(plot, -KEEP - 0.8, 2)
	if (bot.position - drop).Magnitude < 0.5 then
		bot.wait = nil
		work(bot, 1, plot.padPosition, now, function()
			if hooks.canStock(session) then
				hooks.stock(session, (info.rate :: { number })[level])
			end
		end)
	else
		walk(bot, plot, drop, speed, now)
	end
end

-- called about ten times a second for each player
function Crew.step(session: any)
	-- workers are records now (shared/Workers); the thread that rebuilds their jobs replaces this file
	do
		return
	end
	local data, plot = session.data, session.plot
	local now = Workspace:GetServerTimeNow()
	local given = Workers.stations(data, #Stations.get(plot))
	local pace = 1 + Prestige.perk(data, "crew")
	for _, info in Workers.List do
		local level = math.min(Workers.level(data, info.id), Workers.MaxLevel)
		local bot: Bot? = session.crew[info.id]
		if level < 1 then
			continue
		end
		if not bot then
			bot = newBot(plot, info)
			session.crew[info.id] = bot
		end
		local b = bot :: Bot
		b.station = given[info.id]
		b.pace = pace
		if b.state:GetAttribute("Level") ~= level then
			b.state:SetAttribute("Level", level)
		end
		if now < b.arriveAt then
			continue
		end
		if #b.path > 0 then
			startLeg(b, info.speed[level], now)
			continue
		end
		if now < b.readyAt then
			continue
		end
		local done = b.done
		b.done = nil
		if data.resting[info.id] then
			b.wait = nil
			say(b, "On a break")
			if at(b, plot, home(b, plot, info.id), info.speed[level], now) then
				publish(b, "rest")
			end
			continue
		end
		if done then
			done()
		end
		JOBS[info.id](session, b, info, level, now)
	end
	-- station lamps: dark without a worker, bright while it swings
	local states = {}
	for id, index in given do
		local b: Bot? = session.crew[id]
		local swinging = b ~= nil and now < b.readyAt and b.state:GetAttribute("Act") == "work"
			and (b.position - Stations.get(plot)[index].standPosition).Magnitude < 0.5
		states[index] = if swinging then "working" else "idle"
	end
	for index = 1, #Stations.get(plot) do
		Stations.setState(plot, index, (states[index] or "locked") :: any)
	end
end

-- the room is being freed
function Crew.clear(session: any)
	StationWork.clear(session)
	room(session.plot):ClearAllChildren()
	session.crew = {}
end

return Crew
