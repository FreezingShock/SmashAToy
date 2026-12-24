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

-- throws the dice `times` times from a picked toy and counts where it ends
local function set(kind: number, count: number, polish: number): any
	return { kind = kind, worn = kind, count = count, polish = polish }
end
local function play(picked: number, dice: any, times: number): { number }
	local out = table.create(#pit, 0)
	for i, prize in pit do
		prize.id = `toy{i}`
	end
	for _ = 1, times do
		local cards = Drift.roll(K, Economy, #pit, random, dice, pit[picked])
		local state = Drift.play(K, Economy, cards, #cards, pit[picked].x, pit[picked].z, pit)
		local moved = {}
		for i, toy in state.toys do
			moved[i] = shapes[tonumber(string.sub(toy.id, 4)) :: number]
		end
		local won = Claw.settle(K, state.toys, moved, state.x, state.z)
		out[won] += 1 / times
	end
	return out
end

local kept = {}
for _, case in { { 8, set(1, 3, 0) }, { 8, set(4, 3, 0.4) }, { 8, set(9, 3, 1) }, { 1, set(5, 5, 0.5) }, { 8, set(9, 7, 1) } } do
	local picked, dice = case[1] :: number, case[2]
	local started = os.clock()
	local odds = Landing.odds(K, Economy, pit, shapes, dice, picked)
	local took = os.clock() - started
	local total = 0
	for _, chance in odds do
		total += chance
	end
	check(near(total, 1, 1e-9), `the chances add up to 100%, not {total}`)
	local seen = play(picked, dice, 40000)
	for i, chance in odds do
		check(near(chance, seen[i], 0.01), `toy {i} from {picked}: {chance} counted, {seen[i]} played`)
	end
	kept[#kept + 1] = odds[picked]
	print(`  pick {picked}, {dice.count} dice of kind {dice.kind}: keep {math.floor(odds[picked] * 1000 + 0.5) / 10}% (played {math.floor(seen[picked] * 1000 + 0.5) / 10}%), {math.floor(took * 1000)} ms`)
end
check(kept[1] < kept[2] and kept[2] < kept[3], "better dice keep the pick more often")

-- the specials come as often as said
local five = set(1, 5, 0)
local specials = Landing.specials(Economy, five)
local seen, rounds = { trait = 0, twin = 0, scramble = 0 }, 200000
for _ = 1, rounds do
	for _, card in Drift.roll(K, Economy, #pit, random, five, pit[1]) do
		if seen[card.id] then
			seen[card.id] += 1
		end
	end
end
for id, chance in specials do
	check(near(seen[id] / rounds, chance, chance * 0.15), `{id}: {chance} said, {seen[id] / rounds} rolled`)
end

print(`landing: {passed} checks passed`)
