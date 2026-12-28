-- One page of the BOOK: buttons down the side and one long scroll of sections, each a panel in its own
-- color with a big title, how much of it is found, and a card for everything in it. Cards wear their
-- section's color, dark until found. The page is built once; `draw` only repaints what changed.
-- Every page is made of this (BookToys.luau shows how); BookView.luau is what a pressed card opens.
local RunService = game:GetService("RunService")

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BandCard = require(script.Parent.BandCard)
local BookParts = require(script.Parent.BookParts)
local CardKit = require(script.Parent.CardKit)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Ring = require(script.Parent.Ring)
local ScrollCue = require(script.Parent.ScrollCue)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookPage = {}

export type Item = { id: string, name: string, color: Color3? } -- the color only when it is not its section's

-- what a section draws itself, under its cards or in place of them
export type Body = {
	height: (width: number) -> number,
	draw: (parent: Frame, width: number) -> (),
	mark: (() -> string)?, -- drawn again when it changes
}

export type Section = {
	divider: string?, -- a heading across the list before this section, for a new part of the page
	dividerNote: string?, -- a sentence under that heading
	dividerLook: { color: Color3, icon: string }?, -- on a `shop` page: its color and picture
	dividerShow: Body?, -- on a `shop` page: drawn in place of that heading
	badge: string?, -- on its side button, in place of a count
	plain: boolean?, -- nothing to find in it: no count, no blocks, not counted in the ring
	rail: boolean?, -- false for no side button
	body: Body?,
	id: string,
	title: string,
	color: Color3,
	icon: string, -- a name in Icons
	items: { Item },
}

-- how one item stands now
export type Status = {
	found: boolean,
	fresh: boolean?, -- found since the last look: wears NEW
	corner: string?, -- a few letters in the top right corner, "x12"
	icons: { string }?, -- small pictures down the left side, two at most
	lines: { Line }?, -- under the name, as many as the page's `lines`
}

export type Line = { icon: string?, text: string, color: Color3? }

export type Spec = {
	noun: string, -- what the ring counts: "TOYS"
	sections: { Section },
	columns: { number }?, -- cards in a row: on a desktop, on a phone
	lines: number?, -- room for this many lines of numbers under each card's name
	art: (parent: Instance, item: Item, size: number) -> GuiObject, -- its picture; made when it scrolls into view
	tip: ((item: Item) -> TooltipCard.Tip?)?,
	press: (item: Item, section: Section) -> (),
	shop: boolean?, -- the SHOP's look: cards with a name band, ribbons for titles, a side that shows it scrolls
	tapTip: ((item: Item) -> boolean)?, -- a tap shows this one's hover card, as a press opens nothing
	claim: ((section: Section) -> ())?, -- the CLAIM button in a title bar, shown by `ready`
}

-- a spot in the list that holds when what is above it gets taller: so far under the top of a section
export type Place = { section: string, under: number }

export type Page = {
	root: Frame,
	left: number, -- where the list starts, and
	gap: number, -- what to leave beside it
	-- `status` says how each item stands, `note` what a section's title bar adds ("+1.5% sell bonus")
	draw: (status: (item: Item, section: Section) -> Status, note: ((section: Section, found: number) -> string?)?) -> (),
	jump: (section: string, at: boolean?) -> (), -- scrolls to a section, at once if `at`
	reveal: (item: string) -> (), -- scrolls at once to where an item can be seen
	-- a reward waits in this section: a present on its side button, and CLAIM with these coins in its title bar. nil when none
	ready: (section: string, coins: number?) -> (),
	choose: (item: string?) -> (), -- lights the card that is open beside the page, and brings it into sight
	narrow: (width: number?) -> (), -- room for something beside the list: it gets this wide, with two cards in a row; nil gives all of it back
	place: () -> Place?, -- where the list is scrolled to; nil at the top
	go: (place: Place?) -> (), -- a page built again goes to where the old one was
	arrive: () -> (), -- the entrance, when the page is turned to
}

local LAYOUT = {
	desktop = { rail = 216, gap = 14, ring = 70, total = 84, between = 6, button = 60, head = 72, card = 184, lip = 36, space = 10,
		pad = 14, apart = 18, block = 3, columns = 5, name = 15, title = 38, note = 22, count = 30, corner = 20, chip = 30, line = 24, least = 38, divider = 46 },
	phone = { rail = 132, gap = 8, ring = 0, total = 0, between = 3, button = 44, head = 38, card = 126, lip = 28, space = 6,
		pad = 8, apart = 10, block = 2, columns = 4, name = 16, title = 20, note = 13, count = 18, corner = 14, chip = 20, line = 16, least = 30, divider = 30 },
}

-- what a `shop` page has different
local SHOP = {
	desktop = { ring = 60, total = 76, between = 4, button = 48, least = 46, head = 48, lip = 34, line = 26, name = 21, pad = 12, apart = 24, title = 30 },
	phone = { between = 3, button = 44, least = 42, head = 32, lip = 24, line = 20, name = 15, pad = 8, apart = 14, title = 18 },
}
for size, own in SHOP do
	setmetatable(own :: any, { __index = (LAYOUT :: any)[size] })
end

-- how far out of sight a picture is made ready, how many are made in a frame, and how long a jump takes
local AHEAD, A_FRAME, GLIDE = 260, 2, 0.35
-- Cards out of sight are built after the page is up, this many a frame: all of them at once was the hitch of opening
-- ODDS and BOOK. One that comes on screen is built there and then.
local CARDS_A_FRAME = 6

-- a card or button's two looks: its own color, or the same in the dark
function BookPage.shades(color: Color3, lit: boolean): (Color3, Color3)
	return if lit then color:Lerp(C.text, 0.25) else color:Lerp(C.ink, 0.5), color:Lerp(C.ink, if lit then 0.34 else 0.8)
end

-- what a picture is tinted while its thing is not found: the color's own dark
function BookPage.shadow(color: Color3): Color3
	return color:Lerp(C.text, 0.35):Lerp(C.ink, 0.45)
