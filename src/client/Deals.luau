-- Deals that pop up while playing. A small card slides in when the moment fits (shared/PopupDeals.luau) and leaves by
-- itself; pressing it opens the same deal on the whole screen. Trying to buy something without enough coins opens
-- the whole screen at once. Nothing here opens Roblox's window by itself: only a press on BUY does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PopupDeals = require(Shared:WaitForChild("PopupDeals"))
local Store = require(Shared:WaitForChild("Store"))
local Goals = require(Shared:WaitForChild("Goals"))

local DailyWindow = require(script.Parent.DailyWindow)
local DealCard = require(script.Parent.DealCard)
local DealPopup = require(script.Parent.DealPopup)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Meter = require(script.Parent.Meter)
local Panorama = require(script.Parent.Panorama)
local Prices = require(script.Parent.Prices)
local RewardsWindow = require(script.Parent.RewardsWindow)
local ShopCart = require(script.Parent.ShopCart)
local Teleport = require(script.Parent.Teleport)
local Tooltip = require(script.Parent.Tooltip)
local UpgradeCard = require(script.Parent.UpgradeCard)

local Deals = {}

local CALM = 1.5 -- seconds the play screen has to be quiet before a card comes
local LOOK = 0.5 -- seconds between two looks at whether one fits
local BACK = 4 -- seconds a card that stepped aside has left at least when it comes back

local send: (string, any?) -> ()
local memory = PopupDeals.new(os.clock())
local state: any = nil
local small: { offer: PopupDeals.Offer, card: DealPopup.Small?, left: number }? = nil
local full: { offer: PopupDeals.Offer, walk: (() -> ())?, root: GuiObject, compact: boolean }? = nil
local quiet, looked = 0, 0
local earned = false -- the frenzy that runs now was earned, not bought

local function view(): DealCard.View
	return { compact = false, store = state.store, tools = state.tools, now = Workspace:GetServerTimeNow(), closed = false,
		open = function() end, buy = function() end, inCart = function()
			return false
		end, carts = {} }
end

-- can be bought right now, and gives everything it says: no tool in it is owned already
local function sells(id: string): boolean
	local item = Store.get(id)
	if not item or DealCard.status(item, view()) ~= "ok" then
		return false
	end
	-- a pass may be off sale on Roblox: ask first, and offer it at a later moment
	if Prices.sold(item) == nil and not state.store.testing then
		Prices.load("deals", function() end)
		return false
	end
	local _, swapped = DealCard.contents(item, view())
	return #swapped == 0
end

local function coinsIn(id: string): number
	local first = (DealCard.contents(Store.get(id), view()))[1]
	return first and first.coins or 0
end

local function dropSmall()
	local one = small
	small = nil
	if one and one.card then
		one.card.leave()
	end
	Hud.dealing(false)
end

local function closeFull()
	local one = full
	full = nil
	if one then
		one.root:Destroy()
		Hud.cover(nil)
	end
end

local function buy(id: string)
	PopupDeals.rest(memory, id, os.clock())
	dropSmall()
	closeFull()
	send("buyRobux", id)
end

local function no(id: string)
	PopupDeals.rest(memory, id, os.clock())
	local walk = full and full.walk
	dropSmall()
	closeFull()
	if walk then
		walk()
	end
end

local function openFull(offer: PopupDeals.Offer, walk: (() -> ())?)
	dropSmall()
	if full then
		full.root:Destroy()
	end
	Tooltip.hide()
	local parent, compact = Hud.stage()
	Hud.cover(function() -- a gamepad's B
		no(offer.id)
	end)
	full = { offer = offer, walk = walk, compact = compact, root = DealPopup.new(parent, compact, state, Workspace:GetServerTimeNow(), offer, {
		buy = buy,
		no = function()
			no(offer.id)
		end,
		more = function()
			PopupDeals.rest(memory, offer.id, os.clock())
			closeFull()
			local section = (Store.get(offer.id) :: Store.Item).section
			Hud.open("shop", { tab = if section == "hot" then "deals" else section, item = offer.id })
		end,
	}) }
end

local function undisturbed(): boolean
	return not Hud.fighting() and not Meter.frenzied() and not Teleport.active() and not RewardsWindow.opening() and not DailyWindow.opening() and not ShopCart.paying()
end

-- The player is `missing` coins short of something they tried to buy. True when a deal opened, which says so itself.
local function short(missing: number): boolean
	if not state or PopupDeals.early(memory, state.sold == true) or full or not Hud.canCover() or not undisturbed() then
		return false
	end
	local offer = PopupDeals.short(memory, missing, os.clock(), sells, coinsIn)
	if offer then
		Fx.play("news_no")
		openFull(offer)
	end
	return offer ~= nil
end

local function drawSmall()
	local one = small :: any
	local parent, compact, slot = Hud.dealSlot()
	Hud.dealing(true)
	one.card = DealPopup.small(parent, compact, slot, state, Workspace:GetServerTimeNow(), one.offer, {
		buy = buy,
		no = function()
			no(one.offer.id)
		end,
		more = function()
			if Hud.canCover() then
				openFull(one.offer)
			end
		end,
	})
end

