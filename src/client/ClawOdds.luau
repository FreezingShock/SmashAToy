-- The chances on the claw's screen while a toy is picked: the panel of the player's dice at the right, a plate over
-- every toy with how likely the claw ends there, and what three or more stars can do, along the bottom.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local CardKit = require(script.Parent.CardKit)
local Icons = require(script.Parent.Icons)
local RarityDress = require(script.Parent.RarityDress)
local StatRow = require(script.Parent.StatRow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawOdds = {}

ClawOdds.Width = { desktop = 288, phone = 164 }

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

-- two figures, however small it is
local function said(percent: number): string
	local places = if percent >= 1 then 1 else math.clamp(1 - math.floor(math.log10(math.max(percent, 1e-12))), 1, 9)
	return string.format(`%.{places}f`, percent) .. "%"
end

type Entry = { icon: string, name: string, percent: number, color: Color3, about: string? }

-- one die as a bar: how much of it is bad, nothing, good and rare
local function share(
	parent: Instance,
	x: number,
	y: number,
	width: number,
	height: number,
	parts: { { percent: number, color: Color3 } }
)
	local bar = Ui.box(
		{
			Name = "Share",
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = C.well,
			ZIndex = 2,
			Parent = parent,
		},
		0
	)
	Ui.border(bar, 2)
	local at = 0
	for i, part in parts do
		local wide = if i == #parts then 1 - at else part.percent / 100
		local piece = Ui.box(
			{
				Name = "Part",
				Position = UDim2.fromScale(at, 0),
				Size = UDim2.fromScale(wide, 1),
				BackgroundColor3 = part.color,
				ZIndex = 2,
				Parent = bar,
			},
			0
		)
		Ui.box(
			{
				Size = UDim2.new(1, 0, 0.3, 0),
				BackgroundColor3 = C.text,
				BackgroundTransparency = 0.6,
				ZIndex = 2,
				Parent = piece,
			},
			0
		)
		Ui.box(
			{
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, 2, 1, 0),
				BackgroundColor3 = C.ink,
				ZIndex = 2,
				Parent = piece,
			},
			0
		)
		at += wide
	end
end

