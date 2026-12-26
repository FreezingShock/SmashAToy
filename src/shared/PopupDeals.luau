--!strict
-- Pure: which deal pops up while playing, and when. The screen side is client/Deals.luau.
-- A deal comes because of what just happened to the player, never at random, and rarely: see the numbers below.
-- What a deal is called, holds and costs is always read from Store.
local Shared = script.Parent
local Store = require(Shared.Store)

local PopupDeals = {}

-- All in seconds. Nate saw and approved these (2026-12-23); change them here only.
PopupDeals.Gap = 5 * 60 -- between two deals that come by themselves
PopupDeals.Most = 4 -- of those in one visit
PopupDeals.Rest = 30 * 60 -- before a deal that was turned down or left alone may come again
PopupDeals.ShortGap = 2 * 60 -- between two offers for being short on coins; those don't count towards Most
PopupDeals.Stays = 15 -- how long the small card stays
PopupDeals.Dearest = 199 -- Robux: the dearest coin pack or weekly deal that may pop up

local HITS = 40 -- a toy that needs this many more hits is far too big for the weapon in hand
local BAGS = 3 -- full bags
local SALES = 10
local WARM, HOT = 10 * 60, 20 * 60 -- time played this visit
local JUST = 25 -- how long "just now" is

export type Offer = {
	id: string, -- the item in Store
	title: string, -- why it is here
	line: string, -- the same in a sentence
	free: string?, -- how to get there without paying, for a player who is short
	works: { { icon: string, name: string } }?, -- what it works on, drawn as tiles instead of the item's own rows
	note: string?, -- the small print under those tiles
}

-- what is remembered for one visit
export type Memory = {
	began: number,
	shown: number, -- deals that came by themselves
	last: number, -- when the last of those came
	lastShort: number,
	rest: { [string]: number }, -- until when each deal stays away
	first: boolean, -- the first sale ever was just made
	sales: number,
	bags: number, -- full bags since the bag deal last came
	full: boolean, -- the bag is full now
	frenzy: number, -- when a frenzy the player earned ended
}

-- the player's moment
export type Now = {
	now: number, -- a clock in seconds
	clock: number, -- the server's time, for the weekly deals
	tier: number, -- of their claw machine, 1 to 7
	won: boolean, -- they have won a toy from a claw machine
	upgraded: boolean?, -- and bought their first upgrade
	hits: number?, -- the toy on their own pad still needs
	nukes: number, -- Mini Nukes and Frenzies they already hold
	frenzies: number,
	doubled: boolean, -- double sales are running
	sells: (string) -> boolean, -- the player can buy this now, and does not own what is in it
}

function PopupDeals.new(now: number): Memory
	return { began = now, shown = 0, last = -math.huge, lastShort = -math.huge, rest = {}, first = false, sales = 0, bags = 0, full = false,
		frenzy = -math.huge }
end

function PopupDeals.sold(memory: Memory, first: boolean)
	memory.sales += 1
	memory.first = memory.first or first
end

-- every change of the bag: counts the times it fills up
function PopupDeals.bag(memory: Memory, held: number, room: number)
	local full = held >= room
	if full and not memory.full then
		memory.bags += 1
	end
	memory.full = full
end

local function dearer(item: Store.Item): boolean
	return item.price > PopupDeals.Dearest
end

