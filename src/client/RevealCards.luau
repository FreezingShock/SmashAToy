-- The words of the claw machine's reveal: the toy's name on a lit ribbon over it, and drawn cards
-- down both sides with what it is worth and what the grab added. Reveal owns the scene behind.
-- The name stays in the top quarter and the cards at the edges, so nothing covers the toy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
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
	chip = 24, name = 66, ribbon = 88, top = 20, art = 150 }
local PHONE = { card = Vector2.new(166, 62), badge = 54, lean = 16, title = 11, value = 24, coin = 21, edge = 26, gap = 14,
	chip = 14, name = 36, ribbon = 46, top = 8, art = 88 }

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

-- the name between two lit lines that fade out at the ends
local function ribbon(layer: Instance, L: any, text: string, color: Color3, glow: Color3): Frame
	local root = Ui.clear({ Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0.78, 0, 0, L.ribbon),
		Position = UDim2.new(0.5, 0, 0, L.top + L.chip + 18 + L.ribbon / 2), Visible = false, Parent = layer })
	local function band(position: UDim2, size: UDim2, tint: Color3, clear: number)
		local strip = Ui.box({ Position = position, Size = size, BackgroundColor3 = tint, Parent = root }, 0)
		Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, clear),
			NumberSequenceKeypoint.new(0.75, clear), NumberSequenceKeypoint.new(1, 1) }), Parent = strip })
	end
	band(UDim2.new(), UDim2.fromScale(1, 1), color:Lerp(C.well, 0.75), 0.12)
	band(UDim2.new(), UDim2.new(1, 0, 0, 3), glow, 0)
	band(UDim2.new(0, 0, 1, -3), UDim2.new(1, 0, 0, 3), glow, 0)
	local name = Ui.text({ Name = "ToyName", Position = UDim2.fromScale(0.08, 0.04), Size = UDim2.fromScale(0.84, 0.92), TextScaled = true,
		TextWrapped = false, Text = text, ZIndex = 2, Parent = root })
	Ui.make("UITextSizeConstraint", { MaxTextSize = L.name, Parent = name })
	Theme.outline(name, nil, 0.1)
	Theme.shadow(name, glow, 16)
	return root
end

