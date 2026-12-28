-- lune run tests/deals          (from the game folder)
-- Deals that pop up while playing: which one fits which moment, how rarely they come, the small card, the whole
-- screen, and the offer for a player who is short on coins.
local roblox = require("@lune/roblox")

local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local check, load = Arcade.check, Arcade.load
local PopupDeals, Store, Rules, HudLayout = load("PopupDeals"), load("Store"), load("Rules"), load("HudLayout")

-- the rules -----------------------------------------------------------------------------
local function yes(): boolean
	return true
end
local function now(more: { [string]: any }): any
	local s: { [string]: any } = { now = 0, clock = 0, tier = 3, sold = true, upgraded = true, won = true, hits = 5, nukes = 0, frenzies = 0, doubled = false, sells = yes }
	for key, value in more do
		s[key] = value
	end
	return s
end
local function which(memory: any, more: { [string]: any }): string?
	local offer = PopupDeals.next(memory, now(more))
	return offer and offer.id
end
do
	local memory = PopupDeals.new(0)
	check(which(memory, {}) == nil, "nothing happened, nothing comes")
	check(which(memory, { hits = 60 }) == "mini_nuke", "a toy far too big: a Mini Nuke")
	check(which(memory, { hits = 60, tier = 1 }) == nil, "not on the first machine")
	check(which(memory, { hits = 60, nukes = 1 }) == nil, "not with one in the pocket")
	check(which(memory, { hits = 60, sells = function()
		return false
	end }) == nil, "nothing that can't be bought")
	PopupDeals.sold(memory, true)
	check(which(memory, { hits = 0, won = false }) == nil, "the first sale's kit waits for the first claw win")
	check(which(memory, { hits = 60 }) ~= "first_smash", "and for a second sale")
	PopupDeals.sold(memory, false)
	check(which(memory, { hits = 60 }) == "first_smash", "then it goes first")
	PopupDeals.came(memory, { id = "first_smash" }, 0)
	check(which(memory, { now = PopupDeals.Gap - 1, hits = 60 }) == nil, "a gap between two")
	check(which(memory, { now = PopupDeals.Gap, hits = 60 }) == "mini_nuke", "then the next")
	PopupDeals.rest(memory, "mini_nuke", 0)
	check(which(memory, { now = PopupDeals.Gap, hits = 60 }) == nil, "a no is a no")
	check(which(memory, { now = PopupDeals.Rest, hits = 60, tier = 2 }) ~= nil, "for half an hour")
	memory.shown = PopupDeals.Most
	check(which(memory, { now = 1e5, hits = 60 }) == nil, "only so many a visit")
end
do
	local memory = PopupDeals.new(0)
	check(which(memory, { hits = 60, sold = false }) == nil, "a new player is offered nothing before a sale")
	do
		local fresh = PopupDeals.new(0)
		PopupDeals.sold(fresh, true)
		PopupDeals.sold(fresh, false)
		check(PopupDeals.early(fresh, true, false) and not PopupDeals.early(fresh, true, true), "nor before their first upgrade")
	end
	PopupDeals.sold(memory, true)
	check(which(memory, { hits = 60 }) == nil, "nor after only the first")
	PopupDeals.sold(memory, false)
	check(which(memory, { hits = 60 }) == "first_smash", "after the second they come")
	check(not PopupDeals.early(PopupDeals.new(0), true), "a player back from an earlier visit is not new")
end
do
	local memory = PopupDeals.new(0)
	for _ = 1, 3 do
		PopupDeals.bag(memory, 10, 10)
		PopupDeals.bag(memory, 10, 10)
		check(memory.bags < 3 or which(memory, {}) == "fizz_sip", "the third full bag")
		PopupDeals.bag(memory, 0, 10)
	end
	check(memory.bags == 3, "a bag that stays full counts once")
	check(which(memory, { doubled = true }) == nil, "not while sales are doubled")
	PopupDeals.came(memory, { id = "fizz_sip" }, -1e4)
	check(which(memory, {}) == nil, "and it counts from none again")
	memory.frenzy = 0
	check(which(memory, { now = 5 }) == "frenzy_now" and which(memory, { now = 60 }) == nil, "just after a frenzy")
	for _ = 1, 10 do
		PopupDeals.sold(memory, false)
	end
	check(which(memory, { now = 60 }) == "double_coins" and which(memory, { now = 60, tier = 2 }) == nil, "ten sales, Rare machine")
	check(which(memory, { now = 700, tier = 2 }) == "first_warmup", "ten minutes in")
	PopupDeals.rest(memory, "first_warmup", 700)
	for week = 0, 7 do
		local clock = week * 7 * 86400
		local offer = PopupDeals.next(memory, now({ now = 1300, tier = 2, clock = clock }))
		if offer then
			check(table.find((Store.hotDeals(clock)), Store.get(offer.id)) and Store.get(offer.id).price <= PopupDeals.Dearest, "a deal of this very week, not too dear")
		end
	end
end
do
	local function holds(id: string): number
		return Store.contents(Store.get(id), {}, { [id] = 1 }, 1)[1].coins
	end
	for _, missing in { 1, 90, 101, 650, 1400, 3000, 8000 } do
		local offer = PopupDeals.short(PopupDeals.new(0), missing, 0, yes, holds)
		check(offer and holds(offer.id) >= missing and offer.free, `a pack that covers {missing}, and the free way`)
		for _, item in Store.Products.coins do
			check(not offer or item.price >= Store.get(offer.id).price or holds(item.id) < missing, "the cheapest one")
		end
	end
	check(PopupDeals.short(PopupDeals.new(0), 1e6, 0, yes, holds) == nil, "nothing dear for a big gap")
	local memory = PopupDeals.new(0)
	check(PopupDeals.short(memory, 5, 0, yes, holds) and not PopupDeals.short(memory, 5, 60, yes, holds), "not twice in two minutes")
	check(PopupDeals.short(memory, 5, 200, yes, holds), "but later again")
	PopupDeals.rest(memory, "loose_change", 200)
	check(PopupDeals.short(memory, 5, 400, yes, holds) == nil, "no bigger pack after a no")
	check(string.find((PopupDeals.short(PopupDeals.new(0), 1234, 0, yes, holds) :: any).line, "1,234", 1, true), "the number reads well")