local AWAY: PopupDeals.Offer = {
	id = "roll_anywhere",
	title = "ROLL FROM ANYWHERE",
	line = "No walking back: press PLAY wherever you are and it starts.",
	free = "Or walk there for free: just follow the arrow.",
	works = { { icon = "claw_common", name = "CLAW" }, { icon = "capsule", name = "TOY DROP" }, { icon = "fuse", name = "TOY CANNON" },
		{ icon = "worker_ticket", name = "WORKER CHUTE" } },
	note = "Yours forever. Each play still costs what it did.",
}
-- the free instant sales have run out: said once ever, on the whole screen
local KEEP: PopupDeals.Offer = {
	id = "sell_instantly",
	title = "10 FREE SELLS USED",
	line = "Keep it: walk up to a sell stand and your bag is sold.",
	free = "Or sell for free: walk up and press SELL.",
	note = "Yours forever. Sells as often as you like.",
}
local kept = false -- it came this visit, before the save says so

local met = false -- the whole screen came this visit, before the save says so

-- PLAY was pressed away from the machine: the ROLL ANYWHERE pass. The first time ever on the whole screen, and `walk`
-- shows the way there when it is turned down. Every time after as the small card, with the way shown at once.
-- False when the pass can't be sold now, so the caller does what it did before.
local function away(walk: () -> ()): boolean
	if not state or PopupDeals.early(memory, state.sold == true) or full or not Hud.canCover() or not sells(AWAY.id) then
		return false
	end
	if met or (state.offered and state.offered[AWAY.id]) then
		walk()
		dropSmall()
		small = { offer = AWAY, card = nil, left = PopupDeals.Stays }
		drawSmall()
	else
		met = true
		send("sawDeal", AWAY.id)
		openFull(AWAY, walk)
	end
	Fx.play("news_good")
	return true
end

function Deals.setState(s: any)
	if not state then
		state = s
		sells(AWAY.id) -- asks Roblox now whether the pass is on sale, so the first press has the answer
	end
	state = s
	PopupDeals.bag(memory, s.bagVoxels, s.capacity)
end

function Deals.sold(first: boolean)
	PopupDeals.sold(memory, first)
end

function Deals.frenzy(bought: boolean)
	earned = not bought
end

local function moment(): PopupDeals.Now
	local charges = state.store.charges
	return { now = os.clock(), clock = Workspace:GetServerTimeNow(), tier = state.tier, sold = state.sold == true, won = next(state.won or {}) ~= nil, hits = Hud.hitsLeft(),
		nukes = charges.nuke or 0, frenzies = charges.frenzy or 0, doubled = (state.store.boosts.double or 0) > 0, sells = sells }
end

-- a new player's first upgrade is being shown: on a phone a card would take the guide card's place, with the hand on it
local function teaching(): boolean
	local goal = Hud.goal()
	return memory.first and goal ~= nil and goal.kind == "upgrade" and not Goals.upgraded(state)
end

local function updateSmall(one: any, dt: number)
	if not sells(one.offer.id) then
		dropSmall() -- bought meanwhile, or this week's deal is over
		return
	end
	-- a machine's upgrade card has the same corner, and its buttons spend coins: only one of the two at a time
	if UpgradeCard.open() then
		if one.card then
			one.card.leave()
			one.card, one.left = nil, math.max(one.left, BACK)
			Hud.dealing(false)
		end
		return
	end
	local parent = Hud.dealSlot()
	if one.card and one.card.root.Parent ~= parent then
		one.card = nil -- it went with the old layout
	end
	if not one.card then
		drawSmall()
	end
	-- the time only runs while the card can be seen
	if parent.Visible then
		one.left -= dt
		one.card.time(math.clamp(one.left / PopupDeals.Stays, 0, 1))
		if one.left <= 0 then
			PopupDeals.rest(memory, one.offer.id, os.clock())
			dropSmall()
		end
	end
end

function Deals.update(dt: number)
	if not state then
		return
	end
	if Meter.frenzied() then
		if earned then
			memory.frenzy = os.clock() -- its end is the last time this was so
		end
	else
		earned = false
	end
	if full then
		-- the screen changed between a computer's and a phone's: the same deal, laid out for it
		local _, compact = Hud.stage()
		if compact ~= full.compact then
			openFull(full.offer, full.walk)
		end
		return
	elseif small then
		updateSmall(small, dt)
		return
	end
	quiet = if Hud.quiet() and undisturbed() and not UpgradeCard.open() and not Panorama.active()
		and not teaching() then quiet + dt else 0
	if quiet < CALM or os.clock() - looked < LOOK then
		return
	end
	looked = os.clock()
	if not kept and not state.instant.on and not (state.offered and state.offered[KEEP.id]) and Hud.canCover() and sells(KEEP.id) then
		kept = true
		send("sawDeal", KEEP.id)
		memory.last = os.clock() -- no other card right behind it
		openFull(KEEP)
		Fx.play("news_good")
		return
	end
	local offer = PopupDeals.next(memory, moment())
	if offer then
		PopupDeals.came(memory, offer, os.clock())
		small = { offer = offer, card = nil, left = PopupDeals.Stays }
		drawSmall()
		Fx.play("news_good")
	end
end

function Deals.init(sender: (string, any?) -> ())
	send = sender
	memory, quiet, met, kept = PopupDeals.new(os.clock()), 0, false, false
	Hud.onShort = short
	Hud.onAway = away
end

return Deals