-- What the player's dice can show. `lines` are Odds.cards, for one die; `rolls` are Odds.rolls, the rare ones for
-- the whole play; `dice` is the set. A phone sums the rare ones up.
function ClawOdds.dice(
	parent: Instance,
	compact: boolean,
	position: UDim2,
	lines: { any },
	rolls: { any },
	dice: any
): Frame
	local kind = DiceKinds.get(dice.worn)
	local color = rgb(kind.color)
	local faces: { Entry }, rare: { Entry } = {}, {}
	local sums = { bad = 0, plain = 0, good = 0, rare = 0 }
	for _, line in lines do
		local roll = DiceKinds.roll(line.id) :: DiceKinds.Roll
		sums[roll.group] += line.percent
		if roll.group == "plain" or roll.group == "good" then
			table.insert(
				faces,
				{
					icon = roll.icon,
					name = roll.name,
					percent = line.percent,
					about = roll.line,
					color = if roll.group == "plain" then C.soft else rgb(roll.ink),
				}
			)
		end
	end
	table.insert(
		faces,
		1,
		{
			icon = "drift_left",
			name = "Bad roll",
			percent = sums.bad,
			color = C.red,
			about = "The claw slips one toy over, or the toy is chipped",
		}
	)
	if compact then
		table.insert(faces, { icon = "luck", name = "Rare roll", percent = sums.rare, color = C.gold })
	else
		for _, line in rolls do
			local roll = DiceKinds.roll(line.id) :: DiceKinds.Roll
			-- those that only pay say how much
			local pays = if string.find(roll.short, "%d") then " " .. roll.short else ""
			table.insert(
				rare,
				{
					icon = roll.icon,
					name = roll.name .. pays,
					percent = line.percent,
					about = roll.line,
					color = if roll.id == "divine" then RarityDress.ink(7) else rgb(roll.ink),
				}
			)
		end
	end

	local wide = if compact then ClawOdds.Width.phone else ClawOdds.Width.desktop
	local band, bar, row, gap, pad = 38, 14, 24, 2, 9
	if compact then
		band, bar, row, gap, pad = 24, 9, 19, 1, 6
	end
	local strip = if #rare > 0 then 24 else 0
	local height = band + pad + bar + pad + (#faces + #rare) * (row + gap) + strip + pad
	local root = Ui.clear({
		Name = "Dice",
		AnchorPoint = Vector2.new(1, 0),
		Position = position,
		Size = UDim2.fromOffset(wide, height),
		Parent = parent,
	})
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, color)
	Ui.make(
		"UIGradient",
		{ Rotation = 90, Color = ColorSequence.new(color:Lerp(C.ink, 0.66), C.window), Parent = face }
	)
	local head = CardKit.band(face, band)
	head.paint(color)
	head.label.Text = string.upper(`{dice.count} {kind.name} dice`)
	local limit = head.label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = if compact then 14 else 23
	end

	-- a StatRow over ZIndex 1 hides its own frame, so what holds them is raised instead
	local holder = Ui.clear({ Name = "Rows", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
	local y = band + pad
	share(
		root,
		pad,
		y,
		wide - pad * 2,
		bar,
		{
			{ percent = sums.bad, color = C.red },
			{ percent = sums.plain, color = Theme.Faces.grey[2] },
			{ percent = sums.good, color = C.green },
			{ percent = sums.rare, color = C.gold },
		}
	)
	y += bar + pad
	local function list(entries: { Entry })
		for _, entry in entries do
			local line = StatRow.new(
				holder,
				{
					height = row,
					width = wide - pad * 2,
					color = entry.color,
					props = { Position = UDim2.fromOffset(pad, y), Size = UDim2.fromOffset(wide - pad * 2, row) },
				}
			)
			line.write({ icon = entry.icon, name = entry.name, value = said(entry.percent), color = entry.color })
			if entry.about then
				Tooltip.attach(line.root, function()
					return {
						title = entry.name,
						icon = entry.icon,
						color = entry.color,
						text = entry.about,
						count = said(entry.percent),
					}
				end, { side = "left" })
			end
			y += row + gap
		end
	end
	list(faces)
	if #rare > 0 then
		local title = Ui.text({
			Name = "RareTitle",
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, strip - 1),
			FontFace = Theme.Fonts.button,
			TextSize = 17,
			TextWrapped = false,
			TextColor3 = C.gold,
			Text = "RARE ROLLS, PER PLAY",
			ZIndex = 2,
			Parent = root,
		})
		Theme.outline(title, nil, 0.14)
		y += strip
		list(rare)
	end
	return root
end

-- A first play's dice: one picture of what they can bring and one short line. Nothing to read a number off.
function ClawOdds.bonus(parent: Instance, compact: boolean, position: UDim2, dice: any): Frame
	local color = rgb(DiceKinds.get(dice.worn).color)
	local wide, band, tile, pad = 288, 46, 78, 12
	if compact then
		wide, band, tile, pad = 190, 30, 50, 8
	end
	local note = if compact then 24 else 34
	local root = Ui.clear({
		Name = "Dice",
		AnchorPoint = Vector2.new(1, 0),
		Position = position,
		Size = UDim2.fromOffset(wide, band + pad + tile + 6 + note + pad),
		Parent = parent,
	})
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, C.gold)
	Ui.make(
		"UIGradient",
		{ Rotation = 90, Color = ColorSequence.new(color:Lerp(C.ink, 0.55), C.window), Parent = face }
	)
	local head = CardKit.band(face, band)
	head.paint(color)
	head.label.Text = "BONUS DICE"
	local limit = head.label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = if compact then 18 else 28
	end
	local gap = (wide - tile * 3) / 4
	for i, icon in { "gold_up", "star", "luck" } do
		local box = Ui.box(
			{
				Name = "Bonus",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(gap * i + tile * (i - 0.5), band + pad + tile / 2),
				Size = UDim2.fromOffset(tile, tile),
				BackgroundColor3 = C.well,
				ZIndex = 2,
				Parent = root,
			},
			8
		)
		Ui.border(box, 3, C.gold)
		local picture = Icons.new(icon, tile - 14, box)
		picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 3
		Anim.sway(box, 7, 0.9 + i * 0.2)
	end
	local words = Ui.text({
		Name = "Line",
		Position = UDim2.fromOffset(0, band + pad + tile + 6),
		Size = UDim2.new(1, 0, 0, note),
		FontFace = Theme.Fonts.button,
		TextSize = if compact then 18 else 27,
		TextWrapped = false,
		TextColor3 = C.gold,
		Text = "MORE COINS!",
		ZIndex = 2,
		Parent = root,
	})
	Theme.outline(words, nil, 0.14)
	return root
