-- The claw's picked toy, at the left of its screen: its rarity on the band, the toy itself, what it pays, how far
-- up the rarities it stands and how it ranks in this machine, its trait and size, then its numbers.
--
--   local card = ClawCard.new(parent, compact, position)
--   card.set(info)        -- every frame if need be: it is drawn again only for another toy
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local CardKit = require(script.Parent.CardKit)
local Icons = require(script.Parent.Icons)
local RarityDress = require(script.Parent.RarityDress)
local StatRow = require(script.Parent.StatRow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawCard = {}

export type Info = {
	key: string, -- another one is another toy
	id: string,
	name: string, -- with its trait and size
	title: string, -- without them
	rarity: string,
	trait: string?,
	size: string?,
	worth: number, -- the coins all of it sells for
	core: number, -- the part of them its Core is
	oneIn: string?,
	new: boolean,
	won: number, -- times the player has won it
	left: number?, -- plays until it leaves
	hits: { count: number, tool: string }?,
	place: number, -- 1 pays the most of the `of` toys in the machine
	of: number,
	highest: number, -- the rarest rarity this player can find, by its place in Rarity.All
}

-- `band` holds the rarity, `lead` the trait and size, `name` the toy's own name, each a centered line; `note` is the
-- framed line of how it ranks, with `air` over and under it
local WIDE = {
	width = 296,
	pad = 10,
	band = 48,
	title = 36,
	lead = 17,
	name = 30,
	art = 84,
	hint = 17,
	value = 38,
	coin = 34,
	step = 12,
	note = 28,
	noteText = 17,
	air = 10,
	tag = 13,
	tagTall = 28,
	row = 26,
	gap = 3,
	rung = 4,
}
local PHONE = {
	width = 206,
	pad = 7,
	band = 31,
	title = 23,
	lead = 12,
	name = 20,
	art = 52,
	hint = 11,
	value = 24,
	coin = 21,
	step = 8,
	note = 18,
	noteText = 12,
	air = 7,
	tag = 9,
	tagTall = 19,
	row = 18,
	gap = 2,
	rung = 3,
}

local function trim(name: string): Color3
	local value = Rarity.Info[name].trim
	return Color3.fromRGB(value[1], value[2], value[3])
end

-- the rarities as steps: lit up to the toy's own, which stands taller; the rest are dim. The last step is the
-- rarest this player can find: Divine, and one more for each rarity past it that their rebirths opened.
local function ladder(parent: Instance, L: any, y: number, tier: number, color: Color3, highest: number)
	local count = math.max(highest, tier)
	local wide = (L.width - L.pad * 2 - L.rung * (count - 1)) / count
	for i = 1, count do
		local name = Rarity.All[i]
		local lit, own = i <= tier, i == tier
		local tall = L.step + (if own then 4 else 0)
		local step = Ui.box(
			{
				Name = "Step",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(L.pad + (i - 1) * (wide + L.rung), y + L.step / 2),
				Size = UDim2.fromOffset(wide, tall),
				BackgroundColor3 = if not lit then trim(name):Lerp(C.ink, 0.72) elseif own then color else trim(name),
				ZIndex = 2,
				Parent = parent,
			},
			0
		)
		Ui.border(step, 2, if own then C.text else C.ink)
		if lit then
			Ui.box(
				{
					Name = "Shine",
					Size = UDim2.new(1, 0, 0, math.max(2, L.step // 4)),
					BackgroundColor3 = C.text,
					BackgroundTransparency = 0.5,
					ZIndex = 2,
					Parent = step,
				},
				0
			)
		end
	end
end

local function draw(root: Frame, L: any, compact: boolean, info: Info): ((number?) -> (), Frame)
	local tier = table.find(Rarity.All, info.rarity) or 1
	local color, ink = RarityDress.color(tier), RarityDress.ink(tier)
	local extras = {}
	for _, one in
		{
			{ Tag.trait(info.trait) or false, Traits.get(info.trait) or false },
			{ Tag.size(info.size) or false, Traits.size(info.size) or false },
		} :: { any }
	do
		if one[1] then
			one[1].value = `x{one[2].value}` -- what it does to the price; its odds are in the toy's own
			table.insert(extras, one[1])
		end
	end

	-- the rows first: the card is as tall as what it has to say
	local rows: { StatRow.Row } = {}
	if info.oneIn then
		table.insert(rows, { icon = "luck", name = "Odds", value = info.oneIn, color = ink })
	end
	table.insert(
		rows,
		{
			icon = "core",
			name = "Core value",
			value = if info.core >= 1e9 then Ui.short(info.core) else Ui.number(info.core),
			unit = "coin",
			color = C.cream,
		}
	)
	if info.hits then
		table.insert(
			rows,
			{
				icon = info.hits.tool,
				name = "To smash",
				value = `{Ui.number(info.hits.count)} {if info.hits.count == 1 then "hit" else "hits"}`,
				color = C.orange,
			}
		)
	end
	table.insert(
		rows,
		if info.new or info.won == 0
			then { icon = "book", name = "Collection", value = "NEW!", color = C.green }
			else { icon = "book", name = "Collection", value = `Won x{info.won}`, color = C.soft }
	)
	if info.left and not compact then
		table.insert(
			rows,
			{
				icon = "timer",
				name = "Leaves in",
				value = `{info.left} {if info.left == 1 then "play" else "plays"}`,
				color = C.red,
			}
		)
	end
	local lead = string.sub(info.name, 1, math.max(#info.name - #info.title - 1, 0)) -- "Huge Golden"
	local leadY = L.band + L.pad
	local nameY = leadY + (if lead ~= "" then L.lead + 2 else 0)
	local artY = nameY + L.name + L.pad
	local ladderY = artY + L.art + L.pad
	local noteY = ladderY + L.step + L.air
	local tagsY = noteY + L.note + L.air
	local rowsY = tagsY + (if #extras > 0 then L.tagTall + L.air else 0)
	local height = rowsY + (#rows + 1) * (L.row + L.gap) + L.pad
	root.Size = UDim2.fromOffset(L.width, height)

	local body = Ui.clear({ Name = "Body", Size = UDim2.fromScale(1, 1), Parent = root })
	local face =
		Ui.card({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = body }, color)
	Ui.make(
		"UIGradient",
		{ Rotation = 90, Color = ColorSequence.new(color:Lerp(C.ink, 0.62), C.window), Parent = face }
	)
	local band = CardKit.band(face, L.band)
	band.paint(color)
	-- the rarity in the middle of its band, between two of its shards
	local label = band.label
	label.Text, label.TextXAlignment = string.upper(info.rarity), Enum.TextXAlignment.Center
	label.AnchorPoint, label.Position, label.Size =
		Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 4), UDim2.new(1, -(L.band + L.pad) * 2, 0, L.band - 9)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = L.title
	end
	for side = 0, 1 do
		local shard = Icons.new(`shard_{string.lower(info.rarity)}`, L.band - 8, face)
		shard.AnchorPoint, shard.Position, shard.ZIndex =
			Vector2.new(side, 0.5), UDim2.new(side, if side == 0 then L.pad else -L.pad, 0, L.band / 2 - 1), 3
	end
	local scene = Ui.clear({ Name = "Behind", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = body })
	RarityDress.new(
		body,
		L.width,
		height,
		compact,
		{
			scene = {
				band = face,
				face = scene,
				top = L.band + 4,
				middle = Vector2.new(L.pad + L.art / 2, artY + L.art / 2),
			},
		}
	)(tier, color)
	local over = Ui.clear({ Name = "Over", Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = body }) -- above the dress

	-- the toy
	local art = CardKit.art(over, L.pad, artY, L.art, L.art)
	art.paint(CardKit.faces(color))
	art.well.Size = UDim2.fromScale(0.94, 0.94)
	local picture = ToyPreview.new(info.id, art.well, info.trait)
	picture.Size, picture.ZIndex = UDim2.fromScale(1, 1), 5

	-- its name, on lines of its own over the whole width
	local function centered(
		name: string,
		y: number,
		tall: number,
		size: number,
		color_: Color3,
		text: string
	): TextLabel
		local line = Ui.text({
			Name = name,
			Position = UDim2.fromOffset(L.pad, y),
			Size = UDim2.new(1, -L.pad * 2, 0, tall),
			TextScaled = true,
			TextWrapped = false,
			TextColor3 = color_,
			Text = text,
			Parent = over,
		})
		Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = line })
		Theme.outline(line, nil, 0.12)
		return line
	end
	if lead ~= "" then
		centered("Lead", leadY, L.lead, L.lead, C.gold, lead)
	end
	centered("ToyName", nameY, L.name, L.name, C.text, info.title)

	-- what it pays, beside its picture
	local x = L.pad * 2 + L.art
	local words = Ui.clear({
		Position = UDim2.fromOffset(x, artY),
		Size = UDim2.fromOffset(L.width - x - L.pad, L.art),
		Parent = over,
	})
	local hint = Ui.text({
		Position = UDim2.fromScale(0, 0.14),
		Size = UDim2.fromScale(1, 0.2),
		FontFace = Theme.Fonts.button,
		TextSize = L.hint,
		TextWrapped = false,
		TextColor3 = C.soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "SMASH VALUE",
		Parent = words,
	})
	Theme.outline(hint, nil, 0.14)
	local coin = Icons.new("coin", L.coin, words)
	coin.AnchorPoint, coin.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.62)
	local said = if info.worth >= 1e9 then Ui.short(info.worth) else Ui.number(info.worth) -- the whole of a billion is too small to read
	local room = L.width - x - L.pad - L.coin - 6
	local worth = Ui.text({
		Name = "Worth",
		Position = UDim2.new(0, L.coin + 6, 0.42, 0),
		Size = UDim2.new(1, -L.coin - 6, 0.4, 0),
		FontFace = Theme.Fonts.value,
		TextSize = math.min(L.value, math.floor(room / #said / 0.62)),
		TextWrapped = false,
		TextColor3 = C.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = said,
		Parent = words,
	})
	Theme.outline(worth, nil, 0.1)

	-- how good it is
	ladder(over, L, ladderY, tier, color, info.highest)
	local top = info.place == 1
	local function across(name: string, y: number, tall: number): Frame
		local line = Ui.clear({
			Name = name,
			Position = UDim2.fromOffset(L.pad, y),
			Size = UDim2.new(1, -L.pad * 2, 0, tall),
			Parent = over,
		})
		Ui.make(
			"UIListLayout",
			{
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
				Parent = line,
			}
		)
		return line
	end
	Tag.new(
		across("Place", noteY, L.note),
		{
			tag = "boost",
			icon = if top then "trophy" elseif info.place <= 3 then "star" else "claw",
			color = if top
				then Theme.Faces.yellow[3]
				elseif info.place <= 3 then C.green:Lerp(C.ink, 0.35)
				else Theme.Faces.violet[1]:Lerp(C.ink, 0.25),
			text = if top then "Pays the most here!" else `#{info.place} of {info.of} in this machine`,
		},
		L.noteText,
		L.note
	)
	if #extras > 0 then
		local line = across("Tags", tagsY, L.tagTall)
		for i, spec in extras do
			Tag.new(line, spec, if #extras > 1 then L.tag - 1 else L.tag, L.tagTall).LayoutOrder = i
		end
	end

	-- its numbers, the claw's own chance first
	local list = Ui.clear({
		Name = "Rows",
		Position = UDim2.fromOffset(L.pad, rowsY),
		Size = UDim2.new(1, -L.pad * 2, 1, -rowsY),
		Parent = over,
	})
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, L.gap), Parent = list })
	local function row(order: number): StatRow.Line
		return StatRow.new(
			list,
			{ height = L.row, width = L.width - L.pad * 2, color = color, props = { LayoutOrder = order } }
		)
	end
	local chance = row(1)
	for i, one in rows do
		row(i + 1).write(one)
	end
	return function(keep)
		local percent = if keep then keep * 100 else nil
		chance.write({
			icon = "claw",
			name = "Claw keeps it",
			value = if percent then `{math.floor(percent + 0.5)}%` else "...",
			color = if not percent or percent >= 40 then C.green elseif percent >= 20 then C.gold else C.red,
		})
	end,
		art.root
end

-- A first play's card: the rarity, the toy, its name and the one number that matters, all large.
local FIRST = { width = 296, pad = 12, band = 52, title = 38, art = 186, name = 34, value = 50, coin = 46 }
local FIRST_PHONE = { width = 200, pad = 8, band = 34, title = 25, art = 104, name = 23, value = 33, coin = 30 }

local function drawFirst(root: Frame, L: any, info: Info): ((number?) -> (), Frame)
	local tier = table.find(Rarity.All, info.rarity) or 1
	local color = RarityDress.color(tier)
	local artY = L.band + L.pad
	local nameY = artY + L.art + L.pad
	local valueY = nameY + L.name + 2
	local height = valueY + L.coin + L.pad
	root.Size = UDim2.fromOffset(L.width, height)
	local body = Ui.clear({ Name = "Body", Size = UDim2.fromScale(1, 1), Parent = root })
	local face =
		Ui.card({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = body }, color)
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.ink, 0.5), C.window), Parent = face })
	local band = CardKit.band(face, L.band)
	band.paint(color)
	local label = band.label
	label.Text, label.TextXAlignment = string.upper(info.rarity), Enum.TextXAlignment.Center
	label.AnchorPoint, label.Position, label.Size =
		Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 4), UDim2.new(1, -L.pad * 2, 0, L.band - 9)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = L.title
	end

	local art = CardKit.art(body, (L.width - L.art) / 2, artY, L.art, L.art)
	art.paint(CardKit.faces(color))
	art.well.Size = UDim2.fromScale(0.94, 0.94)
	local picture = ToyPreview.new(info.id, art.well, info.trait)
	picture.Size, picture.ZIndex = UDim2.fromScale(1, 1), 5

	local name = Ui.text({
		Name = "ToyName",
		Position = UDim2.fromOffset(L.pad, nameY),
		Size = UDim2.new(1, -L.pad * 2, 0, L.name),
		TextScaled = true,
		TextWrapped = false,
		Text = info.name,
		ZIndex = 7,
		Parent = body,
	})
	Ui.make("UITextSizeConstraint", { MaxTextSize = L.name, Parent = name })
	Theme.outline(name, nil, 0.12)

	-- the coin and what the toy pays, together in the middle
	local line = Ui.clear({
		Name = "Pays",
		Position = UDim2.fromOffset(0, valueY),
		Size = UDim2.new(1, 0, 0, L.coin),
		ZIndex = 7,
		Parent = body,
	})
	Ui.make(
		"UIListLayout",
		{
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
			Parent = line,
		}
	)
	local coin = Icons.new("coin", L.coin, line)
	coin.LayoutOrder, coin.ZIndex = 1, 7
	local said = if info.worth >= 1e9 then Ui.short(info.worth) else Ui.number(info.worth)
	local worth = Ui.text({
		Name = "Worth",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, L.coin),
		FontFace = Theme.Fonts.value,
		TextSize = L.value,
		TextWrapped = false,
		TextColor3 = C.gold,
		Text = said,
		ZIndex = 7,
		LayoutOrder = 2,
		Parent = line,
	})
	Theme.outline(worth, nil, 0.1)
	return function() end, art.root
end

export type Card = { root: Frame, set: (info: Info, keep: number?) -> () }

function ClawCard.new(parent: Instance, compact: boolean, position: UDim2, simple: boolean?): Card
	local L = if simple then (if compact then FIRST_PHONE else FIRST) elseif compact then PHONE else WIDE
	local root = Ui.clear({ Name = "Prize", Position = position, Size = UDim2.fromOffset(L.width, 0), Parent = parent })
	local shown = ""
	local chance: ((number?) -> ())? = nil
	local kept: number? = -1
	return {
		root = root,
		set = function(info, keep)
			if info.key ~= shown then
				local opening = shown == ""
				shown, kept = info.key, -1
				root:ClearAllChildren()
				local write, art
				if simple then
					write, art = drawFirst(root, L, info)
				else
					write, art = draw(root, L, compact, info)
				end
				chance = write
				if not opening then
					Anim.show(art, { from = 0.8, rise = 0, seconds = 0.2 })
				end
			end
			if keep ~= kept and chance then
				kept = keep
				chance(keep)
			end
		end,
	}
end

return ClawCard
