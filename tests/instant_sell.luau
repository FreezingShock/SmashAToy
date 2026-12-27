-- lune run tests/instant_sell           (from the game folder)
-- Sell Instantly: ten free walk-up sales, then the pass; what counts, what does not, and what the save keeps.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")
local check = Arcade.check
local V, CF = roblox.Vector3, roblox.CFrame

local shared, server = Arcade.shared, Arcade.server
local Look = Mock.require(shared:FindFirstChild("InstantSell"))
local Rules = Mock.require(shared:FindFirstChild("Rules"))
local Economy = Mock.require(shared:FindFirstChild("Economy"))
local Store, StoreIds = Mock.require(shared:FindFirstChild("Store")), Mock.require(shared:FindFirstChild("StoreIds"))
local PASS, REAL = Look.Pass, 777001

-- the rules, plain
check(Look.Free == 10, "ten free ones")
local view = Look.view(3, false, true, false)
check(view.on and view.left == 7, "seven left after three")
check(Look.view(10, false, true, false).on == false and Look.view(99, false, true, false).left == 0, "none after ten, never below")
check(Look.view(10, true, true, false).on and Look.view(4, true, true, false).left == nil, "the pass has no count")
check(Look.view(2, false, false, false).left == nil, "no count before Roblox has said who owns what")
check(Look.view(10, false, true, true).on, "no answer from Roblox: a buyer is not refused")
check(Look.sign(Look.view(3, false, true, false)) == "SELL INSTANTLY!", "the sign says it")
check(Look.sign(Look.view(10, true, true, false)) == "SELL INSTANTLY!" and Look.sign(Look.view(10, false, false, true)) ~= nil, "to whoever owns the pass, or may")
check(Look.sign(Look.view(10, false, true, false)) == nil and Look.sign(Look.view(10, false, false, false)) == nil, "and there is none once they are used, nor before the pass was read")
check(Look.said(1) == "1 free instant sell left", "one is one")

-- the save
check(Rules.newData().instantSells == 0, "a new player has them all")
check(Rules.load({ version = Rules.VERSION, coins = 5, sold = true }, Economy).instantSells == 0, "and so has everyone who played before")
for _, bad in { -4, "x", 0 / 0 } :: { any } do
	check(Rules.sanitize({ version = Rules.VERSION, instantSells = bad }, Economy).instantSells == 0, "a broken count is none used")
end

StoreIds.passes[PASS] = REAL
local item = Store.get(PASS) :: any
check(item.price == 99 and item.kind == "pass" and not item.soon and not item.hidden, "a 99 Robux pass")
local buyer = { passes = {}, purchases = {}, restricted = false, testing = false }
check(Store.status(item, buyer :: any, { passes = { [PASS] = 0 } }, 0) == "hidden", "left out of the open shop until it has an id")

Mock.game:GetService("ServerStorage"):SetAttribute("LiveShop", true) -- the shop as in the live game, not as in a Studio test
local game = Arcade.start()
game.enter()
local function module(name: string): any
	return Mock.require(server:FindFirstChild(name))
end
local Sessions, Checkout, Sales, Npcs = module("Sessions"), module("Checkout"), module("Sales"), module("Npcs")
local function me(): any
	return Sessions.all[game.player]
end
local toasts, sales = 0, {}
local pass = Mock.onSent
Mock.onSent = function(to, kind, what)
	if kind == "sold" then
		table.insert(sales, what)
	elseif kind == "toast" and what.kind == "bagEmpty" then
		toasts += 1
	end
	if pass then
		pass(to, kind, what)
	end
end
Mock.step(1)
local counter = game.find("SellPoint").Position
local sell = game.find("SellPoint"):FindFirstChild("Sell")
local function away()
	game.rootPart.CFrame = CF.new(counter + V.new(0, 0, 25))
	Mock.step(0.3)
end
local function fill(worth: number?)
	me().data.bagVoxels, me().data.bagValue = 10, worth or 10
end
local home, cart = Look.Areas.SellPoint, Look.Areas.CartPoint
local function middle(): any -- of the area at the counter
	return Look.place(game.find("SellPoint").CFrame, home)
end
-- steps into the area with a bag; what it paid
local function visit(place: any): number
	away()
	fill()
	local before = me().data.coins
	game.rootPart.CFrame = (place or middle()) * CF.new(0, 3, 0)
	Mock.step(0.3)
	return me().data.coins - before
