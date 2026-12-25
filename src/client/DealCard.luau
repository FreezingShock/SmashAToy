-- One pass, product or deal in the Robux shop: a pixel panel with its picture, what is inside as small
-- benefit panels, and the price on the darker bar. Pressing a card opens its page (ShopItem.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DealFacts = require(Shared:WaitForChild("DealFacts"))
local DealSheet = require(Shared:WaitForChild("DealSheet"))
local Store = require(Shared:WaitForChild("Store"))
local StoreIds = require(Shared:WaitForChild("StoreIds"))

local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local Icons = require(script.Parent.Icons)
local Preload = require(script.Parent.Preload)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Struck = require(script.Parent.Struck)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DealCard = {}

export type View = {
	compact: boolean,
	store: any, -- Checkout.state from the server
	tools: { [string]: boolean },
	now: number,
	closed: boolean, -- nothing is on sale yet, so no card is dimmed for it
	open: (string) -> (), -- the item's own page
	buy: (string) -> (), -- straight to Roblox's own window
	inCart: (string) -> boolean,
	carts: { [string]: (boolean) -> () }, -- lights an item's cart button; filled by the cards
}

-- the item's icon on its color, for a picture that is not uploaded or still loading
local function plainArt(hue: string, icon: string, width: number, height: number, parent: Instance): GuiObject
	local face = Theme.Faces[hue]
	local well = Ui.box({ Name = "Art", Size = UDim2.fromOffset(width, height), BackgroundColor3 = C.text, Parent = parent })
	Theme.gradient(well, { face[1], face[3] })
	local size = math.floor(math.min(width, height) * 0.86)
	local drawing = Icons.new(icon, size, well)
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
	return well
end

-- The item's picture filling width x height. A wide shape shows the middle band of the picture.
function DealCard.art(id: string, hue: string, icon: string, width: number, height: number, parent: Instance): GuiObject
	local cell = (DealSheet :: any)[id]
	local sheet = cell and StoreIds.sheets[cell[1]] or 0
	if sheet ~= 0 then
		local w, h = cell[4], cell[5]
		local showW, showH = w, h
		if width / height > w / h then
			showH = math.floor(w * height / width)
		else
			showW = math.floor(h * width / height)
		end
		local picture = Ui.make("ImageLabel", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromOffset(width, height),
			Image = "rbxassetid://" .. sheet, ImageRectSize = Vector2.new(showW, showH),
			ImageRectOffset = Vector2.new(cell[2] + math.floor((w - showW) / 2), cell[3] + math.floor((h - showH) / 2)),
			ClipsDescendants = true, Parent = parent })
		Preload.cover(picture, function(label)
			return plainArt(hue, icon, width, height, label)
		end)
		return picture
	end
	local art = plainArt(hue, icon, width, height, parent)
	art.ClipsDescendants = true
	return art
end

function DealCard.badge(parent: Instance, text: string, kind: string, size: number, position: UDim2, value: string?): Frame
	local tag = Tag.new(parent, { tag = kind, text = text, value = value }, size)
	tag.Name, tag.Position, tag.ZIndex = "Badge", position, 7
	return tag
end

function DealCard.status(item: any, view: View): string
	local status = Store.status(item, {
		passes = view.store.passes,
		trials = view.store.trials,
		purchases = view.store.purchases,
		restricted = view.store.restricted,
		testing = view.store.testing,
	}, StoreIds, view.now)
	-- finished here, but switched off on Roblox: its window would only say so
	return if status == "ok" and not view.store.testing and Prices.sold(item) == false then "hidden" else status
end
local statusOf = DealCard.status

-- "never", "soon" or "ok": whether it can be bought for someone else
function DealCard.giftStatus(item: any, view: View): string
	return Store.giftStatus(item, {
		passes = view.store.passes,
		trials = view.store.trials,
		purchases = view.store.purchases,
		restricted = view.store.restricted,
		testing = view.store.testing,
	}, StoreIds, view.now)
end

function DealCard.robux(price: number): string
	return Store.Robux .. Ui.number(price)
end
local robux = DealCard.robux