end

-- plates over the toys ---------------------------------------------------------------------------------------

export type Spot = {
	at: Vector2,
	chance: number,
	picked: boolean,
	rarity: number,
	worth: number,
	trait: string?,
	size: string?,
}

type Plate = { root: Frame, key: string }
type Measure = { wide: number, high: number, well: number, chance: number, price: number, block: number, coin: number }

-- a far toy's plate is smaller, so the eye goes to where the claw can really end
local PLATES: { [string]: Measure } = {
	big = { wide = 128, high = 50, well = 42, chance = 24, price = 17, block = 3, coin = 18 },
	near = { wide = 82, high = 36, well = 29, chance = 17, price = 13, block = 2, coin = 13 },
	far = { wide = 72, high = 32, well = 25, chance = 14, price = 12, block = 2, coin = 12 },
	bigPhone = { wide = 76, high = 30, well = 25, chance = 14, price = 11, block = 2, coin = 11 },
	nearPhone = { wide = 45, high = 17, well = 15, chance = 11, price = 0, block = 1, coin = 0 },
	farPhone = { wide = 42, high = 15, well = 13, chance = 10, price = 0, block = 1, coin = 0 },
}

local function percentOf(chance: number): string
	local percent = chance * 100
	return if percent >= 9.95
		then `{math.floor(percent + 0.5)}%`
		elseif percent >= 0.05 then `{math.floor(percent * 10 + 0.5) / 10}%`
		else "<0.1%"
end

