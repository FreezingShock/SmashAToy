-- The shop window: a list of sections on the left, the chosen one on the right. The top five are the
-- Robux shop (Store.luau says what is in it); the ones below are paid with coins (CoinShop.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Store = require(Shared:WaitForChild("Store"))

local CoinShop = require(script.Parent.CoinShop)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Shop = {}

type Layout = { list: ScrollingFrame, view: DealCard.View, width: number, order: number }

-- pieces of a Robux page --------------------------------------------------------------

local function gapOf(page: Layout): number
	return if page.view.compact then 10 else 16
end

local function widthOf(page: Layout, across: number): number
	return math.floor((page.width - gapOf(page) * (across - 1)) / across)
end

-- a title with its icon, and a short note on the right (which may hold Rich colors)
local function heading(page: Layout, text: string, note: string?, hue: string, icon: string)
	local compact = page.view.compact
	page.order += 1
	local height = if compact then 24 else 36
	local line = Ui.clear({ Size = UDim2.fromOffset(page.width, height), LayoutOrder = page.order, Parent = page.list })
	Icons.new(icon, height, line).Position = UDim2.new()
	local title = Ui.text({ Position = UDim2.fromOffset(height + 8, 1), Size = UDim2.new(1, -height - 8, 1, 0), FontFace = Theme.Fonts.button,
		TextSize = if compact then 19 else 30, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = text, Parent = line })
	local face = Theme.Faces[hue]
	Theme.gradient(title, { face[2], face[1] })
	Theme.outline(title)
	if note then
		Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.body, TextSize = if compact then 13 else 18, TextColor3 = C.soft,
			RichText = true, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = note, Parent = line })
	end
end

-- one row of cards, centred so a short last row does not leave a hole on the right
local function row(page: Layout, height: number): Frame
	page.order += 1
	local holder = Ui.clear({ Size = UDim2.fromOffset(page.width, height), LayoutOrder = page.order, Parent = page.list })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, gapOf(page)), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
	return holder
end

local function shown(list: { any }, page: Layout): { any }
	local out = {}
	for _, item in list do
		local status = DealCard.status(item, page.view)
		if status ~= "hidden" and status ~= "gone" then
			table.insert(out, item)
		end
	end
	return out
end

