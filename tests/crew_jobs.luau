-- Workers at the player's own things: the pad, loose parts, the bank and the machines, on the server.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local server, check, load = Arcade.server, Arcade.check, Arcade.load
local Rules = load("Rules")

local function made(kind: string, more: any?): any
	local record: any = { kind = kind, name = kind, level = 1, stars = 1, look = 1 }
	for key, value in more or {} do
		record[key] = value
	end
	return record
end

local game = Arcade.start()
game.enter()
local player, goTo, coins, rejoin = game.player, game.goTo, game.coins, game.rejoin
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

-- the player's pad ----------------------------------------------------------------
local function someToy(tier: number): string
	return Mock.require(server:FindFirstChild("ToyList")).byTier[tier][1].id
end
do
	crew({ made("knight", { job = "pad", level = 10 }), made("magnet", { job = "collect" }) }, function(data)
		data.stash = { { id = someToy(1), mult = 1, removed = 0 } }
		data.toolLevels.hammer = 15
	end)
	check(within(20, function()
		return session().pad ~= nil
	end), "the toy comes to the pad")
	local fuller = session().frenzy.meter
	check(within(120, function()
		return session().pad == nil and #session().data.stash == 0
	end), "a worker smashes the player's toy to the end")
	check(session().frenzy.meter <= fuller + 1e-6, "without filling the smash meter")
	check(within(120, function()
		return coins() > 0
	end), "another picks the parts up and sells them")
	check(within(120, function()
		for _, bot in bots() do
			if (bot:GetAttribute("SaleSeq") or 0) > 0 and bot:GetAttribute("Sold") > 0 then
				return true
			end
		end
		return false
	end), "the one that sold says so, with the coins")
	local loose = Mock.require(server:FindFirstChild("Loose"))
	check(within(60, function()
		return loose.count(player) == 0
	end), "the Core too, when nobody comes for it")
end

-- the machines --------------------------------------------------------------------------
do
	crew({ made("stocker", { job = "claw" }), made("dj", { job = "drop" }), made("pirate", { job = "cannon" }), made("intern", { job = "claw" }) }, function(data)
		data.tier, data.cannonTier, data.cannonStage = 7, 5, 1
		data.tickets, data.capsules, data.fuses = 2, 1, 1
	end)
	game.toServer:FireServer("cannonReady") -- the client says so when it has loaded
	local results = 0
	local event = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient")
	event.OnClientEvent:Connect(function(kind)
		if kind == "result" then
			results += 1
		end
	end)
	check(within(150, function()
		local data = session().data
		return data.tickets == 0 and data.capsules == 0 and data.fuses == 0
	end), "workers use the player's tickets, capsules and fuses")
	local data = session().data
	local have = #data.stash + (if session().pad then 1 else 0)
	check(have == 4, "and win a toy with each: " .. have)
	check(results == 0, "without opening the reveal on the player's screen")
	local told = 0
	for _, bot in bots() do
		if (bot:GetAttribute("PrizeSeq") or 0) > 0 then
			told += 1
			check(bot:GetAttribute("PrizeToy") ~= nil, "the toy it won is published, for its picture")
		end
	end
	check(told > 0, "and says who won")
	check(data.grabs == 2 and data.drops == 1 and data.cannons == 1, "every go counts")
	Mock.step(1)
	check(within(30, function()
		return string.find(bots().t1:GetAttribute("Status"), "Out of claw tickets") or bots().t1:GetAttribute("Act") == "fight"
	end), "with nothing left to play they go back to their zones")
	-- a full line is not overfilled
	crew({ made("stocker", { job = "claw" }) }, function(saved)
		saved.tickets = 3
		for _ = 1, Rules.StashMax + 1 do
			table.insert(saved.stash, { id = someToy(1), mult = 1, removed = 0 })
		end
	end)
	Mock.step(40)
	check(session().data.tickets >= 2 and #session().data.stash <= Rules.StashMax, "no go is wasted on a full line")
end

Arcade.done("crew_jobs")
