-- Everything bought with Robux, and every gift, opens on the whole screen (LootReveal.luau): the thing itself, then
-- what was in it in order. The server has given it all before this hears of it (Checkout.luau), so a reveal that
-- waits, is skipped or never plays loses nothing.
--
-- Anything else that was won can join the same queue with `PurchaseReveal.put`.
--
-- They play one at a time and wait for a good moment: never over a machine, a conversation, a frenzy, the bare
-- title screen or a chest, not until a cart is paid for, and a gift not in the middle of smashing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DealFacts = require(Shared:WaitForChild("DealFacts"))
local DealSheet = require(Shared:WaitForChild("DealSheet"))
local Store = require(Shared:WaitForChild("Store"))

local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local LootReveal = require(script.Parent.LootReveal)
local Meter = require(script.Parent.Meter)
local Panorama = require(script.Parent.Panorama)
local DailyWindow = require(script.Parent.DailyWindow)
local RewardsWindow = require(script.Parent.RewardsWindow)
local ShopCart = require(script.Parent.ShopCart)
local Teleport = require(script.Parent.Teleport)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local C = Theme.Colors

local PurchaseReveal = {}

-- what the server says about a purchase: Checkout.luau's News
export type News = { id: string, name: string, contents: { any }?, swapped: { string }?, from: string?, to: string? }

local CALM, GIFT_CALM = 0.15, 0.8 -- seconds the screen has to be free first
local PATIENCE = 45 -- seconds a gift waits for a pause in the smashing
local AUTO, QUICK = 1.2, 0.8 -- seconds a purchase stands there before it opens by itself
local DEAR = 500 -- Robux for the biggest party

-- `make` says what to show, and is asked again if the screen changes size; `gentle` ones wait for a pause in a fight
type Make = (compact: boolean) -> LootReveal.Show
type Entry = { make: Make, gentle: boolean, since: number }

local waiting: { Entry } = {}
local shown, total = 0, 0 -- in this run of reveals, for "2 OF 3"
local current: { scene: LootReveal.Scene, compact: boolean, entry: Entry }? = nil
local calm = 0
local send: (string, any?) -> () = function() end

local function prize(info: BookParts.Benefit, id: string): LootReveal.Prize
	return { id = id, icon = info.icon, name = info.label, value = info.value, color = Theme.Faces[info.hue][1] }
end

-- what is written on the cards, in the order the shop lists it
function PurchaseReveal.prizes(item: Store.Item, news: News): { LootReveal.Prize }
	if news.to then
		return { { id = "gift", icon = "gift", name = "On its way to", value = news.to, color = C.pink } }
	end
	local list = {}
	for _, content in news.contents or {} do
		local kind = if content.coins then "coins" else content.tool or content.boost or content.party or (content :: any).charge
		local one = prize(DealCard.benefit(content), tostring(kind))
		if content.coins then
			one.coins, one.value = content.coins, "+" .. one.value
		end
		table.insert(list, one)
	end
	if #list == 0 then
		for i, perk in DealFacts.panels(item, {}) do
			table.insert(list, prize(perk, "perk_" .. i))
		end
	end
	return list
end

-- the shop's own picture in a lit frame; a gift stays wrapped until it opens
local function picture(holder: Frame, side: number, item: Store.Item, wrapped: boolean, compact: boolean): LootReveal.Thing
	local block = if compact then 2 else 3
	local edge = block * 3
	-- in the picture's own shape: single things are drawn square, bundles wide
	local cell = (DealSheet :: any)[item.id]
	local h = math.floor(side * (if compact then 0.6 else 0.68))
	local w = if cell then math.floor(h * cell[4] / cell[5]) else h
	local card = BookParts.panel({ Name = "Bought", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(w + edge * 2, h + edge * 2), Parent = holder },
		DealCard.color(item), C.ink, edge, block)
	Theme.glow(card.root, DealCard.color(item), if compact then 16 else 28, 0.4)
	local art = DealCard.art(item.id, item.hue, item.icon, w, h, card.root)
	art.Position, art.ZIndex = UDim2.fromOffset(edge, edge), 3
	if not wrapped then
		return {}
	end
	card.root.Visible = false
	local box = Icons.new("gift", math.floor(side * 0.72), holder)
	box.Name, box.AnchorPoint, box.Position = "Wrapped", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52)
	return { opened = function()
		box.Visible = false
		card.root.Visible = true
	end }