-- the moments, the most fitting first
local MOMENTS: { (Memory, Now) -> Offer? } = {
	-- after the first claw win, not at the sale itself, when a new player is looking for what to do next (Nate)
	function(memory, s)
		return if memory.first and s.won then { id = "first_smash", title = "NICE FIRST SALE!", line = "A head start, once per player." } else nil
	end,
	function(_, s)
		return if s.tier >= 2 and s.nukes == 0 and (s.hits or 0) >= HITS
			then { id = "mini_nuke", title = "THAT'S A BIG ONE!", line = "Blow up the whole toy and keep the parts." } else nil
	end,
	function(memory, s)
		return if s.frenzies == 0 and s.now - memory.frenzy < JUST
			then { id = "frenzy_now", title = "WANT ANOTHER FRENZY?", line = "Start one whenever you like." } else nil
	end,
	function(memory, s)
		return if memory.bags >= BAGS and not s.doubled
			then { id = "fizz_sip", title = "FULL BAGS AGAIN!", line = "Sell them for double." } else nil
	end,
	function(memory, s)
		return if s.tier >= 3 and memory.sales >= SALES
			then { id = "double_coins", title = "YOU SELL A LOT!", line = `That's {SALES} sales this visit already.` } else nil
	end,
	function(memory, s)
		return if s.now - memory.began >= WARM and not s.doubled
			then { id = "first_warmup", title = "WARMED UP?", line = "Double sales, once per player." } else nil
	end,
	function(memory, s)
		if s.tier < 2 or s.now - memory.began < HOT then
			return nil
		end
		local deals, ends = Store.hotDeals(s.clock)
		for _, item in deals do
			if not dearer(item) and s.sells(item.id) and s.now >= (memory.rest[item.id] or -math.huge) then
				return { id = item.id, title = "THIS WEEK'S DEAL", line = `In the SHOP for {Store.timeLeft(ends - s.clock)} more.` }
			end
		end
		return nil
	end,
}

-- A new player is offered nothing, however it would be asked for, before their second sale and their first upgrade.
-- `sold`: the save has ever sold; a player from an earlier visit is not new.
function PopupDeals.early(memory: Memory, sold: boolean, upgraded: boolean?): boolean
	return not sold or (memory.first and (memory.sales < 2 or not upgraded))
end

-- the deal that fits this moment, or nil
function PopupDeals.next(memory: Memory, s: Now): Offer?
	if PopupDeals.early(memory, s.sold, s.upgraded) or memory.shown >= PopupDeals.Most or s.now - memory.last < PopupDeals.Gap then
		return nil
	end
	for _, moment in MOMENTS do
		local offer = moment(memory, s)
		if offer and s.now >= (memory.rest[offer.id] or -math.huge) and s.sells(offer.id) then
			return offer
		end
	end
	return nil
end

-- it is on screen
function PopupDeals.came(memory: Memory, offer: Offer, now: number)
	memory.shown += 1
	memory.last = now
	if offer.id == "first_smash" then
		memory.first = false
	elseif offer.id == "fizz_sip" then
		memory.bags = 0
	end
end

-- turned down, left alone or bought: this one stays away for a while
function PopupDeals.rest(memory: Memory, id: string, now: number)
	memory.rest[id] = now + PopupDeals.Rest
end

local PACKS = { "loose_change", "coins_0", "coins_1", "coins_2", "coins_3", "coins_4", "coins_5", "coins_6" }

local function comma(n: number): string
	return (string.gsub(string.reverse((string.gsub(string.reverse(tostring(math.ceil(n))), "(%d%d%d)", "%1,"))), "^,", ""))
end

-- The player tried to buy something and is `missing` coins: the cheapest pack that covers it, or nil.
-- `holds` says how many coins this player gets from a pack.
function PopupDeals.short(memory: Memory, missing: number, now: number, sells: (string) -> boolean, holds: (string) -> number): Offer?
	if missing <= 0 or now - memory.lastShort < PopupDeals.ShortGap then
		return nil
	end
	local best: Store.Item? = nil
	for _, id in PACKS do
		local item = Store.get(id)
		if item and not dearer(item) and sells(id) and holds(id) >= missing and (not best or item.price < best.price) then
			best = item
		end
	end
	if not best or now < (memory.rest[best.id] or -math.huge) then
		return nil
	end
	memory.lastShort = now
	return { id = best.id, title = "NOT ENOUGH COINS", line = `You need {comma(missing)} more. This gives {comma(holds(best.id))}.`,
		free = "Or earn them free: smash toys and sell the parts." }
end

return PopupDeals
