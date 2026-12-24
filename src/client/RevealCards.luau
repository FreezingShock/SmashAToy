-- The words of the claw machine's reveal: the toy's name on a lit ribbon over it, and drawn cards
-- down both sides with what it is worth and what the grab added. Reveal owns the scene behind.
-- The name stays in the top quarter and the cards at the edges, so nothing covers the toy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local ContinuePanel = require(script.Parent.ContinuePanel)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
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
local WIDE = { card = Vector2.new(262, 100), badge = 92, lean = 30, title = 16, value = 38, coin = 34, edge = 58, gap = 26,
	chip = 24, name = 66, ribbon = 88, top = 20, art = 120, page = 1280,
	chance = Vector2.new(330, 76), digits = 46, low = 108, note = 40 }
local PHONE = { card = Vector2.new(166, 62), badge = 54, lean = 16, title = 11, value = 24, coin = 21, edge = 26, gap = 14,
	chip = 14, name = 36, ribbon = 46, top = 8, art = 70, page = 844,
	chance = Vector2.new(210, 46), digits = 27, low = 62, note = 26 }

local LETTER = 0.52 -- how wide a letter of the name font is on average, in text sizes, with some to spare
local CROP = 14 -- pixels of a picture's sheet

-- A card with its picture leaning out over the screen's side of it.
-- Returns its frame, the picture and the value's label.
local function card(layer: Instance, L: any, spec: any): (Frame, GuiObject, TextLabel)
	local root = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(if spec.right then 1 else 0, 0.5),
		Size = UDim2.fromOffset(L.card.X, L.card.Y), Visible = false, Parent = layer })
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, spec.color)
	Ui.make("UIGradient", { Rotation = if spec.right then 180 else 0,
		Color = ColorSequence.new(spec.color:Lerp(C.window, 0.45), C.window), Parent = face })
	-- the words sit clear of the picture
	local words = Ui.clear({ Position = UDim2.new(0, if spec.right then 8 else L.badge - L.lean + 6, 0, 0),
		Size = UDim2.new(1, -(L.badge - L.lean) - 14, 1, 0), ZIndex = 2, Parent = root })
	Ui.text({ Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.28), FontFace = Theme.Fonts.body, TextSize = L.title,
		TextWrapped = false, TextColor3 = C.soft, Text = spec.title, Parent = words })
	local line = Ui.clear({ Position = UDim2.fromScale(0, 0.38), Size = UDim2.fromScale(1, 0.52), Parent = words })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 5), Parent = line })
	if spec.coins then
		Icons.new("coin", L.coin, line).LayoutOrder = 1
	end
	local value = Ui.text({ Name = "Value", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.value, TextSize = L.value, TextColor3 = spec.tint or C.cream, Text = spec.text, LayoutOrder = 2, Parent = line })
	Theme.outline(value, nil, 0.08)
	local badge = Icons.new(spec.icon, L.badge, root)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	local lean = L.badge / 2 - L.lean
	badge.Position = if spec.right then UDim2.new(1, -lean, 0.5, 0) else UDim2.new(0, lean, 0.5, 0)
	badge.ZIndex = 3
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
local function ribbon(layer: Instance, L: any, text: string, color: Color3, glow: Color3, won: { any }): (Frame, { GuiObject })
	local middle = L.top + L.chip + (if #won > 0 then 22 + L.art / 2 else 18 + L.ribbon / 2)
	local root = Ui.clear({ Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0.94, 0, 0, L.ribbon),
		Position = UDim2.new(0.5, 0, 0, middle), Visible = false, Parent = layer })
	local function band(position: UDim2, size: UDim2, tint: Color3, clear: number)
		local strip = Ui.box({ Position = position, Size = size, BackgroundColor3 = tint, Parent = root }, 0)
		Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, clear),
			NumberSequenceKeypoint.new(0.75, clear), NumberSequenceKeypoint.new(1, 1) }), Parent = strip })
	end
	band(UDim2.new(), UDim2.fromScale(1, 1), color:Lerp(C.well, 0.75), 0.12)
	band(UDim2.new(), UDim2.new(1, 0, 0, 3), glow, 0)
	band(UDim2.new(0, 0, 1, -3), UDim2.new(1, 0, 0, 3), glow, 0)

	local gap = math.floor(L.art / 6)
	local line = Ui.clear({ Name = "Title", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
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
	Theme.shadow(name, glow, 16)
	return root, arts
end

-- How big a chance is, 1 (common) to 7: a step for every ten times rarer, and the color of that rarity
local function howRare(chance: number): (number, Color3)
	local level = math.clamp(math.floor(math.log10(1 / chance)) + 1, 1, #Rarity.Order)
	local trim = Rarity.Info[Rarity.Order[level]].trim
	return level, Color3.fromRGB(trim[1], trim[2], trim[3])
end

-- The plate with the chance the toy came with, "1 in 1,250", at the bottom under it. Returns it, its
-- number and a function that plays the count up to it: longer and louder the rarer it was.
local function chancePlate(layer: Instance, L: any, chance: number, above: number): (Frame, () -> (), ((() -> boolean), number) -> ())
	local level, color = howRare(chance)
	local root = Ui.clear({ Name = "Chance", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -L.low - above),
		Size = UDim2.fromOffset(L.chance.X, L.chance.Y), Visible = false, ZIndex = 3, Parent = layer })
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, color)
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.window, 0.55), C.window), Parent = face })
	Ui.text({ Position = UDim2.fromScale(0, 0.06), Size = UDim2.fromScale(1, 0.26), FontFace = Theme.Fonts.body, ZIndex = 2,
		TextSize = math.floor(L.digits * 0.36), TextColor3 = C.soft, Text = "THE CHANCE OF THIS ONE", Parent = root })
	local value = Ui.text({ Name = "Value", Position = UDim2.fromScale(0, 0.32), Size = UDim2.fromScale(1, 0.66), ZIndex = 2,
		FontFace = Theme.Fonts.value, TextSize = L.digits, TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.45),
		Text = "1 in 1", Parent = root })
	Theme.outline(value, nil, 0.08)
	local function settle()
		root.Visible = true
		value.Text = Pool.oneIn(chance)
	end
	local function count(live: () -> boolean, pace: number)
		root.Visible = true
		Anim.show(root, { from = 0.4, rise = 0, seconds = 0.2 })
		local tick = 0
		-- the number climbs through its sizes rather than racing to the end and creeping there
		Motion.over((0.3 + 0.2 * level) / pace, function(t)
			if live() then
				value.Text = Pool.oneIn(chance ^ Motion.out(t))
				local now = math.floor(t * (8 + level * 3))
				if now ~= tick then
					tick = now
					Fx.play("card_count", 0.8 + t * (0.3 + 0.12 * level))
				end
			end
		end)
		if not live() then
			return
		end
		settle()
		Anim.punch(value, 1.15 + level * 0.07)
		Fx.play(if level >= 4 then "card_stamp" else "card_plain", 1 + level * 0.06)
		if level >= 3 then
			Particles.screen(if level >= 5 then "perfect" else "good", root, UDim2.fromScale(0.5, 0.6), { color = color, amount = level / 4 })
		end
		if level >= 5 then
			Particles.screen("coins", root, UDim2.fromScale(0.2, 0.5), { amount = 1 })
			Particles.screen("coins", root, UDim2.fromScale(0.8, 0.5), { amount = 1 })
			Fx.play("reveal_show", 1.2 + level * 0.05)
			Anim.shake(root)
		end
		Anim.shimmer(face, 4, 1.8)
	end
	return root, settle, count
