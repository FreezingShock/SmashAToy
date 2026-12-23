-- What coin buttons say (Shared/BuyWords).
--   lune run tests/buy_words
local Mock = require("./mock")
local _, _, shared = Mock.loadProject(".")
local BuyWords = Mock.require(shared:FindFirstChild("BuyWords"))

local checks = 0
local function check(got: string, want: string)
	checks += 1
	assert(got == want, `expected {want}, got {got}`)
end

-- a weapon of 20 levels, 4 to a tier
check(BuyWords.levels(0, 1, 20), "BUY 1 LEVEL")
check(BuyWords.levels(1, 3, 20), "BUY 2 LEVELS")
check(BuyWords.levels(1, 4, 20), "BUY 1 TIER")
check(BuyWords.levels(3, 4, 20), "BUY 1 TIER")
check(BuyWords.levels(0, 8, 20), "BUY 2 TIERS")
check(BuyWords.levels(1, 9, 20), "BUY 2 TIERS + 1 LEVEL")
-- a claw of three stages a rarity, counted along its path from 1
check(BuyWords.stages(1, 2, 3), "BUY 1 STAGE")
check(BuyWords.stages(1, 3, 3), "BUY 2 STAGES")
check(BuyWords.stages(3, 4, 3), "BUY 1 TIER")
check(BuyWords.stages(2, 5, 3), "BUY 1 TIER + 1 STAGE")
check(BuyWords.stages(1, 9, 3), "BUY 2 TIERS + 2 STAGES")
-- all the way to the top, past a tier: no count that reads the same from two different starts
check(BuyWords.upTo(BuyWords.stages(2, 21, 3), true), "BUY ALL")
check(BuyWords.upTo(BuyWords.stages(19, 21, 3), true), "BUY 2 STAGES")
check(BuyWords.upTo(BuyWords.stages(1, 9, 3), false), "BUY 2 TIERS + 2 STAGES")

print(`buy words: {checks} checks passed`)