-- One plate: the toy's trait, size or rarity in a well of its rarity's color, its chance over its price, a frame
-- in that color and a stepped pointer down to the toy. A phone's have no room for the price but on the picked one.
local function drawPlate(root: Frame, compact: boolean, spot: Spot)
	local far = spot.chance < 0.01
	local M = PLATES[(if spot.picked then "big" elseif far then "far" else "near") .. (if compact then "Phone" else "")]
	local own = RarityDress.color(spot.rarity)
	local color = if far and not spot.picked then own:Lerp(C.ink, 0.35) else own
	local block, inner = M.block, M.block * 2
	root.Size = UDim2.fromOffset(M.wide, M.high + block * 3)
	local body = Ui.clear({
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	})

	-- the pointer first, under the frame
	for i = 0, 2 do
		for _, layer in { { 9 - i * 2, C.ink, 0 }, { 5 - i * 2, color, -1 } } :: { any } do
			if layer[1] > 0 then
				Ui.box(
					{
						Name = "Pointer",
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(
							0.5,
							0,
							0,
							M.high - block + (i + layer[3]) * block + (if i == 0 then 0 else block)
						),
						Size = UDim2.fromOffset(layer[1] * block, block * 2),
						BackgroundColor3 = layer[2],
						ZIndex = if layer[3] == 0 then 1 else 2,
						Parent = body,
					},
					0
				)
			end
		end
	end
	local face = StatRow.frame({ Name = "Face", Size = UDim2.new(1, 0, 0, M.high) }, color, block)
	local raised = Ui.clear({ Name = "Raised", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = body })
	face.Parent = raised
	local over = Ui.clear({ Name = "Over", Size = UDim2.new(1, 0, 0, M.high), ZIndex = 4, Parent = body })
	local well = Ui.box(
		{
			Name = "Well",
			Position = UDim2.fromOffset(inner, inner),
			Size = UDim2.new(0, M.well - inner, 1, -inner * 2),
			BackgroundColor3 = C.text,
			Parent = over,
		},
		0
	)
	Theme.gradient(well, { color:Lerp(C.text, 0.15), color:Lerp(C.ink, 0.5) })
	local picture = if spot.trait
		then "trait_" .. spot.trait
		elseif spot.size then "size_" .. spot.size
		else "shard_" .. string.lower(Rarity.All[spot.rarity])
	-- a trait's leans out of its well: it is what makes the toy special
	local special = spot.trait ~= nil or spot.size ~= nil
	local icon = Icons.new(picture, math.floor(M.high * (if special then 1.02 else 0.76)), over)
	icon.AnchorPoint, icon.Position, icon.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.new(0, M.well / 2 + (if special then -1 else 1), 0.5, 0), 2

	local priced = M.price > 0
	local x = M.well + 2
	local function words(name: string, y: number, tall: number): Frame
		return Ui.clear({
			Name = name,
			Position = UDim2.new(0, x, y, 0),
			Size = UDim2.new(1, -x - inner, tall, 0),
			Parent = over,
		})
	end
	local top = words("Top", if priced then 0.08 else 0, if priced then 0.5 else 1)
	local chance = Ui.text({
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		FontFace = Theme.Fonts.button,
		TextWrapped = false,
		TextSize = M.chance,
		TextColor3 = if spot.picked then C.green elseif far then C.muted else C.text,
		Text = if spot.picked then `KEEP {percentOf(spot.chance)}` else percentOf(spot.chance),
		Parent = top,
	})
	Theme.outline(chance, nil, 0.14)
	if priced then
		StatRow.flow(
			over,
			{ Name = "Price", Position = UDim2.new(0, x, 0.52, 0), Size = UDim2.new(1, -x - inner, 0.4, 0) },
			M.price,
			Theme.Fonts.button,
			Enum.HorizontalAlignment.Center,
			0.14
		)(`\{coin} {Ui.short(spot.worth)}`, if far and not spot.picked then C.cream:Lerp(C.ink, 0.25) else C.gold)
	end
	return body
end

-- returns what draws them; a plate is only made again when what it says changed
function ClawOdds.plates(parent: Instance, compact: boolean): (spots: { Spot }, scale: number) -> ()
	local plates: { Plate } = {}
	return function(spots, scale)
		for i, spot in spots do
			local plate = plates[i]
			if not plate then
				plate = {
					key = "",
					root = Ui.clear({ Name = "Chance" .. i, AnchorPoint = Vector2.new(0.5, 1), Parent = parent }),
				}
				plates[i] = plate
			end
			-- the nearer rows and the picked toy lie over what is behind them
			plate.root.Position = UDim2.fromOffset(spot.at.X / scale, spot.at.Y / scale + (if compact then 2 else 5))
			plate.root.ZIndex = if spot.picked then 1000 else math.clamp(math.floor(spot.at.Y / scale / 20), 1, 900)
			local key =
				`{percentOf(spot.chance)}{spot.picked}{spot.rarity}{spot.trait or ""}{spot.size or ""}{spot.worth}`
			if key ~= plate.key then
				local was = plate.key
				plate.key = key
				plate.root:ClearAllChildren()
				local body = drawPlate(plate.root, compact, spot)
				if was ~= "" and spot.picked then
					Anim.show(body, { from = 0.75, rise = 0, seconds = 0.2 })
				end
			end
		end
	end
end

-- the bottom ---------------------------------------------------------------------------------------------------

-- A title standing on a panel's top edge, for the bottom row's panels.
function ClawOdds.tab(panel: Frame, text: string, icon: string, color: Color3, compact: boolean)
	local tall = if compact then 17 else 27
	local holder = Ui.clear({
		Name = "Tab",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 0, 0, tall),
		ZIndex = 6,
		Parent = panel,
	})
	Ui.make(
		"UIListLayout",
		{
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Parent = holder,
		}
	)
	Tag.new(
		holder,
		{ tag = "boost", text = text, icon = icon, color = color:Lerp(C.ink, 0.2) },
		if compact then 9 else 14,
		tall
	)
