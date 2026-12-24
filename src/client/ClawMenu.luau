-- The claw machine's menu: the seven shelves on the left, and one shelf at a time lit up on the
-- right with its toys, what a play costs, and the full odds behind a button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawMenu = {}

local UNFOUND = Color3.fromRGB(70, 60, 112) -- a toy not won yet is a dim silhouette
local ACROSS = 5 -- toys on a shelf board

local chosen: number? = nil -- the rarity last looked at, kept between visits

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function colorOf(rarity: string): Color3
	local info = Rarity.Info[rarity]
	return if info then rgb(info.trim) else C.edge
end

-- the picture of the machine in a rarity's colors, or the plain machine until it is uploaded
local function machineIcon(rarity: string, size: number, parent: Instance): GuiObject
	local name = "claw_" .. string.lower(rarity)
	return Icons.new(if Icons.ready(name) then name else "machine", size, parent)
end

local function won(tier: any): number
	local count = 0
	for _, toy in tier.toys do
		count += if toy.won > 0 then 1 else 0
	end
	return count
end

-- what the next new toy of a rarity adds to every sale, 0 when all are won
local function bonusLeft(tier: any): number
	for _, toy in tier.toys do
		if toy.won == 0 then
			return toy.bonus
		end
	end
	return 0
end

-- one shelf: its toys on lit boards -------------------------------------------------------------