end

-- What a reveal says: the labels at the top, the name, the pictures beside it, four cards (left, left, right,
-- right) and the line over the panel at the end.
export type Sheet = { chips: { Tag.Spec }, name: string, glow: Color3, won: { any }, cards: { any }, note: { text: string, icon: string }?, chance: number? }

-- the words for a toy
function RevealCards.show(s: any, result: any, current: () -> boolean)
	local toy = ToyModel.data(result.id)
	local isNew = result.won == 1

	-- what the toy is, then what winning it added; only things that really happened
	local chips: { Tag.Spec } = {}
	local function chip(spec: any?)
		if spec then
			table.insert(chips, spec)
		end
	end
	chip(Tag.rarity(toy.rarity))
	chip(Tag.trait(result.trait))
	chip(Tag.size(result.size))
	if Traits.get(result.trait) and Traits.size(result.size) then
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
	-- what it is worth on the left, what the grab added on the right
	local grade = GRADES[result.grade] or GRADES.Win
	-- to the hundredth: gold faces add up to numbers like 1.2999999999999998
	local times = math.round((result.gold or 1) * 100) / 100
	local gold = if times > 1 then `, gold x{times}` else ""
	local grab: any = { title = if (result.gradeMult or 1) > 1 then `Your grab: x{result.gradeMult}{gold}` else `Your grab{gold}`, icon = grade.icon, color = grade.color,
		text = string.upper(result.grade or "Win"), tint = grade.color, right = true, stamp = true, perfect = result.grade == "Mint" }
	if result.machine == "drop" then
		-- Toy Drop has no grab to grade: the gold pegs are its extra
		grab = { title = if result.pegs > 0 then `{result.pegs} gold {if result.pegs == 1 then "peg" else "pegs"} hit` else "Gold pegs hit", icon = "star", color = C.gold,
			text = if result.pegs > 0 then `VALUE x{times}` else "NONE", tint = C.gold, right = true, stamp = true }
	end
	if result.machine == "cannon" then
		-- neither has the Toy Cannon: the gold ring is its extra
		grab = { title = if result.ring then "Through the gold ring" else "Gold ring", icon = "star", color = C.gold,
			text = if result.ring then `VALUE x{times}` else "MISSED", tint = C.gold, right = true, stamp = true }
	end
	local specs = {
		{ title = "If fully smashed", icon = "worth", color = C.gold, coins = true, text = "0", total = result.value },
		{ title = "In its Core", icon = "core", color = s.color, coins = true, text = "0", total = result.core },
		grab,
		if isNew
			then { title = "Every sale, forever", icon = "bonus", color = C.green, text = `+{math.round(result.bonus * 1000) / 10}%`,
				tint = C.green, right = true }
			else { title = "In your book", icon = "book", color = C.blue, text = `{Ui.number(result.won)} WON`, right = true },
	}
	RevealCards.present(s, {
		chips = chips, name = Traits.title(toy.name, result.trait, result.size), glow = if result.trait or result.size then s.accent else s.color, won = won, cards = specs,
		chance = result.chance,
		note = if result.stored then { text = "Saved in your inventory", icon = "bag" } else nil,
	}, current)
