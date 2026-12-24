-- The card that upgrades whatever the player walks up to: the claw machine, Toy Drop, the Toy Cannon
-- and every gear stand by the workbench. The thing's own prompts (attribute UpgradeCard) say it is in
-- reach, and Prompts leaves them to this. One layout for all of them, beside the thing on a computer
-- and along the bottom on a phone: what it is and what the next step makes it, what you get for it,
-- the whole road with how far along it is, and two buttons, one step and as many as the coins reach.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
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
local Prompts = require(script.Parent.Prompts)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Upgrades = require(script.Parent.Upgrades)
local C = Theme.Colors

local UpgradeCard = {}

-- a tap this soon after the card opens is ignored: walking up must not spend coins
local ARM = 0.4
local MAX_KEY, MAX_PAD = Enum.KeyCode.R, Enum.KeyCode.ButtonY

type Row = { name: string, now: string, next: string?, cost: boolean? } -- `cost`: more of it is no gain
type Press = { label: string, price: number, ready: boolean, act: () -> () }
-- everything a card says; `facts` below builds it from the save
type Facts = {
	title: string,
	rim: Color3,
	now: Tag.Spec, -- what it is
	after: Tag.Spec?, -- and what it becomes
	rows: { Row },
	road: { { name: string, color: Color3, steps: number } }, -- every rarity or tier, and the steps in it
	at: number, -- how many of all those steps are done
	count: string, -- the same in words
	note: string?, -- instead of the buttons, when there is nothing to buy
	buy: Press?,
	max: Press?,
	link: { text: string, open: () -> () },
}

local send: (string, any?) -> () = function() end
local state: any = nil
local near: { [ProximityPrompt]: boolean } = {} -- offered by Roblox: in reach
local open: { id: string, root: Frame, compact: boolean, since: number, drawn: string?, max: (() -> ())?,
	saving: { set: (number) -> (), label: TextLabel }?, price: number? }? = nil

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
		open.root:Destroy()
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
	act()
end

-- a toy machine -----------------------------------------------------------------------------------

local function bonus(stage: number): string
	return `+{math.round((Economy.StageValue[stage] - 1) * 100)}%`
end

