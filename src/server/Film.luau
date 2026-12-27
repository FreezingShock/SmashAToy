-- Directs the film kit: sets each shot of shared/FilmShots up on a test save, tells the player's screen
-- to act and film it (client/Film.luau), and says in the Output when to record. The recorder on the
-- computer (tools/film/record.py) reads those lines out of Studio's log, so nobody has to press anything.
-- Reached only through server/Dev.luau, which is dead outside Studio and refuses anything but a test save.
--
--   [Film] calibrate                      the screen is one color: find it in the picture
--   [Film] roll take=S1-2 shot=S1         start recording
--   [Film] stop take=S1-2                 stop
--   [Film] drop take=S1-2 why=...         something went wrong: throw the take away
--   [Film] done takes=9
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local FilmShots = require(Shared.FilmShots)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Tools = require(Shared.Tools)

local Server = script.Parent
local BuildPads = require(Server.BuildPads)
local Sessions = require(Server.Sessions)

local Film = {}

-- what Dev lends: its commands, the player acting, and the real handlers of a screen's messages
export type Kit = { session: () -> any, act: (string, any?) -> any, press: (any, string, any?) -> () }

Film.Settle = 2 -- seconds for a new state to stand still before recording
Film.Lead = 3 -- seconds between "roll" and the action: the log is read and OBS starts in this time
Film.Tail = 1 -- seconds recorded after the action
Film.Gap = 1.5 -- seconds between takes, for the file to be closed
Film.Slate = 0.4 -- seconds the screen is one color before the action, which is where the takes are lined up
Film.After = 2.5 -- seconds that follow what a shot waited for

local won: { [string]: { id: string, trait: string?, size: string? } } = {} -- what each claw shot left on the pad
local run: { stopped: boolean, shot: string, done: number, of: number, failed: { string } }? = nil
local heard: { [string]: boolean } = {} -- marks the acting player's screen has sent back for this take
local channel: RemoteEvent? = nil

local function say(line: string)
	print(`[Film] {line}`)
end

-- a remote of its own, made only in Studio, so the game's messages know nothing of films
function Film.start()
	if not RunService:IsStudio() or channel then
		return
	end
	local made = Instance.new("RemoteEvent")
	made.Name = "Film"
	made.OnServerEvent:Connect(function(_, mark)
		if type(mark) == "string" then
			heard[mark] = true
		end
	end)
	made.Parent = ReplicatedStorage
	channel = made
end

local function show(player: Player, message: any)
	(channel :: RemoteEvent):FireClient(player, message)
end

-- where a shot is measured from: +Z points at the side the player stands on
local function facing(from: Vector3, toward: Vector3): CFrame
	local way = (toward - from) * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 1 then way.Unit else Vector3.zAxis
	return CFrame.lookAt(from, from - way)
end

function Film.anchor(plot: any, name: string): CFrame
	local middle = plot.origin.Position
	local function prompt(id: string): CFrame
		local at = (plot.prompts[id].Parent :: BasePart).Position
		return facing(Vector3.new(at.X, middle.Y, at.Z), middle)
	end
	if name == "pad" then
		-- just inside the door, a little to the right of its middle: the side the player plays from
		return facing(plot.padPosition, (plot.origin * CFrame.new(2.5, 0, 29)).Position)
	elseif name == "room" then
		return plot.origin
	end
	assert(plot.prompts[name], `no place "{name}" to film from`)
	return prompt(name)
end

local loaded: { [string]: number } = {} -- when a slow weapon can be used again
local lastState: { [any]: string } = setmetatable({} :: any, { __mode = "k" })

local function prepare(kit: Kit, id: string, shot: FilmShots.Shot)
	local s = kit.session()
	s.filming = true -- nothing sells by itself before the shot does
	local state = FilmShots.States[shot.state]
	if s.below then
		kit.press(s, "surface") -- the shot before this one was a rebirth
		task.wait(5)
	end
	local gaveUp = os.clock() + 20
	while s.game and os.clock() < gaveUp do
		task.wait(0.2) -- a machine's game closes by itself
	end
	-- a shot that changes the save leaves it unfit for the next one
	local wanted = shot.state .. if shot.crew then " with crew" else ""
	if lastState[s] ~= wanted then
		kit.act("preset", state.preset)
		if next(state.set) then
			kit.act("set", state.set)
		end
		if not shot.crew then
			kit.act("set", { crew = {} })
		end
		task.wait(1)
	end
	kit.act("clear") -- what the shot before left on the pad, in the line and on the floor
	lastState[s] = if shot.set or shot.fill or shot.anchor ~= "pad" then "used" else wanted
	if shot.set then
		kit.act("set", shot.set)
	end
	if shot.fill then
		-- a real toy's real parts, not a made-up number
		kit.act("toy", { size = "colossal" })
		task.wait(0.3)
		kit.act("smash", 1)
		task.wait(0.3)
		kit.act("collect")
	end
	if shot.prize then
		local prize = assert(won[shot.prize], `film {shot.prize} first: {id} smashes the toy it wins`)
		kit.act("toy", { id = prize.id, trait = prize.trait, size = prize.size, smashed = shot.smashed })
	elseif shot.toy then
		kit.act("toy", shot.toy)
	end
	local anchor = Film.anchor(s.plot, shot.anchor)
	if shot.stand then
		local at = anchor * Vector3.new(shot.stand[1], 3, shot.stand[2])
		local look = anchor.Position
		kit.act("stand", CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z)))
	end
	return s, anchor
end

