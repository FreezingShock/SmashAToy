-- lune run tests/tickets            (from the game folder)
-- Claw tickets and Cores: the numbers, the saved fields, and a toy from claw to counter.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
local Rules = Mock.require(Arcade.shared:FindFirstChild("Rules"))

-- the numbers Nate asked for
local T = Economy.Tickets
check(T.start == 3 and T.every == 180 and T.premium == 60, "start with 3, one every 3 minutes, 1 with Premium")
for i = 2, #T.chance do
	check(T.chance[i] > T.chance[i - 1], "a rarer Core is likelier to drop a ticket")
end

-- saves
local fresh = Rules.newData()
check(fresh.tickets == 3 and next(fresh.bagCores) == nil, "a new save starts with 3")
check(Rules.load({ version = Rules.VERSION, coins = 5 }, Economy).tickets == 3, "an older save gets 3 too")
check(Rules.load({ version = Rules.VERSION, tickets = 0 }, Economy).tickets == 0, "spent tickets stay spent")
check(Rules.load({ version = Rules.VERSION, tickets = 1e9 }, Economy).tickets == T.max, "and there is a top")

-- the timer
local data = Rules.newData()
check(Rules.tickTickets(data, Economy, 179, false) == 0, "not yet")
check(Rules.tickTickets(data, Economy, 1, false) == 1 and data.tickets == 4, "one at 3 minutes")
check(Rules.tickTickets(data, Economy, 59, true) == 0 and Rules.tickTickets(data, Economy, 1, true) == 1, "one a minute on Premium")
Rules.tickTickets(data, Economy, 170, false)
check(Rules.tickTickets(data, Economy, 0.1, true) == 1, "joining Premium never pays the wait out twice")

-- a ticket pays the newest rarity only
data.tier, data.tickets, data.coins = 3, 1, 1000
local fee, ticket = Rules.playFee(data, Economy, 3)
check(fee == 0 and ticket, "the newest machine takes a ticket")
fee, ticket = Rules.playFee(data, Economy, 2)
check(fee == Economy.ToyTiers[2].playCost and not ticket, "an older one takes coins")

-- Cores
data = Rules.newData()
check(Rules.rollTicket(data, Economy, 1, 0) and not Rules.rollTicket(data, Economy, 1, 0.99), "a Core drops one by chance")
Rules.addCore(data, "Rare")
Rules.addCore(data, "Rare")
check(data.bagCores.Rare == 2, "the bag counts Cores by rarity")
data.bagValue, data.bagVoxels = 100, 10
Rules.sell(data, Economy)
check(next(data.bagCores) == nil, "selling empties them")
local plain, core = Rules.toyValues(Economy, 1, 1, 100, 1)
check(math.abs(plain * 99 - 96) < 1e-6 and math.abs(core - 60) < 1e-6, "a Core is worth 2.5 times its old share")

-- in the game ------------------------------------------------------------------------------
Arcade.tickets = true
T.chance = { 1, 1, 1, 1, 1, 1, 1 } -- every Core drops one
local game = Arcade.start()
game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(0.4)
local Tickets = Mock.require(Arcade.client:FindFirstChild("Tickets"))
Mock.step(0.3)
check(Tickets.shown() == 3, "the counter shows the 3 to start with")
local PlayStand = Mock.require(Arcade.client:FindFirstChild("PlayStand"))
check(PlayStand.shown("tickets") == 3, "and three lie on the stand beside the claw")

game.smashAll()
game.collectAll()
Mock.step(2)
check(game.last.ticket, "the Core dropped a ticket")
check(game.last.state.tickets == 4 and Tickets.shown() == 4, "and it reached the counter")
check(game.last.state.bagCores.Common == 1 or next(game.last.state.bagCores) == nil, "the Core is counted until it is sold")

local coins = game.last.state.coins
local played = game.play(1, false)
check(played.aim.fee == 0, "the play cost no coins")
check(played.aim.ticket == true, "the screen is told a ticket paid, for the one that flies into the slot")
check(game.last.state.tickets == 3 and game.last.state.coins >= coins, "it cost a ticket")

Mock.step(3)
check(PlayStand.shown("tickets") == 3, "the stack is one shorter")
check(PlayStand.inFlight() == 0 and Mock.workspace:FindFirstChild("Ticket") == nil and Mock.workspace:FindFirstChild("TicketLights") == nil,
	"the ticket and the lights are cleared away")
PlayStand.setState({ tickets = 500 })
check(PlayStand.shown("tickets") == 30, "a big pile stops at 30")
PlayStand.setState({ tickets = 0 })
local stand = game.plot:FindFirstChild("TicketStand")
check(PlayStand.shown("tickets") == 0 and stand:FindFirstChild("Ticket") == nil and stand:FindFirstChild("Stub") == nil, "none leaves a bare stand")
PlayStand.feed("tickets")
check(PlayStand.inFlight() == 1, "the last ticket still flies")
Mock.step(3)
check(PlayStand.inFlight() == 0, "and arrives")

-- the slot it goes into is where every claw machine has one
local Claws = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("ClawMachines"))
for _, rarity in Mock.require(Arcade.shared:FindFirstChild("Rarity")).Order do
	local found = false
	for _, piece in Claws.parts(rarity, 1) do
		local at = (if piece.name == "CoinSlot" then piece.at or piece.pos else nil) :: any
		found = found or at and math.abs(at[1] - 4.3) < 0.1 and math.abs(at[2] - 4.1) < 0.3 and math.abs(at[3] - 5.2) < 0.1
	end
	check(found, `the {rarity} machine has a slot where the ticket goes`)
end

Arcade.done("claw ticket")
