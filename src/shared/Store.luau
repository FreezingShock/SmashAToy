--!strict
-- The Robux shop: every pass, product, bundle and deal, what is in it and who can buy it.
-- Pure, so the server and the screens decide the same way. Roblox ids are in StoreIds.luau,
-- pictures come from art/shop by the same id. Rules behind it: docs/reference/shop.md.
local Tools = require(script.Parent.Tools)
local Traits = require(script.Parent.Traits)

local Store = {}

-- Coins can be spent on the claw machine, whose toys and traits are random, so Roblox counts coins sold
-- for Robux as a paid random item. Every outcome's percentage must be on screen before a play costs coins: anything
-- that breaks that has to turn this off again. Items without an id in StoreIds stay out of the open shop.
-- See docs/reference/shop.md.
Store.Open = true
-- Gifts are built but parked (Nate, 2026-12-23): no gift button shows and none is sold until this is true and the
-- products under StoreIds.gifts exist.
Store.Gifting = false

Store.Robux = utf8.char(0xE002) -- Roblox draws this character as the Robux sign

-- exactly one of: coins, a tool id, minutes of a boost (party = for everyone in the server), or a count of charges
export type Content = { coins: number?, charge: string?, count: number?, tool: string?, boost: string?, party: string?, minutes: number? }
export type Item = {
	id: string,
	kind: string, -- "pass" or "product"
	section: string, -- "passes", "coins", "boosts", "quick", "bundles", "first" or "hot"
	name: string,
	about: string,
	price: number, -- planned Robux price; the shop shows Roblox's own price once the id exists
	hue: string, -- a face in Theme
	icon: string, -- drawn until the art sheets are uploaded
	soon: boolean?, -- what it gives is not in the game yet
	hidden: boolean?, -- left off the shop's shelves
	perk: { [string]: number }?, -- see Store.perk
	contents: { Content }?,
	of: { { id: string, count: number } }?, -- a hot deal: other items, sold together for less
}

-- Roblox wants a luck item to say in numbers what it changes before it is bought. The ODDS window shows each trait's own.
local LUCK = `Double luck: {Traits.share(2)}% of new toys have a trait, not {Traits.share(1)}%, and every rarity above your machine's own comes twice as often`

-- what a boost does while its time runs. Time only runs while playing.
Store.Boosts = {
	double = { name = "Double Fizz", about = "Sales pay double", item = "boost_double", perk = { sell = 1 } },
	power = { name = "Power Pepper", about = "Hits break twice as much", item = "boost_power", perk = { power = 1 } },
	luck = { name = "Lucky Potion", about = LUCK, item = "boost_luck", perk = { luck = 1 } },
} :: { [string]: { name: string, about: string, item: string, perk: { [string]: number } } }
Store.BoostOrder = { "double", "power", "luck" }

-- things used once, from a button on the play screen (client/Boosts, server Features/Charges)
Store.Charges = {
	nuke = { name = "Mini Nuke", about = "Breaks the whole toy on your pad", item = "mini_nuke" },
	frenzy = { name = "Frenzy Now", about = "Two minutes: smash twice as fast, parts pay 50% more", item = "frenzy_now" },
	confetti = { name = "Confetti Pop", about = "Pop confetti that everyone nearby sees", item = "confetti_pop" },
} :: { [string]: { name: string, about: string, item: string } }
Store.FrenzyValue = 0.5 -- how much more the parts broken in a bought one are worth
Store.FrenzySeconds = 120 -- a bought Frenzy; an earned one starts at 6 (Economy.Upgrades.frenzy)
Store.ChargeOrder = { "nuke", "frenzy", "confetti" }

