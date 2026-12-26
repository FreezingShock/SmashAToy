-- The only place Robux purchases turn into things. The client asks for an item by name; this checks
-- it, shows Roblox's own prompt, and gives the goods only when Roblox says the purchase happened.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Funnels = require(script.Parent.Funnels)

local Shared = ReplicatedStorage.Shared
local DevFlags = require(Shared.DevFlags)
local Rules = require(Shared.Rules)
local Store = require(Shared.Store)
local StoreIds = require(Shared.StoreIds)

local Checkout = {}

-- how long to keep asking Roblox about a pass that was just bought: its answer can lag
local PASS_CHECKS = { 0, 2, 5, 10, 20 }

-- how long Roblox's window may stay open before the cart gives up on it
local ANSWER_WAIT = 180
-- how long good news waits for Roblox's own window to close; the goods are given before it
local NEWS_WAIT = 6
-- Roblox ignores a prompt that comes right behind the last one
local BETWEEN = 0.6

local TRIAL_CHECK = 30 -- seconds between looks at a running free trial

local TESTING = RunService:IsStudio()
-- Studio only, read when Play starts: every pass counts as not owned until it is bought in this visit. The creator of
-- a pass always owns it, so without this they can neither buy one nor play like a new player (docs/guides/studio.md).
local NO_PASSES = TESTING and game:GetService("ServerStorage"):GetAttribute("NoPasses") == true
-- Studio only, read when Play starts: the shop shows what a player of the live game sees, so without the items that
-- have no id yet or are off sale on Roblox.
local LIVE_SHOP = TESTING and game:GetService("ServerStorage"):GetAttribute("LiveShop") == true

type Game = {
	sessions: { [Player]: any },
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	save: (any) -> boolean,
	refresh: (any) -> (), -- after tools or passes change
}
local host: Game
local passFinished: (Player, number, boolean) -> ()

-- which item each product id sells
local itemOf: { [number]: Store.Item } = {}
for id, product in StoreIds.products do
	if product ~= 0 then
		itemOf[product] = assert(Store.get(id), "StoreIds lists an unknown item: " .. id)
	end
end

-- and which one each gift product gives to someone else
local giftOf: { [number]: Store.Item } = {}
for id, product in StoreIds.gifts do
	if product ~= 0 then
		giftOf[product] = assert(Store.get(id), "StoreIds lists an unknown gift: " .. id)
	end
end

-- Roblox Plus, or the older Premium. Asked separately, so one failing does not hide the other.
function Checkout.isMember(player: Player): boolean
	if DevFlags.plus() then
		return true
	end
	local okPlus, plus = pcall(function()
		return (player :: any).HasRobloxSubscription
	end)
	local okPremium, membership = pcall(function()
		return player.MembershipType
	end)
	return (okPlus and plus == true) or (okPremium and membership == Enum.MembershipType.Premium)
end

function Checkout.buyer(session: any): Store.Buyer
	return {
		passes = session.passes,
		trials = session.trials,
		purchases = session.data.purchases,
		restricted = session.restricted,
		testing = TESTING and not LIVE_SHOP,
	}
end

-- whether this player could buy an item right now
function Checkout.sells(session: any, id: string): boolean
	return Store.status(Store.get(id) :: any, Checkout.buyer(session), StoreIds, Workspace:GetServerTimeNow()) == "ok"
end

-- what the shop screen needs to know
function Checkout.state(session: any): any
	return {
		passes = session.passes,
		trials = session.trials,
		purchases = session.data.purchases,
		boosts = session.data.boosts,
		full = session.data.boostFull,
		charges = session.data.charges,
		restricted = session.restricted,
		testing = TESTING and not LIVE_SHOP,
		member = Checkout.isMember(session.player),
		tier = Store.dealTier(session.data),
	}
end

function Checkout.perk(session: any, kind: string): number
	return Store.perk(kind, session.passes, session.data.boosts)
end

-- What came in with a purchase, for the reveal on screen. Roblox can confirm a purchase while its window still
-- covers the game, so the message waits until that closes.
type News = { id: string, name: string, contents: { Store.Content }?, swapped: { string }?, from: string?, to: string? }