-- what a machine's next step changes
local function gains(id: string, stop: any, tier: number, stage: number): { Row }
	if tier < 1 then
		return { { name = "Toys a round", now = "1" }, { name = "Paid with", now = "Fuses" } }
	end
	if stop.tier > tier then
		if id == "claw" then
			local was, will = Economy.ToyTiers[tier], Economy.ToyTiers[stop.tier]
			return { { name = "A toy is worth", now = Ui.number(was.value), next = Ui.number(will.value) },
				{ name = "A coin play costs", now = Ui.number(was.playCost), next = Ui.number(will.playCost), cost = true } }
		end
		return { { name = "New toys", now = Rarity.Order[tier], next = Rarity.Order[stop.tier] } }
	end
	local rows: { Row } = { { name = "Toys pay", now = bonus(stage), next = bonus(stop.stage) } }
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
	local road = {}
	for i = first, #Rarity.Order do
		table.insert(road, { name = Rarity.Order[i], color = colorOf(Rarity.Order[i]), steps = stages })
	end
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
		road = road, at = at, count = `STEP {at} OF {#road * stages}`,
		note = if stop then nil else machine.ended(state),
		link = { text = "SEE EVERY STEP", open = function()
			Hud.open(id == "claw" and "clawpath" or `{id}path`)
		end },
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
		return cost[at + 1]
	end }
	local price = cost[level + 1]
	local rows: { Row } = Upgrades.gearRows(id, level, state)
	-- a step for every level, in the tier it belongs to
	local road = {}
	for i = 0, Tiers.Top do
		local steps = 0
		for each = 1, max do
			steps += if GearInfo.tier(id, each) == i then 1 else 0
		end
		if steps > 0 then
			table.insert(road, { name = Tiers.get(i).name, color = tierColor(i), steps = steps })
		end
	end
	local facts: Facts = {
		title = string.upper(GearInfo.name(id, level)),
		rim = tierColor(tier),
		now = levelTag(id, level),
		after = if price then levelTag(id, level + 1) else nil,
		rows = rows,
		road = road, at = level, count = `LEVEL {level} OF {max}`,
		note = if price then nil else "Fully upgraded!",
		link = { text = "OPEN UPGRADES", open = function()
			Hud.open("upgrades", { tab = "gear", item = id })
		end },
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

type Sizes = { w: number, pad: number, title: number, tag: number, word: number, plate: number, small: number, value: number, bar: number,
	names: boolean, button: number, action: number, gap: number }

-- what it is, and what it becomes: two whole labels with an arrow of blocks between them
local function hero(body: Instance, card: Facts, x: number, y: number, width: number, size: Sizes): number
	local line = row(body, "Step", x, y, width, size.tag, 10)
	Tag.new(line, card.now, size.word, size.tag).LayoutOrder = 1
	if card.after then
		local arrow = Ui.clear({ Name = "Arrow", Size = UDim2.fromOffset(15, 20), LayoutOrder = 2, Parent = line })
		for i, tall in { 20, 16, 12, 8, 4 } do
			Ui.box({ Position = UDim2.new(0, (i - 1) * 3, 0.5, -tall / 2), Size = UDim2.fromOffset(3, tall), BackgroundColor3 = C.text, Parent = arrow }, 0)
		end
		Tag.new(line, card.after, size.word, size.tag).LayoutOrder = 3
	end
	return y + size.tag
end

-- what you get: a plate for each number, sharing the width
local function gets(body: Instance, card: Facts, x: number, y: number, width: number, size: Sizes): number
	local gap = 8
	local wide = (width - gap * (#card.rows - 1)) / math.max(1, #card.rows)
	for i, one in card.rows do
		local plate = Ui.box({ Name = "Get" .. i, Position = UDim2.fromOffset(x + (i - 1) * (wide + gap), y), Size = UDim2.fromOffset(wide, size.plate),
			BackgroundColor3 = C.well, Parent = body }, 8)
		local top = math.floor(size.plate * 0.4)
		text(plate, "Name", string.upper(one.name), UDim2.fromOffset(6, 3), UDim2.new(1, -12, 0, top), size.small, C.soft, Theme.Fonts.button, 0.1)
		text(plate, "Value", if one.next then `{tinted(one.now, C.soft)} {tinted(">", C.text)} {tinted(one.next, if one.cost then C.gold else C.green)}` else one.now,
			UDim2.fromOffset(6, top), UDim2.new(1, -12, 1, -top - 2), size.value, C.green, Theme.Fonts.value, 0.11)
	end
	return if #card.rows > 0 then y + size.plate else y
end

-- The whole road in one bar: a block for every step there is, in the color of its rarity (or tier), lit
-- up to here, with the next one blinking. The names stand whole under their own blocks.
local function road(body: Instance, card: Facts, x: number, y: number, width: number, size: Sizes): number
	text(body, "Count", card.count, UDim2.fromOffset(x, y), UDim2.fromOffset(width, size.small + 4), size.small, C.soft, Theme.Fonts.button, 0.1)
	y += size.small + 8
	local gap, n = 6, #card.road
	local wide = (width - gap * (n - 1)) / n
	local before = 0
	for i, part in card.road do
		local here = card.at > before and card.at <= before + part.steps
		local reached = card.at > before
		local left = x + (i - 1) * (wide + gap)
		local case = Ui.box({ Name = "Part" .. i, Position = UDim2.fromOffset(left, y), Size = UDim2.fromOffset(wide, size.bar),
			BackgroundColor3 = if here then C.text else C.ink, Parent = body }, 0)
		local well = Ui.box({ Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), BackgroundColor3 = C.ink, Parent = case }, 0)
		local each = (wide - 4 - 2 * (part.steps + 1)) / part.steps
		for j = 1, part.steps do
			local lit = before + j <= card.at
			local cell = Ui.box({ Name = if lit then "Lit" else "Step", Position = UDim2.fromOffset(2 + (j - 1) * (each + 2), 2),
				Size = UDim2.new(0, each, 1, -4), BackgroundColor3 = if lit then part.color else part.color:Lerp(C.well, 0.78), Parent = well }, 0)
			if lit then
				Ui.box({ Name = "Shine", Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = part.color:Lerp(C.text, 0.55), Parent = cell }, 0)
			elseif before + j == card.at + 1 then
				cell.Name, cell.BackgroundColor3 = "Next", C.text
				cell.AnchorPoint = Vector2.new(0.5, 0.5)
				cell.Position += UDim2.new(0, each / 2, 0.5, -2)
				Anim.breathe(cell, 0.65)
			end
		end
		if size.names then
			text(body, "Name" .. i, string.upper(part.name), UDim2.fromOffset(left - 3, y + size.bar + 3), UDim2.fromOffset(wide + 6, 17), 15,
				if here then C.text elseif reached then part.color:Lerp(C.text, 0.35) else C.edge:Lerp(C.text, 0.25), Theme.Fonts.button, 0.12)
		end
		before += part.steps
	end
	return y + size.bar + if size.names then 20 else 0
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

local FULL: Sizes = { w = 460, pad = 18, title = 28, tag = 40, word = 21, plate = 62, small = 17, value = 29, bar = 20, names = true, button = 54,
	action = 27, gap = 13 }
local SMALL: Sizes = { w = 512, pad = 12, title = 20, tag = 30, word = 14, plate = 46, small = 14, value = 21, bar = 15, names = false, button = 48,
	action = 20, gap = 8 }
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
	local first = card.drawn == nil
	card.drawn, card.max, card.saving, card.price = key, nil, nil, nil

	local root = card.root
	root:ClearAllChildren()
	local size = if card.compact then SMALL else FULL
	local pad = size.pad
	local width = if card.compact then LEFT else size.w - pad * 2
	local body = Ui.box({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.window, Parent = root }, 9)
	Ui.rim(body, said.rim)
	Theme.glow(body, said.rim, 24, 0.35)

	text(body, "Title", said.title, UDim2.fromOffset(pad, pad - 4), UDim2.fromOffset(width, size.title + 4), size.title, C.text, Theme.Fonts.heading, 0.09)
	local y = hero(body, said, pad, pad + size.title + size.gap - 3, width, size)
	if #said.rows > 0 then
		y = gets(body, said, pad, y + size.gap, width, size)
	end
	y = road(body, said, pad, y + size.gap, width, size)

	-- the buttons: under the rest, or on a phone right of it and level with its middle
	local x, wide = pad, width
	local tall = if not buy then 44 else size.button + (if max then size.button + 10 else 0) + (if buy.ready then 0 else 32)
	local linkTall = 24
	local height
	if card.compact then
		x = pad + width + 16
		wide = size.w - x - pad
		height = math.max(y + pad, tall + linkTall + pad * 2)
		y = math.floor((height - tall - linkTall) / 2)
	else
		y += size.gap + 3
		height = y + tall + linkTall + 12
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
		local note = text(body, "Note", said.note, UDim2.fromOffset(x, y), UDim2.fromOffset(wide, tall), size.small + 2, C.green, Theme.Fonts.name, 0.1)
		note.TextWrapped = true
		y += tall
	end

	-- the whole story: every step and its price, or the gear's page
	local link = Ui.make("TextButton", { Name = "Every", BackgroundTransparency = 1, AutoButtonColor = false, Text = said.link.text,
		FontFace = Theme.Fonts.button, TextSize = 16, TextColor3 = C.blue, Position = UDim2.fromOffset(x, y + 6),
		Size = UDim2.fromOffset(wide, linkTall), Parent = body })
	Theme.outline(link, nil, 0.12)
	link.Activated:Connect(said.link.open)
	root.Size = UDim2.fromOffset(size.w, height)

	if first then
		Anim.show(body, { from = 0.7 })
	else
		Anim.punch(body, 1.03)
	end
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

-- beside the thing, never off the screen
local function place(card: any, prompt: ProximityPrompt)
	local root = card.root
	if card.compact then
		root.AnchorPoint, root.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -66)
		return
	end
	local camera = Workspace.CurrentCamera
	local at = positionOf(prompt)
	local _, _, scaler = Hud.stage()
	if not camera or not at then
		return
	end
	local screen = camera.ViewportSize / scaler.Scale
	local point = camera:WorldToViewportPoint(at + camera.CFrame.RightVector * 7 + Vector3.new(0, 3, 0))
	local x = if point.Z > 0 then point.X / scaler.Scale else screen.X * 0.72
	local y = if point.Z > 0 then point.Y / scaler.Scale else screen.Y * 0.45
	local tall = root.Size.Y.Offset
	root.AnchorPoint = Vector2.new(0, 0.5)
	x = math.clamp(x, 16, math.max(16, screen.X - FULL.w - 16))
	-- never over the coins and the bag, top right, nor the hotbar
	local top = tall / 2 + if x + FULL.w > screen.X - 300 then 156 else 70
	root.Position = UDim2.fromOffset(x, math.clamp(y, top, math.max(top, screen.Y - tall / 2 - 100)))
end

function UpgradeCard.update()
	local prompt = wanted()
	local id = prompt and prompt:GetAttribute("UpgradeCard")
	local shown = prompt ~= nil and Hud.free() and not Hud.isPanelOpen() and not Panorama.active() and not Prompts.quiet()
	if not shown or (open and open.id ~= id) then
		close()
	end
	if not shown or not prompt then
		return
	end
	if not open then
		local parent, compact = Hud.stage()
		local root = Ui.clear({ Name = "UpgradeCard", Size = UDim2.fromOffset(if compact then SMALL.w else FULL.w, 200), ZIndex = 8, Parent = parent })
		open = { id = id, root = root, compact = compact, since = os.clock() }
	end
	draw()
	if open then
		place(open, prompt)
	end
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
