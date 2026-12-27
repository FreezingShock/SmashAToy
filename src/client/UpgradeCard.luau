-- The card that upgrades whatever the player walks up to: the stands beside the claw machine, Toy Drop and
-- the Toy Cannon, every gear stand by the workbench, and each worker's smash zone, which levels them up. The thing's own prompts (attribute UpgradeCard) say it is in
-- reach, and Prompts leaves them to this. One layout for all of them. On a computer it hangs in the world beside
-- the thing, as the prompt that plays a machine does, and points at it; on a phone it lies along the bottom and points
-- up at it. It moves as every prompt does (PromptBody): what it is and what the next step makes it, what you get for it,
-- how many of its steps are done, and two buttons, one step and as many as the coins reach. Its look is CardKit's,
-- as on every card at a thing: the picture on its starburst, the name on the color band, the face in the same color.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local Claw = require(Shared:WaitForChild("Claw"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local Pool = require(Shared:WaitForChild("Pool"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local Workers = require(Shared:WaitForChild("Workers"))
local ToyMachines = require(Shared:WaitForChild("ToyMachines"))
local UpgradeStandModels = require(Shared:WaitForChild("Models"):WaitForChild("UpgradeStandModels"))

local Device = require(script.Parent.Device)
local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local CardKit = require(script.Parent.CardKit)
local ClawPath = require(script.Parent.ClawPath)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Leaderboard = require(script.Parent.Leaderboard)
local Panorama = require(script.Parent.Panorama)
local PromptBody = require(script.Parent.PromptBody)
local Prompts = require(script.Parent.Prompts)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Upgrades = require(script.Parent.Upgrades)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local UpgradeCard = {}

-- a tap this soon after the card opens is ignored: walking up must not spend coins
local ARM = 0.4
local TAIL = 24 -- pixels between the card and the thing's edge, for its pointer
local STAND, GEAR = UpgradeStandModels.Wide / 2 + 0.2, 1.8 -- studs from the middle of a stand, or of a piece of gear, to where the pointer ends
local ZONE = 3.4 -- and from the middle of a worker's pad
local RISE = 1.5 -- studs over the prompt that it points at
local BODY = 60 -- pixels at each side of the player's middle it would rather not cover
local STAY = 120 -- pixels better the other side must be before it changes sides, so it never hops back and forth
local SPARE = 90 -- pixels of the billboard kept round the card: its picture, sway and burst
local EDGE = 16
local MAX_KEY, MAX_PAD = Enum.KeyCode.R, Enum.KeyCode.ButtonY

type Row = { name: string, now: string, next: string?, unit: string?, cost: boolean? }
-- `unit`: "coins" or "bag", the picture each value wears (Amount); `cost`: more of it is no gain
type Press = { label: string, price: number, ready: boolean, act: () -> () }
-- everything a card says; `facts` below builds it from the save
type Facts = {
	title: string,
	icon: string,
	rim: Color3,
	now: Tag.Spec, -- what it is
	after: Tag.Spec?, -- and what it becomes
	rows: { Row },
	at: number, -- how many of all its steps are done
	steps: number,
	note: string?, -- instead of the buttons, when there is nothing to buy
	buy: Press?,
	max: Press?,
	worker: Workers.Record?, -- their portrait is the picture, in place of `icon`
}

local send: (string, any?) -> () = function() end
local state: any = nil
local near: { [ProximityPrompt]: boolean } = {} -- offered by Roblox: in reach
-- a card on the screen: `root` stands at the thing, and `body` moves in it as every prompt does (PromptBody)
type Card = { id: string, prompt: ProximityPrompt, root: Frame, body: PromptBody.Body, tail: { Frame }, compact: boolean,
	since: number, drawn: string?, device: string?, art: CardKit.Art?, max: (() -> ())?, saving: { set: (number) -> (), label: TextLabel }?, price: number?,
	gui: BillboardGui?, scale: UIScale?, reach: number, -- on a computer: what it hangs in, and studs to the thing's edge
	side: number, turned: number, faced: string?, -- 1 right of the thing or -1 left, how far it has gone there, and where its pointer points
	x: number, y: number } -- its resting place in `root`
local open: Card? = nil
local stale = true -- the save changed since the card was drawn
local leaving: { Card } = {} -- walked away from, still on their way out

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function tierColor(tier: number): Color3
	local glow = Tiers.get(tier).glow
	return Color3.fromRGB(glow[1], glow[2], glow[3])
end

local function tinted(said: string, color: Color3): string
	return `<font color="#{color:ToHex()}">{said}</font>`
end

local function close()
	if open then
		open.root.Interactable = false
		table.insert(leaving, open)
		Leaderboard.tuck(false, "upgrade")
		open = nil
	end
end

-- a press: refused with the sum still missing, or sent
local function spend(price: number, act: () -> ())
	if not open or os.clock() - open.since < ARM or not state then
		return
	end
	if state.coins < price then
		Hud.toast("You need", "warn", { kind = "broke", amount = math.ceil(price - state.coins) })
		return
	end
	Fx.play("bought")
	PromptBody.punch(open.body)
	act()
end

-- a toy machine -----------------------------------------------------------------------------------

local function bonus(tier: number, stage: number): string
	return `+{math.round((Pool.pay(Economy, tier, stage) - 1) * 100)}%`
end

-- the better odds: a new machine is about its own rarity, a stage about the one above
local function odds(stop: any, tier: number, stage: number): Row
	local rarity = math.min(if stop.tier > tier then stop.tier else stop.tier + 1, #Rarity.Order)
	-- both sides of the arrow read the same way: percents, or counts when either is rarer than 1 in 100
	local now, after = ClawPath.atLeast(state, tier, stage, rarity), ClawPath.atLeast(state, stop.tier, stop.stage, rarity)
	local say = if math.min(now, after) < 0.01 then Pool.oneIn else Pool.said
	local name = Rarity.Order[rarity] .. (if rarity < #Rarity.Order then "+" else "")
	return { name = name, now = say(now), next = say(after) }
end

-- what a machine's next step changes
local function gains(id: string, stop: any, tier: number, stage: number): { Row }
	if tier < 1 then
		return { { name = "Toys", now = "1" }, { name = "Paid with", now = "Fuses" } }
	end
	local rows: { Row } = { odds(stop, tier, stage) }
	if stop.tier > tier then
		if id == "claw" then
			table.insert(rows, { name = "Toy value", now = Ui.number(ClawPath.worth(tier, stage)), next = Ui.number(ClawPath.worth(stop.tier, stop.stage)), unit = "coins" })
			table.insert(rows, { name = "Play cost", now = Ui.number(Pool.price(Economy, tier, stage)),
				next = Ui.number(Pool.price(Economy, stop.tier, stop.stage)), unit = "coins", cost = true })
		end
		return rows
	end
	local now, after = bonus(tier, stage), bonus(stop.tier, stop.stage)
	if now ~= after then
		table.insert(rows, { name = "Toys pay", now = now, next = after, unit = "coins" })
	end
	if id == "claw" then
		-- how far off a toy's middle still counts toward Clean and Mint
		table.insert(rows, { name = "Center spot", now = string.format("x%.2f", Claw.reachOf(Economy, tier, stage)), next = string.format("x%.2f", Claw.reachOf(Economy, stop.tier, stop.stage)) })
	end
	if id == "drop" then
		table.insert(rows, { name = "Gold pegs", now = tostring(Drop.litPegs(Economy, stage)), next = tostring(Drop.litPegs(Economy, stop.stage)) })
	end
	return rows
end

local STAGES = { "I", "II", "III" }
local function stageTag(tier: number, stage: number): Tag.Spec
	local spec = Tag.rarity(Rarity.Order[tier])
	spec.value = STAGES[stage]
	return spec
end

local function machineFacts(id: string): Facts?
	local machine = ClawPath.Machines[id]
	local path, reach = machine.path(state), machine.reach(state)
	local tier, stage = machine.here(state)
	if tier < machine.first then
		return nil -- the Toy Cannon before its button has built it
	end
	local stop = path[1]
	local first = machine.first
	local stages = #Economy.StageValue
	local at = (tier - first) * stages + stage
	local function send_(index: number)
		return function()
			send(machine.buys, index)
		end
	end
	local facts: Facts = {
		title = if id == "claw" then "CLAW MACHINE" else machine.title,
		icon = PromptStyles.Presets[ToyMachines.get(id).style].icon,
		rim = colorOf(Rarity.Order[tier]),
		now = stageTag(tier, stage),
		after = if stop then stageTag(stop.tier, stop.stage) else nil,
		rows = if stop then gains(id, stop, tier, stage) else {},
		at = at, steps = (#Rarity.Order - first + 1) * stages,
		note = if stop then nil else machine.ended(state),
	}
	if stop then
		facts.buy = { label = "UPGRADE", price = stop.total, ready = state.coins >= stop.total, act = send_(stop.index) }
		if reach and reach.index ~= stop.index then
			facts.max = { label = `MAX +{reach.index - stop.index + 1}`, price = reach.total, ready = true, act = send_(reach.index) }
		end
	end
	return facts
end

-- a gear stand ------------------------------------------------------------------------------------

local function levelTag(id: string, level: number): Tag.Spec
	local tier = GearInfo.tier(id, level)
	return { tag = "tier", text = Tiers.get(tier).name, value = `LV {level}`, color = tierColor(tier) }
end

local function gearFacts(id: string): Facts?
	local upgrade = state.upgrades and state.upgrades[id]
	if not upgrade then
		return nil
	end
	local level, cost = upgrade.level, (Economy.Upgrades :: any)[id].cost
	local max = #cost
	local tier = GearInfo.tier(id, level)
	local step: Rules.Step = { level = level, max = max, set = function() end, cost = function(at)
		return Rules.gearCost(state, Economy, id, at)
	end }
	local price = step.cost(level)
	local rows: { Row } = Upgrades.gearRows(id, level, state)
	if id == "buyer" or id == "core" then
		rows[1].unit = "coins" -- what parts and Cores sell for
	end
	for _, one in rows do -- the bag's picture says "parts"
		if string.find(one.now, " parts$") then
			one.unit, one.now, one.next = "bag", string.gsub(one.now, " parts$", ""), one.next and string.gsub(one.next, " parts$", "")
		end
	end
	local facts: Facts = {
		title = string.upper(GearInfo.name(id, level)),
		icon = if id == "bag" then Icons.bag(level + 1) else GearInfo.List[id].icon,
		rim = tierColor(tier),
		now = levelTag(id, level),
		after = if price then levelTag(id, level + 1) else nil,
		rows = rows,
		at = level, steps = max,
		note = if price then nil else "Fully upgraded!",
	}
	if price then
		facts.buy = { label = "UPGRADE", price = price, ready = state.coins >= price, act = function()
			send("buy", { id = id })
		end }
		local count, total = Rules.reach(state.coins, step, "all")
		if count > 1 and total then
			facts.max = { label = `MAX +{count}`, price = total, ready = true, act = function()
				send("buy", { id = id, all = true })
			end }
		end
	end
	return facts
end

-- the dice stand: E buys the next kind, R one more die
local function diceFacts(): Facts
	local set = Rules.diceSet(state)
	local kind = DiceKinds.get(set.worn)
	local function rgb(of: any): Color3
		return Color3.fromRGB(of.color[1], of.color[2], of.color[3]):Lerp(C.text, 0.15)
	end
	local function press(what: string, label: string, message: string): Press?
		local price = Rules.diceCost(state, Economy, what)
		return if price then { label = label, price = price, ready = state.coins >= price, act = function()
			send(message)
		end } else nil
	end
	local better, more = press("kind", "BETTER DICE", "buyDice"), press("slot", "ONE MORE DIE", "buyDie")
	local after = table.clone(set)
	if better then
		after.kind += 1
	elseif more then
		after.count += 1
	end
	local following = if better then DiceKinds.get(set.kind + 1) else nil
	return {
		title = `YOU ROLL {set.count} DICE`,
		icon = GearInfo.List.dice.icon,
		rim = rgb(kind),
		now = { tag = "tier", text = string.upper(kind.name), color = rgb(kind) },
		after = if following then { tag = "tier", text = string.upper(following.name), color = rgb(following) } else nil,
		rows = Upgrades.diceRows(set, after),
		at = set.kind, steps = #DiceKinds.List,
		buy = better or more, max = if better then more else nil,
		note = if better or more then nil else "The best dice there are!",
	}
end

-- a worker's smash zone: whoever works there, the i-th of the crew (as server/Crew places them)
local LEVELED = { "pay", "power" } -- the two that grow most with a level (shared/Workers)
local function workerFacts(zone: number): Facts?
	local member = Workers.crew(state)[zone]
	if not member then
		return nil
	end
	local uid, worker = member.id, member.worker
	local level, max = worker.level, Workers.MaxLevel
	local step = Workers.step(state, uid)
	local price = step.cost(level)
	local now: any = Workers.stats(worker)
	local after: any = if price then Workers.stats(setmetatable({ level = level + 1 }, { __index = worker }) :: any) else nil
	local rows: { Row } = {}
	for _, stat in LEVELED do
		table.insert(rows, { name = Workers.StatInfo[stat].name, now = WorkerCard.times(now[stat]),
			next = if after then WorkerCard.times(after[stat]) else nil, unit = if stat == "pay" then "coins" else nil })
	end
	local function tag(at: number): Tag.Spec
		local tier = Tiers.of(at, max)
		return { tag = "tier", text = Tiers.get(tier).name, value = `LV {at}`, color = tierColor(tier) }
	end
	local facts: Facts = {
		title = string.upper(worker.name),
		icon = "up",
		worker = worker,
		rim = WorkerCard.color(worker.kind),
		now = tag(level),
		after = if price then tag(level + 1) else nil,
		rows = rows,
		at = level, steps = max,
		note = if price then nil else "Max level!",
	}
	if price then
		facts.buy = { label = "LEVEL UP", price = price, ready = state.coins >= price, act = function()
			send("trainWorker", uid)
		end }
		local count, total = Rules.reach(state.coins, step, "all")
		if count > 1 and total then
			facts.max = { label = `MAX +{count}`, price = total, ready = true, act = function()
				send("trainWorker", { id = uid, all = true })
			end }
		end
	end
	return facts
end

local function facts(id: string): Facts?
	local zone = tonumber(string.match(id, "^worker:(%d+)$"))
	if zone then
		return workerFacts(zone)
	end
	local gear = string.match(id, "^gear:(.+)$")
	if gear == "dice" then
		return diceFacts()
	end
	return if gear then gearFacts(gear) else machineFacts(id)
end

-- drawing -----------------------------------------------------------------------------------------
-- The shared look of every card at a thing (CardKit): its picture on a starburst, its name on a color band. Labels for what it is,
-- and buttons with the price on a plate and the key beside them. Everything sits on one middle line, and
-- each part returns where the next one goes, so a missing part leaves no hole.

local function text(parent: Instance, name: string, said: string, at: UDim2, size: UDim2, letters: number, color: Color3, font: Font,
	stroke: number): TextLabel
	local label = Ui.text({ Name = name, Position = at, Size = size, TextColor3 = color, FontFace = font, TextSize = letters, RichText = true,
		TextScaled = true, TextWrapped = false, Text = said, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if font == Theme.Fonts.value then Ui.valueSize(letters) else letters, Parent = label })
	Theme.outline(label, nil, stroke)
	return label
end

local function row(parent: Instance, name: string, x: number, y: number, width: number, height: number, gap: number): Frame
	local made = Ui.clear({ Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap), Parent = made })
	return made
end

type Sizes = { w: number, pad: number, art: number, hang: number, title: number, tag: number, word: number, plate: number, small: number, value: number,
	button: number, action: number, gap: number }

-- a row of blocks getting shorter, pointing right
local function arrow(parent: Instance, block: number, color: Color3, order: number)
	local made = Ui.clear({ Name = "Arrow", Size = UDim2.fromOffset(block * 5, block * 6), LayoutOrder = order, Parent = parent })
	for i = 1, 5 do
		local tall = block * (7 - i)
		Ui.box({ Position = UDim2.new(0, (i - 1) * block, 0.5, -tall / 2), Size = UDim2.fromOffset(block, tall), BackgroundColor3 = color, Parent = made }, 0)
	end
end

-- what it is, and what it becomes: two whole labels with an arrow of blocks between them
local function hero(body: Instance, card: Facts, x: number, y: number, width: number, size: Sizes): number
	local line = row(body, "Step", x, y, width, size.tag, 10)
	Tag.new(line, card.now, size.word, size.tag).LayoutOrder = 1
	if card.after then
		arrow(line, 3, C.text, 2)
		Tag.new(line, card.after, size.word, size.tag).LayoutOrder = 3
	end
	return y + size.tag
end

-- what you get: a bordered line for each number, its name on a colored plate and the values beside it,
-- the one you have small and quiet, the one you get big and bright
local function gets(body: Instance, card: Facts, x: number, y: number, width: number, size: Sizes): number
	for i, one in card.rows do
		if i > 1 then
			y += size.gap - 3
		end
		local color = if one.cost then C.orange elseif one.unit == "coins" then C.gold elseif one.unit == "bag" then C.blue else C.green
		local line = Ui.box({ Name = "Get" .. i, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, size.plate),
			BackgroundColor3 = C.well:Lerp(color, 0.07), Parent = body }, 9)
		local named = math.floor(width * 0.4)
		local plate = Ui.box({ Name = "Plate", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(0, named, 1, -6), BackgroundColor3 = C.text, Parent = line }, 4)
		Theme.gradient(plate, { color:Lerp(C.ink, 0.12), color:Lerp(C.ink, 0.45) })
		Ui.box({ Name = "Edge", Position = UDim2.fromOffset(named + 3, 3), Size = UDim2.new(0, 3, 1, -6), BackgroundColor3 = color, Parent = line }, 0)
		Ui.rim(line, color)
		local name = text(line, "Name", string.upper(one.name), UDim2.fromOffset(9, 3), UDim2.new(0, named - 11, 1, -6), size.small, C.text, Theme.Fonts.button, 0.13)
		name.ZIndex = 3

		-- both values and their coins on one middle line, smaller when the numbers are long
		local left = named + 8
		local room = width - left - 8
		local letters = #one.now + (if one.next then #one.next * 1.25 else 0)
		local fixed = if one.next then 40 else 0
		local pictures = if one.unit then (if one.next then 2.6 else 1.3) else 0
		local big = math.min(size.value, math.floor((room - fixed) / (letters * 0.44 + pictures)))
		local values = row(line, "Values", left, 0, room, size.plate, 9)
		values.ZIndex = 3
		local function value(said: string, letterSize: number, tint: Color3, order: number, name: string)
			local slot = Ui.clear({ Name = name, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = values })
			local _, _, label = Amount.new(slot, { unit = one.unit or "", text = said, size = letterSize, icon = letterSize, color = tint,
				outline = 0.12, props = { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X } })
			return label
		end
		if one.next then
			value(one.now, math.floor(big * 0.8), C.soft, 1, "Now")
			arrow(values, 2, color, 2)
		end
		local after = value(one.next or one.now, big, C.text, 3, "Next")
		Theme.gradient(after, { color:Lerp(C.text, 0.75), color })
		y += size.plate
	end
	return y
end

-- a button with its price on a plate at the far end, and beside it the key that does the same
local function button(body: Instance, name: string, face: string, press: Press, x: number, y: number, width: number, size: Sizes, key: string?,
	codes: { Enum.KeyCode }): () -> ()
	local cap = if key then size.button - 4 else 0
	local wide = width - (if key then cap + 12 else 0)
	local made: Ui.Button
	local function act()
		if state and state.coins < press.price then
			Anim.shake(made.body)
		end
		spend(press.price, press.act)
	end
	made = Ui.button({ parent = body, face = if press.ready then face else "grey", text = press.label, size = UDim2.fromOffset(wide, size.button),
		position = UDim2.fromOffset(x, y), textSize = size.action, glow = press.ready }, act)
	made.root.Name = name
	local cost = math.min(150, math.floor(wide * 0.45))
	made.label.Position, made.label.Size = UDim2.fromOffset(8, 0), UDim2.new(1, -cost - 20, 1, -5)
	made.label.TextScaled = true
	Ui.make("UITextSizeConstraint", { MaxTextSize = size.action, Parent = made.label })
	local plate, rim = Tag.price({ Name = "Cost", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.new(0, cost, 1, -19),
		ZIndex = 2, Parent = made.body })
	rim(if press.ready then nil else Theme.Faces.grey[1])
	-- a price in the millions is written smaller, so it stays on its plate
	local price = Ui.short(press.price)
	local letters = math.min(math.floor(size.button * 0.44), math.floor((cost - 36) / (#price * 0.46)))
	local amount, _, value = Amount.new(plate, { unit = "coins", text = price, size = letters, icon = letters + 3,
		color = if press.ready then C.green else C.text, align = Enum.HorizontalAlignment.Center, outline = 0.1 })
	amount.ZIndex, value.ZIndex = 3, 3
	if key then
		local drawn = KeyCap.new({ parent = body, text = key, kind = Device.current(), size = cap,
			accent = Theme.Faces[if press.ready then face else "grey"][3], anchor = Vector2.new(1, 0.5),
			position = UDim2.fromOffset(x + width, y + size.button / 2), zIndex = 3 })
		drawn.root.Name = name .. "Key"
		drawn.bind(codes)
	end
	return act
end

local FULL: Sizes = { w = 440, pad = 18, art = 92, hang = 38, title = 28, tag = 36, word = 18, plate = 48, small = 26, value = 28, button = 54, action = 27, gap = 13 }
local LONG: Sizes = { w = 440, pad = 18, art = 92, hang = 38, title = 28, tag = 36, word = 18, plate = 40, small = 25, value = 26, button = 47, action = 26, gap = 9 } -- three lines or more still fit between the coins and the player list
local SMALL: Sizes = { w = 600, pad = 12, art = 70, hang = 28, title = 24, tag = 34, word = 16, plate = 40, small = 23, value = 24, button = 48, action = 24, gap = 9 }
local SAVING = 44 -- the bar under a price out of reach, and the gap over it
local LEFT = 350 -- a phone's card: the words' width, with the buttons right of them

-- how far the coins are, while they are short: moved in place, because they change all the time
local function saving()
	local bar, price = open and open.saving, open and open.price
	if bar and price then
		bar.set(state.coins / price)
		bar.label.Text = `NEED {Ui.short(math.max(0, math.ceil(price - state.coins)))} MORE`
	end
end

local function draw()
	local card = open
	if not card or not state then
		return
	end
	local device = Device.current()
	if not stale and card.drawn and card.device == device then
		return -- working the odds out every frame made it stutter
	end
	stale, card.device = false, device
	local said = facts(card.id)
	if not said then
		return
	end
	local buy, max = said.buy, said.max
	local who = said.worker
	local key = `{who and who.kind} {who and who.look} {said.title} {said.at} {buy and buy.price} {buy and buy.ready} {max and max.label} {max and max.price} {device} {said.note}`
	for _, one in said.rows do
		key ..= ` {one.now} {one.next}`
	end
	if card.drawn == key then
		saving()
		return
	end
	card.drawn, card.max, card.saving, card.price = key, nil, nil, nil

	local root = card.root
	local holder = card.body.card
	local old = holder:FindFirstChild("Face")
	if old then
		old:Destroy()
	end
	local size = if card.compact then SMALL elseif #said.rows > 2 then LONG else FULL
	local pad = size.pad
	local width = if card.compact then LEFT else size.w - pad * 2
	local body = Ui.box({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = CardKit.body(said.rim), ZIndex = 2, Parent = holder }, 9)
	for _, part in card.tail do
		part.BackgroundColor3 = said.rim
	end
	Ui.rim(body, said.rim)
	Theme.glow(body, said.rim, 24, 0.35)

	-- its picture, leaning out of the corner over the header, its name, and how many steps are done at the header's end
	local high = size.title + 16
	local band = CardKit.band(body, high)
	band.paint(said.rim)
	local side = size.title * 2 + 10
	band.label.Position = UDim2.fromOffset(side + 18, 4)
	band.label.Size = UDim2.fromOffset(size.w - side * 2 - 36, high - 9)
	band.label.TextXAlignment = Enum.TextXAlignment.Center
	band.label.Text = said.title
	local count = Tag.new(body, { tag = "plain", text = `{said.at}/{said.steps}`, icon = "up", color = said.rim:Lerp(C.ink, 0.35) },
		math.floor(size.title * 0.66), high - 12)
	count:FindFirstChild("Word", true).Name = "Steps"
	count.Name, count.AnchorPoint, count.Position, count.ZIndex = "Count", Vector2.new(1, 0), UDim2.fromOffset(size.w - 10, 7), 4
	local art = CardKit.art(body, -size.hang, -12, size.art, size.art)
	art.root.Rotation = -6
	art.well.Size = UDim2.fromScale(1, 1)
	art.paint(CardKit.faces(said.rim))
	if said.worker then
		WorkerCard.portrait(art.well, said.worker, false).ZIndex = 5
	else
		local picture = Icons.new(said.icon, math.floor(size.art * 0.74), art.well)
		picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 5
	end
	card.art = art

	local start = high + 13
	local y = hero(body, said, pad, start, width, size)
	y = math.max(y, size.art)
	if #said.rows > 0 then
		y = gets(body, said, pad, y + size.gap, width, size)
	end

	-- the buttons: under the rest, or on a phone right of it and level with its middle
	local x, wide = pad, width
	local tall = if not buy then 36 else size.button + (if max then size.button + 10 else 0) + (if buy.ready then 0 else SAVING)
	local height
	if card.compact then
		x = pad + width + 16
		wide = size.w - x - pad
		height = math.max(y, start + tall) + pad
		y = start + math.floor((height - pad - start - tall) / 2)
	else
		y += size.gap + 3
		height = y + tall + pad
	end
	if buy then
		local keys = if card.compact or device == "touch" then {} elseif device == "pad" then { "X", "Y" } else { "E", "R" }
		button(body, "Buy", "lime", buy, x, y, wide, size, keys[1], { Enum.KeyCode.E, Enum.KeyCode.ButtonX })
		y += size.button
		if not buy.ready then
			local bar, set = Ui.bar(body, UDim2.fromOffset(x + 4, y + 12), UDim2.fromOffset(wide - 8, SAVING - 12), "yellow")
			bar.Name = "Saving"
			local label = text(bar, "ToGo", "", UDim2.new(), UDim2.fromScale(1, 1), 25, C.text, Theme.Fonts.value, 0.15)
			label.ZIndex = 5
			card.saving, card.price = { set = set, label = label }, buy.price
			saving()
			y += SAVING
		end
		if max then
			card.max = button(body, "Max", "violet", max, x, y + 10, wide, size, keys[2], { MAX_KEY, MAX_PAD })
			y += size.button + 10
		end
	elseif said.note then
		local note = text(body, "Note", said.note, UDim2.fromOffset(x, y), UDim2.fromOffset(wide, tall), size.action - 6, C.green, Theme.Fonts.name, 0.1)
		note.TextWrapped = true
		y += tall
	end

	root.Size = UDim2.fromOffset(size.w, height)
	holder.Size = root.Size
end

-- when to show it ----------------------------------------------------------------------------------

function UpgradeCard.setState(s: any)
	state, stale = s, true
end

-- what the card up now is for ("claw", "gear:magnet"), if one is
function UpgradeCard.open(): string?
	return open and open.id
end

local function positionOf(prompt: ProximityPrompt): Vector3?
	local part = prompt.Parent
	return if part and part:IsA("BasePart") then part.Position else nil
end

-- the prompt in reach that the player stands nearest
local function wanted(): ProximityPrompt?
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, distance = nil, math.huge
	for prompt in near do
		local at = positionOf(prompt)
		if at and body then
			local d = (at - body.Position).Magnitude
			if d < distance then
				best, distance = prompt, d
			end
		end
	end
	return best
end

local function point(card: Card, side: string, along: number?)
	local at = math.round((along or 0) / 2) * 2
	local key = `{side} {at}`
	if card.faced ~= key then
		card.faced = key
		PromptBody.point(card.body.card, side, at)
	end
end

-- Beside the thing with its pointer on it. The billboard hangs at the thing and faces the camera, so the card
-- moves with the world as the machines' own prompts do; here it only picks its side, the one with more room that
-- leaves the player in sight, and stays off the screen's edges, the menu buttons, the coins and the hotbar.
local function place(card: Card, dt: number)
	local camera = Workspace.CurrentCamera
	local at = positionOf(card.prompt)
	local _, _, scaler = Hud.stage()
	if not camera or not at then
		return
	end
	local zoom = scaler.Scale
	local screen = camera.ViewportSize / zoom
	local eye = camera.CFrame
	local function on(spot: Vector3): Vector2?
		local seen = camera:WorldToViewportPoint(spot)
		return if seen.Z > 0 then Vector2.new(seen.X, seen.Y) / zoom else nil
	end
	local size = card.root.Size
	local half, tall = size.X.Offset / 2, size.Y.Offset
	local aim = at + Vector3.new(0, RISE, 0)
	if card.compact then
		local seen = on(aim)
		point(card, "up", math.clamp((if seen then seen.X else screen.X / 2) - screen.X / 2, 40 - half, half - 40))
		return
	end
	local gui, scale = card.gui, card.scale
	if not gui or not scale then
		return
	end
	local right = eye.RightVector
	local character = Players.LocalPlayer.Character
	local me = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = me and on(me.Position)
	local least, most = Hud.menuEdge() + EDGE, screen.X - EDGE
	-- where the card's middle would be on a side
	local function middle(side: number): number?
		local edge = on(aim + right * (card.reach * side))
		return if edge then edge.X + side * (half + TAIL) else nil
	end
	local function cost(side: number): number
		local x = middle(side)
		if not x then
			return 0
		end
		local off = math.max(0, least - (x - half)) + math.max(0, x + half - most)
		local hides = if body then math.max(0, math.min(x + half, body.X + BODY) - math.max(x - half, body.X - BODY)) else 0
		return off + hides
	end
	local first = card.side == 0
	if first then
		card.side = if cost(-1) < cost(1) then -1 else 1
		card.turned = card.side
	elseif cost(-card.side) + STAY < cost(card.side) then
		card.side = -card.side
	end
	card.turned += (card.side - card.turned) * (1 - math.exp(-14 * dt))
	if math.abs(card.side - card.turned) < 0.01 then
		card.turned = card.side
	end
	point(card, if card.turned > 0 then "left" else "right", -tall * 0.12) -- level with the stage, over the player's shoulder

	-- the push that keeps it on the screen, on top of where the billboard puts it
	local x, y = card.turned * (half + TAIL), 0
	local seen = on(aim + right * (card.reach * card.turned))
	if seen then
		local free = seen.X + x
		-- left of the counts and the boost cards, not under them
		local kept = math.clamp(free, least + half, math.max(least + half, math.min(most, screen.X - Hud.purseEdge()) - half))
		local top = EDGE -- it bobs
		x += kept - free
		-- over the hotbar, and over the player list, which folds to its header when the card needs its place
		local bottom = screen.Y - 100
		local wide, high, folded = Leaderboard.reach()
		if kept + half > screen.X - wide then
			bottom = math.min(bottom, screen.Y - folded - 8)
			if card == open and math.clamp(seen.Y + tall / 2, top + tall, math.max(top + tall, bottom)) > screen.Y - high - 8 then
				Leaderboard.tuck(true, "upgrade")
			end
		end
		y = math.clamp(seen.Y, top + tall / 2, math.max(top + tall / 2, bottom - tall / 2)) - seen.Y
	end
	-- a push glides too, or the card would twitch as it meets an edge
	local follow = if first then 1 else 1 - math.exp(-18 * dt)
	card.x += (x - card.x) * follow
	card.y += (y - card.y) * follow
	gui.StudsOffset = Vector3.new(card.reach * card.turned, 0, 0)
	scale.Scale = zoom
	-- Roblox leaves out every piece that lies wholly outside the billboard, even when it does not clip. The card is
	-- drawn at the screen's scale and pushed sideways, so on a big screen its right end was out: no keys, no count
	local across = (math.abs(card.x) + half + SPARE) * 2 * zoom
	local down = (math.abs(card.y) + tall / 2 + SPARE) * 2 * zoom
	local held = gui.Size
	if held.X.Offset < across or held.Y.Offset < down then
		gui.Size = UDim2.fromOffset(math.max(held.X.Offset, math.ceil(across / 200) * 200), math.max(held.Y.Offset, math.ceil(down / 200) * 200))
	end
end

local function make(id: string, prompt: ProximityPrompt): Card
	local parent, compact = Hud.stage()
	local gui: BillboardGui?, scale: UIScale? = nil, nil
	local width = if compact then SMALL.w else FULL.w
	if not compact then
		-- it lives in PlayerGui like every prompt: buttons take input there
		gui = Ui.make("BillboardGui", { Name = "UpgradeCardGui", Adornee = prompt.Parent, Size = UDim2.fromOffset(width * 2.6, 900),
			StudsOffsetWorldSpace = Vector3.new(0, RISE, 0), AlwaysOnTop = true, LightInfluence = 0, Active = true, ResetOnSpawn = false,
			ClipsDescendants = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	end
	local root = Ui.clear({ Name = "UpgradeCard", AnchorPoint = Vector2.new(0.5, if compact then 1 else 0.5),
		Position = if compact then UDim2.new(0.5, 0, 1, -66) else UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, 200), ZIndex = 8, Parent = gui or parent })
	if gui then
		scale = Ui.make("UIScale", { Parent = root })
	end
	local holder = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = root.Size, Parent = root })
	return { id = id, prompt = prompt, root = root, body = PromptBody.new(holder, C.text), tail = PromptBody.tail(holder, C.text),
		compact = compact, since = os.clock(), gui = gui, scale = scale,
		reach = if string.sub(id, 1, 5) == "gear:" then GEAR elseif string.sub(id, 1, 7) == "worker:" then ZONE else STAND,
		side = 0, turned = 0, x = 0, y = 0 }
end

-- walked back before it was gone: the same card turns round, instead of a second one over it
local function back(id: string, prompt: ProximityPrompt): Card?
	local compact = select(2, Hud.stage())
	for i, card in leaving do
		if card.id == id and card.prompt == prompt and card.compact == compact then
			table.remove(leaving, i)
			card.root.Interactable, card.since = true, os.clock()
			stale = true
			return card
		end
	end
	return nil
end

-- the same for a phone's card, which lies on the screen itself
function UpgradeCard.covers(from: Vector2, to: Vector2): boolean
	local card = open
	local home = card and card.compact and card.root.Parent :: any
	if not card or not home then
		return false
	end
	local at, size = card.root.AbsolutePosition - home.AbsolutePosition, card.root.AbsoluteSize
	return at.X < to.X and at.X + size.X > from.X and at.Y < to.Y and at.Y + size.Y > from.Y
end

function UpgradeCard.update(dt: number)
	local prompt = wanted()
	local id = prompt and prompt:GetAttribute("UpgradeCard")
	local shown = prompt ~= nil and Hud.free() and not Hud.isPanelOpen() and not Panorama.active() and not Prompts.quiet()
	if not shown or (open and open.id ~= id) then
		close()
	end
	for i = #leaving, 1, -1 do
		local card = leaving[i]
		place(card, dt)
		PromptBody.step(card.body, dt, false, card.x, card.y)
		if card.body.open <= 0 then
			(card.gui or card.root):Destroy()
			table.remove(leaving, i)
		end
	end
	if shown and prompt then
		if not open then
			open = back(id :: any, prompt) or make(id :: any, prompt)
		end
		draw()
		local card = open :: Card
		place(card, dt)
		PromptBody.step(card.body, dt, true, card.x, card.y)
		if card.art and not Anim.reduced() then
			card.art.spin(card.body.age)
		end
	end
	Hud.guideAside(open ~= nil)
	Prompts.setCarded(if open then open.prompt else nil)
end

function UpgradeCard.init(sender: (string, any?) -> ())
	send = sender
	ProximityPromptService.PromptShown:Connect(function(prompt)
		-- only one's own things offer a card
		if prompt:GetAttribute("UpgradeCard") and prompt.Enabled and Prompts.mine(prompt) then
			near[prompt] = true
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		near[prompt] = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		-- E or X buys one step
		if open and prompt:GetAttribute("UpgradeCard") == open.id then
			local said = facts(open.id)
			if said and said.buy then
				spend(said.buy.price, said.buy.act)
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or UserInputService:GetFocusedTextBox() or not open then
			return
		end
		if (input.KeyCode == MAX_KEY or input.KeyCode == MAX_PAD) and open.max then
			open.max()
		end
	end)
end

return UpgradeCard