end

-- What the stars on the dice can do, each on its own tile: how many it takes, what it does and its chance.
-- One that needs more dice than the player has says so.
function ClawOdds.stars(parent: Instance, compact: boolean, specials: { trait: number, twin: number, scramble: number })
	local color = Theme.Faces.violet[1]
	local wide, high, pad, gap, block = 204, 46, 10, 6, 2
	if compact then
		wide, high, pad, gap, block = 132, 27, 6, 4, 1
	end
	-- a phone's stands in the middle between the toy's card and GRAB
	local root = Ui.clear({
		Name = "Stars",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, if compact then 34 else 0, 1, if compact then -5 else -12),
		Size = UDim2.fromOffset(wide * 3 + gap * 2 + pad * 2, high + pad * 2 + (if compact then 3 else 5)),
		ZIndex = 4,
		Parent = parent,
	})
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, color)
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.ink, 0.6), C.window), Parent = face })
	ClawOdds.tab(root, "Where this grab can end: the % over each toy", "odds", color, compact)
	local holder = Ui.clear({ Name = "Tiles", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
	for i, one in
		{
			{ "Twin grab", specials.twin, "double", C.blue, 3, "Three stars can grab a second toy too" },
			{ "Trait for all", specials.trait, "shiny", C.pink, 3, "Three stars can give every toy a trait" },
			{ "Scramble", specials.scramble, "drift_none", C.orange, 4, "Four stars mix up all the toys" },
		} :: { any }
	do
		local open = one[2] > 0
		local hue: Color3 = if open then one[4] else Theme.Faces.grey[2]
		local percent = math.floor(one[2] * 1000 + 0.5) / 10
		local text = if not open then `{one[5]} DICE` elseif percent == 0 then "<0.1%" else `{percent}%`
		local tile = StatRow.frame(
			{
				Name = "Tile",
				Position = UDim2.new(0, pad + (i - 1) * (wide + gap), 1, -pad - high),
				Size = UDim2.fromOffset(wide, high),
				Parent = holder,
			},
			hue,
			block
		)
		local edge = block * 2
		local over = Ui.clear({ Name = "Over", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = tile })
		local well = Ui.box(
			{
				Name = "Well",
				Position = UDim2.fromOffset(edge, edge),
				Size = UDim2.new(0, high - edge * 2, 1, -edge * 2),
				BackgroundColor3 = C.text,
				Parent = over,
			},
			0
		)
		Theme.gradient(well, { hue:Lerp(C.ink, 0.15), hue:Lerp(C.ink, 0.6) })
		local icon = Icons.new(if open then one[3] else "lock", math.floor(high * 0.74), well)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		local x = high + (if compact then 2 else 4)
		local name = Ui.text({
			Name = "Name",
			Position = UDim2.new(0, x, 0.1, 0),
			Size = UDim2.new(1, -x, 0.44, 0),
			FontFace = Theme.Fonts.button,
			TextSize = if compact then 11 else 18,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if open then C.text else C.muted,
			Text = string.upper(one[1]),
			Parent = over,
		})
		Theme.outline(name, nil, 0.14)
		-- the stars it takes
		local star = if compact then 9 else 15
		for k = 1, one[5] do
			local mark = Icons.new("star", star, over)
			mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.new(0, x + (k - 1) * (star + 1), 0.72, 0)
		end
		local value = Ui.text({
			Name = "Value",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -edge - 4, 0, 0),
			Size = UDim2.new(0.5, 0, 1, 0),
			FontFace = Theme.Fonts.button,
			TextSize = if open then (if compact then 14 else 23) else (if compact then 10 else 16),
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = if open then hue:Lerp(C.text, 0.4) else C.muted,
			Text = text,
			Parent = over,
		})
		Theme.outline(value, nil, 0.14)
		Tooltip.attach(tile, function()
			return { title = one[1], icon = one[3], color = hue, text = one[6], count = text }
		end, { side = "top" })
	end
end

return ClawOdds