-- what the server does in a shot; the rest is done by the player's screen
local act: { [string]: (Kit, any, any) -> () } = {
	play = function(kit, s, machine)
		if machine == "drop" then
			kit.press(s, "dropPlay")
		elseif machine == "cannon" then
			kit.press(s, "cannonPlay")
		elseif machine == "chute" then
			kit.press(s, "ride")
		else
			kit.press(s, "play", s.data.tier)
		end
	end,
	-- straight to the next rarity, which is the rebuild with its own camera
	upgrade = function(kit, s)
		for _, stop in Rules.clawPath(s.data, Economy) do
			if stop.tier > s.data.tier then
				kit.press(s, "clawUp", stop.index)
				return
			end
		end
	end,
	-- things of the Arcade build themselves, bought as if the player stood on their buttons
	build = function(_, s, ids)
		for _, id in ids do
			assert(BuildPads.buy(s, id), `{id} cannot be built yet`)
		end
	end,
	sell = function(kit)
		kit.act("sell")
	end,
	toy = function(kit, _, info)
		kit.act("toy", info)
	end,
	set = function(kit, _, fields)
		kit.act("set", fields)
	end,
	smash = function(kit, _, share)
		kit.act("smash", share)
	end,
}

local function film(kit: Kit, id: string, number: number)
	local me = run :: any
	local shot = FilmShots.List[id]
	local take = `{id}-{number}`
	local s, anchor = prepare(kit, id, shot)
	-- the nuke of the shot before: without this the player holds the button and nothing happens
	while shot.tool and os.clock() < (loaded[shot.tool] or 0) and not me.stopped do
		task.wait(0.2)
	end
	table.clear(heard)
	show(s.player, { op = "ready", take = take, shot = id, anchor = anchor })
	local gaveUp = os.clock() + 20
	while not heard.ready and os.clock() < gaveUp do
		task.wait(0.1)
	end
	assert(heard.ready, "the player's screen did not answer")
	task.wait(Film.Settle)
	say(`roll take={take} shot={id}`)
	task.wait(Film.Lead)
	show(s.player, { op = "action", take = take, slate = Film.Slate })
	local began = os.clock() + Film.Slate
	local steps = {}
	for _, step in shot.does or {} do
		if act[step[2]] then
			table.insert(steps, step)
		end
	end
	local ends = began + shot.seconds
	local found = false
	while os.clock() < ends and not me.stopped do
		for i = #steps, 1, -1 do
			if os.clock() - began >= steps[i][1] then
				local step = table.remove(steps, i) :: any
				act[step[2]](kit, s, step[3])
			end
		end
		if shot.untilMark and heard[shot.untilMark] and not found then
			found = true
			ends = math.min(ends, os.clock() + Film.After)
		end
		RunService.Heartbeat:Wait()
	end
	if shot.tool then
		loaded[shot.tool] = os.clock() + Tools.get(shot.tool).cooldown
	end
	show(s.player, { op = "end", take = take })
	task.wait(Film.Tail)
	say(`stop take={take}`)
	show(s.player, { op = "leave" })
	if shot.anchor == "claw" and found then
		local view, info = s.pad, s.padInfo
		won[id] = if view and info then { id = view.toy.id, trait = info.trait, size = info.size } else nil
		say(`prize shot={id} toy={if view then view.toy.id else "none"}`)
	end
	if shot.untilMark and not found and not shot.orNot and not me.stopped then
		say(`drop take={take} why=never reached "{shot.untilMark}"`)
		return false
	end
	return true
end

local function direct(kit: Kit, ids: { string }, takes: number, from: number)
	local me = run :: any
	for _, id in ids do
		for n = from, from + takes - 1 do
			-- a take that fails gets one more try
			for try = 1, 2 do
				if me.stopped then
					break
				end
				me.shot = id
				local ok, good = pcall(film, kit, id, n)
				if not ok then
					say(`stop take={id}-{n}`)
					say(`drop take={id}-{n} why={good}`)
				end
				task.wait(Film.Gap)
				if ok and good then
					me.done += 1
					break
				elseif try == 2 then
					table.insert(me.failed, `{id}-{n}`)
				end
			end
		end
	end
	for _, player in Players:GetPlayers() do
		show(player, { op = "leave" })
		if Sessions.all[player] then
			Sessions.all[player].filming = nil
		end
	end
	say(`done takes={me.done}{if #me.failed > 0 then ` failed={table.concat(me.failed, ",")}` else ""}`)
	if run == me then
		run = nil
	end
end

-- "first" (a set), "S1", { "S1", "S7" }, { shots = ..., takes = 2, from = 3 }, "calibrate", "status", "stop"
function Film.command(what: any, kit: Kit): any
	assert(RunService:IsStudio(), "Studio only")
	if what == "status" then
		return if run then `filming {run.shot}: {run.done} of {run.of} takes done, failed: {table.concat(run.failed, ", ")}` else "not filming"
	elseif what == "stop" then
		if run then
			run.stopped = true
		end
		return "stopping after this take"
	elseif what == "calibrate" then
		show(kit.session().player, { op = "calibrate", seconds = 20 })
		task.wait(0.5)
		say("calibrate")
		return "the screen shows the calibration color for 20 seconds"
	end
	assert(not run, "already filming")
	local plan = if type(what) == "table" and what.shots then what else { shots = what or "first" }
	local ids = FilmShots.pick(plan.shots)
	local takes = math.clamp(plan.takes or 1, 1, 9)
	run = { stopped = false, shot = ids[1], done = 0, of = #ids * takes, failed = {} }
	table.clear(lastState)
	task.spawn(direct, kit, ids, takes, plan.from or 1)
	return `filming {table.concat(ids, " ")}, {takes} of each; ask "status"`
end

return Film
