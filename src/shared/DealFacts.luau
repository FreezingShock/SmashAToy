-- What a thing in the Robux shop gives, as short facts: a picture, an amount, and a word or two ("x2" "coins").
-- Worked out from the perk or the contents the server really gives, so the words can't promise anything else.
-- Every screen of the shop reads them from here. Pure; hues are faces in Theme, icons are names in Icons.
local Store = require(script.Parent.Store)
local Traits = require(script.Parent.Traits)

local DealFacts = {}

export type Fact = { icon: string, amount: string, what: string, hue: string }
-- a panel with a small heading over a big value, as BookParts.benefit draws it
export type Panel = { label: string, value: string, icon: string, hue: string }

-- 1 more is twice as much, 0.25 more is a quarter extra
local function more(extra: number): string
	return if extra >= 1 and extra % 1 == 0 then `x{math.floor(extra) + 1}` else `+{math.floor(extra * 100 + 0.5)}%`
end

local function percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

local function comma(n: number): string
	local text, count = tostring(math.floor(n + 0.5)), 0
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

-- in the order they are shown; a boost has the same perks as a pass
local function perks(perk: { [string]: number }): { Fact }
	local out: { Fact } = {}
	local function add(icon: string, amount: string, what: string, hue: string)
		table.insert(out, { icon = icon, amount = amount, what = what, hue = hue })
	end
	if perk.sell then
		add("coins", more(perk.sell), "coins", "yellow")
	end
	if perk.power then
		add("power", more(perk.power), "power", "red")
	end
	if perk.luck then
		add("potion_luck", more(perk.luck), "traits", "lime")
		add("luck", more(perk.luck), "rarer toys", "lime")
	end
	if perk.recharge then
		add("timer", percent(1 - perk.recharge), "faster", "pink")
	end
	if perk.reach then
		add("magnet", `x{perk.reach}`, "reach", "cyan")
	end
	if perk.confetti then
		add("gift", "Confetti", "", "pink")
	end
	if perk.rainbow then
		add("rainbow", "Rainbow", "claw", "cyan")
	end
	if perk.anywhere then
		add("teleport", "Play", "anywhere", "violet")
	end
	if perk.instant then
		add("sell_instantly", "Auto", "sell", "lime")
	end
	return out
end

local function charge(content: any, alone: boolean): { Fact }
	local count = content.count or 1
	local item = Store.get(Store.Charges[content.charge].item) :: any
	local function one(what: string): Fact
		return { icon = item.icon, amount = tostring(count), what = if count == 1 then what elseif what == "Frenzy" then "Frenzies" else what .. "s", hue = item.hue }
	end
	if content.charge == "nuke" then
		return { one("bomb") }
	elseif content.charge == "confetti" then
		return { one("pop") }
	elseif alone and count == 1 then
		return {
			{ icon = "timer", amount = "x2", what = "speed", hue = "violet" },
			{ icon = "coins", amount = more(Store.FrenzyValue), what = "coins", hue = "yellow" },
		}
	end
	return { one("Frenzy") }
end

