-- Draws a deal that pops up: `small` is the card that slides in while playing, `new` the same deal on the whole
-- screen. When one comes, and what a press does, is Deals.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))

local PopupDeals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PopupDeals"))

local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Prices = require(script.Parent.Prices)
local Shine = require(script.Parent.Shine)
local Struck = require(script.Parent.Struck)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DealPopup = {}

export type Actions = {
	buy: (string) -> (),
	more: () -> (), -- the whole screen from the small card, SHOP from the whole screen
	no: () -> (), -- X and NO THANKS
}

type Look = {
	width: number, pad: number, head: number, title: number, line: number,
	art: number, name: number, row: number, gap: number, buy: number, foot: number,
}

local DESKTOP: Look = { width = 860, pad = 22, head = 118, title = 54, line = 26, art = 304, name = 46, row = 74, gap = 9, buy = 98, foot = 50 }
local PHONE: Look = { width = 640, pad = 12, head = 60, title = 28, line = 17, art = 158, name = 26, row = 40, gap = 5, buy = 60, foot = 34 }

local function words(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, color: Color3, face: Font, text: string): TextLabel
	local label = Ui.text({ Name = name, Position = position, Size = size, TextSize = textSize, TextColor3 = color, FontFace = face,
		TextWrapped = false, Text = text, TextScaled = true, ZIndex = 3, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = textSize, MinTextSize = 9, Parent = label })
	return label
end

