-- After a machine reaches a new rarity: the machine before and after with an arrow of blocks between them,
-- and what the upgrade changed, each number on its own card with a coin beside coins. One press goes on.
-- The new machine is the big one: it lands last, with the burst of its own rarity and rays that keep turning.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = Shared:WaitForChild("Models")
local CannonMachines = require(Models:WaitForChild("CannonMachines"))
local DropMachines = require(Models:WaitForChild("DropMachines"))
local Economy = require(Shared:WaitForChild("Economy"))
local Effects = require(Shared:WaitForChild("Effects"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Controls = require(script.Parent.Controls)
local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BookModels = require(script.Parent.BookModels)
local CardKit = require(script.Parent.CardKit)
local ClawPath = require(script.Parent.ClawPath)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local UpgradeResult = {}

-- the machines drawn from their blocks, by id
local MODELS: { [string]: any } = { drop = DropMachines, cannon = CannonMachines }

local LAND = 0.45 -- seconds until the new machine lands
local RAINBOW = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine" }

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

-- every place on one screen: a computer's window is 1120 by 620, a phone's 804 by 350
type Sizes = { w: number, h: number, head: number, title: number, headline: number, words: number, row: number, before: number, after: number,
	left: number, right: number, block: number, tag: number, stats: number, stat: number, statHead: number, statW: number, gap: number,
	value: number, button: number, buttonW: number, foot: number }
local FULL: Sizes = { w = 1120, h = 620, head = 84, title = 34, headline = 92, words = 62, row = 268, before = 156, after = 200,
	left = 300, right = 804, block = 12, tag = 20, stats = 400, stat = 108, statHead = 40, statW = 336, gap = 16,
	value = 40, button = 72, buttonW = 460, foot = 18 }
local SMALL: Sizes = { w = 804, h = 350, head = 48, title = 24, headline = 50, words = 32, row = 139, before = 86, after = 110,
	left = 216, right = 578, block = 7, tag = 12, stats = 214, stat = 72, statHead = 25, statW = 252, gap = 10,
	value = 27, button = 46, buttonW = 300, foot = 8 }

-- a coin number is written short once it would crowd its card
local function coined(n: number): string
	return if n < 100000 then Ui.number(n) else Ui.short(n)
end

-- a fat arrow cut from blocks, pointing right: a light edge and an ink one round rows of the new color,
-- and a shine that runs along it
local function arrow(parent: Instance, block: number, color: Color3, at: UDim2): (Frame, { Frame })
	local long, rows = 10, 10
	local made = Ui.clear({ Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(long * block, rows * block),
		ZIndex = 6, Parent = parent })
	-- each row's first and last block: a shaft four rows high into a head ten rows high
	local spans = {}
	for row = 1, rows do
		local from = if row >= 4 and row <= 7 then 0 else 5
		spans[row] = { from, 5 + math.min(row, rows + 1 - row) }
	end
	local edge = math.max(3, block // 2)
	for z, look in { { C.ink, edge * 2 }, { C.text, edge } } do
		for row, span in spans do
			local out = look[2] :: number
			Ui.box({ Name = "Edge", Position = UDim2.fromOffset(span[1] * block - out, (row - 1) * block - out),
				Size = UDim2.fromOffset((span[2] - span[1]) * block + out * 2, block + out * 2), BackgroundColor3 = look[1] :: Color3, ZIndex = z, Parent = made }, 0)
		end
	end
	for row, span in spans do
		local t = (row - 1) / (rows - 1)
		local tint = if t < 0.5 then color:Lerp(C.text, 0.6 - t * 1.2) else color:Lerp(C.ink, (t - 0.5) * 0.45)
		Ui.box({ Name = "Row", Position = UDim2.fromOffset(span[1] * block, (row - 1) * block), Size = UDim2.fromOffset((span[2] - span[1]) * block, block),
			BackgroundColor3 = tint, ZIndex = 3, Parent = made }, 0)
	end
	local lights = {}
	for i = 1, long do
		local high = if i <= 5 then 4 else (long + 1 - i) * 2
		lights[i] = Ui.box({ Name = "Light", Position = UDim2.new(0, (i - 1) * block, 0.5, -high * block / 2), Size = UDim2.fromOffset(block, high * block),
			BackgroundColor3 = C.text, BackgroundTransparency = 1, ZIndex = 4, Parent = made }, 0)
	end
	return made, lights
end

-- one machine: its picture on a starburst in its rarity's color, and its rarity and stage on a label under it
local function machineCard(window: Frame, name: string, id: string, tier: number, stage: number, x: number, y: number, side: number,
	size: Sizes): (Frame, CardKit.Art)
	local color = colorOf(Rarity.Order[tier])
	local holder = Ui.clear({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(side, side),
		ZIndex = 4, Parent = window })
	local art = CardKit.art(holder, 0, 0, side, side)
	art.paint(CardKit.faces(color))
	art.well.Size = UDim2.fromScale(1, 1)
	Ui.rim(art.root, color)
	Theme.glow(art.root, color, 30, 0.3)
	-- the claw has a picture of each rarity; the other machines are drawn from their own blocks
	local made = MODELS[id]
	local picture: GuiObject
	if made then
		picture = BookModels.picture(art.well, BookModels.machine(made.id(Rarity.Order[tier], stage)), 1, math.floor(side * 0.96))
	else
		local key = `{id}_{string.lower(Rarity.Order[tier])}`
		picture = Icons.new(if Icons.ready(key) then key else "machine", math.floor(side * 0.92), art.well)
	end
	picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 5
	local line = Ui.clear({ Name = "Label", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 2),
		Size = UDim2.fromOffset(side + 120, size.tag * 2), ZIndex = 8, Parent = holder })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = line })
	local spec = Tag.rarity(Rarity.Order[tier])
	spec.value = ClawPath.roman[stage]
	Tag.new(line, spec, size.tag)
	return holder, art
