-- lune run tests/numbers            (from the game folder)
-- How big numbers are written: Miner's Haven's letters, rounding down what you have and up what you pay.
local Arcade = require("./arcade")
local check, load = Arcade.check, Arcade.load

local Numbers = load("Numbers")

local function is(got: string, want: string)
	check(got == want, `{want}: {got}`)
end

is(Numbers.amount(0), "0")
is(Numbers.amount(999999), "999,999")
is(Numbers.amount(1e6), "1M")
is(Numbers.amount(1234567), "1.23M")
is(Numbers.amount(1234567, true), "1.24M")
is(Numbers.amount(2300000, true), "2.3M")
is(Numbers.amount(999999999), "999.9M")
is(Numbers.amount(999999999, true), "1B")
is(Numbers.amount(-2500000), "-2.5M")
is(Numbers.short(999), "999")
is(Numbers.short(2600), "2.6K")
is(Numbers.short(999999, true), "1M")
is(Numbers.plate(2450000, true), "2.5M")
is(Numbers.plate(340100000, true), "341M")
is(Numbers.commas(12345678), "12,345,678")
is(Numbers.commas(1e15), "1qd")
is(Numbers.amount(math.huge), "MAX")
-- every letter, at its own size
for i, suffix in Numbers.Suffixes do
	is(Numbers.short(10 ^ (i * 3)), "1" .. suffix)
	is(Numbers.short(25 * 10 ^ (i * 3)), "25" .. suffix)
end
check(#Numbers.Suffixes >= 100 and Numbers.Suffixes[100] == "NONONGNTL", "as far as Miner's Haven goes")

Arcade.done("numbers")