local function drawStage(stage: Frame, tier: any, color: Color3, compact: boolean): { GuiObject }
	if Art.ready("stage") then
		Art.new("stage", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ImageColor3 = color:Lerp(C.text, 0.15), Parent = stage })
	end
	local rows = math.ceil(#tier.toys / ACROSS)
	local arriving = {}
	for row = 1, rows do
		local first = (row - 1) * ACROSS
		local across = math.min(ACROSS, #tier.toys - first)
		local tall = 1 / math.max(rows, 2)
		local top = (if rows == 1 then 0.25 else 0) + (row - 1) * tall
		local band = Ui.clear({ Position = UDim2.fromScale(0, top), Size = UDim2.fromScale(1, tall), ZIndex = 2, Parent = stage })
		local lift = 34 -- the board and the names on it, two lines of them on a phone
		-- a phone's two lines of name need a plain plate: the lit shelf's edge would run through them
		if Art.ready("shelf") and not compact then
			Art.new("shelf", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, -20, 0, lift),
				ImageColor3 = color:Lerp(C.text, 0.25), Parent = band }, 0.9)
		else
			Ui.box({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, -20, 0, lift),
				BackgroundColor3 = color:Lerp(C.ink, 0.55), Parent = band }, 6)
		end
		for i = 1, across do
			local toy = tier.toys[first + i]
			local spot = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((i - 0.5 + (ACROSS - across) / 2) / ACROSS, 0.5),
				Size = UDim2.fromScale(1 / ACROSS, 1), ZIndex = 2, Parent = band })
			local picture = ToyPreview.new(toy.id, spot)
			picture.AnchorPoint = Vector2.new(0.5, 1)
			picture.Position = UDim2.new(0.5, 0, 1, -lift + (if compact then 6 else 10))
			picture.Size = UDim2.new(0, 0, 1, -lift - 2)
			local side = stage.Size.Y.Offset * tall - lift - (if compact then 0 else 4)
			picture.Size = UDim2.fromOffset(side, side)
			picture.ImageColor3 = if toy.won > 0 then C.text else UNFOUND
			picture.ZIndex = 2
			if toy.won > 0 then
				Icons.new("check", if compact then 18 else 28, spot).Position = UDim2.new(0.78, 0, 0, 8)
			end
			local label = Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -3 else -5),
				Size = UDim2.new(1, -4, 0, if compact then 34 else 22), TextSize = if compact then 16 else 15, TextWrapped = compact, Text = toy.name,
				TextColor3 = if toy.won > 0 then C.text else C.muted, ZIndex = 3, Parent = spot })
			if compact then
				-- a long name takes a second line, and shrinks only if that is not enough
				label.TextScaled, label.TextYAlignment = true, Enum.TextYAlignment.Bottom
				Ui.make("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12, Parent = label })
			end
			Theme.outline(label, nil, 0.12)
			Tooltip.attach(spot, function()
				return Tips.prize(toy, tier.rarity)
			end, { tap = true })
			table.insert(arriving, spot)
		end
	end
	return arriving
end

ClawMenu.drawToys = drawStage

-- every outcome with its chance -------------------------------------------------------------------

-- an empty list of chances: what adds a line of text to it, and what adds a block of chips
function ClawMenu.oddsList(stage: Frame, compact: boolean): ((string, Color3, number) -> (), ({ Odds.Line }, string?, Color3) -> ())
	local list = Panels.kit.scroller({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 2, Parent = stage })
	Ui.make("UIListLayout", { Padding = UDim.new(0, if compact then 5 else 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local order = 0
	local function line(text: string, tint: Color3, size: number)
		order += 1
		Ui.text({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = size, TextColor3 = tint, Text = text,
			LayoutOrder = order, FontFace = if tint == C.soft then Theme.Fonts.body else Theme.Fonts.heading, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
	end
	local function chips(lines: { Odds.Line }, kind: string?, tint: Color3)
		order += 1
		local holder = Ui.clear({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = list })
		-- a trait's or size's label hangs trim under it, so its chip is taller
		local tall = if compact then (if kind then 40 else 32) else (if kind then 56 else 46)
		Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(if compact then 168 else 224, tall),
			CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
		for i, entry in lines do
			local own = if entry.color then rgb(entry.color) else tint
			local chip = Ui.box({ BackgroundColor3 = C.window, LayoutOrder = i, Parent = holder }, 9)
			Ui.border(chip, 2, own)
			local id = entry.id
			if kind and id then
				Tooltip.attach(chip, function()
					return Tips.variant(if kind == "size_" then "size" else "trait", id)
				end)
			end
			local left = 10
			local art = if compact then 28 else 42
			local card = if kind and entry.id then Icons.card(kind .. entry.id, art, chip) else nil
			if card then
				card.Position = UDim2.new(0, 2, 0.5, -art / 2)
				left = art + 7
			elseif kind and entry.id and Icons.ready(kind .. entry.id) then
				local size = if compact then 24 else 36
				Icons.new(kind .. entry.id, size, chip).Position = UDim2.new(0, 5, 0.5, -size / 2)
				left = size + 9
			end
			local wide = if compact then 62 else 86
			local spec = if kind == "trait_" then Tag.trait(entry.id) elseif kind == "size_" then Tag.size(entry.id) else nil
			if spec then
				spec.value, spec.icon = nil, "" -- the picture is beside it already
				Tag.new(chip, spec, if compact then 10 else 14, if compact then 16 else 22).Position = UDim2.fromOffset(left, if compact then 2 else 4)
			else
				Ui.text({ Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - wide, if entry.id then 0.58 else 1, 0), TextSize = if compact then 12 else 15,
					TextWrapped = false, TextColor3 = own:Lerp(C.text, 0.25), TextXAlignment = Enum.TextXAlignment.Left, Text = entry.name, Parent = chip })
			end
			if entry.id then
				Ui.text({ Position = UDim2.new(0, left, if spec then 0.65 else 0.55, 0), Size = UDim2.new(1, -left - 6, if spec then 0.3 else 0.4, 0), FontFace = Theme.Fonts.body,
					TextSize = if compact then 11 else 13, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
					Text = `1 in {Ui.number(entry.oneIn :: number)}{if entry.value ~= 1 then `  •  x{entry.value} value` else ""}`, Parent = chip })
			end
			Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, wide, if entry.id then 0.58 else 1, 0),
				FontFace = Theme.Fonts.value, TextSize = if compact then 12 else 14, TextColor3 = C.cream, TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Right, Text = Odds.text(entry.percent), Parent = chip })
		end
	end
	return line, chips
end

-- why the chances below are better than usual
function ClawMenu.lucky(times: number): string
	return `Your luck is up: traits come {math.floor(times * 100 + 0.5) / 100} times as often on new toys. These are your chances right now.`
end

-- the chances of every rarity and every toy from a machine of a level, with the Lucky Play (golden in code). `potion` is
-- the Lucky Potion's doubling, which also doubles every rarity above the machine's own.
function ClawMenu.mixed(line: any, chips: any, state: any, tier: number, stage: number, heading: number, note: number, potion: number)
	local names = {}
	for rarity, info in state.tiers do
		names[rarity] = {}
		for i, toy in info.toys do
			names[rarity][i] = toy.name
		end
	end
	local lucky = potion > 1
	line("Rarity of each new toy", C.cream, heading)
	if lucky then
		line("Lucky Potion: every rarity above your machine's own comes twice as often.", C.green, note)
	end
	chips(Odds.rarities(tier, stage, false, lucky), nil, C.edge)
	local gives = if tier == 1 then "every rarity above Common comes twice as often"
		elseif tier == #Economy.ToyTiers then "no toy is below Mythic, and Divine is twice as likely"
		else "no toy is below the machine's rarity"
	line(`Win {Economy.Pool.pity} toys in a row no rarer than the machine and your next go is a Lucky Play: {gives}.`, C.soft, note)
	chips(Odds.rarities(tier, stage, true, lucky), nil, C.edge)
	for _, group in Odds.pool(names, tier, stage, lucky) do
		line(`{group.rarity} toys`, colorOf(group.rarity):Lerp(C.text, 0.3), heading)
		chips(group.lines, nil, colorOf(group.rarity))
	end
end

local function drawOdds(stage: Frame, state: any, color: Color3, compact: boolean, luck: { trait: number, size: number }, potion: number)
	local line, chips = ClawMenu.oddsList(stage, compact)
	local heading, note = if compact then 15 else 22, if compact then 11 else 16
	local mine = state.tiers[state.tier]
	local stageAt = mine.stage or 1
	line("You always win the toy you touch", C.cream, heading)
	line(`Every toy in the machine is on show, with its rarity, trait and size, before you drop the claw. These are the chances for one new spot of your {mine.rarity} machine, stage {stageAt}. {Odds.Note}`,
		C.soft, note)
	ClawMenu.mixed(line, chips, state, state.tier, stageAt, heading, note, potion)
	line(`One spot holds a toy you have not won yet, the lowest rarity you are missing up to your machine's own (never a Divine). Toys rarer than your machine stand in the hardest spots, leave after {Economy.Pool.stay} plays, and are tougher to smash.`,
		C.soft, note)
	line("Trait, rolled for each toy", C.cream, heading)
	if luck.trait > 1 then
		line(ClawMenu.lucky(luck.trait), C.green, note)
	end
	chips(Odds.traits(luck.trait), "trait_", C.edge)
	line("Size, rolled for each toy", C.cream, heading)
	chips(Odds.sizes(luck.size), "size_", C.edge)
	line("Trait and size values multiply.", C.soft, note)
	line(`Your {Economy.Drift.cards} dice, rolled after you pick a toy`, C.cream, heading)
	chips(Odds.cards(state.upgrades and state.upgrades.claw.level), nil, C.edge)
	line(`Each die has six faces, each as likely. An arrow moves the claw one toy. Hold keeps it still. Gold keeps it still and adds {math.round(Economy.Drift.goldValue * 100)}% to what the toy is worth. Pull moves it one toy back to your pick. Three stars put a trait on every toy or grab a second one, four scramble the toys, five do all of it. Better dice have fewer arrows.`,
		C.soft, note)
	line("Trait for all: which trait every toy gets for that play", C.cream, heading)
	chips(Odds.starTraits(), "trait_", C.edge)
	line("A toy whose own trait is worth more keeps it.", C.soft, note)
	line("Claw tickets from Cores", C.cream, heading)
	local cores = {}
	for i, info in Economy.ToyTiers do
		local look = Rarity.Info[info.rarity]
		table.insert(cores, { name = `{info.rarity} Core`, percent = Economy.Tickets.chance[i] * 100, color = look.trim })
	end
	chips(cores, nil, C.edge)
	line(`Bag a toy's Core for this chance of a claw ticket. A ticket is a free play on your newest machine. One also arrives every {Economy.Tickets.every / 60} minutes you play ({Economy.Tickets.premium / 60} with Roblox Plus or Premium).`,
		C.soft, note)
end

-- the window ----------------------------------------------------------------------------------------

function ClawMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, C.blue, "PRIZES")
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local bonus = Ui.text({ FontFace = Theme.Fonts.body, Position = UDim2.fromOffset(if compact then 170 else 310, 0),
		Size = UDim2.new(0, if compact then 280 else 400, 1, 0), TextSize = if compact then 14 else 20,
		TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Parent = header })
	Theme.outline(bonus, nil, 0.12)

	local pad, top = if compact then 16 else 28, if compact then 64 else 100
	local left = if compact then 196 else 296
	local tall = (if compact then 350 else 620) - top - pad
	local list = kit.scroller({ Position = UDim2.fromOffset(pad - 8, top - 8), Size = UDim2.fromOffset(left + 16, tall + 16), Parent = window })
	Ui.make("UIListLayout", { Padding = UDim.new(0, if compact then 7 else 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local foot = if compact then 58 else 96
	local right = Ui.clear({ Position = UDim2.fromOffset(pad + left + (if compact then 14 else 22), top),
		Size = UDim2.fromOffset((if compact then 804 else 1120) - pad * 2 - left - (if compact then 14 else 22), tall), Parent = window })
	local stage = Ui.box({ Name = "Stage", Size = UDim2.fromOffset(right.Size.X.Offset, tall - foot - (if compact then 8 else 14)),
		BackgroundColor3 = C.well, Parent = right }, 9)
	local base = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, foot), Parent = right })

	local last: any = nil
	local odds = false
	local changed = Panels.changes()
	local play: Ui.Button
	local affordable = true
	local draw: (any) -> ()

	local function drawList(state: any)
		kit.clear(list)
		local mine = state.tiers[state.tier]
		-- a Lucky Potion changes what is rolled, so it changes what is shown
		local odds_ = Pool.odds(Economy, state.tier, mine.stage or 1, { luck = state.luck ~= nil and state.luck.other > 1 })
		for i, tier in state.tiers do
			local color = colorOf(tier.rarity)
			local own, picked = i == state.tier, i == chosen
			local high = if compact then 44 else 62
			local button, body = Anim.tile({ Name = "Shelf" .. i, Size = UDim2.new(1, -2, 0, high), LayoutOrder = i, Parent = list }, { hover = 1.03 })
			body.BackgroundColor3 = if picked then color:Lerp(C.window, 0.45) else C.card
			Ui.round(9, body)
			Ui.rim(body, if picked then C.text else color)
			local art = if compact then 40 else 60
			local icon = machineIcon(tier.rarity, art, body)
			icon.Position = UDim2.new(0, 5, 0.5, -art / 2)
			Ui.text({ Position = UDim2.fromOffset(art + 13, if compact then 4 else 7), Size = UDim2.new(1, -art - 20, 0.5, -4),
				TextSize = if compact then 16 else 23, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
				TextColor3 = C.text, Text = tier.rarity, Parent = body })
			local note = `{won(tier)} of {#tier.toys} won · {Pool.said(odds_[i] / 100)}`
			Ui.text({ Position = UDim2.new(0, art + 13, 0.5, 0), Size = UDim2.new(1, -art - 20, 0.5, -5), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 16, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
				TextColor3 = if won(tier) == #tier.toys then C.green elseif own then C.cream else C.soft, Text = note, Parent = body })
			Tooltip.attach(button, function()
				return Tips.shelf(tier)
			end)
			button.Activated:Connect(function()
				chosen = i
				draw(last)
			end)
		end
	end

	-- what PLAY does now: the machine's own play, or a free Common I one for a player who cannot pay it
	local function offer(state: any): (string, string, number?, boolean)
		local mine = state.tiers[state.tier]
		if mine.ticket then
			return `TICKET x{state.tickets}`, "ticket", state.tier, true
		elseif mine.playCost == 0 then
			return "PLAY FREE", "play", state.tier, true
		elseif state.coins < mine.playCost and state.tiers[1].playCost == 0 then
			return "PLAY FREE", "play", 1, true
		end
		return `PLAY {Ui.number(mine.playCost)}`, "coin", state.tier, state.coins >= mine.playCost
	end

	local function drawFoot(state: any, tier: any)
		kit.clear(base)
		local mine = state.tiers[state.tier]
		-- what is in it, on the left
		local newBonus = bonusLeft(tier)
		local pays = Pool.pay(Economy, state.tier, mine.stage or 1)
		local facts = {
			{ "worth", "coins", `{tier.rarity} toys are worth about {Ui.number(math.floor(tier.value * Economy.Worth * pays + 0.5))}` },
			if newBonus > 0 then { "bonus", "deal", `Each new toy: +{math.round(newBonus * 1000) / 10}% on every sale` } else { "grade_mint", "trophy", "Every toy won!" },
		}
		local size = if compact then 24 else 38
		for i, fact in facts do
			local y = (i - 1) * (size + (if compact then 5 else 12)) + (if compact then 2 else 4)
			Icons.new(if Icons.ready(fact[1]) then fact[1] else fact[2], size, base).Position = UDim2.fromOffset(0, y)
			Ui.text({ Position = UDim2.fromOffset(size + 8, y), Size = UDim2.fromOffset(if compact then 210 else 260, size), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 17, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, Text = fact[3], Parent = base })
		end
		local wide = if compact then 178 else 268
		Ui.button({ parent = base, face = "violet", text = if odds then "TOYS" else "ODDS", glow = false,
			icon = if odds then "toys" elseif Icons.ready("odds") then "odds" else nil,
			size = if compact then UDim2.fromOffset(112, 46) else UDim2.fromOffset(158, 64), anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -wide - (if compact then 10 else 16), 0.5, 0), textSize = if compact then 19 else 28 }, function()
			odds = not odds
			draw(last)
		end)
		local label, icon, level = offer(state)
		play = Ui.button({ parent = base, face = "grey", text = label, icon = icon,
			size = UDim2.fromOffset(wide, if compact then 52 else 82), anchor = Vector2.new(1, 0.5), position = UDim2.fromScale(1, 0.5),
			textSize = if compact then 21 else 32 }, function()
			actions.play(level :: number)
			if not affordable then
				Anim.shake(play.body)
			end
		end)
		play.root.Name = "Play"
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		if not chosen or chosen > #state.tiers then
			chosen = state.tier
		end
		local tier = state.tiers[chosen]
		local color = colorOf(tier.rarity)
		Ui.setCoins(coins, state.coins)
		local dry = (state.dry and state.dry.claw) or 0
		local golden = if Pool.golden(Economy, dry) then "Lucky Play ready: better toys!"
			else `Lucky Play after {Economy.Pool.pity - dry} more wins with nothing rarer`
		bonus.Text = `{golden} · Toy bonus +{math.round(state.toyBonus * 1000) / 10}%`
		-- the toy pictures are the slow part, so they are only drawn again when they change
		local luck = if state.luck then state.luck.claw else { trait = 1, size = 1 }
		local potion = if state.luck then state.luck.other else 1
		if changed("stage", chosen, odds, state.tier, state.clawStage, state.tiers[state.tier].stage, won(tier), luck.trait, luck.size, potion) then
			local scroll = list.CanvasPosition
			drawList(state)
			list.CanvasPosition = scroll
			stage:ClearAllChildren()
			Ui.round(9, stage)
			if odds then
				drawOdds(stage, state, color, compact, luck, potion)
			else
				Anim.stagger(drawStage(stage, tier, color, compact), { from = 0.6 })
			end
			Ui.rim(stage, color)
		end
		local mine = state.tiers[state.tier]
		local label, _, _, can = offer(state)
		if changed("foot", chosen, odds, state.tier, mine.stage, label, state.tickets, bonusLeft(tier)) then
			drawFoot(state, tier)
		end
		-- the coins only change the color of PLAY
		affordable = can
		play.setFace(if affordable then "lime" else "grey")
	end

	return { name = "machine", root = window, draw = draw, notices = kit.notices(compact, -50) }
end

return ClawMenu
