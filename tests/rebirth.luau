-- Rebirth: what a reset takes and keeps, the saves around it, the tree, and that every upgrade does something.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check
-- the copies the game reads: the reset and the prices have to agree
local function load(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end

local Rules, Economy, Prestige = load("Rules"), load("Economy"), load("Prestige")
local GOAL = Prestige.goal(0)

-- the tree -------------------------------------------------------------------
do
	local perks, places = {}, {}
	for i, node in Prestige.Tree do
		check(not perks[node.perk], `{node.id} does something no other upgrade does`)
		perks[node.perk] = true
		check(not places[`{node.x} {node.y}`], `{node.id} has its own place`)
		places[`{node.x} {node.y}`] = true
		check(Prestige.Arms[node.arm] and node.cost > 0, `{node.id} has a color and a price`)
		for _, id in node.from do
			local before = Prestige.get(id)
			check(before and table.find(Prestige.Tree, before) < i, `{node.id} grows from an earlier upgrade`)
		end
	end
	-- a perk nobody reads would be sold and do nothing
	local code = {}
	for _, folder in { "src/server", "src/server/Features", "src/shared" } do
		for _, name in fs.readDir(`{Arcade.root}/{folder}`) do
			if string.find(name, "%.luau$") then
				table.insert(code, fs.readFile(`{Arcade.root}/{folder}/{name}`))
			end
		end
	end
	local all = table.concat(code, "\n")
	local lifts = string.match(all, "local LIFTS = (%b{})") :: string
	for perk in perks do
		check(string.find(all, `, "{perk}")`, 1, true) or string.find(lifts, `"{perk}"`, 1, true), `the game reads the perk "{perk}"`)
	end

	local data = Rules.newData()
	data.stars = 3
	check(not Prestige.buy(data, "supernova"), "an upgrade waits for the one before it")
	check(not Prestige.buy(data, "nonsense") and not Prestige.buy(data, 5) and not Prestige.buy(data, nil), "and has to exist")
	check(Prestige.buy(data, "big_bang") and Prestige.buy(data, "lucky_star") and data.stars == 0, "Stars buy the first two")
	check(not Prestige.buy(data, "big_bang") and data.stars == 0, "nothing is bought twice")
	check(not Prestige.buy(data, "meteor_arm"), "or without enough Stars")
	data.stars = 1000
	for _, node in Prestige.Tree do
		Prestige.buy(data, node.id)
	end
	for _, node in Prestige.Tree do
		check(Prestige.owns(data, node.id), `{node.id} can be reached`)
	end
	local last = 0
	for n = 0, 30 do
		check(Prestige.goal(n) >= last, "a later rebirth never asks for less")
		last = Prestige.goal(n)
	end
	check(Prestige.reward(0, GOAL) == 3 and Prestige.reward(0, GOAL * 50) == 4, "staying longer pays more, up to a limit")
end

-- the reset ------------------------------------------------------------------
local TIER = { duck = 1, frog = 2, dragon = 7, beyond = 9 }
local function tierOf(id)
	return TIER[id]
end
local function toy(id)
	return { id = id, mult = 2, removed = 3, trait = "golden" }
end
local function rich()
	local data = Rules.newData()
	data.tier, data.clawStage, data.run, data.earned = 7, 3, GOAL, GOAL * 2
	data.coins, data.bagValue, data.bagVoxels, data.bag = 5000, 10, 10, 2
	data.bagCores.Divine = 1
	data.upgrades.bag, data.upgrades.claw = 4, 3
	Rules.addTool(data, "bat")
	data.toolLevels.bat, data.toolLevels.hammer = 9, 8
	data.workers.w1 = { kind = "stocker", name = "Kit", level = 4, stars = 3, look = 1, weapon = "bat", job = "claw" }
	data.crew = { "w1" }
	data.won.duck, data.seen.x, data.claimed.y = 6, true, true
	data.tickets = 7
	data.dropTier, data.dropStage, data.capsules = 7, 2, 9
	data.cannonTier, data.cannonStage, data.fuses = 7, 3, 8
	data.boosts.double = 100
	data.pad = toy("dragon")
	data.stash = { toy("duck"), toy("frog"), toy("from_the_future") }
	return data
end
do
	local data = rich()
	data.tier = 6
	check(Rules.rebirth(data, Economy, tierOf) == nil and data.coins == 5000 and data.rebirths == 0, "no rebirth without the last machine")
	data.tier, data.run = 7, GOAL - 1
	check(Rules.rebirth(data, Economy, tierOf) == nil and data.coins == 5000 and data.tier == 7, "or before the goal")

	data = rich()
	check(Rules.rebirth(data, Economy, tierOf) == 3, "it pays Stars")
	check(data.stars == 3 and data.rebirths == 1 and data.run == 0, "and counts")
	check(data.coins == Economy.Start.coins and data.bagValue == 0 and data.bagVoxels == 0 and next(data.bagCores) == nil, "coins and the bag go")
	check(data.tier == 1 and data.clawStage == 1, "the machine goes")
	check(data.dropTier == 1 and data.dropStage == 1 and data.cannonTier == 0 and data.cannonStage == 0, "so do the other two, or they would be better than the claw")
	check(data.capsules == 9 and data.fuses == 8, "their capsules and fuses stay")
	check(data.upgrades.bag == 0 and data.upgrades.claw == 0 and data.bag == 0, "gear goes")
	check(data.upgrades.magnet == Rules.newData().upgrades.magnet, "back to what a new player has")
	check(not data.tools.bat and Rules.toolLevel(data, "hammer") == (Economy.Start.weapons.hammer or 0), "weapons go")
	check(data.workers.w1.level == 1 and data.workers.w1.stars == 3 and data.crew[1] == "w1", "workers stay, at level 1")
	check(data.workers.w1.weapon == nil and data.workers.w1.job == "claw", "without the weapon that is gone")
	check(data.won.duck == 6 and data.seen.x and data.claimed.y and data.tickets == 7 and data.boosts.double == 100, "the book, tickets and boosts stay")
	check(data.earned == GOAL * 2, "and so does what was ever earned")
	check(#data.stash == 1 and data.stash[1].id == "duck" and data.pad == nil, "a toy of the first machine stays in line")
	check(#data.vault == 3, "the rarer ones are put away, and one this build does not know")
	check(Rules.rebirth(data, Economy, tierOf) == nil, "it cannot be done twice in a row")

	-- through the save and back
	data = Rules.load(data, Economy)
	check(data.stars == 3 and data.rebirths == 1 and data.run == 0 and #data.vault == 3 and data.vault[1].trait == "golden", "the save keeps all of it")
	check(Rules.openVault(data, tierOf) == 0, "the vault waits for the machine")
	data.tier = 2
	check(Rules.openVault(data, tierOf) == 1 and data.stash[2].id == "frog" and data.stash[2].removed == 3, "and gives a toy back as it was")
	data.tier = 7
	for _ = #data.stash + 1, Rules.StashMax do
		table.insert(data.stash, toy("duck"))
	end
	check(Rules.openVault(data, tierOf) == 0 and #data.vault == 2, "never into a full line")
	table.remove(data.stash)
	check(Rules.openVault(data, tierOf) == 1 and #data.vault == 1 and data.vault[1].id == "from_the_future", "an unknown toy stays put away")

	-- a toy past Divine (tier 8 and up) comes back with the Divine machine, the last there is
	data.stash = {}
	data.vault = { toy("beyond") }
	data.tier = 6
	check(Rules.openVault(data, tierOf) == 0, "a toy past Divine waits for the Divine machine")
	data.tier = 7
	check(Rules.openVault(data, tierOf) == 1 and #data.vault == 0 and data.stash[1].id == "beyond", "and comes back with it")

	-- a full line and a toy on the pad: nothing is dropped
	data = rich()
	data.pad = toy("duck")
	data.stash = {}
	for _ = 1, Rules.StashMax do
		table.insert(data.stash, toy("duck"))
	end
	Rules.rebirth(data, Economy, tierOf)
	check(#data.stash + #data.vault == Rules.StashMax + 1, "no stored toy is ever lost")
end

-- what Robux paid for --------------------------------------------------------
do
	local data = rich()
	data.coins = 0
	Rules.give(data, { coins = 1000 })
	Rules.give(data, { tool = "saw" })
	Rules.give(data, { boost = "double", minutes = 5 })
	Rules.earn(data, 500)
	data.coins -= 600 -- spending takes the earned ones first
	Rules.rebirth(data, Economy, tierOf)
	check(data.coins == Economy.Start.coins + 900, "bought coins that were not spent stay")
	check(data.tools.saw and data.kept.saw, "a bought weapon stays")
	check(data.boosts.double >= 100 + 300, "and bought time")
	data = Rules.load(data, Economy)
	data.tier, data.run = 7, Prestige.goal(1)
	Rules.earn(data, 1)
	Rules.rebirth(data, Economy, tierOf)
	check(data.tools.saw and data.coins == Economy.Start.coins + 900, "through a save and the next rebirth too")

	data.coins = 50
	Rules.earn(data, 1e6)
	check(data.paidCoins <= 50, "coins earned later never count as bought")
	check(data.run == 1e6 and data.earned >= 1e6, "earned coins count for the run")
	local run = data.run
	Rules.give(data, { coins = 1e6 })
	check(data.run == run, "bought ones do not")
end

-- older saves ----------------------------------------------------------------
do
	local old = Rules.load({ version = Rules.VERSION, coins = 70, earned = 900, won = { sir_quackers = 1 } }, Economy)
	check(old.rebirths == 0 and old.stars == 0 and next(old.tree) == nil and #old.vault == 0, "a save from before starts with none")
	check(old.run == 900 and old.coins == 70, "and its first run is all it ever earned")
	local odd = Rules.load({ version = Rules.VERSION, stars = -5, run = "x", rebirths = 1.5, tree = { big_bang = true, comet_99 = true, wish = "yes" }, vault = "no", paidCoins = 9e9, coins = 3 }, Economy)
	check(odd.stars >= 0 and type(odd.run) == "number" and odd.rebirths % 1 == 0 and #odd.vault == 0, "nonsense is put right")
	check(odd.tree.big_bang and odd.tree.comet_99 and odd.paidCoins <= 3, "an upgrade this build does not know is kept")
end

-- the numbers that go through Rules --------------------------------------------
do
	local data = Rules.newData()
	local function with(id: string, read: () -> number): (number, number)
		data.tree = {}
		local before = read()
		data.tree = { [id] = true }
		return before, read()
	end
	local function ratio(id: string, times: number, read: () -> number, what: string)
		local before, after = with(id, read)
		check(math.abs(after / before - times) < 0.01, `{id}: {what} ({before} to {after})`)
	end
	local function stat(key)
		return function()
			return Rules.stat(data, Economy, key)
		end
	end
	ratio("pocket_space", 2, stat("bag"), "twice the bag")
	ratio("heavy_cores", 1.5, stat("core"), "dearer Cores")
	ratio("gravity_well", 1.6, stat("magnet"), "a longer reach")
	local before, after = with("long_burn", stat("frenzy"))
	check(after - before == 4, "long_burn: 4 seconds more")
	ratio("meteor_arm", 1.5, function()
		return Rules.shownDamage(Economy, data, load("Tools").List[1])
	end, "harder hits")
	ratio("ticket_comet", 0.5, function()
		return Rules.ticketEvery(Economy, false, data)
	end, "tickets twice as fast")
	data.tier, data.clawStage = 4, 1
	ratio("old_contracts", 0.85, function()
		return Rules.nextClawStep(data, Economy).cost
	end, "a cheaper machine")
	local path = Rules.clawPath(data, Economy)
	check(path[1].total == Rules.nextClawStep(data, Economy).cost, "all the way up the path")
	data.rebirths = 2
	ratio("big_bang", 2 / 1.5, function()
		return Prestige.sales(data)
	end, "sales, on top of 25% for each rebirth")

	data = rich()
	data.tree = { head_start = true, muscle_memory = true }
	Rules.rebirth(data, Economy, tierOf)
	check(data.tier == 2 and #data.stash == 2, "head_start: the second machine, and its toys")
	check(data.toolLevels.hammer == 4 and data.toolLevels.bat == 4 and not data.tools.bat, "muscle_memory: half the levels, for when the weapon is back")
	Rules.addTool(data, "bat")
	check(data.toolLevels.bat >= 4, "which it then has")

	local Traits, Drift = load("Traits"), load("Drift")
	local function rolls(luck): (number, number)
		local traits, sizes = 0, 0
		for _ = 1, 40000 do
			local trait, size = Traits.roll(math.random, luck)
			traits += if trait then 1 else 0
			sizes += if size then 1 else 0
		end
		return traits, sizes
	end
	local traits, sizes = rolls(nil)
	local more, bigger = rolls({ trait = 1.5, size = 1.5 })
	check(math.abs(more / traits - 1.5) < 0.12 and math.abs(bigger / sizes - 1.5) < 0.12, "luck brings half as many traits and sizes again")
	check(Traits.get(Traits.sure(math.random)), "a wish always has a trait")
	check(Drift.value(Economy, { { id = "gold" } }, 1) == 1 + 2 * Economy.Drift.goldValue, "gold arrows pay twice as much")
end

-- in the game ----------------------------------------------------------------
Arcade.tickets = true
local game = Arcade.start()
game.enter()
local last = game.last
local pad = game.find("PadTop")
local console = game.find("RebirthStand"):FindFirstChild("PromptPoint", true).Position + roblox.Vector3.new(0, 0, 3)
local function rebirth()
	game.toServer:FireServer("rebirthAsk")
	Mock.step(0.3)
	game.toServer:FireServer("rebirth")
end
game.goTo(console)
local function state()
	Mock.step(0.5)
	return last.state
end
rebirth()
check(state().rebirths == 0 and not last.rebirthed, "a new player cannot rebirth")
game.toServer:FireServer("star", "big_bang")
check(next(state().tree) == nil and last.star.no, "or buy with no Stars")

game.rejoin(function(data)
	data.tier, data.clawStage, data.run, data.earned, data.coins = 7, 3, GOAL, GOAL, 12345
	data.bagValue, data.bagVoxels = 100, 5
	data.tools.bat, data.toolLevels.bat = true, 6
	data.tools.drill = true
	data.purchases = { arcade_starter = 1 }
	data.workers = { w1 = { kind = "stocker", name = "Kit", level = 3, stars = 3, look = 1 } }
	data.dropTier, data.dropStage, data.cannonTier, data.cannonStage = 7, 3, 7, 3
	data.stash = { { id = "sir_quackers", mult = 1, removed = 0 } }
end)
check(state().run >= GOAL and state().tier == 7, "a player at the goal")
game.goTo(pad.Position + roblox.Vector3.new(0, 0, 8))
rebirth()
check(state().rebirths == 0, "not from across the room")
game.goTo(console)
Mock.step(0.5)
game.toServer:FireServer("rebirth")
check(state().rebirths == 0, "not without being asked twice")
rebirth()
local after = state()
check(after.rebirths == 1 and after.stars == last.rebirthed.stars and after.run == 0, "at the console it happens")
check(after.tier == 1 and after.coins == Economy.Start.coins and after.bagVoxels == 0, "the screen shows the new start")
check(game.character:FindFirstChild("Pogo Driller") or game.backpack:FindFirstChild("Pogo Driller"), "the Arcade is still the old one while it is in view")
-- a little at a time: the whole room in one frame is one everybody feels
local function things(): { [any]: boolean }
	local set = {}
	for _, object in game.plot:GetDescendants() do
		set[object] = true
	end
	return set
end
Mock.step(4.4)
local had, most, frames = things(), 0, 0
for _ = 1, 90 do
	Mock.step(0.05)
	local has, changed = things(), 0
	for object in has do
		changed += if had[object] then 0 else 1
	end
	for object in had do
		changed += if has[object] then 0 else 1
	end
	most, had = math.max(most, changed), has
	frames += if changed > 0 then 1 else 0
end
check(frames >= 4 and most < 1500, `the Arcade starts over in small parts: {most} things in one frame, over {frames}`)
check(not game.character:FindFirstChild("Pogo Driller") and not game.backpack:FindFirstChild("Pogo Driller"), "and starts over once the player is far away")
check(game.character:FindFirstChild("Hammer") or game.backpack:FindFirstChild("Hammer"), "the hammer is still there")
game.toServer:FireServer("star", "big_bang")
check(state().tree.big_bang and after.stars - last.state.stars == 1, "the first upgrade can be bought")
game.rejoin(function(data)
	check(data.rebirths == 1 and data.tree.big_bang and data.tier == 1, "and it is all saved")
end)

-- every upgrade at once, through a whole round
game.rejoin(function(data)
	for _, node in Prestige.Tree do
		data.tree[node.id] = true
	end
	data.wins, data.coins, data.tickets = 9, 5000, 0
	data.stash, data.pad = {}, nil
end)
local before = state()
check(before.stats.bag == 2 * Economy.Upgrades.bag.capacity[1], "the bag on screen is twice as big")
local round = game.play(1, false)
check(round.result.trait, "the tenth win has a trait, by the wish")
check(round.result.grade ~= nil, "a round with every upgrade ends")
Mock.step(4)
local full = last.state.toy.left
game.goTo(pad.Position + roblox.Vector3.new(0, 0, 8))
local hammer = game.backpack:FindFirstChild("Hammer") or game.character:FindFirstChild("Hammer")
game.humanoid:EquipTool(hammer)
game.toServer:FireServer("swing", { tool = "hammer", aim = pad.Position })
Mock.step(0.6)
check(not last.state.toy or last.state.toy.left < full, "the first hit lands")
game.goTo(pad.Position + roblox.Vector3.new(35, 0, 0))
Mock.step(1)
local far = last.state.bagVoxels
Mock.step(14) -- a traited toy throws some further
check(last.state.bagVoxels > far and last.state.loose == 0, "parts left lying come to the bag by themselves")
Arcade.done("rebirth")
