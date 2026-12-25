-- The "1 in N" plate of a reveal: the toy's rarity and the chance it came with, as one thing. The number rolls up
-- on wheels like a mileage counter, through every size on the way, while the plate climbs from Common to the
-- toy's own rarity and is dressed richer at each one (RarityDress). Then the final words are stamped on.
-- A rare dice roll wears the same plate, climbing through the rolls instead (`ladder`, client/RollShow).
-- How fast it climbs is OddsRoll's; anything else that shows "1 in N" uses `Tag.odds` or `Pool.oneIn`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local OddsRoll = require(Shared:WaitForChild("OddsRoll"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local RarityDress = require(script.Parent.RarityDress)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local OddsPlate = {}

local WIDE = { width = 380, wider = 20, height = 120, tag = 20, digits = 62, middle = 58, sub = 18, pip = Vector2.new(34, 9), gap = 5, pad = 22 }
local PHONE = { width = 232, wider = 11, height = 69, tag = 12, digits = 34, middle = 36, sub = 11, pip = Vector2.new(20, 5), gap = 3, pad = 12 }

-- The words stand at ZIndex 7, over the dress (5): its lights and blocks pass behind them.
-- widths in digit sizes
local WHEEL, COMMA, LEAD, SPACE = 0.58, 0.24, 1.15, 0.2
local WINDOW = 1.08 -- height of the wheels' window
local TICK = 0.045 -- seconds between two ticks at the least
local FULL = 1e6 -- from here the words are short ("1 in 2.1M"), so the whole number stands under them

export type Plate = {
	root: Frame,
	seconds: number, -- how long the roll takes at a pace of 1
	settle: () -> (), -- everything at once, for a player who skips
	count: (live: () -> boolean, pace: number) -> (), -- plays it; returns when it has landed
}

-- the wheels: returns their group and what writes a number on them (`loose` 1 rolling, 0 standing still)
local function wheels(parent: Instance, goal: number, size: number, middle: number, color: Color3): (Frame, (number, number, number) -> (), (Color3) -> ())
	local tenths = goal < 10 and goal % 1 ~= 0 -- "1 in 7.5" has a wheel behind the point
	local scale = if tenths then 10 else 1
	local count = OddsRoll.wheels(goal * scale)
	local wheel, comma, high = math.ceil(size * WHEEL), math.ceil(size * COMMA), math.ceil(size * WINDOW)
	local lead, space = size * LEAD, size * SPACE

	local group = Ui.clear({ Name = "Wheels", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, middle), Size = UDim2.fromOffset(0, high), ZIndex = 7, Parent = parent })
	local first = Ui.text({ Name = "Lead", Size = UDim2.new(0, lead, 1, 0), FontFace = Theme.Fonts.value, TextSize = math.floor(size * 0.74), TextColor3 = C.soft, Text = "1 in", Parent = group })
	Theme.outline(first, nil, 0.08)
	-- they stand from the right, so a longer number only opens the window further
	local window = Ui.box({ Name = "Window", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(0, high), BackgroundColor3 = C.well,
		ClipsDescendants = true, Parent = group }, 5)
	local rim = Ui.border(window, 2, color)

	local list = {}
	local at = space / 2
	for place = 0, count - 1 do
		if (tenths and place == 1) or (not tenths and place > 0 and place % 3 == 0) then
			local mark = Ui.text({ Name = "Mark", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -at, 0, 0), Size = UDim2.new(0, comma, 1, 0), FontFace = Theme.Fonts.value, TextSize = size,
				TextColor3 = C.soft, Text = if tenths then "." else ",", Parent = window })
			at += comma
			list[place] = { mark = mark }
		else
			list[place] = {}
		end
		local one = list[place]
		one.faces, one.shown = {}, {}
		for i = 1, 2 do
			one.faces[i] = Ui.text({ Name = "Digit", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -at, 0, 0), Size = UDim2.new(0, wheel, 1, 0), FontFace = Theme.Fonts.value, TextSize = size,
				TextColor3 = color:Lerp(C.text, 0.55), Text = "", Parent = window })
		end
		one.right = at
		at += wheel
		one.left = at + space / 2
	end
	-- darker at the top and bottom, as if they were round
	local shade = Ui.box({ Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.well, ZIndex = 3, Parent = window })
	Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.3, 1),
		NumberSequenceKeypoint.new(0.7, 1), NumberSequenceKeypoint.new(1, 0.1) }), Parent = shade })

	local open = 0 -- how wide the window is now
	local function face(one: any, i: number, digit: number?, y: number)
		if one.shown[i] ~= digit then
			one.shown[i] = digit
			one.faces[i].Text = if digit then tostring(digit) else ""
		end
		one.faces[i].Position = UDim2.new(1, -one.right, 0, y)
	end
	local function write(value: number, loose: number, dt: number)
		value *= scale
		local wide = 0
		for place = 0, count - 1 do
			local one = list[place]
			local digit, after, roll = OddsRoll.wheel(value, place, loose)
			face(one, 1, digit, -roll * high)
			face(one, 2, if roll > 0 then after else nil, (1 - roll) * high)
			if digit or roll > 0 then
				wide = one.left
			end
			if one.mark then
				one.mark.Visible = digit ~= nil
			end
		end
		open = if open == 0 then wide else open + (wide - open) * Motion.follow(22, dt)
		window.Size = UDim2.fromOffset(open, high)
		group.Size = UDim2.fromOffset(open + lead + space, high)
	end
	local function tint(now: Color3)
		rim.Color = now
		for place = 0, count - 1 do
			for _, digit in list[place].faces do
				digit.TextColor3 = now:Lerp(C.text, 0.55)
			end
		end
	end
	return group, write, tint
