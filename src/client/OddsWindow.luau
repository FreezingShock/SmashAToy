-- The one window of a toy machine: the claw, Toy Drop or the Toy Cannon (each is a Kind: ClawMenu,
-- DropMenu, CannonMenu). Three pages behind the tabs at the top: RARITIES, every toy the machine can put out,
-- rarest first; TRAITS, with the sizes; DICE, every roll. Beside the page, whichever it is: what the next
-- upgrade does to the odds, and PLAY. A pressed toy opens in that place, and the list stays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Breaking = require(Shared:WaitForChild("Breaking"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Toys = Shared:WaitForChild("Toys")

local Anim = require(script.Parent.Anim)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookTraits = require(script.Parent.BookTraits)
local BookView = require(script.Parent.BookView)
local CardKit = require(script.Parent.CardKit)
local DiceOdds = require(script.Parent.DiceOdds)
local Icons = require(script.Parent.Icons)
local MachineShow = require(script.Parent.MachineShow)
local OddsShow = require(script.Parent.OddsShow)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local ToyPreview = require(script.Parent.ToyPreview)
local TooltipCard = require(script.Parent.TooltipCard)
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
	common: boolean?, -- it plays a Common I machine, not the one the window is about
	count: { have: number, icon: string, words: string, coming: string, tip: () -> any }?, -- how many plays wait
}

-- one block of chances under a heading, for a part that is not cards; `icon` names each line's picture, and `bar`
-- draws all of them as one strip, each as wide as its share. `tip` is what a rested pointer or a tap on a line says
export type Block = { bar: boolean?, tip: ((line: Odds.Line, chance: string) -> TooltipCard.Tip?)?,  icon: ((line: Odds.Line) -> string)?, title: string?, color: Color3?, note: string?, head: string?, face: string?, meter: (() -> (number, number))?, button: { text: string, press: () -> () }?, lines: { Odds.Line }?, rows: { { string } }? }

export type Luck = { trait: number, size: number, rarity: boolean }

export type Kind = {
	name: string, -- of the window
	machine: string, -- on the header: "CLAW"
	rim: Color3,
	icon: string,
	dry: string, -- its count of wins towards a Lucky Play, in state.dry
	level: (state: any) -> (number, number), -- tier, stage
	made: { Names: { [string]: string }, id: (rarity: string, stage: number) -> string }, -- its models
	path: string, -- the window with this machine's steps
	cost: (state: any) -> { value: string, icon: string }, -- what a play takes
	after: (state: any) -> { tier: number, stage: number, cost: number }?, -- the next upgrade
	luck: (state: any) -> Luck,
	intro: string, -- the machine's rules, near the end of RARITIES
	offer: (state: any, actions: Panels.Actions) -> Offer,
	roll: ((luck: Luck) -> { Odds.Line })?, -- the trait cards' chances, when they are not the usual roll
	traits: (state: any, luck: Luck) -> { Block }?, -- what a trait roll is, after the trait cards
	dice: (state: any) -> DiceOdds.Page,
	-- the last parts of RARITIES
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

local function percentOf(percent: number): string
	return if percent > 0 then Odds.text(percent) else "0%"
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

function OddsWindow.traitIcon(line: Odds.Line): string
	return `trait_{line.id}`
end
local function shardOf(rarity: string): string
	return `shard_{string.lower(rarity)}`
end
local function shardIcon(line: Odds.Line): string
	return shardOf(line.name)
end

local ORDER = { "rarities", "traits", "dice" }
local TABS = { { "rarities", "RARITIES", "cyan", "odds" }, { "traits", "TRAITS", "pink", "star" }, { "dice", "DICE", "violet", "luck" } }
local ABOUT: { [string]: string } = {
	rarities = "Which toys you can win here, and how often.",
	traits = "Extras a toy can have, like Golden or Huge. They make it worth more.",
	dice = "Dice roll on every play. They can help, hurt or make a toy much better.",
}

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
		`*{Economy.Pool.pity} wins* in a row with nothing rarer than your machine, and the next play is lucky: {gives}. Its chances:`
end

-- blocks of chances ---------------------------------------------------------------------------------

local function measure(compact: boolean)
	return if compact
		then { head = 22, pad = 6, chip = 28, pair = 34, space = 4, name = 15, value = 17, small = 15, row = 26, text = 12, percent = 112, oneIn = 92 }
		else { head = 32, pad = 10, chip = 42, pair = 50, space = 6, name = 22, value = 26, small = 20, row = 38, text = 16, percent = 170, oneIn = 132 }
end

-- Chances stand one under the other, so their numbers can be compared. A list longer than this goes in two columns.
local PHONE_ROWS = 3 -- on NEXT
local LADDER = 12
local function shape(block: Block, M: any): (number, number)
	local pair = #(block.lines or {}) > LADDER
	return if pair then 2 else 1, if pair then M.pair else M.chip
end

-- the one size every number of a list gets: the longest still fits
local function sizeFor(texts: { string }, most: number, room: number): number
	local longest = 1
	for _, text in texts do
		longest = math.max(longest, #text)
	end
	return math.min(most, math.floor(room / (longest * 0.37 * Theme.Value.size)))
end

-- a page's section, for the notes in it that bring no picture or color of their own
type Look = { icon: string, color: Color3 }

local function noteOf(block: Block, look: Look): OddsShow.Note
	return { text = block.note :: string, head = block.head or block.title, icon = block.face or look.icon, color = block.color or look.color, meter = block.meter, button = block.button }
end

local function blocksHeight(blocks: { Block }, compact: boolean, width: number, look: Look): number
	local M = measure(compact)
	local y = 0
	for _, block in blocks do
		local across, chip = shape(block, M)
		y += if block.bar then OddsShow.barHeight(compact) + M.space + 2 else 0
		y += if block.title and not block.note then M.head else 0
		y += if block.note then OddsShow.noteHeight(noteOf(block, look), compact, width) + M.space + 2 else 0
		if block.lines then
			y += math.ceil(#block.lines / across) * (chip + M.space)
		end
		if block.rows then
			y += #block.rows * (M.row + M.space)
		end
	end
	return math.max(0, y - M.space)
end

-- a trait in a list: what it does, with the chance the list gives
local function variantTip(line: Odds.Line, chance: string): TooltipCard.Tip?
	local tip = Tips.variant("trait", line.id :: string)
	if tip and tip.rows then
		tip.rows[1].value = chance
	end
	return tip
end

local function blocksDraw(blocks: { Block }, compact: boolean, parent: Frame, width: number, look: Look, live: { [Instance]: () -> () })
	local M = measure(compact)
	local y = 0
	for _, block in blocks do
		local across, tall = shape(block, M)
		local each = math.floor((width - (across - 1) * M.space) / across)
		local color = block.color or C.edge
		if block.title and not block.note then
			-- a short bar of its color, then the words
			Ui.box({ Position = UDim2.fromOffset(2, y + 4), Size = UDim2.fromOffset(if compact then 4 else 6, M.head - 10), BackgroundColor3 = color, ZIndex = 4, Parent = parent })
			local title = Ui.text({ Name = "BlockTitle", Position = UDim2.fromOffset(if compact then 12 else 16, y), Size = UDim2.fromOffset(width - 20, M.head - 2), FontFace = Theme.Fonts.button,
				TextSize = if compact then 16 else 24, TextScaled = true, TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left,
				Text = block.title, ZIndex = 4, Parent = parent })
			Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 16 else 24, MinTextSize = 8, Parent = title })
			Theme.outline(title, nil, 0.12)
			y += M.head
		end
		if block.note then
			local note = noteOf(block, look)
			local again = OddsShow.note(parent, y, width, compact, note)
			if again then
				live[parent] = again
			end
			y += OddsShow.noteHeight(note, compact, width) + M.space + 2
		end
		local lines = block.lines or {}
		local barAt, shares = 0, {} :: { OddsShow.Share }
		if block.bar then
			-- the whole 100% as one bar, drawn once its rows are there to light up with it
			barAt = y
			y += OddsShow.barHeight(compact) + M.space + 2
		end
		local percents, ones = {}, {}
		for i, line in lines do
			percents[i], ones[i] = percentOf(line.percent), if line.percent > 0 then OddsWindow.oneIn(line.percent) else (line :: any).when or "Never"
		end
		local two = across == 2
		local wide = if two then math.floor(M.percent * 0.64) else M.percent
		local value, small = sizeFor(percents, if two then M.value - 2 else M.value, wide), if two then M.small - 2 else sizeFor(ones, M.small, M.oneIn)
		for i, line in lines do
			-- one row: its picture on a lit tile, its name, "1 in N", and the percentage at the right. Of two
			-- columns, "1 in N" goes under the name, and a last one on its own takes the whole width
			local own = if line.color then rgb(line.color) else color
			local faces = CardKit.faces(own)
			local chip = Ui.box({ Name = "Chip", Position = UDim2.fromOffset((i - 1) % across * (each + M.space), y + (i - 1) // across * (tall + M.space)),
				Size = UDim2.fromOffset(if two and i == #lines and i % 2 == 1 then width else each, tall), BackgroundColor3 = CardKit.body(own), ZIndex = 3, Parent = parent })
			Ui.border(chip, 2, own)
			local tip = block.tip or (if line.value and line.id then variantTip else nil)
			if tip then
				chip.Selectable = true -- a gamepad reads them, and scrolls by them
				Tooltip.attach(chip, function()
					return tip(line, said(line.percent))
				end, { tap = true })
			end
			local left = if compact then 8 else 12
			local name = block.icon and block.icon(line)
			if block.bar and line.percent > 0 then
				table.insert(shares, { name = line.name, percent = line.percent, said = OddsWindow.about(line.percent), color = own, icon = name, row = chip, tip = function()
					return if tip then tip(line, said(line.percent)) else nil
				end })
			end
			if name then
				local tile = Ui.box({ Name = "Tile", Size = UDim2.new(0, tall, 1, 0), BackgroundColor3 = C.text, ZIndex = 3, Parent = chip })
				Theme.gradient(tile, { faces[1], faces[3] })
				local art = tall - (if compact then 4 else 6)
				local picture: GuiObject = Icons.card(name, art, chip) or Icons.new(name, art, chip)
				picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, tall / 2, 0.5, 0), 4
				left = tall + (if compact then 7 else 12)
			end
			local taken = left + wide + 14 + (if two then 0 else M.oneIn)
			local label = Ui.text({ Name = "ChipName", Position = UDim2.fromOffset(left, if two then 1 else 0), Size = UDim2.new(1, -taken, if two then 0.54 else 1, 0), FontFace = Theme.Fonts.button, TextSize = M.name,
				TextScaled = true, TextWrapped = false, TextColor3 = own:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(line.name) .. (if line.value and line.value ~= 1 then `  x{line.value}{if two then "" else " VALUE"}` else ""),
				ZIndex = 4, Parent = chip })
			Ui.make("UITextSizeConstraint", { MaxTextSize = if two then M.name - 2 else M.name, MinTextSize = 8, Parent = label })
			Theme.outline(label, nil, 0.12)
			local often = Ui.text({ Name = "ChipOneIn", AnchorPoint = Vector2.new(if two then 0 else 1, 0), Position = if two then UDim2.new(0, left, 0.54, 0) else UDim2.new(1, -wide - 10, 0, 0),
				Size = if two then UDim2.new(1, -taken, 0.42, 0) else UDim2.new(0, M.oneIn, 1, 0), TextWrapped = false,
				TextColor3 = C.soft, TextXAlignment = if two then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, Text = ones[i], ZIndex = 4, Parent = chip })
			Ui.value(often, small)
			local number = Ui.text({ Name = "ChipPercent", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if compact then -8 else -12, 0, 0), Size = UDim2.new(0, wide, 1, 0),
				TextWrapped = false, TextColor3 = if line.percent > 0 then C.cream else C.muted, TextXAlignment = Enum.TextXAlignment.Right, Text = percents[i], ZIndex = 4, Parent = chip })
			Ui.value(number, value)
			Theme.outline(number, nil, 0.1)
		end
		if #shares > 0 then
			table.sort(shares, function(a, b)
				return a.percent > b.percent
			end)
			OddsShow.bar(parent, barAt, width, compact, look.color, shares)
		end
		if #lines > 0 then
			y += math.ceil(#lines / across) * (tall + M.space)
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
local function body(compact: boolean, look: Look, live: { [Instance]: () -> () }, make: () -> { Block }): BookPage.Body
	return {
		height = function(width: number)
			return blocksHeight(make(), compact, width, look)
		end,
		draw = function(parent: Frame, width: number)
			blocksDraw(make(), compact, parent, width, look, live)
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

	-- every page lies in here, so one coming in from the side slides out from under the edge
	local deck = Ui.clear({ Name = "Deck", Position = UDim2.fromOffset(pad - 10, top - 10), Size = UDim2.fromOffset(left + 20, tall + 20), ClipsDescendants = true, Parent = window })
	local side = Ui.clear({ Name = "Side", Position = at, Size = UDim2.fromOffset(right, tall), Parent = window })
	local card = Ui.clear({ Name = "Next", Size = UDim2.fromScale(1, 1), Parent = side })
	local foot = Ui.clear({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), Parent = side })

	local state: any = nil
	local page: BookPage.Page? = nil -- the one on screen
	local pages: { [string]: BookPage.Page } = {} -- each is made the first time it is turned to
	local tab = "rarities"
	local view: BookView.View? = nil
	local shown: string? = nil -- the toy open beside the list
	local order: { string } = {} -- every toy, as the list has them
	local entries: { [string]: any } = {}
	local turn: (id: string) -> ()
	local tabs: { [string]: { button: Ui.Button, face: string } } = {}
	for i, entry in TABS do
		local width, between = if compact then 128 else 168, if compact then 6 else 9
		local button = Ui.button({ parent = header, face = entry[3], text = entry[2], glow = false, icon = entry[4], size = UDim2.fromOffset(width, if compact then 44 else 54),
			position = UDim2.fromOffset((if compact then 112 else 200) + (i - 1) * (width + between), if compact then 0 else 2), textSize = if compact then 17 else 25 }, function()
			turn(entry[1])
		end)
		button.root.Name = "Tab_" .. entry[1]
		Tooltip.attach(button.root, function()
			return { title = entry[2], icon = entry[4], face = entry[3], text = ABOUT[entry[1]] }
		end, { side = "bottom" })
		tabs[entry[1]] = { button = button, face = entry[3] }
	end
	local changed = Panels.changes()
	local play: Ui.Button? = nil
	local offer: Offer

	local upgrade: any = nil -- the button on NEXT
	-- the next upgrade and what it does to each rarity's chance
	local function drawNext(tier: number, stage: number, potion: boolean, high: number)
		kit.clear(card)
		local every: { TooltipCard.Row } = {} -- each rarity's chance now and after, for the hover card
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
		Tooltip.attach(plate.root, function()
			if not following then
				return { title = "Top machine", icon = kind.icon, color = color, text = `The best {string.lower(kind.machine)} there is. A rebirth starts over and opens rarer toys.` }
			end
			return { title = "Next upgrade", icon = kind.icon, color = color, text = if (state.coins or 0) >= following.cost then "Press UPGRADE to make this machine better. Each line shows your chance now, then after." else `You need {Ui.priceText(following.cost - (state.coins or 0))} more coins. Each line shows your chance now, then after.`, rows = every }
		end, { tap = true, side = "left" })
		if not following then
			-- what is still to come: the rarities a rebirth opens
			local art = if compact then 44 else 84
			local picture = Icons.new("trophy", art, plate.root)
			picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, edge + (if compact then 20 else 38)), 4
			local y = edge + art + (if compact then 24 else 46)
			local locked = {}
			for _, rarity in state.beyond or {} do
				if (rarity.rebirths or 0) > (state.rebirths or 0) then
					table.insert(locked, rarity)
				end
			end
			Ui.text({ Name = "TopNote", Position = UDim2.fromOffset(edge + 4, y), Size = UDim2.new(1, -edge * 2 - 8, 0, if compact then 32 else 44), FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 16,
				TextColor3 = C.cream, Text = if #locked > 0 then "The best there is! A rebirth opens rarer toys:" else "The best there is! It has every rarity.", ZIndex = 4, Parent = plate.root })
			y += if compact then 34 else 50
			local tall = if compact then 20 else 30
			for _, rarity in locked do
				if y + tall > high - edge then
					break
				end
				local own = colorOf(rarity.rarity)
				Icons.new(shardOf(rarity.rarity), tall - 4, plate.root).Position = UDim2.fromOffset(edge + 4, y + 2)
				for side, text in { rarity.rarity, `REBIRTH {rarity.rebirths}` } do
					local label = Ui.text({ Position = UDim2.fromOffset(edge + tall + 8, y), Size = UDim2.new(1, -edge * 2 - tall - 14, 0, tall), FontFace = Theme.Fonts.button, TextSize = if compact then 12 else 18, TextWrapped = false,
						TextXAlignment = if side == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, TextColor3 = if side == 1 then own:Lerp(C.text, 0.5) else C.soft, Text = string.upper(text), ZIndex = 4, Parent = plate.root })
					Theme.outline(label, nil, 0.12)
				end
				y += tall
			end
			return
		end
		local costY = edge + (if compact then 20 else 34)
		-- it opens the steps of this machine, where one buys: yellow once there are coins for it
		local can = (state.coins or 0) >= following.cost
		local price = Ui.button({ parent = plate.root, face = if can then "yellow" else "grey", icon = "coin", text = `UPGRADE {Ui.short(following.cost)}`, glow = false, textSize = if compact then 15 else 24,
			position = UDim2.fromOffset(edge, costY), size = UDim2.new(1, -edge * 2, 0, if compact then 28 else 44) }, function()
			actions.open(kind.path)
		end)
		price.root.Name, price.root.ZIndex = "Upgrade", 3
		upgrade = price
		local y = costY + (if compact then 31 else 48)
		-- what the "x2" at the end of each row counts
		local caption = Ui.text({ Name = "Caption", Position = UDim2.fromOffset(edge, y), Size = UDim2.new(1, -edge * 2, 0, if compact then 14 else 20), FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 16, TextWrapped = false,
			TextColor3 = C.soft, Text = "You win these more often:", ZIndex = 4, Parent = plate.root })
		caption.TextXAlignment = Enum.TextXAlignment.Center
		y += if compact then 15 else 22
		local now = Pool.odds(Economy, tier, stage, { luck = potion })
		local after = Pool.odds(Economy, following.tier, following.stage, { luck = potion })
		-- what gets likelier, each with how many times over; what gets rarer is one thin line each, under them
		local rises: { number }, falls: { number } = {}, {}
		for i = #Rarity.Order, 1, -1 do
			if (now[i] > 0 or after[i] > 0) and said(now[i]) ~= said(after[i]) then
				table.insert(if after[i] > now[i] then rises else falls, i)
			end
		end
		local gains: { TooltipCard.Row } = {}
		for _, list in { rises, falls } do
			for _, i in list do
				table.insert(gains, { icon = shardOf(Rarity.Order[i]), name = Rarity.Order[i], value = `{OddsWindow.about(now[i])} to {OddsWindow.about(after[i])}` })
			end
		end
		every = gains
		if compact and #rises > PHONE_ROWS then
			-- three rows in letters one can read: the one that grows least waits in the hover card
			local kept = table.clone(rises)
			table.sort(kept, function(a, b)
				local x, y = after[a] / math.max(now[a], 1e-12), after[b] / math.max(now[b], 1e-12)
				return if x == y then a > b else x > y
			end)
			for n = #rises, 1, -1 do
				if (table.find(kept, rises[n]) :: number) > PHONE_ROWS then
					table.remove(rises, n)
				end
			end
		end
		local thin = if compact then 22 else 28
		local least, most = if compact then 38 else 40, if compact then 46 else 64
		if #rises > 1 and (compact or #rises * (least + 6) + thin > high - y - edge) then
			falls = {} -- where it is tight, the room and the size of the letters go to what gets better
		end
		local pairs = #falls > 1 and (compact or #rises * least + #falls * thin > high - y - edge)
		local thins = if pairs then math.ceil(#falls / 2) else #falls
		local room = high - y - edge
		local row = math.clamp(math.floor((room - thins * thin) / math.max(1, #rises)), least, most)
		local all = row * #rises + thin * thins
		local holder, inset = plate.root :: GuiObject, edge
		local broad = right - edge * 2
		if all > room then
			holder = kit.scroller({ Name = "Changes", Position = UDim2.fromOffset(edge - 8, y - 8), Size = UDim2.fromOffset(right - edge * 2 + 14, room + 16),
				AutomaticCanvasSize = Enum.AutomaticSize.None, CanvasSize = UDim2.fromOffset(0, all + 16), ScrollBarThickness = if compact then 5 else 6, ScrollBarImageColor3 = color:Lerp(C.text, 0.4),
				ZIndex = 3, Parent = plate.root })
			inset, y = 0, 0
			broad -= if compact then 3 else 4
		end
		local function number(props: { [string]: any }, size: number, text: string, color: Color3): TextLabel
			props.TextWrapped, props.TextColor3, props.Text, props.ZIndex = false, color, text, 4
			local label = Ui.text(props)
			Ui.value(label, size)
			Theme.outline(label, nil, 0.1)
			return label
		end
		-- on a phone each row's numbers are as large as that row has room for
		local function fitting(which: { number }): number
			local texts = {}
			for _, i in which do
				table.insert(texts, OddsWindow.about(now[i]))
				table.insert(texts, OddsWindow.about(after[i]))
			end
			return sizeFor(texts, 18, math.floor((broad - (if compact then 41 else 61)) / 2) - 9)
		end
		local shownRows = table.clone(rises)
		table.move(falls, 1, #falls, #shownRows + 1, shownRows)
		local one = fitting(shownRows)
		-- "now", an arrow, "after": the arrow is in the same place on every row
		local function change(parent: Instance, i: number, x: number, top: number, tall: number, room: number, color: Color3)
			local half = math.floor(room / 2)
			local size = if compact then fitting({ i }) else one
			if compact and size < 14 then
				-- two long decimals would be too small to read: only the new one, over the whole row. The old one is in the list
				local text = OddsWindow.about(after[i])
				size = sizeFor({ text }, 18, room - 14)
				for step = 0, 4 do
					Ui.box({ Name = "Arrow", Position = UDim2.fromOffset(x + step * 2, top + math.floor(tall / 2) - 5 + step), Size = UDim2.fromOffset(2, 10 - step * 2), BackgroundColor3 = color, ZIndex = 4, Parent = parent })
				end
				number({ Name = "After", Position = UDim2.fromOffset(x + 14, top), Size = UDim2.fromOffset(room - 14, tall), TextXAlignment = Enum.TextXAlignment.Left, Parent = parent }, size, text, color)
				return
			end
			number({ Name = "Now", Position = UDim2.fromOffset(x, top), Size = UDim2.fromOffset(half - 8, tall), TextXAlignment = Enum.TextXAlignment.Left, Parent = parent }, size, OddsWindow.about(now[i]), C.soft)
			for step = 0, 4 do -- in steps to a point
				Ui.box({ Name = "Arrow", Position = UDim2.fromOffset(x + half - 6 + step * 2, top + math.floor(tall / 2) - 5 + step), Size = UDim2.fromOffset(2, 10 - step * 2), BackgroundColor3 = color, ZIndex = 4, Parent = parent })
			end
			number({ Name = "After", Position = UDim2.fromOffset(x + half + 9, top), Size = UDim2.fromOffset(half - 9, tall), TextXAlignment = Enum.TextXAlignment.Left, Parent = parent }, size, OddsWindow.about(after[i]), color)
		end
		for _, i in rises do
			local own = colorOf(Rarity.Order[i])
			local faces = CardKit.faces(own)
			local tall = row - (if compact then 4 else 5)
			local line = Ui.box({ Name = "Change_" .. Rarity.Order[i], Position = UDim2.fromOffset(inset + 2, y + 2), Size = UDim2.fromOffset(broad - 4, tall - 2), BackgroundColor3 = CardKit.body(own), ZIndex = 3, Parent = holder })
			Ui.border(line, 2, own)
			local side = if compact then 28 else 44
			local tile = Ui.box({ Name = "Tile", Size = UDim2.new(0, side, 1, 0), BackgroundColor3 = C.text, ZIndex = 3, Parent = line })
			Theme.gradient(tile, { faces[1], faces[3] })
			local picture = Icons.new(shardOf(Rarity.Order[i]), side - 6, line)
			picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, side / 2, 0.5, 0), 4
			local x, top = side + (if compact then 5 else 9), math.floor(tall * 0.48)
			local times = if now[i] > 0 then after[i] / now[i] else 0
			local much = if times == 0 then "NEW" elseif times < 1.1 then string.format("x%.2f", times) elseif times >= 9.95 then `x{math.round(times)}` else `x{math.round(times * 10) / 10}`
			local name = Ui.text({ Name = "ChangeName", Position = UDim2.fromOffset(x, 1), Size = UDim2.new(1, -x - (if compact then 34 else 58), 0, top), FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 19, TextScaled = true,
				TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = own:Lerp(C.text, 0.6), Text = string.upper(Rarity.Order[i]), ZIndex = 4, Parent = line })
			Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 14 else 19, MinTextSize = 8, Parent = name })
			Theme.outline(name, nil, 0.12)
			number({ Name = "Times", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if compact then -5 else -8, 0, 1), Size = UDim2.fromOffset(if compact then 34 else 58, top), TextXAlignment = Enum.TextXAlignment.Right, Parent = line },
				if compact then 16 else 23, much, C.green)
			change(line, i, x, top, tall - top - 3, broad - 4 - x - 4, C.green)
			y += row
		end
		for n, i in falls do
			local own = colorOf(Rarity.Order[i])
			local size = thin - (if compact then 5 else 6)
			local half = if pairs then math.floor(broad / 2) else broad
			local line = Ui.clear({ Name = "Change_" .. Rarity.Order[i], Position = UDim2.fromOffset(inset + (if pairs then (n - 1) % 2 * half else 0), y), Size = UDim2.fromOffset(half, thin), ZIndex = 3, Parent = holder })
			local picture = Icons.new(shardOf(Rarity.Order[i]), size, line)
			picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, 2, 0.5, 0), 4
			if pairs or compact then
				change(line, i, size + 4, 0, thin, half - size - 4, C.soft)
			else
				local name = Ui.text({ Name = "ChangeName", Position = UDim2.fromOffset(size + 8, 0), Size = UDim2.new(0, 84, 1, 0), FontFace = Theme.Fonts.button, TextSize = 16, TextWrapped = false,
					TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = own:Lerp(C.text, 0.5), Text = string.upper(Rarity.Order[i]), ZIndex = 4, Parent = line })
				Theme.outline(name, nil, 0.12)
				change(line, i, size + 100, 0, thin, broad - size - 104, C.soft)
			end
			if not pairs or n % 2 == 0 then
				y += thin
			end
		end
	end

	local function drawFoot(high: number)
		kit.clear(foot)
		foot.Size = UDim2.new(1, 0, 0, high)
		local button = if compact then 54 else 86
		local count = offer.count
		local folded = compact and count ~= nil and offer.ready -- a phone keeps the room for NEXT: how many is on the button
		if count and not folded then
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
		play = Ui.button({ parent = foot, face = offer.face, text = if folded and count then `{offer.text} ({count.have} LEFT)` else offer.text, icon = offer.icon, size = UDim2.fromOffset(right, button), anchor = Vector2.new(0, 1),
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
			{ label = "Parts pay", value = Ui.short(entry.pays), icon = "coin_bag", hue = "yellow" },
			{ label = "Ticket drop", value = `{math.round(Economy.Tickets.chance[math.min(entry.tier, #Economy.Tickets.chance)] * 100)}%`, icon = "ticket", hue = "pink" },
			{ label = "Sell bonus", value = `+{math.round(Economy.ToyBonus[rarity] * 1000) / 10}%`, icon = "up", hue = "cyan" },
			{ label = "Toughness", value = Ui.short(Breaking.power(require(Toys:FindFirstChild(id)) :: any, entry.tier)), icon = "heart", hue = "red" },
			{ label = "Times won", value = Ui.number(entry.toy.won), icon = "trophy", hue = "orange" },
		} else {
			{ label = OddsWindow.oneIn(entry.each), value = Odds.text(entry.each), icon = "luck", hue = "lime" },
			{ label = "Parts pay", value = Ui.coinText(entry.pays), icon = "coin_bag", hue = "yellow" },
			{ label = "Sell bonus", value = `+{math.round(Economy.ToyBonus[rarity] * 1000) / 10}%`, icon = "up", hue = "cyan" },
			{ label = "Times won", value = Ui.number(entry.toy.won), icon = "trophy", hue = "orange" },
			{ label = "Toughness", value = Ui.number(Breaking.power(require(Toys:FindFirstChild(id)) :: any, entry.tier)), icon = "heart", hue = "red" },
			{ label = "Ticket drop", value = `{math.round(Economy.Tickets.chance[math.min(entry.tier, #Economy.Tickets.chance)] * 100)}%`, icon = "ticket", hue = "pink" },
		}
		open.show({ key = id, stage = { template = ToyPreview.template(id), front = -1, found = got, color = color, dark = BookPage.shadow(color) },
			title = entry.toy.name, color = color, found = got, tags = { Tag.rarity(rarity) },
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

	-- one page of the window. Each is built again only when the machine, the player's luck or their dice change.
	local more = if compact then "Tap one to learn more." else "Point at one to learn more."
	local function rarityTip(line: Odds.Line, chance: string): TooltipCard.Tip?
		local i = table.find(Rarity.All, line.name) :: number
		local info = tierInfo(i)
		if not info or line.percent <= 0 then
			return nil
		end
		local won = 0
		for _, toy in info.toys do
			won += if toy.won > 0 then 1 else 0
		end
		local tier, stage = kind.level(state)
		local often = if line.percent >= 50 then "Most plays win one of these." else `About one play in {string.gsub(OddsWindow.oneIn(line.percent), "^1 in ", "")} wins one of these.`
		return { title = line.name, kicker = "Toy rarity", icon = shardOf(line.name), rarity = line.name, text = often, rows = {
			{ icon = "luck", name = "Chance", value = chance },
			{ icon = "coin_bag", name = "Parts pay", value = Ui.coinText(math.floor(info.value * Economy.Worth * Pool.pay(Economy, tier, stage) + 0.5)) },
			{ icon = "toys", name = "You have won", value = `{won} of {#info.toys}` },
		} }
	end
	local live: { [Instance]: () -> () } = {} -- the notes that show how many coins there are
	local repay: (() -> ())? = nil -- says anew what a play costs, on the machine's plate
	local builders: { [string]: (tier: number, stage: number, luck: Luck) -> (string, { BookPage.Section }) } = {}

	-- a section of cards that are not toys
	local function drawn(id: string, title: string, color: Color3, icon: string, list: { { id: string, name: string, icon: string, line: Odds.Line, sort: string?, does: string? } }, plain: boolean?): BookPage.Section
		local items = {}
		for n, one in list do
			items[n] = { id = one.id, name = one.name, color = if one.line.color then rgb(one.line.color) else nil }
			entries[one.id] = { line = one.line, icon = one.icon, sort = one.sort, does = one.does, key = string.gsub(one.id, "^%a+_", ""), card = one }
		end
		return { id = id, plain = plain, title = title, color = color, icon = icon, items = items }
	end
	-- one with no cards, only what it writes itself
	local function whole(id: string, title: string, color: Color3, icon: string, make: () -> { Block }, badge: string?): BookPage.Section
		return { id = id, plain = true, title = title, color = color, icon = icon, badge = badge, items = {}, body = body(compact, { icon = icon, color = if color == C.edge then Theme.Faces.violet[2] else color }, live, make) }
	end

	builders.rarities = function(tier, stage, luck)
		local odds = Pool.odds(Economy, tier, stage, { luck = luck.rarity, rebirths = state.rebirths })
		local own = state.tiers[tier].rarity
		-- the answer first: every rarity, adding up to 100%
		local all = whole("all", "Every play", C.blue, "odds", function()
			local machineTier, machineStage = kind.level(state)
			local lines = Odds.rarities(machineTier, machineStage, false, kind.luck(state).rarity, state.rebirths)
			table.sort(lines, function(a, b)
				return (table.find(Rarity.All, a.name) :: number) > (table.find(Rarity.All, b.name) :: number)
			end)
			return { { head = "One play, one toy", face = "gift", note = `You always win. The bar shows *how often* each rarity comes. {more}` }, { lines = lines, icon = shardIcon, bar = true, tip = rarityTip }, { head = "Rounded", face = "info", color = C.blue, note = Odds.Note } }
		end)
		local named = `{string.upper(own)} {kind.machine} {string.rep("I", stage)}`
		all.divider = named
		local dryNow = (state.dry and state.dry[kind.dry]) or 0
		-- a machine turning on its stage with its numbers: this one, or the Common I a free play is on
		local function showcase(tier: number, stage: number, free: boolean): BookPage.Body
			local own = Economy.ToyTiers[tier].rarity
			local pay = Pool.pay(Economy, tier, stage)
			local function cost(): { value: string, icon: string }
				return if free then { value = "FREE", icon = "play" } else kind.cost(state)
			end
			local function stats(): { BookParts.Benefit }
				local all = {
					{ label = "Toys pay", value = if pay > 1 then `+{math.round((pay - 1) * 100)}%` else "NORMAL", icon = "coin_bag", hue = "lime" },
					{ label = "A play", value = cost().value, icon = cost().icon, hue = "cyan" },
				}
				if not free then
					table.insert(all, { label = "Lucky Play", value = if Pool.golden(Economy, dryNow) then "NOW" else `IN {Economy.Pool.pity - dryNow}`, icon = "star", hue = "yellow" })
				end
				return all
			end
			local tips: { () -> TooltipCard.Tip? } = {
				function()
					return { title = "Toys pay", icon = "coin_bag", face = "lime", text = if pay > 1 then "Parts of every toy from this machine sell for this much more." else "Parts of toys from this machine sell for their normal price. Some better machines pay more." }
				end,
				function()
					local now = cost()
					return { title = "A play", icon = now.icon, face = "cyan", text = if free then "This one costs nothing. You always win a toy." elseif now.icon == "coin" then "What one play takes. You always win a toy." else `One play takes one {now.icon}, not coins. You always win a toy.` }
				end,
			}
			if not free then
				table.insert(tips, function()
					local _, words = luckyPlay(tier, dryNow)
					return { title = "Lucky Play", icon = "star", face = "yellow", text = string.gsub(string.gsub(words, " Its chances:$", ""), "%*", "") }
				end)
			end
			table.insert(tips, function()
				return { title = `Stage {stage} of {#Economy.ToyTiers[tier].stageCost + 1}`, icon = "up", color = colorOf(own), text = "Each stage makes rarer toys come more often. After the last one you get a machine of the next rarity." }
			end)
			return {
				height = function()
					return MachineShow.height(compact)
				end,
				draw = function(parent: Frame, width: number)
					local restate = MachineShow.draw(parent, width, compact, { model = if kind.made.Names[own] then kind.made.id(own, stage) else nil, icon = kind.icon, title = `{string.upper(own)} {kind.machine} {string.rep("I", stage)}`,
						name = kind.made.Names[own] or own, color = colorOf(own), stage = stage, stages = #Economy.ToyTiers[tier].stageCost + 1, stats = stats(), tips = tips })
					if not free then
						repay = function()
							if parent.Parent then
								restate(stats())
							end
						end
					end
				end,
			}
		end
		all.dividerShow = showcase(tier, stage, false)
		local sections: { BookPage.Section } = { all }
		if offer.common then
			-- PLAY is not on this machine now: the chances it does have come first
			local free = whole("free", "Your free play", C.green, "play", function()
				return { { head = `Save up for your {own} {string.lower(kind.machine)}`, face = "coin_bag", color = colorOf(own), note = `This *Common {string.lower(kind.machine)} is free* until then.`, meter = function()
					return state.coins or 0, state.tiers[tier].playCost
				end, button = { text = `{own} odds`, press = function()
					if page then
						page.jump("all")
					end
				end } }, { lines = Odds.rarities(1, 1, false, kind.luck(state).rarity, state.rebirths), icon = shardIcon, bar = true, tip = rarityTip } }
			end)
			free.divider, free.dividerShow = "COMMON I", showcase(1, 1, true)
			sections = { free, all }
		end
		local never: { Odds.Line } = {}
		for i = #Rarity.All, 1, -1 do
			local rarity = tierInfo(i)
			if rarity and (odds[i] or 0) > 0 then
				local items = {}
				for n, toy in rarity.toys do
					items[n] = { id = toy.id, name = toy.name }
					entries[toy.id] = { toy = toy, tier = i, each = odds[i] / #rarity.toys }
					table.insert(order, toy.id)
				end
				local first = #order == #rarity.toys
				table.insert(sections, { id = rarity.rarity, divider = if first then "THE TOYS" else nil, dividerLook = { color = C.blue, icon = "toys" },
					dividerNote = `Each card says how often you win that toy, and the coins its parts sell for. Dark ones are not won yet. Each new toy you win makes everything sell for more: +{math.round(state.toyBonus * 1000) / 10}% so far.`, title = rarity.rarity, color = colorOf(rarity.rarity), icon = `shard_{string.lower(rarity.rarity)}`, items = items })
			elseif rarity then
				table.insert(never, { name = rarity.rarity, percent = 0, color = Rarity.Info[rarity.rarity].trim })
			end
		end
		local dry = (state.dry and state.dry[kind.dry]) or 0
		table.insert(sections, whole("lucky", "Lucky Play", C.gold, "star", function()
			local machineTier, machineStage = kind.level(state)
			local now = (state.dry and state.dry[kind.dry]) or 0
			local counter, words = luckyPlay(machineTier, now)
			return { { title = counter, color = C.gold, note = words, lines = Odds.rarities(machineTier, machineStage, true, kind.luck(state).rarity, state.rebirths), icon = shardIcon, tip = rarityTip } }
		end, if Pool.golden(Economy, dry) then "NOW" else `IN {Economy.Pool.pity - dry}`))
		for n, one in kind.parts(state, luck) do
			table.insert(sections, whole(one.id, one.title, one.color, one.icon, function()
				return kind.parts(state, kind.luck(state))[n].blocks
			end))
		end
		table.insert(sections, whole("rules", "Good to know", C.blue, "info", function()
			return { { head = "How it works", note = kind.intro } }
		end))
		if #never > 0 then
			-- the ones a better machine has, and past them the ones a rebirth opens, each saying which
			local better: { Odds.Line }, reborn: { Odds.Line } = {}, {}
			for _, line in never do
				local past = tierInfo(table.find(Rarity.All, line.name) :: number).rebirths or 0
				local one = table.clone(line) :: any
				one.when = if past > (state.rebirths or 0) then `Rebirth {past}` else "Better machine"
				table.insert(if past > (state.rebirths or 0) then reborn else better, one)
			end
			local blocks: { Block } = {}
			if #better > 0 then
				table.insert(blocks, { head = "Upgrade first", face = "up", color = C.green, note = `A *Divine {string.lower(kind.machine)}* can win every one of these.`, lines = better, icon = shardIcon })
			end
			if #reborn > 0 then
				table.insert(blocks, { head = "Then rebirth", face = "star", color = C.pink, note = `A rebirth starts you over with a *big bonus*. After it, a Divine {string.lower(kind.machine)} has these too.`, lines = reborn, icon = shardIcon })
			end
			table.insert(sections, whole("never", "Not here yet", C.edge, "lock", function()
				return blocks
			end))
		end
		return "TOYS WON", sections
	end

	builders.traits = function(_, _, luck)
		local roll = kind.roll
		local lines = if roll then roll(luck) else Odds.traits(luck.trait)
		local byId: { [string]: Odds.Line } = {}
		for _, line in things(lines) do
			byId[line.id :: string] = line
		end
		local sections: { BookPage.Section } = {}
		for _, group in BookTraits.groups() do
			local list = {}
			for _, trait in group.traits do
				local line = byId[trait.id]
				if line then
					table.insert(list, { id = "trait_" .. trait.id, name = trait.name, icon = `trait_{trait.id}`, line = line, sort = "trait" })
				end
			end
			if #list > 0 then
				table.insert(sections, drawn(group.id, group.title, group.color, group.icon, list))
			end
		end
		sections[1].divider = "TRAITS"
		sections[1].dividerNote = `A toy can have one. x2 value means its parts sell for twice as much. Dark ones you have not had yet. {more}`
		sections[1].dividerLook = { color = C.pink, icon = "star" }
		-- a roll's chances add up to 100%, so what it says for nothing is on show too
		table.insert(sections, whole("plain", "No trait", Theme.Faces.grey[2], "toys", function()
			local now = kind.luck(state)
			local rolled = if roll then roll(now) else Odds.traits(now.trait)
			local left = 100
			for _, line in things(rolled) do
				left -= line.percent
			end
			local blocks: { Block } = { { color = C.muted, lines = { { name = "No trait", percent = math.max(left, 0) }, { name = "Any trait", percent = 100 - math.max(left, 0), color = { 255, 79, 216 } } } } }
			for _, one in kind.traits(state, now) or {} do
				table.insert(blocks, one)
			end
			return blocks
		end))
		local sizes = {}
		for _, line in things(Odds.sizes(luck.size)) do
			table.insert(sizes, { id = `size_{line.id}`, name = line.name, icon = `size_{line.id}`, line = line, sort = "size" })
		end
		local sized = drawn("size", "Sizes", C.gold, "size_huge", sizes)
		sized.divider = "HOW BIG IT IS"
		sized.dividerNote = "Every toy has a size too. A trait and a size multiply: x2 and x3 make x6."
		sized.dividerLook = { color = C.gold, icon = "size_huge" }
		sized.body = body(compact, { icon = "size_huge", color = C.gold }, live, function()
			local left = 100
			for _, line in things(Odds.sizes(kind.luck(state).size)) do
				left -= line.percent
			end
			return { { color = C.muted, lines = { { name = "Normal size", percent = math.max(left, 0) }, { name = "Any other", percent = 100 - math.max(left, 0), color = { 255, 217, 46 } } } } }
		end)
		table.insert(sections, sized)
		return "FOUND", sections
	end

	builders.dice = function()
		local dice = kind.dice(state)
		local sections: { BookPage.Section } = {}
		for _, group in dice.groups do
			if #group.cards > 0 then
				table.insert(sections, drawn(group.id, group.title, group.color, group.icon, group.cards :: any, true))
			end
		end
		sections[1].divider = string.upper(dice.title)
		sections[1].dividerNote = `{dice.note} {more}`
		sections[1].dividerLook = { color = Theme.Faces.violet[1], icon = "luck" }
		for n, one in dice.parts do
			table.insert(sections, whole(one.id, one.title, one.color, one.icon, function()
				return kind.dice(state).parts[n].blocks
			end))
		end
		return "ROLLS", sections
	end

	local function build(id: string, tier: number, stage: number, luck: Luck): BookPage.Page
		local noun, sections = builders[id](tier, stage, luck)
		return BookPage.new(deck, compact, UDim2.fromOffset(10, 10), Vector2.new(left, tall), {
			noun = noun, sections = sections, columns = { 3, 3 }, lines = 3, shop = true,
			art = function(holder: Instance, item: BookPage.Item, size: number)
				local entry = entries[item.id]
				if entry.toy then
					return ToyPreview.new(item.id, holder) :: GuiObject
				end
				local picture = Icons.card(entry.icon, size, holder)
				if picture then
					return picture
				end
				local box = Ui.make("ImageLabel", { BackgroundTransparency = 1, Parent = holder })
				local icon = Icons.new(entry.icon, math.floor(size * 0.82), box)
				icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 3
				return box
			end,
			tip = function(item: BookPage.Item)
				local entry = entries[item.id]
				if entry.does then
					return DiceOdds.tip(entry.card, said)
				end
				local tip = if entry.sort then Tips.variant(entry.sort, entry.key) else nil
				-- the chance the player has now, not the one with no potion or card
				if tip and tip.rows then
					tip.rows[1].value = said(entry.line.percent)
				end
				return tip
			end,
			tapTip = function(item: BookPage.Item)
				return entries[item.id].toy == nil
			end,
			press = function(item: BookPage.Item)
				look(item.id)
			end,
		})
	end

	-- what each card says now
	local function paint(current: BookPage.Page, tier: number, stage: number)
		local had: { [string]: boolean } = {}
		for _, finds in state.finds or {} do
			for key in finds do
				local trait, size = table.unpack(string.split(key, ":"))
				had["trait_" .. trait] = true
				had["size_" .. (size or "")] = true
			end
		end
		local pay = Pool.pay(Economy, tier, stage)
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
					{ text = OddsWindow.oneIn(entry.each), color = C.soft }, { icon = "coins", text = `PAYS {Ui.short(entry.pays)}`, color = C.gold } } }
			end
			local lines = { { text = Odds.text(entry.line.percent), color = C.cream }, { text = OddsWindow.oneIn(entry.line.percent), color = C.soft } }
			if not entry.sort then
				table.insert(lines, { text = entry.does, color = C.gold })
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

	local places: { [string]: BookPage.Place? } = {} -- where a page was scrolled to when it was taken down
	local function draw(new: any)
		if not new then
			return
		end
		state = new
		local tier, stage = kind.level(state)
		local luck = kind.luck(state)
		Ui.setCoins(coins, state.coins)
		offer = kind.offer(state, actions)

		local dry = (state.dry and state.dry[kind.dry]) or 0
		local set = Rules.diceSet(state)
		local fresh = changed("list", tier, stage, luck.trait, luck.size, luck.rarity, set.worn, set.count)
		-- what a page says once: the machine's own plate and the Lucky Play's count
		if changed("rarities", tier, stage, dry, state.toyBonus, offer.common) or fresh then
			for id, made in pages do
				if fresh or id == "rarities" then
					places[id] = made.place()
					made.root:Destroy()
					pages[id] = nil
				end
			end
			if fresh then
				table.clear(entries)
			end
			table.clear(order)
		end
		local made, again = pages[tab], false
		if not made then
			made = build(tab, tier, stage, luck)
			pages[tab] = made
			again = true
		end
		page = made
		paint(made, tier, stage)
		if again then
			made.go(places[tab]) -- the player stays where they were reading
			places[tab] = nil
		end
		if changed("coins", state.coins) then
			for parent, count in live do
				if parent.Parent then
					count()
				else
					live[parent] = nil
				end
			end
		end
		-- a ticket comes or goes: only the plate that says what a play costs changes
		if changed("cost", kind.cost(state).value, kind.cost(state).icon) and repay and not again then
			repay()
		end
		for name, entry in tabs do
			if changed("tab " .. name, name == tab) then
				entry.button.setFace(if name == tab then entry.face else "grey")
			end
		end

		local count = offer.count
		local button = if compact then 54 else 86
		local footTall = button + (if count and not (compact and offer.ready) then gap + (if compact then 46 else 76) else 0)
		local following = kind.after(state)
		if changed("next", tier, stage, luck.rarity, footTall, state.rebirths, if following then following.cost else 0) then
			drawNext(tier, stage, luck.rarity, tall - footTall - gap)
		end
		-- painted, never made anew: a finger may be on it as coins come in
		if following and upgrade and changed("can", (state.coins or 0) >= following.cost, following.cost) then
			upgrade.setFace(if (state.coins or 0) >= following.cost then "yellow" else "grey")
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

	turn = function(id: string)
		if id == tab or not state then
			return
		end
		look(nil)
		local before = page
		local way = if (table.find(ORDER, id) :: number) > (table.find(ORDER, tab) :: number) then 1 else -1
		tab = id
		draw(state)
		local now = page :: BookPage.Page
		if before then
			before.root.Visible = false
		end
		now.root.Visible = true
		Anim.slide(now.root, Vector2.new(way * (if compact then 70 else 110), 0))
		now.arrive()
	end

	-- the header is full: news waits until the window closes, and only an answer to a press shows
	return { name = kind.name, root = window, draw = draw, quiet = true }
end

return OddsWindow
