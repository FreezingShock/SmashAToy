-- A deal in the middle of the screen: the picture, what is inside, one big buy button and NO THANKS.
-- It never opens Roblox's window by itself. When it comes is decided elsewhere; this only draws it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))

local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Prices = require(script.Parent.Prices)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DealPopup = {}

export type Offer = {
	id: string, -- the item in Store
	title: string, -- why it is here: "NOT ENOUGH COINS"
	line: string, -- the same in a sentence
	free: string?, -- how to get there without paying, for a player who is short
}

export type Actions = {
	buy: (string) -> (),
	more: () -> (), -- the item's page in SHOP
	no: () -> (), -- X and NO THANKS
}

type Look = {
	width: number, pad: number, head: number, title: number, line: number,
	art: number, name: number, row: number, gap: number, buy: number, foot: number,
}

local DESKTOP: Look = { width = 600, pad = 18, head = 88, title = 34, line = 21, art = 232, name = 34, row = 62, gap = 8, buy = 76, foot = 42 }
local PHONE: Look = { width = 520, pad = 12, head = 60, title = 25, line = 16, art = 150, name = 24, row = 40, gap = 5, buy = 56, foot = 32 }

local function words(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, color: Color3, face: Font, text: string): TextLabel
	local label = Ui.text({ Name = name, Position = position, Size = size, TextSize = textSize, TextColor3 = color, FontFace = face,
		TextWrapped = false, Text = text, TextScaled = true, ZIndex = 3, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = textSize, MinTextSize = 9, Parent = label })
	return label
end

function DealPopup.new(parent: Instance, compact: boolean, state: any, now: number, offer: Offer, actions: Actions): Frame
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
	local width, pad = look.width, look.pad
	local tall = if #inside == 1 then math.max(look.row, 64) + look.row // 3 else look.row -- one thing alone gets a bigger panel
	local rows = #inside * (tall + look.gap) - look.gap
	local middle = math.max(look.art, look.name + look.gap + rows)
	local freeTall = if offer.free then look.line + look.gap * 2 else 0
	local height = look.head + middle + freeTall + pad + look.buy + look.gap + look.foot + pad

	-- the dim takes the presses, so nothing behind gets hit by one meant for the card
	local root = Ui.make("TextButton", { Name = "DealPopup", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.45, AutoButtonColor = false, Text = "", ZIndex = 30, Parent = parent })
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
	local name = words(card, "ItemName", UDim2.fromOffset(left, y), UDim2.fromOffset(room, look.name), look.name, C.cream, Theme.Fonts.name, item.name)
	name.TextXAlignment = Enum.TextXAlignment.Left
	-- the rows sit in the middle of what is left beside the picture
	local top = y + look.name + look.gap + math.max(0, (middle - look.name - look.gap - rows) // 2)
	DealCard.panels(inside, card, left, top, room, tall, 1)
	y += middle + look.gap

	if offer.free then
		words(card, "Free", UDim2.fromOffset(pad, y + look.gap), UDim2.new(1, -pad * 2, 0, look.line + 4), look.line, C.green,
			Theme.Fonts.body, offer.free)
		y += freeTall
	end
	y += pad - look.gap

	local price = DealCard.robux(Prices.of(item, state.store.member))
	local buy = Ui.button({ parent = card, face = "lime", text = `BUY FOR {price}`, size = UDim2.fromOffset(width - pad * 2, look.buy),
		position = UDim2.fromOffset(pad, y), textSize = math.floor(look.buy * 0.52) }, function()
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

return DealPopup
