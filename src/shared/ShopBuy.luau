-- Pure: what a walk-in shop's stand offers a player, and what BUY MAX would buy. The client writes it on
-- the card and the price boards (client/ShopStands); the server does the same sums before it takes a coin
-- (Features/Upgrades.shop). `s` is the save, or the state the client holds.
local Bags = require(script.Parent.Bags)
local Builds = require(script.Parent.Builds)
local Economy = require(script.Parent.Economy)
local Rules = require(script.Parent.Rules)
local Tools = require(script.Parent.Tools)

local ShopBuy = {}

export type Press = {
	text: string,
	act: string?, -- "buy", "wear", "up", "max", "shop" (opens the Robux SHOP) or nil for a button that only says something
	item: string?, -- what "shop" opens, an id in shared/Store
	price: number?, -- what pressing it costs
	count: number?, -- how many things or levels
}
export type View = {
	price: number?, -- the big number on the card and on the price board
	status: string?, -- instead of a price: "OWNED", "LV 4", ...
	board: string?, -- what the price board says once it is yours, instead of the price of a level
	note: string, -- the line under it
	pass: string?, -- the Store item that sells it for Robux, while it is not theirs
	buy: Press?,
	max: Press?,
}

-- the weapons sold for coins, cheapest first
function ShopBuy.weapons(): { Tools.Tool }
	local list = {}
	for _, tool in Tools.List do
		if not tool.bare then
			table.insert(list, tool)
		end
	end
	table.sort(list, function(a, b)
		return a.cost < b.cost
	end)
	return list
end

-- the bag bought last: bags 1 to this number are owned
function ShopBuy.bagsOwned(s: any): number
	local bag = s.upgrades.bag
	return (if type(bag) == "table" then bag.level else bag) + 1
end

local function worn(s: any): number
	return if type(s.upgrades.bag) == "table" then s.bag else Rules.equippedBag(s)
end

local function copy(s: any): any
	return { coins = s.coins, tools = table.clone(s.tools), toolLevels = table.clone(s.toolLevels) }
end

local function step(s: any, id: string): Rules.Step
	return Rules.weaponStep(s, Economy, id)
end

-- as many levels as `coins` pay for, and what they cost; none when even one is too dear
local function levels(s: any, id: string, coins: number): (number, number)
	local at = step(s, id)
	local count, price = Rules.reach(coins, at, "all")
	if count == 0 or not price or price > coins then
		return 0, 0
	end
	return count, price
end

local function plural(n: number, word: string): string
	return `{n} {word}{if n == 1 then "" else "S"}`
end

local function weapon(s: any, id: string): View?
	local tool = Tools.get(id)
	if not tool then
		return nil
	end
	local coins = s.coins
	if not Rules.ownsTool(s, tool) then
		local buy: Press = { text = "BUY", act = "buy", price = tool.cost }
		local max: Press = { text = "BUY + LEVELS", act = "max", price = tool.cost, count = 0 }
		if tool.cost <= coins then
			local after = copy(s)
			Rules.addTool(after, id)
			local count, price = levels(after, id, coins - tool.cost)
			if count > 0 then
				max = { text = `BUY + {plural(count, "LEVEL")}`, act = "max", price = tool.cost + price, count = count }
			end
		end
		return { price = tool.cost, note = if tool.cost > coins then "NOT ENOUGH YET" else "NEW WEAPON", buy = buy, max = max }
	end
	local at = step(s, id)
	local level, price = at.level, at.cost(at.level)
	if not price or level >= at.max then
		return { status = "MAXED", note = "AS GOOD AS IT GETS", buy = { text = "MAXED" }, max = { text = "MAXED" } }
	end
	local count, total = levels(s, id, coins)
	return {
		price = price,
		board = if level > 0 then `LV {level}` else "OWNED",
		note = `YOU HAVE LEVEL {level}`,
		buy = { text = "UPGRADE", act = "up", price = price, count = 1 },
		max = { text = if count > 1 then `MAX + {plural(count, "LEVEL")}` else "MAX", act = "max", price = if count > 0 then total else price, count = count },
	}
end

-- the price of going from the bag owned last up to bag number `to`
local function bagCost(owned: number, to: number): number
	local total = 0
	for n = owned + 1, to do
		total += Economy.Upgrades.bag.cost[n - 1]
	end
	return total
end

-- the bags `coins` pay for, one after another, and what they cost
local function bagReach(owned: number, coins: number): (number, number)
	local count, total = 0, 0
	while owned + count < #Bags.List do
		local price = Economy.Upgrades.bag.cost[owned + count]
		if total + price > coins then
			break
		end
		total += price
		count += 1
	end
	return count, total
end

