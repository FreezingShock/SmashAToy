-- Studio's test controls, on the server. Script Luau run from Studio cannot share the running game's
-- modules, so this puts a BindableFunction in ServerStorage that shared/StudioKit.luau invokes.
-- Nothing here exists outside Studio, and everything that changes progress or behaviour is refused
-- unless this session is on a throwaway save (the TestSave attribute, see Save.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Charms = require(Shared.Charms)
local DevFlags = require(Shared.DevFlags)
local DevPresets = require(Shared.DevPresets)
local FrameCost = require(Shared.FrameCost)
local DaySky = require(Shared.DaySky)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Workers = require(Shared.Workers)
local Tools = require(Shared.Tools)

local Server = script.Parent
local CharmFinds = require(Server.CharmFinds)
local ClawUpgrade = require(Server.ClawUpgrade)
local Film = require(Server.Film)
local Join = require(Server.Join)
local Loose = require(Server.Loose)
local Refit = require(Server.Refit)
local Rewards = require(Server.Features.Rewards)
local Room = require(Server.Room)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local Stay = require(Server.Features.Stay)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)
local World = require(Server.World)

type Session = Sessions.Session
type Handlers = { [string]: (Session, any) -> () }

local Dev = {}

Dev.Attribute = "Dev" -- on ServerStorage: the switches to turn on, e.g. "menu cutscenes preset=mid"
Dev.Bridge = "DevBridge"

local handlers: Handlers = {}
local smashing: { [Session]: any } = {} -- the running or last autosmash

local acting: Player? = nil -- who the commands act on; nil is the first player

local function session(): Session
	local player = if acting and acting.Parent then acting else Players:GetPlayers()[1]
	local found = player and Sessions.all[player]
	assert(found, "no player has joined yet: wait a moment after Play")
	return found
end

