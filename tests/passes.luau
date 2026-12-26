-- lune run tests/passes           (from the game folder)
-- Buying passes on an account that owns them all, as their creator does: the Studio-only NoPasses setting, and what
-- every pass does once it is bought.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

local shared, server = Arcade.shared, Arcade.server
local Store, StoreIds = Mock.require(shared:FindFirstChild("Store")), Mock.require(shared:FindFirstChild("StoreIds"))
local onSale = {}
for id, real in Mock.storeIds.passes do -- the ids on Roblox, which the mock keeps apart
	if real ~= 0 then
		StoreIds.passes[id] = real
		Mock.account.passes[real] = true
		table.insert(onSale, id)
	end
end
check(#onSale == 10, "ten passes are made")
local storage = Mock.game:GetService("ServerStorage")
storage:SetAttribute("NoPasses", true)

local game = Arcade.start()
storage:SetAttribute("NoPasses", nil) -- as StudioKit.disarm does: the running session keeps it
local Checkout, Sales = Mock.require(server:FindFirstChild("Checkout")), Mock.require(server:FindFirstChild("Sales"))
local Sessions = Mock.require(server:FindFirstChild("Sessions"))
local function session(): any
	return Sessions.all[game.player]
end
Mock.step(1)
check(session().passesRead and next(session().passes) == nil, "none of the creator's own passes count")
check(not session().plot.machine:GetAttribute("Rainbow") and not string.find(session().plot.sign.Text, "★", 1, true), "nothing in the Arcade shows one")

-- what the server multiplies by before and after each one. Checkout.perk is what hits, magnet and signs ask.
local gives = {
	double_coins = { sell = 2 }, vip = { sell = 1.5, power = 1.5, sign = 2, arch = 2 }, titan_arms = { power = 2 }, quick_fuse = { recharge = 0.3 },
	mega_magnet = { reach = 5 }, confetti_smash = { confetti = 2 }, rainbow_claw = { rainbow = 2 }, unlimited_bag = {}, -- its bag: tests/pass_effects
	roll_anywhere = { anywhere = 2 }, sell_instantly = {}, -- its selling: tests/instant_sell
}
local plain = 1 + Sales.saleBonus(session())
for _, id in onSale do
	table.clear(session().passes)
	local coins = session().data.coins
	table.clear(game.last)
	Checkout.request(session(), id)
	check(not session().passes[id], id .. " is not given before Roblox answers")
	Mock.step(2)
	check(#Mock.account.prompts == 0, "Roblox's window, which would refuse the owner, stays shut")
	check(session().passes[id] and not session().trials[id], id .. " is theirs after buying")
	check(type(game.last.purchased) == "table" and game.last.purchased.id == id, id .. " gets its reveal")
	check(session().data.coins == coins, "a pass brings no coins")
	check(gives[id], id .. " has its perk written down here")
	for _, kind in { "sell", "power", "recharge", "reach", "sign", "arch", "confetti", "rainbow", "anywhere" } do
		local wanted, got = gives[id][kind] or 1, Checkout.perk(session(), kind)
		check(math.abs(got - wanted) < 1e-6, `{id}: {kind} is {got}, not {wanted}`)
	end
	check(math.abs((1 + Sales.saleBonus(session())) / plain - (gives[id].sell or 1)) < 1e-6, id .. " changes what a sale pays as it says")
	check((string.find(session().plot.sign.Text, "★", 1, true) ~= nil) == (id == "vip"), "only VIP Smasher has the golden sign")
	check((session().plot.machine:GetAttribute("Rainbow") == true) == (id == "rainbow_claw"), "only Rainbow Claw colors the claw")
	check(not Checkout.sells(session(), id), id .. " can't be bought twice")
	check(not session().data.gifted[id], "and nothing of the test is saved")
end

-- all in one go through the cart, one answer after the other
table.clear(session().passes)
Checkout.cart(session(), { "double_coins", "vip" })
Mock.step(6)
check(session().passes.double_coins and session().passes.vip and not session().cart, "the cart buys passes one after another")
check(math.abs(Checkout.perk(session(), "sell") - 2.5) < 1e-6, "and their bonuses add up")

-- coming back asks again, so a test purchase ends with the visit
game.players.PlayerRemoving:Fire(game.player)
Mock.step(1)
game.players.PlayerAdded:Fire(game.player)
Mock.step(2)
check(session().passesRead and next(session().passes) == nil, "the next visit starts with none again")

-- without the setting, and in a live server whatever it says, Roblox's answer counts
for _, live in { false, true } do
	storage:SetAttribute("NoPasses", if live then true else nil)
	Mock.studio = not live
	local real = Mock.run(server:FindFirstChild("Checkout"))
	real.init({ sessions = Sessions.all, send = function() end, toast = function() end, save = function()
		return true
	end, refresh = function() end })
	local one = session()
	table.clear(one.passes)
	real.join(one)
	for _, id in onSale do
		check(one.passes[id], `{id}: owned counts {if live then "in a live server" else "in Studio without the setting"}`)
	end
end
Mock.studio = true

-- LiveShop: Studio shows the shop of the live game
for _, on in { true, false } do
	storage:SetAttribute("LiveShop", if on then true else nil)
	local shop = Mock.run(server:FindFirstChild("Checkout"))
	check(shop.buyer(session()).testing == not on, if on then "LiveShop leaves the test extras out" else "without it a Studio Play can try everything")
end
Arcade.done("pass")
