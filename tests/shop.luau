-- lune run tests/shop           (from the game folder)
-- The Robux shop: the catalog, prices and deals, who may buy what, and real purchases on the mock engine.
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(5)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Store, StoreIds, DealSheet, Tools, Rules, Economy, IconSheet =
	load("Store"), load("StoreIds"), load("DealSheet"), load("Tools"), load("Rules"), load("Economy"), load("IconSheet")
local Theme = Mock.require(client:FindFirstChild("Theme"))

local function plain(item)
	return item.price
end

-- the catalog -------------------------------------------------------------------
do
	local seen, listed = {}, 0
	for _, item in Store.All do
		local id = item.id
		check(not seen[id], id .. " is listed once")
		seen[id] = true
		listed += 1
		check(item.name ~= "" and Theme.Faces[item.hue], id .. " has a name and a color")
		check(IconSheet.Icons[item.icon], id .. " has an icon to fall back on")
		check(DealSheet[id] and StoreIds.sheets[DealSheet[id][1]], id .. " has its own picture on a listed sheet")
		check(fs.isFile(`{root}/art/shop/products/{id}.png`), id .. " has a picture to upload with it")
		check(item.price % 1 == 0 and item.price > 0, id .. " costs whole Robux")
		if item.kind == "pass" then
			check(StoreIds.passes[id], id .. " has a place in StoreIds")
			check(item.soon ~= (item.perk ~= nil), id .. " either does something or is marked soon")
		else
			check(StoreIds.products[id], id .. " has a place in StoreIds")
			check(item.contents or item.of, id .. " holds something")
		end
		for _, content in item.contents or {} do
			check(not content.tool or (Tools.get(content.tool) and Tools.get(content.tool).cost > 0), id .. " holds a real tool")
			local boost = content.boost or content.party
			check(not boost or (Store.Boosts[boost] and content.minutes > 0), id .. " holds a real boost")
		end
		for _, part in item.of or {} do
			check(Store.get(part.id) and part.count >= 1, id .. " is made of real items")
		end
	end
	for _, group in { StoreIds.passes, StoreIds.products } do
		for id in group do
			check(seen[id], "StoreIds lists a real item: " .. id)
		end
	end
	local used: { [number]: string } = {}
	for group, ids in Mock.storeIds do
		for id, real in ids do
			check(real == 0 or not used[real], `{group}.{id} has an id of its own, not that of {used[real]}`)
			check(real == 0 or not (Store.get(id) :: any).soon, id .. " is only for sale once it is built")
			if real ~= 0 then
				used[real] = `{group}.{id}`
			end
		end
	end
	check(DealSheet.member, "the member banner has a picture")
	for i = 1, #StoreIds.sheets do
		check(fs.isFile(`{root}/art/shop/sheets/shop_{i}.png`), "sheet " .. i .. " exists")
	end
end

-- savings are real, for everyone -------------------------------------------------
for _, item in Store.Products.hot do
	check(Store.saving(item, item.price, plain) >= 10, item.id .. " is a real saving")
end
do
	local buffet = Store.get("boost_buffet")
	check(Store.separately(buffet, plain) == 2 * (29 + 29) + 2 * 59, "a bundle is compared with buying its boosts one by one")
	check(not Store.separately(Store.get("boom_box"), plain), "no made-up saving for things not sold by themselves")
	local big, small = Store.get("coins_6"), Store.get("coins_1")
	check(big.contents[1].income / big.price > small.contents[1].income / small.price, "bigger coin packs are better value")
	for i, item in Store.Products.coins do
		local before = Store.Products.coins[i - 1]
		check(not before or item.contents[1].income / item.price > before.contents[1].income / before.price, item.id .. " beats the pack below it")
	end
end

