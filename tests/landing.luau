-- lune run tests/landing            (from the game folder)
-- The landing odds shown for a picked claw toy, checked against many real plays of the same rules.
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, _, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Economy, Claw, Drift, Landing = load("Config"), load("Economy"), load("Claw"), load("Drift"), load("Landing")
local K = Config.Claw

-- a pit with toys of different heights, a little off their spots
math.randomseed(7)
local function random(n: number): number
	return math.random(n)
end
local pit, shapes = {}, {}
for cell, spot in K.Cells do
	pit[cell] = { id = "duck", x = spot[1] + (random(17) - 9) / 100, z = spot[2] + (random(17) - 9) / 100, yaw = 0 }
	shapes[cell] = { radius = 0.6 + random(30) / 100, height = 1 + random(100) / 100, scale = 1 }
end
local index = {}
for i, prize in pit do
	index[prize] = i
end

local function near(a: number, b: number, slack: number): boolean
	return math.abs(a - b) <= slack
end

-- plays the deck `times` times from a picked toy and counts where it ends
local function play(picked: number, tier: number, level: number, times: number): { number }
	local out = table.create(#pit, 0)
	for i, prize in pit do
		prize.id = `toy{i}`
	end
	for _ = 1, times do
		local cards = Drift.roll(K, Economy, #pit, random)
		local state = Drift.play(K, Economy, cards, #cards, tier, level, pit[picked].x, pit[picked].z, pit)
		local moved = {}
		for i, toy in state.toys do
			moved[i] = shapes[tonumber(string.sub(toy.id, 4)) :: number]
		end
		local won = Claw.settle(K, state.toys, moved, state.x, state.z)
		out[won] += 1 / times
	end
	return out
end

local rolls = table.create(Economy.Drift.cards, Landing.deck(Economy))
for _, case in { { 8, 1, 0 }, { 1, 7, 4 } } do
	local picked, tier, level = case[1], case[2], case[3]
	local started = os.clock()
	local odds = Landing.prepare(K, Economy, rolls, pit, shapes, tier, level)(picked)
	local took = os.clock() - started
	local total = 0
	for _, chance in odds do
		total += chance
	end
	check(near(total, 1, 1e-9), `the chances add up to 100%, not {total}`)
	local seen = play(picked, tier, level, 100000)
	for i, chance in odds do
		check(near(chance, seen[i], 0.006), `toy {i} from {picked}: {chance} counted, {seen[i]} played`)
	end
	print(`  pick {picked}, tier {tier}: keep {math.floor(odds[picked] * 1000 + 0.5) / 10}% (played {math.floor(seen[picked] * 1000 + 0.5) / 10}%), {math.floor(took * 1000)} ms`)
end

-- a roll of one kind only: dice will hand in lists like these
local still = Landing.prepare(K, Economy, { { { chance = 1, card = { id = "none" } } } }, pit, shapes, 1, 0)(3)
check(near(still[3], 1, 1e-9), "nothing moving keeps the picked toy")
local mixed = Landing.prepare(K, Economy, { { { chance = 1, card = { id = "none" }, scramble = true } } }, pit, shapes, 1, 0)(3)
check(near(mixed[3], 0, 1e-9) and near(mixed[4], 1 / 12, 1e-9), "a scramble always takes the picked toy away")

check(near(Landing.any(Economy, "twin"), 1 - 0.994 ^ 5, 1e-9), "the twin grab's chance in a play")

print(`landing: {passed} checks passed`)