end

-- how wide the wheels of a number are, in digit sizes
local function reach(goal: number): number
	local tenths = goal < 10 and goal % 1 ~= 0
	local count = OddsRoll.wheels(goal * (if tenths then 10 else 1))
	return count * WHEEL + (if tenths then 1 else (count - 1) // 3) * COMMA + LEAD + SPACE * 2
end

-- what the plate climbs: a label, a color and how richly it is dressed (RarityDress, 1 to 7) at each step
export type Rung = { tag: Tag.Spec, color: Color3, dress: number }

-- seven rarities, or all of them for a climb that ends past Divine
local function rarities(tier: number): { Rung }
	local out = {}
	for i, name in (if tier > #Rarity.Order then Rarity.All else Rarity.Order) do
		out[i] = { tag = Tag.rarity(name), color = RarityDress.color(i), dress = i }
	end
	return out
end

-- `tier` is the step of the ladder it ends on: the toy's rarity, or what `ladder` holds instead. `unit` stands
-- under the number and says what it counts. `low` is how far its bottom edge is from the bottom of the page. `beat` hears each rarity on the way, and true
-- with the last one: the scene behind moves with it.
function OddsPlate.new(layer: Instance, compact: boolean, look: { chance: number, tier: number, low: number, beat: ((number, boolean) -> ())?, ladder: { Rung }?, unit: string? }): Plate
	local L = if compact then PHONE else WIDE
	local tier, goal = look.tier, OddsRoll.goal(look.chance)
	local ladder = look.ladder or rarities(tier)
	local grade = math.min(ladder[tier].dress, #Rarity.Order)
	local long = goal >= FULL or look.unit ~= nil
	local width, height = L.width + L.wider * grade, L.height + (if long then L.sub else 0)
	-- a common toy with a wild trait is still a big moment
	local party = math.clamp(math.max(grade, math.floor(math.log10(goal)) + 1), 1, #Rarity.Order)

	local root = Ui.clear({ Name = "Chance", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -look.low), Size = UDim2.fromOffset(width, height), Visible = false, ZIndex = 3, Parent = layer })
	local plate, rim = Ui.card({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, C.text)
	local wash = Ui.make("UIGradient", { Rotation = 90, Parent = plate })
	local dress = RarityDress.new(root, width, height, compact, { wings = true })

	local top = Ui.clear({ Name = "Rarity", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, L.tag + 14), ZIndex = 6, Parent = root })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = top })
	local _, name = Tag.new(top, ladder[1].tag, L.tag)

	-- one light for every step, lit up to the one it is at
	local pips = Ui.clear({ Name = "Pips", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -L.pip.Y * 1.4), Size = UDim2.new(1, 0, 0, L.pip.Y), ZIndex = 2, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, L.gap), Parent = pips })
	local lights = {}
	-- the pips of a long ladder (past Divine) are narrower, so they still fit
	local wide = math.floor(L.pip.X * #Rarity.Order / math.max(#ladder, #Rarity.Order))
	for i = 1, #ladder do
		lights[i] = Ui.box({ Name = "Pip", Size = UDim2.fromOffset(wide, L.pip.Y), LayoutOrder = i, Parent = pips }, 0)
		Ui.border(lights[i], if compact then 1 else 2)
	end

	local room = width - L.pad * 2
	local group, write, tint = wheels(root, goal, math.min(L.digits, math.floor(room / reach(goal))), L.middle, ladder[1].color)
	local said = Pool.oneIn(look.chance)
	local value = Ui.text({ Name = "Value", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, L.middle), Size = UDim2.new(1, 0, 0, L.digits * 1.4), FontFace = Theme.Fonts.value,
		TextSize = math.floor(L.digits * (0.98 + grade * 0.03)), TextColor3 = C.text, Text = said, Visible = false, ZIndex = 7, Parent = root })
	Theme.outline(value, nil, 0.08)
	local ink = Ui.make("UIGradient", { Rotation = 90, Parent = value })
	local whole: TextLabel? = nil
	if long then
		local text = Ui.text({ Name = "Whole", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -L.pip.Y * 2.7), Size = UDim2.new(1, 0, 0, L.sub), FontFace = Theme.Fonts.value,
			TextSize = L.sub, TextColor3 = C.soft, Text = if not look.unit then "1 in " .. Ui.number(goal) elseif goal >= FULL then `{Ui.number(goal)} {look.unit}` else look.unit, Visible = false, ZIndex = 7, Parent = root })
		Theme.outline(text, nil, 0.08)
		whole = text
	end

	local worn = 0
	local function wear(rung: number)
		if rung == worn then
			return
		end
		worn = rung
		local color = ladder[rung].color
		rim(color:Lerp(C.text, 0.15))
		wash.Color = ColorSequence.new(color:Lerp(C.window, 0.45), C.window)
		name(ladder[rung].tag)
		tint(color)
		for i, light in lights do
			light.BackgroundColor3 = if i <= rung then ladder[i].color:Lerp(C.text, 0.2) else C.edge:Lerp(C.well, 0.45)
		end
		dress(ladder[rung].dress, ladder[rung].color)
	end

	local settled = false
	local function settle()
		if settled then
			return
		end
		settled = true
		root.Visible = true
		wear(tier)
		group.Visible, value.Visible = false, true
		ink.Color = ColorSequence.new(C.text, ladder[tier].color:Lerp(C.text, 0.3))
		if whole then
			whole.Visible = true
		end
	end

	local function count(live: () -> boolean, pace: number)
		if Anim.reduced() then
			settle()
			return
		end
		wear(1)
		write(1, 1, 0)
		Anim.show(root, { from = 0.4, rise = 0, seconds = 0.2 })
		local decades = math.log10(goal)
		local before, ticked, tick, size = os.clock(), 0, 0, 0
		Motion.over(OddsRoll.seconds(goal, tier) / pace, function(t)
			if t >= 1 or not live() then
				return
			end
			local now, share = os.clock(), OddsRoll.share(t)
			-- the last of it stands the wheels square
			write(OddsRoll.value(goal, t), 1 - t ^ 12, now - before)
			before = now
			local rung = OddsRoll.rung(tier, t)
			if rung ~= worn then
				wear(rung)
				Anim.punch(root, 1.05 + rung * 0.015)
				Fx.play("reveal_step", 1.13 ^ (rung - 1))
				if look.beat then
					look.beat(rung, false)
				end
			elseif math.floor(share * decades) ~= size then
				-- ten times rarer
				size = math.floor(share * decades)
				Anim.punch(group, 1.1)
			end
			local step = math.floor(share * (6 + decades * 7))
			if step ~= tick and now - ticked >= TICK then
				tick, ticked = step, now
				Fx.play("card_count", 0.8 + share * (0.35 + 0.1 * party))
			end
		end)
		if not live() then
			return
		end
		settle()
		-- it lands
		local color = ladder[tier].color
		Anim.punch(root, 1.06 + party * 0.02)
		Anim.show(value, { from = 1.5 + party * 0.12, rise = 0, seconds = 0.26 })
		Fx.play(if party >= 4 then "card_stamp" else "card_plain", 1 + party * 0.06)
		local at = UDim2.new(0.5, 0, 0, L.middle)
		local scale = if compact then 0.6 else 1
		Particles.screen(if party >= 4 then "perfect" else "good", root, at, { color = color, amount = 0.4 + party / 7, scale = scale, z = 6 })
		if party >= 5 then
			Particles.screen("coins", root, UDim2.fromScale(0.1, 0.5), { amount = 1, scale = scale, z = 6 })
			Particles.screen("coins", root, UDim2.fromScale(0.9, 0.5), { amount = 1, scale = scale, z = 6 })
			Fx.play("reveal_show", 1.2 + party * 0.05)
		end
		if party >= 6 then
			Particles.screen("confetti", root, at, { color = color, accent = C.gold, scale = scale, z = 6 })
		end
		if look.beat then
			look.beat(tier, true)
		end
	end

	return { root = root, seconds = OddsRoll.seconds(goal, tier), settle = settle, count = count }
end

return OddsPlate