Store.Passes = {
	{ id = "double_coins", name = "Double Coins", about = "Every sale pays double, forever", price = 199, hue = "orange", icon = "double",
		perk = { sell = 1 } },
	{ id = "vip", name = "VIP Smasher", about = "+25% on every sale, +25% on every hit, the Velvet Vault bag and a golden Arcade sign and arch", price = 199, hue = "violet",
		icon = "trophy", perk = { sell = 0.25, power = 0.25, sign = 1, arch = 1 } },
	{ id = "titan_arms", name = "Titan Arms", about = "Every hit breaks 50% more", price = 149, hue = "red", icon = "power",
		perk = { power = 0.5 } },
	{ id = "quick_fuse", name = "Quick Fuse", about = "Big tools recharge 50% faster", price = 79, hue = "pink", icon = "timer",
		perk = { recharge = 0.5 } },
	{ id = "mega_magnet", name = "Mega Magnet", about = "Pick up parts from three times as far", price = 79, hue = "cyan",
		icon = "magnet", perk = { reach = 3 } },
	{ id = "confetti_smash", name = "Confetti Smash", about = "Every toy you finish bursts into confetti", price = 49, hue = "pink",
		icon = "gift", perk = { confetti = 1 } },
	{ id = "rainbow_claw", name = "Rainbow Claw", about = "Your claw changes color as it moves", price = 49, hue = "cyan",
		icon = "rainbow", perk = { rainbow = 1 } },
	{ id = "roll_anywhere", name = "ROLL ANYWHERE", about = "Play your machines from wherever you stand", price = 49, hue = "violet",
		icon = "teleport", perk = { anywhere = 1 } },
	-- brings a bag instead of a perk (Bags.Special). 349 is a suggestion: it is not made on Roblox yet
	{ id = "unlimited_bag", name = "Infinite Black Hole", about = "A black hole on your back: a bag that never fills up", price = 349, hue = "violet", icon = "blackhole" },
	-- features that do not exist yet. The hidden ones have no date, so they stay off the page until they are built
	{ id = "auto_smash", name = "Auto Smash", about = "A little robot keeps hitting while you rest", price = 199, hue = "lime",
		icon = "machine", soon = true },
	{ id = "pocket_counter", name = "Pocket Counter", about = "Sell your parts from anywhere", price = 299, hue = "pink", icon = "deal", soon = true, hidden = true },
	{ id = "twin_claw", name = "Twin Claw", about = "Two claws, two toys, one play", price = 449, hue = "orange", icon = "claw", soon = true, hidden = true },
	{ id = "lucky_star", name = "Lucky Star", about = "Better odds for traits and sizes, always shown", price = 299, hue = "lime",
		icon = "luck", soon = true, hidden = true },
	{ id = "crew_boss", name = "Crew Boss", about = "Room for one more worker", price = 249, hue = "cyan", icon = "friends", soon = true, hidden = true },
	{ id = "penthouse", name = "Penthouse", about = "An extra floor for your Arcade", price = 349, hue = "violet", icon = "expand", soon = true, hidden = true },
	{ id = "jukebox", name = "Jukebox", about = "Pick the music in your Arcade", price = 49, hue = "orange", icon = "music", soon = true },
	{ id = "golden_tools", name = "Golden Tools", about = "All your tools, in gold", price = 149, hue = "yellow", icon = "hammer", soon = true, hidden = true },
	{ id = "pet_pal", name = "Pet Pal", about = "Two more pets can follow you", price = 249, hue = "lime", icon = "pet", soon = true, hidden = true },
	{ id = "toy_lab", name = "Toy Lab Pro", about = "More blocks and colors in the toy maker", price = 299, hue = "cyan", icon = "maker", soon = true, hidden = true },
}

local function coins(amount: number): { Content }
	return { { coins = amount } }
end