local function toy(id: any): any
	if id == nil then
		local list = ToyList.byTier[session().data.tier]
		return list[math.random(#list)]
	end
	return assert(ToyList.byId[id], `no toy "{id}"`)
end

local function send(s: Session, kind: string, payload: any)
	assert(handlers[kind], `no message "{kind}"`)
	handlers[kind](s, payload)
end

local function root(s: Session): BasePart
	local _, part = Sessions.character(s.player)
	return assert(part, "the character is not standing yet")
end

local function stand(s: Session, at: CFrame)
	local model = root(s).Parent :: Model
	model:PivotTo(at)
	Sessions.send(s.player, "face", at)
end

local function padSpot(s: Session): CFrame
	local pad = s.plot.padPosition
	local door = s.plot.spawnCFrame.Position
	local out = Vector3.new(door.X - pad.X, 0, door.Z - pad.Z)
	local from = pad + (if out.Magnitude > 1 then out.Unit else Vector3.zAxis) * 8 + Vector3.new(0, 3, 0)
	return CFrame.lookAt(from, Vector3.new(pad.X, from.Y, pad.Z))
end

local function setToy(s: Session, info: any)
	local chosen = toy(info.id)
	ToyPad.set(s, chosen, info.mult or 1, math.floor((info.smashed or 0) * ToyList.voxels[chosen.id]), info.trait, info.size)
	s.dirty = true
	return chosen
end

local function hold(s: Session, id: string)
	local tool = assert(Tools.get(id), `no tool "{id}"`)
	assert(Rules.ownsTool(s.data, tool), `{id} is not owned: give it with preset or set`)
	local character = assert(s.player.Character, "no character")
	local backpack = assert(s.player:FindFirstChildOfClass("Backpack"), "no backpack")
	for _, object in character:GetChildren() do
		if object:IsA("Tool") then
			object.Parent = backpack
		end
	end
	if not tool.bare then -- the fists are what is left in empty hands
		local found = assert(backpack:FindFirstChild(tool.name), `{id} is not in the backpack`)
		found.Parent = character
	end
	return tool
end

-- the commands ------------------------------------------------------------------
local commands: { [string]: (any) -> any } = {}
local READ_ONLY = { help = true, state = true, pad = true, sky = true, perf = true, report = true, cost = true }

function commands.help()
	return "state, preset NAME, set {coins=,tier=,clawStage=,capsules=,fuses=,cannonTier=,cannonStage=,...}, give COINS, toy {id=,trait=,size=,smashed=0..1}, "
		.. "charm ID (found now, beside the pad), queue {ids}, clear, pad, cost {seconds=}, smash SHARE, collect, sell, win {id=,trait=,size=}, send {kind,payload}, goto SPOT "
		.. "(pad, hall, room, door or a part's name), autosmash {tool=,id=,seconds=}, report, stop, "
		.. "advance {toys=}, furnish, stay, daily DAY, sky HOUR|{hour=,speed=}|false, perf {seconds=}, player NUMBER, film SET|{ids}|{shots=,takes=}|calibrate|status|stop"
end

function commands.state()
	local s = session()
	local data = s.data
	local view = s.pad
	return {
		testSave = Join.testName or "none (Studio save)",
		coins = data.coins,
		tier = data.tier,
		clawStage = data.clawStage,
		capsules = data.capsules,
		drop = `{data.dropTier}.{data.dropStage}`,
		fuses = data.fuses,
		cannon = `{data.cannonTier}.{data.cannonStage}`,
		tools = table.clone(data.toolLevels),
		upgrades = table.clone(data.upgrades),
		workers = Workers.count(data),
		workerTickets = data.workerTickets,
		pad = if view then `{view.toy.id} {view.grid.count - view.grid.coreCount}/{view.grid.total - view.grid.coreTotal} voxels left` else "empty",
		stash = #data.stash,
		bag = `{math.floor(data.bagVoxels)}/{Rules.stat(data, Economy, "bag")} worth {math.floor(data.bagValue)}`,
		loose = Loose.count(s.player),
	}
end

function commands.preset(name: string)
	local s = session()
	local made = assert(DevPresets.build(name), `no preset "{name}": fresh, early, mid, late, max or tier1..7`)
	assert(not s.game, "finish the claw game first")
	ToyPad.clear(s)
	Loose.drain(s.player)
	local data = s.data :: any
	-- what was bought with Robux, and the menu's choices, stay
	local keep = { purchases = true, receipts = true, settings = true, boosts = true, boostFull = true }
	for key, value in made :: any do
		if not keep[key] then
			data[key] = value
		end
	end
	data.pad = nil
	Refit.all(s)
	return `preset {name}: rarity {data.tier}, {data.coins} coins`
end

function commands.set(values: any)
	local s = session()
	local data = s.data :: any
	for key, value in values do
		if key == "tools" then
			for id, level in value do
				assert(Tools.get(id), `no tool "{id}"`)
				data.tools[id] = true
				data.toolLevels[id] = level
			end
		elseif key == "upgrades" then
			for id, level in value do
				data[key][id] = level
			end
		else
			assert(type(data[key]) == type(value), `the save has no {type(value)} called {key}`)
			data[key] = value
		end
	end
	-- the same limits a loaded save gets
	for key, value in Rules.sanitize(data, Economy) :: any do
		data[key] = value
	end
	Refit.all(s)
	return commands.state()
end

function commands.give(coins: number)
	local s = session()
	s.data.coins += coins
	s.dirty = true
	return s.data.coins
end

function commands.toy(info: any)
	local s = session()
	return setToy(s, info or {}).id
end

-- every free room furnished, to measure a full server with one player
function commands.furnish()
	World.furnishAll()
	return "every room is furnished; free ones stay so until someone moves in and out"
end

-- an empty pad, line and floor
function commands.clear()
	local s = session()
	ToyPad.clear(s)
	Loose.drain(s.player)
	s.data.pad = nil
	table.clear(s.data.stash)
	table.clear(s.data.vault)
	s.dirty = true
	return "cleared"
end

-- finds a charm as if a Core had held it
function commands.charm(id: string)
	local s = session()
	local charm = assert(Charms.get(id), `no charm "{id}"`)
	s.data.charms[id] = true
	CharmFinds.show(s, charm, s.plot.padPosition + Vector3.new(0, 0.6, 0))
	return `{Charms.count(s.data.charms)} of {Charms.Total} charms`
end

function commands.queue(ids: { string })
	local s = session()
	for _, id in ids do
		assert(#s.data.stash < Rules.StashMax, "the queue is full")
		table.insert(s.data.stash, { id = toy(id).id, mult = 1, removed = 0 })
	end
	s.dirty = true
	return #s.data.stash
end

-- breaks this share of what is left on the pad at once; 1 finishes the toy
function commands.smash(share: number?)
	local s = session()
	local view = assert(s.pad, "nothing on the pad")
	local left = view.grid.count - view.grid.coreCount
	local n = math.floor(left * math.clamp(share or 1, 0, 1) + 0.5)
	local removed = view:remove(view.grid:nearest(view.grid.gx / 2, view.grid.gy, view.grid.gz / 2, n))
	ToyPad.spill(s, removed, s.plot.padPosition, { pieces = 40, fling = 1 })
	ToyPad.spill(s, view:remove(view.grid:floating()), s.plot.padPosition, { pieces = 10, fling = 1, falls = true })
	if view.grid.count - view.grid.coreCount <= 0 then
		ToyPad.finish(s)
	else
		ToyPad.save(s)
	end
	s.dirty = true
	return n
end

-- every loose part goes into the bag, full or not
function commands.collect()
	local s = session()
	local voxels, value = Loose.drain(s.player)
	s.data.bagVoxels += voxels
	s.data.bagValue += value
	s.dirty = true
	return math.floor(value)
end

function commands.sell()
	local s = session()
	local before = s.data.coins
	Sales.sell(s, (s.plot.prompts.sell.Parent :: BasePart).Position)
	return s.data.coins - before
end

-- what a won claw game leaves behind, without playing it
function commands.win(info: any)
	local s = session()
	info = info or {}
	local chosen = toy(info.id)
	Rules.recordWin(s.data, chosen.id, nil)
	if s.pad then
		assert(#s.data.stash < Rules.StashMax, "the queue is full")
		table.insert(s.data.stash, { id = chosen.id, mult = 1, removed = 0, trait = info.trait, size = info.size })
	else
		setToy(s, { id = chosen.id, trait = info.trait, size = info.size })
	end
	Room.refreshTrophies(s)
	s.dirty = true
	return chosen.id
end

-- any message a screen sends, handled by the real code: {kind = "buy", payload = "bag"}
function commands.send(message: any)
	local s = session()
	send(s, message.kind, message.payload)
	return commands.state()
end

function commands.goto(spot: any)
	local s = session()
	local plot = s.plot
	local at: CFrame
	if typeof(spot) == "Vector3" then
		at = CFrame.new(spot)
	elseif spot == "pad" then
		at = padSpot(s)
	elseif spot == "hall" then
		at = plot.hallCFrame
	elseif spot == "room" then
		at = plot.spawnCFrame
	elseif spot == "door" then
		at = plot.spawnCFrame
	else
		local found = plot.model:FindFirstChild(spot, true) or workspace:FindFirstChild(spot, true)
		assert(found and (found:IsA("BasePart") or found:IsA("Model")), `no part or model "{spot}"`)
		local pivot = (found :: any):GetPivot() :: CFrame
		at = CFrame.new(pivot.Position + Vector3.new(0, 3, 0)) * pivot.Rotation
	end
	stand(s, at)
	return tostring(at.Position)
end

-- an exact place, for the film kit
function commands.stand(at: CFrame)
	stand(session(), at)
	return tostring(at.Position)
end

-- where the toy on the pad really is, to catch one floating or sunk
function commands.pad()
	local s = session()
	local view = assert(s.pad, "nothing on the pad")
	local low, high = math.huge, -math.huge
	for _, part in view.folder:GetDescendants() do
		if part:IsA("BasePart") then
			low = math.min(low, part.Position.Y - part.Size.Y / 2)
			high = math.max(high, part.Position.Y + part.Size.Y / 2)
		end
	end
	local top = s.plot.padCFrame.Position.Y
	return { toy = view.toy.id, scale = view.scale, padTop = top, lowest = low, highest = high, gap = low - top }
end

-- Attacks the pad with a real weapon, through the same messages a player sends, so hits, parts and
-- effects all happen. Runs on by itself: ask `report` after, and measure the client while it runs.
function commands.autosmash(info: any)
	local s = session()
	info = info or {}
	local tool = hold(s, info.tool or "hammer")
	if info.id or not s.pad then
		setToy(s, info)
	end
	stand(s, padSpot(s))
	local view = s.pad
	local start = view.grid.count - view.grid.coreCount
	local run = { tool = tool.id, toy = view.toy.id, seconds = 0, voxels = 0, of = start, frames = 0, worst = 0, loose = 0, done = false, stopped = false }
	smashing[s] = run
	local began = os.clock()
	task.spawn(function()
		local limit = info.seconds or 30
		while not run.stopped and smashing[s] == run and os.clock() - began < limit and s.pad == view do
			local keys = view.grid:allKeys()
			local cell = view.grid.cells[keys[math.random(#keys)]]
			send(s, "swing", { tool = tool.id, aim = view:position(cell.x, cell.y, cell.z, 1, 1, 1).Position })
			local step = RunService.Heartbeat:Wait()
			run.frames += 1
			run.worst = math.max(run.worst, step)
			run.seconds = os.clock() - began
			run.voxels = start - math.max(0, view.grid.count - view.grid.coreCount)
			run.loose = math.max(run.loose, Loose.count(s.player))
		end
		if s.pad ~= view then
			run.voxels = start -- the toy was finished
		end
		run.done = true
	end)
	return `smashing {run.toy} with {run.tool} for up to {info.seconds or 30} s; ask "report" for the result`
end

function commands.report()
	local run = smashing[session()]
	if not run then
		return "no autosmash yet"
	end
	return {
		tool = run.tool,
		toy = run.toy,
		done = run.done,
		seconds = math.floor(run.seconds * 10) / 10,
		broke = `{run.voxels}/{run.of} voxels`,
		serverFps = math.floor(run.frames / math.max(run.seconds, 1e-3) + 0.5),
		worstFrameMs = math.floor(run.worst * 1000 + 0.5),
		mostLooseParts = run.loose,
	}
end

function commands.stop()
	local run = smashing[session()]
	if run then
		run.stopped = true
	end
	return "stopped"
end

-- Plays the money loop without walking or waiting: win a toy of your rarity, break it, sell it, then
-- buy whatever is cheapest, all through the game's own rules. For reaching a later state honestly and
-- for finding a purchase that fails. It says nothing about pacing: see design/economy_sim.py.
function commands.advance(info: any)
	local s = session()
	info = info or {}
	local log = {}
	for i = 1, info.toys or 10 do
		assert(not s.game, "finish the claw game first")
		ToyPad.clear(s)
		setToy(s, {})
		commands.smash(1)
		commands.collect()
		local earned = commands.sell()
		local bought = {}
		for _ = 1, 40 do
			local best: { cost: number, kind: string, payload: any, name: string }? = nil
			local function offer(cost: number?, kind: string, payload: any, name: string)
				if cost and cost <= s.data.coins and (not best or cost < best.cost) then
					best = { cost = cost, kind = kind, payload = payload, name = name }
				end
			end
			for _, key in Economy.GearOrder do
				offer(Rules.nextCost(s.data, Economy, key), "buy", key, key)
			end
			for _, tool in Tools.List do
				if Rules.ownsTool(s.data, tool) then
					offer(Rules.weaponCost(s.data, Economy, Rules.toolLevel(s.data, tool.id)), "upgradeTool", tool.id, tool.id)
				else
					offer(tool.cost, "buyTool", tool.id, tool.id)
				end
			end
			local step = Rules.clawPath(s.data, Economy)[1]
			if step and not ClawUpgrade.busy(s) then
				offer(step.total, "clawUp", step.index, "claw machine")
			end
			if not best then
				break
			end
			local coins = s.data.coins
			send(s, best.kind, best.payload)
			if s.data.coins == coins then
				table.insert(log, `toy {i}: buying {best.name} for {best.cost} did nothing`)
				break
			end
			table.insert(bought, best.name)
		end
		table.insert(log, `toy {i}: +{earned}, rarity {s.data.tier}, bought {if #bought > 0 then table.concat(bought, " ") else "nothing"}`)
	end
	ToyPad.clear(s)
	s.dirty = true
	return table.concat(log, "\n")
end

-- the time of day, for everyone: { hour = 19 } holds it there, { hour = 5, speed = 60 } runs on from it, false is the real clock
function commands.sky(info: any)
	local to = if type(info) == "number" then { hour = info } else info or {}
	local speed = to.speed or 0
	workspace:SetAttribute("DayHour", if to.hour and speed == 0 then to.hour else nil)
	workspace:SetAttribute("DaySpeed", if speed ~= 0 then speed else nil)
	workspace:SetAttribute("DayZero", if speed ~= 0 then DaySky.zero(workspace:GetServerTimeNow(), to.hour or 0, speed) else nil)
	return `hour {math.floor((DaySky.read(workspace)) * 100) / 100}`
end

function commands.perf(info: any)
	local frames, total, worst = 0, 0, 0
	repeat
		local step = RunService.Heartbeat:Wait()
		frames, total, worst = frames + 1, total + step, math.max(worst, step)
	until total >= (info and info.seconds or 3)
	local parts = 0
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return { fps = math.floor(frames / total + 0.5), worstFrameMs = math.floor(worst * 1000 + 0.5), parts = parts }
end

-- what each timed system costs on the server (shared/FrameCost)
function commands.cost(info: any)
	return FrameCost.measure(info and info.seconds or 8, function()
		return RunService.Heartbeat:Wait()
	end)
end

-- which player the next commands act on, by number or name; nothing is the first one
function commands.player(who: any?)
	local list = Players:GetPlayers()
	local found: Player? = nil
	for i, player in list do
		if who == i or who == player.Name then
			found = player
		end
	end
	assert(found or who == nil, `no player "{who}": there are {#list}`)
	acting = found
	return session().player.Name
end

-- films shots by themselves: { film = "first" }, or ids; "stop" and "status" (docs/guides/film.md)
function commands.film(what: any)
	return Film.command(what, {
		session = session,
		act = function(name: string, argument: any)
			return commands[name](argument)
		end,
		press = send,
	})
end

-- the leaving offer (Features/Stay), without waiting or opening Roblox's menu
function commands.stay()
	return Stay.force(session())
end

-- the seven daily chests (Features/Rewards): makes the chest of day 1 to 7 ready to open
function commands.daily(day: number)
	Rewards.setDaily(session(), tonumber(day) or 1)
	return `daily chest {day or 1} is ready`
end

-- runs one command; errors come back as text
function Dev.run(name: string, argument: any): any
	local command = commands[name]
	if not command then
		return `ERROR: no command "{name}". {commands.help()}`
	end
	if not Join.testName and not READ_ONLY[name] then
		return "ERROR: this session is not on a test save. Stop, set TestSave (StudioKit.arm) and press Play again."
	end
	local ok, result = pcall(command, argument)
	return if ok then result else `ERROR: {result}`
end

-- the switches this session was started with
function Dev.switches(): string
	local set = ServerStorage:GetAttribute(Dev.Attribute)
	return if RunService:IsStudio() and Join.testName and type(set) == "string" then set else ""
end

-- Call before players join: the switches must be there when their screen starts.
function Dev.start(featureHandlers: Handlers)
	if not RunService:IsStudio() then
		return
	end
	handlers = featureHandlers
	if Join.testName then
		Film.start()
	end
	local switches = Dev.switches()
	local skip = {}
	for _, name in DevFlags.Names do
		if string.find(` {switches} `, ` {name} `, 1, true) then
			table.insert(skip, name)
		end
	end
	ReplicatedStorage:SetAttribute(DevFlags.Attribute, if #skip > 0 then table.concat(skip, " ") else nil)
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Dev.Bridge
	bridge.OnInvoke = Dev.run
	bridge.Parent = ServerStorage
	-- a preset named in the switches is applied once the player has arrived
	local preset = string.match(switches, "preset=(%w+)")
	if preset then
		task.spawn(function()
			while not (Players:GetPlayers()[1] and Sessions.all[Players:GetPlayers()[1]]) do
				task.wait(0.2)
			end
			print(`[Dev] {Dev.run("preset", preset)}`)
		end)
	end
	if switches ~= "" then
		print(`[Dev] switches: {switches}`)
	end
end

return Dev