-- one machine the pass works on: its icon, its name, and a tick that stamps on
local function tile(parent: Instance, work: any, position: UDim2, width: number, height: number, color: Color3, delay: number): Frame
	local panel = BookParts.panel({ Name = "Works_" .. work.name, Position = position, Size = UDim2.fromOffset(width, height), ZIndex = 3,
		Parent = parent }, color, color:Lerp(C.ink, 0.72), 4, 2)
	local icon = height - 16
	Icons.new(work.icon, icon, panel.root).Position = UDim2.fromOffset(8, 7)
	local x, mark = icon + 16, math.floor(height * 0.4)
	local name = words(panel.root, "Name", UDim2.fromOffset(x, 4), UDim2.fromOffset(width - x - mark - 12, height - 10), math.floor(height * 0.3),
		C.text, Theme.Fonts.button, work.name)
	name.TextXAlignment, name.TextWrapped = Enum.TextXAlignment.Left, true
	local check = Icons.new("check", mark, panel.root)
	check.Position = UDim2.new(1, -mark - 8, 0.5, -mark // 2)
	Anim.stamp(check, 2.4, -20, delay)
	return panel.root
end

-- With Roblox Plus: the crossed-out normal price, left of the buy button. Returns how much width it takes.
local function plus(parent: Instance, item: any, x: number, y: number, width: number, height: number, size: number): number
	local struck = DealCard.struck(item)
	if not struck then
		return 0
	end
	local small = math.floor(size * 0.55)
	local top = y + (height - size - small - 6) // 2
	Struck.text({ Name = "Before", Position = UDim2.fromOffset(x, top), Size = UDim2.fromOffset(width, size + 4), TextSize = size, FontFace = Theme.Fonts.value,
		Text = struck, ZIndex = 3, Parent = parent })
	words(parent, "WithPlus", UDim2.fromOffset(x, top + size + 3), UDim2.fromOffset(width, small + 3), small, C.blue, Theme.Fonts.body, "with Roblox Plus")
	return width + 8
end

function DealPopup.new(parent: Instance, compact: boolean, state: any, now: number, offer: PopupDeals.Offer, actions: Actions): Frame
	local item = Store.get(offer.id) :: any
	local look = if compact then PHONE else DESKTOP
	local view: DealCard.View = { compact = compact, store = state.store, tools = state.tools, now = now, closed = false,
		open = actions.more, buy = actions.buy, inCart = function()
			return false
		end, carts = {} }
	local inside = {}
	for _, content in (DealCard.contents(item, view)) do
		table.insert(inside, DealCard.benefit(content))
	end
	if item.kind == "pass" then
		table.insert(inside, { label = "Yours forever", value = item.about, icon = item.icon, hue = item.hue })
	end
	local width, pad = look.width, look.pad
	local tall = if #inside == 1 then math.max(look.row, 64) + look.row // 3 else look.row -- one thing alone gets a bigger panel
	local rows = #inside * (tall + look.gap) - look.gap
	local works = offer.works
	local tileTall = if compact then 40 else 84
	if works then -- two tiles across, and the small print under them
		rows = math.ceil(#works / 2) * (tileTall + look.gap) + look.line + 4
	end
	local middle = math.max(look.art, look.name + look.gap + rows)
	local freeTall = if offer.free then look.line + look.gap * 2 else 0
	local height = look.head + middle + freeTall + pad + look.buy + look.gap + look.foot + pad

	-- the dim takes the presses, so nothing behind gets hit by one meant for the card
	local root = Ui.clear({ Name = "DealPopup", Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = parent })
	local dim = Ui.make("TextButton", { Name = "Dim", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Ui.Cover, Ui.Cover), BackgroundColor3 = C.dark, BackgroundTransparency = 0.12, BorderSizePixel = 0,
		AutoButtonColor = false, Selectable = false, Text = "", Parent = root })
	Theme.gradient(dim, { C.text, DealCard.color(item):Lerp(C.text, 0.5) })
	local card = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height), ZIndex = 2, Parent = root })
	local color = DealCard.color(item)
	BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = card }, color, C.card, if compact then 5 else 8, if compact then 3 else 4)
	Theme.glow(card, color, 40, 0.35)

	local title = words(card, "Title", UDim2.fromOffset(pad + 40, if compact then 8 else 14), UDim2.new(1, -pad * 2 - 80, 0, look.title + 4),
		look.title, C.text, Theme.Fonts.button, offer.title)
	Theme.marquee(title)
	Theme.outline(title, nil, 0.1)
	words(card, "Line", UDim2.fromOffset(pad, (if compact then 8 else 14) + look.title + 6), UDim2.new(1, -pad * 2, 0, look.line + 4),
		look.line, C.soft, Theme.Fonts.body, offer.line)

	local y = look.head
	local art = DealCard.art(item.id, item.hue, item.icon, look.art, middle, card)
	art.Position, art.ZIndex = UDim2.fromOffset(pad, y), 2
	local shine = Shine.group(root)
	shine.glint(art, { every = 3.5, delay = 0.6 })
	shine.sparkles(art, { count = if compact then 3 else 5, color = C.cream, size = if compact then 14 else 22 })

	local left = pad + look.art + pad
	local room = width - left - pad
	local name = words(card, "ItemName", UDim2.fromOffset(left, y), UDim2.fromOffset(room, look.name), look.name, C.cream, Theme.Fonts.name, if works then `WORKS ON ALL {#works}` else item.name)
	name.TextXAlignment = Enum.TextXAlignment.Left
	-- the rows sit in the middle of what is left beside the picture
	local top = y + look.name + look.gap + math.max(0, (middle - look.name - look.gap - rows) // 2)
	if works then
		local each = (room - look.gap) // 2
		local tiles = {}
		for n, work in works do
			local column, row = (n - 1) % 2, (n - 1) // 2
			table.insert(tiles, tile(card, work, UDim2.fromOffset(left + column * (each + look.gap), top + row * (tileTall + look.gap)),
				each, tileTall, color, 0.3 + n * 0.12))
		end
		Anim.stagger(tiles, { delay = 0.15 })
		words(card, "Note", UDim2.fromOffset(left, top + math.ceil(#works / 2) * (tileTall + look.gap)), UDim2.fromOffset(room, look.line + 4),
			look.line - (if compact then 3 else 6), C.soft, Theme.Fonts.body, offer.note or "").TextXAlignment = Enum.TextXAlignment.Left
	else
		-- a benefit panel's words have a fixed size, so on a big screen the whole panel is enlarged
		local grow = if compact then 1 else 1.2
		local list = Ui.clear({ Name = "Inside", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(room / grow, rows / grow), ZIndex = 3, Parent = card })
		Ui.make("UIScale", { Scale = grow, Parent = list })
		DealCard.panels(inside, list, 0, 0, math.floor(room / grow), math.floor(tall / grow), 1)
	end
	y += middle + look.gap

	if offer.free then
		words(card, "Free", UDim2.fromOffset(pad, y + look.gap), UDim2.new(1, -pad * 2, 0, look.line + 4), look.line, C.green,
			Theme.Fonts.body, offer.free)
		y += freeTall
	end
	y += pad - look.gap

	local price = DealCard.robux(Prices.of(item))
	local taken = plus(card, item, pad, y, if compact then 130 else 200, look.buy, if compact then 26 else 42)
	local buy = Ui.button({ parent = card, face = "lime", text = `BUY FOR {price}`, size = UDim2.fromOffset(width - pad * 2 - taken, look.buy),
		position = UDim2.fromOffset(pad + taken, y), textSize = math.floor(look.buy * 0.52) }, function()
		actions.buy(item.id)
	end)
	buy.root.Name, buy.root.ZIndex = "Buy_" .. item.id, 4
	shine.glint(buy.body, { every = 2.8, delay = 1, strength = 0.8, zIndex = 1 })
	Anim.breathe(buy.body, 1.025, 1.6)
	y += look.buy + look.gap

	local each = (width - pad * 2 - look.gap) // 2
	local no = Ui.button({ parent = card, face = "grey", text = "NO THANKS", glow = false, size = UDim2.fromOffset(each, look.foot),
		position = UDim2.fromOffset(pad, y), textSize = math.floor(look.foot * 0.52) }, actions.no)
	no.root.Name, no.root.ZIndex = "NoThanks", 4
	local more = Ui.button({ parent = card, face = "violet", text = "SEE IN SHOP", glow = false, size = UDim2.fromOffset(each, look.foot),
		position = UDim2.fromOffset(width - pad - each, y), textSize = math.floor(look.foot * 0.52) }, actions.more)
	more.root.Name, more.root.ZIndex = "SeeInShop", 4

	local side = if compact then 34 else 46
	local close = Ui.button({ parent = card, face = "red", text = "X", glow = false, size = UDim2.fromOffset(side, side), anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -8, 0, 8), textSize = math.floor(side * 0.56) }, actions.no)
	close.root.Name, close.root.ZIndex = "CloseDeal", 6
	Ui.reach(close.root, close.body, 48, 48)
	Anim.open(card)
	Ui.select(no.root) -- a gamepad starts on NO THANKS, so a stray press buys nothing
	return root
end

export type Small = {
	root: Frame,
	time: (share: number) -> (), -- how much of its stay is left, 1 to 0
	leave: () -> (),
}

-- what the item gives, in one short line
local function gives(inside: { any }, item: any): string
	if item.kind == "pass" then
		return item.about
	end
	local parts = {}
	for _, content in inside do
		table.insert(parts, Store.describe(content))
	end
	return table.concat(parts, " + ")
end

-- `slot` is HudLayout's `deal`. The bar is how long the card stays, not the deal, so the words beside it say so.
function DealPopup.small(parent: Instance, compact: boolean, slot: any, state: any, now: number, offer: PopupDeals.Offer, actions: Actions): Small
	local item = Store.get(offer.id) :: any
	local view: DealCard.View = { compact = compact, store = state.store, tools = state.tools, now = now, closed = false,
		open = actions.more, buy = actions.buy, inCart = function()
			return false
		end, carts = {} }
	local color = DealCard.color(item)
	local width, height = slot.width, slot.height
	local place = if slot.right then UDim2.new(1, -slot.right, 1, -slot.bottom) else UDim2.new(0.5, width / 2, 1, -slot.bottom)
	-- pressing it anywhere but the buttons opens the whole screen
	local root = Ui.clear({ Name = "SmallDeal", AnchorPoint = Vector2.new(1, 1), Position = place, Size = UDim2.fromOffset(width, height), ZIndex = 8, Parent = parent })
	local open, body = Anim.tile({ Name = "OpenDeal", Size = UDim2.fromScale(1, 1), Parent = root }, { hover = 1.015, press = 0.98 })
	body.BackgroundTransparency = 1
	open.Activated:Connect(function()
		Ui.onPress()
		actions.more()
	end)
	local block = if compact then 2 else 3
	BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = body }, color, color:Lerp(C.ink, 0.72), if compact then 4 else 6, block)
	Theme.glow(body, color, if compact then 16 else 26, 0.35)
	local shine = Shine.group(root)
	local price = DealCard.robux(Prices.of(item))
	local what = gives((DealCard.contents(item, view)), item)
	local edge = block * 2
	local bar = if compact then 4 else 7

	local function left(name: string, x: number, y: number, wide: number, size: number, tint: Color3, face: Font, text: string)
		local label = words(body, name, UDim2.fromOffset(x, y), UDim2.fromOffset(wide, size + 3), size, tint, face, text)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	local function buyButton(x: number, y: number, wide: number, tall: number, text: string)
		local buy = Ui.button({ parent = root, face = "lime", text = text, size = UDim2.fromOffset(wide, tall), position = UDim2.fromOffset(x, y),
			textSize = math.floor(tall * 0.54) }, function()
			actions.buy(item.id)
		end)
		buy.root.Name, buy.root.ZIndex = "Buy_" .. item.id, 4
		shine.glint(buy.body, { every = 2.8, delay = 1, strength = 0.8, zIndex = 1 })
	end
	local function closeButton(x: number, y: number, side: number)
		local close = Ui.button({ parent = root, face = "red", text = "X", glow = false, size = UDim2.fromOffset(side, side),
			position = UDim2.fromOffset(x, y), textSize = math.floor(side * 0.56) }, actions.no)
		close.root.Name, close.root.ZIndex = "CloseDeal", 6
		Ui.reach(close.root, close.body, 44, 44)
	end

	-- the bar runs out for the card only
	local function also(right: number, y: number, size: number)
		words(body, "Also", UDim2.new(1, -right - 90, 0, y), UDim2.fromOffset(90, size + 3), size, C.muted, Theme.Fonts.button, "ALSO IN SHOP").TextXAlignment = Enum.TextXAlignment.Right
	end

	local art: GuiObject
	if compact then
		local side = height - edge * 2 - bar - 2
		art = DealCard.art(item.id, item.hue, item.icon, side, side, body)
		art.Position = UDim2.fromOffset(edge, edge)
		local x, right = edge + side + 8, 44
		local buyWide = 116
		local room = width - x - buyWide - right - 14
		also(width - x - room, 4, 11)
		left("Title", x, 4, room - 72, 13, C.cream, Theme.Fonts.button, offer.title)
		left("ItemName", x, 19, room, 16, C.text, Theme.Fonts.name, item.name)
		left("Gives", x, 38, room, 12, C.soft, Theme.Fonts.body, if offer.works then "Press PLAY anywhere. No walking." else what)
		-- the crossed-out price goes under the button, which gets lower for it
		local struck = DealCard.struck(item)
		buyButton(width - right - buyWide - 6, 6, buyWide, height - (if struck then 30 else 18), `BUY {price}`)
		if struck then
			Struck.text({ Name = "Before", Position = UDim2.fromOffset(width - right - buyWide - 6, height - 23), Size = UDim2.fromOffset(buyWide, 13), TextSize = 10,
				TextColor3 = C.blue, FontFace = Theme.Fonts.body, Text = `{struck} with Roblox Plus`, ZIndex = 3, Parent = body })
		end
		closeButton(width - right + 2, 10, 34)
	else
		also(54, 13, 14)
		left("Title", edge + 10, 9, width - 150, 24, C.cream, Theme.Fonts.button, offer.title)
		closeButton(width - 44, 7, 34)
		art = DealCard.art(item.id, item.hue, item.icon, 84, 84, body)
		art.Position = UDim2.fromOffset(edge + 8, 40)
		local x = edge + 8 + 84 + 12
		local room = width - x - edge - 8
		left("ItemName", x, 38, room, 25, C.text, Theme.Fonts.name, item.name)
		if offer.works then
			left("Gives", x, 66, room, 17, C.green, Theme.Fonts.body, "Press PLAY anywhere.")
			local chips, each = {}, (room - 18) // 4
			for n, work in offer.works do
				local chip = BookParts.panel({ Name = "Works_" .. work.name, Position = UDim2.fromOffset(x + (n - 1) * (each + 6), 89),
					Size = UDim2.fromOffset(each, 35), ZIndex = 3, Parent = body }, color, color:Lerp(C.ink, 0.72), 3, 2)
				Icons.new(work.icon, 26, chip.root).Position = UDim2.fromOffset((each - 26) // 2, 3)
				table.insert(chips, chip.root)
			end
			Anim.stagger(chips, { delay = 0.3 })
		elseif #what > 34 then
			local list = left("Gives", x, 67, room, 40, C.green, Theme.Fonts.body, what)
			list.TextWrapped, list.TextYAlignment = true, Enum.TextYAlignment.Top;
			(list:FindFirstChildOfClass("UITextSizeConstraint") :: any).MaxTextSize = 16
		else
			left("Gives", x, 67, room, 17, C.green, Theme.Fonts.body, what)
			left("Line", x, 90, room, 15, C.soft, Theme.Fonts.body, offer.line)
		end
		local taken = plus(body, item, edge + 8, 130, 104, 40, 20)
		buyButton(edge + 8 + taken, 130, width - edge * 2 - 16 - taken, 40, `BUY FOR {price}`)
	end
	art.ZIndex = 3
	shine.sparkles(art, { count = if compact then 2 else 3, color = C.cream, size = if compact then 10 else 16 })
	local track = Ui.box({ Name = "Stay", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, edge, 1, -edge), Size = UDim2.new(1, -edge * 2, 0, bar),
		BackgroundColor3 = C.well, ZIndex = 4, Parent = body })
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, ZIndex = 5, Parent = track })

	local away = if slot.right then Vector2.new(width + slot.right + 40, 0) else Vector2.new(0, height + slot.bottom + 30)
	Anim.slide(root, away)
	return { root = root, time = function(share)
		fill.Size = UDim2.fromScale(share, 1)
	end, leave = function()
		root.Name = "SmallDealLeaving"
		root.Interactable = false
		Anim.tween(root, Anim.Time.popupOut, { Position = place + UDim2.fromOffset(away.X, away.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(Anim.Time.popupOut + 0.05, function()
			root:Destroy()
		end)
	end }
end

return DealPopup