-- The one or two amounts on a small card. The line under them is the item's `about`.
function DealFacts.short(item: any, contents: { any }): { Fact }
	if item.id == "unlimited_bag" then
		return { { icon = "blackhole", amount = "No limit", what = "", hue = "violet" } }
	elseif item.perk then
		return perks(item.perk)
	end
	local out: { Fact } = {}
	for _, content in contents do
		local list: { Fact }
		if content.coins then
			list = { { icon = "coins", amount = comma(content.coins), what = "coins", hue = "yellow" } }
		elseif content.tool then
			list = { { icon = content.tool, amount = Store.describe(content), what = "", hue = "orange" } }
		elseif content.charge then
			list = charge(content, #contents == 1)
		else
			list = perks(Store.Boosts[content.party or content.boost].perk)
		end
		for _, fact in list do
			table.insert(out, fact)
		end
	end
	return out
end

-- the amount and its word in one go
function DealFacts.say(fact: Fact): string
	return if fact.what == "" then fact.amount else `{fact.amount} {fact.what}`
end

-- One thing among several, on one panel: what it does is the value, how long or how it works the heading.
function DealFacts.panel(content: any): Panel
	if content.coins then
		return { label = "Coins", value = comma(content.coins), icon = "coins", hue = "yellow" }
	elseif content.tool then
		return { label = "New weapon", value = Store.describe(content), icon = Store.contentIcon(content), hue = "orange" }
	elseif content.charge then
		local count = content.count or 1
		local item = Store.get(Store.Charges[content.charge].item) :: any
		local fact = charge(content, false)[1]
		return {
			label = if content.charge == "nuke" then "Breaks whole toys" elseif content.charge == "frenzy" then `{Store.minutes(Store.FrenzySeconds / 60)}{if count > 1 then " each" else ""}`
				else "Everyone nearby sees",
			value = DealFacts.say(fact), icon = item.icon, hue = item.hue,
		}
	end
	local id = content.party or content.boost
	local item = Store.get(Store.Boosts[id].item) :: any
	local first = perks(Store.Boosts[id].perk)[1]
	return {
		label = `For {Store.minutes(content.minutes)}{if content.party then ", everyone" else ""}`,
		value = if id == "luck" then `{first.amount} luck` else DealFacts.say(first),
		icon = item.icon, hue = item.hue,
	}
end

local function lasts(text: string): Panel
	return { label = "Lasts", value = text, icon = "timer", hue = "cyan" }
end

-- One thing alone has the room to say all it does, a panel for each part.
local function alone(content: any): { Panel }
	if content.charge == "nuke" then
		local bombs = DealFacts.panel(content)
		bombs.label = "Mini Nuke"
		return { bombs, { label = "Each one breaks", value = "The whole toy", icon = "power", hue = "red" } }
	elseif content.charge == "frenzy" then
		local count = content.count or 1
		local out = {
			{ label = "Smash speed", value = "x2", icon = "power", hue = "red" },
			{ label = "Parts pay", value = more(Store.FrenzyValue), icon = "coins", hue = "yellow" },
			lasts(Store.minutes(Store.FrenzySeconds / 60) .. (if count > 1 then " each" else "")),
		}
		if count > 1 then
			table.insert(out, 1, { label = "You get", value = `{count} Frenzies`, icon = Store.contentIcon(content), hue = "violet" })
		end
		return out
	elseif not (content.boost or content.party) then
		return { DealFacts.panel(content) }
	end
	local perk = Store.Boosts[content.party or content.boost].perk
	local out: { Panel } = {}
	if perk.sell then
		table.insert(out, { label = "Every sale", value = `{more(perk.sell)} coins`, icon = "coins", hue = "yellow" })
	end
	if perk.power then
		table.insert(out, { label = "Every hit", value = `{more(perk.power)} power`, icon = "power", hue = "red" })
	end
	if perk.luck then
		table.insert(out, { label = "Toys with a trait", value = `{Traits.share(1 + perk.luck)}%, not {Traits.share(1)}%`, icon = "potion_luck", hue = "lime" })
		table.insert(out, { label = "Rarer toys", value = `{more(perk.luck)} as often`, icon = "luck", hue = "lime" })
	end
	table.insert(out, lasts(Store.minutes(content.minutes)))
	if content.party then
		table.insert(out, { label = "Works for", value = "Everyone here", icon = "friends", hue = "pink" })
	end
	return out
end

-- what a pass does, for good
local function pass(item: any): { Panel }
	local out: { Panel } = {}
	local function add(label: string, value: string, icon: string, hue: string)
		table.insert(out, { label = label, value = value, icon = icon, hue = hue })
	end
	local perk = item.perk or {}
	if perk.sell then
		add("Every sale", `{more(perk.sell)} coins`, "coins", "yellow")
	end
	if perk.power then
		add("Every hit", `{more(perk.power)} power`, "power", "red")
	end
	if perk.recharge then
		add("Big tools recharge", `{percent(1 - perk.recharge)} faster`, "timer", "pink")
	end
	if perk.reach then
		add("Pick-up range", `x{perk.reach}`, "magnet", "cyan")
	end
	if item.id == "vip" then
		add("Velvet Vault bag", "25% bigger", "bag", "violet")
	end
	if perk.sign then
		add(if perk.arch then "Arcade sign and arch" else "Arcade sign", "Golden", "trophy", "orange")
	end
	if perk.confetti then
		add("Every finished toy", "Confetti", "gift", "pink")
	end
	if perk.rainbow then
		add("Your claw", "Rainbow", "rainbow", "cyan")
	end
	if perk.anywhere then
		add("Play your machines", "Anywhere", "teleport", "violet")
	end
	if perk.instant then
		add("Walk up to a stand", "It sells", "sell_instantly", "lime")
	end
	if item.id == "unlimited_bag" then
		add("Your bag", "Never full", "blackhole", "violet")
	end
	add("Yours", "Forever", "star", "lime")
	return out
end

-- everything an item gives, for its own page, the big pop-up and the reveal after buying
function DealFacts.panels(item: any, contents: { any }): { Panel }
	if item.kind == "pass" then
		return pass(item)
	elseif #contents == 1 then
		return alone(contents[1])
	end
	local out: { Panel } = {}
	for _, content in contents do
		table.insert(out, DealFacts.panel(content))
	end
	return out
end

return DealFacts