end

-- a row of blocks, one for each thing there is, lit for each one found
local function pips(parent: Instance, position: UDim2, width: number, height: number, count: number, color: Color3): (number) -> ()
	local holder = Ui.box({ Name = "Pips", Position = position, Size = UDim2.fromOffset(width, height), BackgroundColor3 = C.ink,
		ZIndex = 4, Parent = parent })
	local blocks = {}
	local gap = if count > 14 then 1 else 2
	local each = (width - gap) / count
	for i = 1, count do
		local from = math.floor(gap + (i - 1) * each)
		blocks[i] = Ui.box({ Name = "Pip", Position = UDim2.fromOffset(from, gap),
			Size = UDim2.fromOffset(math.floor(gap + i * each) - from - gap, height - gap * 2), ZIndex = 5, Parent = holder })
	end
	return function(found: number)
		for i, block in blocks do
			block.BackgroundColor3 = if i <= found then color:Lerp(C.text, 0.2) else color:Lerp(C.ink, 0.75)
		end
	end
end

export type Drawer = {
	button: TextButton,
	paint: (on: boolean, count: string, found: number) -> (),
	ready: (waiting: boolean) -> (),
}

-- One side button: the picture in a socket of its color, the name, the count and its blocks. The one
-- you are at lights up and leans out towards the page. `stack` puts the count under the name, with no blocks.
function BookPage.drawer(parent: Instance, compact: boolean, spec: { name: string, title: string, color: Color3, icon: string?,
	pips: number?, bare: boolean?, stack: boolean?, y: number, width: number, height: number }, press: () -> ()): Drawer
	local block = if compact then 2 else 3
	local lean = if compact then 4 else 8
	local width, height, color = spec.width - lean, spec.height, spec.color
	local button, body = Anim.tile({ Name = spec.name, Position = UDim2.fromOffset(0, spec.y), Size = UDim2.fromOffset(width, height),
		Parent = parent }, { hover = 1.04, press = 0.94 })
	body.BackgroundTransparency = 1
	local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, color, color, if compact then 5 else 8, block)
	local socket = height - block * 4
	local left = block * 2
	if spec.icon then
		Ui.box({ Name = "Socket", Position = UDim2.fromOffset(left, left), Size = UDim2.fromOffset(socket, socket),
			BackgroundColor3 = color:Lerp(C.ink, 0.6), ZIndex = 2, Parent = panel.root })
		local size = socket - (if compact then 4 else 8)
		local picture = Icons.new(spec.icon, size, body)
		picture.Name = "Icon"
		picture.Position = UDim2.fromOffset(left + (socket - size) / 2, left + (socket - size) / 2)
		picture.ZIndex = 4
		left += socket
	end
	left += if compact then 5 else 10
	local lower = if spec.stack then math.floor(height * 0.48) else 0 -- the count's own line
	local tall = height - (if spec.stack then lower + block * 2 elseif spec.pips then (if compact then 15 else 24) else (if compact then 8 else 12))
	local title = Ui.text({ Name = "Title", Position = UDim2.fromOffset(left, block), Size = UDim2.new(1, -left - (if spec.bare or spec.stack then 8 elseif compact then 27 else 48), 0, tall),
		FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 22, TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true, TextWrapped = false, Text = string.upper(spec.title), ZIndex = 4, Parent = body })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 14 else 22, MinTextSize = 8, Parent = title })
	Theme.outline(title, nil, 0.12)
	local count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(if compact then 6 else 10), 0, block),
		Size = UDim2.fromOffset(60, tall), FontFace = Theme.Fonts.value, TextSize = if compact then 12 else 19,
		TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = "", ZIndex = 4, Parent = body })
	if spec.stack then
		count.AnchorPoint, count.Position, count.Size = Vector2.zero, UDim2.new(0, left, 1, -lower - block), UDim2.new(1, -left - 8, 0, lower - block)
		count.TextXAlignment = Enum.TextXAlignment.Left
		Ui.value(count, 17) -- a line of its own has room
		title.Position += UDim2.fromOffset(0, block)
	end
	Theme.outline(count, nil, 0.1)
	local fill = if spec.pips then pips(body, UDim2.new(0, left, 1, -(if compact then 13 else 22)), width - left - (if compact then 7 else 11),
		if compact then 7 else 11, spec.pips, color) else nil
	local glow = Theme.glow(panel.root, color, 16, 0.3)
	local present = Icons.new("gift", if compact then 18 else 30, body)
	present.Name, present.ZIndex, present.Visible = "Ready", 6, false
	present.AnchorPoint, present.Position = Vector2.new(0.5, 0.5), UDim2.new(1, -4, 0, 6)

	local was: boolean? = nil
	button.Activated:Connect(function()
		Ui.onPress()
		press()
	end)
	return {
		button = button,
		paint = function(on: boolean, words: string, found: number)
			count.Text = words
			if fill then
				fill(found)
			end
			if was == on then
				return
			end
			local first = was == nil
			was = on
			panel.paint(if on then C.text else color:Lerp(C.ink, 0.25), color:Lerp(C.ink, if on then 0.25 else 0.72))
			title.TextColor3 = if on then C.text else color:Lerp(C.text, 0.6)
			count.TextColor3 = if on then C.cream else color:Lerp(C.text, 0.45)
			if glow then
				glow.Transparency = if on then 0.3 else 1
			end
			local at = UDim2.new(0.5, if on then lean else 0, 0.5, 0)
			if first or Anim.reduced() then
				body.Position = at
			else
				Anim.tween(body, 0.16, { Position = at }, Enum.EasingStyle.Back)
			end
		end,
		ready = function(waiting: boolean)
			if present.Visible ~= waiting then
				present.Visible = waiting
				if waiting then
					Anim.breathe(present, 1.18)
				else
					Anim.stop(present)
				end
			end
		end,
	}
end