local function tell(session: any, asking: any)
	local waiting = asking.news
	asking.news = {}
	if host.sessions[session.player] == session then
		for _, news in waiting do
			host.send(session.player, "purchased", news)
		end
	end
end

local function celebrate(session: any, news: News)
	session.dirty = true
	if not news.from then
		Funnels.bought(session) -- not for the one a gift lands on: they pressed nothing
	end
	local asking = session.asking
	if asking and asking.bought == nil and asking.item == news.id and not news.from then
		table.insert(asking.news, news)
		task.delay(NEWS_WAIT, tell, session, asking)
	else
		host.send(session.player, "purchased", news)
	end
end

local function answered(session: any, asking: any, bought: boolean)
	asking.bought = bought
	tell(session, asking)
end

-- passes that are really theirs: a free trial works like one, but can still be bought or given
local function owned(session: any): { [string]: boolean }
	local out = {}
	for id in session.passes do
		if not session.trials[id] then
			out[id] = true
		end
	end
	return out
end

local function givePass(session: any, item: Store.Item)
	if owned(session)[item.id] then
		return
	end
	session.trials[item.id] = nil
	session.passes[item.id] = true
	host.refresh(session)
	celebrate(session, { id = item.id, name = item.name })
end

local function giveProduct(session: any, item: Store.Item)
	local data = session.data
	local contents, swapped = Store.contents(item, data.tools, data.purchases, Store.dealTier(data))
	for _, content in contents do
		if content.party then
			for player, other in host.sessions do
				Rules.addBoost(other.data, content.party, (content.minutes or 0) * 60)
				other.dirty = true
				if other ~= session then
					host.toast(player, `{session.player.DisplayName} started a {item.name}! {Store.describe(content)}.`, "good", { kind = "party", item = item.id })
				end
			end
		else
			Rules.give(data, content)
		end
	end
	data.purchases[item.id] = (data.purchases[item.id] or 0) + 1
	host.refresh(session)
	celebrate(session, { id = item.id, name = item.name, contents = contents, swapped = swapped })
end

-- a gift arriving: the contents are worked out for whoever gets it
local function receiveGift(session: any, item: Store.Item, from: string?)
	local data = session.data
	local contents: { Store.Content }?, swapped: { string } = nil, {}
	if item.kind == "pass" then
		if owned(session)[item.id] then
			local instead = Store.insteadOfPass(item)
			Rules.give(data, instead)
			contents, swapped = { instead }, { item.name }
		else
			data.gifted[item.id] = true
			session.trials[item.id] = nil
			session.passes[item.id] = true
		end
	else
		local inside, replaced = Store.contents(item, data.tools, data.purchases, Store.dealTier(data), true)
		for _, content in inside do
			Rules.give(data, content)
		end
		contents, swapped = inside, replaced
	end
	host.refresh(session)
	celebrate(session, { id = item.id, name = item.name, contents = contents, swapped = swapped, from = from })
end

local function ready(session: any, needsSave: boolean): boolean
	if needsSave and not session.canSave then
		host.toast(session.player, "Your progress can't be saved right now, so the shop is closed. Please rejoin.", "warn", { kind = "save" })
		return false
	end
	return true
end

-- Opens Roblox's window for an item. Returns "asked", "given" (a Studio test) or nil when it can't be bought.
local function ask(session: any, id: any): string?
	local item = Store.get(id)
	if not item then
		return nil
	end
	local status = Store.status(item, Checkout.buyer(session), StoreIds, Workspace:GetServerTimeNow())
	if status ~= "ok" then
		return nil
	end
	local real = if item.kind == "pass" then StoreIds.passes[item.id] else StoreIds.products[item.id]
	if (real or 0) == 0 then
		-- only a Studio play test gets here
		host.toast(session.player, "Studio test: no Robux spent.")
		if item.kind == "pass" then
			givePass(session, item)
		else
			giveProduct(session, item)
		end
		return "given"
	end
	if not ready(session, item.kind == "product") then
		return nil
	end
	session.asking = { pass = item.kind == "pass", id = real, item = item.id, news = {} }
	if item.kind == "pass" and NO_PASSES then
		-- Roblox would only say that they own it. All that follows its window runs as if they had paid.
		host.toast(session.player, "Studio test: no Robux spent.")
		session.testBought = session.testBought or {}
		session.testBought[item.id] = true
		task.delay(BETWEEN, passFinished, session.player, real, true)
	elseif item.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(session.player, real)
	else
		MarketplaceService:PromptProductPurchase(session.player, real)
	end
	return "asked"
