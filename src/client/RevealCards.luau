-- The words of the claw machine's reveal: the toy's name on a lit ribbon over it, and drawn cards
-- down both sides with what it is worth and what the grab added. Reveal owns the scene behind.
-- The name stays in the top quarter and the cards at the edges, so nothing covers the toy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pool = require(Shared:WaitForChild("Pool"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local ContinuePanel = require(script.Parent.ContinuePanel)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local OddsPlate = require(script.Parent.OddsPlate)
local Particles = require(script.Parent.Particles)
local RarityDress = require(script.Parent.RarityDress)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyModel = require(script.Parent.ToyModel)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RevealCards = {}

local GRADES = {
	Mint = { icon = "grade_mint", color = C.gold },
	Clean = { icon = "grade_clean", color = C.blue },
	Win = { icon = "grade_win", color = C.green },
}

-- every size, for a wide screen and for a phone
local WIDE = { card = Vector2.new(262, 100), badge = 92, lean = 30, title = 16, value = 38, coin = 34, edge = 50, gap = 26,
	chip = 24, name = 66, ribbon = 88, top = 20, art = 120, page = 1280,
	low = 112, note = 32, big = 30, head = 20, odds = 372 }
local PHONE = { card = Vector2.new(166, 62), badge = 54, lean = 16, title = 11, value = 24, coin = 21, edge = 26, gap = 14,
	chip = 14, name = 36, ribbon = 46, top = 8, art = 70, page = 844,
	low = 62, note = 22, big = 19, head = 14, odds = 214 }

local LETTER = 0.52 -- how wide a letter of the name font is on average, in text sizes, with some to spare
local VALUE = 0.46 -- and one of the value font
local FIRST, LAST = 0.1, 0.65 -- when the first and the last of three rows of cards come in, as shares of the roll
local SIDE = 3 -- cards a side, at most
local FILL = { 3, 4, 4, 5, 6, 6, 6 } -- cards a rarity shows at least: a Common is quick, a Divine has every place taken
local ROLL = 0.9 -- seconds for them when there is no number to roll
local CROP = 14 -- pixels of a picture's sheet

-- A card with its picture leaning out over the screen's side of it.
-- Returns its frame, the picture, the value's label and its face.
local function card(layer: Instance, L: any, spec: any): (Frame, GuiObject, TextLabel, Frame)
	local root = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(if spec.right then 1 else 0, 0.5),
		Size = UDim2.fromOffset(L.card.X, L.card.Y), Visible = false, Parent = layer })
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, spec.color)
	Ui.make("UIGradient", { Rotation = if spec.best then 90 elseif spec.right then 180 else 0,
		Color = if spec.best then ColorSequence.new(Theme.hex("D98A12"), Theme.hex("7A3B00")) else ColorSequence.new(spec.color:Lerp(C.window, 0.45), C.window), Parent = face })
	-- the words sit clear of the picture, and over the card's dress
	local words = Ui.clear({ Position = UDim2.new(0, if spec.right then 8 else L.badge - L.lean + 6, 0, 0),
		Size = UDim2.new(1, -(L.badge - L.lean) - 14, 1, 0), ZIndex = 7, Parent = root })
	-- under the plaque's own label, over the set's bar
	local title = Ui.text({ Position = UDim2.fromScale(0, if spec.best then 0.19 elseif spec.share then 0.07 else 0.1), Size = UDim2.fromScale(1, 0.28), FontFace = Theme.Fonts.body, TextSize = L.title,
		TextWrapped = false, TextScaled = true, TextColor3 = C.soft, Text = spec.title, Parent = words })
	Ui.make("UITextSizeConstraint", { MaxTextSize = L.title, Parent = title }) -- a long one shrinks before it leaves the card
	local line = Ui.clear({ Position = UDim2.fromScale(0, if spec.best then 0.44 elseif spec.share then 0.3 else 0.38), Size = UDim2.fromScale(1, 0.52), Parent = words })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 5), Parent = line })
	if spec.coins then
		Icons.new("coin", L.coin, line).LayoutOrder = 1
	end
	-- the longest numbers get smaller letters, so that they stay inside
	local room = L.card.X - (L.badge - L.lean) - 26 - (if spec.coins then L.coin + 5 else 0)
	local longest = #(if spec.total then Ui.coinText(spec.total) else spec.text)
	local size = math.min(if spec.share then L.value * 0.88 else L.value, room / longest / VALUE)
	local value = Ui.text({ Name = "Value", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.value, TextSize = math.floor(size), TextColor3 = spec.tint or C.cream, Text = spec.text, LayoutOrder = 2, Parent = line })
	Theme.outline(value, nil, 0.08)
	local badge = Icons.new(spec.icon, L.badge, root)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	local lean = L.badge / 2 - L.lean
	badge.Position = if spec.right then UDim2.new(1, -lean, 0.5, 0) else UDim2.new(0, lean, 0.5, 0)
	badge.ZIndex = 8
	return root, badge, value, face