type Card = {
	item: Item,
	section: Section,
	top: number, -- from the top of the scroll
	cell: Frame?, -- nil until built
	build: () -> (),
	color: Color3,
	found: boolean,
	picture: any?,
	paint: (Status, number) -> (),
	light: (boolean) -> (),
	place: (Vector2, Vector2) -> (),
}

-- A card is data until `build` makes its frames; what it was told before then is shown when it does.
local function newCard(parent: Instance, L: any, compact: boolean, spec: Spec, section: Section, item: Item, size: Vector2): Card
	local color = item.color or section.color
	local card = { item = item, section = section, top = 0, color = color, found = false } :: any
	local at, now: Vector2? = nil, size
	local status: Status?, order = nil, 0
	local lit = false

	local function make()
		local button, cell = Anim.tile({ Name = "Entry_" .. item.id, Size = UDim2.fromOffset(size.X, size.Y),
			ZIndex = 2, Parent = parent }, { hover = 1.05, press = 0.94 })
		cell.BackgroundTransparency = 1
		local edge = L.block * 2
		local under = L.line * (spec.lines or 0)
		local room = size.Y - L.lip - under - edge * 2
		local band = if spec.shop then BandCard.new(cell, compact, item.name, color, room, L.lip, under, L.name) else nil
		local panel = if band then nil else BookParts.panel({ Name = "Frame", Size = UDim2.fromScale(1, 1), Parent = cell }, color, color, L.lip + under, L.block)
		-- a light behind what you have
		local burst: any = nil
		if panel and Art.ready("burst") then
			local wide = math.min(size.X - edge * 2, room)
			burst = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, edge + room / 2),
				Size = UDim2.fromOffset(wide, wide), ImageTransparency = 0.5, ZIndex = 2, Parent = cell })
		end
		local label = Ui.text({ Name = "ItemName", Visible = panel ~= nil, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, edge + 3, 1, -edge - under),
			Size = UDim2.new(1, -edge * 2 - 6, 0, L.lip), TextSize = L.name, TextScaled = true, Text = item.name, ZIndex = 5, Parent = cell })
		Ui.make("UITextSizeConstraint", { MaxTextSize = L.name, MinTextSize = if compact then 11 else 10, Parent = label })
		Theme.outline(label, nil, 0.1)
		local mark = Ui.text({ Name = "Unknown", Position = UDim2.fromOffset(0, edge), Size = UDim2.new(1, 0, 0, room), FontFace = Theme.Fonts.heading,
			TextSize = math.floor(room * 0.36), TextColor3 = color:Lerp(C.text, 0.55), Text = "?", ZIndex = 5, Parent = cell })
		Theme.outline(mark, nil, 0.08)
		if band then -- the shape stays in sight, with the mark small in its corner
			local side = if compact then 20 else 28
			mark.AnchorPoint, mark.Position, mark.Size = Vector2.new(1, 0), UDim2.new(1, -edge - 4, 0, edge + 3), UDim2.fromOffset(side, side)
			mark.TextSize, mark.TextColor3 = side, C.text
		end
		local extras = Ui.clear({ Name = "Extras", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = cell })

		card.cell = cell
		local glow = if panel then Theme.glow(panel.root, color, 18, 1) else nil
		local function dress()
			if band then
				band.paint(card.found, lit)
				return
			end
			local border, face = BookPage.shades(color, card.found)
			local plate = panel :: BookParts.Panel
			plate.paint(if lit then C.text else border, if lit then face:Lerp(color, 0.25) else face)
			if glow then
				glow.Transparency = if lit then 0.25 else 1
			end
		end
		if at then
			button.Position = UDim2.fromOffset(at.X, at.Y)
		end
		button.Size = UDim2.fromOffset((now :: Vector2).X, (now :: Vector2).Y)
		local changed = Panels.changes()
		local function show(status: Status, order: number)
			local icons = status.icons or {}
			local lines = status.lines or {}
			local said = {}
			for i, line in lines do
				said[i] = line.text
			end
			if not changed("card", status.found, status.fresh, status.corner, table.concat(icons, ","), table.concat(said, ",")) then
				return
			end
			card.found = status.found
			dress()
			label.TextColor3 = if status.found then C.text else color:Lerp(C.text, 0.6)
			mark.Visible = not status.found
			if burst then
				burst.Visible, burst.ImageColor3 = status.found, color:Lerp(C.text, 0.5)
			end
			if card.picture then
				card.picture.ImageColor3 = if band then BandCard.tint(card.picture, color, status.found) elseif status.found then Color3.new(1, 1, 1) else BookPage.shadow(color)
			end
			Panels.clear(extras)
			for i, name in icons do
				local picture = Icons.new(name, L.chip, extras)
				picture.Name = "Mark_" .. name
				picture.Position = UDim2.fromOffset(edge + 2, edge + 2 + (i - 1) * (L.chip + 1))
				picture.ZIndex = 6
			end
			for i, line in lines do
				local row = Ui.clear({ Name = "Line", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -edge - under + i * L.line - 2),
					Size = UDim2.new(1, 0, 0, L.line), ZIndex = 6, Parent = extras })
				Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
				if line.icon then
					Icons.new(line.icon, L.line - 4, row).ZIndex = 6
				end
				local words = Ui.text({ Name = "Words", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
					TextColor3 = line.color or C.cream, LayoutOrder = 2, Text = line.text, ZIndex = 6, Parent = row })
				Ui.value(words, if not spec.shop then L.line - 6 elseif i == 1 then L.line - 3 else L.line - (if compact then 5 else 8))
				if spec.shop then
					Theme.outline(words, nil, 0.1)
				end
			end
			if status.fresh then
				local holder = Ui.clear({ Name = "New", Position = UDim2.fromOffset(edge, edge + 2), Size = UDim2.new(1, -edge * 2 - 2, 0, if compact then 14 else 20),
					ZIndex = 7, Parent = extras })
				Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = holder })
				Anim.stamp(Tag.new(holder, { tag = "new", text = "New", sparkle = false }, if compact then 8 else 11, if compact then 14 else 20), 2.4, 16, 0.25 + order * 0.03)
			elseif status.corner then
				local words = Ui.text({ Name = "Corner", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge - 4, 0, edge),
					Size = UDim2.new(0.5, 0, 0, L.corner + 4), FontFace = Theme.Fonts.value, TextSize = L.corner, TextColor3 = C.cream,
					TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = status.corner, ZIndex = 6, Parent = extras })
				Theme.outline(words, nil, 0.1)
			end
		end
		if spec.tip then
			local tip = spec.tip
			Tooltip.attach(button, function()
				return tip(item)
			end, { tap = spec.tapTip ~= nil and spec.tapTip(item) })
		end
		button.Activated:Connect(function()
			Ui.onPress("page")
			spec.press(item, section)
		end)
		if status then
			show(status, order)
		end
		dress()

		card.light = function(on: boolean)
			if lit ~= on then
				lit = on
				dress()
			end
		end
		card.place = function(to: Vector2, sized: Vector2)
			at, now = to, sized
			button.Position, button.Size = UDim2.fromOffset(to.X, to.Y), UDim2.fromOffset(sized.X, sized.Y)
		end
		card.paint = function(said: Status, n: number)
			status, order = said, n
			show(said, n)
		end
	end

	card.light = function(on: boolean)
		lit = on
	end
	card.place = function(to: Vector2, sized: Vector2)
		at, now = to, sized
	end
	card.paint = function(said: Status, n: number)
		status, order = said, n
		card.found = said.found
	end
	card.build = function()
		if not card.cell then
			make()
		end
	end
	return card
