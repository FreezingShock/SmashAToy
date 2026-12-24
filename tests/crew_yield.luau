-- A worker at a toy machine gets out of the way when the player sits down at one, on the server.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local server, check = Arcade.server, Arcade.check

local function made(kind: string, more: any?): any
	local record: any = { kind = kind, name = kind, level = 1, stars = 1, look = 1 }
	for key, value in more or {} do
		record[key] = value
	end
	return record
end

local game = Arcade.start()
game.enter()
local player, goTo, rejoin = game.player, game.goTo, game.rejoin
local stateRoot = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState")

local function bots(): { [string]: any }
	local out = {}
	for _, room in stateRoot:GetChildren() do
		for _, bot in room:GetChildren() do
			out[bot.Name] = bot
		end
	end
	return out
end

-- steps until `ready` says so; returns whether it did
local function within(seconds: number, ready: () -> any): boolean
	for _ = 1, seconds * 4 do
		if ready() then
			return true
		end
		Mock.step(0.25)
	end
	return false
end

local function session(): any
	return Mock.require(server:FindFirstChild("Sessions")).all[player]
end

-- away from everything, doing nothing
local function idle()
	goTo(session().plot.padPosition + V.new(200, 0, 0))
end

local function crew(workers: { any }, more: ((any) -> ())?)
	rejoin(function(data)
		data.coins, data.tier, data.pad, data.stash, data.vault = 0, 3, nil, {}, {}
		data.workers, data.crew, data.starter = {}, {}, true
		data.tickets, data.capsules, data.fuses, data.bagVoxels, data.bagValue = 0, 0, 0, 0, 0
		for i, record in workers do
			data.workers["t" .. i] = record
			data.crew[i] = "t" .. i
		end
		if more then
			more(data)
		end
	end)
	idle()
end

-- the player sits down at a machine: whoever plays there stops at once, walks off, and no ticket is gone
for job, count in { claw = "tickets", drop = "capsules", cannon = "fuses" } do
	crew({ made("stocker", { job = job }) }, function(saved)
		saved.tier, saved.cannonTier, saved.cannonStage = 7, 5, 1
		saved.tickets, saved.capsules, saved.fuses = 0, 0, 0
		saved[count] = 2
	end)
	game.toServer:FireServer("cannonReady")
	check(within(40, function()
		return bots().t1:GetAttribute("Act") == "play"
	end), job .. ": the worker plays")
	Mock.step(3)
	local spot = bots().t1:GetAttribute("To")
	session().game = { stand = true }
	Mock.step(0.3)
	check(bots().t1:GetAttribute("Act") == "walk" and (bots().t1:GetAttribute("From") - spot).Magnitude < 0.5, job .. ": it leaves at once, from where it stood")
	Mock.step(20)
	check((bots().t1:GetAttribute("To") - spot).Magnitude > 6, `{job}: it stays away: {(bots().t1:GetAttribute("To") - spot).Magnitude}`)
	check(session().data[count] >= 2, `{job}: nothing was used up: {session().data[count]}`)
	local plays = session().data.grabs + session().data.drops + session().data.cannons
	session().game = nil
	check(within(60, function()
		return session().data.grabs + session().data.drops + session().data.cannons > plays
	end), job .. ": it comes back afterwards")
	-- on its way there: it turns round where it is
	session().game = { stand = true }
	Mock.step(15)
	session().game = nil
	if within(20, function()
		local bot = bots().t1
		-- a long enough leg: a few studs' one is over before the player could sit down
		return bot:GetAttribute("Act") == "walk" and bot:GetAttribute("Status") == "Off to win you a toy"
			and (bot:GetAttribute("To") - bot:GetAttribute("From")).Magnitude > 8
	end) then
		Mock.step(0.3)
		local state = bots().t1
		local from, to = state:GetAttribute("From"), state:GetAttribute("To")
		session().game = { stand = true }
		Mock.step(0.3)
		local now = state:GetAttribute("From")
		check((now - from).Magnitude <= (to - from).Magnitude + 0.1 and (now - to).Magnitude > 0.01, job .. ": it turns round on the way")
		session().game = nil
	else
		check(false, job .. ": it never sets off again")
	end
end

Arcade.done("crew_yield")
