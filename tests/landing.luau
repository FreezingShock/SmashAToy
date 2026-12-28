-- lune run tests/landing            (from the game folder)
-- Where the claw's light stops: the chances on show add up, the server's draw keeps to them, and the way there goes
-- from toy to neighbor.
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
local Config, Economy, Claw, Drift = load("Config"), load("Economy"), load("Claw"), load("Drift")
local K, C = Config.Claw, Economy.Call

math.randomseed(7)
local function pit(rarity: number): { any }
	local out = {}
	for cell, spot in K.Cells do
		out[cell] = { id = "duck", x = spot[1], z = spot[2], yaw = 0, rarity = rarity }
	end
	return out
end

local near = Claw.beside(K)
for i, list in near do
	check(#list >= 2, `toy {i} has neighbors`)
	for _, j in list do
		check(table.find(near[j], i), "both ways")
	end
	for j, steps in Claw.steps(K, i) do
		check(if i == j then steps == 0 else steps >= 1 and steps <= 5, `toy {j} can be reached from {i}`)
		check((steps == 1) == (table.find(list, j) ~= nil), "one step is a neighbor")
	end
end

for luck = 0, 1, 0.25 do
	for called = 1, #K.Cells do
		local toys = pit(2)
		local shares, steps, total = Claw.call(K, Economy, toys, 2, called, luck), Claw.steps(K, called), 0
		for _, share in shares do
			total += share
		end
		check(math.abs(total - 1) < 1e-9, "the chances add up to 100%")
		for _, share in shares do
			check(share > 0 and math.abs(share * 1000 - math.round(share * 1000)) < 1e-6, "each is a whole number of tenths of a percent, so none is rounded on screen")
		end
		check(math.abs(shares[called] - (C.first + (C.best - C.first) * luck)) < 0.0006, "the pick has what the dice give it")
		for i, a in shares do
			for j, b in shares do
				if i ~= called and j ~= called and steps[i] < steps[j] then
					check(a > b, "a nearer toy is likelier than one further off")
				end
			end
		end
		-- one above the machine's rarity comes up less often, picked or not
		toys[called].rarity = 3
		check(math.abs(Claw.call(K, Economy, toys, 2, called, luck)[called] - shares[called] * C.rare) < 0.0006, "a rarer pick is harder to get")
		toys[called].rarity = 2
		local other = near[called][1]
		toys[other].rarity = 3
		check(Claw.call(K, Economy, toys, 2, called, luck)[other] < shares[other], "and a rarer neighbor as well")
	end
end

-- the server's own draw comes out as said
do
	local toys, rounds = pit(1), 200000
	local shares, seen = Claw.call(K, Economy, toys, 1, 8, 0.5), table.create(#K.Cells, 0)
	for _ = 1, rounds do
		seen[Claw.lit(shares, math.random())] += 1
	end
	for i, share in shares do
		check(math.abs(seen[i] - share * rounds) < 5 * math.sqrt(share * rounds), `toy {i}: {share} said, {seen[i] / rounds} drawn`)
	end
end

-- the way there
for from = 1, #K.Cells do
	for to = 1, #K.Cells do
		local ways = {}
		for _ = 1, 10 do
			local path, at = Claw.wander(K, from, to, K.Chase.Hops, math.random), from
			check(#path == K.Chase.Hops and path[#path] == to, `from {from} it ends on {to}`)
			for _, next_ in path do
				check(table.find(near[at], next_), "each hop goes to a neighbor")
				at = next_
			end
			ways[table.concat(path, " ")] = true
		end
		local count = 0
		for _ in ways do
			count += 1
		end
		check(count > 5, "and it is never the same way twice in a row")
	end
end
local hops = Claw.hops(K)
check(math.abs(hops[#hops] - K.Chase.Time) < 1e-9, "the light stops on time")
for i = 3, #hops do
	check(hops[i] - hops[i - 1] > hops[i - 1] - hops[i - 2], "slower and slower")
end

-- the star specials come as often as said
local five = { kind = 1, worn = 1, count = 5 }
local seen, rounds = { trait = 0, twin = 0 }, 200000
for _ = 1, rounds do
	for _, card in Drift.roll(K, Economy, #K.Cells, math.random, five) do
		if seen[card.id] then
			seen[card.id] += 1
		end
	end
end
local specials = Drift.specials(Economy, five) :: any
for id, count in seen do
	check(math.abs(count / rounds - specials[id]) < specials[id] * 0.15, `{id}: {specials[id]} said, {count / rounds} rolled`)
end

print(`landing: {passed} checks passed`)
