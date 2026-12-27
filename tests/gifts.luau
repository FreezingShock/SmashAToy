-- lune run tests/gifts          (from the game folder)
-- Deals that grow, the cart and gifts between two players, on the mock engine.
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local CF, Enum = roblox.CFrame, roblox.Enum
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(6)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Store, StoreIds, Rules, Economy = load("Store"), load("StoreIds"), load("Rules"), load("Economy")
Store.Gifting = true -- parked in the game for now; tests/shop.luau covers that

-- after a rebirth the coins stay at the last machine's size
check(Store.dealTier({ tier = 3, rebirths = 0 }) == 3, "before a rebirth, the player's own machine")
check(Store.dealTier({ tier = 1, rebirths = 2 }) == #Economy.ToyTiers, "after one, the last")

-- deals grow with the claw machine -------------------------------------------------------
do
	local before = 0
	for tier = 1, #Economy.ToyTiers do
		check(Store.growth(tier) > before, `machine {tier} holds more than the one before`)
		before = Store.growth(tier)
		for _, item in Store.All do
			for _, content in (Store.contents(item, {}, {}, tier)) do
				check(not content.coins or (content.coins % 1 == 0 and content.coins > 0), item.id .. " holds whole coins on every machine")
			end
		end
	end
	local pack = Store.get("coins_2")
	local minutes = pack.contents[1].income
	check(Store.contents(pack, {}, { coins_2 = 1 }, 3)[1].coins == Economy.price(3, minutes), "coins are minutes of that machine's income")
	check(Store.contents(pack, {}, {}, 2)[1].coins == 2 * Economy.price(2, minutes), "the doubled first pack grows too")
	check(Store.contents(pack, {}, {}, 2, true)[1].coins == Economy.price(2, minutes), "a gift is never the doubled first pack")

	local data = Rules.newData()
	Rules.earn(data, 700)
	Rules.give(data, { coins = 9000 })
	check(data.earned == 700 and data.coins == 9700, "bought coins are not earnings")
	data.coins = 0
	check(Rules.sanitize(data, Economy).earned == 700, "spending coins does not shrink them")
	local old = Rules.sanitize({ coins = 500, tier = 3, upgrades = { bag = 2 } }, Economy)
	check(old.earned == old.coins + Rules.spent(old, Economy) and old.earned > 500, "an old save starts from what it has and has spent")
	check(Rules.sanitize({ gifting = { vip = { to = "x" }, jukebox = 3 }, gifted = { vip = 1 }, earned = -4 }, Economy).earned >= 0, "broken data is dropped")
end

-- what can be a gift
for _, item in Store.All do
	check((StoreIds.gifts[item.id] ~= nil) == Store.giftable(item), item.id .. " has a gift product exactly when it can be given")
end
do
	local both = { Store.get("boom_box"), Store.get("arcade_mogul") }
	local inside = Store.cart(both, {}, {}, 1)
	check(#inside[1].swapped == 0 and #inside[2].swapped == 1, "a tool in two bundles is only new in the first")
	local fizz = Store.insteadOfPass(Store.get("vip"))
	check(fizz.boost == "double" and fizz.minutes >= 30, "a pass given twice turns into Double Fizz")
end

-- two players ----------------------------------------------------------------------------
StoreIds.products.boost_power, StoreIds.gifts.boost_power = 601, 701
StoreIds.passes.vip, StoreIds.gifts.vip = 502, 702
StoreIds.gifts.coins_1 = 703
StoreIds.products.boost_luck = 604

Mock.run(server)
local inbox: { [any]: { { kind: string, data: any } } } = {}
local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local players = Mock.game:GetService("Players")
local market = Mock.game:GetService("MarketplaceService")
Mock.onSent = function(to, kind, data)
	inbox[to] = inbox[to] or {}
	table.insert(inbox[to], { kind = kind, data = data })
end
local function join(id: number, name: string): any
	local player = Mock.Instance.new("Player")
	player.Name, player.DisplayName = string.lower(name), name
	rawget(player, "_props").UserId = id
	if id == 42 then
		Mock.localPlayer = player
		rawget(players, "_props").LocalPlayer = player
	end
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	local character = Mock.Instance.new("Model", Mock.workspace)
	local part = Mock.Instance.new("Part", character)
	part.Name, part.Color = "HumanoidRootPart", roblox.Color3.new(1, 1, 1)
	Mock.Instance.new("Attachment", part).Name = "RootAttachment"
	Mock.Instance.new("Humanoid", character)
	player.Character = character
	player.Parent = players
	players.PlayerAdded:Fire(player)
	return player
end
local function leave(player: any)
	players.PlayerRemoving:Fire(player)
	player.Parent = nil
	Mock.step(2)
end
local function latest(player: any, kind: string): any
	Mock.step(0.3)
	local list = inbox[player] or {}
	if kind == "state" then -- each message only says what changed
		local held, state = {}, nil
		for _, message in list do
			if message.kind == kind then
				state = load("StateDelta").merge(held, message.data)
			end
		end
		return state
	end
	for i = #list, 1, -1 do
		if list[i].kind == kind then
			return list[i].data
		end
	end
	return nil
end
local function count(player: any, kind: string): number
	local n = 0
	for _, one in inbox[player] or {} do
		n += if one.kind == kind then 1 else 0
	end
	return n
end
Mock.mouse = { Hit = CF.new() }
local ana = join(42, "Ana") -- her screen has to listen before the first state is sent
Mock.run(client)
Mock.step(1)
local ben = join(43, "Ben")
Mock.step(1)
local gui = ana:FindFirstChild("PlayerGui")
local function named(name: string): any
	for _, d in gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function press(name: string)
	local button = named(name)
	check(button, "there is a " .. name)
	button.Activated:Fire()
	Mock.step(0.4)
end
local function receipt(id: string, product: number): any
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
local Granted = Enum.ProductPurchaseDecision.PurchaseGranted
local prompts = Mock.account.prompts
if named("Play") then
	press("Play")
end

-- a gift from the shop, for real
local Hud = Mock.require(client:FindFirstChild("Hud"))
if Hud.closeMenu then
	Hud.closeMenu()
end
Hud.open("shop")
Mock.step(1.5)
press("Deal_boost_power")
press("ForFriend")
check(named("Friend_43") and not named("Friend_42"), "the page shows who else is here")
press("PageBuy")
check(#prompts == 0, "nothing is asked before a friend is picked")
press("Friend_43")
press("PageBuy")
check(#prompts == 1 and prompts[1].id == 701, "Roblox is asked for the gift product")
check(not latest(ben, "state").store.boosts.power, "nothing is given before it is paid")
market.PromptProductPurchaseFinished:Fire(42, 701, true)
check(receipt("G1", 701) == Granted, "a paid gift is granted")
Mock.step(3)
local got = latest(ben, "state").store.boosts.power
check(got and got > 1700, "the friend has the boost")
check(not latest(ana, "state").store.boosts.power, "the buyer does not")
check(latest(ben, "purchased").from == "Ana", "and is told who it is from")
check(receipt("G1", 701) == Granted, "the same receipt again")
Mock.step(3)
check(count(ben, "purchased") == 1, "gives nothing twice")

-- a closed window forgets the gift
toServer:FireServer("buyGift", { id = "boost_power", to = 43 })
Mock.step(0.3)
market.PromptProductPurchaseFinished:Fire(42, 701, false)
Mock.step(6)
toServer:FireServer("buyGift", { id = "boost_power", to = 43 })
Mock.step(0.3)
check(#prompts == 3, "and another can be tried right away")
market.PromptProductPurchaseFinished:Fire(42, 701, false)

-- a pass for a friend who leaves before it is paid for
toServer:FireServer("buyGift", { id = "vip", to = 43 })
Mock.step(0.3)
check(prompts[4].id == 702, "a pass is given through its gift product")
leave(ben)
check(receipt("G2", 702) == Granted, "it is granted although the friend is gone")
ben = join(43, "Ben")
Mock.step(5)
check(latest(ben, "state").store.passes.vip, "and waits for them when they are back")
leave(ben)
ben = join(43, "Ben")
Mock.step(5)
check(latest(ben, "state").store.passes.vip, "for good")
check(not latest(ana, "state").store.passes.vip, "the buyer does not get the pass")

-- who can't be given it
toServer:FireServer("friends", "vip")
check(latest(ana, "friends").list[1].can == "owned", "an owned pass can't be given again")
local asked = #prompts
toServer:FireServer("buyGift", { id = "vip", to = 43 })
toServer:FireServer("buyGift", { id = "coins_1", to = 42 })
toServer:FireServer("buyGift", { id = "first_smash", to = 43 })
toServer:FireServer("buyGift", { id = "coins_1", to = 99 })
toServer:FireServer("buyGift", { id = "coins_1", to = "43" })
toServer:FireServer("buyGift", "coins_1")
Mock.step(0.5)
check(#prompts == asked, "no window for a gift that can't be given")
Mock.account.restricted = true
leave(ben)
ben = join(43, "Ben")
Mock.step(1)
toServer:FireServer("friends", "coins_1")
check(latest(ana, "friends").list[1].can == "cannot", "coins are not for players Roblox keeps them from")
toServer:FireServer("buyGift", { id = "coins_1", to = 43 })
Mock.step(0.5)
check(#prompts == asked, "nor can they be bought for them")
Mock.account.restricted = false

-- a receipt nobody was written down for: the buyer keeps it
check(receipt("G3", 701) == Granted, "a gift without a name is still granted")
check(latest(ana, "state").store.boosts.power > 1700, "to the buyer")

-- the cart -------------------------------------------------------------------------------
if named("PageBack") then
	press("PageBack")
end
local function cart(id: string)
	press("Cart_" .. id)
	press("PageCart")
	press("PageBack")
end
cart("boost_power")
cart("boost_luck")
cart("boost_buffet")
cart("boost_buffet")
cart("boost_double")
press("CartButton")
check(named("CartRow_boost_power") and named("CartRow_boost_double") and not named("CartRow_boost_buffet"), "a second press takes a thing out")
local total = named("Total").Text
asked = #prompts
press("CheckOut")
Mock.step(1)
check(#prompts == asked + 1 and prompts[asked + 1].id == 601, "one window at a time")
press("Remove_boost_luck")
check(named("CartRow_boost_luck"), "nothing leaves the cart while it is being paid for")
check(receipt("C1", 601) == Granted, "the first is paid")
market.PromptProductPurchaseFinished:Fire(42, 601, true)
Mock.step(1.5)
check(#prompts == asked + 2 and prompts[asked + 2].id == 604, "then the next is asked")
check(not named("CartRow_boost_power"), "what was bought leaves the cart")
market.PromptProductPurchaseFinished:Fire(42, 604, false)
Mock.step(1.5)
check(named("CartRow_boost_luck") and named("CartRow_boost_double"), "closing a window stops there and keeps the rest")
check(not latest(ana, "state").store.boosts.quick, "and gives nothing")
check(named("Total").Text ~= total, "the total follows")
press("Remove_boost_luck")
press("CheckOut")
Mock.step(1.5)
check(latest(ana, "state").store.boosts.double and named("Empty"), "the last one empties the cart")
toServer:FireServer("buyCart", "x")
toServer:FireServer("buyCart", { 1, {}, "nonsense", "unlimited_bag" })
Mock.step(4)
check(#prompts == asked + 2, "made-up carts ask for nothing")
Hud.closePanel()

-- Reduce flashing switches every glint off
do
	local Shine, Settings = Mock.require(client:FindFirstChild("Shine")), Mock.require(client:FindFirstChild("Settings"))
	local function shining(): number
		Hud.open("shop")
		Mock.step(1.5)
		local n = 0
		for _, d in gui:GetDescendants() do
			n += if d.Name == "Glint" or d.Name == "Light" or d.Name == "Mote" then 1 else 0
		end
		Hud.closePanel()
		Mock.step(0.5)
		return n
	end
	check(Shine.on() and shining() > 20, "deals shine")
	Settings.set("calm", 1)
	check(not Shine.on() and shining() == 0, "Reduce flashing keeps them still")
	Settings.set("calm", 0)
	Mock.step(0.1)

	-- and in a shop that is already open, both ways
	local function lights(): number
		local n = 0
		for _, d in gui:GetDescendants() do
			n += if d.Name == "Glint" or d.Name == "Light" or d.Name == "Mote" then 1 else 0
		end
		return n
	end
	-- the starred SAVE badges, which rock from side to side
	local function rocking(): number
		local n = 0
		for _, d in gui:GetDescendants() do
			n += if d.Name == "Badge" and d.Rotation ~= 0 then 1 else 0
		end
		return n
	end
	Hud.open("shop")
	Mock.step(1.5)
	local before, rocked = lights(), rocking()
	check(before > 20, "the open shop shines")
	check(rocked > 0, "no SAVE badge moves")
	for _ = 1, 3 do
		Settings.set("calm", 1)
		Mock.step(0.05)
		check(lights() == 0, `Reduce flashing leaves {lights()} of {before} in an open shop`)
		check(rocking() == 0, `Reduce flashing leaves {rocking()} of {rocked} badges moving`)
		Settings.set("calm", 0)
		Mock.step(0.05)
		check(lights() == before, `turning it off brings back {lights()} of {before}`)
		check(rocking() == rocked, `turning it off moves {rocking()} of {rocked} badges`)
	end
	Settings.set("calm", 1)
	Hud.closePanel()
	Mock.step(0.5)
	Hud.open("shop")
	Mock.step(1.5)
	check(rocking() == 0, "a shop opened with Reduce flashing on moves its badges")
	Settings.set("calm", 0)
	Hud.closePanel()
	Mock.step(0.5)
end

check(table.find(saves.record(42).Data.receipts, "G1"), "receipts are saved")
print(`OK: {passed} gift and cart checks passed`)
process.exit(0)