end

-- how full the toy's set is, along the bottom of its card; returns what moves it
local function meter(root: Frame, L: any, color: Color3): (number) -> ()
	local tall = math.max(4, math.floor(L.card.Y * 0.07))
	local bar = Ui.box({ Name = "Meter", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -math.floor(L.card.Y * 0.09)),
		Size = UDim2.new(1, -(L.badge - L.lean) - 26, 0, tall), BackgroundColor3 = C.well, ZIndex = 7, Parent = root }, 0)
	Ui.border(bar, 1)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = color:Lerp(C.text, 0.3), Parent = bar }, 0)
	return function(share: number)
		fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	end
end

-- "Your best": a gold plaque instead of a card, with light running over its stripes, a second frame, its own
-- label on the top edge and a trophy. Only a beaten record gets one.
local function plaque(layer: Instance, L: any, spec: any): (Frame, GuiObject, TextLabel)
	local root, badge, value, face = card(layer, L, spec)
	root.Name = "Best"
	-- hard stripes, like a prize ribbon
	local stripes = Ui.box({ Name = "Stripes", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.gold, Parent = face }, 9)
	local keys = {}
	for i = 0, 4 do
		table.insert(keys, NumberSequenceKeypoint.new(i / 5, 0.6))
		table.insert(keys, NumberSequenceKeypoint.new(i / 5 + 0.1, 0.6))
		table.insert(keys, NumberSequenceKeypoint.new(i / 5 + 0.101, 1))
		table.insert(keys, NumberSequenceKeypoint.new(if i == 4 then 1 else i / 5 + 0.199, 1))
	end
	local slant = Ui.make("UIGradient", { Rotation = 25, Transparency = NumberSequence.new(keys), Parent = stripes })
	local shine = Shine.group(root)
	if Shine.on() then
		shine.run(function(now)
			slant.Rotation = 25 + math.sin(now * 1.1) * 14
		end)
	end
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.text, C.gold), Parent = value })
	value.TextColor3 = C.text
	local top = Ui.clear({ Name = "Top", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, L.title + 10), ZIndex = 9, Parent = root })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = top })
	Tag.new(top, { tag = "best", text = "Your best" }, L.title - 1)
	return root, badge, value
end

-- a trait's or size's picture in a pixel frame of its color, without the round border drawn on its card
local function framed(key: string, L: any, parent: Instance, color: Color3): GuiObject?
	local picture = Icons.card(key, L.art, parent)
	if picture then
		picture.ImageRectOffset += Vector2.new(CROP, CROP)
		picture.ImageRectSize -= Vector2.new(CROP, CROP) * 2
		Ui.round(9, picture)
		Ui.rim(picture, color)
	end
	return picture
end