function DealCard.contents(item: any, view: View): ({ any }, { string })
	return Store.contents(item, view.tools, view.store.purchases, view.store.scale)
end

-- the color a card's edge has
function DealCard.color(item: any): Color3
	return if item.section == "hot" then C.gold elseif item.section == "first" then C.pink else Theme.Faces[item.hue][1]
end

-- the price without Roblox Plus, crossed out, for `Struck.text`; nil when this player gets nothing off
function DealCard.struck(item: any): string?
	local before = Prices.before(item)
	return if before then Struck.price(robux(before)) else nil
end

-- The small line by the price: what it costs otherwise, or before Roblox Plus. Then its color and the percent saved.
function DealCard.note(item: any, view: View): (string, Color3, number)
	if statusOf(item, view) ~= "ok" then
		return "", C.soft, 0
	end
	local saving = Store.saving(item, Prices.of(item), Prices.of)
	if saving > 0 then
		local apart = robux(math.floor(Store.separately(item, Prices.of) :: number))
		return `{Struck.price(apart)} separately`, C.soft, saving
	end
	local struck = DealCard.struck(item)
	if struck then
		return `{struck} with Roblox Plus`, C.blue, 0
	end
	return "", C.soft, 0
end

-- Everything a card shows, as text: a card is only drawn again when this changes.
function DealCard.sign(item: any, view: View): string
	local contents, swapped = DealCard.contents(item, view)
	local parts = { item.id, statusOf(item, view), (DealCard.note(item, view)), tostring(view.closed), table.concat(swapped, "+") }
	if item.contents or item.of then
		for _, content in contents do
			table.insert(parts, Store.describe(content))
		end
	end
	table.insert(parts, tostring(Prices.of(item)))
	table.insert(parts, tostring(Store.firstDoubles(item, view.store.purchases)))
	return table.concat(parts, "/")
end

-- An item's name, the loudest words wherever it is shown: big capitals from white into the item's color, with a dark
-- edge. It shrinks to fit its box, never below 10.
function DealCard.title(item: any, props: { [string]: any }, size: number, banded: boolean?): TextLabel
	local face = Theme.Faces[item.hue]
	local label = Ui.text({ Name = "ItemName", FontFace = Theme.Fonts.button, TextScaled = true, TextWrapped = false, TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(item.name), ZIndex = 4 })
	for key, value in props do
		(label :: any)[key] = value
	end
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 10, Parent = label })
	-- on its band the letters stay light; on a dark panel they carry the color themselves
	Theme.gradient(label, if banded then { C.text, C.text, face[2] } else { C.text, face[2], face[1] })
	Theme.outline(label, nil, 0.12)
	return label
end

-- the bright band in the item's color that its name stands on, on a card and on a pop-up
-- Returns what paints it in another three shades (a face, a light one, a dark one).
function DealCard.band(item: any, dim: boolean, parent: Instance, x: number, y: number, width: number, height: number, block: number, noted: boolean): ({ Color3 }) -> ()
	local face = Theme.Faces[item.hue]
	local back = Ui.box({ Name = "NameBand", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), BackgroundColor3 = C.text, ZIndex = 3, Parent = parent })
	local gradient = Theme.gradient(back, { C.text, C.text })
	if noted then -- it darkens toward the price note at its right, whose crossed-out number is red
		local shade = Ui.box({ Name = "Shade", Position = UDim2.fromScale(0.35, 0), Size = UDim2.fromScale(0.65, 1), BackgroundColor3 = C.ink, ZIndex = 2, Parent = back })
		Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 0.15) }), Parent = shade })
	end
	local edges = {}
	for i, top in { 0, height - block } do
		edges[i] = Ui.box({ Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, block),
			BackgroundTransparency = if dim then 0.6 else 0, ZIndex = 3, Parent = back })
	end
	local function paint(shades: { Color3 })
		local top, bottom = shades[1]:Lerp(shades[3], 0.35), shades[3]
		if dim then
			top, bottom = top:Lerp(C.card, 0.6), bottom:Lerp(C.card, 0.6)
		end
		gradient.Color = ColorSequence.new(top, bottom)
		edges[1].BackgroundColor3 = shades[2]
		edges[2].BackgroundColor3 = shades[3]:Lerp(C.ink, 0.55)
	end
	paint(face)
	return paint