end

-- the player pressed BUY NOW
function Checkout.request(session: any, id: any)
	session.cart = nil -- a cart being paid for stops here
	ask(session, id)
end

-- The cart. Roblox can only sell one pass or product per window (its bulk prompt is for avatar items), so
-- the windows come one after another. Closing one stops there: what was bought stays bought, the rest
-- stays in the cart. What each answer is worth is still decided by the receipt or by owning the pass.
function Checkout.cart(session: any, ids: any)
	if type(ids) ~= "table" then
		return
	end
	local list, seen = {}, {}
	for i = 1, Store.CartMax do
		local id = ids[i]
		if type(id) == "string" and Store.get(id) and not seen[id] then
			seen[id] = true
			table.insert(list, id)
		end
	end
	local run = {}
	session.cart = run
	local function current(): boolean
		return session.cart == run and host.sessions[session.player] == session
	end
	task.spawn(function()
		for i, id in list do
			host.send(session.player, "cart", { id = id, at = "asking" })
			local answer = ask(session, id)
			local bought = answer == "given"
			if answer == "asked" then
				local asking, deadline = session.asking, os.clock() + ANSWER_WAIT
				while asking.bought == nil and session.asking == asking and current() and os.clock() < deadline do
					task.wait(0.1)
				end
				bought = asking.bought == true
			end
			if not current() then
				host.send(session.player, "cart", { at = "over" })
				return
			end
			host.send(session.player, "cart", { id = id, at = if bought then "bought" elseif answer then "closed" else "gone" })
			if answer and not bought then
				break
			end
			if i < #list then
				task.wait(BETWEEN)
			end
		end
		session.cart = nil
		host.send(session.player, "cart", { at = "over" })
	end)
end

-- gifts ------------------------------------------------------------------------------------------

-- who on this server could be given an item, and what they would get
function Checkout.friends(session: any, id: any)
	local item = Store.get(id)
	if not item or Store.giftStatus(item, Checkout.buyer(session), StoreIds, Workspace:GetServerTimeNow()) ~= "ok" then
		return
	end
	local list = {}
	for player, other in host.sessions do
		if other ~= session then
			local contents, swapped = Store.contents(item, other.data.tools, other.data.purchases, Store.dealTier(other.data), true)
			table.insert(list, {
				id = player.UserId,
				name = player.Name,
				display = player.DisplayName,
				can = Store.canReceive(item, owned(other), other.restricted),
				contents = contents,
				swapped = swapped,
			})
		end
	end
	table.sort(list, function(a, b)
		return string.lower(a.display) < string.lower(b.display)
	end)
	host.send(session.player, "friends", { id = item.id, list = list })
end

-- BUY NOW for someone else
function Checkout.gift(session: any, wanted: any)
	if type(wanted) ~= "table" or type(wanted.to) ~= "number" then
		return
	end
	local item = Store.get(wanted.id)
	if not item or Store.giftStatus(item, Checkout.buyer(session), StoreIds, Workspace:GetServerTimeNow()) ~= "ok" then
		return
	end
	local player = Players:GetPlayerByUserId(wanted.to)
	local other = player and host.sessions[player]
	if not player or not other or other == session then
		host.toast(session.player, "They just left, so nothing was bought.", "warn")
		return
	end
	if Store.canReceive(item, owned(other), other.restricted) ~= "ok" then
		host.toast(session.player, `{player.DisplayName} can't be given this one.`, "warn")
		return
	end
	local real = StoreIds.gifts[item.id] or 0
	if real == 0 then
		-- only a Studio play test gets here
		host.toast(session.player, "Studio test: no Robux spent.")
		receiveGift(other, item, session.player.DisplayName)
		celebrate(session, { id = item.id, name = item.name, to = player.DisplayName })
		return
	end
	if not ready(session, true) then
		return
	end
	local before = session.data.gifting[item.id]
	if before and before.paid then
		host.toast(session.player, `Your last {item.name} is still on its way to {before.name}. Try again in a moment.`, "warn")
		return
	end
	session.cart = nil
	session.data.gifting[item.id] = { to = player.UserId, name = player.DisplayName, paid = false }
	session.asking = { pass = false, id = real, item = item.id, news = {} }
	MarketplaceService:PromptProductPurchase(session.player, real)
