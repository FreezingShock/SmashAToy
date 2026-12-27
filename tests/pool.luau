-- The mixed pool's numbers: every level adds up, Nate's top odds, upgrades only make the good ones likelier.
local Mock = require("./mock")
local _, _, shared = Mock.loadProject(".")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Economy, Pool = load("Economy"), load("Pool")

local failures = 0
local function check(ok: boolean, what: string)
	if not ok then
		failures += 1
		print("FAIL " .. what)
	end
end

local last: { number }? = nil
for tier = 1, 7 do
	for stage = 1, 3 do
		for _, opts in { {}, { golden = true }, { luck = true }, { golden = true, luck = true } } :: { any } do
			local odds, sum = Pool.odds(Economy, tier, stage, opts), 0
			for _, percent in odds do
				sum += percent
				check(percent >= 0, `{tier}.{stage}: no chance is negative`)
			end
			check(math.abs(sum - 100) < 1e-6, `{tier}.{stage}: the chances add up to 100 ({sum})`)
		end
		local odds = Pool.odds(Economy, tier, stage)
		if last then
			local mine, before = 0, 0
			for rarity = 7, 2, -1 do
				mine += odds[rarity]
				before += last[rarity]
				check(mine >= before - 1e-9, `{tier}.{stage}: rarity {rarity} or better is no rarer than before`)
			end
		end
		last = odds
		check(Pool.price(Economy, tier, stage) > 0, "a play has a price")
	end
end
check(math.abs(Pool.odds(Economy, 1, 1)[7] - 1e-5) < 1e-12, "a Divine on Common I is 1 in 10,000,000")
check(math.abs(Pool.odds(Economy, 7, 1)[7] - 1) < 1e-9, "and 1 in 100 on Divine I")
check(Pool.odds(Economy, 7, 1, { golden = true })[5] < 1e-9, "a golden play has nothing low")
for stage = 1, 3 do -- nothing is below Common, so there golden has to give something else
	local usual, golden = Pool.odds(Economy, 1, stage), Pool.odds(Economy, 1, stage, { golden = true })
	for rarity = 2, 7 do
		check(math.abs(golden[rarity] - usual[rarity] * 2) < 1e-9, `golden Common {stage} doubles rarity {rarity}`)
	end
end
check(Pool.oneIn(0) == "0%" and Pool.said(0) == "0%", "what cannot come says 0%, not 1 in 1000T")
check(Pool.oneIn(0.75) == "1 in 1.3" and Pool.said(0.75) == "75%" and Pool.said(0.083) == "8.3%" and Pool.said(1 / 2000) == "1 in 2,000", "common chances are not 1 in 1")
check(Pool.oneIn(1 / 14) == "1 in 14" and Pool.oneIn(1 / 1249) == "1 in 1,250", "readable counts")
check(Pool.oneIn(1 / 2.14e6) == "1 in 2.1M", `millions ({Pool.oneIn(1 / 2.14e6)})`)
check(Pool.oneIn(1e-9) == "1 in 1B" and Pool.oneIn(1 / 999999999) == "1 in 1B" and Pool.oneIn(1 / 999999) == "1 in 1M" and Pool.oneIn(1e-12) == "1 in 1T",
	`the next letter is reached, never "1000M" ({Pool.oneIn(1e-9)}, {Pool.oneIn(1 / 999999999)})`)
check(Pool.ease(Economy, 2, 3) == 1 and Economy.ToyTiers[7].health * Pool.ease(Economy, 7, 1) < 900, "a lucky toy stays smashable")
local pools = { { "a" }, { "b" }, { "c" }, { "d" }, { "e" }, { "f" }, { "g" } }
check(Pool.missing(pools, { a = 1 }, 3) == 2, "the lowest rarity still missing")
check(Pool.missing(pools, { a = 1, b = 1, c = 1, d = 1, e = 1, f = 1 }, 7) == nil, "never a top toy")
check(Pool.rarity(Pool.odds(Economy, 1, 1), 0) == 1 and Pool.rarity(Pool.odds(Economy, 1, 1), 0.999999999) == 7, "rolls reach both ends")

if failures > 0 then
	error(`{failures} failed`)
end
print("pool ok")
