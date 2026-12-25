-- lune run tests/drop   (from the game folder)
-- Toy Drop's rules and models: the cups, the dice, the fall, the odds, nudges, capsules, the upgrade
-- path and saves. Playing it through the real client is tests/drop_play.luau.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Drift = load("Drift")
local Drop, Economy, Rules, Traits, Config, Rarity = load("Drop"), load("Economy"), load("Rules"), load("Traits"), load("Config"), load("Rarity")

local function near(a: number, b: number, slack: number): boolean
	return math.abs(a - b) <= slack
end

-- 7 picks of one rarity's toys, as Pool.picks hands them to the machine
local function picks(ids: { string }): { any }
	local out = {}
	for i = 1, 7 do
		out[i] = { id = ids[(i - 1) % #ids + 1], rarity = 1, share = 100, of = #ids }
	end
	return out
end

-- the cups -----------------------------------------------------------------------------------------
do
	local pool = { "a", "b", "c", "d", "e", "f", "g", "h" }
	local stars, total = {}, 0
	for _, trait in Traits.Always do
		total += Drop.starChance(trait)
	end
	check(near(total, 1, 1e-9), "a star cup's traits add up to 100%")
	local plain, plainTraits = 0, 0
	for _ = 1, 4000 do
		local cups = Drop.fill(picks(pool), math.random)
		check(#cups == 7, "seven toys")
		for i, cup in cups do
			if i == 1 or i == 7 then
				check(cup.star and Traits.get(cup.trait), "a star cup always has a trait")
				stars[cup.trait] = (stars[cup.trait] or 0) + 1
			else
				check(not cup.star, "the others are plain cups")
				plain += 1
				plainTraits += if cup.trait then 1 else 0
			end
		end
	end
	local usual = 0
	for _, trait in Traits.live() do
		usual += 1 / trait.oneIn
	end
	check(near(plainTraits / plain, usual, 0.012), "plain cups roll traits as the claw does")
	check(near(stars[Traits.Always[1].id] / 8000, Drop.starChance(Traits.Always[1]), 0.02), "star traits come up as often as shown")
	check(#Drop.fill(picks({ "a", "b" }), math.random) == 7, "a small rarity still fills every cup")
	local cups = Drop.fill(picks(pool), math.random)
	local right, left = Drop.moves({ id = "shift", way = "right" }), Drop.moves({ id = "shift", way = "left" })
	check(right[1] == 2 and right[7] == 1, "toys move right and the last goes round")
	check(left[2] == 1 and left[1] == 7, "and left")
end

-- the dice --------------------------------------------------------------------------------------------
local PLAIN = { kind = 1, worn = 1, count = 3, polish = 0 }
do
	for _ = 1, 4000 do
		local lit = {}
		for _, peg in Drop.light(5, lit, math.random) do
			check(not lit[peg], "a peg is lit once")
			lit[peg] = true
		end
		local cards = Drift.roll(Config.Claw, Economy, Drop.Cups, math.random, PLAIN, nil, "drop")
		local rolls = Drop.roll(Economy, lit, cards, math.random)
		check(#rolls.cards == 3 and #rolls.bounces == 8 and #rolls.grips == 8, "a drop's rolls are complete")
		for _, card in rolls.cards do
			check((card.id == "pegs") == (card.pegs ~= nil), "Gold Pegs knows which")
			for _, peg in card.pegs or {} do
				check(not lit[peg], "and lights new ones")
				lit[peg] = true
			end
		end
	end
	local cups = Drop.fill(picks({ "a", "b", "c", "d", "e", "f", "g" }), math.random)
	local after, lean, lit = Drop.deal(Economy, cups, {}, { { id = "gust_left" }, { id = "shift", way = "right" }, { id = "pegs", pegs = { "2_3" } } })
	check(near(lean, -0.1, 1e-9) and after[2] == cups[1] and lit["2_3"], "every roll does what it says")
	after = Drop.deal(Economy, cups, {}, { { id = "scramble", order = { 2, 3, 4, 5, 6, 7, 1 } } })
	check(after[2] == cups[1] and after[1] == cups[7], "a scramble moves every toy")
	after = Drop.deal(Economy, cups, {}, { { id = "trait", trait = "celestial" } })
	for cup, held in after do
		check(held.trait == "celestial" and (held == cups[cup] or held.gift and held.had == cups[cup].trait), "a trait for all, which remembers what was there")
	end
	check(Drop.pushes(Economy, { { id = "nudge" }, { id = "none" }, { id = "nudge" } }) == Economy.Drop.nudges + 2, "Extra Push is one more push each")
	check(Drop.pushes(Economy, table.create(7, { id = "nudge" })) == Drop.Rows, "but no more than there are rows")
	check(Drop.beside(1) == 2 and Drop.beside(7) == 6, "a twin stands next door")
end

-- the fall --------------------------------------------------------------------------------------------
do
	for _, lean in { 0, 0.1, -0.3 } do
		for start = 2, 10, 2 do
			local odds, sum = Drop.odds(start, 1, lean), 0
			for _, chance in odds do
				sum += chance
			end
			check(near(sum, 1, 1e-9), "the odds add up to 100%")
			local hits = table.create(7, 0)
			for _ = 1, 3000 do
				local rolls = Drop.roll(Economy, {}, {}, math.random)
				local path = Drop.path(Economy, start, lean, rolls, table.create(8, 0))
				check(#path == 9 and path[1] == start, "nine places")
				for row = 1, 8 do
					check(math.abs(path[row + 1] - path[row]) == 1 and path[row + 1] >= 0 and path[row + 1] <= Drop.Edge, "one column a bounce, inside the walls")
					check(Drop.hasPeg(row, path[row]) or path[row] == 0 or path[row] == Drop.Edge, "every bounce is on a peg or a wall")
				end
				hits[Drop.cupAt(path[9])] += 1
			end
			for cup = 1, 7 do
				check(near(hits[cup] / 3000, odds[cup], 0.045), "drops land as often as the odds say")
			end
		end
	end
	check(Drop.odds(6, 9, 0)[4] == 1, "past the last peg it is settled")

	-- nudges
	check(Drop.judge(Economy, 0.05, 0.99) == "Perfect" and Drop.judge(Economy, 0.15, 0.5) == "Good" and Drop.judge(Economy, 0.15, 0.9) == "Miss"
		and Drop.judge(Economy, 0.5, 0) == "Miss" and Drop.judge(Economy, -0.1, 0) == "Miss", "a nudge is judged by how close it was")
	local nudges = Drop.nudges({ 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05 }, 3)
	check(nudges[3] ~= 0 and nudges[4] == 0, "only three nudges count")
	for _, bad in { "x", 5, { "x", 0 / 0, 1e9 }, {} } :: { any } do
		for _, early in Drop.nudges(bad, 3) do
			check(early == 0, "nonsense is no nudge")
		end
	end
	local rolls = { cards = {}, bounces = table.create(8, 0.99), grips = table.create(8, 0) } -- all left
	check(Drop.path(Economy, 6, 0, rolls, table.create(8, 0))[7] == 0, "left all the way")
	check(Drop.path(Economy, 6, 0, rolls, { 0.05, 0, 0, 0, 0, 0, 0, 0 })[2] == 7, "a perfect nudge turns a bounce")
	check(Drop.path(Economy, 6, 0, rolls, { 0.3, 0, 0, 0, 0, 0, 0, 0 })[2] == 5, "one too early does not")
	check(Economy.Drop.good < Config.Drop.Beat, "the window is shorter than a bounce")
	check(near(Drop.gold(Economy, 3), 1.3, 1e-9) and Drop.touched({ 2, 3, 4, 5, 6, 7, 8, 9, 10 }, { ["2_3"] = true, ["3_9"] = true }) == 1, "gold pegs touched pay")

	-- the chute
	local low, high = math.huge, -math.huge
	for i = 0, 400 do
		local at = Drop.chute(Economy, i / 100)
		low, high = math.min(low, at), math.max(high, at)
		local hole = Drop.hole(Economy, at)
		check((Drop.hasPeg(1, hole) or hole == 0 or hole == Drop.Edge) and math.abs(hole - at) <= 1.0001, "the capsule heads for the nearest peg or wall")
	end
	check(near(low, 0, 0.01) and near(high, Drop.Edge, 0.01), "it sweeps from wall to wall, so there is nowhere it cannot drop")
	local K = Config.Drop
	local top = K.LastRow + (Drop.Rows - 1) * K.Row
	check(K.Mouth - K.Ball / 2 - (top + K.Peg / 2) > 1.5, "the capsule starts well above the first peg")
	check(K.First + (Drop.Rows - 1) * K.Beat + K.Last < 3, "a drop takes under three seconds")
end

-- capsules, the path, saves -----------------------------------------------------------------------------
do
	local data = Rules.newData()
	check(data.capsules == Economy.Drop.start and data.dropTier == 1 and data.dropStage == 1, "a new player has capsules and a Common machine")
	local made = 0
	for _ = 1, Economy.Drop.every * 4 do
		made += if Drop.smashed(data, Economy) then 1 else 0
	end
	check(made == 4 and data.capsules == Economy.Drop.start + 4, "every third toy makes a capsule")
	data.capsules = Economy.Drop.max
	for _ = 1, Economy.Drop.every do
		Drop.smashed(data, Economy)
	end
	check(data.capsules == Economy.Drop.max, "up to the most")

	data = Rules.newData()
	local path = Drop.upgradePath(data, Economy)
	check(#path == 2, "a Common claw lets the drop machine reach Common III")
	check(path[1].cost < Economy.ToyTiers[1].stageCost[1], "for less than the claw's own stage")
	check(not Drop.upgradeTo(data, Economy, path[1].index) or data.coins >= 0, "never into debt")
	data = Rules.newData()
	data.coins = path[2].total
	check(Drop.upgradeReach(data, Economy).index == path[2].index, "all reaches as far as the coins")
	check(Drop.upgradeTo(data, Economy, path[2].index) and data.coins == 0 and data.dropStage == 3 and data.dropTier == 1, "two stages at once")
	check(data.tier == 1 and data.clawStage == 1, "the claw machine stays as it is")
	check(#Drop.upgradePath(data, Economy) == 0, "and no further without a better claw")
	data.tier, data.coins = 7, 1e9
	path = Drop.upgradePath(data, Economy)
	check(#path == 18 and Drop.upgradeTo(data, Economy, path[18].index) and data.dropTier == 7 and data.dropStage == 3, "a Divine claw opens the whole path")
	check(not Drop.upgradeTo(data, Economy, 5), "a step already made cannot be bought")

	local old = Rules.newData() :: any
	old.capsules, old.dropSmashed, old.dropTier, old.dropStage, old.drops, old.tier = nil, nil, nil, nil, nil, 4
	local fixed = Rules.sanitize(old, Economy)
	check(fixed.capsules == Economy.Drop.start and fixed.dropTier == 1 and fixed.drops == 0, "a save from before gets the machine")
	for _, bad in { -1, 0 / 0, "x", 1e12, 2.5 } :: { any } do
		local clean = Rules.sanitize({ version = Rules.VERSION, tier = 2, dropTier = bad, dropStage = bad, capsules = bad, dropSmashed = bad, drops = bad }, Economy)
		check(clean.dropTier >= 1 and clean.dropTier <= 2 and clean.dropStage % 1 == 0 and clean.dropStage <= 3
			and clean.capsules % 1 == 0 and clean.capsules <= Economy.Drop.max and clean.dropSmashed < Economy.Drop.every, "a broken save is repaired")
	end
	data.capsules, data.dropSmashed = 9, 2
	local again = Rules.sanitize(data, Economy)
	check(again.capsules == 9 and again.dropSmashed == 2 and again.dropTier == 7 and again.dropStage == 3, "a round trip keeps everything")
end

Arcade.done("Toy Drop")