end

type Stat = { name: string, color: Color3, unit: string?, was: number, now: number, say: (number) -> string }

-- one number the upgrade changed: its name on a colored head, the old value small and quiet, the new one big
local function statCard(window: Frame, stat: Stat, x: number, size: Sizes): (Frame, TextLabel)
	local card = Ui.box({ Name = "Stat", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, size.stats),
		Size = UDim2.fromOffset(size.statW, size.stat), BackgroundColor3 = CardKit.body(stat.color), ZIndex = 4, Parent = window }, 9)
	Ui.rim(card, stat.color)
	local head = Ui.box({ Name = "Head", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, size.statHead - 4), BackgroundColor3 = C.text,
		Parent = card }, 5)
	Theme.gradient(head, { stat.color:Lerp(C.ink, 0.12), stat.color:Lerp(C.ink, 0.45) })
	local name = Ui.text({ Name = "Name", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = math.floor(size.statHead * 0.68),
		TextWrapped = false, Text = stat.name, ZIndex = 2, Parent = head })
	Theme.outline(name, nil, 0.13)

	local was, now = stat.say(stat.was), stat.say(stat.now)
	local pictures = if stat.unit then 2.6 else 0
	local big = math.min(size.value, math.floor((size.statW - 52) / ((#was * 0.75 + #now) * 0.46 + pictures)))
	local line = Ui.clear({ Name = "Values", Position = UDim2.fromOffset(0, size.statHead), Size = UDim2.new(1, 0, 1, -size.statHead - 3), Parent = card })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10), Parent = line })
	local function value(key: string, said: string, letters: number, tint: Color3, order: number): TextLabel
		local slot = Ui.clear({ Name = key, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = line })
		local _, _, label = Amount.new(slot, { unit = stat.unit or "", text = said, size = letters, icon = letters, color = tint, outline = 0.12,
			props = { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X } })
		return label
	end
	value("Was", was, math.floor(big * 0.75), C.soft, 1)
	local point = Ui.clear({ Name = "Point", Size = UDim2.fromOffset(12, 18), LayoutOrder = 2, Parent = line })
	for i = 1, 3 do
		local tall = 24 - i * 6
		Ui.box({ Position = UDim2.new(0, (i - 1) * 4, 0.5, -tall / 2), Size = UDim2.fromOffset(4, tall), BackgroundColor3 = stat.color, Parent = point }, 0)
	end
	local after = value("Now", now, big, C.text, 3)
	Theme.gradient(after, { stat.color:Lerp(C.text, 0.8), stat.color:Lerp(C.text, 0.25) })
	return card, after
end

-- `machine` is "claw", "drop" or "cannon"; `change` is "fromTier fromStage toTier"
function UpgradeResult.panel(parent: Instance, compact: boolean, actions: Panels.Actions, machine: string?, change: string?): Panels.Panel
	local id = machine or "claw"
	local fromTier, fromStage, toTier = string.match(change or "", "(%d+) (%d+) (%d+)")
	local a, s, b = tonumber(fromTier) or 1, tonumber(fromStage) or 1, tonumber(toTier) or 2
	local kind = ClawPath.Machines[id]
	local rarity = Rarity.Order[b]
	local color = colorOf(rarity)
	local size = if compact then SMALL else FULL
	local middle = size.w / 2

	local window = Ui.window({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, Panels.kit.dip(compact)),
		Size = UDim2.fromOffset(size.w, size.h), Active = true, ZIndex = 10, Parent = parent }, color, if compact then 20 else 30)

	-- the header of the new cards: a band in the new rarity's color with the machine's name in the middle
	local band = CardKit.band(window, size.head)
	band.paint(color)
	local beside = if compact then 160 else 250 -- clear of the coins at its left, and even on both sides
	band.label.Position = UDim2.fromOffset(beside, 4)
	band.label.Size = UDim2.new(1, -beside * 2, 0, size.head - 8)
	band.label.TextXAlignment = Enum.TextXAlignment.Center
	band.label.Text = `{if id == "claw" then "CLAW MACHINE" else kind.title} UPGRADED!`
	local limit = band.label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = size.title + 8
	end
	local close = if compact then 38 else 58
	local corner = if compact then 34 else 50 -- how far the cabinet's corner pieces reach in
	local x = Ui.button({ parent = window, face = "red", text = "X", size = UDim2.fromOffset(close, close), anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -corner, 0, size.head // 2), textSize = if compact then 22 else 32 }, actions.close)
	x.root.ZIndex = 9
	Controls.badge(x, "back", { press = actions.close, corner = "bottomLeft", scale = 0.85 })

	local purse = Ui.clear({ Name = "Coins", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, corner, 0, size.head // 2),
		Size = UDim2.fromOffset(beside, if compact then 30 else 50), ZIndex = 9, Parent = window })
	local _, coins = Ui.coins(purse, if compact then 17 else 28)

	-- what it gives, the biggest words on the screen
	local headline = Ui.text({ Name = "Rarity", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(middle, size.head + size.headline / 2),
		Size = UDim2.fromOffset(size.w - 80, size.words + 12), FontFace = Theme.Fonts.name, TextSize = size.words, TextWrapped = false,
		Text = `{string.upper(rarity)} TOYS!`, ZIndex = 7, Parent = window })
	if rarity == "Divine" then
		local points = {}
		for i, name in RAINBOW do
			points[i] = ColorSequenceKeypoint.new((i - 1) / (#RAINBOW - 1), colorOf(name):Lerp(C.text, 0.25))
		end
		Ui.make("UIGradient", { Color = ColorSequence.new(points), Parent = headline })
	else
		Theme.gradient(headline, { color:Lerp(C.text, 0.8), color:Lerp(C.text, 0.45), color:Lerp(C.text, 0.25) }) -- Epic and Rare alone are too dark here
	end
	Theme.outline(headline, nil, 0.1)

	-- rays turning behind the new machine
	local rays: ImageLabel? = nil
	if Art.ready("burst") then
		local reach = math.floor(size.after * 1.6)
		rays = Art.new("burst", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(size.right, size.row),
			Size = UDim2.fromOffset(reach, reach), ImageColor3 = color, ImageTransparency = 0.55, ZIndex = 1, Parent = window })
	end

	local before, _ = machineCard(window, "Before", id, a, s, size.left, size.row, size.before, size)
	local after, art = machineCard(window, "After", id, b, 1, size.right, size.row, size.after, size)
	local way, columns = arrow(window, size.block, color, UDim2.fromOffset((size.left + size.before / 2 + size.right - size.after / 2) / 2, size.row))

	local sticker = Ui.box({ Name = "New", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Rotation = 12,
		Size = UDim2.fromOffset(if compact then 52 else 92, if compact then 22 else 36), BackgroundColor3 = C.text, ZIndex = 9, Parent = after }, 6)
	Theme.gradient(sticker, { Theme.Faces.yellow[2], Theme.Faces.yellow[1] })
	Ui.border(sticker, if compact then 2 else 3)
	local word = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 17 else 29, Text = "NEW!",
		ZIndex = 10, Parent = sticker })
	Theme.outline(word, nil, 0.13)

	local go = Ui.button({ parent = window, face = "lime", text = "CONTINUE", anchor = Vector2.new(0.5, 1),
		size = UDim2.fromOffset(size.buttonW, size.button), position = UDim2.new(0.5, 0, 1, -size.foot), textSize = if compact then 28 else 46 }, actions.close)
	go.root.Name, go.root.ZIndex = "Continue", 9
	Controls.badge(go, "action", { press = actions.close })
	Ui.select(go.root)

	-- keeps moving for as long as it is up
	local shine = Shine.group(window)
	local motes = Ui.clear({ Name = "Motes", Position = UDim2.fromOffset(24, size.head + 6), Size = UDim2.new(1, -48, 1, -size.head - 24), ZIndex = 2, Parent = window })
	shine.motes(motes, { count = 10 + b * 2, color = color, size = if compact then 6 else 9 })
	shine.sparkles(after, { count = 4, color = color:Lerp(C.text, 0.4), size = if compact then 16 else 28 })
	shine.sparkles(headline, { count = 3, color = C.gold, size = if compact then 14 else 24 })
	shine.glint(go.body, { every = 2.4, delay = LAND + 0.6 })
	if Shine.on() then
		local born, place = os.clock(), way.Position
		shine.run(function(now)
			local t = now - born
			art.spin(t)
			if rays then
				rays.Rotation = t * 12 % 360
			end
			way.Position = place + UDim2.fromOffset(math.floor(math.sin(t * 5) * size.block * 0.6 + 0.5), 0)
			local lit = math.floor(t * 18) % (#columns + 8) + 1
			for i, column in columns do
				column.BackgroundTransparency = if i == lit then 0.35 elseif i == lit - 1 then 0.65 else 1
			end
		end)
	end

	-- the arrival: the old one, the arrow, then the new one with its burst
	Anim.enter(before, { offset = Vector2.new(-60, 0), from = 0.8, seconds = 0.25 })
	Anim.enter(way, { offset = Vector2.new(-40, 0), from = 0.4, delay = 0.15, seconds = 0.25 })
	Anim.stamp(after, 2.2, -8, LAND - 0.15)
	Anim.stamp(headline, 1.6, 0, LAND)
	Anim.stamp(sticker, 3, 30, LAND + 0.2)
	local scale = if compact then 0.56 else 1
	task.delay(LAND, function()
		if not window.Parent then
			return
		end
		Fx.play("reveal_land")
		local at = UDim2.fromOffset(size.right, size.row)
		Particles.screen(Effects.reveal(rarity), window, at, { color = color, scale = scale, amount = if compact then 0.7 else 1, z = 3 })
		Particles.screen("tierup", window, at, { color = color, accent = C.gold, scale = scale * 0.9, z = 3 })
		Particles.screen("confetti", window, UDim2.fromOffset(middle, size.head + size.headline / 2), { color = color, accent = C.gold, scale = scale, z = 8 })
	end)

	local drawn = false
	local function stats(state: any)
		local list: { Stat } = {
			{ name = "TOY VALUE", color = C.gold, unit = "coins", was = ClawPath.worth(a, s), now = ClawPath.worth(b, 1), say = coined },
		}
		local was, now = ClawPath.atLeast(state, a, s, b), ClawPath.atLeast(state, b, 1, b)
		-- both sides read the same way: percents, or counts when either is rarer than 1 in 100
		local rare = math.min(was, now) < 0.01
		table.insert(list, { name = `{string.upper(rarity)}{if b < #Rarity.Order then "+" else ""} CHANCE`, color = color:Lerp(C.text, 0.15), was = was, now = now,
			say = if rare then Pool.oneIn else Pool.said })
		if id == "claw" then
			table.insert(list, { name = "PLAY COST", color = C.orange, unit = "coins", was = Pool.price(Economy, a, s), now = Pool.price(Economy, b, 1), say = coined })
		end
		local first = middle - (#list - 1) * (size.statW + size.gap) / 2
		for i, stat in list do
			local card, label = statCard(window, stat, first + (i - 1) * (size.statW + size.gap), size)
			local delay = LAND + 0.1 + i * 0.12
			Anim.enter(card, { offset = Vector2.new(0, 40), from = 0.6, delay = delay, seconds = 0.25 })
			if stat.unit then
				-- the new number rolls up from the old one as its card lands
				Anim.set(label, stat.was, stat.say)
				task.delay(delay + 0.1, function()
					if label.Parent then
						Anim.count(label, stat.now, stat.say, 0.6)
						Fx.play("news_coins")
						Particles.screen("coins", window, UDim2.fromOffset(first + (i - 1) * (size.statW + size.gap), size.stats + size.stat / 2),
							{ scale = scale * 0.7, amount = 0.6, z = 8 })
					end
				end)
			end
		end
	end

	return { name = "upgraded", root = window, draw = function(state: any)
		Ui.setCoins(coins, state.coins)
		if not drawn then
			drawn = true
			stats(state)
		end
	end }
end

return UpgradeResult