end

-- A paid gift. The message goes into the friend's own save, so it arrives even if they left meanwhile,
-- and it carries the purchase id, so sending it twice gives it once. Returns false to try again later.
local function sendGift(session: any, item: Store.Item, purchase: string): boolean
	local gift = session.data.gifting[item.id]
	if not gift then
		-- nobody written down (bought outside the game, or the save was lost): the buyer keeps it
		receiveGift(session, item)
		return true
	end
	gift.paid = true
	local sent = session.save.mail(gift.to, { what = "gift", item = item.id, purchase = purchase, from = session.player.DisplayName })
	if not sent or host.sessions[session.player] ~= session then
		return false
	end
	session.data.gifting[item.id] = nil
	celebrate(session, { id = item.id, name = item.name, to = gift.name })
	return true
end

-- a message left in this player's save; true once what it gave is in the data
local function takeMessage(session: any, message: any): boolean
	if type(message) ~= "table" or message.what ~= "gift" then
		return false
	end
	local item = Store.get(message.item)
	if not item then
		return false -- from a newer build: it waits for a server that knows it
	end
	local mark = "gift_" .. tostring(message.purchase)
	if not table.find(session.data.receipts, mark) then
		receiveGift(session, item, if type(message.from) == "string" then message.from else "A friend")
		Rules.recordReceipt(session.data, mark)
	end
	return true
end

local working: { [string]: boolean } = {} -- receipts being handled, since sending a gift takes time

-- Roblox calls this for every product purchase, and again later until it hears PurchaseGranted.
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and host.sessions[player]
	-- without a loaded save there is nowhere safe to put it
	if not session or session.closing or not session.canSave then
		return later
	end
	local item, gift = itemOf[receipt.ProductId], giftOf[receipt.ProductId]
	if not item and not gift then
		warn(`[Checkout] product {receipt.ProductId} is not in StoreIds`)
		return later
	end
	-- the purchase id is saved with the goods, so a repeated receipt never pays out twice
	if not table.find(session.data.receipts, receipt.PurchaseId) then
		if gift then
			if working[receipt.PurchaseId] then
				return later
			end
			working[receipt.PurchaseId] = true
			local ok, sent = pcall(sendGift, session, gift, receipt.PurchaseId)
			working[receipt.PurchaseId] = nil
			if not ok or not sent then
				return later
			end
		else
			giveProduct(session, item)
		end
		Rules.recordReceipt(session.data, receipt.PurchaseId)
	end
	return if host.save(session) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