-- Brings the words in one by one; returns when they are all there. `s` is the reveal being shown:
-- its `finish` puts everything in place at once, and `done` says that has happened.
function RevealCards.show(s: any, result: any, current: () -> boolean)
	local page, compact = ClawHud.page()
	if not page then
		return
	end
	local L = if compact then PHONE else WIDE
	local toy = ToyModel.data(result.id)
	local layer = Ui.clear({ Name = "Reveal", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	s.layer = layer
	local isNew = result.won == 1

	-- what the toy is, then what winning it added; only things that really happened. With the size or trait
	-- picture in a corner there is only room between them for half, so the second half gets its own row.
	local split = Traits.get(result.trait) ~= nil or Traits.size(result.size) ~= nil
	local bonus = result.first ~= nil or isNew or (result.stageBonus or 0) > 0
		or (Traits.get(result.trait) ~= nil and Traits.size(result.size) ~= nil)
	local tall = L.chip + 12
	local below = if split and bonus then tall + (if compact then 10 else 16) else 0
	local chips = Ui.clear({ Name = "Chips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, L.top),
		Size = UDim2.fromOffset(760, tall + below), Visible = false, Parent = layer })
	local function row(y: number): Frame
		local frame = Ui.clear({ Name = "Row", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, tall), Parent = chips })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, if compact then 6 else 10), Parent = frame })
		return frame
	end
	local first = row(0)
	local second = if split and bonus then row(below) else first
	local order = 0
	local function chip(spec: any?, into: Frame?)
		if spec then
			order += 1
			Tag.new(into or second, spec, L.chip, tall).LayoutOrder = order
		end
	end
	chip(Tag.rarity(toy.rarity), first)
	chip(Tag.trait(result.trait), first)
	chip(Tag.size(result.size), first)
	if Traits.get(result.trait) and Traits.size(result.size) then
		chip({ tag = "double", text = "Double roll" })
	end
	if (result.stageBonus or 0) > 0 then
		chip({ tag = "machine", text = "Machine", value = `+{math.round(result.stageBonus * 100)}%` })
	end
	if result.first == "rarity" then
		chip({ tag = "first", text = `First {toy.rarity}!` })
	elseif result.first == "ever" then
		chip({ tag = "first", text = "First win!" })
	elseif isNew then
		chip({ tag = "new", text = "New!" })
	end
	local name = ribbon(layer, L, Traits.title(toy.name, result.trait, result.size), s.color,
		if result.trait or result.size then s.accent else s.color)
	name.Position += UDim2.fromOffset(0, below)

	-- what it is worth on the left, what the grab added on the right
	local grade = GRADES[result.grade] or GRADES.Win
	local gold = if (result.gold or 1) > 1 then `, gold x{result.gold}` else ""
	local grab: any = { title = if (result.gradeMult or 1) > 1 then `Your grab: x{result.gradeMult}{gold}` else `Your grab{gold}`, icon = grade.icon, color = grade.color,
		text = string.upper(result.grade or "Win"), tint = grade.color, right = true, stamp = true }
	if result.machine == "drop" then
		-- Toy Drop has no grab to grade: the gold pegs are its extra
		grab = { title = if result.pegs > 0 then `{result.pegs} gold {if result.pegs == 1 then "peg" else "pegs"} hit` else "Gold pegs hit", icon = "star", color = C.gold,
			text = if result.pegs > 0 then `VALUE x{result.gold}` else "NONE", tint = C.gold, right = true, stamp = true }
	end
	if result.machine == "cannon" then
		-- neither has the Toy Cannon: the gold ring is its extra
		grab = { title = if result.ring then "Through the gold ring" else "Gold ring", icon = "star", color = C.gold,
			text = if result.ring then `VALUE x{result.gold}` else "MISSED", tint = C.gold, right = true, stamp = true }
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
	local cards = {}
	for i, spec in specs :: { any } do
		local frame, badge, value = card(layer, L, spec)
		local side = if spec.right then 1 else 0
		frame.Position = UDim2.new(side, if spec.right then -L.edge else L.edge, 0.6, ((i - 1) % 2 - 0.5) * (L.card.Y + L.gap))
		cards[i] = { frame = frame, badge = badge, value = value, spec = spec }
	end

	-- the size and trait pictures in the top corners, clear of the toy and the tip
	local arts = {}
	local won = {}
	if Traits.size(result.size) then
		table.insert(won, "size_" .. result.size)
	end
	if Traits.get(result.trait) then
		table.insert(won, "trait_" .. result.trait)
	end
	for i, key in won do
		local picture = Icons.card(key, L.art, layer)
		if picture then
			picture.AnchorPoint = Vector2.new(if i == 1 then 0 else 1, 0)
			picture.Position = UDim2.new(if i == 1 then 0 else 1, if i == 1 then L.edge else -L.edge, 0, L.top)
			picture.Visible = false
			table.insert(arts, picture)
		end
	end

	local function finish()
		s.done = true
		for _, item in cards do
			if item.spec.total then
				item.value.Text = Ui.number(item.spec.total)
			end
			Anim.shimmer(item.badge, 5, 2.6)
		end
		local press = if UserInputService.TouchEnabled then "Tap to continue" else "Click to continue"
		ClawHud.tip(if result.stored then `Saved in your inventory  •  {press}` else press)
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
		Motion.over(seconds, function() end)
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
			Motion.over(if i == 1 then 0.65 else 0.4, function(t)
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
				Particles.screen(if result.grade == "Mint" then "perfect" else "good", item.frame, item.badge.Position, { color = spec.color })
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
	if live() then
		finish()
	end
end

return RevealCards