end

-- one thing inside, for a benefit panel
function DealCard.benefit(content: any): BookParts.Benefit
	return DealFacts.panel(content)
end

local function capital(text: string): string
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

-- What an item gives in one line for a list or a small card, the amounts painted: "x2 coins on every sale".
function DealCard.line(item: any, contents: { any }, extra: string?): string
	local parts = {}
	if item.about ~= "" then
		for _, fact in DealFacts.short(item, contents) do
			table.insert(parts, Rich.paint(DealFacts.say(fact), Rich.tone(fact.hue)))
		end
	else -- a bundle: each thing by its own name
		for _, content in contents do
			local panel = DealFacts.panel(content)
			local timed = if content.boost or content.party then ` for {Store.minutes(content.minutes)}` else ""
			table.insert(parts, Rich.paint(if content.coins then panel.value .. " coins" else panel.value, Rich.tone(panel.hue)) .. timed)
		end
	end
	local text = table.concat(parts, ", ")
	if item.about ~= "" then
		-- words that start small go on from the amount, the others start again
		text ..= (if text == "" then "" elseif string.match(item.about, "^%l") then " " else ". ") .. item.about
	end
	return if extra then `{text}, {extra}` else text
end

local function gapOf(height: number): number
	return if height < 40 then 4 elseif height < 60 then 6 else 8
end

-- how tall each of `rows` rows of panels is when together they fill `space`
function DealCard.fill(space: number, rows: number): number
	local height = 0
	for _, gap in { 8, 6, 4 } do
		height = math.floor((space - gap * (rows - 1)) / rows)
		if gapOf(height) == gap then
			break
		end
	end
	return height
end