Store.Products = {
	coins = {
		{ id = "coins_0", name = "Handful of Coins", about = "", price = 25, hue = "yellow", icon = "coin", contents = coins(750) },
		{ id = "coins_1", name = "Pocket Change", about = "", price = 49, hue = "cyan", icon = "coin", contents = coins(1700) },
		{ id = "coins_2", name = "Coin Jar", about = "", price = 99, hue = "violet", icon = "coins", contents = coins(4000) },
		{ id = "coins_3", name = "Coin Bucket", about = "", price = 199, hue = "red", icon = "coins", contents = coins(10000) },
		{ id = "coins_4", name = "Greedy Chest", about = "", price = 399, hue = "orange", icon = "coin_bag", contents = coins(25000) },
		{ id = "coins_5", name = "Coin Vault", about = "", price = 799, hue = "cyan", icon = "coin_bag", contents = coins(60000) },
		{ id = "coins_6", name = "Coin Truck", about = "", price = 1499, hue = "pink", icon = "coin_bag", contents = coins(130000) },
	},
	boosts = {
		{ id = "boost_double", name = "Double Fizz", about = "Sales pay double", price = 29, hue = "yellow", icon = "double",
			contents = { { boost = "double", minutes = 30 } } },
		{ id = "boost_power", name = "Power Pepper", about = "Hits break twice as much", price = 29, hue = "red",
			icon = "potion_power", contents = { { boost = "power", minutes = 30 } } },
		{ id = "boost_luck", name = "Lucky Potion", about = LUCK, price = 59, hue = "lime", icon = "potion_luck",
			contents = { { boost = "luck", minutes = 30 } } },
		{ id = "boost_party", name = "Block Party", about = "Double sales for everyone on this server", price = 99, hue = "pink", icon = "music",
			contents = { { party = "double", minutes = 30 } } },
	},
	-- 4 to 49 Robux, first on the page. A charge is used once, whenever the player wants (Rules.give). The packs cost
	-- less than their parts, which are sold here all year.
	quick = {
		{ id = "confetti_pop", name = "Confetti Pop", about = "Three pops of confetti that everyone nearby sees", price = 4, hue = "pink", icon = "gift",
			contents = { { charge = "confetti", count = 3 } } },
		{ id = "loose_change", name = "Loose Change", about = "A few coins to finish an upgrade", price = 5, hue = "yellow", icon = "coin", contents = coins(120) },
		{ id = "fizz_sip", name = "Fizz Sip", about = "Sales pay double", price = 9, hue = "violet", icon = "double", contents = { { boost = "double", minutes = 8 } } },
		{ id = "pepper_bite", name = "Pepper Bite", about = "Hits break twice as much", price = 9, hue = "red", icon = "potion_power",
			contents = { { boost = "power", minutes = 8 } } },
		{ id = "smash_snack", name = "Smash Snack", about = "Double sales and double hits", price = 14, hue = "orange", icon = "treat",
			of = { { id = "fizz_sip", count = 1 }, { id = "pepper_bite", count = 1 } } },
		{ id = "frenzy_now", name = "Frenzy Now", about = "Two minutes: smash twice as fast, parts pay 50% more", price = 15, hue = "violet", icon = "power",
			contents = { { charge = "frenzy", count = 1 } } },
		{ id = "mini_nuke", name = "Mini Nuke", about = "Breaks the whole toy on your pad, three times", price = 19, hue = "orange", icon = "nuke",
			contents = { { charge = "nuke", count = 3 } } },
		{ id = "boom_combo", name = "Boom Combo", about = "Three bombs and a two minute Frenzy", price = 29, hue = "red", icon = "dynamite",
			of = { { id = "mini_nuke", count = 1 }, { id = "frenzy_now", count = 1 } } },
		{ id = "frenzy_three", name = "Frenzy Trio", about = "Three Frenzies, two minutes each", price = 39, hue = "violet", icon = "power",
			of = { { id = "frenzy_now", count = 3 } } },
		{ id = "nuke_three", name = "Nuke Trio", about = "Nine bombs for later", price = 49, hue = "lime", icon = "nuke",
			of = { { id = "mini_nuke", count = 3 } } },
	},
	bundles = {
		{ id = "boost_buffet", name = "Boost Buffet", about = "Double sales, double hits and double luck", price = 99, hue = "red", icon = "power",
			contents = { { boost = "double", minutes = 60 }, { boost = "power", minutes = 60 }, { boost = "luck", minutes = 30 } } },
		{ id = "gadget_crate", name = "Gadget Crate", about = "Slice it, then zap it, then go wild", price = 99, hue = "cyan", icon = "zapper",
			contents = { { tool = "saw" }, { tool = "zapper" }, { boost = "power", minutes = 30 }, { charge = "frenzy", count = 1 } } },
		{ id = "arcade_starter", name = "Arcade Starter", about = "A good first shelf", price = 99, hue = "cyan", icon = "machine",
			contents = { { tool = "bat" }, { tool = "blaster" }, { coins = 3500 }, { boost = "double", minutes = 30 } } },
		{ id = "boom_box", name = "Boom Box", about = "Loud, then louder", price = 199, hue = "violet", icon = "dynamite",
			contents = { { tool = "dynamite" }, { tool = "rocket" }, { coins = 7500 }, { charge = "nuke", count = 3 } } },
		{ id = "big_bang", name = "Big Bang", about = "One very large hole", price = 399, hue = "lime", icon = "nuke",
			contents = { { tool = "nuke" }, { coins = 20000 }, { boost = "power", minutes = 60 }, { charge = "frenzy", count = 3 } } },
		{ id = "arcade_mogul", name = "Arcade Mogul", about = "The good stuff, all of it", price = 799, hue = "yellow", icon = "trophy",
			contents = { { tool = "zapper" }, { tool = "rocket" }, { tool = "nuke" }, { coins = 50000 }, { boost = "double", minutes = 120 }, { boost = "power", minutes = 120 } } },
	},
	-- one of each per player, ever. No timer: they wait until you want them.
	first = {
		{ id = "first_smash", name = "First Smash Kit", about = "", price = 25, hue = "pink", icon = "gift",
			contents = { { tool = "drill" }, { coins = 1500 }, { boost = "double", minutes = 30 } } },
		{ id = "first_warmup", name = "Warm-Up Toast", about = "", price = 15, hue = "cyan", icon = "double",
			contents = { { boost = "double", minutes = 60 } } },
		{ id = "first_boom", name = "First Boom Kit", about = "", price = 79, hue = "red", icon = "dynamite", hidden = true,
			contents = { { tool = "dynamite" }, { coins = 3000 } } },
	},
	hot = {
		{ id = "hot_double", name = "Double Feature", about = "", price = 79, hue = "red", icon = "double",
			of = { { id = "boost_double", count = 4 } } },
		{ id = "hot_bucket", name = "Bucket Splash", about = "", price = 99, hue = "cyan", icon = "coins", of = { { id = "coins_3", count = 1 } } },
		{ id = "hot_power", name = "Power Hour and a Half", about = "", price = 59, hue = "orange", icon = "potion_power",
			of = { { id = "boost_power", count = 3 } } },
		{ id = "hot_vault", name = "Vault Day", about = "", price = 399, hue = "cyan", icon = "coin_bag", of = { { id = "coins_5", count = 1 } } },
		{ id = "hot_luck", name = "Clover Patch", about = "", price = 89, hue = "lime", icon = "potion_luck",
			of = { { id = "boost_luck", count = 2 } } },
		{ id = "hot_boom_box", name = "Boom Box, Extra Hot", about = "", price = 149, hue = "red", icon = "dynamite",
			of = { { id = "boom_box", count = 1 } } },
		{ id = "hot_combo", name = "Combo Meal", about = "", price = 79, hue = "yellow", icon = "power",
			of = { { id = "boost_double", count = 2 }, { id = "boost_power", count = 2 } } },
		{ id = "hot_party", name = "Party All Night", about = "", price = 149, hue = "pink", icon = "music",
			of = { { id = "boost_party", count = 2 } } },
	},
}

