-- lune run tests/keepers            (from the game folder)
-- Keepers: buying one, what a smash pays, the wait, stepping aside for a won toy, and what they never give.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
local Goals = Mock.require(Arcade.shared:FindFirstChild("Goals"))
local Keepers = Mock.require(Arcade.shared:FindFirstChild("Keepers"))
local Rules = Mock.require(Arcade.shared:FindFirstChild("Rules"))
local VoxelGrid = Mock.require(Arcade.shared:FindFirstChild("VoxelGrid"))
local K = Economy.Keepers

-- the list, the models and the prices agree
local count, last = 0, 0
for _, module in Arcade.shared:FindFirstChild("KeeperToys"):GetChildren() do
	count += 1
	local toy = Mock.require(module)
	local grid = VoxelGrid.new(toy)
	check(Keepers.get(toy.id) and Keepers.get(toy.id).name == toy.name, `{toy.id} is in the list under its name`)
	check(grid.coreTotal > 0 and #grid:floating() == 0, `{toy.id} has a Core and stands in one piece`)
	check(Arcade.shared:FindFirstChild("Toys"):FindFirstChild(toy.id) == nil, `no machine can hold {toy.id}`)
end
check(count == #Keepers.List, "every Keeper has a model")
for _, keeper in Keepers.List do
	check(K.cost[keeper.id] > last, `{keeper.id} costs more than the one before it`)
	last = K.cost[keeper.id]
end

-- what one pays: a quarter of a plain toy without the Core's bonus
for tier = 1, #Economy.ToyTiers do
	local perVoxel, core = Keepers.values(Economy, tier, 1000, 20)
	check(math.abs(perVoxel * 980 + core - Economy.ToyTiers[tier].value * K.share) < 1e-6, `tier {tier} pays its share`)
end

-- the saved fields
local data = Rules.newData()
check(next(data.keepers) == nil and data.keeperOut == "" and data.keeperClock == 0, "a new save has none")
local old = Rules.load({ version = Rules.VERSION, coins = 5 }, Economy)
check(old.keeperOut == "" and next(old.keepers) == nil, "an older save loads without any")
local kept = Rules.load({ version = Rules.VERSION, keepers = { pinata_pal = true, odd = 3 }, keeperOut = "pinata_pal", keeperClock = 12 }, Economy)
check(kept.keepers.pinata_pal and kept.keepers.odd == nil and kept.keeperOut == "pinata_pal" and kept.keeperClock == 12, "and they are kept")

-- buying and changing
data.coins = K.cost.pinata_pal - 1
check(not Keepers.buy(data, Economy, "pinata_pal"), "short of coins")
data.coins += K.cost.bop_bear + 1
check(Keepers.buy(data, Economy, "pinata_pal") and Keepers.buy(data, Economy, "bop_bear") and data.coins == 0, "two bought")
check(not Keepers.buy(data, Economy, "pinata_pal") and not Keepers.buy(data, Economy, "biscuit_bot"), "never twice, and never a normal toy")
check(not Keepers.put(data, Economy, "gumball_golem", false, 100), "only one that is owned stands out")
check(Keepers.put(data, Economy, "pinata_pal", false, 100) and Keepers.left(data, Economy, 100) == 0, "a whole one is there at once")
check(Keepers.put(data, Economy, "bop_bear", true, 100) and Keepers.left(data, Economy, 100) == K.rebuild, "swapping a half-smashed one does not skip the wait")
data.keeperClock = 1e12
check(Keepers.left(data, Economy, 100) == K.rebuild, "a broken clock costs one wait at most")
data.tier, data.rebirths = 7, 0
Rules.rebirth(data, Economy, function() return 1 end)
check(data.keepers.pinata_pal and data.keepers.bop_bear and data.keeperOut == "bop_bear", "a rebirth leaves them")

-- in the game ------------------------------------------------------------------------------
local game = Arcade.start()
local server = Arcade.server
local session
for _, one in Mock.require(server:FindFirstChild("Sessions")).all do
	session = one
end
local ToyPad = Mock.require(server:FindFirstChild("ToyPad"))
game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(0.4)
if session.pad then
	ToyPad.clear(session) -- smashing the free toy by hand takes a minute; tests/start does that
end
Mock.step(1)
check(not session.pad, "the pad starts empty")

session.data.coins = K.cost.pinata_pal
session.data.tier = 3
local toServer = Mock.game:GetService("ReplicatedStorage").ToServer
toServer:FireServer("buyKeeper", "pinata_pal")
Mock.step(0.3)
check(session.data.keepers.pinata_pal and session.data.keeperOut == "pinata_pal" and session.data.coins < 1000, "bought, paid and put out")
Mock.step(3)
check(session.pad and session.padInfo.keeper and session.pad.toy.id == "pinata_pal", "it stands on the empty pad")
check(session.pad.toy.rarity == "Rare" and session.padInfo.tier == 3, "as tough as the newest rarity")
check(session.data.pad == nil, "and is not saved as a won toy")
check(game.last.state.toy.keeper == true, "the screen knows")
local KeeperShow = Mock.require(Arcade.client:FindFirstChild("KeeperShow"))
Mock.step(3)
check(KeeperShow.building() == 0, "its blocks are home")

local shelf = game.plot:FindFirstChild("KeeperShelf")
check(shelf:GetAttribute("Look") == "out,shop,shop,shop", "the shelf shows it is out")

-- the guide still sends the player to the claw
local rich = table.clone(game.last.state)
rich.coins = 1e6
local goal = Goals.now(rich)
check(goal.step ~= 2, "a Keeper does not take over the guide")
local broke = table.clone(game.last.state)
broke.coins, broke.loose, broke.bagValue = 0, 0, 0
broke.tiers = table.clone(broke.tiers)
broke.tiers[broke.tier] = table.clone(broke.tiers[broke.tier])
broke.tiers[broke.tier].playCost = 65
check(Goals.now(broke).step == 2, "unless they are short on coins")

-- a won toy comes first, and the Keeper comes back as it was
local view = session.pad
view:remove(view.grid:nearest(8, 20, 8, 400))
ToyPad.save(session)
local cut = session.keeperCut
check(cut >= 400, "what is off it is remembered")
table.insert(session.data.stash, { id = "biscuit_bot", mult = 1, removed = 0 })
Mock.step(0.4)
check(not (session.padInfo and session.padInfo.keeper), "it steps aside")
Mock.step(6)
check(session.pad and session.pad.toy.id == "biscuit_bot" and session.data.pad.id == "biscuit_bot", "the won toy stands there")
ToyPad.clear(session)
Mock.step(4)
check(session.pad and session.padInfo.keeper and session.pad.grid.total - session.pad.grid.count >= cut, "and it is back, no more whole than before")

-- smashed: a quarter of the coins, and nothing else
local d = session.data
local before = { capsules = d.capsules, dropSmashed = d.dropSmashed, fuses = d.fuses, tickets = d.tickets, workerTickets = d.workerTickets, meter = session.frenzy.meter }
ToyPad.finish(session)
Mock.step(1)
check(session.pad == nil, "smashed")
check(d.capsules == before.capsules and d.dropSmashed == before.dropSmashed and d.fuses == before.fuses and d.workerTickets == before.workerTickets
	and d.tickets == before.tickets and d.won.pinata_pal == nil and next(d.bagCores) == nil, "no tickets, no Core, not in the book")
check(Keepers.left(d, Economy, os.time()) > K.rebuild - 10, "the wait starts")
Mock.step(5)
check(session.pad == nil, "nothing until it is over")
local head, plate = Mock.Instance.new("Part"), Mock.Instance.new("BillboardGui")
head.Name, plate.Name, plate.MaxDistance = "Head", "PlayerPlate", 100
plate.Parent, head.Parent = head, game.player.Character
head.CFrame = require("@lune/roblox").CFrame.new(session.plot.padPosition + require("@lune/roblox").Vector3.new(3, 4, 0))
Mock.step(0.6)
local wait = Mock.workspace:FindFirstChild("KeeperSign")
check(wait and wait.Wait.Enabled, "the seconds stand over the pad")
check(plate.MaxDistance < 1, "your own name does not stand in front of them")
d.keeperClock = 0
Mock.step(5)
check(session.pad and session.padInfo.keeper and session.pad.grid.count == session.pad.grid.total, "then it is whole again")
check(not wait.Wait.Enabled and plate.MaxDistance > 10, "and your name is back")

-- put away
toServer:FireServer("putKeeper", "")
Mock.step(0.3)
check(session.pad == nil and d.keeperOut == "" and d.keepers.pinata_pal, "put away, and still theirs")
Mock.step(4)
check(session.pad == nil, "it stays away")
toServer:FireServer("putKeeper", "jester_box")
Mock.step(0.3)
check(d.keeperOut == "", "one that was not bought cannot be put out")

Arcade.done("Keeper")
