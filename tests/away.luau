-- lune run tests/away   (from the game folder)
-- What workers earn while the player is away: the sum, against a real crew; that it is paid once; and
-- the WELCOME BACK window.
local Arcade = require("./arcade")
local Mock = require("./mock")

local server, client, check, load = Arcade.server, Arcade.client, Arcade.check, Arcade.load
local Config, Economy, Rules, WorkerPay = load("Config"), load("Economy"), load("Rules"), load("WorkerPay")
local K = Config.Workers

-- the test engine's own os.time
local function clock(): number
	return 1800000000 + math.floor(Mock.now)
end

local function made(kind: string, more: any?): any
	local record: any = { kind = kind, name = kind, level = 1, stars = 1, look = 1, job = "smash" }
	for key, value in more or {} do
		record[key] = value
	end
	return record
end

-- the sum ----------------------------------------------------------------------------------
do
	local data = Rules.newData()
	data.tools.bat = true
	data.workers = { a = made("basher"), b = made("ninja", { level = 6, weapon = "bat" }), c = made("chef") }
	data.crew = { "a", "b" }
	local shares, total = WorkerPay.away(data, 3600, 100, 1)
	check(#shares == 2 and total == shares[1].coins + shares[2].coins and shares[1].coins > 0, "the ones at work earn, the bench does not")
	check(shares[2].coins > shares[1].coins, "a better worker makes more")
	local _, long = WorkerPay.away(data, 7200, 100, 1)
	local _, night = WorkerPay.away(data, 36000, 100, 1)
	check(math.abs(long / total - 2) < 0.01, "twice as long pays twice as much")
	check(K.Away.Most == 7200 and night == long, "up to two hours, and a night pays no more")
	local _, rich = WorkerPay.away(data, 3600, 100, 2)
	check(math.abs(rich / total - 2) < 0.01, "the sale bonus counts")
	for _, seconds in { K.Away.Least - 1, 0, -500 } do
		check(select(2, WorkerPay.away(data, seconds, 100, 1)) == 0, "a moment away, or a clock that ran back, pays nothing")
	end
	data.crew = {}
	check(select(2, WorkerPay.away(data, 3600, 100, 1)) == 0, "nobody at work, nothing made")
	data.lastSeen = 12345.7
	check(Rules.sanitize(data, Economy).lastSeen == 12345, "the time is saved")
	check(Rules.sanitize({ lastSeen = "yesterday" }, Economy).lastSeen == 0, "a broken time is no time")
end

-- a real crew, and coming back ------------------------------------------------------------------
local game = Arcade.start()
game.enter()
local player, rejoin = game.player, game.rejoin
local Sessions = Mock.require(server:FindFirstChild("Sessions"))
local Away = Mock.require(server:FindFirstChild("Away"))
local function session(): any
	return Sessions.all[player]
end
local function crew(seconds: number?)
	rejoin(function(data)
		data.tier, data.coins, data.run, data.earned, data.sold = 3, 0, 0, 0, true
		data.toolLevels = { hammer = 6 }
		data.tools = { bat = true }
		data.pad, data.stash, data.bagVoxels, data.bagValue = nil, {}, 0, 0
		data.workers = { t1 = made("basher"), t2 = made("ninja", { weapon = "bat" }), t3 = made("popcorn"), t4 = made("mechanic") }
		data.crew = { "t1", "t2", "t3", "t4" }
		data.lastSeen = if seconds then clock() - seconds else 0
	end)
end

local heard: any = {}
local real = Sessions.send
Sessions.send = function(to, kind, payload)
	if kind == "away" then
		table.insert(heard, payload)
	end
	return real(to, kind, payload)
end

crew(nil)
Mock.step(K.Away.Wait + 1)
check(#heard == 0 and session().data.lastSeen >= clock() - 5, "a first visit is not a return, and starts the clock")
do
	-- what this crew makes while its player stands there, against the sum
	local gold = K.Gold
	K.Gold = 0
	local data = session().data
	local before = data.coins
	-- Toys are random and paid whole, so one minute swings from 0.8 to 1.9 times the sum, and over many the
	-- crew makes about 1.2 times it (measured over 48). Two minutes and these bounds do not fail by chance.
	for _ = 1, 8 * 60 do
		Mock.step(0.25)
	end
	local seen = (data.coins - before) / 2
	local sum = 0
	for _, uid in data.crew do
		sum += WorkerPay.minute(data, data.workers[uid], Away.power(3), 1 + Mock.require(server:FindFirstChild("Sales")).saleBonus(session()))
	end
	print(string.format("  a crew makes %.0f a minute, the sum says %.0f", seen, sum))
	check(seen / sum > 0.8 and seen / sum < 1.6, `away pays about what the same crew makes while you play: {seen / sum}`)
	K.Gold = gold
end

crew(8 * 3600)
Mock.step(K.Away.Wait + 1)
check(#heard == 1 and #heard[1].workers == 4 and heard[1].coins > 0, "a return is paid, and says who made what")
check(math.abs(heard[1].seconds - 8 * 3600) < 30, "for the time that passed, not " .. heard[1].seconds)
local data = session().data
check(heard[1].card and session().owed and data.coins < heard[1].coins, "the card holds the coins back")
do
	local held, since = data.coins, data.lastSeen
	Mock.step(5)
	check(data.lastSeen == since, "and the clock with them")
	Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("welcomeDone")
	Mock.step(0.5)
	check(session().owed == nil and data.coins >= held + heard[1].coins and data.lastSeen > since, "COLLECT pays them")
end
check(data.coins >= heard[1].coins, "the coins are there")
check(data.run <= data.coins - heard[1].coins and data.earned <= data.coins - heard[1].coins, "but count toward no rebirth and no deal")
print(string.format("  8 hours at Rare: %d coins", heard[1].coins))
rejoin()
Mock.step(K.Away.Wait + 1)
check(#heard == 1, "and nothing is paid twice")

-- leaving before the pay arrived loses nothing
do
	local wait = K.Away.Wait
	local join = Mock.require(server:FindFirstChild("Checkout"))
	local ask = join.join
	join.join = function() end -- Roblox has not answered yet
	crew(8 * 3600)
	check(#heard == 1 and session().awayIn, "it waits for the passes")
	local since = session().data.lastSeen
	rejoin()
	check(session().data.lastSeen == since, "and the clock with it")
	Mock.step(wait + 1)
	check(#heard == 2 and heard[2].coins > 0, "but not for ever")
	join.join = ask
end

-- who gets the card, and what it calls new ------------------------------------------------------
do
	local Welcome = load("Welcome")
	local releases: any = {
		{ version = "0.3.2", major = 3, name = "Third", icon = "update_3", changes = { { "0.3.2", "c" }, { "0.3.1", "b" }, { "0.3.0", "a" } } },
		{ version = "0.2.0", major = 2, name = "Second", icon = "update_2", changes = { { "0.2.0", "z" } } },
	}
	check(#Welcome.news("0.3.2", releases) == 0 and not Welcome.unseen("0.3.2", releases), "nothing new, nothing shown")
	check(Welcome.news("0.3.1", releases)[1].text == "c" and #Welcome.news("0.3.0", releases) == 2, "small changes one by one")
	check(Welcome.news("0.1.4", releases)[1].text == "Third" and #Welcome.news("0.1.4", releases) == 2, "big updates by name")
	check(#Welcome.news("", releases) == 1, "an old save is shown the newest alone")
	check(not Welcome.due(86400, 100, "", false, 600), "someone who never played is not welcomed back")
	check(Welcome.due(Welcome.After, 0, Welcome.Version, true, 600), "hours away bring the card")
	check(not Welcome.due(1200, 0, Welcome.Version, true, 600) and Welcome.due(1200, 5, Welcome.Version, true, 600), "a shorter break only with coins or news")
	check(Welcome.due(1200, 0, "", true, 600) and not Welcome.due(60, 5, "", true, 600), "and never for a moment")
end

-- the window ----------------------------------------------------------------------------------------
do
	local AwayWindow = Mock.require(client:FindFirstChild("AwayWindow"))
	check(AwayWindow.span(60) == "1 minute" and AwayWindow.span(8 * 3600 + 120) == "8 hours 2 minutes" and AwayWindow.span(86400 * 2 + 3700) == "2 days 1 hour",
		"it says how long in words")
	-- a whole state for the card, with the crew it was paid for
	local shown = table.clone(Mock.state)
	shown.workers = data.workers
	for _, compact in { false, true } do
		local closed, collected = 0, nil
		local collect = AwayWindow.onCollect
		AwayWindow.onCollect = function(report)
			collected = report
		end
		AwayWindow.set(heard[1])
		local root = Mock.Instance.new("Frame")
		local panel = AwayWindow.panel(root, compact, { close = function()
			closed += 1
		end })
		panel.draw(shown)
		panel.draw(shown)
		local cards = 0
		for _, d in root:GetDescendants() do
			cards += if d.Name == "Card" then 1 else 0
		end
		check(cards == 4, "a card for each worker, drawn once")
		Mock.step(2)
		root:FindFirstChild("Collect", true).Activated:Fire()
		check(closed == 1 and collected == heard[1], "COLLECT shuts it and throws the coins")
		AwayWindow.onCollect = collect
	end
end
Arcade.done("away")