local function maxBags(s: any): Press
	local owned = ShopBuy.bagsOwned(s)
	if owned >= #Bags.List then
		return { text = "ALL OWNED" }
	end
	local count, total = bagReach(owned, s.coins)
	if count == 0 then
		return { text = `NEXT: {string.upper(Bags.List[owned + 1].name)}`, act = "max", price = Economy.Upgrades.bag.cost[owned], count = 0 }
	end
	return { text = `MAX: {plural(count, "BAG")}`, act = "max", price = total, count = count }
end

local function bag(s: any, id: string): View?
	for _, special in Bags.Special do
		if special.id == id then
			local mine = s.special ~= nil and s.special[id] ~= nil and s.special[id].owned
			local from = if special.from == "vip" then "VIP PASS" elseif special.from == "member" then "ROBLOX PLUS" else "GAME PASS"
		local get: Press = if special.pass then { text = "OPEN SHOP", act = "shop", item = special.pass } else { text = "MEMBERS ONLY" }
			return {
				status = if mine then "OWNED" else from,
				note = if mine then "YOURS" elseif special.pass then "SOLD FOR ROBUX" else "A MEMBERS' PERK",
				pass = if not mine then special.pass else nil,
				buy = if not mine then get elseif worn(s) == special.index then { text = "ON YOUR BACK" } else { text = "WEAR", act = "wear", count = special.index },
			}
		end
	end
	for n, one in Bags.List do
		if one.id ~= id then
			continue
		end
		local owned = ShopBuy.bagsOwned(s)
		local built = Builds.has(s, Builds.Gear.bag)
		if n <= owned then
			return {
				status = if worn(s) == n then "WEARING" else "OWNED",
				note = `HOLDS {one.capacity} PARTS`,
				buy = if worn(s) == n then { text = "ON YOUR BACK" } else { text = "WEAR", act = "wear", count = n },
				max = if built then maxBags(s) else { text = "BUILD BAGS FIRST" },
			}
		end
		local total = bagCost(owned, n)
		local skip = n - owned
		local most = maxBags(s)
		-- short of this one, what the coins do reach is other bags: say which is the last of them
		if (most.count or 0) > 0 and (most.count :: number) < skip then
			most.text = `UP TO {string.upper(Bags.List[owned + (most.count :: number)].name)}`
		end
		return {
			price = total,
			note = if not built then "BUILD BAGS FIRST" elseif skip == 1 then `HOLDS {one.capacity} PARTS` else `COMES WITH {plural(skip - 1, "MORE BAG")}`,
			buy = if not built then { text = "LOCKED" } else { text = if skip == 1 then "BUY" else `BUY {skip} BAGS`, act = "buy", price = total, count = skip },
			max = if built then most else { text = "BUILD BAGS FIRST" },
		}
	end
	return nil
end

-- what the stand of `id` shows, in the "tool" or "bag" shop
function ShopBuy.item(s: any, kind: string, id: string): View?
	local view = if kind == "tool" then weapon(s, id) else bag(s, id)
	-- two buttons that would do the same thing for the same coins are one
	if view and view.max and view.max.price == view.buy.price then
		view.max = nil
	end
	return view
end

-- the weapons BUY MAX takes, cheapest first, and what they cost
function ShopBuy.maxWeapons(s: any): ({ Tools.Tool }, number, number?)
	local list, total = {}, 0
	local cheapest: number? = nil
	for _, tool in ShopBuy.weapons() do
		if Rules.ownsTool(s, tool) then
			continue
		end
		cheapest = cheapest or tool.cost
		if total + tool.cost > s.coins then
			break
		end
		total += tool.cost
		table.insert(list, tool)
	end
	return list, total, cheapest
end

-- the BUY MAX station's card
function ShopBuy.station(s: any, kind: string): View
	if kind == "tool" then
		local list, total, cheapest = ShopBuy.maxWeapons(s)
		if not cheapest then
			return { status = "ALL OWNED", note = "EVERY WEAPON IS YOURS", buy = { text = "ALL OWNED" } }
		end
		local count = #list
		return {
			price = if count > 0 then total else cheapest,
			note = if count > 0 then `{plural(count, "WEAPON")} YOU CAN AFFORD` else "SAVE UP FOR THE NEXT ONE",
			buy = { text = if count > 0 then `BUY {plural(count, "WEAPON")}` else "BUY MAX", act = "max", price = if count > 0 then total else cheapest, count = count },
		}
	end
	local press = maxBags(s)
	if not press.act then
		return { status = "ALL OWNED", note = "EVERY BAG IS YOURS", buy = press }
	elseif not Builds.has(s, Builds.Gear.bag) then
		return { status = "LOCKED", note = "BUILD BAGS FIRST", buy = { text = "LOCKED" } }
	end
	local count = press.count or 0
	return {
		price = press.price,
		note = if count > 0 then `UP TO THE {string.upper(Bags.List[ShopBuy.bagsOwned(s) + count].name)}` else "SAVE UP FOR THE NEXT ONE",
		buy = { text = if count > 0 then `BUY {plural(count, "BAG")}` else "BUY MAX", act = "max", price = press.price, count = count },
	}
end

return ShopBuy
