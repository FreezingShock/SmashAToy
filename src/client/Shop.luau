-- The SHOP window: everything paid with Robux (Store.luau says what is in it) on one long page.
-- The drawers on the left jump to a section and follow the scrolling. A card's price buys, the rest of it opens the item's own page
-- (ShopItem.luau), and the cart has one too (ShopCart.luau). What coins buy is in Upgrades.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Store = require(Shared:WaitForChild("Store"))
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local DealCard = require(script.Parent.DealCard)
local Panels = require(script.Parent.Panels)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local ShopCart = require(script.Parent.ShopCart)
local ShopItem = require(script.Parent.ShopItem)
local ShopParts = require(script.Parent.ShopParts)
local ShopTab = require(script.Parent.ShopTab)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Shop = {}

local SECTIONS = {
	{ id = "quick", label = "QUICK BUYS", title = "QUICK BUYS", face = "orange", icon = "speed" },
	{ id = "deals", label = "DEALS", title = "HOT DEALS", face = "yellow", icon = "deal" },
	{ id = "first", label = "FIRST TIME", title = "FIRST TIME DEALS", face = "pink", icon = "gift" },
	{ id = "bundles", label = "BUNDLES", title = "BUNDLES", face = "orange", icon = "machine" },
	{ id = "passes", label = "PASSES", title = "GAME PASSES", face = "violet", icon = "ticket_gold" },
	{ id = "boosts", label = "BOOSTS", title = "BOOSTS", face = "cyan", icon = "potion_power" },
	{ id = "coins", label = "COINS", title = "COINS", face = "lime", icon = "coins" },
}

local NOTES = {
	first = `{Rich.paint("One of each", C.pink)}, no rush`,
	bundles = `Open {Rich.paint("everything inside", C.cream)} right away`,
	passes = `Buy once, keep {Rich.paint("forever", C.green)}`,
	quick = `Little things from {Rich.paint(DealCard.robux(4), C.green)} to {Rich.paint(DealCard.robux(49), C.green)}`,
	boosts = `Time only runs {Rich.paint("while you play", C.blue)}`,
	coins = `Your first of each pack is {Rich.paint("doubled", C.gold)}`,
}

-- one strip of the long page: a ribbon, a row of cards, a banner
type Row = {
	key: string,
	sign: string, -- drawn again only when this changes
	section: string,
	height: number,
	build: (Frame, Shine.Group) -> ((store: any) -> ())?, -- may return what updates it in place
	y: number?,
	holder: Frame?,
	shine: Shine.Group?,
	update: ((store: any) -> ())?,
}

-- the open shop, for what the server says while it is
local open: { root: Frame, hearFriends: (any) -> (), hearCart: (string?) -> (), hearBought: (string) -> () }? = nil

local function current(): typeof(open)
	return if open and open.root.Parent then open else nil
end

function Shop.friends(data: any)
	local shop = current()
	if shop then
		shop.hearFriends(data)
	end
end

function Shop.cart(data: any)
	local bought = ShopCart.hear(data)
	local shop = current()
	if shop then
		shop.hearCart(bought)
	end
end

function Shop.bought(id: string)
	local shop = current()
	if shop then
		shop.hearBought(id)
	end
end

-- what this shop shows, so it is only drawn again when that changes
function Shop.shownBy(state: any): string
	local store = state.store
	local parts = { tostring(store.member), tostring(store.restricted), tostring(store.tier) }
	for _, item in Store.All do
		table.insert(parts, if store.passes[item.id] then (if store.trials and store.trials[item.id] then "t" else "p") else tostring(store.purchases[item.id] or 0))
	end
	-- the tools, since a bundle says which ones are owned already
	for _, tool in Tools.List do
		table.insert(parts, if state.tools[tool.id] then "t" else "")
	end
	return table.concat(parts, ",")
end

-- whether Robux can buy anything yet
local function selling(view: DealCard.View): boolean
	for _, item in Store.All do
		if DealCard.status(item, view) == "ok" then
			return true
		end
	end
	return false
end

function Shop.tabs(): { string }
	local ids = {}
	for _, section in SECTIONS do
		table.insert(ids, section.id)
	end
	return ids