end

function BookPage.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, spec: Spec): Page
	local styles: any = if spec.shop then SHOP else LAYOUT
	local L: any = if compact then styles.phone else styles.desktop
	local inset = if spec.shop then 0 else L.pad -- from a section's sides to its cards
	local root = Ui.clear({ Name = "Page_" .. spec.noun, Position = position, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })

	-- the side: the ring of the whole page, then a button for each section
	local rail = Ui.clear({ Name = "Rail", Size = UDim2.fromOffset(L.rail, size.Y), Parent = root })
	local many = #spec.sections
	local setRing: ((number) -> ())? = nil
	local share: TextLabel, total: TextLabel
	local counted = false -- a page with nothing to find has no ring
	for _, section in spec.sections do
		counted = counted or not section.plain
	end
	local above = if counted then L.total else 0
	if L.ring > 0 and counted then
		local ring = Ring.new(rail, L.ring, C.gold)
		ring.root.Position = UDim2.fromOffset(4, 4)
		setRing = ring.set
		share = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = 18, ZIndex = 6, Text = "", Parent = ring.root })
		total = Ui.text({ Name = "Total", Position = UDim2.fromOffset(L.ring + 16, 6), Size = UDim2.fromOffset(L.rail - L.ring - 18, 40), TextWrapped = false,
			TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = rail })
		Ui.value(total, 34)
		Ui.text({ Position = UDim2.fromOffset(L.ring + 16, 44), Size = UDim2.fromOffset(L.rail - L.ring - 18, 24), FontFace = Theme.Fonts.button, TextSize = 19,
			TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = spec.noun, Parent = rail })
	end
	local buttoned = 0
	for _, section in spec.sections do
		buttoned += if section.rail == false then 0 else 1
	end
	local tall = math.min(L.button, math.floor((size.Y - above - (buttoned - 1) * L.between) / math.max(1, buttoned)))
	-- too many to press at that height: they keep a usable one, and the side scrolls
	local shelf: GuiObject = rail
	local shelfTall = L.least
	local drawerWide = L.rail
	if tall < L.least then
		tall = L.least
		local spill = if spec.shop then 0 else 8 -- a bar this plain must not run up into the header
		shelf = Panels.scroller({ Name = "Sets", Position = UDim2.fromOffset(-8, above - spill), Size = UDim2.fromOffset(L.rail + 16, size.Y - above + spill * 2),
			AutomaticCanvasSize = Enum.AutomaticSize.None, ScrollBarThickness = 3,
			CanvasSize = UDim2.fromOffset(0, buttoned * (tall + L.between) - (if spec.shop then L.between else 0) + 16), Parent = rail })
		shelfTall = size.Y - above
		if spec.shop then
			-- a wide bar beside the buttons, and arrows: it has to be plain that there are more
			drawerWide = L.rail - (if compact then 13 else 18)
			ScrollCue.new(shelf :: ScrollingFrame, compact, spec.sections[1].dividerLook and spec.sections[1].dividerLook.color or C.blue, buttoned * (tall + L.between) - L.between + 16) -- the scroller's own padding
			shelfTall = shelf.Size.Y.Offset -- the arrows took their strips
		end
	else
		shelf = Ui.clear({ Name = "Sets", Position = UDim2.fromOffset(0, above), Size = UDim2.fromOffset(L.rail, size.Y - above), Parent = rail })
	end
	local railed = 0

	-- the page: every section one under the other
	local wide = size.X - L.rail - L.gap
	local own = L.block + 2 -- what a section draws itself has rims outside its boxes, so on a `shop` page it starts this far in
	local list = Panels.scroller({ Name = "Shelves", Position = UDim2.fromOffset(L.rail + L.gap - 8, -8), Size = UDim2.fromOffset(wide + 16, size.Y + 16),
		AutomaticCanvasSize = Enum.AutomaticSize.None, Parent = root })
	if spec.shop then
		list.ScrollBarImageColor3 = C.muted
	end
	local tight = wide < (if compact then 560 else 700) -- a list this narrow gives a title bar's side less room
	local columns = if spec.columns then spec.columns[if compact then 2 else 1] else L.columns
	local cardTall = L.card + L.line * (spec.lines or 0)

	-- CanvasPosition is in real pixels and the screen is scaled (the HUD's UIScale); `tops`, `card.top` and the
	-- sizes here are the window's own, so every read and write of it goes through these three
	local function pixels(frame: GuiObject): number
		local real = frame.AbsoluteSize.X
		return if real > 0 then real / frame.Size.X.Offset else 1
	end
	local function scrolledTo(): number
		return list.CanvasPosition.Y / pixels(list)
	end
	local function spot(y: number): Vector2
		return Vector2.new(0, y * pixels(list))
	end

	local cards: { Card } = {}
	local tops: { number } = {}
	local heads: { { paint: (number, string?) -> (), panel: Frame, slim: (boolean) -> (), offer: (number?) -> () } } = {}
	local drawers: { Drawer } = {}
	local counts: { number } = {}
	local current = 1
	local jump: (string, boolean?) -> ()

	for s, section in spec.sections do
		local color, all = section.color, #section.items
		tops[s], counts[s] = 0, 0
		local panel: { root: Frame }
		local edge = L.block * 2
		local below = if spec.shop then edge else 0 -- a ribbon has its rim under the words too
		if spec.shop then
			-- a ribbon across the page as in the SHOP, with the cards loose under it
			panel = { root = Ui.clear({ Name = "Section_" .. section.id, Parent = list }) }
			local faces = CardKit.faces(color)
			local ribbon = BookParts.panel({ Name = "Head", Size = UDim2.new(1, 0, 0, L.head), Parent = panel.root }, color, faces[3]:Lerp(C.ink, 0.2), 0, L.block)
			ribbon.root:FindFirstChild("Lip").Visible = false
			local sheen = Ui.box({ Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2), BackgroundColor3 = C.text, ZIndex = 2, Parent = ribbon.root })
			Theme.gradient(sheen, { faces[1]:Lerp(faces[3], 0.5), faces[3]:Lerp(C.ink, 0.55) }, 0)
		else
			panel = BookParts.panel({ Name = "Section_" .. section.id, Parent = list }, color:Lerp(C.ink, 0.2), color:Lerp(C.dark, 0.86), 0, L.block)
			panel.root:FindFirstChild("Lip").Visible = false
			-- the title bar
			local bar = Ui.box({ Name = "Head", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 0, L.head - edge), BackgroundColor3 = C.text, ZIndex = 2, Parent = panel.root })
			Theme.gradient(bar, { color:Lerp(C.ink, 0.3), color:Lerp(C.dark, 0.8) }, 0)
			Ui.box({ Position = UDim2.fromOffset(edge, L.head), Size = UDim2.new(1, -edge * 2, 0, L.block), BackgroundColor3 = color, ZIndex = 3, Parent = panel.root })
		end
		local icon = L.head - (if compact then 10 else 14)
		local picture = Icons.new(section.icon, icon, panel.root)
		picture.Position, picture.ZIndex = UDim2.fromOffset(edge + 6, edge + math.floor((L.head - edge - below - icon) / 2)), 4
		local left = edge + icon + (if compact then 12 else 20)
		local right = if spec.shop then (if compact then 70 else 110) elseif tight then (if compact then 100 else 160) elseif compact then 150 else 236
		local noted = if tight then (if compact then 96 else 150) elseif compact then 118 else 206 -- the note, or the CLAIM button, between the title and the count
		local title = Ui.text({ Name = "SectionTitle", Position = UDim2.fromOffset(left, edge), FontFace = Theme.Fonts.heading,
			TextSize = L.title, TextScaled = true, TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.72), TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.upper(section.title), ZIndex = 4, Parent = panel.root })
		Ui.make("UITextSizeConstraint", { MaxTextSize = L.title, MinTextSize = 10, Parent = title })
		if spec.shop then
			title.TextColor3 = C.text
			Theme.gradient(title, { C.text, CardKit.faces(color)[2] })
			Theme.outline(title)
		else
			Theme.shadow(title, C.ink, 0, if compact then 2 else 4, 3)
		end
		local side = Ui.clear({ Name = "HeadSide", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge - (if compact then 6 else 14), 0, edge),
			Size = UDim2.fromOffset(right, L.head - edge - below), ZIndex = 4, Parent = panel.root })
		local high = if compact then 18 else 32
		local note = Ui.text({ Name = "Note", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge - right - (if compact then 14 else 34), 0, edge), Size = UDim2.fromOffset(noted - 10, L.head - edge - below),
			FontFace = Theme.Fonts.button, TextSize = L.note, TextScaled = true, TextWrapped = false, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 4, Parent = panel.root })
		-- a long chance shrinks rather than run over the title
		Ui.make("UITextSizeConstraint", { MaxTextSize = L.note, MinTextSize = 8, Parent = note })
		Theme.outline(note, nil, 0.12)
		local number = Ui.text({ Name = "Found", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, if spec.shop then 0 elseif compact then 2 else 6),
			Size = if spec.shop then UDim2.fromScale(1, 1) else UDim2.fromOffset(if compact then 60 else 110, high), TextWrapped = false,
			TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 4, Parent = side })
		Ui.value(number, L.count)
		local short = Ui.text({ Name = "Short", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge - (if compact then 6 else 12), 0, edge), Size = UDim2.fromOffset(80, L.head - edge - below), TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right, Text = "", Visible = false, ZIndex = 4, Parent = panel.root })
		Ui.value(short, L.count)
		-- a ribbon is one line high: its blocks are on the side button
		local fill = if spec.shop then function() end else pips(side, UDim2.new(0, 0, 1, -(if compact then 13 else 25)), right, if compact then 9 else 16, all, color)
		side.Visible = not section.plain
		local stamped = false
		local claim: Ui.Button? = nil
		local owed: number? = nil
		local narrowed = false
		local function offer(coins: number?)
			owed = coins
			note.Visible = coins == nil and not narrowed
			if coins and not claim then
				claim = Ui.button({ parent = panel.root, face = "lime", icon = "coin", text = "", size = UDim2.fromOffset(if compact then 112 else 180, L.head - edge - below - (if compact then 4 else 14)),
					anchor = Vector2.new(1, 0), position = UDim2.new(1, -edge - right - (if compact then 12 else 34), 0, edge + (if compact then 2 else 7)), textSize = if compact then 14 else 23 }, function()
					if spec.claim then
						spec.claim(section)
					end
				end)
				local button = claim :: Ui.Button
				button.root.Name, button.root.ZIndex = "Claim_" .. section.id, 6
			end
			if claim then
				claim.root.Visible = coins ~= nil and not narrowed
				claim.label.Text = if coins then "CLAIM " .. Ui.coinText(coins) else ""
			end
		end
		heads[s] = { panel = panel.root, offer = offer, slim = function(on: boolean)
			-- beside something else there is only room for the title and the count
			narrowed = on
			side.Visible = not on and not section.plain
			short.Visible = on and not section.plain
			local taken = if on then (if compact then 48 else 84) elseif section.plain then 12 else right + noted + 34
			title.Size = UDim2.new(1, -left - taken, 0, L.head - edge - below)
			offer(owed)
		end, paint = function(found: number, words: string?)
			number.Text = `{found}/{all}`
			number.TextColor3 = if found >= all then C.green else C.cream
			short.Text, short.TextColor3 = number.Text, number.TextColor3
			note.Text = words or ""
			fill(found)
			-- a full section is stamped, over its count and blocks; see-through, so both still read
			if found >= all and not stamped and not section.plain then
				stamped = true
				Fx.play("stamp", 1, nil, 0.6)
				number.Visible = not spec.shop -- a ribbon has room for one of the two
				local red = Theme.Faces.red[1]
				local stamp = Ui.box({ Name = "Stamp", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
					Size = if spec.shop then UDim2.fromOffset(right, if compact then 18 else 28) else UDim2.fromOffset(if compact then 104 else 190, if compact then 22 else 40), BackgroundColor3 = C.ink, BackgroundTransparency = 0.4,
					Rotation = -6, ZIndex = 8, Parent = side }, 2)
				Ui.border(stamp, if compact then 2 else 4, red).Transparency = 0.2
				Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.heading, TextSize = if spec.shop then (if compact then 10 else 17) elseif compact then 15 else 28, TextColor3 = red, TextTransparency = 0.15,
					TextWrapped = false, Text = "COMPLETE", ZIndex = 9, Parent = stamp })
			end
		end }
		for _, item in section.items do
			table.insert(cards, newCard(panel.root, L, compact, spec, section, item, Vector2.new(100, cardTall)))
		end
		if section.rail ~= false then
			railed += 1
			drawers[s] = BookPage.drawer(shelf, compact, { name = "Set_" .. section.id, title = section.title, color = color, icon = section.icon,
				pips = if section.plain or spec.shop then nil else all, bare = spec.shop and section.plain and not section.badge, stack = spec.shop and compact and not (section.plain and not section.badge), y = (railed - 1) * (tall + L.between), width = drawerWide, height = tall }, function()
				jump(section.id)
			end)
		end
	end

	-- puts everything in its place for a list this wide
	local full = 0
	local marks: { [number]: { frame: Frame, key: string, top: number, tall: number, pending: (() -> ())? } } = {}
	local arranged: () -> () = function() end -- what is waiting to be drawn is looked at again
	local parts: { [number]: Frame } = {}
	local listWide, listAcross = wide, columns
	-- the same on a `shop` page: a wide plate with its picture, its name and the sentence
	local function divideShop(s: number, section: Section, y: number, inner: number): number
		local show = section.dividerShow
		if show then
			if parts[s] then
				parts[s]:Destroy()
			end
			local tall = show.height(inner)
			parts[s] = Ui.clear({ Name = "Divider_" .. section.id, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(inner, tall), Parent = list })
			show.draw(parts[s], inner)
			return tall + L.apart * 0.6
		end
		local look = section.dividerLook or { color = section.color, icon = section.icon }
		local faces = CardKit.faces(look.color)
		local note, size = section.dividerNote, if compact then 14 else 17
		local art = if compact then 36 else 58
		local left, right = art + (if compact then 18 else 30), 12
		local head = if compact then 24 else 38
		local words = if note then math.ceil(#note * size * 0.52 / math.max(1, inner - left - 14)) * (size + 3) else 0
		local gap = if compact then 6 else 10
		local high = math.max(art + gap * 2, head + words + gap * 2)
		if parts[s] then
			parts[s]:Destroy()
		end
		local plate = BookParts.panel({ Name = "Divider_" .. section.id, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(inner, high), Parent = list },
			look.color, CardKit.body(look.color), 0, L.block).root
		plate:FindFirstChild("Lip").Visible = false
		parts[s] = plate
		-- its picture stands on a lit tile, as a card's does
		local edge = L.block * 2
		local tile = Ui.box({ Name = "Tile", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(0, art + gap, 1, -edge * 2), BackgroundColor3 = C.text, ZIndex = 2, Parent = plate })
		Theme.gradient(tile, { faces[1], faces[3] })
		local picture = Icons.new(look.icon, art, plate)
		picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, edge + (art + gap) / 2, 0.5, 0), 4
		local title = Ui.text({ Name = "Part", Position = UDim2.fromOffset(left, gap), Size = UDim2.fromOffset(inner - left - right, head), FontFace = Theme.Fonts.heading,
			TextSize = if compact then 20 else 32, TextScaled = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = section.divider :: string, ZIndex = 4, Parent = plate })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 20 else 32, MinTextSize = 10, Parent = title })
		Theme.gradient(title, { C.text, faces[2] })
		Theme.outline(title)
		if note then
			Ui.text({ Name = "PartNote", Position = UDim2.fromOffset(left, gap + head), Size = UDim2.fromOffset(inner - left - 10, words), FontFace = Theme.Fonts.body, TextSize = size,
				TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = note, ZIndex = 4, Parent = plate })
		end
		return high + L.apart * 0.6
	end
	-- the heading that starts a new part of the page
	local function divide(s: number, section: Section, y: number, inner: number): number
		if spec.shop then
			return divideShop(s, section, y, inner)
		end
		local high = L.divider
		-- room for every line of the sentence, however narrow the list is
		local note = section.dividerNote
		local size = if compact then 11 else 15
		local sub = if note then math.max(if compact then 30 else 44, math.ceil(#note * size * 0.55 / math.max(1, inner - 12)) * (size + 3) + 4) else 0
		if parts[s] then
			parts[s]:Destroy()
		end
		local mark = Ui.clear({ Name = "Divider_" .. section.id, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(inner, high + sub), Parent = list })
		parts[s] = mark
		local mid = math.min(inner - 60, if compact then 180 else 270)
		local words = Ui.text({ Name = "Part", Position = UDim2.fromOffset((inner - mid) / 2, 0), Size = UDim2.fromOffset(mid, high), FontFace = Theme.Fonts.heading,
			TextSize = if compact then 18 else 30, TextWrapped = false, TextColor3 = C.text, Text = section.divider :: string, Parent = mark })
		Theme.outline(words, nil, 0.14)
		for _, x in { 0, (inner + mid) / 2 } do
			Ui.box({ Position = UDim2.fromOffset(x, high / 2 - L.block), Size = UDim2.fromOffset((inner - mid) / 2, L.block * 2), BackgroundColor3 = C.edge, Parent = mark })
		end
		if section.dividerNote then
			Ui.text({ Name = "PartNote", Position = UDim2.fromOffset(6, high), Size = UDim2.fromOffset(inner - 12, sub), FontFace = Theme.Fonts.body,
				TextSize = if compact then 11 else 15, TextColor3 = C.soft, Text = section.dividerNote :: string, Parent = mark })
		end
		return high + sub + L.apart / 2
	end
	local function arrange(width: number, across: number)
		local inner = width - 4 -- the scroll bar is beside it
		local cardWide = math.floor((inner - inset * 2 - (across - 1) * L.space) / across)
		local y, n = 0, 0
		listWide, listAcross = width, across
		for s, section in spec.sections do
			if section.divider then
				y += divide(s, section, y, inner)
			end
			tops[s] = y
			for i in section.items do
				n += 1
				local column, down = (i - 1) % across, L.head + L.pad + (i - 1) // across * (cardTall + L.space)
				cards[n].top = y + down
				cards[n].place(Vector2.new(inset + column * (cardWide + L.space), down), Vector2.new(cardWide, cardTall))
			end
			local height = L.head + L.pad * 2 + math.max(0, math.ceil(#section.items / across) * (cardTall + L.space) - L.space)
			local body = section.body
			if body then
				if marks[s] then
					marks[s].frame:Destroy()
				end
				local from = if spec.shop then own else inset
				local room = inner - from * 2
				local under = height - L.pad + (if #section.items > 0 then L.space else 0)
				local frame = Ui.clear({ Name = "Body", Position = UDim2.fromOffset(from, under), Size = UDim2.fromOffset(room, body.height(room)),
					ZIndex = 2, Parent = heads[s].panel })
				-- drawn when it is near the screen, or a frame at a time: a window of them at once is a long freeze
				marks[s] = { frame = frame, key = if body.mark then body.mark() else "", top = y + under, tall = frame.Size.Y.Offset,
					pending = function()
						body.draw(frame, room)
					end }
				height = under + frame.Size.Y.Offset + L.pad
			end
			heads[s].panel.Position, heads[s].panel.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(inner, height)
			heads[s].slim(width < wide)
			y += height + L.apart
		end
		-- the last section can come to the top as well
		full = math.max(y - L.apart, tops[many] + size.Y)
		list.Size = UDim2.fromOffset(width + 16, size.Y + 16)
		list.CanvasSize = UDim2.fromOffset(0, full + 16)
		arranged()
	end
	arrange(wide, columns)

	-- pictures ----------------------------------------------------------------------
	local room = size.Y
	local art = L.card - L.lip - L.block * 4 - 4
	local function make(card: Card)
		card.build()
		local picture = spec.art(card.cell :: Frame, card.item, art) :: any
		picture.Size = UDim2.fromOffset(art, art)
		picture.Position = UDim2.new(0.5, -art / 2, 0, L.block * 2 + 2)
		picture.ZIndex = 3
		picture.ImageColor3 = if spec.shop then BandCard.tint(picture, card.color, card.found) elseif card.found then Color3.new(1, 1, 1) else BookPage.shadow(card.color)
		card.picture = picture
	end
	local working: RBXScriptConnection? = nil
	local function rest()
		if working then
			working:Disconnect()
			working = nil
		end
	end
	-- Shows the pictures near what is on screen and hides the others. New ones are made a few in a
	-- frame, so neither opening the book nor a long jump freezes it. `now` is the first look: it makes
	-- only those on screen, and leaves the ones just past it for the next frames.
	local unbuilt = true
	local looked = false
	local function look(now: boolean?)
		looked = looked or now == true
		local from = scrolledTo()
		local left = A_FRAME
		local waiting = false
		for _, card in cards do
			local away = math.max(card.top - (from + room), from - (card.top + cardTall))
			if away < 0 then
				card.build()
			end
			if card.picture then
				card.picture.Visible = away < AHEAD
			elseif away < (if now then 0 else AHEAD) then
				if left > 0 then
					left -= 1
					make(card)
				else
					waiting = true
				end
			end
		end
		-- what a section draws itself: at once where it shows
		for _, mark in marks do
			local draw = mark.pending
			if draw and mark.top < from + room and mark.top + mark.tall > from then
				mark.pending = nil
				draw()
			elseif draw then
				waiting = true
			end
		end
		if now or unbuilt then
			waiting = true
		end
		if waiting and not working then
			working = RunService.Heartbeat:Connect(function()
				if not root.Parent then
					rest()
				elseif root.Visible then
					local built = 0
					for _, card in cards do
						if not card.cell then
							if built == CARDS_A_FRAME then
								break
							end
							built += 1
							card.build()
						end
					end
					unbuilt = built == CARDS_A_FRAME
					for _, mark in marks do
						local draw = mark.pending
						if draw then
							mark.pending = nil
							draw()
							break -- one a frame
						end
					end
					look()
				end
			end)
		elseif not waiting then
			rest()
		end
	end
	arranged = function()
		if looked then
			look()
		end
	end
	root.Destroying:Connect(rest)

	local function buttons()
		for s, drawer in drawers do
			local all = #spec.sections[s].items
			drawer.paint(s == current, if spec.sections[s].badge then spec.sections[s].badge :: string elseif spec.sections[s].plain then "" elseif counts[s] >= all then "ALL" else `{counts[s]}/{all}`, counts[s])
		end
	end
	local heading: number? = nil -- where a pressed button is taking the page, lit from the start
	local function scrolled()
		local at = scrolledTo()
		local here = 1
		for s, top in tops do
			if at + room * 0.35 >= top then
				here = s
			end
		end
		here = heading or here
		if here ~= current then
			current = here
			buttons()
			local drawer = drawers[here]
			if drawer and shelf:IsA("ScrollingFrame") then
				local y = drawer.button.Position.Y.Offset
				local most = math.max(0, shelf.CanvasSize.Y.Offset - shelf.Size.Y.Offset)
				local goal = Vector2.new(0, math.clamp(y - (shelfTall - tall) / 2, 0, most) * pixels(shelf))
				if spec.shop and not Anim.reduced() then
					Anim.tween(shelf, 0.25, { CanvasPosition = goal }, Enum.EasingStyle.Quad) -- it follows the page
				else
					shelf.CanvasPosition = goal
				end
			end
		end
		look()
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(scrolled)

	local trip = 0
	jump = function(id: string, at: boolean?)
		for s, section in spec.sections do
			if section.id == id then
				local goal = spot(tops[s])
				trip += 1
				local mine = trip
				if at or Anim.reduced() then
					list.CanvasPosition = goal
					heading = nil
				else
					heading = s
					Anim.tween(list, GLIDE, { CanvasPosition = goal }, Enum.EasingStyle.Quint)
					Anim.punch(heads[s].panel, 1.015)
					task.delay(GLIDE + 0.05, function()
						if mine == trip then
							heading = nil
						end
					end)
				end
				scrolled()
			end
		end
	end

	local chosen: Card? = nil
	local function reveal(id: string)
		for _, card in cards do
			if card.item.id == id then
				local at = scrolledTo()
				if card.top < at or card.top + cardTall > at + room then
					trip += 1
					heading = nil
					list.CanvasPosition = spot(math.clamp(card.top - (room - cardTall) / 2, 0, full - room))
					scrolled()
				end
			end
		end
	end

	local drawn = false
	return {
		root = root,
		left = L.rail + L.gap,
		gap = L.gap,
		draw = function(status, note)
			local order, have, all = 0, 0, 0
			local of: { [string]: number } = {}
			for _, card in cards do
				local now = status(card.item, card.section)
				order += if now.fresh then 1 else 0
				card.paint(now, order)
				of[card.section.id] = (of[card.section.id] or 0) + (if now.found then 1 else 0)
			end
			for s, section in spec.sections do
				counts[s] = of[section.id] or 0
				if not section.plain then
					have += counts[s]
					all += #section.items
				end
				heads[s].paint(counts[s], if note then note(section, counts[s]) else nil)
			end
			if setRing then
				setRing(have / math.max(1, all))
				share.Text = `{math.floor(have / math.max(1, all) * 100)}%`
				total.Text = `{have}/{all}`
			end
			buttons()
			-- what a section draws itself may have changed
			for s, section in spec.sections do
				local body = section.body
				if body and body.mark and marks[s] and body.mark() ~= marks[s].key then
					arrange(listWide, listAcross)
					break
				end
			end
			if not drawn then
				drawn = true
				look(true)
			end
		end,
		jump = jump,
		reveal = reveal,
		choose = function(id: string?)
			for _, card in cards do
				if card.item.id == id then
					chosen = card
				end
				card.light(card.item.id == id)
			end
			if id then
				reveal(id)
			end
		end,
		narrow = function(width: number?)
			-- what was at the top stays there: the first card in sight, or the one that is open
			local first = chosen
			for _, card in cards do
				first = first or if card.top >= scrolledTo() then card else nil
			end
			chosen = nil
			arrange(width or wide, if width then 2 else columns)
			if first then
				trip += 1
				heading = nil
				list.CanvasPosition = spot(math.clamp(first.top - (room - cardTall) / 2, 0, full - room))
			end
			scrolled()
		end,
		place = function()
			local at = scrolledTo()
			local here = 1
			for s, top in tops do
				if at >= top then
					here = s
				end
			end
			return if at < 1 then nil else { section = spec.sections[here].id, under = at - tops[here] }
		end,
		go = function(place: Place?)
			if not place then
				return
			end
			for s, section in spec.sections do
				if section.id == place.section then
					trip += 1
					heading = nil
					local mine = trip
					local function put()
						list.CanvasPosition = spot(math.clamp(tops[s] + place.under, 0, math.max(0, full - room)))
						scrolled()
					end
					put()
					-- a list made this very frame may not know its own length yet, and stays at the top
					task.defer(function()
						if mine == trip and root.Parent and scrolledTo() < 1 then
							put()
						end
					end)
					return
				end
			end
		end,
		ready = function(id: string, coins: number?)
			for s, section in spec.sections do
				if section.id == id then
					if drawers[s] then
						drawers[s].ready(coins ~= nil)
					end
					heads[s].offer(coins)
				end
			end
		end,
		arrive = function()
			local arriving: { GuiObject } = {}
			local from = scrolledTo()
			for _, card in cards do
				if card.top < from + room and card.top + cardTall > from then
					card.build()
					table.insert(arriving, card.cell :: Frame)
				end
			end
			Anim.stagger(arriving)
		end,
	}
end

return BookPage
