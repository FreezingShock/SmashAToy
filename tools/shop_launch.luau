-- lune run tools/shop_launch [sheet.json]     (from the game folder)
-- Every pass and product to make on Roblox, from Store.luau: writes the tables in docs/reference/shop-launch.md, and
-- with a file name the same list as JSON, for a page to work down. Run it after any change to the shop's items.
-- Descriptions leave coin amounts out: those grow with the player and are tuned often, and the shop shows them exactly.
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Mock = require("../tests/mock")

local DOC = "docs/reference/shop-launch.md"
local _, _, shared = Mock.loadProject(".")
local Store = Mock.require(shared:FindFirstChild("Store"))

local GROWS = " Coins grow with what your Arcade has earned; the shop shows the exact amount."
local LUCK = "Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play."
local TEXT = {
	double_coins = "Every sale pays double, forever.",
	vip = "Every sale pays 25% more, every hit breaks 25% more, and your Arcade gets a golden sign and arch. Forever.",
	titan_arms = "Every hit breaks 50% more, with every tool. Forever.",
	quick_fuse = "Big tools recharge 50% faster. Forever.",
	mega_magnet = "Pick up toy parts from three times as far. Forever.",
	unlimited_bag = "A black hole on your back: a bag that never fills up. Yours forever.",
	confetti_smash = "Every toy you finish bursts into confetti that everyone nearby can see. Just for looks.",
	rainbow_claw = "Your claw changes color as it moves. Just for looks.",
	roll_anywhere = "Play your claw machine, Toy Drop, Toy Cannon and Worker Chute from anywhere. You still need the coins, ticket, capsule or fuse for each play. Forever.",
	confetti_pop = "3 pops of confetti that everyone nearby can see. Use them whenever you like.",
	loose_change = "A few coins to finish an upgrade.",
	frenzy_now = "2 minutes of Frenzy: smash twice as fast, and parts pay 50% more. Start it whenever you like.",
	mini_nuke = "3 bombs. Each breaks the whole toy on your pad. Use them whenever you like.",
	boom_combo = "3 Mini Nuke bombs and one 2 minute Frenzy. Use them whenever you like.",
	frenzy_three = "3 Frenzies of 2 minutes each: smash twice as fast, and parts pay 50% more.",
	nuke_three = "9 bombs. Each breaks the whole toy on your pad.",
	coins_0 = "A handful of coins.",
	coins_1 = "A pocket full of coins.",
	coins_2 = "A jar full of coins.",
	coins_3 = "A bucket full of coins.",
	coins_4 = "A chest full of coins.",
	coins_5 = "A vault full of coins.",
	coins_6 = "A whole truck full of coins, the biggest pack there is.",
	hot_bucket = "A big bucket of coins.",
	hot_vault = "A whole vault of coins.",
}
local BOOSTS = { double = "every sale pays double", power = "every hit breaks twice as much" }

local function commas(parts: { string }): string
	if #parts < 2 then
		return parts[1]
	end
	return table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts]
end

local function describe(item: any): string
	local parts, coins, luck, kinds = {}, false, false, {}
	for _, content in Store.contents(item, {}, {}, 1) do
		if content.coins then
			coins = true
			table.insert(parts, "a pile of coins")
		elseif content.boost or content.party then
			local kind = content.boost or content.party
			luck = luck or kind == "luck"
			table.insert(kinds, kind)
			table.insert(parts, `{Store.minutes(content.minutes)} of {Store.Boosts[kind].name}{if content.party then " for everyone on the server" else ""}`)
		elseif content.charge then
			table.insert(parts, if content.charge == "nuke" then `{content.count} Mini Nuke bombs`
				elseif content.count == 1 then "a 2 minute Frenzy" else `{content.count} Frenzies of 2 minutes`)
		else
			table.insert(parts, "the " .. Store.describe(content))
		end
	end
	local text = TEXT[item.id]
	if not text then
		if item.kind == "pass" then
			text = item.about .. "."
		else
			text = commas(parts)
			text = string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2) .. "."
			local says = {}
			for _, kind in kinds do
				if BOOSTS[kind] and #parts == #kinds then
					table.insert(says, BOOSTS[kind])
				end
			end
			if #says > 0 then
				local line = commas(says)
				text ..= " " .. string.upper(string.sub(line, 1, 1)) .. string.sub(line, 2) .. "."
			end
		end
	end
	return text .. (if luck then " " .. LUCK else "") .. (if coins then GROWS else "")
end

local GROUPS = { pass = "Passes", quick = "Quick buys", boosts = "Boosts", coins = "Coin packs", bundles = "Bundles", first = "First-time deals", hot = "Hot deals" }
local out = {}
for _, item in Store.All do
	local coins, luck = false, false
	for _, content in if item.kind == "product" then Store.contents(item, {}, {}, 1) else {} do
		coins = coins or content.coins ~= nil
		luck = luck or content.boost == "luck"
	end
	table.insert(out, {
		id = item.id, name = item.name, price = item.price, kind = item.kind,
		group = GROUPS[if item.kind == "pass" then "pass" else item.section], text = describe(item),
		gift = Store.giftable(item), luck = luck, coins = coins,
		state = if item.soon then "later" elseif item.hidden then "hidden" elseif luck then "luck" else "make",
	})
end

local SAYS = { make = "yes", later = "no: not built yet", hidden = "no: not shown in the shop", luck = "yes" }
local function rows(kind: string): string
	local lines = { "| Id | Name | Robux | Description to paste | Make it now |", "|---|---|---|---|---|" }
	for _, item in out do
		if item.kind == kind then
			table.insert(lines, `| \`{item.id}\` | {item.name} | {item.price} | {item.text} | {SAYS[item.state]} |`)
		end
	end
	return table.concat(lines, "\n")
end
local doc = fs.readFile(DOC)
local head = string.sub(doc, 1, (string.find(doc, "### Passes", 1, true) :: number) - 1)
fs.writeFile(DOC, `{head}### Passes\n\n{rows("pass")}\n\n### Products\n\n{rows("product")}\n`)
if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", out))
end
print(`OK: {#out} items`)
