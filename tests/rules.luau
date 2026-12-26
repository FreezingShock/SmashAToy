-- Rules without a running game: grades, selling, settings, the collection book, the smash meter, saves.
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local shared, check, load = Arcade.shared, Arcade.check, Arcade.load
local Economy = load("Economy")
local Rules = load("Rules")
local VoxelGrid = load("VoxelGrid")
local Config = load("Config")

-- pure rules ----------------------------------------------------------------
do
	local data = Rules.newData()
	check(Rules.grade(Economy, { "Perfect" }) == "Mint", "mint")
	check(Rules.grade(Economy, { "Good" }) == "Clean", "clean")
	check(Rules.grade(Economy, { "Miss" }) == "Win", "a grab never loses the toy")
	local player = Rules.newData()
	player.tickets, player.tier, player.coins = 0, 2, 100000
	check(Rules.playFee(player, Economy, 2) == Rules.playPrice(player, Economy), "a play costs coins")
	check(Rules.playFee(player, Economy, 1) == nil, "a player who can pay plays their own machine")
	player.coins = 0
	check(Rules.playFee(player, Economy, 1) == 0 and Rules.playFee(player, Economy, 2) == Rules.playPrice(player, Economy), "a broke player's Common play is free")
	player.tier = 1
	player.clawStage = 3
	check(Rules.playFee(player, Economy, 1) == 0, "at any stage of the first machine")
	check(not Rules.buy(data, Economy, "buyer"), "cannot buy without coins")
	data.coins = 1e9
	while Rules.buy(data, Economy, "buyer") do
	end
	check(data.upgrades.buyer == #Economy.Upgrades.buyer.cost, "the buyer caps at max level")
	for _ = 1, 3 do
		check(Rules.upgradeClaw(data, Economy), "the claw machine takes its next step")
	end
	check(data.tier == 2 and data.clawStage == 1, "two stages, then tier 2")
	data.upgrades.buyer = 0
	data.bagValue, data.bagVoxels = 10.7, 5
	check(Rules.sell(data, Economy) == 10 and data.bagVoxels == 0, "sell floors and empties")
	local shelf = { a = { rarity = "Common" }, b = { rarity = "Legendary" } }
	data.won = { a = 3, b = 1, gone = 2 }
	local bonus = Rules.toyBonus(data, Economy, shelf)
	check(math.abs(bonus - 0.015) < 1e-9, "toy bonus counts each known toy once")
	data.upgrades.buyer = 0
	data.bagValue, data.bagVoxels = 100, 5
	check(Rules.sell(data, Economy, bonus) == 101, "toy bonus raises the sale")
	local bad = Rules.sanitize({ coins = -5, tier = 99, upgrades = { buyer = "x", bag = 500 }, pad = { id = 3 } }, Economy)
	check(bad.coins == 0 and bad.tier == 7 and bad.upgrades.buyer == 0 and bad.upgrades.bag == #Economy.Upgrades.bag.cost and bad.pad == nil, "sanitize")
end

-- settings ------------------------------------------------------------------
do
	local Settings = load("Settings")
	local kept = Rules.sanitize({ settings = { sound = 0.25, shake = 7, later = 3, [1] = 1, glow = "off" } }, Economy).settings
	check(kept.sound == 0.25 and kept.later == 3 and not kept.shake and not kept.glow and not kept[1], "settings sanitize")
	for _, setting in Settings.List do
		check(Settings.valid(setting.id, setting.default), setting.id .. " default is one of its choices")
	end
end

-- the collection book -------------------------------------------------------
do
	local Codex = load("Codex")
	local Tools = load("Tools")
	local Catalog = Mock.run(shared:FindFirstChild("Models"):FindFirstChild("Catalog"))
	local toys = {}
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		table.insert(toys, Mock.run(module))
	end
	local sets = Codex.build(Economy, toys, Tools.List, Catalog.List)
	local ids, listed = {}, 0
	for _, set in sets do
		check(#set.entries > 0, set.id .. " has entries")
		if set.category == "toys" then
			listed += #set.entries
		end
		for _, milestone in set.milestones do
			check(not ids[milestone.id], milestone.id .. " is used once")
			ids[milestone.id] = true
			check(milestone.coins > 0 and milestone.need >= 1 and milestone.need <= #set.entries, milestone.id .. " can be reached")
		end
	end
	check(listed == #toys, "every toy is in exactly one set")

	local progress = { won = {}, tools = {}, seen = {}, claimed = {} }
	check(Codex.waiting(progress, sets) == 0, "a new player has nothing to claim")
	check(Codex.has(progress, "tools", "hammer"), "the hammer counts from the start")
	local common = sets[1]
	check(common.id == "toys:Common", "sets follow the rarity ladder")
	local half = common.milestones[1]
	for i = 1, half.need - 1 do
		progress.won[common.entries[i].id] = 2
	end
	check(Codex.claim(progress, sets, half.id) == nil, "cannot claim one short")
	progress.won[common.entries[half.need].id] = 1
	check(Codex.waiting(progress, sets) == 1, "half a set is ready")
	check(Codex.claim(progress, sets, half.id) == half.coins, "claim pays")
	check(Codex.claim(progress, sets, half.id) == nil, "a reward pays once")
	check(Codex.claim(progress, sets, "toys:Common:nope") == nil, "unknown reward pays nothing")

	local toyCoins = -half.coins -- claimed above
	for _, set in sets do
		for _, entry in set.entries do
			progress.won[entry.id], progress.tools[entry.id], progress.seen[entry.id] = 1, true, true
		end
		for _, milestone in set.milestones do
			toyCoins += if set.category == "toys" then milestone.coins else 0
		end
	end
	check(Codex.payToys(progress, sets) == toyCoins, "full toy sets pay all they owe")
	check(Codex.payToys(progress, sets) == 0 and Codex.waiting(progress, sets) == 4, "once, and only the toys: tools and machines are claimed")

	local Traits = load("Traits")
	local ranked = Traits.ranked({ ["wooden:"] = 3, ["golden:huge"] = 1, ["gone:"] = 1, [":tiny"] = 2 })
	check(#ranked == 3 and ranked[1].key == "golden:huge" and ranked[1].value >= ranked[2].value, "special versions, best first")
	local trait, size = Traits.best({ ["wooden:"] = 3, ["golden:huge"] = 1 })
	check(trait == "golden" and size == "huge" and Traits.best(nil) == nil, "and the best of them")
end

-- reactions and the smash meter -----------------------------------------------
do
	local Reactions, Frenzy = load("Reactions"), load("Frenzy")
	check(Reactions.mood(1) == "happy" and Reactions.mood(0.4) == "scared" and Reactions.mood(0.1) == "panic", "moods")
	local withEyes = 0
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		local grid = VoxelGrid.new(toy)
		local eyes = Reactions.eyes(grid, toy.palette)
		if eyes then
			withEyes += 1
			check(#eyes.keys == 12 and eyes.x < eyes.mirror, toy.id .. " has two whole eyes")
			for _, key in eyes.keys do
				check(grid.cells[key] ~= nil, toy.id .. " eyes are voxels of the toy")
			end
		end
	end
	check(withEyes >= 20, "the shared face is found on most toys that use it, got " .. withEyes)

	local rules, state = Config.Frenzy, Frenzy.new()
	check(not Frenzy.add(state, rules, 5, 10) and state.meter == rules.MaxPerHit, "one blast cannot fill the meter")
	Frenzy.add(state, rules, 5, 10)
	check(Frenzy.add(state, rules, 5, 10), "a full meter starts a frenzy")
	check(state.meter == 0 and Frenzy.left(state, 10) == rules.Seconds, "the frenzy lasts its seconds")
	check(not Frenzy.add(state, rules, 5, 12) and state.meter == 0, "nothing fills during a frenzy")
	-- a bought one is long: what is earned during it adds its seconds to the end
	local bought = Frenzy.new()
	Frenzy.start(bought, 120, 0)
	check(not Frenzy.add(bought, rules, 5, 10) and bought.meter == rules.MaxPerHit, "the meter goes on filling during a bought one")
	Frenzy.add(bought, rules, 5, 10)
	check(Frenzy.add(bought, rules, 5, 10) and math.abs(bought.ends - 120 - rules.Seconds) < 1e-6, "and a full one makes it longer")
	bought.ends, bought.meter = 0, 99
	Frenzy.add(bought, rules, 5, 200)
	check(not Frenzy.add(bought, rules, 5, 201) and bought.meter == 0, "an earned one after it is an ordinary one")
	check(Frenzy.left(state, 30) == 0, "the frenzy ends")
end

-- what a save keeps
saves.rules(check, Rules, Economy)

Arcade.done("rule")