-- Only Roblox's own answer counts: a cheat script can fake the "prompt finished" event.
-- "owned", "trial" (Roblox's free trial of a pass, which ends with the visit), "none", or nil when Roblox does not say.
local function access(session: any, item: Store.Item): string?
	if NO_PASSES then
		return if session.testBought and session.testBought[item.id] then "owned" else "none"
	end
	local ok, answer = pcall(function()
		return (MarketplaceService :: any):GetPassOwnershipAsync(session.player, StoreIds.passes[item.id])
	end)
	if not ok or type(answer) ~= "table" then
		return nil
	end
	return if answer.Owned then "owned" elseif answer.Active then "trial" else "none"
end

local function startTrial(session: any, item: Store.Item)
	if session.passes[item.id] then
		return
	end
	session.passes[item.id], session.trials[item.id] = true, true
	host.refresh(session)
	session.dirty = true
	host.toast(session.player, `{item.name} is yours to try until you leave.`, "good", { kind = "trial", item = item.id })
end

-- Roblox does not say when a trial ends, so the ones running are asked about now and then
local function checkTrials(session: any)
	for id in table.clone(session.trials) do
		local item = Store.get(id) :: Store.Item
		local now = access(session, item)
		if host.sessions[session.player] ~= session or not session.trials[id] then
			continue -- they left, or bought it while Roblox answered
		elseif now == "owned" then
			givePass(session, item)
		elseif now == "none" then
			session.trials[id], session.passes[id] = nil, nil
			host.refresh(session)
			session.dirty = true
			host.toast(session.player, `Your trial of {item.name} is over.`, nil, { kind = "trial", item = id })
		end
	end
end

-- looks up what the player already owns and what Roblox allows them to buy
function Checkout.join(session: any)
	local ok, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(session.player)
	end)
	-- when in doubt, the strict answer (which is also how a session starts)
	session.restricted = not ok or policy.ArePaidRandomItemsRestricted ~= false
	for id in session.data.gifted do
		session.passes[id] = true
	end
	for _, item in Store.Passes do
		if (StoreIds.passes[item.id] or 0) ~= 0 and not session.passes[item.id] then
			local has = access(session, item :: any)
			if has == "owned" or has == "trial" then
				session.passes[item.id] = true
				session.trials[item.id] = if has == "trial" then true else nil
			elseif not has then
				session.unsure = session.unsure or {}
				session.unsure[item.id] = true
			end
		end
	end
	session.passesRead = true
	if host.sessions[session.player] == session then
		host.refresh(session)
		session.dirty = true
		-- only now, since a gift may be a pass this player turns out to own
		session.save.listen(function(message)
			return host.sessions[session.player] == session and not session.closing and takeMessage(session, message)
		end)
	end
end

-- boost time runs only while playing
function Checkout.tick(session: any, dt: number)
	if next(session.trials) then
		session.trialCheck = (session.trialCheck or 0) + dt
		if session.trialCheck >= TRIAL_CHECK then
			session.trialCheck = 0
			task.spawn(checkTrials, session)
		end
	end
	for id, seconds in session.data.boosts do
		if seconds > dt then
			session.data.boosts[id] = seconds - dt
		else
			session.data.boosts[id] = nil
			session.data.boostFull[id] = nil
			session.dirty = true
			local boost = Store.Boosts[id]
			if boost then
				host.toast(session.player, `Your {boost.name} has run out.`, nil, { kind = "boostOver", boost = id })
			end
		end
	end
end

-- Roblox's window for a pass closed. A free trial counts as bought here, so what came of it is asked for.
function passFinished(player: Player, passId: number, bought: boolean)
	local session = host.sessions[player]
	if not session then
		return
	end
	local asking = session.asking
	if asking and asking.pass and asking.id == passId then
		answered(session, asking, bought == true)
	end
	if not bought then
		return
	end
	for _, item in Store.Passes do
		if StoreIds.passes[item.id] == passId and passId ~= 0 then
			for _, pause in PASS_CHECKS do
				task.wait(pause)
				if host.sessions[player] ~= session then
					return
				end
				local has = access(session, item :: any)
				if has == "owned" then
					givePass(session, item :: any)
					return
				elseif has == "trial" then
					startTrial(session, item :: any)
					return
				end
			end
		end
	end
end

function Checkout.init(game_: Game)
	host = game_
	MarketplaceService.ProcessReceipt = processReceipt
	-- Says only that the window closed: it moves the cart along and forgets a gift that was not paid for.
	-- The goods always wait for the receipt.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, bought: boolean)
		local player = Players:GetPlayerByUserId(userId)
		local session = player and host.sessions[player]
		if not session then
			return
		end
		local asking = session.asking
		if asking and not asking.pass and asking.id == productId then
			answered(session, asking, bought == true)
		end
		local gift = giftOf[productId]
		local waiting = gift and session.data.gifting[gift.id]
		if waiting and not waiting.paid then
			if bought then
				waiting.paid = true
			else
				session.data.gifting[gift.id] = nil
			end
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(passFinished)
end

return Checkout