end
for _, view in { { 1280, 720, false }, { 1920, 1080, false }, { 1024, 768, true }, { 844, 390, true }, { 667, 375, true } } do
	local l = HudLayout.get(view[1], view[2], view[3])
	local top = l.screen.h - l.deal.bottom - l.deal.height
	if l.deal.right then
		check(top >= l.cores.top + l.cores.height, `the card is under the counts at {view[1]}`)
		check(l.deal.bottom >= l.hint.bottom + l.hint.height, "over the guide card")
	else
		local chip = l.players.chip :: any
		check((l.screen.w + l.deal.width) / 2 <= l.screen.w - chip.right - chip.width, `left of the players button at {view[1]}`)
		check(l.deal.bottom >= l.bar.bottom + l.bar.height and top >= l.toy.top + l.toy.height + l.toy.meter, "between the tools and the toy bar")
	end
end

-- in play -------------------------------------------------------------------------------
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, won = {}, upgrades = {}, tools = {},
	pad = { id = "burger_frog", mult = 1, removed = 0 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
Mock.step(6, 0.1)
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local me = Sessions.all[game.player]
local data = me.data
local home = me.plot.padPosition
local Hud, Sales = Mock.require(Arcade.client:FindFirstChild("Hud")), Mock.require(Arcade.server:FindFirstChild("Sales"))
local function find(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function press(name: string)
	find(name).Activated:Fire()
	Mock.step(1, 0.1)
end
data.sold, data.bagValue, data.bagVoxels = false, 50, 10
data.won = { sir_quackers = 1 } -- the kit waits for a claw win
data.toolLevels.hammer = 5 -- and for the first upgrade
Sales.sell(me, home)
Mock.step(0.5)
data.bagValue, data.bagVoxels = 50, 10
Sales.sell(me, home) -- the kit comes after the second sale
Mock.step(0.5)
check(not find("SmallDeal"), "not on top of the sale")
Mock.step(9, 0.1)
check(find("SmallDeal"), "the card slides in when the screen is quiet")
check(not find("DealPopup"), "and does not take the screen")
Hud.open("shop")
Mock.step(20, 0.1)
Hud.closePanel()
Mock.step(1, 0.1)
check(find("SmallDeal"), "its time stands still behind a window")
press("OpenDeal")
check(find("DealPopup") and not find("SmallDeal"), "a press opens the whole screen")
press("NoThanks")
check(not find("DealPopup") and Hud.free(), "NO THANKS gives the game back")
data.bagValue, data.bagVoxels = 50, 10
Sales.sell(me, home)
Mock.step(12, 0.1)
check(not find("SmallDeal"), "and it does not come again")

Hud.toast("This run still needs", "warn", { kind = "broke", amount = 50, earn = true })
Mock.step(0.5)
check(not find("DealPopup"), "coins a rebirth wants earned are not for sale")
Hud.toast("You still need", "warn", { kind = "broke", amount = 50 })
Mock.step(0.5)
check(find("DealPopup") and find("Buy_loose_change"), "short on coins: Loose Change on the whole screen")
local before = data.coins
press("Buy_loose_change")
check(not find("DealPopup"), "BUY closes it")
Mock.step(3, 0.1)
check(data.coins >= before + 100, "and the coins are there")

-- left alone, the card goes by itself
local Deals = Mock.require(Arcade.client:FindFirstChild("Deals"))
for _ = 1, 40 do
	local reveal = find("Opening")
	if not reveal then
		break
	end
	reveal:FindFirstChild("Dark").Activated:Fire()
	Mock.step(0.5, 0.1)
end
check(Hud.free(), "the reveal is over")
Deals.init(function() end)
Deals.sold(true)
Deals.sold(false)
Mock.step(4, 0.1)
check(find("SmallDeal"), "another visit, another card")
-- at a machine its upgrade card has the corner: the deal steps aside, keeps its time and comes back
local prompts, clawPrompt = Mock.game:GetService("ProximityPromptService"), nil
for _, d in game.find("ClawStand"):GetDescendants() do
	if d:IsA("ProximityPrompt") and d:GetAttribute("UpgradeCard") then
		clawPrompt = d
	end
end
prompts.PromptShown:Fire(clawPrompt, roblox.Enum.ProximityPromptInputType.Keyboard)
Mock.step(1, 0.1)
check(find("UpgradeCard") and not find("SmallDeal"), "never beside a machine's upgrade card")
Mock.step(PopupDeals.Stays + 5, 0.1)
Hud.toast("This upgrade still needs", "warn", { kind = "broke", amount = 50 })
Mock.step(0.5)
check(not find("SmallDeal"), "still aside while the player stands there")
if find("DealPopup") then
	press("NoThanks")
	Deals.init(function() end)
	Deals.sold(true)
	Deals.sold(false)
	Mock.step(4, 0.1)
	check(not find("SmallDeal"), "and none starts at the machine")
end
prompts.PromptHidden:Fire(clawPrompt)
Mock.step(4, 0.1)
check(not find("UpgradeCard") and find("SmallDeal"), "it comes when the player steps away")
Mock.step(PopupDeals.Stays + 1, 0.1)
check(not find("SmallDeal"), "it leaves by itself")

check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))
Arcade.done("pop-up deals")
