-- The "state" message carries only what changed: nothing may be lost on the way to the screen.
local Arcade = require("./arcade")

local check = Arcade.check
local StateDelta = Arcade.load("StateDelta")

local sent, held = {}, {}
local save = { won = { duck = 1 } } -- stands for a table straight out of the save
local function full(toy: any)
	return { coins = 5, won = save.won, toy = toy, tiers = { { rarity = "Common", toys = { { id = "duck" } } } } }
end

local first = StateDelta.pack(sent, full({ left = 1 }))
check(first and first.coins and first.won and first.toy and first.tiers, "the first message is whole")
check(StateDelta.merge({}, { coins = 5 }) == nil, "changes alone are no state")
check(first.whole, "and says so")
local state = StateDelta.merge(held, first)

check(StateDelta.pack(sent, full({ left = 1 })) == nil, "nothing changed, so nothing is sent")

local second = StateDelta.pack(sent, full({ left = 0.5 }))
check(second.toy.left == 0.5 and not second.tiers and not second.won and not second.coins, "only the toy goes")
local after = StateDelta.merge(held, second)
check(after ~= state and after.coins == 5 and after.toy.left == 0.5 and after.tiers, "the screen has the whole state")

save.won.duck = 2 -- the save changes in place
check(StateDelta.pack(sent, full({ left = 0.5 })).won.duck == 2, "a change inside a save table is seen")

local third = StateDelta.pack(sent, full(nil))
check(table.find(third.gone, "toy"), "a toy that is gone is said to be")
check(StateDelta.merge(held, third).toy == nil, "and the screen forgets it")
check(StateDelta.pack(sent, full({ left = 1 })).toy, "the next one is sent again")

print("state_delta: ok")
