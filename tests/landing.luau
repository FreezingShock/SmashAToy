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
local function play(picked: number, level: number, times: number): { number }
	local out = table.create(#pit, 0)
	for i, prize in pit do
		prize.id = `toy{i}`
	end
	for _ = 1, times do
		local cards = Drift.roll(K, Economy, #pit, random, level, pit[picked])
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
for _, case in { { 8, 0 }, { 8, 5 }, { 8, 10 }, { 8, 15 }, { 1, 7 } } do
	local picked, level = case[1], case[2]
	local started = os.clock()
	local odds = Landing.odds(K, Economy, pit, shapes, level, picked)
	local took = os.clock() - started
	local total = 0
	for _, chance in odds do
		total += chance
	end
	check(near(total, 1, 1e-9), `the chances add up to 100%, not {total}`)
	local seen = play(picked, level, 60000)
	for i, chance in odds do
		check(near(chance, seen[i], 0.008), `toy {i} from {picked}: {chance} counted, {seen[i]} played`)
	end
	kept[#kept + 1] = odds[picked]
	print(`  pick {picked}, level {level}: keep {math.floor(odds[picked] * 1000 + 0.5) / 10}% (played {math.floor(seen[picked] * 1000 + 0.5) / 10}%), {math.floor(took * 1000)} ms`)
end
check(kept[1] < kept[2] and kept[2] < kept[3] and kept[3] < kept[4], "better dice keep the pick more often")

-- the dice go up one at a time, and every kind has one star
local function kinds(level: number): string
	local out = {}
	for i, die in Drift.dice(Economy, level) do
		out[i] = die.id
	end
	return table.concat(out, " ")
end
check(kinds(0) == "basic basic basic basic basic", kinds(0))
check(kinds(1) == "steel basic basic basic basic", kinds(1))
check(kinds(6) == "gold steel steel steel steel", kinds(6))
check(kinds(15) == "cosmic cosmic cosmic cosmic cosmic", kinds(15))
for _, die in Economy.Drift.dice do
	local stars = 0
	for _, face in die.faces do
		stars += if face == "star" then 1 else 0
	end
	check(#die.faces == 6 and stars == 1, die.id .. " has six faces and one star")
end

-- the specials come as often as said
local specials = Landing.specials(Economy)
local seen, rounds = { trait = 0, twin = 0, scramble = 0 }, 200000
for _ = 1, rounds do
	for _, card in Drift.roll(K, Economy, #pit, random, 0, pit[1]) do
		if seen[card.id] then
			seen[card.id] += 1
		end
	end
end
for id, chance in specials do
	check(near(seen[id] / rounds, chance, chance * 0.15), `{id}: {chance} said, {seen[id] / rounds} rolled`)
end

print(`landing: {passed} checks passed`)
