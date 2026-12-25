-- lune run tests/deal_facts     (from the game folder)
-- The short facts the Robux shop shows (shared/DealFacts) against what the server really gives.
local Mock = require("./mock")
local _, _, shared = Mock.loadProject(".")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Store, Facts, Economy, Config, Traits = load("Store"), load("DealFacts"), load("Economy"), load("Config"), load("Traits")

local count = 0
local function check(ok: any, what: string)
	count += 1
	if not ok then
		error(what, 2)
	end
end
local function said(list: { any }): string
	local out = {}
	for _, one in list do
		table.insert(out, if one.amount then Facts.say(one) else `{one.label}: {one.value}`)
	end
	return table.concat(out, " | ")
end
local function short(id: string): string
	local item = Store.get(id)
	return said(Facts.short(item, (Store.contents(item, {}, { [id] = 1 }, 1))))
end
local function whole(id: string): string
	local item = Store.get(id)
	return said(Facts.panels(item, (Store.contents(item, {}, { [id] = 1 }, 1))))
end

for _, item in Store.All do
	if not item.soon and not item.hidden then
		local contents = Store.contents(item, {}, {}, 1)
		local facts, panels = Facts.short(item, contents), Facts.panels(item, contents)
		check(#panels > 0 and #panels <= 6, `{item.id} says what it gives, on six panels at most`)
		if item.section == "passes" or item.section == "quick" or item.section == "boosts" then
			check(#facts >= 1 and #facts <= 2, `{item.id} has one or two amounts on its card`)
			check(item.about ~= "" and #item.about <= 32, `{item.id}'s words are short: "{item.about}"`)
		end
		-- every perk of a pass has its own words
		local perks = 0
		for key in item.perk or {} do
			perks += if key == "arch" then 0 else 1 -- shares the sign's panel
		end
		check(item.kind ~= "pass" or #panels > perks, `{item.id} leaves none of its perks out`)
	end
end

check(short("double_coins") == "x2 coins" and Store.get("double_coins").perk.sell == 1, "double is x2")
check(short("vip") == "+25% coins | +25% power", "a quarter is +25%")
check(string.find(whole("vip"), "25%% bigger") and Economy.SpecialBags.vip == 1.25, "the VIP bag is as much bigger as it says")
check(whole("frenzy_now") == "Smash speed: x2 | Parts pay: +50% | Lasts: 2 min", "a Frenzy says all it does")
check(Config.Frenzy.Interval == 0.5 and Store.FrenzyValue == 0.5 and Store.FrenzySeconds == 120, "and does all it says")
check(string.find(whole("frenzy_three"), "3 Frenzies") and string.find(whole("frenzy_three"), "2 min each"), "three of them, each as long")
check(short("mini_nuke") == "3 bombs" and short("nuke_three") == "9 bombs", "bombs are counted")
-- Roblox: a luck item says in numbers what it changes, before it can be bought from its card
local odds = `{Traits.share(2)}%, not {Traits.share(1)}%`
check(string.find(Store.get("boost_luck").about, odds, 1, true) and string.find(whole("boost_luck"), odds, 1, true), "luck shows both chances")
check(whole("first_smash") == "New weapon: Pogo Driller | Coins: 1,500 | For 30 min: x2 coins", "a kit names each thing and how long")

print(`OK: {count} checks`)