end
local function used(): number
	return me().data.instantSells
end

-- walking up sells, once a visit
check(game.last.state.instant.left == 10, "the screen knows ten are left")
check(visit() > 0 and used() == 1 and me().data.sold, "the first walk up sells, and is the first of the ten")
check(sales[#sales].left == 9 and sales[#sales].at ~= nil, "the sale says nine are left")
fill()
Mock.step(1)
check(me().data.bagVoxels == 10 and used() == 1, "standing there does not sell again")
game.rootPart.CFrame = middle() * CF.new(0, 3, home.deep + 1.5)
Mock.step(0.3)
game.rootPart.CFrame = middle() * CF.new(0, 3, home.deep - 1)
Mock.step(0.3)
check(me().data.bagVoxels == 10, "nor does swaying at the edge")

-- what is drawn is where it sells, to a tenth of a stud, on every side
do
	local sold = 0
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		for _, off in { 0.1, -0.1 } do
			away()
			me().data.instantSells = 1
			fill()
			game.rootPart.CFrame = middle() * CF.new(side[1] * (home.wide + off), 3, side[2] * (home.deep + off))
			Mock.step(0.3)
			local gone = me().data.bagVoxels == 0
			check(gone == (off < 0), if off < 0 then "just inside sells" else "just outside does not")
			sold += if gone then 1 else 0
		end
	end
	check(sold == 4, "in from all four sides")
	me().data.instantSells = 1
	away()
	local places = { SellArea_SellPoint = { middle(), home }, SellArea_CartPoint = { Look.place(Npcs.CartFrame, cart), cart } }
	for name, one in places do
		Mock.workspace.CurrentCamera.CFrame = one[1] * CF.new(0, 10, 0)
		Mock.step(1)
		local drawn = Mock.workspace:FindFirstChild(name)
		check(drawn, name .. " is drawn")
		local wide, deep, beams = 0, 0, 0
		for _, part in drawn:GetDescendants() do
			if part:IsA("BasePart") then
				check(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch, "nothing of it is in the way")
				for _, x in { -0.5, 0.5 } do
					for _, z in { -0.5, 0.5 } do
						local at = one[1]:PointToObjectSpace(part.CFrame * V.new(part.Size.X * x, 0, part.Size.Z * z))
						wide, deep = math.max(wide, math.abs(at.X)), math.max(deep, math.abs(at.Z))
						check(math.abs(at.Y) < 0.5, "flat on the floor")
					end
				end
			elseif part.ClassName == "Beam" then
				beams += 1
			end
		end
		check(math.abs(wide - one[2].wide) < 0.01 and math.abs(deep - one[2].deep) < 0.01, `{name} is drawn as big as it sells: {wide} by {deep}`)
		check(beams >= 8 and beams <= 30, `light rises from it: {beams} beams`)
	end
end

-- what does not count
away()
me().data.bagVoxels, me().data.bagValue = 0, 0
game.rootPart.CFrame = middle() * CF.new(0, 3, 0)
Mock.step(0.3)
check(used() == 1 and toasts == 0, "an empty bag is not a visit, and says nothing")
fill()
Mock.step(0.3)
check(used() == 2, "parts that arrive at the counter sell then")
sell.Triggered:Fire(game.player)
check(toasts == 0, "E right after it is not told off")
away()
Mock.step(5)
fill()
game.rootPart.CFrame = CF.new(counter) -- at the counter itself, past the area
local coins = me().data.coins
sell.Triggered:Fire(game.player)
Mock.step(0.3)
check(me().data.coins > coins and used() == 2 and sales[#sales].left == nil, "E sells and is not counted")
fill()
Mock.step(0.5)
check(used() == 2, "and what lands after E waits for the next visit")
away()
fill()
Rules.sell(me().data, Economy, 0)
Mock.step(0.3)
check(used() == 2, "a worker's sale is not counted")

-- not while playing a machine, filming, below, or in someone else's Arcade
me().filming = true
check(visit() == 0 and used() == 2, "not while filming")
me().filming = nil
me().below = true
check(visit() == 0, "not from the space room")
me().below = nil
local mine, others = me().plot, nil
for _, model in Mock.workspace.Factories:GetChildren() do
	if string.match(model.Name, "^Plot%d+$") and model ~= game.plot and model:FindFirstChild("SellPoint", true) then
		others = Look.place(model:FindFirstChild("SellPoint", true).CFrame, home)
	end
end
if others then
	check(visit(others) == 0 and used() == 2, "not at someone else's counter")
end
check(visit(Look.place(Npcs.CartFrame, cart)) > 0 and used() == 3, "Rusty's cart in the hall does")
check(mine == me().plot, "same room")

-- a server that is closing sells and counts nothing
away()
fill()
me().closing = true
game.rootPart.CFrame = middle() * CF.new(0, 3, 0)
Mock.step(0.3)
check(used() == 3 and me().data.bagVoxels == 10, "nothing once the save is on its way")
check(Sales.sell(me(), counter) == 0, "and E neither")
me().closing = nil

-- leaving and coming back keeps the count
away()
game.rejoin()
Mock.step(1)
check(used() == 3 and game.last.state.instant.left == 7, "seven left after coming back")
check(saves.record(Arcade.USER).Data.instantSells == 3, "as saved")

-- buying halfway: the count stops where it is
Mock.account.passes[REAL] = true
me().passes[PASS] = true
me().dirty = true
check(visit() > 0 and used() == 3 and sales[#sales].left == nil, "with the pass nothing is counted")
check(game.last.state.instant.on and game.last.state.instant.left == nil, "and nothing is shown")

-- an owner who joins: sales before Roblox answers are not taken from anything
game.rejoin()
me().passes[PASS], me().passesRead = nil, false
sell = game.find("SellPoint"):FindFirstChild("Sell") -- a new room, a new stand
check(visit() > 0 and used() == 3, "not counted before the passes are read")
me().passesRead, me().unsure = true, { [PASS] = true }
check(visit() > 0 and used() == 3, "nor when Roblox gave no answer")
me().unsure = nil

-- the last free one
for left = 6, 0, -1 do
	check(visit() > 0 and sales[#sales].left == left, `{left} left`)
end
check(used() == 10, "ten used")
check(visit() == 0 and used() == 10 and me().data.bagVoxels == 10, "the eleventh waits for a press")
Mock.step(0.3)
local instant = game.last.state.instant
check(not instant.on and instant.left == 0, "the client knows")
local function looks(): string -- what makes the stand and the cart look different from the gold card they always had
	local found = {}
	for _, prompt in { sell, Mock.workspace:FindFirstChild("CartPoint", true):FindFirstChild("Sell") } do
		for _, name in { "PromptSign", "PromptSignTag", "PromptSignStays", "PromptFace", "PromptIcon", "PromptNotice", "PromptBeaconLift" } do
			if prompt:GetAttribute(name) ~= nil then
				table.insert(found, name)
			end
		end
	end
	return table.concat(found, " ")
end
check(looks() == "", "nothing of the green sign is left: " .. looks())
Mock.step(1)
check(not Mock.workspace:FindFirstChild("SellArea_SellPoint") and not Mock.workspace:FindFirstChild("SellArea_CartPoint"), "nor of the area on the floor")
sell.Triggered:Fire(game.player)
Mock.step(0.3)
check(me().data.bagVoxels == 0, "E sells")

-- through the text of a save and back
check(Rules.sanitize(me().data, Economy).instantSells == 10 and Rules.sanitize(me().data, Economy).soldByHand, "both are kept")
do -- a rebirth does not hand out ten more
	local Prestige = Mock.require(shared:FindFirstChild("Prestige"))
	local ready, data = Prestige.ready, Rules.sanitize(me().data, Economy)
	Prestige.ready = function()
		return true
	end
	check(Rules.rebirth(data, Economy, function()
		return 1
	end) ~= nil and data.instantSells == 10, "a rebirth does not hand out ten more")
	Prestige.ready = ready
end

-- the pass is offered on the whole screen once ever
local function offered(): boolean
	return me().data.offered[PASS] == true
end
-- live, a pass that isn't made yet or is off sale is nowhere: no offer, no card, no button that does nothing
do
	local Deals, Prices = Mock.require(Arcade.client:FindFirstChild("Deals")), Mock.require(Arcade.client:FindFirstChild("Prices"))
	local Hud, DealCard = Mock.require(Arcade.client:FindFirstChild("Hud")), Mock.require(Arcade.client:FindFirstChild("DealCard"))
	check(Deals ~= nil and not game.last.state.store.testing, "as in the live game")
	local function nowhere(why: string)
		Mock.step(40)
		check(not offered() and not string.find(game.texts(), "10 FREE SELLS USED", 1, true), "no offer " .. why)
		local seen = { now = 0, store = game.last.state.store } :: any
		check(DealCard.status(item, seen) == "hidden", "left out of the shop " .. why)
		Hud.open("shop", { tab = "passes", item = PASS })
		Mock.step(1.5)
		local screen = game.player.PlayerGui
		check(screen:FindFirstChild("Row_title_passes", true) ~= nil, "the shop opens at the passes " .. why)
		check(screen:FindFirstChild("Deal_" .. PASS, true) == nil, "without its card " .. why)
		Hud.closePanel()
		Mock.step(1)
	end
	StoreIds.passes[PASS] = 0
	nowhere("without an id")
	Checkout.request(me(), PASS)
	check(#Mock.account.prompts == 0, "and the server opens no window for it")
	StoreIds.passes[PASS] = REAL
	local sold = Prices.sold
	Prices.sold = function(what)
		if what.id == PASS then
			return false
		end
		return sold(what)
	end
	nowhere("while Roblox has it off sale")
	Prices.sold = sold
end
for _ = 1, 40 do
	if offered() then
		break
	end
	Mock.step(1)
end
check(offered(), "the pass was offered once the free ones were gone")
local words = game.texts()
check(string.find(string.upper(words), "SELL INSTANTLY", 1, true) ~= nil, "by name")
check(#Mock.account.prompts == 0, "and Roblox's window only opens on a press")
do -- SEE IN SHOP lands on the pass, not only on its section
	local screen = game.player.PlayerGui
	local more: any = nil
	for _, d in screen:GetDescendants() do
		if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and d.Text == "SEE IN SHOP" then
			more = d
		end
	end
	check(more, "it can be seen in the shop")
	while more.ClassName ~= "TextButton" do
		more = more.Parent
	end
	local Prices = Mock.require(Arcade.client:FindFirstChild("Prices"))
	local sold = Prices.sold
	Prices.sold = function() -- every pass is made and on sale, so there are rows above this one
		return true
	end
	local ids = table.clone(StoreIds.passes) -- the tests start with none
	for i, one in Store.Passes do
		StoreIds.passes[one.id] = if one.id == PASS then REAL else 800000 + i
	end
	more.Activated:Fire()
	Mock.step(2)
	Prices.sold = sold
	local card = screen:FindFirstChild("Deal_" .. PASS, true)
	check(card, "the shop shows it")
	local list, row = screen:FindFirstChild("Page", true), card
	while row.Parent ~= list do
		row = row.Parent
	end
	local at = list.CanvasPosition.Y
	local title = screen:FindFirstChild("Row_title_passes", true)
	check(at > title.Position.Y.Offset + 50, "past the section's name")
	local down, last = row.Position.Y.Offset - at, list.CanvasSize.Y.Offset - list.Size.Y.Offset
	check(down >= 0 and (down < 60 or at >= last - 1), `its row is on top, or the page has ended, not {down} down`)
	check(down + row.Size.Y.Offset <= list.Size.Y.Offset, "and all of it can be seen")
	Mock.require(Arcade.client:FindFirstChild("Hud")).closePanel()
	for id, real in ids do
		StoreIds.passes[id] = real
	end
	Mock.step(1)
end

-- buying it then: selling by walking up is back at once
Checkout.request(me(), PASS)
check(#Mock.account.prompts == 1 and Mock.account.prompts[1].id == REAL, "the right pass is asked for")
Mock.game:GetService("MarketplaceService").PromptGamePassPurchaseFinished:Fire(game.player, REAL, true)
Mock.step(1)
check(me().passes[PASS] and game.last.state.instant.on, "theirs")
check(visit() > 0 and used() == 10, "and it sells")
Mock.workspace.CurrentCamera.CFrame = middle() * CF.new(0, 10, 0)
Mock.step(1)
check(Mock.workspace:FindFirstChild("SellArea_SellPoint"), "the area is back on the floor")
check(sell:GetAttribute("PromptSign") == "SELL INSTANTLY!" and sell:GetAttribute("PromptFace") == "lime" and not sell:GetAttribute("PromptSignTag"), "the green sign is back, without a count")
for _ = 1, 12 do
	check(visit() > 0, "every time")
end

check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))
Arcade.done("sell instantly")