local function wide(page: Layout, list: { any }, across: number)
	local width = widthOf(page, across)
	for start = 1, #list, across do
		-- each row is only as tall as its own fullest card
		local lines, last = 1, math.min(#list, start + across - 1)
		for i = start, last do
			lines = math.max(lines, DealCard.lines(list[i], page.view, width))
		end
		local holder = row(page, DealCard.wideHeight(page.view.compact, width, lines))
		for i = start, last do
			DealCard.wide(list[i], page.view, width, lines, i, holder)
		end
	end
end

local function square(page: Layout, list: { any })
	local compact = page.view.compact
	local across = if compact then 2 else 4
	for start = 1, #list, across do
		local holder = row(page, if compact then DealCard.RowHeight else DealCard.SquareHeight)
		for i = start, math.min(#list, start + across - 1) do
			DealCard.square(list[i], page.view, widthOf(page, across), i, holder)
		end
	end
end

local function memberStrip(page: Layout)
	local compact, member = page.view.compact, page.view.store.member
	page.order += 1
	local height = if compact then 76 else 132
	local strip = Ui.card({ Name = "Member", Size = UDim2.fromOffset(page.width, height), LayoutOrder = page.order, Parent = page.list }, C.blue)
	local artWidth = math.floor((height - 12) * 1.5)
	DealCard.art("member", "violet", "plus", artWidth, height - 12, strip).Position = UDim2.fromOffset(6, 6)
	Ui.text({ Position = UDim2.fromOffset(artWidth + 20, if compact then 8 else 18), Size = UDim2.new(1, -artWidth - 30, 0, if compact then 22 else 34),
		TextSize = if compact then 17 else 27, TextColor3 = C.blue, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = if member then "You have member prices" else "Members pay less", Parent = strip })
	Ui.text({ Position = UDim2.fromOffset(artWidth + 20, if compact then 32 else 56), Size = UDim2.new(1, -artWidth - 30, 0, if compact then 32 else 50),
		FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 17, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, RichText = true, Parent = strip,
		Text = if member
			then `Smaller items {Rich.paint("cost less", C.green)} for you, every day. The prices you see already count it.`
			else `Smaller items {Rich.paint("cost less", C.green)} every day with {Rich.paint("Roblox Plus", C.blue)} or {Rich.paint("Premium", C.gold)}.` })
end

-- the Robux sections --------------------------------------------------------------------

local function split(page: Layout, list: { any }): ({ any }, { any })
	local ready, later = {}, {}
	for _, item in shown(list, page) do
		table.insert(if DealCard.status(item, page.view) == "soon" then later else ready, item)
	end
	return ready, later
end

local function deals(page: Layout)
	local hot, ends = Store.hotDeals(page.view.now)
	hot = shown(hot, page)
	if #hot > 0 then
		heading(page, "HOT DEALS", `New ones in {Rich.paint(Store.timeLeft(ends - page.view.now), C.gold)}`, "yellow", "timer")
		wide(page, hot, 2)
	end
	local first = shown(Store.Products.first, page)
	if #first > 0 then
		heading(page, "FIRST TIME DEALS", `{Rich.paint("One of each", C.pink)}, no rush`, "pink", "gift")
		wide(page, first, math.clamp(#first, 2, 3))
	end
	memberStrip(page)
end

local TITLES = {
	passes = { text = "GAME PASSES", hue = "violet", icon = "ticket_gold", note = `Buy once, keep {Rich.paint("forever", C.green)}` },
	bundles = { text = "BUNDLES", hue = "pink", icon = "machine", note = `Open {Rich.paint("everything inside", C.pink)} right away` },
	boosts = { text = "BOOSTS", hue = "cyan", icon = "potion_power", note = `Time only runs {Rich.paint("while you play", C.blue)}` },
	coins = { text = "COINS", hue = "yellow", icon = "coins", note = `Your first of each pack is {Rich.paint("doubled", C.gold)}` },
}

local function plain(name: string): (Layout) -> ()
	return function(page)
		local list = if name == "passes" then Store.Passes else (Store.Products :: any)[name]
		local ready, later = split(page, list)
		local draw = if name == "bundles"
			then function(items: { any })
				wide(page, items, 2)
			end
			else function(items: { any })
				square(page, items)
			end
		-- what can be bought comes first; the rest says COMING SOON on its button
		for _, item in later do
			table.insert(ready, item)
		end
		if #ready > 0 then
			local title = (TITLES :: any)[name]
			heading(page, title.text, title.note, title.hue, title.icon)
			draw(ready)
		end
	end
end

local ROBUX = {
	{ id = "deals", label = "DEALS", face = "red", icon = "gift", draw = deals },
	{ id = "passes", label = "PASSES", face = "violet", icon = "ticket_gold", draw = plain("passes") },
	{ id = "bundles", label = "BUNDLES", face = "pink", icon = "machine", draw = plain("bundles") },
	{ id = "boosts", label = "BOOSTS", face = "cyan", icon = "potion_power", draw = plain("boosts") },
	{ id = "coins", label = "COINS", face = "yellow", icon = "coins", draw = plain("coins") },
}

-- what this shop shows, so it is only drawn again when that changes
function Shop.shownBy(state: any): string
	local store = state.store
	local parts = { tostring(store.member), tostring(store.restricted) }
	for _, item in Store.All do
		table.insert(parts, if store.passes[item.id] then "p" else tostring(store.purchases[item.id] or 0))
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

-- `start` is the section to open on, and `item` the card to describe in it
function Shop.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?, item: string?): Panels.Panel
	if start and item then
		CoinShop.pick(start, item)
	end
	local window, header = Panels.frame(parent, compact, C.pink, "SHOP")
	local coins = Panels.closeAndCoins(header, compact, actions.close)
	local pad = if compact then 14 else 28
	local top = if compact then 62 else 100
	local railWidth = if compact then 116 else 176
	local tab: string? = start
	local last: any = nil
	local drawn: string? = nil
	local draw: (any) -> ()

	-- the sections
	local rail = Panels.scroller({ Name = "Sections", Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(0, railWidth + 18, 1, -top - pad + 16), Parent = window })
	if compact then
		rail.ScrollBarThickness = 3
	end
	Ui.make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder, Parent = rail })
	local tabs = {}
	local order = 0
	local function addTab(section: any)
		order += 1
		local height = if compact then 34 else 48
		local button = Ui.button({ parent = rail, face = section.face, text = section.label, glow = false, icon = section.icon,
			size = UDim2.new(1, 0, 0, height), order = order, textSize = if compact then 14 else 21 }, function()
			tab = section.id
			draw(last)
		end)
		button.root.Name = "Section_" .. section.id
		tabs[section.id] = { button = button, section = section }
	end
	local function groupName(text: string, color: Color3)
		order += 1
		Ui.text({ Size = UDim2.new(1, 0, 0, if compact then 14 else 18), LayoutOrder = order, FontFace = Theme.Fonts.body,
			TextSize = if compact then 12 else 15, TextColor3 = color, Text = text, Parent = rail })
	end
	if not compact then -- a phone has no room to spare: the cut-off last button shows there is more
		groupName("Paid with Robux", C.green)
	end
	for _, section in ROBUX do
		addTab(section)
	end
	groupName("Paid with coins", C.gold)
	for _, section in CoinShop.Sections do
		addTab(section)
	end

	local bodyX = pad + railWidth + (if compact then 6 else 10)
	local body = Ui.clear({ Name = "Body", Position = UDim2.fromOffset(bodyX, top - 8),
		Size = UDim2.new(1, -bodyX - pad + 8, 1, -top - pad + 16), Parent = window })
	local bodyWidth = (if compact then 804 else 1120) - bodyX - pad + 8

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		local view: DealCard.View = {
			compact = compact,
			store = state.store,
			tools = state.tools,
			now = Workspace:GetServerTimeNow(),
			buy = function(id)
				actions.send("buyRobux", id)
			end,
		}
		if not tab or not tabs[tab] then
			tab = if selling(view) then "deals" else "tools"
		end
		for name, entry in tabs do
			entry.button.setFace(if name == tab then entry.section.face else "grey")
		end
		local section = tabs[tab].section
		if section.list then
			CoinShop.draw(section, body, state, compact, actions, function()
				draw(last)
			end)
			drawn = tab
			return
		end
		local old = body:FindFirstChild("Page") :: ScrollingFrame?
		local scroll = if old and drawn == tab then old.CanvasPosition else nil
		Panels.clear(body)
		local list = Panels.scroller({ Name = "Page", Size = UDim2.fromScale(1, 1), Parent = body })
		Ui.make("UIListLayout", { Padding = UDim.new(0, if compact then 8 else 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
		section.draw({ list = list, view = view, width = bodyWidth - 24, order = 0 })
		if scroll then
			list.CanvasPosition = scroll
		end
		drawn = tab
	end
	Prices.load(function()
		if window.Parent then
			draw(last)
		end
	end)

	return { name = "shop", root = window, draw = draw }
end

-- running boosts, for the main screen --------------------------------------------------------

-- small pills with the time left; returns what to call with the server's state, and with nil to only count down
function Shop.boostPills(parent: Instance, compact: boolean): (any?) -> ()
	local pills = {}
	for i, id in Store.BoostOrder do
		local item = Store.get(Store.Boosts[id].item) :: any
		local height = if compact then 22 else 30
		local pill = Ui.box({ Name = "Boost_" .. id, Size = UDim2.fromOffset(0, height), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i,
			BackgroundColor3 = C.well, Visible = false, Parent = parent }, height)
		Ui.border(pill, 2, Theme.Faces[item.hue][1])
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = pill })
		Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 9), Parent = pill })
		Icons.new(item.icon, height - 4, pill).LayoutOrder = 1
		local time = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = if compact then 12 else 16,
			TextWrapped = false, LayoutOrder = 2, Text = "", Parent = pill })
		pills[id] = { pill = pill, time = time }
	end
	local boosts, since = {}, 0
	return function(state: any?)
		if state then
			boosts, since = state.store.boosts, os.clock()
		end
		for id, entry in pills do
			local left = (boosts[id] or 0) - (os.clock() - since)
			entry.pill.Visible = left > 0
			if left > 0 then
				entry.time.Text = Store.minutes(math.ceil(left / 60))
			end
		end
	end
end

return Shop