-- benefit panels, `across` to a row; returns the height they take
function DealCard.panels(list: { BookParts.Benefit }, parent: Instance, x: number, y: number, width: number, height: number, across: number): number
	if #list == 0 then
		return 0
	end
	local gap = gapOf(height)
	local columns = math.min(across, #list)
	local each = math.floor((width - gap * (columns - 1)) / columns)
	for i, info in list do
		-- the last one takes what is left of its row, so there is never a hole beside it
		local column = (i - 1) % columns
		local wide = if i == #list then width - column * (each + gap) else each
		BookParts.benefit(parent, UDim2.fromOffset(x + column * (each + gap), y + (i - 1) // columns * (height + gap)), wide, height, info).ZIndex = 3
	end
	return math.ceil(#list / columns) * (height + gap) - gap
end

-- what is said when a tool inside is owned already
function DealCard.swapNote(swapped: { string }, who: string): string
	return if #swapped > 0 then `{who} {table.concat(swapped, " and ")} already: extra Double Fizz instead` else ""
end

-- a sign, not a button: there is nothing to press
function DealCard.plate(parent: Instance, name: string, text: string, color: Color3, icon: string?, position: UDim2, size: Vector2): Frame
	local plate = BookParts.panel({ Name = name, Position = position, Size = UDim2.fromOffset(size.X, size.Y), ZIndex = 3, Parent = parent },
		color:Lerp(C.card, 0.4), C.well, math.max(3, math.floor(size.Y / 10)), 2)
	local art = math.floor(size.Y * 0.6)
	if icon then
		local picture = Icons.new(icon, art, plate.root)
		picture.Position = UDim2.fromOffset(8, math.floor((size.Y - art) / 2) - 1)
		picture.ZIndex = 3
	end
	local label = Ui.text({ Position = UDim2.fromOffset(if icon then art + 10 else 6, 0), Size = UDim2.new(1, if icon then -art - 16 else -12, 1, -3), FontFace = Theme.Fonts.button,
		TextScaled = true, TextColor3 = color, Text = text, TextWrapped = false, ZIndex = 3, Parent = plate.root })
	Ui.make("UITextSizeConstraint", { MaxTextSize = math.floor(size.Y * 0.46), MinTextSize = 6, Parent = label })
	return plate.root
end

-- The price and the cart on a card's darker bar, or why there is none. The green price buys at once; the cart
-- opens the item's page like the rest of the card, and shows a check once the item is in the cart.
local function buttons(item: any, view: View, parent: Instance, x: number, y: number, width: number, height: number, shine: Shine.Group, delay: number)
	local status = statusOf(item, view)
	if status == "soon" then
		DealCard.plate(parent, "Soon_" .. item.id, "COMING SOON", Rich.tone(item.hue), "lock", UDim2.fromOffset(x, y), Vector2.new(width, height))
		return
	elseif status == "owned" then
		DealCard.plate(parent, "Owned_" .. item.id, "YOURS", C.green, "check", UDim2.fromOffset(x, y), Vector2.new(width, height))
		return
	end
	local gap = if view.compact then 5 else 8
	local cartWidth = height + (if view.compact then 4 else 8)
	local buy = Ui.button({ parent = parent, face = "lime", text = robux(Prices.of(item)), glow = false,
		size = UDim2.fromOffset(width - cartWidth - gap, height), position = UDim2.fromOffset(x, y), textSize = math.floor(height * 0.56) }, function()
		view.buy(item.id)
	end)
	buy.root.Name, buy.root.ZIndex = "Buy_" .. item.id, 4
	shine.glint(buy.body, { every = 4.6, delay = delay + 1.1, strength = 0.7, zIndex = 1 })
	local cart = Ui.button({ parent = parent, face = "cyan", text = "", icon = "cart", glow = false, size = UDim2.fromOffset(cartWidth, height),
		position = UDim2.fromOffset(x + width - cartWidth, y) }, function()
		view.open(item.id)
	end)
	cart.root.Name, cart.root.ZIndex = "Cart_" .. item.id, 4
	local lit: boolean? = nil
	local function light(on: boolean)
		if on ~= lit then
			lit = on
			cart.setFace(if on then "lime" else "cyan")
			cart.setIcon(if on then "check" else "cart")
		end
	end
	light(view.inCart(item.id))
	view.carts[item.id] = light
end

-- the panel every card stands on; pressing it anywhere but the price opens the item
local function panel(item: any, view: View, width: number, height: number, x: number, lip: number, parent: Instance): (Frame, number, Color3)
	local dim = not view.closed and statusOf(item, view) == "soon"
	local color = DealCard.color(item)
	local button, body = Anim.tile({ Name = "Deal_" .. item.id, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(width, height), Parent = parent },
		{ hover = 1.015, press = 0.98 })
	body.BackgroundTransparency = 1
	local block = if view.compact then 2 else 3
	local border = if dim then color:Lerp(C.card, 0.6) else color
	BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = body }, border,
		(Theme.Faces[item.hue][1] :: Color3):Lerp(C.ink, if dim then 0.86 else 0.74), lip, block)
	if item.section == "hot" and not dim then
		Theme.glow(body, C.gold, 16, 0.55)
	end
	button.Activated:Connect(function()
		Ui.onPress()
		view.open(item.id)
	end)
	Tooltip.attach(button, function()
		return Tips.deal(item, (DealCard.contents(item, view)))
	end)
	return body, block * 2, border
end

-- the shine every card has, more of it on the deals
local function dress(item: any, view: View, body: Frame, art: GuiObject, width: number, height: number, shine: Shine.Group, delay: number)
	local status = statusOf(item, view)
	if status == "soon" and not view.closed then
		return
	end
	shine.glint(art, { every = 4.6, delay = delay })
	local color = Rich.tone(item.hue)
	if item.section == "hot" then
		shine.sparkles(art, { count = if view.compact then 3 else 5, color = C.cream, size = if view.compact then 16 else 24 })
		shine.chase(body, width, height, { count = 2, color = C.gold, block = if view.compact then 4 else 6 })
	elseif item.section == "coins" then
		shine.sparkles(art, { count = if view.compact then 1 else 3, color = C.gold, size = if view.compact then 12 else 20 })
	elseif item.section == "boosts" or item.section == "quick" then
		shine.motes(art, { count = if view.compact then 2 else 5, color = color, size = if view.compact then 4 else 6 })
	else
		shine.sparkles(art, { count = if view.compact then 1 else 3, color = color, size = if view.compact then 12 else 20 })
	end
end

-- how many times bigger the coins inside are for this player
local function grown(item: any, view: View): string?
	return if view.store.scale > 1 and Store.holdsCoins(item) then `x{view.store.scale}` else nil
end

local WIDE = { art = 172, name = 46, benefit = 46, lip = 62, button = 46 }
local WIDE_PHONE = { art = 104, name = 30, benefit = 34, lip = 42, button = 32 }

function DealCard.wideHeight(compact: boolean, rows: number): number
	local L = if compact then WIDE_PHONE else WIDE
	local gap, edge = if compact then 4 else 6, if compact then 4 else 6
	return edge + L.art + L.name + rows * (L.benefit + gap) + (if compact then 3 else 6) + L.lip + edge
end

-- how many rows the inside of a wide card takes
function DealCard.rows(item: any, view: View): number
	return math.ceil(#(DealCard.contents(item, view)) / 2)
end

-- bundles, first-time deals and hot deals: a scene on top, the contents, and the price on the bar
function DealCard.wide(item: any, view: View, x: number, width: number, height: number, parent: Instance, shine: Shine.Group, delay: number)
	local compact = view.compact
	local L = if compact then WIDE_PHONE else WIDE
	local body, edge, border = panel(item, view, width, height, x, L.lip, parent)
	local art = DealCard.art(item.id, item.hue, item.icon, width - edge * 2, L.art, body)
	art.Position, art.ZIndex = UDim2.fromOffset(edge, edge), 2
	BookParts.corners(art, border, edge / 2, { "tl", "tr" })
	dress(item, view, body, art, width, height, shine, delay)
	local note, noteColor, saving = DealCard.note(item, view)
	local tagSize = if compact then 11 else 15
	if saving > 0 then
		Anim.shimmer(DealCard.badge(art, `Save {saving}%`, "deal", tagSize, UDim2.fromOffset(8, 8)), 2, 2.2)
	elseif item.section == "first" then
		DealCard.badge(art, "One per player", "first", tagSize, UDim2.fromOffset(8, 8))
	end
	local bigger = grown(item, view)
	if bigger then
		DealCard.badge(art, bigger .. " coins", "worth", tagSize, UDim2.fromOffset(8, L.art - (if compact then 26 else 38)))
	end
	local y = edge + L.art
	local noteWidth = if note ~= "" then math.floor(width * 0.44) else 0
	local plate = L.name - (if compact then 5 else 8)
	DealCard.band(item, statusOf(item, view) == "soon" and not view.closed, body, edge, y, width - edge * 2, plate, edge / 2, note ~= "")
	DealCard.title(item, { Position = UDim2.fromOffset(edge + 7, y + 2), Size = UDim2.new(1, -edge * 2 - 14 - noteWidth, 0, plate - 5), Parent = body }, if compact then 21 else 32, true)
	if note ~= "" then
		Struck.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge - 6, 0, y), Size = UDim2.fromOffset(noteWidth, plate),
			FontFace = Theme.Fonts.body, TextSize = if compact then 10 else 14, TextColor3 = C.text, RichText = true, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right, Text = note, ZIndex = 3, Parent = body })
	end
	local inside = {}
	for _, content in (DealCard.contents(item, view)) do
		table.insert(inside, DealCard.benefit(content))
	end
	-- a card with less inside than the one beside it has taller panels instead of a gap
	local rows = math.ceil(#inside / 2)
	local space = height - edge - L.lip - (if compact then 3 else 6) - y - L.name
	DealCard.panels(inside, body, edge + 4, y + L.name, width - edge * 2 - 8, math.max(L.benefit, DealCard.fill(space, rows)), 2)
	buttons(item, view, body, edge + 6, height - edge - L.lip + math.floor((L.lip - L.button) / 2) - 1, width - edge * 2 - 12, L.button, shine, delay)
end

DealCard.SquareHeight = 340
DealCard.RowHeight = 112

-- passes, coins and boosts: picture on top on a computer, picture on the left on a phone
function DealCard.square(item: any, view: View, x: number, width: number, parent: Instance, shine: Shine.Group, delay: number)
	local compact = view.compact
	local height = if compact then DealCard.RowHeight else DealCard.SquareHeight
	local lip = if compact then 6 else 56
	local body, edge, border = panel(item, view, width, height, x, lip, parent)
	local artWidth = if compact then height - edge * 2 - lip else width - edge * 2
	local artHeight = if compact then artWidth else 142
	local art = DealCard.art(item.id, item.hue, item.icon, artWidth, artHeight, body)
	art.Position, art.ZIndex = UDim2.fromOffset(edge, edge), 2
	BookParts.corners(art, border, edge / 2, if compact then { "tl" } else { "tl", "tr" })
	dress(item, view, body, art, width, height, shine, delay)
	local left = if compact then edge + artWidth + 8 else edge + 6
	local room = width - left - edge - 6
	local align = if compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	local note, noteColor = DealCard.note(item, view)

	local first = Store.firstDoubles(item, view.store.purchases)
	if not compact then
		local inside = DealCard.contents(item, view)[1]
		local _, _, saving = DealCard.note(item, view)
		if saving > 0 then
			DealCard.badge(art, `Save {saving}%`, "deal", 14, UDim2.fromOffset(8, 8))
		elseif inside and (inside.boost or inside.party) then
			DealCard.badge(art, Store.minutes(inside.minutes :: number), "boost", 14, UDim2.fromOffset(8, 8))
		elseif inside and inside.charge then
			DealCard.badge(art, Store.uses(DealCard.contents(item, view)[1]), "boost", 14, UDim2.fromOffset(8, 8))
		elseif first then
			DealCard.badge(art, "First one x2", "deal", 14, UDim2.fromOffset(8, 8))
		end
		local bigger = grown(item, view)
		if bigger then
			DealCard.badge(art, bigger .. " coins", "worth", 14, UDim2.fromOffset(8, artHeight - 38))
		end
	end

	local plate = if compact then 24 else 38
	local y = if compact then edge else edge + artHeight
	local function words(height_: number, size: number, color: Color3, text: string, more: { [string]: any }?)
		local props: { [string]: any } = { Position = UDim2.fromOffset(left, y), Size = UDim2.fromOffset(room, height_), TextSize = size, TextColor3 = color,
			TextXAlignment = align, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Text = text, ZIndex = 3, Parent = body }
		for key, value in more or {} do
			props[key] = value
		end
		y += height_
		return Struck.text(props)
	end
	local noted = compact and item.section ~= "coins" and note ~= "" -- a phone's price note stands beside the name
	local bandLeft = if compact then edge + artWidth else edge
	DealCard.band(item, statusOf(item, view) == "soon" and not view.closed, body, bandLeft, y, width - edge - bandLeft, plate, edge / 2, noted)
	DealCard.title(item, { Position = UDim2.fromOffset(left, y + 2), Size = UDim2.fromOffset(room - (if noted then 92 else 0), plate - 4), TextXAlignment = align, Parent = body },
		if compact then 21 else 31, true)
	y += plate + (if compact then 1 else 4)
	-- amounts in a row: a picture, the number, and a word or two
	local function amounts(list: { DealFacts.Fact }, high: number, size: number, small: number)
		local row = Ui.clear({ Name = "Facts", Position = UDim2.fromOffset(left, y), Size = UDim2.fromOffset(room, high), ZIndex = 3, Parent = body })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = if compact then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center, Padding = UDim.new(0, if compact then 4 else 5), Parent = row })
		for i, fact in list do
			Icons.new(fact.icon, size - (if compact then 3 else 2), row).LayoutOrder = i * 3
			local amount = Ui.text({ Name = "Amount", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.value, TextSize = size,
				TextColor3 = Rich.tone(fact.hue), TextWrapped = false, LayoutOrder = i * 3 + 1, Text = fact.amount, ZIndex = 3, Parent = row })
			Theme.outline(amount, nil, 0.08)
			if fact.what ~= "" then
				Ui.text({ Name = "What", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = small, TextWrapped = false,
					LayoutOrder = i * 3 + 2, Text = fact.what, ZIndex = 3, Parent = row })
			end
		end
		y += high
	end
	-- on a computer the words stand in the middle of what is left between the name and the price
	local function center(tall: number, below: number)
		y += math.max(0, math.floor((height - edge - lip - below - y - tall) / 2))
	end
	if item.section == "coins" then
		local coins = DealCard.contents(item, view)[1].coins :: number
		local size = if compact then 19 else 44
		if not compact then
			center(size + 24, 0)
		end
		local line = Ui.clear({ Position = UDim2.fromOffset(left, y), Size = UDim2.fromOffset(room, size), ZIndex = 3, Parent = body })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = if compact then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), Parent = line })
		Icons.new("coin", size, line).LayoutOrder = 1
		local number = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.value,
			TextSize = size - 2, TextColor3 = C.gold, TextWrapped = false, LayoutOrder = 2, Text = Ui.number(coins), Parent = line })
		Theme.outline(number)
		y += size
		-- one line for both: what the next pack holds, and the price without Roblox Plus
		local struck, later = DealCard.struck(item), Ui.number(coins / 2)
		local small = if not first then note elseif struck then `{struck} {Rich.paint("with Plus", C.blue)}. Next: {later}` else `{later} after your first`
		words(if compact then 14 else 24, if compact then 11 else 16, if first then C.soft else noteColor, small, { FontFace = Theme.Fonts.body, RichText = true })
	else
		local inside = DealCard.contents(item, view)
		local facts = DealFacts.short(item, inside)
		local about = capital(item.about)
		local lineHeight = 17
		if compact then
			-- a phone's picture is too small for the badge that says this on a computer
			local one = inside[1]
			local length = if one and (one.boost or one.party) and not item.of then Store.minutes(one.minutes :: number) else nil
			about = if length then `{about}, {length}` else about
			-- two have to share the line
			if #facts > 1 then
				amounts(facts, 22, 18, 12)
			else
				amounts(facts, 22, 20, 13)
			end
		else
			-- as large as the longest amount leaves room for
			local below = if note ~= "" then 20 else 0
			local big = if #facts == 1 then 18 else 16
			-- a longer line takes two rows, where one amount leaves the room
			local two = #facts == 1 and #about * big * 0.53 > room
			lineHeight = if two then 38 else 21
			local size = if #facts == 2 then (if below > 0 then 25 else 29) elseif two and below > 0 then 33 else 44
			for _, fact in facts do
				size = math.min(size, math.floor((room - 12) / (1.02 + #fact.amount * 0.5 + #fact.what * 0.34)))
			end
			local high = if #facts == 1 then math.max(size, 33) else size
			center(#facts * high + lineHeight, below)
			for _, fact in facts do
				amounts({ fact }, high, size, math.max(14, math.floor(size * 0.55)))
			end
		end
		local label = words(lineHeight, 18, C.text, about, { Name = "About", TextWrapped = lineHeight > 30,
			TextYAlignment = if compact then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.None, TextScaled = true })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 13 elseif #facts == 1 then 18 else 16, MinTextSize = 10, Parent = label })
		if compact then
			-- no room above a phone's button: it goes to the right of the name
			words(0, 10, C.text, note, { FontFace = Theme.Fonts.body, RichText = true, Position = UDim2.fromOffset(left, edge), Size = UDim2.fromOffset(room, plate),
				TextXAlignment = Enum.TextXAlignment.Right })
		else
			y = height - edge - lip - 20
			words(18, 13, noteColor, note, { FontFace = Theme.Fonts.body, RichText = true })
		end
	end
	local button = if compact then 28 else 42
	buttons(item, view, body, left, height - edge - lip + (if compact then -button - 3 else 6), room, button, shine, delay)
end

return DealCard