-- hot deals change on Mondays and all get a turn -------------------------------
do
	local monday = os.time({ year = 2026, month = 12, day = 21, hour = 15, min = 0, sec = 0 } :: any)
	local offset = monday % 86400 - 15 * 3600 -- os.time may read the date in local time
	monday -= offset
	local list, ends = Store.hotDeals(monday)
	check(#list == 2 and ends == monday + 7 * 86400, "two deals run from Monday to Monday")
	local same = Store.hotDeals(ends - 1)
	check(same[1] == list[1] and same[2] == list[2], "they stay the same all week")
	local count, seen = 0, {}
	for week = 0, 3 do
		for _, item in Store.hotDeals(monday + week * 7 * 86400) do
			check(not seen[item.id], "no deal returns before the others had a turn")
			seen[item.id] = true
			count += 1
		end
	end
	check(count == #Store.Products.hot, "every deal gets a week")
	check(Store.timeLeft(6 * 86400 + 60) == "6 days" and Store.timeLeft(3600 * 20) == "20 hours" and Store.timeLeft(5) == "1 hour",
		"time left reads in plain words")
end

-- what a buyer gets --------------------------------------------------------------
do
	local pack = Store.get("coins_1")
	local contents = Store.contents(pack, {}, {})
	check(contents[1].coins == 2 * Economy.price(1, 11), "the first coin pack is doubled")
	check(Store.contents(pack, {}, { coins_1 = 1 })[1].coins == Economy.price(1, 11), "only the first one")
	local gadget, swapped = Store.contents(Store.get("gadget_crate"), { saw = true }, {})
	check(#swapped == 1 and swapped[1] == Tools.get("saw").name, "an owned tool is swapped and named")
	local fizz = false
	for _, content in gadget do
		check(content.tool ~= "saw", "the owned tool is not given again")
		fizz = fizz or content.boost == "double"
	end
	check(fizz, "it becomes Double Fizz")
	local double = Store.contents(Store.get("hot_double"), {}, {})
	check(#double == 1 and double[1].minutes == 240, "four Double Fizz add up to four hours")
	for _, item in Store.All do
		for _, content in (Store.contents(item, {}, {})) do
			check(Store.describe(content) ~= "" and IconSheet.Icons[Store.contentIcon(content)], item.id .. " can be described and drawn")
		end
	end
end

-- who can buy what ---------------------------------------------------------------
do
	local now = 1.8e9
	local function status(id: string, change: { [string]: any }?, ids: any?): string
		local buyer = { passes = {}, purchases = {}, restricted = false, testing = false }
		for key, value in change or {} do
			buyer[key] = value
		end
		return Store.status(Store.get(id), buyer, ids or StoreIds, now)
	end
	local live = { passes = { vip = 1, lucky_star = 2 }, products = { boost_power = 3, coins_1 = 4, first_warmup = 5, first_smash = 6 } }
	check(Store.Open == true, "the shop is open: Nate said so on 2026-12-23")
	Store.Open = false
	check(status("vip", nil, live) == "soon" and status("coins_1", nil, live) == "soon", "nothing sells while the shop is closed")
	Store.Open = true
	local none = { passes = {}, products = {} }
	check(status("vip", nil, none) == "hidden" and status("boost_luck", nil, live) == "hidden" and status("vip", nil, live) == "ok", "what has no id yet is left out of an open shop")
	check(status("vip", { passes = { vip = true } }, live) == "owned", "an owned pass says so")
	check(status("lucky_star", nil, live) == "soon" and status("lucky_star", { testing = true }) == "soon", "an unfinished pass is never for sale")
	check(status("coins_1", nil, live) == "ok", "coins sell once the shop is open")
	check(status("coins_1", { testing = true }) == "ok", "a Studio test can try coins")
	check(status("coins_1", { restricted = true, testing = true }) == "hidden", "coins are hidden where random items are not allowed")
	check(status("first_smash", { restricted = true, testing = true }) == "hidden", "and so are bundles with coins")
	check(status("boost_power", { restricted = true }, live) == "ok", "plain boosts are not")
	check(status("first_warmup", { purchases = { first_warmup = 1 } }, live) == "gone", "a first-time deal is one per player")
	local on = Store.hotDeals(now)
	for _, item in Store.Products.hot do
		check((status(item.id, { testing = true }) == "gone") == (table.find(on, item) == nil), item.id .. " sells only in its week")
	end
end

-- perks and saving ----------------------------------------------------------------
do
	check(Store.perk("sell", {}, {}) == 1, "nothing changes without passes")
	check(Store.perk("sell", { double_coins = true }, { double = 5 }) == 3, "two doubles make triple")
	check(math.abs(Store.perk("recharge", { quick_fuse = true }, {}) - 0.3) < 1e-9, "Quick Fuse leaves three tenths of the wait")
	check(Store.perk("luck", {}, { luck = 5 }) == 2 and Store.perk("luck", {}, {}) == 1, "a Lucky Potion doubles")
	check(Store.perk("reach", { mega_magnet = true }, {}) == 5, "the magnet reaches five times as far")
	local data = Rules.newData()
	Rules.give(data, { coins = 500 })
	Rules.give(data, { tool = "bat" })
	Rules.give(data, { boost = "power", minutes = 2 })
	for i = 1, 400 do
		Rules.recordReceipt(data, "r" .. i)
	end
	data.purchases.coins_1 = 2
	local back = Rules.sanitize(data, Economy)
	check(back.coins == 500 and back.tools.bat and back.boosts.power == 120 and back.purchases.coins_1 == 2, "purchases survive a save")
	check(#back.receipts == 300 and back.receipts[300] == "r400", "the newest receipts are kept")
	local bad = Rules.sanitize({ purchases = { x = -1, y = "z" }, boosts = 4, receipts = { 7, "ok" } }, Economy)
	check(next(bad.purchases) == nil and next(bad.boosts) == nil and #bad.receipts == 1, "broken purchase data is dropped")
end

-- real purchases ----------------------------------------------------------------------
-- a few items have ids, as they will once they exist on Roblox; the rest are Studio tests
StoreIds.passes.titan_arms = 501
StoreIds.passes.vip = 502
StoreIds.passes.quick_fuse = 503
StoreIds.products.boost_power = 601
StoreIds.products.first_warmup = 603
Mock.account.passes[502] = true -- bought on an earlier visit
do -- the price Roblox says this player pays, never one worked out here
	local Prices = Mock.require(client:FindFirstChild("Prices"))
	local power, titan = Store.get("boost_power"), Store.get("titan_arms")
	check(Prices.of(power) == power.price and Prices.before(power) == nil and not Prices.lower(), "the planned price until Roblox answers")
	Mock.account.prices = { [601] = { PriceInRobux = 24, UserBasePriceInRobux = 29, PriceDiscountDetails = { { Type = "RobloxPlusSubscription", Percent = 20, AmountInRobux = 5 } } },
		[501] = { UserBasePriceInRobux = 149, PriceDiscountDetails = {} } }
	Prices.load("test", function() end)
	check(Prices.of(power) == 24 and Prices.before(power) == 29 and Prices.lower(), "a Roblox Plus price, and the one before it")
	check(Prices.sold(power) and Prices.sold(titan) == false, "and is known to be off sale")
	local DealCard = Mock.require(client:FindFirstChild("DealCard"))
	local view = { now = 0, store = { passes = {}, trials = {}, purchases = {}, restricted = false, testing = false } } :: any
	check(DealCard.status(titan, view) == "hidden" and DealCard.status(power, view) == "ok", "so an open shop leaves it out")
	view.store.passes = { titan_arms = true }
	check(DealCard.status(titan, view) == "owned", "but its owner still sees it")
	view.store.passes, view.store.testing = {}, true
	check(DealCard.status(titan, view) == "ok", "and Studio can still try it")
	Mock.account.prices[501] = { PriceInRobux = 0, UserBasePriceInRobux = 0, IsForSale = false }
	local zero = Mock.run(client:FindFirstChild("Prices"))
	zero.load("test", function() end)
	check(zero.of(titan) == 149 and zero.sold(titan) == false, "a price of 0 is never shown")
	Mock.account.prices[501] = { PriceInRobux = 149, IsForSale = true }
	local sold = Mock.run(client:FindFirstChild("Prices"))
	sold.load("test", function() end)
	check(sold.sold(titan) == true, "on sale")
	Mock.account.prices[501] = { UserBasePriceInRobux = 149, PriceDiscountDetails = {} }
	check(Prices.of(titan) == 149, "a pass that is not on sale has the planned price")

	-- the made-up discount for looking at it in Studio
	local storage = Mock.game:GetService("ReplicatedStorage")
	storage:SetAttribute("PlusTest", true)
	for _, studio in { true, false } do
		Mock.studio = studio
		local fresh = Mock.run(client:FindFirstChild("Prices"))
		fresh.load("test", function() end)
		check(fresh.of(titan) == (if studio then 134 else 149) and fresh.before(titan) == (if studio then 149 else nil), "PlusTest crosses out a price in Studio, never in a live server")
		check(fresh.of(power) == (if studio then 26 else 24), "worked out from the price before any real discount")
	end
	Mock.studio = true
	storage:SetAttribute("PlusTest", nil)
end

Mock.run(server)
local last: { [string]: any } = {}
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	last[kind] = if kind == "state" then Mock.state else payload or true
end)
local players = Mock.game:GetService("Players")
local market = Mock.game:GetService("MarketplaceService")
local player = Mock.Instance.new("Player")
player.Name = "Tester"
player.DisplayName = "Tester"
rawget(player, "_props").UserId = 42
local gui = Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = CF.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)

local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")

local function named(name: string)
	for _, d in gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
-- the green price on a card, which goes straight to Roblox's window
local function buyNow(id: string)
	local function tap(name: string)
		local button = named(name)
		check(button, `there is a {name} for {id}`)
		button.Activated:Fire()
		Mock.step(0.3)
	end
	-- the little cart and the card itself open the page, and ask for nothing
	local asked = #Mock.account.prompts
	for _, from in { "Cart_", "Deal_" } do
		tap(from .. id)
		check(named("ItemPage"), from .. id .. " opens the page")
		local loot = named("Loot")
		check(loot == nil or (loot:FindFirstChild("Heading") and not loot:FindFirstChild("Benefit_Lasts") and not loot:FindFirstChild("Benefit_Yours")),
			`{id}: YOU GET has its ribbon, and how long it lasts is said on it, not on a tile`)
		tap("PageBack")
		check(not named("ItemPage"), "BACK closes the page")
	end
	check(#Mock.account.prompts == asked, id .. ": looking asks for nothing")
	tap("Buy_" .. id)
	check(not named("ItemPage"), id .. " is bought without its page")
end
local function press(name: string)
	local button = named(name)
	check(button, "there is a " .. name)
	button.Activated:Fire()
	Mock.step(0.3)
end
local function texts(under: any): string
	local out = {}
	for _, d in under:GetDescendants() do
		if d.ClassName == "TextLabel" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end
local function shows(text: string): boolean
	return string.find(texts(gui), text, 1, true) ~= nil
end
local function state(): any
	Mock.step(0.3)
	return last.state
end
local function receipt(id: string, product: number): any
	-- the answer waits until the store has the goods, so run it as the engine does and let time pass
	local answer
	Mock.task.spawn(function()
		answer = rawget(market, "_props").ProcessReceipt({ PlayerId = 42, PurchaseId = id, ProductId = product })
	end)
	for _ = 1, 120 do
		if answer then
			break
		end
		Mock.step(0.25)
	end
	return answer
end
local Granted, Later = Enum.ProductPurchaseDecision.PurchaseGranted, Enum.ProductPurchaseDecision.NotProcessedYet

for _, d in gui:GetDescendants() do
	if d.ClassName == "TextButton" and string.find(texts(d), "^ | PLAY$") or d.Name == "Play" then
		d.Activated:Fire()
		break
	end
end

-- two menus: SHOP is paid with Robux and UPGRADES with coins, and neither holds a part of the other
local ROBUX, COINS = { "quick", "deals", "first", "bundles", "passes", "boosts", "coins" }, { "tools", "gear" }
-- what was bought has its reveal over everything (tests/reveal.luau)
local function dismiss()
	Mock.step(0.5)
	for _ = 1, 60 do
		local reveal = named("Opening")
		if not reveal then
			return
		end
		reveal:FindFirstChild("Dark").Activated:Fire()
		Mock.step(0.5)
	end
	error("a reveal never ends")
end
local function menu(name: string)
	dismiss()
	press("Side_" .. name)
	Mock.step(1.5) -- the shop fills in a row a frame
	for _, section in ROBUX do
		check((named("Section_" .. section) ~= nil) == (name == "shop"), `{section} belongs in the shop, not in {name}`)
	end
	for _, section in COINS do
		check((named("Section_" .. section) ~= nil) == (name == "upgrades"), `{section} belongs in upgrades, not in {name}`)
	end
end

menu("shop")
check(named("Section_deals") and shows("HOT DEALS") and shows("FIRST TIME DEALS"), "the shop opens on the deals")
for _, item in Store.hotDeals(Mock.now) do
	check(named("Deal_" .. item.id), item.id .. " is on show this week")
end
check(shows("ONE PER PLAYER") and shows("SAVE "), "deals say what is special about them")

-- colored words: tags are closed, and never shown as they are written
local function tagsAreFine(where: string)
	for _, d in gui:GetDescendants() do
		if d.ClassName == "TextLabel" and d.Text and string.find(d.Text, "<", 1, true) then
			local _, opened = string.gsub(d.Text, "<%a", "")
			local _, closed = string.gsub(d.Text, "</%a", "")
			check(d.RichText and opened == closed, `{where} writes its colors well: {d.Text}`)
		end
	end
end
tagsAreFine("deals")

-- every section draws, with every item that belongs in it
for section, list in { passes = Store.Passes, coins = Store.Products.coins, boosts = Store.Products.boosts, bundles = Store.Products.bundles } do
	press("Section_" .. section)
	for _, item in list do
		check((named("Deal_" .. item.id) ~= nil) == not item.hidden, item.id .. " is in its section unless hidden")
	end
	tagsAreFine(section)
end
press("Section_passes")
check(shows("COMING SOON"), "unfinished passes are marked")
check(string.find(texts(named("Deal_vip")), "YOURS"), "a pass from an earlier visit is recognized")
check(state().store.passes.vip, "the server knows it too")

-- a pass: only Roblox's own answer counts, not the event a cheater can fake
buyNow("titan_arms")
check(#Mock.account.prompts == 1 and Mock.account.prompts[1].id == 501, "Roblox's own window opens for a pass")
market.PromptGamePassPurchaseFinished:Fire(player, 501, true)
Mock.step(1)
check(not state().store.passes.titan_arms, "a faked purchase gives nothing")
Mock.account.passes[501] = true
Mock.step(3)
check(state().store.passes.titan_arms and named("Opening") and shows("Titan Arms"), "the pass works as soon as Roblox confirms it")

-- a free trial, started in Roblox's own shop: works at once, stays for sale, ends by itself and is never saved
Mock.account.passes[503] = "trial"
market.PromptGamePassPurchaseFinished:Fire(player, 503, true)
Mock.step(2)
check(state().store.passes.quick_fuse and state().store.trials.quick_fuse, "a trial gives the perk")
press("Section_passes")
check(not string.find(texts(named("Deal_quick_fuse")), "YOURS"), "and the pass can still be bought: " .. texts(named("Deal_quick_fuse")))
Mock.account.passes[503] = nil
Mock.step(31)
check(not state().store.passes.quick_fuse and not state().store.trials.quick_fuse, "the perk goes when the trial ends")
Mock.account.passes[503] = "trial"
market.PromptGamePassPurchaseFinished:Fire(player, 503, true)
Mock.step(2)
Mock.account.passes[503] = true
market.PromptGamePassPurchaseFinished:Fire(player, 503, true)
Mock.step(6)
check(state().store.passes.quick_fuse and not state().store.trials.quick_fuse and string.find(texts(named("Deal_quick_fuse")), "YOURS"), "bought during the trial, it is theirs")
for _ = 1, 6 do -- put the reveal away
	if named("Opening") then
		named("Opening"):FindFirstChild("Dark").Activated:Fire()
		Mock.step(0.5)
	end
end

-- a product: given once per receipt, and only when it was saved
press("Section_boosts")
buyNow("boost_power")
check(Mock.account.prompts[2].id == 601, "Roblox's own window opens for a product")
check(not state().store.boosts.power, "nothing is given before Roblox says so")
check(receipt("A", 601) == Granted, "a paid receipt is granted")
local power = state().store.boosts.power
check(power > 3590 and power <= 3600, "an hour of Power Pepper")
check(receipt("A", 601) == Granted and state().store.boosts.power < 3600, "the same receipt never pays twice")
check(receipt("B", 601) == Granted and state().store.boosts.power > 3500, "a second one adds up")
check(receipt("C", 999) == Later, "an unknown product is not swallowed")
check(named("Boost_power").Visible and not named("Boost_double").Visible, "running boosts show on the main screen")
check(table.find(saves.record(42).Data.receipts, "A"), "receipts are saved with the goods")

Mock.saveFails = true
check(receipt("D", 603) == Later, "an unsaved purchase is not confirmed to Roblox")
Mock.saveFails = false
check(receipt("D", 603) == Granted, "it is confirmed when saving works again")
local double = state().store.boosts.double
check(double > 7150 and double <= 7200, "and was still given only once") -- boosts ran while the store was down
check(state().store.purchases.first_warmup == 1, "the first-time deal is used up")
press("Section_deals")
check(not named("Deal_first_warmup") and named("Deal_first_smash"), "a used deal leaves the shop")

-- gifts are parked
check(not named("ForFriend") and Store.giftStatus(Store.get("coins_1"), { passes = {}, purchases = {}, restricted = false, testing = true }, StoreIds, 0) == "never", "gifts are parked")
-- items without an id are free in a Studio test
local before = state().coins
buyNow("first_smash")
local after = state()
check(after.coins == before + 40000 and after.tools.drill, "a test purchase gives coins and the tool")
local topped = after.store.boosts.double -- a number, since the mock hands over the server's own table
check(topped > double, "boost time adds up")
toServer:FireServer("buyRobux", "first_smash")
toServer:FireServer("buyRobux", "unlimited_bag")
toServer:FireServer("buyRobux", { "coins_6" })
toServer:FireServer("buyRobux", "nonsense")
check(state().coins == before + 40000, "made-up and used-up requests do nothing")

-- the coin menu: every card can be described
menu("upgrades")
for _, section in COINS do
	press("Section_" .. section)
	local cards = {}
	for _, d in gui:GetDescendants() do
		if string.sub(d.Name, 1, 5) == "Card_" then
			table.insert(cards, d.Name)
		end
	end
	check(#cards >= 4, section .. " has cards")
	for _, name in cards do
		press(name)
		tagsAreFine(name)
	end
end

-- while a worker earns
do
	local function pressWords(words: string)
		for _, d in gui:GetDescendants() do
			if d.ClassName == "TextButton" and texts(d) == words then
				d.Activated:Fire()
				Mock.step(0.3)
				return
			end
		end
		error("no button " .. words)
	end
	-- A worker earns coins many times a second. A press is lost when its button is replaced between
	-- finger down and finger up, so every button has to be the same one through all of it.
	-- What the server sends while that happens, handed to the screen the same way.
	local Hud = Mock.require(client:FindFirstChild("Hud"))
	local function earn(times: number, from: number?): number
		local coins = from or last.state.coins
		for _ = 1, times do
			coins += 7
			local sent = table.clone(last.state)
			sent.coins = coins
			Hud.setState(sent)
			Mock.step(0.02)
		end
		return coins
	end
	local function buttons(): { [any]: string }
		local out = {}
		for _, d in gui:GetDescendants() do
			if d.ClassName == "TextButton" and (string.find(d.Name, "^Card_") or string.find(d.Name, "^Buy_") or string.find(d.Name, "^Cart_") or d.Name == "Act") then
				out[d] = d.Name
			end
		end
		return out
	end
	local function survives(where: string)
		local before = buttons()
		check(next(before), where .. " has buttons")
		local coins = earn(4)
		Mock.step(1)
		local shown = tonumber((string.gsub(texts(named("Coins")), ",", "")))
		-- the real server may have paid the worker meanwhile, and the number still be rolling to that
		check(shown >= math.min(coins, last.state.coins) and shown <= math.max(coins, last.state.coins), `the window shows the coins earned: {shown}, not {coins} or {last.state.coins}`)
		local after = buttons()
		for button, name in before do
			check(after[button], `{where}: {name} is the same button while coins come in`)
		end
	end
	for _, section in COINS do
		press("Section_" .. section)
		survives(section)
	end

	-- finger down, coins, finger up: the press still buys
	menu("shop")
	press("Section_coins")
	buyNow("coins_2")
	-- a player who has sold before: a brand new one is offered nothing (PopupDeals.early)
	local me = Mock.require(server:FindFirstChild("Sessions")).all[player]
	me.data.sold, me.dirty = true, true
	Mock.step(0.6)
	menu("upgrades")
	press("Section_gear")
	press("Card_magnet")
	local level = state().upgrades.magnet.level
	local held = named("Act")
	earn(3)
	held.Activated:Fire()
	Mock.step(0.3)
	check(state().upgrades.magnet.level == level + 1 and shows(`LV {level + 1}/10`), "a press that spans four redraws buys the level")

	-- the button follows the coins without being replaced
	earn(1, 1)
	check(named("Act") == held and shows("Need "), "the same button stays, and the line over it says what is missing")
	dismiss()
	held.Activated:Fire()
	Mock.step(0.3)
	check(shows("NOT ENOUGH COINS"), "and pressing it offers the missing coins")
	press("NoThanks")
	held.Activated:Fire()
	Mock.step(0.3)
	check(shows("You still need"), "the next time it only says why nothing was bought")

	menu("shop")
	for _, section in ROBUX do
		press("Section_" .. section)
		survives("shop " .. section)
	end

	-- the same for every button of every window, also when the coins reach a price
	local function allSurvive(where: string)
		local before = {}
		for _, d in gui:GetDescendants() do
			if d.ClassName == "TextButton" then
				before[d] = d.Name
			end
		end
		for _, coins in { 0, 7, 14, 1e7, 1e7 + 7 } do
			earn(1, coins)
		end
		for _, d in gui:GetDescendants() do
			before[d] = nil
		end
		local _, lost = next(before)
		check(not lost, `{where}: {lost} is replaced when coins come in`)
	end
	menu("shop") -- whole again for the next check
	for _, name in { "shop", "upgrades", "machine", "items", "book", "settings" } do
		Hud.open(name)
		Mock.step(1.5)
		allSurvive(name)
		local tabs = if name == "book" then { "TOOLS", "MACHINES", "TRAITS" } else {}
		for _, tab in tabs do
			pressWords(tab)
			Mock.step(0.5)
			allSurvive(`{name}, {tab}`)
		end
	end
	Hud.closePanel()
	Mock.step(0.5)
end

-- time runs down (the server only sends the state when something changes, so buy something)
Mock.step(3)
menu("shop")
press("Section_boosts")
buyNow("boost_luck")
check(state().store.boosts.double < topped, "boost time runs down while playing")

-- drawing limits
for i, section in { "quick", "deals", "first", "bundles", "passes", "boosts", "coins", "tools", "gear" } do
	if i == 1 or i == #ROBUX + 1 then
		menu(if i == 1 then "shop" else "upgrades")
	end
	press("Section_" .. section)
	local count = { UIShadow = 0, UIStroke = 0 }
	for _, d in gui:GetDescendants() do
		if count[d.ClassName] then
			count[d.ClassName] += 1
		end
	end
	check(count.UIShadow < 100 and count.UIStroke < 300, `{section} draws {count.UIShadow} shadows and {count.UIStroke} strokes`)
end

-- a player Roblox does not allow paid random items
Mock.account.restricted = true
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
players.PlayerAdded:Fire(player)
Mock.step(1)
check(state().store.restricted and state().store.purchases.first_smash == 1 and state().store.passes.titan_arms, "a rejoin keeps purchases")
menu("shop")
press("Section_coins")
check(not named("Deal_coins_1"), "coins are not offered to them")
press("Section_bundles")
check(named("Deal_gadget_crate") and not named("Deal_boom_box") and not named("Deal_boost_buffet"), "only bundles without coins and luck still are")

-- Roblox Plus: the normal price is crossed out beside the lower one, wherever a price stands
do
	local Prices = Mock.require(client:FindFirstChild("Prices"))
	local DealPopup, Cart = Mock.require(client:FindFirstChild("DealPopup")), Mock.require(client:FindFirstChild("ShopCart"))
	local of, before = Prices.of, Prices.before
	local nothing = function() end
	local offer = { id = "boost_power", title = "T", line = "L" }
	local store = table.clone(state().store)
	store.restricted, store.purchases = false, {}
	Cart.add("boost_power")
	Cart.add("coins_1")
	-- a price with a line drawn through its middle
	local function crossed(root: any, price: string): boolean
		for _, d in root:GetDescendants() do
			if d.Name == "Strike" and string.find(d.Parent.Text, price .. "$") then
				check(d.Position.Y.Scale == 0.5 and not string.find(d.Parent.Text, "<s>", 1, true), "the line is the game's own, through the middle")
				return true
			end
		end
		return false
	end
	for _, plus in { true, false } do
		Prices.of = function(item)
			return if plus then item.price - 3 else item.price
		end
		Prices.before = function(item)
			return if plus then item.price else nil
		end
		for _, compact in { false, true } do
			local page = Mock.Instance.new("Frame")
			local view = { compact = compact, store = store, tools = {}, now = Mock.now, closed = false, open = nothing, buy = nothing, inCart = Cart.has, carts = {} }
			Cart.page(page, compact, view, 1000, 600, { back = nothing, pay = nothing, changed = nothing }).draw()
			local words = texts(page)
			check(crossed(page, "29") == plus and crossed(page, "78") == plus, "the cart crosses out each price and the total: " .. words)
			local actions = { buy = nothing, more = nothing, no = nothing }
			local big, small = Mock.Instance.new("Frame"), Mock.Instance.new("Frame")
			DealPopup.new(big, compact, { store = store, tools = {} }, Mock.now, offer, actions)
			DealPopup.small(small, compact, { width = 400, height = if compact then 76 else 190, bottom = 100, right = 10 }, { store = store, tools = {} }, Mock.now, offer, actions)
			for name, frame in { big = big, small = small } do
				check(crossed(frame, "29") == plus, `the {name} deal crosses out the price only with Roblox Plus`)
			end
			local shop = Mock.Instance.new("Frame")
			Mock.require(client:FindFirstChild("Shop")).panel(shop, compact, { close = nothing, send = nothing }, "coins").draw({ coins = 0, tools = {}, store = store })
			Mock.step(1.5)
			check(crossed(shop, "49") == plus, "so does a coin card, also before the first pack")
		end
	end
	Prices.of, Prices.before = of, before
end

-- on a phone every section button shows: none hides under ITEMS's bag card (TICKETS did)
do
	for _, name in { "Inventory", "Upgrades" } do
		local page = Mock.Instance.new("Frame")
		local shut = { close = nothing, send = nothing }
		local module = Mock.require(client:FindFirstChild(name))
		if name == "Inventory" then
			module.new(page, true, shut)
		else
			module.panel(page, true, shut)
		end
		local rail = page:FindFirstChild("Sections", true)
		local tall, buttons = 0, 0
		for _, child in rail:GetChildren() do
			if child:IsA("GuiButton") then
				tall, buttons = tall + child.Size.Y.Offset, buttons + 1
			end
		end
		tall += (buttons - 1) * rail:FindFirstChildOfClass("UIListLayout").Padding.Offset
		-- the list's own padding takes 8 at each end
		local room = rail.Parent.Size.Y.Offset + rail.Size.Y.Offset - 16
		check(tall <= room, `{name}'s {buttons} sections fit a phone: {tall} in {room}`)
	end
end

-- while nothing is on sale the shop says so once, and no card has a dead button
do
	local closed = table.clone(state())
	closed.store = table.clone(closed.store)
	closed.store.testing, closed.store.restricted, closed.store.passes = false, false, {}
	Store.Open = false
	local nothing = function() end
	local page = Mock.Instance.new("Frame")
	for _, section in ROBUX do
		local panel = Mock.require(client:FindFirstChild("Shop")).panel(page, false, { close = nothing, send = nothing }, section)
		panel.draw(closed)
		Mock.step(1.5)
		local cards, sign = 0, nil
		for _, d in panel.root:GetDescendants() do
			check(string.sub(d.Name, 1, 4) ~= "Buy_", "nothing can be pressed in a closed shop: " .. d.Name)
			cards += if string.sub(d.Name, 1, 5) == "Soon_" then 1 else 0
			sign = if d.Name == "OpeningSoon" then d else sign
		end
		check(sign.Visible and cards >= 2, section .. " looks finished while the shop is closed")
	end
end

-- a window's header has little room beside its tabs: long counts are said short, the hover card has them whole
local Ui = Mock.require(client:FindFirstChild("Ui"))
check(Ui.shortCoins(99999) == "99,999" and Ui.shortCoins(85340169) == "85.3M" and Ui.shortCoins(988698383445) == "988.6B", "header coin counts")

for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
print(`OK: {passed} shop checks passed`)
process.exit(0)