end

local next_: () -> ()

local function number()
	if current and total > 1 then
		current.scene.count(`{shown} OF {total}`)
	end
end

local function start(entry: Entry)
	Tooltip.hide()
	local parent, compact = Hud.stage()
	local show = table.clone(entry.make(compact))
	local used = false
	local use, done, button = show.use, show.done, show.button
	if use then
		show.use = { text = use.text, press = function()
			used = true
			Hud.closePanel()
			use.press()
		end }
	end
	show.button = function()
		return (button and button()) or (if #waiting > 0 then "NEXT" else nil)
	end
	show.done = function()
		current = nil
		if done then
			done()
		end
		-- the next one follows at once, without the play screen blinking in between
		if #waiting > 0 and not used then
			next_()
			return
		end
		Hud.cover(nil)
		if #waiting == 0 then
			shown, total = 0, 0
		end
	end
	Hud.cover(function()
		if current then
			current.scene.press()
		end
	end)
	current = { scene = LootReveal.new(parent, compact, show), compact = compact, entry = entry }
	number()
end

local function bought(news: News, compact: boolean): LootReveal.Show
	local item = Store.get(news.id) :: Store.Item
	local prizes = PurchaseReveal.prizes(item, news)
	-- Something to be used once can be used right away. Not from a bundle with more in it: USE NOW would not
	-- say which thing it means.
	local charge: string? = nil
	for i, content in news.contents or {} do
		if i == 1 then
			charge = content.charge
		elseif not content.charge then
			charge = nil
		end
	end
	local small = #prizes == 1
	local note = if news.contents then DealCard.swapNote(news.swapped or {}, "You own") else ""
	return {
		name = item.name,
		hidden = if news.from then "A gift for you!" else nil,
		color = DealCard.color(item),
		strength = 0.25 + 0.75 * math.min(1, item.price / DEAR),
		tag = if news.from then { tag = "first", text = "From " .. news.from, icon = "gift", upper = false }
			elseif news.to then { tag = "first", text = "Gift sent", icon = "gift" } else { tag = "new", text = "Yours", icon = "check" },
		opens = "UNWRAP",
		auto = if news.from then nil elseif small then QUICK else AUTO,
		quick = small,
		prizes = prizes,
		note = if note ~= "" then note else nil,
		thing = function(holder, side)
			return picture(holder, side, item, news.from ~= nil, compact)
		end,
		button = if charge then function()
			return "KEEP FOR LATER"
		end else nil,
		use = if charge then { text = "USE NOW", press = function()
			send("useCharge", charge)
		end } else nil,
	}
end

function next_()
	shown += 1
	start(table.remove(waiting, 1) :: Entry)
end

-- Queues any reveal: what `make` returns is a LootReveal.Show, whose `done` may be left out.
function PurchaseReveal.put(make: Make, gentle: boolean?)
	total += 1
	table.insert(waiting, { make = make, gentle = gentle == true, since = os.clock() })
	number()
end

function PurchaseReveal.add(news: News)
	if Store.get(news.id) then
		PurchaseReveal.put(function(compact)
			return bought(news, compact)
		end, news.from ~= nil)
	end
end

function PurchaseReveal.showing(): boolean
	return current ~= nil
end

local function free(): boolean
	return Hud.canCover() and not Teleport.active() and not Meter.brief() and not ShopCart.paying() and not RewardsWindow.opening() and not DailyWindow.opening()
		and (not Panorama.active() or Hud.isPanelOpen()) -- the flight from the title screen into the game
end

function PurchaseReveal.update(dt: number)
	if current then
		-- the screen changed between a computer's and a phone's: the same one again, laid out for it
		local _, compact = Hud.stage()
		if compact ~= current.compact then
			local entry = current.entry
			current.scene.root:Destroy()
			current = nil
			Hud.cover(nil)
			start(entry)
		end
		return
	end
	local first = waiting[1]
	if not first then
		return
	end
	local gift = first.gentle
	calm = if free() and not (gift and Hud.fighting() and os.clock() - first.since < PATIENCE) then calm + dt else 0
	if calm < (if gift then GIFT_CALM else CALM) then
		return
	end
	calm = 0
	next_()
end

function PurchaseReveal.init(sender: (string, any?) -> ())
	send = sender
end

return PurchaseReveal