-- The name between two lit lines that fade out at the ends, with the pictures in `won` at either end of it,
-- all centred on one line. Returns it and the pictures, which are still hidden but have their room.
local function ribbon(layer: Instance, L: any, text: string, color: Color3, glow: Color3, won: { any }, tier: number): (Frame, { GuiObject })
	local middle = L.top + L.chip + (if #won > 0 then 22 + L.art / 2 else 18 + L.ribbon / 2)
	local root = Ui.clear({ Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0.94, 0, 0, L.ribbon),
		Position = UDim2.new(0.5, 0, 0, middle), Visible = false, Parent = layer })
	local function band(position: UDim2, size: UDim2, tint: Color3, clear: number)
		local strip = Ui.box({ Position = position, Size = size, BackgroundColor3 = tint, Parent = root }, 0)
		Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, clear),
			NumberSequenceKeypoint.new(0.75, clear), NumberSequenceKeypoint.new(1, 1) }), Parent = strip })
	end
	band(UDim2.new(), UDim2.fromScale(1, 1), color:Lerp(C.well, 0.75), 0.12)
	-- the rarer it is, the heavier the lines: a second pair from Epic, a light running along them from Rare,
	-- stars from Legendary
	local thick = if tier >= 6 then 5 elseif tier >= 3 then 4 else 3
	band(UDim2.new(), UDim2.new(1, 0, 0, thick), glow, 0)
	band(UDim2.new(0, 0, 1, -thick), UDim2.new(1, 0, 0, thick), glow, 0)
	if tier >= 4 then
		band(UDim2.new(0.08, 0, 0, -thick * 2), UDim2.new(0.84, 0, 0, 2), color, 0.15)
		band(UDim2.new(0.08, 0, 1, thick * 2 - 2), UDim2.new(0.84, 0, 0, 2), color, 0.15)
	end
	local shine = Shine.group(root)
	if tier >= 3 and Shine.on() then
		for i, y in { 0, 1 } do
			local streak = Ui.box({ Name = "Streak", AnchorPoint = Vector2.new(0.5, y), Size = UDim2.new(0.09, 0, 0, thick), BackgroundColor3 = C.text, ZIndex = 2, Parent = root }, 0)
			Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), Parent = streak })
			shine.run(function(now)
				local at = now * (0.2 + tier * 0.04) % 1
				streak.Position = UDim2.fromScale(0.12 + 0.76 * (if i == 1 then at else 1 - at), y)
			end)
		end
	end
	if tier >= 5 then
		shine.sparkles(root, { count = tier - 1, color = glow, size = math.floor(L.ribbon / 5) })
	end

	local gap = math.floor(L.art / 6)
	local line = Ui.clear({ Name = "Title", Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, gap), Parent = line })
	local arts = {}
	for i, one in won do
		local slot = Ui.clear({ Name = "Slot", Size = UDim2.fromOffset(L.art, L.art), LayoutOrder = if i == 1 then 1 else 3, Parent = line })
		local picture = framed(one.key, L, slot, one.color)
		if picture then
			picture.Visible = false
			table.insert(arts, picture)
		else
			slot:Destroy()
		end
	end
	-- the longest names get smaller letters, so that the pictures always fit beside them
	local room = L.page - L.edge * 2 - #arts * (L.art + gap)
	local name = Ui.text({ Name = "ToyName", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		TextSize = math.min(L.name, math.floor(room / (utf8.len(text) or #text) / LETTER)), Text = text, LayoutOrder = 2, Parent = line })
	Theme.outline(name, nil, 0.1)
	Theme.shadow(name, glow, 12 + tier * 3)
	if tier >= 4 then
		Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.text, RarityDress.color(tier):Lerp(C.text, 0.45)), Parent = name })
	end
	return root, arts
end

-- What a reveal says: the labels at the top, the name, the pictures beside it, up to three cards a side (the left
-- ones first) and the line over the panel at the end.
export type Sheet = { chips: { Tag.Spec }, name: string, glow: Color3, won: { any }, cards: { any }, note: { text: string, icon: string }?,
	chance: number?, -- with a chance the rarity stands on its plate (OddsPlate) and not among the labels
	held: boolean? } -- the claw still holds the toy: name over labels at the top, all else at the sides, and nothing waits for a press

-- where the words of a toy in the claw's hand stand: the name's middle and its labels' top from the top of the page, and the
-- place of a side's card `row` of `count` from its middle
local function heldName(L: any): number
	return L.top + math.max(L.art, L.ribbon) / 2
end
local function heldLabels(L: any): number
	return heldName(L) + L.ribbon / 2 + 6
end
local function rowAt(L: any, row: number, count: number): number
	return (row - (count + 1) / 2) * (L.card.Y + L.gap)
end

-- for the counter that becomes the first card of this reveal (client/ClawTally)
function RevealCards.places(compact: boolean): { middle: UDim2, first: UDim2, labels: UDim2, label: number, high: number, wide: number }
	local L = if compact then PHONE else WIDE
	return { middle = UDim2.new(0, L.edge, 0.5, 0), first = UDim2.new(0, L.edge, 0.5, rowAt(L, 1, 2)), labels = UDim2.new(0.5, 0, 0, heldLabels(L)),
		label = L.big, high = L.big + 12, wide = L.card.X }
end

function RevealCards.worth(layer: Instance, compact: boolean, total: number): (Frame, GuiObject, TextLabel)
	local L = table.clone(if compact then PHONE else WIDE)
	L.title = L.head
	local root, badge, value = card(layer, L, { title = "Smash Value", icon = "worth", color = C.gold, coins = true, text = "0", total = total })
	return root, badge, value
end

-- The cards of a toy. Its Smash Value, its Core Value and its set are always there. A beaten record, what the grab
-- added and a new toy's bonus come only when they are true, and what is left of the rarity's places (FILL) goes to
-- what the coins buy and how long it takes to smash.
function RevealCards.specs(s: any, result: any): { any }
	local rarity = ToyModel.data(result.id).rarity
	local left: { any } = {
		{ title = "Smash Value", icon = "worth", color = C.gold, coins = true, text = "0", total = result.value },
		{ title = "Core Value", icon = "core", color = s.color, coins = true, text = "0", total = result.core },
	}
	local right: { any } = {}

	local bests = result.bests or {}
	if bests.rarest then
		table.insert(left, { best = true, icon = "trophy", color = C.gold, text = "RAREST YET",
			title = if bests.payout then "Biggest payout too" else `Before: {Pool.oneIn(1 / bests.rarest)}` })
	elseif bests.payout then
		table.insert(left, { best = true, icon = "trophy", color = C.gold, text = "TOP PAYOUT", title = `Before: {Ui.coinText(bests.payout)} coins` })
	end

	local isNew = result.won == 1
	local set = result.set
	if set then
		local missing = set.total - set.found
		local count = `{set.found}/{set.total}`
		table.insert(right, { icon = "book", color = if isNew then C.green else C.blue,
			title = if missing == 0 then `{rarity} collection` elseif isNew and missing <= 3 then `{missing} more {rarity} to find!`
				elseif isNew then `New {rarity} toy!` else `{rarity} collection`,
			text = if missing == 0 and isNew then "COMPLETE!" else count,
			before = if isNew then `{set.found - 1}/{set.total}` else nil,
			from = (set.found - (if isNew then 1 else 0)) / set.total, share = set.found / set.total })
	end

	-- what winning it added; a plain win adds nothing and says nothing
	local grade = GRADES[result.grade] or GRADES.Win
	-- to the hundredth: gold faces add up to numbers like 1.2999999999999998
	local times = math.round((result.gold or 1) * 100) / 100
	if (result.dice or 1) > 1 then
		-- at Toy Drop and the Toy Cannon the dice have a card to themselves
		table.insert(right, { title = "Your dice", icon = "luck", color = C.gold, text = `VALUE x{math.round(result.dice * 100) / 100}`, tint = C.gold, stamp = true })
		times = math.round((result.gold or 1) / result.dice * 100) / 100
	end
	local gold = if times > 1 then `, gold x{times}` else ""
	if result.machine == "drop" then
		-- Toy Drop has no grab to grade: the gold pegs are its extra
		if result.pegs > 0 then
			table.insert(right, { title = `{result.pegs} gold {if result.pegs == 1 then "peg" else "pegs"} hit`, icon = "star", color = C.gold,
				text = `VALUE x{times}`, tint = C.gold, stamp = true })
		end
	elseif result.machine == "cannon" then
		-- neither has the Toy Cannon: the gold ring is its extra
		if result.ring then
			table.insert(right, { title = "Through the gold ring", icon = "star", color = C.gold, text = `VALUE x{times}`, tint = C.gold, stamp = true })
		end
	elseif (result.gradeMult or 1) > 1 or gold ~= "" then
		table.insert(right, { title = if (result.gradeMult or 1) > 1 then `Your grab: x{result.gradeMult}{gold}` else `Your grab{gold}`, icon = grade.icon, color = grade.color,
			text = string.upper(result.grade or "Win"), tint = grade.color, stamp = true, perfect = result.grade == "Mint" })
	end
	if isNew then
		table.insert(right, { title = "Every sale, forever", icon = "bonus", color = C.green, text = `+{math.round(result.bonus * 1000) / 10}%`, tint = C.green })
	end

	local extras: { any } = {}
	local goal, hits = result.goal, result.hits
	if goal and goal.share >= 0.01 then
		table.insert(extras, { title = `Toward {goal.name}`, icon = "claw", color = C.pink,
			text = if goal.share >= 1 then "PAID FOR!" else `{math.floor(goal.share * 100)}%`, tint = C.pink:Lerp(C.text, 0.4) })
	end
	if hits then
		table.insert(extras, { title = "To smash it", icon = hits.tool, color = C.orange,
			text = `{Ui.number(hits.count)} {if hits.count == 1 then "HIT" else "HITS"}`, tint = C.orange:Lerp(C.text, 0.4) })
	end
	for _, spec in extras do
		if #left + #right >= FILL[math.min(s.tier, #FILL)] then
			break
		end
		table.insert(if #right < SIDE then right else left, spec)
	end

	for _, spec in right do
		spec.right = true
	end
	return table.move(right, 1, #right, #left + 1, left)
end

-- the ones beside a toy in the claw's hand (Nate): what all of it is worth, its core, and how far the collection of its
-- rarity is. A record is a label there.
local HELD = { worth = true, core = true, book = true }
local MOST = 3 -- labels there

-- the words for a toy; `held` for one the claw still holds
function RevealCards.show(s: any, result: any, current: () -> boolean, held: boolean?)
	local toy = ToyModel.data(result.id)
	local isNew = result.won == 1

	-- what the toy is, then what winning it added; only things that really happened
	local chips: { Tag.Spec } = {}
	local function chip(spec: any?)
		if spec then
			table.insert(chips, spec)
		end
	end
	if not result.chance then
		chip(Tag.rarity(toy.rarity))
	end
	chip(Tag.trait(result.trait))
	chip(Tag.size(result.size))
	if Traits.get(result.trait) and Traits.size(result.size) and not held then
		chip({ tag = "double", text = "Double roll" })
	end
	if result.golden then
		chip({ tag = "first", text = "Lucky Play!" })
	end
	if result.first == "rarity" then
		chip({ tag = "first", text = `First {toy.rarity}!` })
	elseif result.first == "ever" then
		chip({ tag = "first", text = "First win!" })
	elseif isNew then
		chip({ tag = "new", text = "New!" })
	end
	-- in the order the name says them: "Colossal Galaxy ..."
	local won: { any } = {}
	local size, trait = Tag.size(result.size), Tag.trait(result.trait)
	if size then
		table.insert(won, { key = "size_" .. result.size, color = size.color })
	end
	if trait then
		table.insert(won, { key = "trait_" .. result.trait, color = trait.color })
	end
	local specs = RevealCards.specs(s, result)
	if held then
		local few = {}
		for _, spec in specs do
			if HELD[spec.icon] then
				spec.stands = spec.icon == "worth" -- the dice have counted it up already
				table.insert(few, spec)
			end
		end
		specs = few
		local bests = result.bests or {}
		if bests.rarest or bests.payout then
			chip({ tag = "best", text = if bests.rarest then "Rarest yet!" else "Top payout!" })
		end
		if result.stored then
			chip({ tag = "new", text = "Saved in inventory" })
		end
		while #chips > MOST do -- more than that and nobody reads any of them
			table.remove(chips)
		end
	end
	RevealCards.present(s, {
		chips = chips, name = Traits.title(toy.name, result.trait, result.size), glow = if result.trait or result.size then s.accent else s.color, won = won, cards = specs,
		chance = result.chance,
		note = if result.stored and not held then { text = "Saved in your inventory", icon = "bag" } else nil,
		held = held,
	}, current)
end

-- Brings the words in one by one; returns when they are all there. `s` is the reveal being shown:
-- its `finish` puts everything in place at once, and `done` says that has happened.
function RevealCards.present(s: any, sheet: Sheet, current: () -> boolean)
	local page, compact = ClawHud.page()
	if not page then
		return
	end
	local L = table.clone(if compact then PHONE else WIDE)
	if sheet.held then
		L.chip, L.title = L.big, L.head
	end
	local layer = Ui.clear({ Name = "Reveal", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	s.layer = layer
	local tall = L.chip + 12
	local chips = Ui.clear({ Name = "Chips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, L.top),
		Size = UDim2.new(1, 0, 0, tall), Visible = false, Parent = layer })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, if compact then 6 else 10), Parent = chips })
	for i, spec in sheet.chips do
		Tag.new(chips, spec, L.chip, tall).LayoutOrder = i
	end
	local name, arts = ribbon(layer, L, sheet.name, s.color, sheet.glow, sheet.won, s.tier)
	local cards = {}
	local count = { 0, 0 } -- on the left, on the right
	for i, spec in sheet.cards do
		local side = if spec.right then 2 else 1
		count[side] += 1
		local frame, badge, value = (if spec.best then plaque else card)(layer, L, spec)
		RarityDress.new(frame, L.card.X, L.card.Y, compact, { delay = i * 0.35 })(if spec.best then math.max(s.tier, 5) else s.tier,
			if spec.best then C.gold elseif s.tier >= 4 then s.color else nil)
		cards[i] = { frame = frame, badge = badge, value = value, spec = spec, row = count[side], side = side }
		if spec.share then
			cards[i].fill = meter(frame, L, spec.color)
			cards[i].fill(spec.from)
			value.Text = spec.before or spec.text
		end
	end
	for _, item in cards do
		item.frame.Position = UDim2.new(item.side - 1, if item.side == 2 then -L.edge else L.edge, 0.6,
			(item.row - (count[item.side] + 1) / 2) * (L.card.Y + L.gap))
	end
	local rows = math.max(count[1], count[2])
	local odds = if sheet.chance then OddsPlate.new(layer, compact, { chance = sheet.chance, tier = s.tier, low = L.low + (if sheet.note then L.note else 0), beat = s.beat }) else nil
	if sheet.held then
		-- the toy has the middle: its name and labels are over it, the rarity and its chance lead the right side
		name.Position = UDim2.new(0.5, 0, 0, heldName(L))
		chips.Position = UDim2.new(0.5, 0, 0, heldLabels(L))
		local first = if odds then 1 else 0
		for _, item in cards do
			local many = if item.side == 2 then count[2] + first else count[1]
			item.frame.Position = UDim2.new(item.side - 1, if item.side == 2 then -L.edge else L.edge, 0.5, rowAt(L, item.row + (if item.side == 2 then first else 0), many))
		end
		if odds then
			local size = odds.root.Size
			local seat = Ui.clear({ Name = "Seat", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -L.edge, 0.5, rowAt(L, 1, count[2] + 1) - L.gap / 2), Size = size, ZIndex = 3, Parent = layer })
			Ui.make("UIScale", { Scale = math.min(1, L.odds / size.X.Offset), Parent = seat })
			odds.root.AnchorPoint, odds.root.Position, odds.root.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), seat
		end
	end
	-- the counter of the dice stands where its card is: they change places unseen
	local function takeSeat()
		if s.seat then
			s.seat.destroy()
			s.seat = nil
		end
	end

	local function finish()
		s.done = true
		if odds then
			odds.settle()
		end
		for _, item in cards do
			if item.spec.total then
				item.value.Text = Ui.coinText(item.spec.total)
			end
			if item.fill then
				item.fill(item.spec.share)
				item.value.Text = item.spec.text
			end
			Anim.shimmer(item.badge, 5, 2.6)
		end
		takeSeat()
		if not sheet.held then
			ContinuePanel.new(layer, compact, s.color, sheet.note, s.tier)
		end
	end
	s.finish = function()
		if s.done then
			return
		end
		chips.Visible, name.Visible = true, true
		for _, picture in arts do
			picture.Visible = true
		end
		for _, item in cards do
			item.frame.Visible, item.badge.Visible = true, true
		end
		finish()
	end
	if s.hurried then
		s.finish()
		return
	end
	local function live(): boolean
		return current() and not s.done
	end
	local function pause(seconds: number)
		Motion.over(seconds / (s.pace or 1), function() end)
	end

	-- the name slams down, the plates drop in over it
	Anim.show(name, { from = 1.7, rise = 0, seconds = 0.3 })
	pause(0.2)
	if live() then
		chips.Visible = true
		Anim.slide(chips, Vector2.new(0, -90))
		Fx.play("card_traits")
		for _, picture in arts do
			picture.Visible = true
			Anim.show(picture, { from = 1.6, rise = 0, seconds = 0.3 })
		end
	end
	pause(0.25)
	-- The cards come in while the number rolls (Nate: it saves time), one row at a time from both sides, and
	-- their coins land with it.
	local pace = s.pace or 1
	local seconds = if odds then odds.seconds else ROLL
	local function bring(i: number, item: any, rest: number)
		local spec = item.spec
		item.frame.Visible = true
		item.badge.Visible = not spec.stamp
		if spec.best then
			-- it does not slide in with the others: it is slammed on
			Anim.show(item.frame, { from = 1.9, rise = 0, seconds = 0.26 })
			pause(0.16)
			if live() then
				Fx.play("card_stamp", 1.2)
				Particles.screen("perfect", item.frame, UDim2.fromScale(0.5, 0.5), { color = C.gold, amount = 0.8, scale = if compact then 0.6 else 1 })
				Particles.screen("coins", item.frame, UDim2.fromScale(0.5, 0.5), { amount = 0.7, scale = if compact then 0.6 else 1 })
				Anim.punch(item.badge, 1.35)
			end
			return
		end
		if spec.stands and s.seat then
			takeSeat()
		else
			Anim.slide(item.frame, Vector2.new(if spec.right then 340 else -340, 0))
		end
		if spec.stands then
			item.value.Text = Ui.coinText(spec.total)
			Anim.punch(item.value)
			Particles.screen("coins", item.frame, UDim2.fromScale(0.62, 0.62), { amount = 1 })
		elseif spec.total then
			Motion.over(rest / pace, function(t)
				if live() then
					item.value.Text = Ui.coinText(math.floor(spec.total * Motion.out(t)))
				end
			end)
			if live() then
				Anim.punch(item.value)
				Particles.screen("coins", item.frame, UDim2.fromScale(0.62, 0.62), { amount = if i == 1 then 1 else 0.5 })
			end
		elseif spec.stamp then
			-- the medal is stamped on
			pause(0.24)
			if live() then
				Anim.show(item.badge, { from = 3, rise = 0, seconds = 0.2 })
				pause(0.14)
			end
			if live() then
				Fx.play("card_stamp")
				Anim.punch(item.value, 1.35)
				Particles.screen(if spec.perfect then "perfect" else "good", item.frame, item.badge.Position, { color = spec.color })
			end
		else
			pause(0.3)
			if live() and item.fill then
				-- the bar grows to its new place, then the count goes up
				Motion.over(0.25 / pace, function(t)
					if live() then
						item.fill(Motion.lerp(spec.from, spec.share, Motion.out(t)))
					end
				end)
				if live() and spec.before then
					item.value.Text = spec.text
					Anim.punch(item.value, 1.3)
					Fx.play("card_plain", 1.2)
				end
			end
			if live() then
				Anim.punch(item.badge, 1.3)
			end
		end
	end
	for row = 1, rows do
		local at = FIRST + (LAST - FIRST) * (row - 1) / (SIDE - 1)
		task.delay(at * seconds / pace, function()
			if not live() then
				return
			end
			Fx.play("card_in", 1 + row * 0.15)
			for i, item in cards do
				if item.row == row then
					task.spawn(bring, i, item, (1 - at) * seconds)
				end
			end
		end)
	end
	if odds and live() then
		odds.count(live, pace)
	else
		pause(seconds)
	end
	if live() and Anim.reduced() then
		pause(seconds) -- the number stood at once, the cards are still coming
	end
	pause(0.2)
	if live() then
		finish()
	end
end

return RevealCards
