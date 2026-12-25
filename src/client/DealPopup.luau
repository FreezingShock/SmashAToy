-- Draws a deal that pops up: `small` is the card that slides in while playing, `new` the same deal on the whole
-- screen. When one comes, and what a press does, is Deals.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DealFacts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DealFacts"))
local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))

local PopupDeals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PopupDeals"))

local Controls = require(script.Parent.Controls)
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

-- `band` holds why it came up (`why`) over the item's name; `art` is also how tall what is inside gets
type Look = {
	width: number, pad: number, gap: number, band: number, why: number, name: number, line: number, art: number, buy: number, foot: number, close: number,
}

local DESKTOP: Look = { width = 620, pad = 16, gap = 10, band = 100, why = 24, name = 60, line = 21, art = 196, buy = 70, foot = 42, close = 46 }
local PHONE: Look = { width = 500, pad = 10, gap = 7, band = 58, why = 15, name = 35, line = 16, art = 128, buy = 48, foot = 32, close = 38 }

local function words(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, color: Color3, face: Font, text: string): TextLabel
	local label = Ui.text({ Name = name, Position = position, Size = size, TextSize = textSize, TextColor3 = color, FontFace = face,
		TextWrapped = false, RichText = true, Text = text, TextScaled = true, ZIndex = 3, Parent = parent })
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
	local inside = DealFacts.panels(item, (DealCard.contents(item, view)))
	local width, pad, gap = look.width, look.pad, look.gap
	local works = offer.works
	local edge = if compact then 4 else 6
	local lineTall = look.line + 6
	local height = edge + look.band + gap + lineTall + gap + look.art + (if offer.free then gap + lineTall else 0) + pad + look.buy + gap + look.foot + pad

	-- the dim takes the presses, so nothing behind gets hit by one meant for the card
	local root = Ui.clear({ Name = "DealPopup", Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = parent })
	local dim = Ui.make("TextButton", { Name = "Dim", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Ui.Cover, Ui.Cover), BackgroundColor3 = C.dark, BackgroundTransparency = 0.12, BorderSizePixel = 0,
		AutoButtonColor = false, Selectable = false, Text = "", Parent = root })
	Theme.gradient(dim, { C.text, DealCard.color(item):Lerp(C.text, 0.5) })
	local card = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height), ZIndex = 2, Parent = root })
	local color = DealCard.color(item)
	BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = card }, color, C.card, if compact then 5 else 8, edge // 2)
	Theme.glow(card, color, 40, 0.35)

	-- like a shop card's: the item's color, and its name the loudest words there are
	DealCard.band(item, false, card, edge, edge, width - edge * 2, look.band, edge // 2, false)
	local side = look.close + pad * 2 -- the same room left and right, so the name stays in the middle beside the X
	local why = words(card, "Title", UDim2.fromOffset(side, edge + (look.band - look.why - look.name) // 2 - 2), UDim2.new(1, -side * 2, 0, look.why + 2),
		look.why, C.text, Theme.Fonts.button, if works then `WORKS ON ALL {#works} MACHINES` else offer.title)
	why.ZIndex = 4
	Theme.outline(why, nil, 0.12)
	DealCard.title(item, { Position = UDim2.fromOffset(side, edge + (look.band - look.why - look.name) // 2 + look.why - 2), Size = UDim2.new(1, -side * 2, 0, look.name + 4),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = card }, look.name, true)
	local y = edge + look.band + gap
	words(card, "Line", UDim2.fromOffset(pad, y), UDim2.new(1, -pad * 2, 0, lineTall), look.line, C.text, Theme.Fonts.body, offer.line)
	y += lineTall + gap

	local art = DealCard.art(item.id, item.hue, item.icon, look.art, look.art, card)
	art.Position, art.ZIndex = UDim2.fromOffset(pad, y), 2
	local shine = Shine.group(root)
	shine.glint(art, { every = 3.5, delay = 0.6 })
	shine.sparkles(art, { count = if compact then 3 else 5, color = C.cream, size = if compact then 14 else 22 })

	-- what is inside fills the space beside the picture
	local left = pad + look.art + gap
	local room = width - left - pad
	if works then
		local each = (room - gap) // 2
		local rows = math.ceil(#works / 2)
		local tall = (look.art - lineTall - gap * rows) // rows
		local tiles = {}
		for n, work in works do
			local column, row = (n - 1) % 2, (n - 1) // 2
			table.insert(tiles, tile(card, work, UDim2.fromOffset(left + column * (each + gap), y + row * (tall + gap)), each, tall, color, 0.3 + n * 0.12))
		end
		Anim.stagger(tiles, { delay = 0.15 })
		words(card, "Note", UDim2.fromOffset(left, y + look.art - lineTall), UDim2.fromOffset(room, lineTall), look.line - 3, C.soft, Theme.Fonts.body, offer.note or "")
	else
		-- a benefit panel's words have a fixed size, so the whole panel is enlarged: on a big screen, and when it is alone
		local grow = (if compact then 1 else 1.2) * (if #inside == 1 then 1.6 else 1)
		local across = if #inside > 3 then 2 else 1
		local list = Ui.clear({ Name = "Inside", Position = UDim2.fromOffset(left, y), Size = UDim2.fromOffset(room / grow, look.art / grow), ZIndex = 3, Parent = card })
		Ui.make("UIScale", { Scale = grow, Parent = list })
		DealCard.panels(inside, list, 0, 0, math.floor(room / grow), DealCard.fill(math.floor(look.art / grow), math.ceil(#inside / across)), across)
	end
	y += look.art

	if offer.free then
		words(card, "Free", UDim2.fromOffset(pad, y + gap), UDim2.new(1, -pad * 2, 0, lineTall), look.line - 1, C.green, Theme.Fonts.body, offer.free)
		y += gap + lineTall
	end
	y += pad

	local price = DealCard.robux(Prices.of(item))
	local taken = plus(card, item, pad, y, if compact then 110 else 150, look.buy, if compact then 23 else 32)
	local buy = Ui.button({ parent = card, face = "lime", text = `BUY FOR {price}`, size = UDim2.fromOffset(width - pad * 2 - taken, look.buy),
		position = UDim2.fromOffset(pad + taken, y), textSize = math.floor(look.buy * 0.52) }, function()
		actions.buy(item.id)
	end)
	buy.root.Name, buy.root.ZIndex = "Buy_" .. item.id, 4
	shine.glint(buy.body, { every = 2.8, delay = 1, strength = 0.8, zIndex = 1 })
	Anim.breathe(buy.body, 1.025, 1.6)
	y += look.buy + gap

	local each = (width - pad * 2 - gap) // 2
	local no = Ui.button({ parent = card, face = "grey", text = "NO THANKS", glow = false, size = UDim2.fromOffset(each, look.foot),
		position = UDim2.fromOffset(pad, y), textSize = math.floor(look.foot * 0.52) }, actions.no)
	no.root.Name, no.root.ZIndex = "NoThanks", 4
	local more = Ui.button({ parent = card, face = "violet", text = "SEE IN SHOP", glow = false, size = UDim2.fromOffset(each, look.foot),
		position = UDim2.fromOffset(width - pad - each, y), textSize = math.floor(look.foot * 0.52) }, actions.more)
	more.root.Name, more.root.ZIndex = "SeeInShop", 4
	for _, button in { no, more } do
		Ui.reach(button.root, button.body, 44, 44)
	end

	side = look.close
	local close = Ui.button({ parent = card, face = "red", text = "X", glow = false, size = UDim2.fromOffset(side, side), anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -edge - 8, 0, edge + (look.band - side) // 2), textSize = math.floor(side * 0.56) }, actions.no)
	Controls.badge(close, "back", { press = actions.no, corner = "bottomLeft", scale = 0.85 })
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
	local what = DealCard.line(item, (DealCard.contents(item, view)))
	local edge = block * 2
	local bar = if compact then 0 else 6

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
		Controls.badge(close, "back", { press = actions.no, corner = "bottomLeft", scale = 0.85 })
		close.root.Name, close.root.ZIndex = "CloseDeal", 6
		Ui.reach(close.root, close.body, 44, 44)
	end

	-- the bar at the bottom runs out for the card only, so the words beside it say the deal stays. A phone has no room for
	-- the words, so it has no bar either
	local art: GuiObject
	local gives = if offer.works then "Press PLAY from anywhere, no walking" else what
	local struck = DealCard.struck(item)
	local function gift(x: number, y: number, wide: number, tall: number, size: number)
		local label = left("Gives", x, y, wide, size, C.text, Theme.Fonts.name, gives)
		label.Size, label.TextWrapped = UDim2.fromOffset(wide, tall), true
	end
	local function under(name: string, x: number, y: number, wide: number, text: string, tint: Color3, align: Enum.TextXAlignment?)
		return Struck.text({ Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, 14), TextSize = 13,
			TextXAlignment = align or Enum.TextXAlignment.Center, TextColor3 = tint, FontFace = Theme.Fonts.body, Text = text, ZIndex = 3, Parent = body })
	end
	if compact then
		local side = height - edge * 2 - bar - 2
		art = DealCard.art(item.id, item.hue, item.icon, side, side, body)
		art.Position = UDim2.fromOffset(edge, edge)
		local close, buyWide = 36, 96
		local x = edge + side
		local buyX = width - edge - close - 6 - buyWide
		local room = buyX - x - 6
		DealCard.band(item, false, body, x, edge, room, 27, block, false)
		DealCard.title(item, { Position = UDim2.fromOffset(x + 7, edge + 1), Size = UDim2.fromOffset(room - 12, 25), Parent = body }, 24, true)
		gift(x + 7, edge + 28, room - 10, side - 28, 15)
		-- the crossed-out price goes under the button, which gets lower for it
		buyButton(buyX, edge + 1, buyWide, side - (if struck then 15 else 2), price)
		if struck then
			under("Before", buyX, edge + side - 13, buyWide, `{struck} with Plus`, C.blue)
		end
		closeButton(width - edge - close, edge + (side - close) // 2, close)
	else
		local bandTall, foot = 42, 15
		DealCard.band(item, false, body, edge, edge, width - edge * 2, bandTall, block, false)
		DealCard.title(item, { Position = UDim2.fromOffset(edge + 10, edge + 1), Size = UDim2.fromOffset(width - edge * 2 - 58, bandTall - 2), Parent = body }, 36, true)
		closeButton(width - edge - 38, edge + 4, 34)
		local y = edge + bandTall + 7
		local side = height - y - foot - bar - edge - 4
		art = DealCard.art(item.id, item.hue, item.icon, side, side, body)
		art.Position = UDim2.fromOffset(edge + 7, y)
		local x = edge + 7 + side + 9
		local room = width - x - edge - 7
		local buyTall = 38
		gift(x, y - 2, room, side - buyTall - 2, 20)
		buyButton(x, y + side - buyTall, room, buyTall, `BUY {price}`)
		under("Also", edge + 7, y + side + 2, 110, "Also in SHOP", C.soft, Enum.TextXAlignment.Left)
		if struck then
			under("Before", width - edge - 7 - 160, y + side + 2, 160, `{struck} with Roblox Plus`, C.blue, Enum.TextXAlignment.Right)
		end
	end
	art.ZIndex = 3
	shine.sparkles(art, { count = if compact then 2 else 3, color = C.cream, size = if compact then 10 else 16 })
	local track = Ui.box({ Name = "Stay", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, edge, 1, -edge), Size = UDim2.new(1, -edge * 2, 0, bar),
		BackgroundColor3 = C.well, Visible = not compact, ZIndex = 4, Parent = body })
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
