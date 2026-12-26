-- The Supply Counter: prices, the shelf, how many one can hold, restricted players and saving.
local Arcade = require("./arcade")

local check, load = Arcade.check, Arcade.load
local Economy, Rules, Supplies, Pool, WorkerRoll = load("Economy"), load("Rules"), load("Supplies"), load("Pool"), load("WorkerRoll")
local S = Economy.Supplies

local function player(tier: number?): any
	local data = Rules.newData(Economy)
	data.built = nil -- a finished Arcade
	data.tier = tier or 1
	data.cannonTier, data.cannonStage = 0, 0
	data.tickets, data.capsules, data.workerTickets = 0, 0, 0
	data.coins = 1e12
	return data
end

-- prices
for tier = 1, 7 do
	local data = player(tier)
	check(Supplies.price(data, "ticket") == S.plays * Pool.price(Economy, tier, data.clawStage), "a claw ticket costs a few plays")
	local farewell = 0
	for rarity, chance in WorkerRoll.odds() do
		farewell += chance * Economy.Workers.farewell[rarity]
	end
	check(Supplies.price(data, "worker") > 2 * farewell, `letting a bought worker go never pays it back (rarity {tier})`)
end

-- a capsule follows Toy Drop's upgrades and nothing else
do
	local Drop = load("Drop")
	local data = player(7)
	data.dropTier, data.dropStage = 1, 1
	local last = 0
	repeat
		local price = Supplies.price(data, "capsule")
		check(price == S.plays * Pool.price(Economy, data.dropTier, data.dropStage), "three plays at Toy Drop's level")
		check(price > last, "dearer with every Toy Drop upgrade")
		last = price
		local path = Drop.upgradePath(data, Economy)
	until #path == 0 or Drop.upgradeTo(data, Economy, path[1].index) == nil
	check(data.dropTier == 7 and data.dropStage == 3, "walked every step of Toy Drop")
	local claw = player(3)
	claw.dropTier, claw.dropStage = 1, 1
	local before = Supplies.price(claw, "capsule")
	claw.tier, claw.clawStage = 7, 3
	check(Supplies.price(claw, "capsule") == before, "the claw machine's upgrades leave it alone")
end

-- the shelf
do
	local data, now = player(3), 6000
	local price = Supplies.price(data, "ticket")
	for i = 1, S.ticket.stock do
		local why, paid = Supplies.buy(data, "ticket", now, false)
		check(why == nil and paid == price, "buys one")
	end
	check(data.tickets == S.ticket.stock and data.coins == 1e12 - price * S.ticket.stock, "paid and counted")
	check(Supplies.buy(data, "ticket", now, false) == "soldOut", "then the shelf is empty")
	check(Supplies.buy(data, "ticket", now + S.every, false) == nil, "until it fills again")
	data.tickets = S.ticket.hold
	check(Supplies.buy(data, "ticket", now + 2 * S.every, false) == "full", "nobody hoards past the hold")
	check(Supplies.buy(data, "fuse", now, false) == "closed", "no fuses without a Toy Cannon")
	check(Supplies.buy(data, "nonsense", now, false) == "closed", "nothing else is sold")
	check(Supplies.buy(data, "worker", now, false) == nil and data.workerTickets == 1, "a worker ticket")
	data.built = { claw = true }
	check(Supplies.buy(data, "capsule", now, false) == "closed", "no capsules before Toy Drop is built")
end

-- bought coins: anyone may use them, but not a player Roblox restricts
do
	local data = player(1)
	local price = Supplies.price(data, "ticket")
	data.coins, data.paidCoins = price * 2, price + 1
	check(Supplies.buy(data, "ticket", 0, true) == "coins", "restricted: bought coins do not count")
	check(data.tickets == 0 and data.coins == price * 2, "and nothing is taken")
	check(Supplies.buy(data, "ticket", 0, false) == nil, "anyone else may use them")
	check(data.paidCoins == price and data.coins == price, "earned coins are spent first")
	data.coins, data.paidCoins = price * 2, price
	check(Supplies.buy(data, "ticket", 0, true) == nil and data.paidCoins == price and data.coins == price, "restricted: earned coins work")
end

-- it survives a save
do
	local data = player(2)
	Supplies.buy(data, "ticket", 1200, false)
	local back = Rules.sanitize(data, Economy)
	check(back.supplyWindow == data.supplyWindow and back.supplyBought.ticket == 1, "the shelf is saved, so rejoining fills nothing")
end

-- through the server: the message buys one, and the shelf is in the state the screen gets
do
	local Mock = require("./mock")
	local game = Arcade.start()
	local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
	local session = Sessions.all[game.player]
	session.data.coins = 1e12
	session.data.tickets = 0
	session.restricted = false
	game.toServer:FireServer("buySupply", "ticket")
	Mock.step(0.5)
	Arcade.check(session.data.tickets == 1 and session.data.coins < 1e12, "the server sells a claw ticket")
	game.toServer:FireServer("buySupply", { "ticket" })
	Mock.step(0.5)
	Arcade.check(session.data.tickets == 1, "and nothing for a made-up message")
end
Arcade.done("supplies")