local byId: { [string]: Item } = {}
Store.All = {} :: { Item }
local function register(list: { any }, kind: string, section: string)
	for _, item in list do
		item.kind, item.section = kind, section
		byId[item.id] = item
		table.insert(Store.All, item)
	end
end
register(Store.Passes, "pass", "passes")
for _, section in { "quick", "coins", "boosts", "bundles", "first", "hot" } do
	register((Store.Products :: any)[section], "product", section)
end

function Store.get(id: any): Item?
	return byId[id]
end

-- hot deals ---------------------------------------------------------------------
-- Two at a time, changing on Mondays, each back after the others had their turn. A deal is a real
-- discount: its items sell at their normal price every week, and the deal is gone for three weeks.

local WEEK = 7 * 24 * 3600
local FIRST_MONDAY = 345600 + 15 * 3600 -- Monday 5 January 1970, 15:00 UTC
Store.HotAtOnce = 2

function Store.hotDeals(now: number): ({ Item }, number)
	local week = math.floor((now - FIRST_MONDAY) / WEEK)
	local list = Store.Products.hot
	local out = {}
	for i = 1, Store.HotAtOnce do
		table.insert(out, (list :: any)[(week * Store.HotAtOnce + i - 1) % #list + 1])
	end
	return out, FIRST_MONDAY + (week + 1) * WEEK
end

-- "6 days", "20 hours": plain words, no ticking clock
function Store.timeLeft(seconds: number): string
	local hours = math.max(1, math.ceil(seconds / 3600))
	if hours >= 48 then
		return `{math.floor(hours / 24)} days`
	end
	return if hours == 1 then "1 hour" else `{hours} hours`
end

function Store.minutes(minutes: number): string
	if minutes < 60 then
		return `{math.floor(minutes)} min`
	end
	local hours = math.floor(minutes / 60)
	local rest = math.floor(minutes % 60)
	return if rest > 0 then `{hours} h {rest} min` elseif hours == 1 then "1 hour" else `{hours} hours`
end

-- deals grow with the player -----------------------------------------------------
-- Robux prices never change with progress. What grows is the coins inside, by the most the player has
-- ever earned from playing, so it can only go up: nobody gets less than the shop showed.

-- The two numbers keep a pack worth about the same minutes of play from the second machine to Divine
-- (design/pack_minutes.py). Growing any slower, a pack was worth seconds by Legendary.
local GROWS_FROM = 500 -- coins earned before anything grows
local GROWTH = 0.7
Store.Scales = { 1, 1.5, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30, 40, 50, 60, 80, 100, 125, 150, 200, 250, 300, 400, 500, 600, 800, 1000 }

-- coins to have earned before the coins inside are `scale` times as many
function Store.earnedFor(scale: number): number
	if scale <= 1 then
		return 0
	end
	local exact = GROWS_FROM * scale ^ (1 / GROWTH)
	local step = 10 ^ (math.floor(math.log10(exact)) - 1) -- two leading digits, easy to read
	return math.ceil(exact / step - 1e-6) * step
end

-- how many times the coins in this player's deals are the listed ones, and the next step up if any
function Store.scale(earned: number): (number, number?)
	local now, following = 1, nil
	for _, scale in Store.Scales do
		if earned < Store.earnedFor(scale) then
			following = scale
			break
		end
		now = scale
	end
	return now, following
end

-- what is inside ------------------------------------------------------------------

-- a tool the buyer already owns turns into this much Double Fizz instead
local function insteadOf(cost: number): number
	return if cost >= 10000 then 120 elseif cost >= 3000 then 60 else 30
end

-- What this buyer gets, with owned tools already swapped and equal things added up.
-- `swapped` names the tools that were replaced, so the shop can say so before they pay.
-- `scale` is Store.scale of the player it is for. `gift` leaves out the doubled first pack.
function Store.contents(item: Item, tools: { [string]: boolean }, purchases: { [string]: number }, scale: number?, gift: boolean?): ({ Content }, { string })
	local raw: { Content } = {}
	if item.of then
		for _, part in item.of do
			for _ = 1, part.count do
				for _, content in byId[part.id].contents or {} do
					table.insert(raw, content)
				end
			end
		end
	else
		for _, content in item.contents or {} do
			table.insert(raw, content)
		end
	end
	local out: { Content }, swapped: { string } = {}, {}
	local function add(key: string, id: any, amount: number)
		for _, content in out do
			local entry = content :: any
			if entry[key] == id and key ~= "coins" then
				entry.minutes += amount
				return
			elseif key == "coins" and entry.coins then
				entry.coins += amount
				return
			end
		end
		if key == "coins" then
			table.insert(out, { coins = amount })
		else
			table.insert(out, { [key] = id, minutes = amount } :: any)
		end
	end
	for _, content in raw do
		if content.coins then
			add("coins", nil, math.floor(content.coins * (scale or 1) + 0.5) * (if not gift and Store.firstDoubles(item, purchases) then 2 else 1))
		elseif content.tool then
			local tool = Tools.get(content.tool)
			if tool and tool.cost > 0 and not tools[tool.id] then
				table.insert(out, { tool = tool.id })
			elseif tool then
				add("boost", "double", insteadOf(tool.cost))
				table.insert(swapped, tool.name)
			end
		elseif content.boost then
			add("boost", content.boost, content.minutes or 0)
		elseif content.party then
			add("party", content.party, content.minutes or 0)
		elseif content.charge then
			local held: Content? = nil
			for _, one in out do
				held = if one.charge == content.charge then one else held
			end
			if held then
				held.count = (held.count or 1) + (content.count or 1)
			else
				table.insert(out, { charge = content.charge, count = content.count or 1 })
			end
		end
	end
	return out, swapped
end

-- the first time a player buys each coin pack, it holds twice as much
function Store.firstDoubles(item: Item, purchases: { [string]: number }): boolean
	return item.section == "coins" and (purchases[item.id] or 0) == 0
end

local function comma(n: number): string
	local text = tostring(math.floor(n + 0.5))
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

-- how much of a charge: "3 uses", and for a Frenzy how long it runs
function Store.uses(content: Content): string
	local count = content.count or 1
	if content.charge == "frenzy" then
		local each = Store.minutes(Store.FrenzySeconds / 60)
		return if count == 1 then each else `{count} x {each}`
	end
	return if count == 1 then "1 use" else `{count} uses`
end

function Store.describe(content: Content): string
	if content.coins then
		return `{comma(content.coins)} coins`
	elseif content.tool then
		local tool = Tools.get(content.tool)
		return if tool then tool.name else content.tool
	elseif content.charge then
		return `{Store.Charges[content.charge].name}: {Store.uses(content)}`
	elseif content.party then
		return `{Store.minutes(content.minutes or 0)} of {Store.Boosts[content.party].name} for everyone`
	end
	return `{Store.minutes(content.minutes or 0)} of {Store.Boosts[content.boost or "double"].name}`
end

-- the picture of one thing inside, by icon name
function Store.contentIcon(content: Content): string
	if content.coins then
		return "coins"
	elseif content.tool then
		return content.tool
	end
	if content.charge then
		return byId[Store.Charges[content.charge].item].icon
	end
	local boost = Store.Boosts[content.party or content.boost or "double"]
	return byId[boost.item].icon
end

-- prices ----------------------------------------------------------------------------

-- What the same things cost one by one, or nil when some of it is not sold by itself.
-- `priceOf` gives the price the player sees, so a saving is never worked out from a number they can't pay.
function Store.separately(item: Item, priceOf: (Item) -> number): number?
	if item.of then
		local sum = 0
		for _, part in item.of do
			sum += priceOf(byId[part.id]) * part.count
		end
		return sum
	end
	if item.section ~= "bundles" then
		return nil
	end
	local sum = 0
	for _, content in item.contents or {} do
		local single = content.boost and byId[Store.Boosts[content.boost].item]
		if not single or single.soon then
			return nil
		end
		sum += priceOf(single) * (content.minutes or 0) / ((single.contents :: any)[1].minutes)
	end
	return sum
end

-- whole percent saved, rounded down; 0 when it is not cheaper
function Store.saving(item: Item, price: number, priceOf: (Item) -> number): number
	local full = Store.separately(item, priceOf)
	return if full and full > price then math.floor((1 - price / full) * 100 + 1e-6) else 0
end

-- who can buy what --------------------------------------------------------------------

export type Buyer = {
	passes: { [string]: boolean }, -- passes that work for them now
	trials: { [string]: boolean }?, -- those of them that are only a free trial, so still for sale
	purchases: { [string]: number }, -- how often each product was bought
	restricted: boolean, -- Roblox does not allow this player paid random items
	testing: boolean, -- a Studio play test: anything finished can be tried for free
}

local function holds(item: Item, wanted: (Content) -> boolean): boolean
	for _, content in item.contents or {} do
		if wanted(content) then
			return true
		end
	end
	for _, part in item.of or {} do
		if holds(byId[part.id], wanted) then
			return true
		end
	end
	return false
end

function Store.holdsCoins(item: Item): boolean
	return holds(item, function(content)
		return content.coins ~= nil
	end)
end

function Store.holdsLuck(item: Item): boolean
	return holds(item, function(content)
		return content.boost == "luck"
	end)
end

-- what Roblox counts as a paid random item
local function random(item: Item): boolean
	return Store.holdsCoins(item) or Store.holdsLuck(item) or item.id == "lucky_star"
end

-- "ok", "owned", "gone" (one per player, or a deal that is not on), "hidden" or "soon"
function Store.status(item: Item, buyer: Buyer, ids: any, now: number): string
	if item.kind == "pass" and buyer.passes[item.id] and not (buyer.trials and buyer.trials[item.id]) then
		return "owned"
	end
	if item.section == "first" and (buyer.purchases[item.id] or 0) > 0 then
		return "gone"
	end
	if item.section == "hot" and not table.find((Store.hotDeals(now)), item) then
		return "gone"
	end
	if buyer.restricted and random(item) then
		return "hidden"
	end
	if item.soon then
		return "soon"
	end
	if buyer.testing then
		return "ok"
	end
	local id = if item.kind == "pass" then ids.passes[item.id] else ids.products[item.id]
	if not Store.Open then
		return "soon"
	elseif (id or 0) == 0 then
		return "hidden" -- finished, but not made on Roblox: nothing to press, so an open shop leaves it out
	end
	return "ok"
end

-- gifts ------------------------------------------------------------------------------------

-- What can be given to someone else. First-time deals are one per player, a party is for everyone anyway, and a
-- charge is for the toy in front of whoever buys it.
function Store.giftable(item: Item): boolean
	local first = (item.contents or (item.of and byId[item.of[1].id].contents) or {})[1]
	return item.section ~= "first" and not (first and (first.charge or first.party))
end

-- Whether `buyer` can give this at all: like Store.status, but owning the pass yourself is no reason not to.
function Store.giftStatus(item: Item, buyer: Buyer, ids: any, now: number): string
	if not Store.Gifting or not Store.giftable(item) then
		return "never"
	end
	local status = Store.status(item, { passes = {}, purchases = buyer.purchases, restricted = buyer.restricted, testing = buyer.testing }, ids, now)
	if status == "ok" and not buyer.testing and (ids.gifts[item.id] or 0) == 0 then
		return "soon"
	end
	return status
end

-- Whether this player can be given it: "ok", "owned", or "cannot" (Roblox does not allow them paid random items)
function Store.canReceive(item: Item, passes: { [string]: boolean }, restricted: boolean): string
	if item.kind == "pass" and passes[item.id] then
		return "owned"
	end
	return if restricted and random(item) then "cannot" else "ok"
end

-- A pass that turns out to be owned already is not lost: its price in Double Fizz time.
function Store.insteadOfPass(item: Item): Content
	local fizz = byId.boost_double :: any
	return { boost = "double", minutes = math.ceil(item.price / fizz.price) * fizz.contents[1].minutes }
end

-- the cart -----------------------------------------------------------------------------------

Store.CartMax = 8

-- What a whole cart gives, in order: a tool in two bundles is only new the first time.
-- Returns for each item its contents and the names of tools swapped.
function Store.cart(items: { Item }, tools: { [string]: boolean }, purchases: { [string]: number }, scale: number): { { contents: { Content }, swapped: { string } } }
	local have, out = table.clone(tools), {}
	for _, item in items do
		local contents, swapped = Store.contents(item, have, purchases, scale)
		for _, content in contents do
			if content.tool then
				have[content.tool] = true
			end
		end
		table.insert(out, { contents = contents, swapped = swapped })
	end
	return out
end

-- perks ---------------------------------------------------------------------------------

-- What passes and running boosts add up to. "sell" and "power" are added together, so two doubles
-- make triple, not four times. "recharge" is a share of the normal wait and "reach" a multiple.
function Store.perk(kind: string, passes: { [string]: boolean }, boosts: { [string]: number }): number
	local value = 1
	local function apply(perk: { [string]: number }?)
		local amount = perk and perk[kind]
		if amount then
			value = if kind == "recharge" or kind == "reach" then value * amount else value + amount
		end
	end
	for id, on in passes do
		local item = byId[id]
		if on and item and not item.soon then
			apply(item.perk)
		end
	end
	for id, seconds in boosts do
		if seconds > 0 and Store.Boosts[id] then
			apply(Store.Boosts[id].perk)
		end
	end
	return value
end

return Store
