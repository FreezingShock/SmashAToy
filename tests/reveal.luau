-- lune run tests/reveal
-- The full-screen reveal of a purchase: what the server says, what is shown in which order, several in a row,
-- when it waits, pressing through it, gifts, the phone, and that nothing depends on it being seen.
-- The chests that share it are in tests/rewards.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check, Enum = Arcade.check, roblox.Enum
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local function screen(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local Store, StoreIds = shared("Store"), shared("StoreIds")
StoreIds.products.boost_power, StoreIds.products.boost_luck = 601, 604
StoreIds.passes.vip, StoreIds.gifts.boost_double = 502, 701

local LootReveal = screen("LootReveal")
for _, compact in { false, true } do
	local space = if compact then LootReveal.Phone else LootReveal.Wide
	for count = 1, 10 do
		local spots, size = LootReveal.places(count, space.X, compact)
		check(#spots == count, `{count} prizes have a place each`)
		for i, spot in spots do
			check(spot.X - size.X / 2 >= 0 and spot.X + size.X / 2 <= space.X and spot.Y + size.Y / 2 < space.Y - (if compact then 56 else 94), `prize {i} of {count} is on the screen and over the button`)
			for j = 1, i - 1 do
				check(math.abs(spot.X - spots[j].X) >= size.X or math.abs(spot.Y - spots[j].Y) >= size.Y, "and beside the others")
			end
		end
	end
end

local game = Arcade.start()
local Hud, Purchase = screen("Hud"), screen("PurchaseReveal")
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local me = Sessions.all[game.player]
local market = Mock.game:GetService("MarketplaceService")

local function named(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function said(text: string): boolean
	return string.find(game.texts(), text, 1, true) ~= nil
end
local function prizes(): string
	local out = {}
	local reveal = named("Opening")
	for _, d in if reveal then reveal:GetChildren() else {} do
		if string.sub(d.Name, 1, 6) == "Prize_" then
			table.insert(out, string.sub(d.Name, 7))
		end
	end
	return table.concat(out, " ")
end
local function through() -- presses until nothing is left
	for _ = 1, 40 do
		if not named("Opening") then
			return
		end
		named("Opening"):FindFirstChild("Dark").Activated:Fire()
		Mock.step(0.5)
	end
	error("a reveal never ends")
end
local function receipt(id: string, product: number): any
	local answer
	Mock.task.spawn(function()
		answer = rawget(market, "_props").ProcessReceipt({ PlayerId = Arcade.USER, PurchaseId = id, ProductId = product })
	end)
	for _ = 1, 80 do
		if answer then
			break
		end
		Mock.step(0.05)
	end
	return answer
end

-- at the bare title screen it waits
receipt("early", 601)
Mock.step(3)
check(me.data.boosts.power and not named("Opening"), "something that came in at the title screen is given, and its reveal waits")
game.enter()
Mock.step(4)
check(named("Opening") and said("Power Pepper"), "until the player is in the game")
check(Hud.isPanelOpen() and not Hud.free() and not Hud.canCover(), "the play screen steps aside for it")
through()
check(not Hud.isPanelOpen() and Hud.free(), "and comes back")

-- a bundle: everything in it, in the order the shop lists it
Hud.open("shop")
Mock.step(1)
local coins = me.data.coins
game.toServer:FireServer("buyRobux", "arcade_starter")
Mock.step(0.6)
check(me.data.coins == coins + 100000 and me.data.tools.bat, "a bundle is given before its reveal has opened")
check(named("Opening") and named("Bought") and prizes() == "", "its picture stands there first")
Mock.step(1.5)
check(prizes() == "bat", `then one thing: {prizes()}`)
Mock.step(0.4)
check(prizes() == "bat blaster", `then the next: {prizes()}`)
Mock.step(0.8)
check(prizes() == "bat blaster coins double" and named("Prize_double"), `in the shop's order: {prizes()}`)
Mock.step(4)
check(said("+100,000") and said("AWESOME!"), "the coins have counted up and the button is there")
check(not said("is yours!"), "with no small ticket at the top")
game.click("TakeReward")
Mock.step(1)
check(not named("Opening") and named("Deal_boom_box"), "the shop is still open under it")

-- pressing hurries it
game.toServer:FireServer("buyRobux", "boom_box")
Mock.step(0.2)
named("Opening"):FindFirstChild("Dark").Activated:Fire() -- a click meant for what was there before
Mock.step(0.5)
named("Opening"):FindFirstChild("Dark").Activated:Fire()
Mock.step(0.1)
named("Opening"):FindFirstChild("Dark").Activated:Fire() -- while it shakes: too early to mean anything
Mock.step(0.8)
named("Opening"):FindFirstChild("Dark").Activated:Fire()
Mock.step(0.1)
check(prizes() == "dynamite rocket coins nuke" and said("+230,000") and named("TakeReward"), `a press lands everything at once, counted to the end: {prizes()}`)
through()

-- one small thing is over with one press
game.toServer:FireServer("buyRobux", "boost_buffet")
Mock.step(0.4) -- the server takes no two messages at the same moment
game.toServer:FireServer("buyRobux", "boost_double")
Mock.step(0.5)
check(said("1 OF 2"), "two in a row say so")
Mock.step(6)
check(said("NEXT"), "and the button leads on")
game.click("TakeReward")
Mock.step(0.4)
check(said("2 OF 2") and named("Opening") and not Hud.free(), "straight to the next one")
Mock.step(1.5)
check(prizes() == "double", "which opened by itself")
local dark = named("Opening"):FindFirstChild("Dark")
dark.Activated:Fire()
Mock.step(0.5)
check(not named("Opening"), "and one press ends it")

-- a tool that is owned already
game.toServer:FireServer("buyRobux", "arcade_starter")
Mock.step(6)
check(prizes() == "double coins" and said("You own"), `an owned tool says what came instead: {prizes()}`)
through()

-- Roblox's window
game.toServer:FireServer("buyRobux", "boost_luck")
Mock.step(0.3)
check(receipt("A", 604) == Enum.ProductPurchaseDecision.PurchaseGranted, "a paid product is granted")
Mock.step(1)
check(me.data.boosts.luck and not named("Opening"), "nothing plays under Roblox's own window")
market.PromptProductPurchaseFinished:Fire(Arcade.USER, 604, true)
Mock.step(0.5)
check(named("Opening") and said("Lucky Potion"), "it starts when that closes")
through()
game.toServer:FireServer("buyRobux", "boost_luck")
Mock.step(0.3)
receipt("B", 604)
Mock.step(7)
check(named("Opening"), "or after a few seconds, if Roblox never says so")
through()

-- a pass has no contents: what it does is shown
Mock.account.passes[502] = true
game.toServer:FireServer("buyRobux", "vip")
Mock.step(0.3)
market.PromptGamePassPurchaseFinished:Fire(game.player, 502, true)
Mock.step(6)
check(said("VIP Smasher") and said("+50%") and said("Forever"), "a pass shows what it does")
through()
Hud.closePanel()

-- it waits for a better moment
local function waits(why: string, begin: () -> (), stop: () -> ())
	begin()
	game.toServer:FireServer("buyRobux", "boost_double")
	Mock.step(2)
	check(not named("Opening"), "it waits for " .. why)
	stop()
	Mock.step(1.5)
	check(named("Opening"), `and plays after {why}`)
	through()
end
waits("a machine", function()
	Hud.setBusy(true)
end, function()
	Hud.setBusy(false)
end)
waits("a conversation", function()
	Hud.setTalking(true)
end, function()
	Hud.setTalking(false)
end)
waits("the cart to be paid", function()
	screen("ShopCart").hear({ id = "boost_power", at = "asking" })
end, function()
	screen("ShopCart").hear({ at = "over" })
end)
local Meter = screen("Meter")
waits("a frenzy", function()
	Meter.set({ meter = 0, full = 100, seconds = 3 })
end, function()
	Mock.step(1.5)
end)

-- gifts
Hud.struck()
Purchase.add({ id = "boom_box", name = "Boom Box", contents = { { tool = "rocket" }, { coins = 700 } }, swapped = {}, from = "Ana" })
Mock.step(2)
check(not named("Opening"), "a gift does not cover a fight")
Mock.step(5)
check(named("Opening") and said("From Ana") and named("Wrapped").Visible and not named("Bought").Visible, "it comes in the pause, wrapped")
Mock.step(6)
check(prizes() == "" and said("UNWRAP") and said("A gift for you!") and not said("Boom Box"), "and waits to be opened")
named("Opening"):FindFirstChild("Dark").Activated:Fire()
Mock.step(4)
check(prizes() == "rocket coins" and said("Boom Box") and named("Bought").Visible, "then shows what it is")
through()
Purchase.add({ id = "boost_double", name = "Double Fizz", to = "Ben" })
Mock.step(4)
check(said("On its way to") or said("ON ITS WAY TO"), "whoever gives one sees who gets it")
check(said("Ben"), "by name")
through()

-- a thing that is not in this build's shop, and the gamepad's B
Purchase.add({ id = "nonsense", name = "?" })
Mock.step(1)
check(not named("Opening"), "an unknown item shows nothing")
Purchase.add({ id = "coins_1", name = "Pocket Change", contents = { { coins = 1500 } } })
Mock.step(3)
Hud.open("book")
Mock.step(0.3)
Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = Enum.KeyCode.ButtonB, UserInputType = Enum.UserInputType.Gamepad1 }, false)
Mock.step(0.6)
check(not named("Opening") and Hud.isPanelOpen(), "B ends the reveal and leaves the window under it alone")
Hud.closePanel()

-- something to use once offers it right away
local used: { string } = {}
Purchase.init(function(kind: string, what: any)
	table.insert(used, `{kind} {what}`)
end)
local DealCard = screen("DealCard")
local benefit = DealCard.benefit
DealCard.benefit = function(content: any)
	return if content.charge then { label = "One use", value = "Mini Nuke", icon = "nuke", hue = "lime" } else benefit(content)
end
for _, button in { "TakeReward", "UseReward" } do
	Hud.open("shop")
	Purchase.add({ id = "big_bang", name = "Big Bang", contents = { { charge = "nuke", count = 1 } } })
	Mock.step(4)
	named("Opening"):FindFirstChild("Dark").Activated:Fire()
	Mock.step(0.5)
	check(named("Opening") and said("USE NOW") and said("KEEP FOR LATER"), "a choice is not pressed away by accident")
	game.click(button)
	Mock.step(0.6)
	check(not named("Opening") and #used == (if button == "UseReward" then 1 else 0), `{button} does what it says`)
end
check(used[1] == "useCharge nuke" and not Hud.isPanelOpen(), "using it closes the shop first")
DealCard.benefit = benefit

-- the screen turns into a phone's in the middle of one
Purchase.add({ id = "arcade_mogul", name = "Arcade Mogul", contents = { { tool = "zapper" }, { tool = "rocket" }, { tool = "nuke" }, { coins = 50000 }, { boost = "double", minutes = 120 } } })
Mock.step(1)
local camera = Mock.workspace.CurrentCamera
local size = camera.ViewportSize
camera.ViewportSize = roblox.Vector2.new(844, 390)
Hud.resize()
Mock.step(6)
local opening = named("Opening")
check(opening and opening.Size.X.Offset == LootReveal.Phone.X and prizes() == "zapper rocket nuke coins double", "it is laid out again for the phone")
through()
camera.ViewportSize = size
Hud.resize()
Mock.step(1)

-- something that was not bought joins the same queue
local ended = 0
Purchase.put(function()
	return { name = "A toy!", color = roblox.Color3.new(1, 0, 0), strength = 0.5, auto = 0.5, prizes = { { id = "toy", icon = "toys", name = "Toy", value = "Crab Fort", color = roblox.Color3.new(1, 0, 0) } },
		thing = function()
			return {}
		end, done = function()
			ended += 1
		end }
end)
Mock.step(3)
check(prizes() == "toy" and said("Crab Fort") and ended == 0, "any reveal can be queued")
through()
check(ended == 1 and Hud.free(), "and says when it is over")

-- leaving in the middle
coins = me.data.coins
game.toServer:FireServer("buyRobux", "coins_6")
Mock.step(0.5)
check(named("Opening") and me.data.coins > coins, "the coins are in the save before anything has opened")
local saved = me.data.coins
game.players.PlayerRemoving:Fire(game.player)
Mock.step(3)
check(me.data.coins == saved, "so leaving in the middle loses nothing")

Arcade.done("reveal")
