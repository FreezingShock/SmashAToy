-- The card that upgrades whatever the player walks up to: the claw machine, Toy Drop, the Toy Cannon
-- and every gear stand by the workbench. The thing's own prompts (attribute UpgradeCard) say it is in
-- reach, and Prompts leaves them to this. One layout for all of them, beside the thing on a computer
-- and along the bottom on a phone, moving as every prompt does (PromptBody): what it is and what the next step makes it, what you get for it,
-- how many of its steps are done, and two buttons, one step and as many as the coins reach.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local Pool = require(Shared:WaitForChild("Pool"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tiers = require(Shared:WaitForChild("Tiers"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local ClawPath = require(script.Parent.ClawPath)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local KeyCap = require(script.Parent.KeyCap)
local Panorama = require(script.Parent.Panorama)
local PromptBody = require(script.Parent.PromptBody)
local Prompts = require(script.Parent.Prompts)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Upgrades = require(script.Parent.Upgrades)
local C = Theme.Colors

local UpgradeCard = {}

-- a tap this soon after the card opens is ignored: walking up must not spend coins
local ARM = 0.4
local TAIL = 26 -- how far over the thing the card floats, for its pointer
local ROOM, HEAD = 70, 90 -- kept clear at each side of the player, and above their middle
local MAX_KEY, MAX_PAD = Enum.KeyCode.R, Enum.KeyCode.ButtonY

type Row = { name: string, now: string, next: string?, unit: string?, cost: boolean? }
-- `unit`: "coins" or "bag", the picture each value wears (Amount); `cost`: more of it is no gain
type Press = { label: string, price: number, ready: boolean, act: () -> () }
-- everything a card says; `facts` below builds it from the save
type Facts = {
	title: string,
	rim: Color3,
	now: Tag.Spec, -- what it is
	after: Tag.Spec?, -- and what it becomes
	rows: { Row },
	at: number, -- how many of all its steps are done
	steps: number,
	note: string?, -- instead of the buttons, when there is nothing to buy
	buy: Press?,
	max: Press?,
}

local send: (string, any?) -> () = function() end
local state: any = nil
local near: { [ProximityPrompt]: boolean } = {} -- offered by Roblox: in reach
-- a card on the screen: `root` stands at the thing, and `body` moves in it as every prompt does (PromptBody)
type Card = { id: string, prompt: ProximityPrompt, root: Frame, body: PromptBody.Body, tail: { Frame }, style: PromptStyles.Style, compact: boolean,
	since: number, drawn: string?, max: (() -> ())?, saving: { set: (number) -> (), label: TextLabel }?, price: number?,
	aside: boolean, slid: number } -- beside the player instead of over the thing, and how far it has slid there, 0 to 1
local open: Card? = nil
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
		open = nil
	end
end

-- a press: refused with the sum still missing, or sent
local function spend(price: number, act: () -> ())
	if not open or os.clock() - open.since < ARM or not state then
		return
	end
	if state.coins < price then
		Hud.toast("This upgrade still needs", "warn", { kind = "broke", amount = math.ceil(price - state.coins) })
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

-- the chance of `rarity` or better from a machine of a level, 0 to 1
local function atLeast(tier: number, stage: number, rarity: number): number
	local sum = 0
	for i, percent in Pool.odds(Economy, tier, stage, { luck = state ~= nil and state.luck ~= nil and state.luck.other > 1 }) do
		sum += if i >= rarity then percent else 0
	end
	return sum / 100
end

-- the better odds: a new machine is about its own rarity, a stage about the one above
local function odds(stop: any, tier: number, stage: number): Row
	local rarity = math.min(if stop.tier > tier then stop.tier else stop.tier + 1, #Rarity.Order)
	-- both sides of the arrow read the same way: percents, or counts when either is rarer than 1 in 100
	local now, after = atLeast(tier, stage, rarity), atLeast(stop.tier, stop.stage, rarity)
	local say = if math.min(now, after) < 0.01 then Pool.oneIn else Pool.said
	local name = Rarity.Order[rarity] .. (if rarity < #Rarity.Order then " or up" else "")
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
			local function worth(at: number, level: number): string
				return Ui.number(math.floor(Economy.ToyTiers[at].value * Pool.pay(Economy, at, level) + 0.5))
			end
			table.insert(rows, { name = "Toy value", now = worth(tier, stage), next = worth(stop.tier, stop.stage), unit = "coins" })
			table.insert(rows, { name = "Coin cost", now = Ui.number(Pool.price(Economy, tier, stage)),
				next = Ui.number(Pool.price(Economy, stop.tier, stop.stage)), unit = "coins", cost = true })
		end
		return rows
	end
	local now, after = bonus(tier, stage), bonus(stop.tier, stop.stage)
	if now ~= after then
		table.insert(rows, { name = "Toys pay", now = now, next = after, unit = "coins" })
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

local function machineFacts(id: string): Facts
	local machine = ClawPath.Machines[id]
	local path, reach = machine.path(state), machine.reach(state)
	local tier, stage = machine.here(state)
	if id == "cannon" and state.cannonTier == 0 then
		tier, stage = 0, 0 -- under its cover
	end
	local stop = path[1]
	local first = machine.first
	local stages = #Economy.StageValue
	local at = if tier < first then 0 else (tier - first) * stages + stage
	local function send_(index: number)
		return function()
			send(machine.buys, index)
		end
	end
	local facts: Facts = {
		title = if id == "claw" then "CLAW MACHINE" else machine.title,
		rim = if tier < 1 then machine.rim else colorOf(Rarity.Order[tier]),
		now = if tier < 1 then { tag = "plain", text = "Not built" } else stageTag(tier, stage),
		after = if stop then stageTag(stop.tier, stop.stage) else nil,
		rows = if stop then gains(id, stop, tier, stage) else {},
		at = at, steps = (#Rarity.Order - first + 1) * stages,
		note = if stop then nil else machine.ended(state),
	}
	if stop then
		facts.buy = { label = if tier < 1 then "BUILD" else "UPGRADE", price = stop.total, ready = state.coins >= stop.total, act = send_(stop.index) }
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

local function facts(id: string): Facts?
	local gear = string.match(id, "^gear:(.+)$")
	return if gear then gearFacts(gear) else machineFacts(id)
end

-- drawing -----------------------------------------------------------------------------------------
-- The prompt cards' format without the picture: their dark plate and stepped rim, labels for what it is,
-- and buttons with the price on a plate and the key beside them. Everything sits on one middle line, and
-- each part returns where the next one goes, so a missing part leaves no hole.

local function padInHand(): boolean
	local last = UserInputService:GetLastInputType() :: any
	return last ~= nil and string.match(last.Name, "^Gamepad") ~= nil
end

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

type Sizes = { w: number, pad: number, title: number, tag: number, word: number, plate: number, small: number, value: number,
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
	local plate = Ui.box({ Name = "Cost", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.new(0, cost, 1, -19),
		BackgroundColor3 = C.well, ZIndex = 2, Parent = made.body }, 6)
	-- a price in the millions is written smaller, so it stays on its plate
	local price = Ui.number(press.price)
	local letters = math.min(math.floor(size.button * 0.44), math.floor((cost - 36) / (#price * 0.46)))
	local amount, _, value = Amount.new(plate, { unit = "coins", text = price, size = letters, icon = letters + 3,
		color = if press.ready then C.green else C.text, align = Enum.HorizontalAlignment.Center, outline = 0.1 })
	amount.ZIndex, value.ZIndex = 3, 3
	if key then
		local drawn = KeyCap.new({ parent = body, text = key, kind = if padInHand() then "pad" else "key", size = cap,
			accent = Theme.Faces[if press.ready then face else "grey"][3], anchor = Vector2.new(1, 0.5),
			position = UDim2.fromOffset(x + width, y + size.button / 2), zIndex = 3 })
		drawn.root.Name = name .. "Key"
		drawn.bind(codes)
	end
	return act
end

local FULL: Sizes = { w = 440, pad = 18, title = 28, tag = 40, word = 21, plate = 48, small = 26, value = 28, button = 54, action = 27, gap = 13 }
local SMALL: Sizes = { w = 512, pad = 12, title = 20, tag = 30, word = 14, plate = 34, small = 19, value = 19, button = 44, action = 20, gap = 9 }
local LEFT = 276 -- a phone's card: the words' width, with the buttons right of them

-- how far the coins are, while they are short: moved in place, because they change all the time
local function saving()
	local bar, price = open and open.saving, open and open.price
	if bar and price then
		bar.set(state.coins / price)
		bar.label.Text = `{Ui.number(math.max(0, math.ceil(price - state.coins)))} COINS TO GO`
	end
end

local function draw()
	local card = open
	if not card or not state then
		return
	end
	local said = facts(card.id)
	if not said then
		return
	end
	local buy, max = said.buy, said.max
	local pad_ = padInHand()
	local key = `{said.title} {said.at} {buy and buy.price} {buy and buy.ready} {max and max.label} {max and max.price} {pad_} {said.note}`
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
	local size = if card.compact then SMALL else FULL
	local pad = size.pad
	local width = if card.compact then LEFT else size.w - pad * 2
	local body = Ui.box({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ZIndex = 2, Parent = holder }, 9)
	for _, part in card.tail do
		part.BackgroundColor3 = said.rim
	end
	Ui.rim(body, said.rim)
	Theme.glow(body, said.rim, 24, 0.35)

	-- the name in the middle, and how many steps are done in the corner
	local inner = size.w - pad * 2
	local side = size.title * 2 + 14
	text(body, "Title", said.title, UDim2.fromOffset(pad + side, pad - 4), UDim2.fromOffset(inner - side * 2, size.title + 4), size.title, C.text,
		Theme.Fonts.heading, 0.09)
	local count = Ui.box({ Name = "Count", Position = UDim2.fromOffset(pad + inner - side + 4, pad - 3), Size = UDim2.fromOffset(side - 4, size.title + 2),
		BackgroundColor3 = C.well, Parent = body }, 6)
	Ui.rim(count, said.rim)
	text(count, "Steps", `{said.at}/{said.steps}`, UDim2.fromOffset(5, 0), UDim2.new(1, -10, 1, 0), math.floor(size.title * 0.7), C.cream, Theme.Fonts.value,
		0.1).ZIndex = 3
	local start = pad + size.title + size.gap
	local y = hero(body, said, pad, start, width, size)
	if #said.rows > 0 then
		y = gets(body, said, pad, y + size.gap, width, size)
	end

	-- the buttons: under the rest, or on a phone right of it and level with its middle
	local x, wide = pad, width
	local tall = if not buy then 36 else size.button + (if max then size.button + 10 else 0) + (if buy.ready then 0 else 32)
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
		local keys = if card.compact then {} elseif pad_ then { "X", "Y" } else { "E", "R" }
		button(body, "Buy", "lime", buy, x, y, wide, size, keys[1], { Enum.KeyCode.E, Enum.KeyCode.ButtonX })
		y += size.button
		if not buy.ready then
			local bar, set = Ui.bar(body, UDim2.fromOffset(x + 4, y + 12), UDim2.fromOffset(wide - 8, 20), "yellow")
			bar.Name = "Saving"
			local label = text(bar, "ToGo", "", UDim2.new(), UDim2.fromScale(1, 1), 17, C.text, Theme.Fonts.value, 0.15)
			label.ZIndex = 5
			card.saving, card.price = { set = set, label = label }, buy.price
			saving()
			y += 32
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
	state = s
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

-- Over the thing with its pointer on it, like a prompt. A card this big would often stand in front of the
-- player, and then it slides beside them. Never off the screen, nor over the menu
-- buttons, the toy's bar, the coins, the bag, the tickets or the hotbar.
local function place(card: Card, dt: number)
	local root = card.root
	if card.compact then
		root.AnchorPoint, root.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -66)
		return
	end
	local camera = Workspace.CurrentCamera
	local at = positionOf(card.prompt)
	local _, _, scaler = Hud.stage()
	if not camera or not at then
		return
	end
	local screen = camera.ViewportSize / scaler.Scale
	local function on(point: Vector3): Vector2?
		local seen = camera:WorldToViewportPoint(point)
		return if seen.Z > 0 then Vector2.new(seen.X, seen.Y) / scaler.Scale else nil
	end
	local size = root.Size
	local half, tall = size.X.Offset / 2, size.Y.Offset
	local point = on(at + Vector3.new(0, 1.5, 0)) or screen * 0.5
	local bottom = math.max(tall + 128, math.min(point.Y - TAIL, screen.Y - 100))
	local character = Players.LocalPlayer.Character
	local me = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = me and on(me.Position)
	local x = point.X
	local least = Hud.menuEdge() + half + 16
	if body then
		-- once aside it stays there, so it never hops back and forth
		card.aside = card.aside or (math.abs(point.X - body.X) < half + ROOM and bottom > body.Y - HEAD)
		if card.aside then
			local right = body.X + half + ROOM
			local left = body.X - half - ROOM
			local goal = if right + half <= screen.X - 16 or left < least then right else left
			card.slid = if card.body.open <= 0 then 1 else math.min(1, card.slid + dt * 5)
			x += (goal - x) * card.slid
		end
	end
	x = math.clamp(x, least, math.max(least, screen.X - half - 16))
	local across, down = Hud.purseEdge()
	if x + half > screen.X - across then
		bottom = math.max(bottom, tall + down)
	end
	for _, part in card.body.card:GetChildren() do
		if part.Name == "Tail" or part.Name == "TailEdge" then
			(part :: Frame).Visible = not card.aside and math.abs(x - point.X) < 30
		end
	end
	root.AnchorPoint, root.Position = Vector2.new(0.5, 1), UDim2.fromOffset(x, bottom)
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
		PromptBody.step(card.body, dt, false, card.style)
		if card.body.open <= 0 then
			card.root:Destroy()
			table.remove(leaving, i)
		end
	end
	if shown and prompt then
		if not open then
			local parent, compact = Hud.stage()
			local style = PromptStyles.resolve(prompt)
			local root = Ui.clear({ Name = "UpgradeCard", Size = UDim2.fromOffset(if compact then SMALL.w else FULL.w, 200), ZIndex = 8, Parent = parent })
			local holder = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = root.Size, Parent = root })
			local tail = if compact then {} else PromptBody.tail(holder, C.text)
			open = { id = id :: any, prompt = prompt, root = root, body = PromptBody.new(holder, C.text, style.enter), tail = tail, style = style,
				compact = compact, since = os.clock(), aside = false, slid = 0 }
		end
		draw()
		local card = open :: Card
		place(card, dt)
		PromptBody.step(card.body, dt, true, card.style)
	end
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
