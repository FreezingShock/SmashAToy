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

local GROWS = " Coins grow with your claw machine; the shop shows the exact amount."
local LUCK = "Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play."
local TEXT = {
	double_coins = "x2 coins on every sale. Yours forever.",
	vip = "+50% coins on every sale. +50% power on every hit. The Velvet Vault: a bag 25% bigger than your best one. A golden sign and arch for your Arcade. Yours forever.",
	titan_arms = "x2 power on every hit, with every tool. Yours forever.",
	quick_fuse = "Big tools recharge 70% faster. Yours forever.",
	mega_magnet = "x5 pick-up range for toy parts. Yours forever.",
	unlimited_bag = "A bag that never fills up. Yours forever.",
	sell_instantly = "Walk up to your sell counter or Rusty's cart and your whole bag sells by itself. No button to press. Yours forever.",
	confetti_smash = "Confetti on every toy you finish. Just for looks. Yours forever.",
	rainbow_claw = "A claw that changes color as it moves. Just for looks. Yours forever.",
	roll_anywhere = "Play your claw machine, Toy Drop, Toy Cannon and Worker Chute from anywhere. Each play still costs coins, a ticket, a capsule or a fuse. Yours forever.",
	confetti_pop = "10 confetti pops that everyone nearby sees. Use them any time.",
	loose_change = "A few coins to finish an upgrade.",
	frenzy_now = "3 minutes of x2 smash speed and +50% coins from parts. Start it any time.",
	mini_nuke = "5 bombs. Each breaks a whole toy. Use them any time.",
	boom_combo = "5 bombs that each break a whole toy, and one 3 minute Frenzy. Use them any time.",
	frenzy_three = "3 Frenzies, 3 minutes each: x2 smash speed and +50% coins from parts. Use them any time.",
	nuke_three = "15 bombs. Each breaks a whole toy. Use them any time.",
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
local BOOSTS = { double = "x2 coins on every sale", power = "x2 power on every hit" }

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
				elseif content.count == 1 then "a 3 minute Frenzy" else `{content.count} Frenzies of 3 minutes`)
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