end

-- what a section shows, with what can be bought first
local function listed(section: string, view: DealCard.View): { any }
	local from: { any } = if section == "deals"
		then (Store.hotDeals(view.now))
		elseif section == "passes" then Store.Passes
		else (Store.Products :: any)[section]
	local ready, later = {}, {}
	for _, item in from do
		local status = DealCard.status(item, view)
		if not item.hidden and status ~= "hidden" and status ~= "gone" then
			table.insert(if status == "soon" then later else ready, item)
		end
	end
	table.move(later, 1, #later, #ready + 1, ready)
	return ready
end

-- every row of the page for this player, top to bottom
local function plan(view: DealCard.View, width: number, top: () -> ()): { Row }
	local compact = view.compact
	local gap = if compact then 8 else 14
	local rows: { Row } = {}
	local store = view.store
	local function cards(section: string, list: { any }, across: number, wide: boolean)
		for start = 1, #list, across do
			local last = math.min(#list, start + across - 1)
			local names, signs, lines = {}, { tostring(across) }, 1
			for i = start, last do
				table.insert(names, list[i].id)
				table.insert(signs, DealCard.sign(list[i], view))
				lines = math.max(lines, if wide then DealCard.rows(list[i], view) else 1)
			end
			local height = if wide then DealCard.wideHeight(compact, lines) elseif compact then DealCard.RowHeight else DealCard.SquareHeight
			table.insert(rows, { key = table.concat(names, "+"), sign = table.concat(signs, ";") .. height, section = section, height = height, build = function(holder, shine)
				local each = math.floor((width - gap * (across - 1)) / across)
				-- a short last row stands in the middle
				local left = math.floor((width - each * (last - start + 1) - gap * (last - start)) / 2)
				for i = start, last do
					local x, delay = left + (i - start) * (each + gap), (i - start) * 0.22 + (start % 5) * 0.4
					if wide then
						DealCard.wide(list[i], view, x, each, height, holder, shine, delay)
					else
						DealCard.square(list[i], view, x, each, holder, shine, delay)
					end
				end
				return nil
			end })
		end
	end
	for _, section in SECTIONS do
		local list = listed(section.id, view)
		if section.id == "deals" and not store.restricted then
			table.insert(rows, { key = "growth", sign = "", section = "deals", height = ShopParts.growthHeight(compact), build = function(holder, shine)
				return ShopParts.growth(holder, compact, width, view.store, shine)
			end })
		end
		if #list > 0 then
			local note = (NOTES :: any)[section.id]
			if section.id == "deals" then
				local _, ends = Store.hotDeals(view.now)
				note = `New ones in {Rich.paint(Store.timeLeft(ends - view.now), C.gold)}`
			end
			table.insert(rows, { key = "title_" .. section.id, sign = note, section = section.id, height = ShopParts.ribbonHeight(compact), build = function(holder, shine)
				ShopParts.ribbon(holder, compact, width, section, note, shine)
				return nil
			end })
			local id = section.id
			if id == "deals" or id == "bundles" then
				cards(id, list, 2, true)
			elseif id == "first" then
				cards(id, list, if compact then 2 else math.clamp(#list, 2, 3), true)
			else
				cards(id, list, if compact then 2 elseif id == "coins" then 3 elseif id == "quick" then 5 else 4, false)
			end
		end
		if section.id == "first" then
			table.insert(rows, { key = "member", sign = tostring(Prices.lower()), section = "first", height = ShopParts.memberHeight(compact), build = function(holder, shine)
				ShopParts.member(holder, compact, width, Prices.lower(), shine)
				return nil
			end })
		end
	end
	table.insert(rows, { key = "end", sign = "", section = "coins", height = if compact then 44 else 70, build = function(holder)
		local button = Ui.button({ parent = holder, face = "violet", text = "BACK TO TOP", icon = "up", glow = false, anchor = Vector2.new(0.5, 0.5),
			position = UDim2.fromScale(0.5, 0.5), size = UDim2.fromOffset(if compact then 160 else 260, if compact then 34 else 52),
			textSize = if compact then 15 else 23 }, top)
		button.root.Name = "BackToTop"
		return nil
	end })
	return rows
end

-- `start` is the section to open on, `item` the deal in it to open at
function Shop.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?, item: string?): Panels.Panel
	local pad, top = if compact then 16 else 28, if compact then 62 else 100
	local gap = if compact then 8 else 14
	local railWidth = if compact then 108 else 172
	local window, header = Panels.frame(parent, compact, C.pink, "SHOP")
	actions.send("shopSeen", "open")
	local coins, wallet = Panels.closeAndCoins(header, compact, actions.close)
	local innerWidth, innerHeight = window.Size.X.Offset - pad * 2, window.Size.Y.Offset - top - pad

	local last: any = nil
	-- The section asked for is held for a moment: the window has no real size until a frame or two in, and
	-- rows grow when Roblox's prices arrive, either of which leaves the page on the section above it.
	local pinned: string? = nil
	local prices = 0
	local rows: { Row } = {}
	local byKey: { [string]: Row } = {}
	local page: ShopItem.Page? = nil
	local cartPage: ShopCart.Page? = nil
	local draw: (any) -> ()
	local showCart: () -> ()

	-- until sales start, one sign says so for the whole shop
	local sign = Tag.new(header, { tag = "soon", text = "Opening soon" }, if compact then 13 else 20)
	sign.Name, sign.AnchorPoint = "OpeningSoon", Vector2.new(0, 0.5)
	sign.Position = UDim2.new(0, if compact then 146 else 262, 0.5, 0)
	sign.Visible = false

	-- the page and its drawers
	local rail = Ui.clear({ Name = "Rail", Position = UDim2.fromOffset(pad, top), Size = UDim2.fromOffset(railWidth, innerHeight), Parent = window })
	local listLeft = pad + railWidth + (if compact then 6 else 12)
	local listWidth = window.Size.X.Offset - listLeft - pad + 8
	local list = Panels.scroller({ Name = "Page", Position = UDim2.fromOffset(listLeft, top - 8), Size = UDim2.fromOffset(listWidth, innerHeight + 16), Parent = window })
	list.AutomaticCanvasSize = Enum.AutomaticSize.None
	local width, windowHeight = listWidth - 24, innerHeight + 16
	local canvas = 0
	-- the item's page or the cart, over the page and its drawers
	local over = Ui.clear({ Name = "Over", Position = UDim2.fromOffset(pad, top - 4), Size = UDim2.fromOffset(innerWidth, innerHeight + 8), Visible = false, ZIndex = 2, Parent = window })

	-- CanvasPosition is in real pixels, everything here in the window's own
	local function pixels(): number
		local real = window.AbsoluteSize.X
		return if real > 0 then real / window.Size.X.Offset else 1
	end

	local tiles: { [string]: ShopTab.Tab } = {}
	local lit: string? = nil
	local jumping = 0
	local function light(id: string)
		if id ~= lit then
			lit = id
			for name, tile in tiles do
				tile.light(name == id)
			end
		end
	end

	local function build(row: Row)
		local holder = Ui.clear({ Name = "Row_" .. row.key, Position = UDim2.fromOffset(0, row.y :: number), Size = UDim2.fromOffset(width, row.height), Parent = list })
		row.holder = holder
		row.shine = Shine.group(holder)
		row.update = row.build(holder, row.shine :: Shine.Group)
	end

	-- draws what is near, hides what is far and lets only what can be seen shine
	local function look()
		local at = list.CanvasPosition.Y / pixels()
		local covered = over.Visible
		local section = SECTIONS[1].id
		for _, row in rows do
			local y = row.y :: number
			local near = y + row.height > at - windowHeight and y < at + windowHeight * 2
			if near and not row.holder then
				build(row)
			end
			if row.holder and row.holder.Visible ~= near then
				row.holder.Visible = near
			end
			if row.shine then
				local lit = not covered and y + row.height > at and y < at + windowHeight
				if row.shine.lit ~= lit then
					row.shine.light(lit)
				end
			end
			if y <= at + windowHeight * 0.35 then
				section = row.section
			end
		end
		if at > 0 and at + windowHeight >= canvas - 4 and #rows > 0 then
			section = rows[#rows].section
		end
		if os.clock() > jumping then
			light(section)
		end
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(look)

	local function goTo(y: number, id: string, glide: boolean)
		light(id)
		local most = math.max(0, canvas - windowHeight)
		local goal = Vector2.new(0, math.clamp(y, 0, most) * pixels())
		if glide and not Anim.reduced() then
			jumping = os.clock() + 0.4
			Anim.tween(list, 0.35, { CanvasPosition = goal }, Enum.EasingStyle.Quart)
		else
			list.CanvasPosition = goal
		end
		look()
	end
	local function jump(id: string, glide: boolean)
		if glide then
			pinned = nil -- the player is choosing now
		end
		-- the row of the deal somebody came for; one that isn't sold now leaves them at its section
		for _, row in rows do
			if not glide and item and table.find(string.split(row.key, "+"), item) then
				goTo((row.y :: number) - (if compact then 2 else 4), row.section, false)
				return
			end
		end
		if id == SECTIONS[1].id then
			goTo(0, id, glide)
			return
		end
		for _, row in rows do
			if row.key == "title_" .. id then
				goTo((row.y :: number) - (if compact then 2 else 4), id, glide)
				return
			end
		end
	end

	local each = math.floor((innerHeight - (#SECTIONS - 1) * (if compact then 5 else 10)) / #SECTIONS)
	local railShine = Shine.group(rail)
	for i, section in SECTIONS do
		tiles[section.id] = ShopTab.new({ Name = "Section_" .. section.id, Position = UDim2.fromOffset(0, (i - 1) * (each + (if compact then 5 else 10))),
			Size = UDim2.fromOffset(railWidth, each), Parent = rail }, compact, section, railShine, i * 0.12, function()
			jump(section.id, true)
		end)
	end

	-- the cart's button and its number
	local size = if compact then 50 else 58
	local cartButton = Ui.button({ parent = header, face = "cyan", text = "", icon = "cart", size = UDim2.fromOffset(size + (if compact then 8 else 12), size),
		anchor = Vector2.new(1, 0), position = UDim2.new(1, -size - 14, 0, 0) }, function()
		if last and not cartPage then
			showCart()
		end
	end)
	cartButton.root.Name = "CartButton"
	-- the coins move over for it
	wallet.Position -= UDim2.fromOffset(size + (if compact then 14 else 22), 0)
	local badge = Ui.badge(cartButton.body, if compact then 20 else 28, UDim2.new(1, -4, 0, 4))

	local view: DealCard.View
	local function cover(on: boolean)
		pinned = nil
		over.Visible = on
		list.Visible, rail.Visible = not on, not on
		look()
	end
	local function shut()
		Panels.clear(over)
		page, cartPage = nil, nil
		cover(false)
	end
	local function refresh()
		local count = ShopCart.count()
		badge(if count > 0 then tostring(count) else nil)
		for id, set in view.carts do
			set(ShopCart.has(id))
		end
		if page then
			page.draw()
		end
		if cartPage then
			cartPage.draw()
		end
	end
	local function toggleCart(id: string)
		if ShopCart.paying() then
			actions.warn("Your cart is being paid for. One moment.")
			return
		elseif ShopCart.has(id) then
			ShopCart.remove(id)
		elseif ShopCart.add(id) then
			Anim.punch(cartButton.body, 1.3)
			Shine.burst(cartButton.body, UDim2.fromScale(0.5, 0.5), C.blue, 14)
		else
			actions.warn(`Your cart is full: {Store.CartMax} things at a time.`)
		end
		refresh()
	end
	local function buy(id: string)
		actions.send("shopSeen", "buy")
		actions.send("buyRobux", id)
	end
	local function showItem(id: string)
		local item = Store.get(id)
		if not item then
			return
		end
		shut()
		cover(true)
		actions.send("shopSeen", "item")
		page = ShopItem.new(over, compact, item, view, innerWidth, innerHeight + 8, {
			buy = buy,
			gift = function(wanted, to)
				actions.send("buyGift", { id = wanted, to = to })
			end,
			ask = function(wanted)
				actions.send("friends", wanted)
			end,
			cart = toggleCart,
			back = shut,
		});
		(page :: ShopItem.Page).draw()
		Anim.open((page :: ShopItem.Page).root, { from = 0.95, rise = 10 })
	end
	showCart = function()
		shut()
		cover(true)
		cartPage = ShopCart.page(over, compact, view, innerWidth, innerHeight + 8, {
			pay = function(ids)
				actions.send("shopSeen", "buy")
				actions.send("buyCart", ids)
			end,
			back = shut,
			changed = refresh,
		})
		refresh()
		Anim.open((cartPage :: ShopCart.Page).root, { from = 0.95, rise = 10 })
	end
	view = {
		compact = compact,
		store = nil,
		tools = {},
		now = 0,
		closed = false,
		open = showItem,
		buy = buy,
		inCart = ShopCart.has,
		carts = {},
	}

	-- builds the rest of the page a row a frame, so nothing is missing when it is scrolled to
	local filling = false
	local function fill()
		if filling then
			return
		end
		filling = true
		task.spawn(function()
			local more = true
			while more and window.Parent do
				more = false
				for _, row in rows do
					if not row.holder then
						build(row)
						look()
						more = true
						break
					end
				end
				task.wait()
			end
			filling = false
		end)
	end

	draw = function(state: any)
		if not state then
			return
		end
		local first = last == nil
		last = state
		Ui.setCoins(coins, state.coins)
		view.store, view.tools, view.now = state.store, state.tools, Workspace:GetServerTimeNow()
		view.closed = not selling(view)
		sign.Visible = view.closed
		if not ShopCart.paying() then
			ShopCart.tidy(view)
		end

		-- A row that shows nothing new keeps its buttons: coins come in many times a second while a worker
		-- earns them, and a press on a button that is replaced meanwhile is lost
		local wanted = plan(view, width, function()
			jump(SECTIONS[1].id, true)
		end)
		local kept: { [string]: Row } = {}
		local y = 0
		for i, row in wanted do
			row.sign ..= `;{view.closed};{prices}`
			local old = byKey[row.key]
			if old and old.sign == row.sign then
				if old.holder and old.y ~= y then
					old.holder.Position = UDim2.fromOffset(0, y)
				end
				wanted[i] = old
				row = old
				byKey[row.key] = nil
			end
			row.y = y
			kept[row.key] = row
			y += row.height + gap
			if row.update then
				row.update(view.store)
			end
		end
		for _, row in byKey do
			if row.holder then
				row.holder:Destroy()
			end
		end
		rows, byKey, canvas = wanted, kept, y - gap + 16
		list.CanvasSize = UDim2.fromOffset(0, canvas)
		if first and start then
			pinned = start
			task.spawn(function()
				for _ = 1, 10 do
					task.wait(0.1)
					if not window.Parent or not pinned then
						return
					end
					jump(pinned, false)
				end
				pinned = nil
			end)
		end
		if pinned then
			jump(pinned, false)
		end
		look()
		fill()
		refresh()
	end
	Prices.load("shop", function()
		prices += 1
		if window.Parent then
			draw(last)
		end
	end)

	open = {
		root = window,
		hearFriends = function(data)
			if page and page.id == data.id then
				page.friends(data.list)
			end
		end,
		hearCart = function(bought)
			if bought and cartPage then
				Shine.burst(over, UDim2.fromScale(0.35, 0.3), C.gold, 26)
			end
			refresh()
		end,
		hearBought = function(id)
			if page and page.id == id then
				page.bought()
			elseif not page and not cartPage then
				Shine.burst(window, UDim2.fromScale(0.5, 0.5), C.gold, 26) -- bought from its card
			end
		end,
	}
	-- pop-ups fit in the header between the name and the coins, so they never cover a button to press
	local slot = if compact then Vector2.new(-94, 34 - 175) else Vector2.new(-132, 52 - 310)
	return { name = "shop", root = window, draw = draw, notices = slot }
end

return Shop