end

-- Brings the words in one by one; returns when they are all there. `s` is the reveal being shown:
-- its `finish` puts everything in place at once, and `done` says that has happened.
function RevealCards.present(s: any, sheet: Sheet, current: () -> boolean)
	local page, compact = ClawHud.page()
	if not page then
		return
	end
	local L = if compact then PHONE else WIDE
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
	local name, arts = ribbon(layer, L, sheet.name, s.color, sheet.glow, sheet.won)
	local cards = {}
	for i, spec in sheet.cards do
		local frame, badge, value = card(layer, L, spec)
		local side = if spec.right then 1 else 0
		frame.Position = UDim2.new(side, if spec.right then -L.edge else L.edge, 0.6, ((i - 1) % 2 - 0.5) * (L.card.Y + L.gap))
		cards[i] = { frame = frame, badge = badge, value = value, spec = spec }
	end

	local chance, settle, count = nil :: Frame?, nil :: (() -> ())?, nil :: ((() -> boolean, number) -> ())?
	if sheet.chance then
		chance, settle, count = chancePlate(layer, L, sheet.chance, if sheet.note then L.note else 0)
	end

	local function finish()
		s.done = true
		if settle then
			settle()
		end
		for _, item in cards do
			if item.spec.total then
				item.value.Text = Ui.number(item.spec.total)
			end
			Anim.shimmer(item.badge, 5, 2.6)
		end
		ContinuePanel.new(layer, compact, s.color, sheet.note)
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
	for i, item in cards do
		if not live() then
			return
		end
		local spec = item.spec
		item.frame.Visible = true
		item.badge.Visible = not spec.stamp
		Anim.slide(item.frame, Vector2.new(if spec.right then 340 else -340, 0))
		Fx.play("card_in", 1 + i * 0.11)
		if spec.total then
			local tick = 0
			Motion.over((if i == 1 then 0.65 else 0.4) / (s.pace or 1), function(t)
				if live() then
					item.value.Text = Ui.number(math.floor(spec.total * Motion.out(t)))
					if math.floor(t * 10) ~= tick then
						tick = math.floor(t * 10)
						Fx.play("card_count", 1 + t * 0.67)
					end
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
				pause(0.16)
			end
		else
			Fx.play("card_plain", 1 + i * 0.12)
			pause(0.3)
			if live() then
				Anim.punch(item.badge, 1.3)
			end
		end
	end
	-- last of all, how lucky that was
	if count and live() then
		count(live, s.pace or 1)
	end
	if live() then
		finish()
	end
end

return RevealCards
