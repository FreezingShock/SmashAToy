-- The one window of a toy machine: the claw, Toy Drop or the Toy Cannon (each is a Kind: ClawMenu,
-- DropMenu, CannonMenu). Every toy the machine can put out, rarest first with its "1 in N", then the
-- traits, sizes and everything else that is rolled, each a part of its own. Beside the list: what the
-- next upgrade does to the odds, and PLAY. A pressed toy opens in that place, and the list stays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Breaking = require(Shared:WaitForChild("Breaking"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Toys = Shared:WaitForChild("Toys")

local Anim = require(script.Parent.Anim)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookView = require(script.Parent.BookView)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local OddsWindow = {}

-- what PLAY does now
export type Offer = {
	text: string,
	face: string,
	icon: string,
	ready: boolean, -- false shakes on a press
	press: () -> (),
	count: { icon: string, words: string, coming: string, tip: () -> any }?, -- how many plays wait
}

-- one block of chances under a heading, for a part that is not cards
export type Block = { title: string?, color: Color3?, note: string?, lines: { Odds.Line }?, rows: { { string } }? }

export type Luck = { trait: number, size: number, rarity: boolean }

export type Kind = {
	name: string, -- of the window
	machine: string, -- on the header: "CLAW"
	rim: Color3,
	icon: string,
	dry: string, -- its count of wins towards a Lucky Play, in state.dry
	level: (state: any) -> (number, number), -- tier, stage
	after: (state: any) -> { tier: number, stage: number, cost: number }?, -- the next upgrade
	luck: (state: any) -> Luck,
	intro: string, -- under the TOYS heading
	offer: (state: any, actions: Panels.Actions) -> Offer,
	roll: ((luck: Luck) -> { Odds.Line })?, -- the trait cards' chances, when they are not the usual roll
	-- the parts after the toys, traits and sizes, which the window puts there itself
	traits: (state: any, luck: Luck) -> { Block }?, -- what a trait roll is, under the trait cards
	cards: ((state: any) -> ({ { id: string, name: string, icon: string, line: Odds.Line } }, { Block }))?,
	parts: (state: any, luck: Luck) -> { { id: string, title: string, color: Color3, icon: string, blocks: { Block } } },
}

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function colorOf(rarity: string): Color3
	local info = Rarity.Info[rarity]
	return if info then rgb(info.trim) else C.edge
end

-- the lines of a roll that are a thing, without its "none"
local function things(lines: { Odds.Line }): { Odds.Line }
	local out = {}
	for _, line in lines do
		if line.id then
			table.insert(out, line)
		end
	end
	return out
end

-- every chance in the window is written one way: the percentage, which Roblox requires of a paid random
-- item, and "1 in N" beside it, which Nate asked for
function OddsWindow.said(percent: number): string
	if percent <= 0 then
		return "0%"
	end
	return `{Odds.text(percent)} · {OddsWindow.oneIn(percent)}`
end

-- nearly certain is not certain: 98% must not read "1 in 1"
function OddsWindow.oneIn(percent: number): string
	return if percent < 100 and percent > 100 / 1.05 then string.format("1 in %.2f", 100 / percent) else Pool.oneIn(percent / 100)
end

-- two digits, for comparing the next upgrade at a glance. Not for the list of what a play can give, which
-- Roblox wants unrounded to four places. A small chance never becomes 0%, and nothing short of certain 100%.
function OddsWindow.about(percent: number): string
	if percent <= 0 then
		return "0%"
	end
	local places = math.max(0, 1 - math.floor(math.log10(percent)))
	local text = string.format(`%.{places}f`, percent)
	if places > 0 then
		text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
	end
	if percent < 100 and tonumber(text) == 100 then
		text = "99.9"
	end
	return text .. "%"
end
local said = OddsWindow.said

-- the chance of nothing in a roll: every outcome has to be on show, adding up to 100%
function OddsWindow.without(lines: { Odds.Line }): string
	local left = 100
	for _, line in lines do
		left -= if line.id then line.percent else 0
	end
	return said(math.max(left, 0))
end

-- why the chances are better than usual
function OddsWindow.lucky(times: number): string
	return `Your luck is up: traits come {math.floor(times * 100 + 0.5) / 100} times as often on new toys. These are your chances right now.`
end

-- the words of a Lucky Play: how far off it is, and what makes one
local function luckyPlay(tier: number, dry: number): (string, string)
	local gives = if tier == 1 then "every rarity above Common comes twice as often"
		elseif tier == #Economy.ToyTiers then "no toy is below Mythic, and Divine is twice as likely"
		else "no toy is below your machine's rarity"
	local left = Economy.Pool.pity - dry
	return if Pool.golden(Economy, dry) then "Lucky Play ready: better toys!"
			else `Lucky Play after {left} more {if left == 1 then "win" else "wins"} with nothing rarer`,
		`{Economy.Pool.pity} wins in a row with nothing rarer than your machine, and the next play is lucky: {gives}. Its chances:`
end

-- blocks of chances ---------------------------------------------------------------------------------

local function measure(compact: boolean)
	return if compact
		then { head = 20, note = 11, noteLine = 13, chip = 24, wide = 190, space = 5, name = 11, row = 24, text = 11 }
		else { head = 28, note = 14, noteLine = 17, chip = 34, wide = 240, space = 7, name = 15, row = 34, text = 15 }
end

-- how tall a sentence is when it wraps in `width`
local function wrapped(text: string, size: number, width: number, line: number): number
	return math.max(1, math.ceil(#text * size * 0.55 / math.max(1, width))) * line
end

local function blocksHeight(blocks: { Block }, compact: boolean, width: number): number
	local M = measure(compact)
	local across = math.max(1, math.floor((width + M.space) / (M.wide + M.space)))
	local y = 0
	for _, block in blocks do
		y += if block.title then M.head else 0
		y += if block.note then wrapped(block.note, M.note, width, M.noteLine) + M.space else 0
		if block.lines then
			y += math.ceil(#block.lines / across) * (M.chip + M.space)
		end
		if block.rows then
			y += #block.rows * (M.row + M.space)
		end
	end
	return math.max(0, y - M.space)
end

local function blocksDraw(blocks: { Block }, compact: boolean, parent: Frame, width: number)
	local M = measure(compact)
	local across = math.max(1, math.floor((width + M.space) / (M.wide + M.space)))
	local each = math.floor((width - (across - 1) * M.space) / across)
	local y = 0
	for _, block in blocks do
		local color = block.color or C.edge
		if block.title then
			local title = Ui.text({ Name = "BlockTitle", Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(width - 4, M.head), FontFace = Theme.Fonts.heading,
				TextSize = if compact then 13 else 19, TextScaled = true, TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.65), TextXAlignment = Enum.TextXAlignment.Left,
				Text = block.title, ZIndex = 4, Parent = parent })
			Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 13 else 19, MinTextSize = 8, Parent = title })
			Theme.shadow(title, C.ink, 0, 2, -1)
			y += M.head
		end
		if block.note then
			local high = wrapped(block.note, M.note, width, M.noteLine)
			Ui.text({ Name = "Note", Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(width - 4, high), FontFace = Theme.Fonts.body,
				TextSize = M.note, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
				Text = block.note, ZIndex = 4, Parent = parent })
			y += high + M.space
		end
		for i, line in block.lines or {} do
			local own = if line.color then rgb(line.color) else color
			local chip = Ui.box({ Name = "Chip", Position = UDim2.fromOffset((i - 1) % across * (each + M.space), y + (i - 1) // across * (M.chip + M.space)),
				Size = UDim2.fromOffset(each, M.chip), BackgroundColor3 = own:Lerp(C.ink, 0.76), ZIndex = 3, Parent = parent }, if compact then 5 else 8)
			Ui.border(chip, 2, own)
			local name = Ui.text({ Position = UDim2.fromOffset(7, 0), Size = UDim2.new(0.44, -7, 1, 0), FontFace = Theme.Fonts.button, TextSize = M.name,
				TextScaled = true, TextWrapped = false, TextColor3 = own:Lerp(C.text, 0.55), TextXAlignment = Enum.TextXAlignment.Left, Text = line.name,
				ZIndex = 4, Parent = chip })
			Ui.make("UITextSizeConstraint", { MaxTextSize = M.name, MinTextSize = 8, Parent = name })
			local value = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -7, 0, 0), Size = UDim2.new(0.56, -4, 1, 0), FontFace = Theme.Fonts.value,
				TextSize = M.name, TextScaled = true, TextWrapped = false, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right,
				Text = said(line.percent), ZIndex = 4, Parent = chip })
			Ui.make("UITextSizeConstraint", { MaxTextSize = M.name, MinTextSize = 8, Parent = value })
		end
		if block.lines then
			y += math.ceil(#block.lines / across) * (M.chip + M.space)
		end
		for _, row in block.rows or {} do
			Icons.new(row[1], M.row, parent).Position = UDim2.fromOffset(2, y)
			Ui.text({ Position = UDim2.fromOffset(M.row + 10, y), Size = UDim2.fromOffset(width - M.row - 12, M.row), FontFace = Theme.Fonts.body,
				TextSize = M.text, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = row[2], ZIndex = 4, Parent = parent })
			y += M.row + M.space
		end
	end
end

-- a part's blocks as the body of a section; `mark` says when they changed
local function body(compact: boolean, make: () -> { Block }): BookPage.Body
	return {
		height = function(width: number)
			return blocksHeight(make(), compact, width)
		end,
		draw = function(parent: Frame, width: number)
			blocksDraw(make(), compact, parent, width)
		end,
		mark = function()
			local words = {}
			for _, block in make() do
				table.insert(words, (block.title or "") .. (block.note or ""))
				for _, line in block.lines or {} do
					table.insert(words, said(line.percent))
				end
			end
			return table.concat(words, "|")
		end,
	}
end

-- the window ----------------------------------------------------------------------------------------

function OddsWindow.panel(kind: Kind, parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, kind.rim, "ODDS", if compact then 112 else 190)
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local wide, pad, top = if compact then 804 else 1120, if compact then 14 else 24, if compact then 62 else 96
	local tall = (if compact then 350 else 620) - top - (if compact then 12 else 24)
	local gap = if compact then 8 else 14
	local right = if compact then 176 else 272
	local left = wide - pad * 2 - right - gap
	local block = if compact then 2 else 3
	local at = UDim2.fromOffset(pad + left + gap, top)

	local pills = Ui.clear({ Name = "Pills", Size = UDim2.fromScale(1, 1), Parent = header })
	local side = Ui.clear({ Name = "Side", Position = at, Size = UDim2.fromOffset(right, tall), Parent = window })
	local card = Ui.clear({ Name = "Next", Size = UDim2.fromScale(1, 1), Parent = side })
	local foot = Ui.clear({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), Parent = side })

	local state: any = nil
	local page: BookPage.Page? = nil
	local view: BookView.View? = nil
	local shown: string? = nil -- the toy open beside the list
	local order: { string } = {} -- every toy, as the list has them
	local entries: { [string]: any } = {}
	local changed = Panels.changes()
	local play: Ui.Button? = nil
	local offer: Offer

	-- a few words and a picture on a pixel plate of the header
	local function pill(x: number, width: number, icon: string, words: string, color: Color3)
		local high = if compact then 32 else 46
		local plate = BookParts.panel({ Name = "Pill", Position = UDim2.fromOffset(x, if compact then 6 else 7), Size = UDim2.fromOffset(width, high), Parent = pills },
			color, color:Lerp(C.ink, 0.72), if compact then 4 else 6, block)
		local size = high - 10
		Icons.new(icon, size, plate.root).Position = UDim2.fromOffset(6, 4)
		local label = Ui.text({ Position = UDim2.fromOffset(size + 12, 0), Size = UDim2.new(1, -size - 18, 1, -4), FontFace = Theme.Fonts.button,
			TextSize = if compact then 13 else 19, TextScaled = true, TextWrapped = false, Text = words, TextColor3 = color:Lerp(C.text, 0.7), ZIndex = 4, Parent = plate.root })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 13 else 19, MinTextSize = 8, Parent = label })
		Theme.outline(label, nil, 0.12)
	end

	local function drawPills(tier: number, stage: number)
		kit.clear(pills)
		local rarity = state.tiers[tier].rarity
		local dry = (state.dry and state.dry[kind.dry]) or 0
		local golden = if Pool.golden(Economy, dry) then "LUCKY PLAY!" else `LUCKY PLAY IN {Economy.Pool.pity - dry}`
		local bonus = `+{math.round(state.toyBonus * 1000) / 10}%`
		-- they end well short of the coins, whose box grows to the left with the amount
		local x = if compact then { 112, 286, 412 } else { 196, 446, 630 }
		pill(x[1], if compact then 166 else 240, kind.icon, `{string.upper(rarity)} {kind.machine} {string.rep("I", stage)}`, colorOf(rarity))
		pill(x[2], if compact then 118 else 174, "star", golden, C.gold)
		pill(x[3], if compact then 74 else 100, "up", bonus, C.green)
	end

	-- the next upgrade and what it does to each rarity's chance
	local function drawNext(tier: number, stage: number, potion: boolean, high: number)
		kit.clear(card)
		local following = kind.after(state)
		local color = if following then colorOf(Economy.ToyTiers[following.tier].rarity) else C.gold
		local plate = BookParts.panel({ Name = "Plate", Size = UDim2.fromOffset(right, high), Parent = card }, color, color:Lerp(C.ink, 0.82), 0, block)
		plate.root:FindFirstChild("Lip").Visible = false
		local edge = block * 2 + (if compact then 2 else 4)
		local title = Ui.text({ Name = "NextTitle", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 0, if compact then 17 else 30), FontFace = Theme.Fonts.heading,
			TextSize = if compact then 14 else 25, TextScaled = true, TextColor3 = color:Lerp(C.text, 0.65), TextWrapped = false,
			Text = if following then `NEXT: {string.upper(Economy.ToyTiers[following.tier].rarity)} {string.rep("I", following.stage)}` else "TOP MACHINE", ZIndex = 4, Parent = plate.root })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 14 else 25, MinTextSize = 9, Parent = title })
		Theme.shadow(title, C.ink, 0, 3, 2)
		if not following then
			Ui.text({ Position = UDim2.fromOffset(edge, edge + 40), Size = UDim2.new(1, -edge * 2, 0, 60), FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 16,
				TextColor3 = C.cream, Text = "There is nothing left to upgrade here.", ZIndex = 4, Parent = plate.root })
			return
		end
		local costY = edge + (if compact then 19 else 34)
		local price = BookParts.panel({ Name = "Price", Position = UDim2.fromOffset(edge, costY), Size = UDim2.new(1, -edge * 2, 0, if compact then 26 else 42), Parent = plate.root },
			C.gold, C.gold:Lerp(C.ink, 0.75), if compact then 4 else 6, block)
		price.root.ZIndex = 3
		Icons.new("coin", if compact then 16 else 28, price.root).Position = UDim2.fromOffset(8, if compact then 3 else 4)
		local words = Ui.text({ Position = UDim2.fromOffset(if compact then 28 else 42, 0), Size = UDim2.new(1, -(if compact then 34 else 50), 1, -4), TextWrapped = false,
			TextColor3 = C.gold, Text = Ui.number(following.cost), ZIndex = 4, Parent = price.root })
		Ui.value(words, if compact then 15 else 26)
		local y = costY + (if compact then 30 else 52)
		local now = Pool.odds(Economy, tier, stage, { luck = potion })
		local after = Pool.odds(Economy, following.tier, following.stage, { luck = potion })
		local differ = {}
		for i = #Rarity.Order, 1, -1 do
			if (now[i] > 0 or after[i] > 0) and said(now[i]) ~= said(after[i]) then
				table.insert(differ, i)
			end
		end
		-- a row stays big enough to read: more rows than fit scroll
		local least = if compact then 42 else 44
		local row = math.clamp(math.floor((high - y - edge) / math.max(1, #differ)), least, if compact then 42 else 70)
		local holder, inset = plate.root :: GuiObject, edge
		if row * #differ > high - y - edge then
			holder = kit.scroller({ Name = "Changes", Position = UDim2.fromOffset(edge - 8, y - 8), Size = UDim2.fromOffset(right - edge * 2 + 18, high - y - edge + 16),
				AutomaticCanvasSize = Enum.AutomaticSize.None, CanvasSize = UDim2.fromOffset(0, row * #differ + 16), ScrollBarThickness = 3,
				ZIndex = 3, Parent = plate.root })
			inset, y = 0, 0
		end
		local broad = right - edge * 2
		for _, i in differ do
			local own = colorOf(Rarity.Order[i])
			local line = BookParts.panel({ Name = "Change_" .. Rarity.Order[i], Position = UDim2.fromOffset(inset, y), Size = UDim2.fromOffset(broad, row - 4), Parent = holder },
				own, own:Lerp(C.ink, 0.68), if compact or row < 56 then 0 else 5, block)
			line.root:FindFirstChild("Lip").Visible = not compact and row >= 56
			line.root.ZIndex = 3
			local art = math.min(row - 10, if compact then 24 else 34)
			Icons.new(`shard_{string.lower(Rarity.Order[i])}`, art, line.root).Position = UDim2.fromOffset(5, math.floor((row - 4 - art) / 2))
			local x = art + 10
			local two = row >= (if compact then 34 else 56)
			if two then
				local name = Ui.text({ Position = UDim2.fromOffset(x, if compact then 1 else 4), Size = UDim2.new(1, -x - 8, 0, if compact then 15 else 20), FontFace = Theme.Fonts.button, TextSize = if compact then 13 else 17,
					TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = own:Lerp(C.text, 0.6), Text = string.upper(Rarity.Order[i]), ZIndex = 4, Parent = line.root })
				Theme.outline(name, nil, 0.1)
			end
			local value = Ui.text({ Position = UDim2.fromOffset(x, if not two then 0 elseif compact then 16 else 24),
				Size = UDim2.new(1, -x - 8, 0, if not two then row - 6 elseif compact then row - 21 else row - 36), TextWrapped = false,
				TextScaled = true, TextXAlignment = if two then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
				TextColor3 = if after[i] > now[i] then C.green else C.soft, Text = `{OddsWindow.about(now[i])} > {OddsWindow.about(after[i])}`, ZIndex = 4, Parent = line.root })
			Ui.value(value, if compact then 17 else 22)
			Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(if compact then 17 else 22), MinTextSize = 7, Parent = value })
			Theme.outline(value, nil, 0.1)
			y += row
		end
	end

	local function drawFoot(high: number)
		kit.clear(foot)
		foot.Size = UDim2.new(1, 0, 0, high)
		local button = if compact then 54 else 86
		local count = offer.count
		if count then
			local many = Ui.card({ Name = "Plays", Size = UDim2.fromOffset(right, high - button - gap), BackgroundColor3 = C.card, Parent = foot }, kind.rim)
			local art = if compact then 26 else 44
			Icons.new(count.icon, art, many).Position = UDim2.fromOffset(6, 6)
			local words = Ui.text({ Position = UDim2.fromOffset(art + 10, if compact then 2 else 4), Size = UDim2.new(1, -art - 16, 0.5, 0), FontFace = Theme.Fonts.value,
				TextSize = if compact then 17 else 28, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = count.words, Parent = many })
			words.TextScaled = true
			Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 17 else 28, MinTextSize = 9, Parent = words })
			local coming = Ui.text({ Position = UDim2.new(0, art + 10, 0.56, 0), Size = UDim2.new(1, -art - 16, 0.4, 0), FontFace = Theme.Fonts.body,
				TextSize = if compact then 10 else 14, TextScaled = true, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, Text = count.coming, Parent = many })
			Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 10 else 14, MinTextSize = 7, Parent = coming })
			Tooltip.attach(many, count.tip, { tap = true })
		end
		play = Ui.button({ parent = foot, face = offer.face, text = offer.text, icon = offer.icon, size = UDim2.fromOffset(right, button), anchor = Vector2.new(0, 1),
			position = UDim2.fromScale(0, 1), textSize = if compact then 20 else 34 }, function()
			offer.press()
			if not offer.ready and play then
				Anim.shake(play.body)
			end
		end)
		play.root.Name = "Play"
	end

	-- a pressed toy, in the place of the next upgrade
	local function look(id: string?, again: boolean?)
		if not id then
			shown = nil
			if view then
				view.hide()
			end
			side.Visible = true
			if page then
				page.choose(nil)
			end
			return
		end
		local entry = entries[id]
		if not entry or not entry.toy then
			return
		end
		shown = id
		side.Visible = false
		local open = view or BookView.new(window, compact, at, Vector2.new(right, tall), {
			pin = true,
			step = function(way: number)
				local n = table.find(order, shown :: string) or 1
				look(order[(n - 1 + way) % #order + 1])
			end,
			back = function()
				look(nil)
			end,
		})
		view = open
		local rarity = Rarity.Order[entry.tier]
		local color = colorOf(rarity)
		local got = entry.toy.won > 0
		-- a phone's panel is small: the chance is a line of its own, over the two numbers that fit whole
		local stats = if compact then {
			{ label = "Pays", value = Ui.number(entry.pays), icon = "coin_bag", hue = "yellow" },
			{ label = "Won", value = Ui.number(entry.toy.won), icon = "trophy", hue = "orange" },
		} else {
			{ label = OddsWindow.oneIn(entry.each), value = Odds.text(entry.each), icon = "luck", hue = "lime" },
			{ label = "Parts pay", value = Ui.number(entry.pays), icon = "coin_bag", hue = "yellow" },
			{ label = "Sell bonus", value = `+{math.round(Economy.ToyBonus[rarity] * 1000) / 10}%`, icon = "up", hue = "cyan" },
			{ label = "Times won", value = Ui.number(entry.toy.won), icon = "trophy", hue = "orange" },
			{ label = "Toughness", value = Ui.number(Breaking.power(require(Toys:FindFirstChild(id)) :: any, entry.tier)), icon = "heart", hue = "red" },
			{ label = "Ticket drop", value = `{math.round(Economy.Tickets.chance[math.min(entry.tier, #Economy.Tickets.chance)] * 100)}%`, icon = "ticket", hue = "pink" },
		}
		open.show({ key = id, stage = { template = ToyPreview.template(id), front = -1, found = got, color = color, dark = BookPage.shadow(color) },
			title = entry.toy.name, color = color, found = got, tags = { Tag.rarity(rarity) },
			line = if compact then said(entry.each) else nil,
			button = { text = offer.text, face = offer.face, icon = offer.icon, press = function()
				offer.press()
			end },
			stats = stats })
		-- only a press brings the card into sight: a redraw must not take the list from the player
		if page and not again then
			page.choose(id)
		end
	end

	-- a rarity's numbers and toys: a machine's own seven, or one past Divine
	local function tierInfo(i: number): any
		return state.tiers[i] or (state.beyond and state.beyond[i - #state.tiers])
	end

	-- the list: built again only when the machine or the player's luck changes
	local function build(tier: number, stage: number, luck: Luck)
		if page then
			page.root:Destroy()
		end
		table.clear(entries)
		table.clear(order)
		local odds = Pool.odds(Economy, tier, stage, { luck = luck.rarity, rebirths = state.rebirths })
		local sections: { BookPage.Section } = {}
		for i = #Rarity.All, 1, -1 do
			local rarity = tierInfo(i)
			if rarity and (odds[i] or 0) > 0 then
				local items = {}
				for n, toy in rarity.toys do
					items[n] = { id = toy.id, name = toy.name }
					entries[toy.id] = { toy = toy, tier = i, each = odds[i] / #rarity.toys }
					table.insert(order, toy.id)
				end
				table.insert(sections, { id = rarity.rarity, title = rarity.rarity, color = colorOf(rarity.rarity), icon = `shard_{string.lower(rarity.rarity)}`, items = items })
			end
		end
		local never: { Odds.Line } = {}
		for i = #Rarity.All, 1, -1 do
			local info = tierInfo(i)
			if info and (odds[i] or 0) <= 0 then
				local rarity = info.rarity
				-- one past Divine says when it opens
				local name = if not info.rebirths then rarity elseif info.rebirths > 0 then `{rarity} (Divine claw, rebirth {info.rebirths})` else `{rarity} (Divine claw)`
				table.insert(never, { name = name, percent = 0, color = Rarity.Info[rarity].trim })
			end
		end
		if #never > 0 then
			table.insert(sections, { id = "never", plain = true, rail = false, title = "Not in this machine", color = C.edge, icon = "lock", items = {},
				body = body(compact, function()
					return { { lines = never } }
				end) })
		end
		sections[1].divider = "TOYS"
		sections[1].dividerNote = `{kind.intro} {Odds.Note}`

		local function part(divider: string?, id: string, title: string, color: Color3, icon: string,
			list: { { id: string, name: string, icon: string, line: Odds.Line, sort: string? } }, blocks: (() -> { Block })?, plain: boolean?)
			local items = {}
			for n, one in list do
				items[n] = { id = one.id, name = one.name, color = if one.line.color then rgb(one.line.color) else nil }
				entries[one.id] = { line = one.line, icon = one.icon, sort = one.sort, key = string.gsub(one.id, "^%a+_", "") }
			end
			table.insert(sections, { id = id, divider = divider, plain = plain, title = title, color = color, icon = icon, items = items,
				body = if blocks then body(compact, blocks) else nil })
		end
		local function rolled(sort: string, lines: { Odds.Line })
			local out = {}
			for _, line in things(lines) do
				table.insert(out, { id = `{sort}_{line.id}`, name = line.name, icon = `{sort}_{line.id}`, line = line, sort = sort })
			end
			return out
		end
		-- a roll's chances add up to 100%, so what it says for nothing is on show too
		local roll = kind.roll
		local function extra(): { Block }
			local now = kind.luck(state)
			local blocks: { Block } = { { title = `No trait: {OddsWindow.without(if roll then roll(now) else Odds.traits(now.trait))}` } }
			for _, one in kind.traits(state, now) or {} do
				table.insert(blocks, one)
			end
			return blocks
		end
		local traits = rolled("trait", if roll then roll(luck) else Odds.traits(luck.trait))
		part("TRAITS", "trait", "Traits", Color3.fromRGB(255, 92, 190), "star", traits, extra)
		part("SIZES", "size", "Sizes", Color3.fromRGB(63, 216, 200), "size_huge", rolled("size", Odds.sizes(luck.size)), function()
			return { { title = `Normal size: {OddsWindow.without(Odds.sizes(kind.luck(state).size))}` } }
		end)
		local cards = kind.cards
		if cards then
			local list = (cards(state))
			part(if kind.machine == "CLAW" then "DICE" else "CARDS", "cards", if kind.machine == "CLAW" then "Claw dice" else "Drop cards", Color3.fromRGB(88, 140, 255), "claw", list, function()
				local _, blocks = cards(state)
				return blocks
			end, true)
		end
		-- the rest are drawn whole, with no cards and no side button: the Lucky Play first
		local function whole(id: string, title: string, color: Color3, icon: string, make: () -> { Block }): BookPage.Section
			return { id = id, plain = true, rail = false, title = title, color = color, icon = icon, items = {}, body = body(compact, make) }
		end
		local lucky = whole("lucky", "Lucky Play", C.gold, "star", function()
			local machineTier, machineStage = kind.level(state)
			local dry = (state.dry and state.dry[kind.dry]) or 0
			local counter, words = luckyPlay(machineTier, dry)
			return { { title = counter, color = C.gold, note = words, lines = Odds.rarities(machineTier, machineStage, true, kind.luck(state).rarity, state.rebirths) } }
		end)
		lucky.divider = "MORE"
		table.insert(sections, lucky)
		for n, one in kind.parts(state, luck) do
			table.insert(sections, whole(one.id, one.title, one.color, one.icon, function()
				return kind.parts(state, kind.luck(state))[n].blocks
			end))
		end

		local made = BookPage.new(window, compact, UDim2.fromOffset(pad, top), Vector2.new(left, tall), {
			noun = "FOUND", sections = sections, columns = { 3, 3 }, lines = 3,
			art = function(holder: Instance, item: BookPage.Item)
				local entry = entries[item.id]
				if entry.toy then
					return ToyPreview.new(item.id, holder) :: GuiObject
				end
				local box = Ui.make("ImageLabel", { BackgroundTransparency = 1, Parent = holder })
				local icon = Icons.new(entry.icon, if compact then 56 else 90, box)
				icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 3
				return box
			end,
			tip = function(item: BookPage.Item)
				local entry = entries[item.id]
				local tip = if entry.sort then Tips.variant(entry.sort, entry.key) else nil
				-- the chance the player has now, not the one with no potion or card
				if tip and tip.rows then
					tip.rows[1].value = said(entry.line.percent)
				end
				return tip
			end,
			press = function(item: BookPage.Item)
				look(item.id)
			end,
		})
		page = made
	end

	-- what each card says now
	local function paint(tier: number, stage: number)
		local had: { [string]: boolean } = {}
		for _, finds in state.finds or {} do
			for key in finds do
				local trait, size = table.unpack(string.split(key, ":"))
				had["trait_" .. trait] = true
				had["size_" .. (size or "")] = true
			end
		end
		local pay = Pool.pay(Economy, tier, stage)
		local current = page :: BookPage.Page
		current.draw(function(item)
			local entry = entries[item.id]
			if entry.toy then
				local toy = tierInfo(entry.tier).toys
				for _, one in toy do
					if one.id == item.id then
						entry.toy = one
					end
				end
				entry.pays = math.floor(tierInfo(entry.tier).value * Economy.Worth * pay + 0.5)
				return { found = entry.toy.won > 0, lines = { { text = Odds.text(entry.each), color = C.cream },
					{ text = OddsWindow.oneIn(entry.each), color = C.soft }, { icon = "coins", text = Ui.number(entry.pays), color = C.gold } } }
			end
			local lines = { { text = Odds.text(entry.line.percent), color = C.cream }, { text = OddsWindow.oneIn(entry.line.percent), color = C.soft } }
			if not entry.sort then
				return { found = true, lines = lines }
			end
			table.insert(lines, { text = `x{entry.line.value} value`, color = C.gold })
			return { found = had[item.id] == true, lines = lines }
		end, function(section)
			local first = section.items[1]
			local entry = first and entries[first.id]
			return if entry and entry.toy then `{Odds.text(entry.each)} EACH` else nil
		end)
	end

	local function draw(new: any)
		if not new then
			return
		end
		state = new
		local tier, stage = kind.level(state)
		local luck = kind.luck(state)
		Ui.setCoins(coins, state.coins)
		offer = kind.offer(state, actions)

		local fresh = changed("list", tier, stage, luck.trait, luck.size, luck.rarity)
		if fresh then
			build(tier, stage, luck)
		end
		paint(tier, stage)

		local dry = (state.dry and state.dry[kind.dry]) or 0
		if changed("pills", tier, stage, dry, state.toyBonus) then
			drawPills(tier, stage)
		end
		local count = offer.count
		local button = if compact then 54 else 86
		local footTall = button + (if count then gap + (if compact then 46 else 76) else 0)
		local following = kind.after(state)
		if changed("next", tier, stage, luck.rarity, footTall, if following then following.cost else 0) then
			drawNext(tier, stage, luck.rarity, tall - footTall - gap)
		end
		local footed = changed("foot", offer.text, offer.face, offer.icon, if count then count.words .. count.coming else "")
		if footed then
			drawFoot(footTall)
		end
		if shown then
			if entries[shown] then
				look(shown, not fresh)
			else
				look(nil)
			end
		elseif fresh then
			look(nil)
		end
	end

	-- the header is full: news waits until the window closes, and only an answer to a press shows
	return { name = kind.name, root = window, draw = draw, quiet = true }
end

return OddsWindow
