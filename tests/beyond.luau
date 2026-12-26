-- lune run tests/beyond     (from the game folder)
-- The rarities past Divine: what a Divine machine puts out, what waits for a rebirth, and that the
-- machines' own seven stay as they were.
local Mock = require("./mock")
local _, _, shared = Mock.loadProject(".")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Economy, Pool, Rarity, Odds = load("Economy"), load("Pool"), load("Rarity"), load("Odds")

local checks = 0
local function check(ok: boolean, what: string)
	checks += 1
	assert(ok, "FAILED: " .. what)
end

check(#Economy.ToyTiers == 7 and #Rarity.Order == 7, "the machines still have seven levels")
check(#Economy.Beyond == 8 and #Rarity.All == 15, "eight rarities past Divine")

local gates = { Astral = 0, Primal = 0, Abyssal = 0, Eternal = 1, Paradox = 2, Infinite = 3, Cosmic = 4, Singularity = 5 }
local last = Economy.ToyTiers[7]
for i, info in Economy.Beyond do
	check(info.rarity == Rarity.Beyond[i] and Rarity.All[7 + i] == info.rarity, `{info.rarity} is in order`)
	check(info.rebirths == gates[info.rarity], `{info.rarity} waits for rebirth {info.rebirths}`)
	check(info.value > last.value and info.health > last.health, `{info.rarity} is worth more and tougher`)
	check(Economy.toy(7 + i) == info, `{info.rarity} is found by its tier`)
	check(Economy.ToyBonus[info.rarity] ~= nil and Economy.CodexRewards.toys[info.rarity] ~= nil, `{info.rarity} has its rewards`)
	last = info
end

for _, rebirths in { 0, 1, 2, 3, 4, 5, 40 } do
	for tier = 1, 7 do
		for stage = 1, 3 do
			for _, opts in { {}, { golden = true }, { luck = true }, { golden = true, luck = true } } :: { any } do
				opts.rebirths = rebirths
				local sum = 0
				local odds = Pool.odds(Economy, tier, stage, opts)
				for rarity, percent in odds do
					check(percent >= 0, "no chance is negative")
					sum += percent
					if rarity > 7 then
						check(tier == 7, "only a Divine machine puts one out")
						check(rebirths >= Economy.Beyond[rarity - 7].rebirths, "and only once rebirthed enough")
					end
				end
				check(math.abs(sum - 100) < 1e-6, `{tier}.{stage}: the chances add up to 100 ({sum})`)
			end
		end
	end
	local odds = Pool.odds(Economy, 7, 1, { rebirths = rebirths })
	for i, info in Economy.Beyond do
		if rebirths >= info.rebirths then
			local oneIn = math.max(info.best, info.oneIn / 2 ^ rebirths)
			check(math.abs(odds[7 + i] - 100 / oneIn) < 1e-9, `{info.rarity} is one in {oneIn}`)
			check(i == 1 or odds[7 + i] < odds[6 + i], `{info.rarity} is rarer than the one below it`)
		else
			check(odds[7 + i] == nil, `{info.rarity} is not there yet`)
		end
	end
end

-- a rebirth never lowers a chance, and the last five start alike: one in 2,500 when they open
for i, info in Economy.Beyond do
	for rebirths = 0, 20 do
		check(Pool.beyond(info, rebirths + 1) <= Pool.beyond(info, rebirths), `{info.rarity} never gets rarer`)
	end
	check(info.rebirths == 0 or Pool.beyond(info, info.rebirths) == 2500, `{info.rarity} opens at one in 2,500`)
end

-- before a rebirth they are a small bonus on top; after five a Divine machine pays several times as much
for stage = 1, 3 do
	local function pay(rebirths: number): number
		local sum = 0
		for rarity, percent in Pool.odds(Economy, 7, stage, { rebirths = rebirths }) do
			sum += percent / 100 * Economy.toy(rarity).value
		end
		return sum
	end
	local divine = 0
	for rarity, percent in Pool.odds(Economy, 7, stage) do
		divine += percent / 100 * Economy.toy(rarity).value
	end
	check(pay(0) < divine * 1.08, `stage {stage}: the pay stays close before a rebirth ({pay(0)}, {divine})`)
	for rebirths = 1, 5 do
		check(pay(rebirths) > pay(rebirths - 1), `stage {stage}: rebirth {rebirths} pays more`)
	end
	check(pay(5) > divine * 3 and pay(5) < divine * 12, `stage {stage}: five rebirths pay several times as much ({pay(5)}, {divine})`)
end

local listed = 0
for _, line in Odds.rarities(7, 3, false, false, 5) do
	listed += 1
end
check(listed > 0, "the odds lines take rebirths")

print(`OK: {checks} rarities past Divine checks`)
