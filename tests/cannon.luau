-- lune run tests/cannon   (from the game folder)
-- Toy Cannon's rules and models: the rows, the charge, the shot, fuses, the upgrade path and saves.
-- Playing it through the real client is tests/cannon_play.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared
local V = roblox.Vector3

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Cannon, Economy, Rules, Traits, Config = load("Cannon"), load("Economy"), load("Rules"), load("Traits"), load("Config")
local rules = Economy.Cannon

local function near(a: number, b: number, slack: number): boolean
	return math.abs(a - b) <= slack
end
local POOL = { "a", "b", "c", "d", "e", "f", "g", "h" }

-- Cannon.places(Economy) picks of one rarity's toys, as Pool.picks hands them to the machine
local function picks(ids: { string }): { any }
	local out = {}
	for i = 1, Cannon.places(Economy) do
		out[i] = { id = ids[(i - 1) % #ids + 1], rarity = 1, share = 100, of = #ids }
	end
	return out
end

-- the rows -----------------------------------------------------------------------------------------------
do
	local with, all = {}, {}
	for _ = 1, 1500 do
		for _, toy in Cannon.fill(Economy, picks(POOL), 1, math.random) do
			all[toy.row] = (all[toy.row] or 0) + 1
			with[toy.row] = (with[toy.row] or 0) + if toy.trait then 1 else 0
			check(not toy.trait or Traits.get(toy.trait), "a real trait")
		end
	end
	for row in rules.rows do
		local shown = 0 -- winter's trait comes on top of the row's own
		for _, trait in Traits.List do
			shown += Cannon.chanceOf(Economy, row, trait)
		end
		check(near(with[row] / all[row], shown, 0.03), `row {row} has traits as often as shown`)
	end
	check(with[5] == all[5], "the back row always has one")
	check(near(Cannon.traitChance(Economy, 4), 3 * Cannon.traitChance(Economy, 1), 1e-9), "the fourth has three times the chance")
	local toys = Cannon.fill(Economy, picks(POOL), 1, math.random)
	check(#toys == 23, "23 toys")
	for _, toy in toys do
		local row = rules.rows[toy.row]
		local a, b = Cannon.toyAt(Economy, toy, 3), Cannon.toyAt(Economy, toy, 3.1)
		check(near(Cannon.toyAt(Economy, toy, 0).X, toy.x, 1e-6), "a round starts with the toys where they stood")
		if math.abs(b.X - a.X) < 2 then
			check(near(b.X - a.X, (if toy.row % 2 == 1 then 1 else -1) * row.speed * 0.1, 1e-6), "rows slide in turn")
		end
		check(math.abs(a.X) <= Cannon.Half and a.Y == row.y and a.Z == row.z, "and stay on their shelf")
	end
	for i, toy in toys do
		for j = i + 1, #toys do
			if toys[j].row == toy.row then
				check(math.abs(toys[j].x - toy.x) > 2.9, "toys of a row stand apart")
			end
		end
	end
end

-- the charge and the shot --------------------------------------------------------------------------------------
check(Cannon.power(Economy, 0) == 0 and near(Cannon.power(Economy, 1.2), 1, 1e-9) and near(Cannon.power(Economy, 2.4), 0, 1e-9) and near(Cannon.power(Economy, 3), 0.5, 1e-9),
	"power goes up, down and up again")
check(Cannon.aim(Economy, 0 / 0) == 0 and Cannon.aim(Economy, "x") == 0 and Cannon.aim(Economy, 9) == rules.turn, "a silly aim is put right")
do
	local toys = Cannon.fill(Economy, picks(POOL), 1, math.random)
	local a = Cannon.fly(Economy, toys, { yaw = 0.2, power = 0.7, at = 4 }, 1)
	local b = Cannon.fly(Economy, toys, { yaw = 0.2, power = 0.7, at = 4 }, 1)
	check(a.hit == b.hit and a.seconds == b.seconds and #a.path == #b.path, "the same shot always goes the same way")
	check((Cannon.along(a, a.seconds) - a.path[#a.path]).Magnitude < 1e-3 and Cannon.along(a, 0) == Cannon.Muzzle, "its path runs from the muzzle to the end")
	-- each power reaches its own row
	local empty = {}
	local short, long = Cannon.fly(Economy, empty, { yaw = 0, power = 0, at = 0 }, 0), Cannon.fly(Economy, empty, { yaw = 0, power = 1, at = 40 }, 0)
	check(short.path[#short.path].Z < 9 and long.path[#long.path].Z > 24, "no power falls short, full power passes every row")
	local right = Cannon.fly(Economy, empty, { yaw = 0.3, power = 0.5, at = 0 }, 0)
	check(right.path[60].X > 0, "a turn to the right goes right")
	local blown = Cannon.fly(Economy, empty, { yaw = 0, power = 0.8, at = 40 }, 3)
	check(blown.path[#blown.path].X > 0.5, "wind pushes the ball")
	local wall = Cannon.fly(Economy, empty, { yaw = 0.65, power = 1, at = 40 }, 3)
	for _, at in wall.path do
		check(math.abs(at.X) <= Cannon.Half, "the walls keep it in the booth")
	end
	-- aimed at the ring and the bumper
	local ringed, bumped = 0, 0
	for i = 0, 200 do
		local shot = Cannon.fly(Economy, empty, { yaw = (i % 21 - 10) * 0.06, power = i // 21 / 10, at = i * 0.37 }, 0)
		ringed += if shot.ring then 1 else 0
		bumped += if shot.bump then 1 else 0
		check(not shot.ring or shot.ring <= shot.seconds, "the ring is on the way")
	end
	check(ringed > 0 and bumped > 0, "both can be hit")
	local best, plain = Cannon.consolation(Economy, toys, 2)
	check(toys[best].row == 1 and plain.id == toys[best].id and not plain.trait, "a round without a hit gives a plain front toy")
	local calm = 0
	for _ = 1, 3000 do
		local winds = Cannon.winds(Economy, math.random)
		check(#winds == rules.balls, "a wind for every ball")
		calm += if winds[1] == 0 then 1 else 0
		check(math.abs(winds[2]) <= rules.wind, "never harder than shown")
	end
	check(near(calm / 3000, rules.calm, 0.04), "a quarter have none")
end

-- the dice --------------------------------------------------------------------------------------------------------
do
	local toys = Cannon.fill(Economy, picks(POOL), 1, math.random)
	local cards = { { id = "gust_left" }, { id = "gust_left" }, { id = "fuse" }, { id = "bigball" }, { id = "slow" }, { id = "extra" } }
	local with = Cannon.rules(Economy, cards, 5)
	check(with.Cannon.balls == rules.balls + 1 and near(with.Cannon.charge, rules.charge * rules.fuse, 1e-9) and with.Cannon.reach > rules.reach, "each roll changes the round")
	check(rules.slow == nil and rules.balls == 3, "and not the game")
	for _ = 1, 200 do
		for _, wind in Cannon.winds(with, math.random) do
			check(math.abs(wind) <= rules.wind and wind <= rules.wind - 2 * rules.gust + 1e-9, "two gusts left, and never past the hardest")
		end
	end
	for i = 1, #toys do
		local before, after = Cannon.toyAt(Economy, toys[i], 4.9), Cannon.toyAt(with, toys[i], 4.9)
		check((before - after).Magnitude < 1e-6, "the toys keep their pace until the dice are through")
		local a, b = Cannon.toyAt(with, toys[i], 5), Cannon.toyAt(with, toys[i], 5.01)
		check(near(math.abs(b.X - a.X) % (Cannon.Half * 2 - 0.1), rules.rows[toys[i].row].speed * rules.slower * 0.01, 1e-3), "and then slide slower, without a jump")
	end
	local all = Cannon.rules(Economy, table.create(7, { id = "extra" }), 0).Cannon
	check(all.balls == rules.most.balls, "seven dice stay within bounds")
	local order = {}
	for i = 1, #toys do
		order[i] = i % #toys + 1
	end
	local moved = Cannon.deal(toys, { { id = "scramble", order = order }, { id = "trait", trait = "celestial" } })
	for i, toy in moved do
		check(toy.id == toys[i].id and toy.row == toys[order[i]].row and toy.x == toys[order[i]].x and toy.trait == "celestial", "toy i goes where the other stood, with the trait")
	end
	local at, plain = Cannon.consolation(Economy, moved, 1)
	check(plain.trait == (if moved[at].gift then "celestial" else nil), "a round without a hit keeps the trait the dice gave")
	local beside = Cannon.beside(Economy, moved, 1, 2)
	check(beside ~= 1 and moved[beside].row == moved[1].row, "a twin comes from the same row")
end

-- how a round goes, for somebody who only holds and lets go ------------------------------------------------------
do
	local random = roblox and math.random
	local first, won, worth, plainWorth, N = 0, 0, 0, 0, 3000
	local rows = { 0, 0, 0, 0, 0 }
	for _ = 1, N do
		local toys, winds = Cannon.fill(Economy, picks(POOL), 1, random), Cannon.winds(Economy, random)
		local prize, gold, t = nil, false, 1
		for ball = 1, rules.balls do
			local flight = Cannon.fly(Economy, toys, { yaw = (random() * 2 - 1) * 0.45, power = random(), at = t }, winds[ball])
			gold = gold or flight.ring ~= nil
			t += flight.seconds + 2
			if flight.hit then
				prize = toys[flight.hit]
				first += if ball == 1 then 1 else 0
				won += 1
				rows[prize.row] += 1
				break
			end
		end
		if not prize then
			_, prize = Cannon.consolation(Economy, toys, t)
		end
		worth += Traits.value(prize.trait, prize.size) * Cannon.gold(Economy, gold)
		local trait, size = Traits.roll(random)
		plainWorth += Traits.value(trait, size)
	end
	print(string.format("unaimed: first ball hits %.0f%%, round hits %.0f%%, worth x%.2f of a plain toy (rolls alone x%.2f); rows %s",
		first / N * 100, won / N * 100, worth / N, plainWorth / N, table.concat(rows, " ")))
	check(first / N > 0.6, "most shots hit something")
	check(won / N > 0.93, "almost every round does")
	for row, count in rows do
		check(count > N * 0.03, `row {row} can be reached`)
	end
end

-- fuses and the path -----------------------------------------------------------------------------------------------
do
	local data = Rules.newData()
	check(data.cannonTier == 0 and data.fuses == rules.start and not Cannon.built(data), "a new player has no cannon yet")
	check(not Cannon.frenzied(data, Economy) and data.fuses == rules.start, "and earns no fuses for it")
	data.coins = 1e12
	for tier = 1, rules.needs - 1 do
		data.tier = tier
		check(#Cannon.upgradePath(data, Economy) == 0, `nothing to buy with a rarity {tier} claw`)
	end
	data.tier = rules.needs
	local path = Cannon.upgradePath(data, Economy)
	check(#path == 6 and path[1].cost == rules.build and path[1].tier == 5 and path[1].stage == 1, "a Mythic claw opens it, building comes first")
	check(path[6].tier == 6 and path[6].stage == 3, "and it stops at the claw's rarity")
	for i = 2, 6 do
		check(path[i].cost > 80000, "every step is a late one")
	end
	data.coins = rules.build - 1
	check(not Cannon.upgradeTo(data, Economy, path[1].index) and data.cannonTier == 0, "not without the coins")
	data.coins = rules.build
	check(Cannon.upgradeTo(data, Economy, path[1].index) and data.cannonTier == 5 and data.cannonStage == 1 and data.coins == 0, "built")
	check(Cannon.frenzied(data, Economy) and data.fuses == rules.start + 1, "a frenzy makes a fuse")
	data.fuses = rules.max
	check(not Cannon.frenzied(data, Economy), "up to the most")
	data.tier, data.coins = 7, 1e12
	check(#Cannon.upgradePath(data, Economy) == 8 and Cannon.upgradeReach(data, Economy).tier == 7, "nine steps in all")
	Cannon.upgradeTo(data, Economy, Cannon.upgradePath(data, Economy)[8].index)
	check(#Cannon.upgradePath(data, Economy) == 0 and data.cannonTier == 7 and data.cannonStage == 3, "to the very top")
	-- saves
	local back = Rules.sanitize(data, Economy)
	check(back.cannonTier == 7 and back.cannonStage == 3 and back.fuses == rules.max, "it is saved")
	local old = Rules.sanitize({ tier = 7, coins = 5 }, Economy)
	check(old.cannonTier == 0 and old.cannonStage == 0 and old.fuses == rules.start and old.cannons == 0, "an older save gets what a new player has")
	for _, bad in { { cannonTier = "x", fuses = -4 }, { cannonTier = 3, tier = 7 }, { cannonTier = 7, tier = 2, cannonStage = 9 }, { cannonTier = 0 / 0, fuses = 1e9 } } do
		local fixed = Rules.sanitize(bad, Economy)
		check(fixed.cannonTier == 0 and fixed.cannonStage == 0 and fixed.fuses >= 0 and fixed.fuses <= rules.max, "a broken save is put right")
	end
end

-- the models ------------------------------------------------------------------------------------------------------------
do
	local Machines = Mock.require(shared:FindFirstChild("Models"):FindFirstChild("CannonMachines"))
	local K = Config.Cannon
	local looks = {}
	for _, rarity in Machines.Order do
		for stage = 1, 3 do
			table.insert(looks, { rarity, stage })
		end
	end
	local counts = {}
	for _, look in looks do
		local parts = Machines.parts(look[1], look[2])
		local names = {}
		for _, part in parts do
			names[part.name] = true
			local x, y, z = part.pos[1], part.pos[2], part.pos[3]
			check(math.abs(x) < 7.6 and y > -0.1 and y < 24 and z > -7.4 and z < 8.6, `{look[1]} {look[2]}: {part.name} stays in its bay ({x}, {y}, {z})`)
			-- nothing solid where the balls, the toys and the camera go
			if part.name ~= "PromptPoint" and (part.group ~= "Front") and part.group ~= "Barrel" and part.group ~= "Ring" and part.group ~= "Bumper" then
				local w, h, d = part.size[1] / 2, part.size[2] / 2, part.size[3] / 2
				if not part.rot then
					local inside = math.abs(x) - w < 5.1 and y + h > K.Deck + 4.2 * K.Scale[2] + 1 and y - h < 12 and z + d > -5.8 and z - d < 6
					check(not inside, `{look[1]} {look[2]}: {part.name} is in the way of a shot ({x}, {y}, {z})`)
				end
			end
		end
		for _, name in Machines.Required do
			check(names[name], `{look[1]} {look[2]} has {name}`)
		end
		table.insert(counts, #parts)
	end
	check(counts[1] < counts[2] and counts[2] < counts[3], "every stage is grander")
	print("parts:", table.concat(counts, " "))
end

Arcade.done("Toy Cannon rules")
