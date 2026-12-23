-- Toy Drop's screen, drawn on the claw game's page (ClawHud), which also gives it presses, the line of
-- help, the hit words and the full-screen cover. The machine stands in the middle, so everything here
-- keeps to the sides, apart from the chance under each cup and the hoop round the capsule.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DropHud = {}

local FLIP = 0.075 -- seconds each picture shows while a card spins
local HOOP = 1.6 -- how much wider the hoop starts
local COLORS: { [string]: Color3 } = { wind_left = C.blue, wind_right = C.blue, cups_left = C.pink, cups_right = C.pink, gold = C.gold, none = C.edge }

export type Setup = {
	rarity: string,
	color: Color3,
	stop: () -> (),
	nudge: (number) -> (), -- -1 left, 1 right
	skip: () -> (), -- straight to the prize
}

local live: any = nil
local onPad: boolean? = nil -- whether the last press came from a gamepad; nil before the first

local function onPage(at: Vector3): Vector2
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(at)
	return Vector2.new(seen.X, seen.Y) / live.scale
end

local function put(object: GuiObject, at: Vector2)
	object.Position = UDim2.fromOffset(at.X, at.Y)
end

local function picture(name: string, size: number, parent: Instance): GuiObject
	local icon = Icons.new(name, size, parent)
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42)
	return icon
end

local function pick(phone: any, wide: any): any
	return if live.compact then phone else wide
end

-- the card in the corner: the rarity, the likeliest toy, its chance and worth
local function drawPrize(setup: Setup)
	local wide, high = pick(228, 350), pick(62, 102)
	local card = Ui.card({ Name = "Prize", Position = pick(UDim2.fromOffset(22, 10), UDim2.fromOffset(36, 24)),
		Size = UDim2.fromOffset(wide, high), BackgroundColor3 = C.text, Parent = live.layer }, setup.color)
	Ui.make("UIGradient", { Color = ColorSequence.new(setup.color:Lerp(C.window, 0.45), C.window), Parent = card })
	local icon = Icons.new("capsule", high * 0.8, live.layer)
	icon.AnchorPoint, icon.ZIndex = Vector2.new(0.5, 0.5), 3
	icon.Position = card.Position + UDim2.fromOffset(high * 0.42, high / 2)
	local words = Ui.clear({ Position = card.Position + UDim2.fromOffset(high * 0.86, 0), Size = UDim2.fromOffset(wide - high * 0.86 - 12, high),
		ZIndex = 2, Parent = live.layer })
	local function line(y: number, tall: number, size: number, color: Color3, font: Font?): TextLabel
		return Ui.text({ Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, tall), FontFace = font or Theme.Fonts.heading, TextWrapped = false,
			TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = words })
	end
	live.kicker = line(0.09, 0.22, pick(11, 16), setup.color:Lerp(C.text, 0.6), Theme.Fonts.button)
	live.name = line(0.31, 0.36, pick(17, 26), C.text)
	live.name.TextScaled = true -- a trait and a size make some names long
	Ui.make("UITextSizeConstraint", { MaxTextSize = pick(17, 26), MinTextSize = 8, Parent = live.name })
	live.worth = line(0.67, 0.24, pick(12, 17), C.cream, Theme.Fonts.body)
end

function DropHud.open(setup: Setup)
	DropHud.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	live = { compact = compact, scale = scale, setup = setup, slots = {}, chances = {} }
	live.layer = Ui.clear({ Name = "Drop", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	drawPrize(setup)

	-- the clock, only while the chute moves
	local box, rim = Ui.card({ Name = "Clock", AnchorPoint = Vector2.new(1, 0), Position = pick(UDim2.new(1, -16, 0, 12), UDim2.new(1, -30, 0, 26)),
		Size = pick(UDim2.fromOffset(96, 46), UDim2.fromOffset(164, 78)), BackgroundColor3 = C.window, Parent = live.layer }, C.gold)
	local timer = Icons.new("timer", pick(34, 60), box)
	timer.AnchorPoint, timer.Position, timer.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, pick(18, 28), 0.5, 0), 3
	live.clock, live.clockRim, live.clockBox = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.64, 1), FontFace = Theme.Fonts.value,
		TextSize = pick(20, 34), TextColor3 = C.gold, Text = "", ZIndex = 2, Parent = box }), rim, box

	local corner = UDim2.new(1, pick(-26, -44), 1, pick(-22, -44))
	live.stop = Ui.button({ parent = live.layer, face = "red", text = "DROP!", size = pick(UDim2.fromOffset(136, 78), UDim2.fromOffset(220, 108)),
		anchor = Vector2.new(1, 1), position = corner, textSize = pick(32, 50) }, setup.stop).root
	live.skip = Ui.button({ parent = live.layer, face = "violet", text = "SKIP", size = pick(UDim2.fromOffset(96, 46), UDim2.fromOffset(150, 66)),
		anchor = Vector2.new(1, 0), position = pick(UDim2.new(1, -20, 0, 12), UDim2.new(1, -34, 0, 28)), textSize = pick(21, 32) }, setup.skip).root

	-- the nudges: a big button at each thumb, and how many are left over the right one
	live.pushes = {}
	for _, side in { -1, 1 } do
		local size = pick(82, 116)
		live.pushes[side] = Ui.button({ parent = live.layer, face = "yellow", text = if side < 0 then "<" else ">", size = UDim2.fromOffset(size, size),
			anchor = Vector2.new(if side < 0 then 0 else 1, 1), position = if side < 0 then UDim2.new(0, pick(26, 44), 1, pick(-20, -44)) else corner,
			textSize = pick(50, 72) }, function()
			setup.nudge(side)
		end).root
	end
	live.pips = Ui.clear({ Name = "Nudges", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(pick(92, 136), pick(18, 28)),
		Position = corner - UDim2.fromOffset(0, pick(88, 128)), Parent = live.layer })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, pick(6, 10)), Parent = live.pips })
	for i = 1, Economy.Drop.nudges do
		local wide = pick(14, 22)
		Ui.border(Ui.box({ Name = "Pip" .. i, Size = UDim2.fromOffset(wide, wide), BackgroundColor3 = C.gold, Parent = live.pips }, 999), 3, C.edge)
	end

	-- a chance under every cup
	for cup = 1, Drop.Cups do
		local label = Ui.text({ Name = "Chance" .. cup, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(pick(50, 80), pick(18, 28)),
			FontFace = Theme.Fonts.value, TextSize = pick(13, 21), TextWrapped = false, TextColor3 = C.text, Text = "", ZIndex = 4, Parent = live.layer })
		Theme.outline(label, nil, 0.16)
		local tag = Ui.text({ Name = "Trait" .. cup, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(pick(66, 110), pick(14, 22)),
			FontFace = Theme.Fonts.button, TextSize = pick(9, 14), TextWrapped = false, TextColor3 = C.gold, Text = "", ZIndex = 4, Parent = live.layer })
		Theme.outline(tag, nil, 0.16)
		live.chances[cup] = { label = label, tag = tag }
	end

	local width = pick(46, 82)
	live.hoopSize = width
	live.hoop = Ui.clear({ Name = "Hoop", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(width, width), Visible = false, ZIndex = 5, Parent = live.layer })
	Ui.round(999, live.hoop)
	live.hoopStroke = Ui.border(live.hoop, pick(4, 6), C.text)
	DropHud.phase("chute")
end

-- the line of help, for the buttons in the player's hands
local function hint()
	local name = live.phase
	local last = UserInputService:GetLastInputType()
	local pad = if onPad ~= nil then onPad else last ~= nil and string.find(last.Name, "Gamepad") ~= nil
	local touch = UserInputService.TouchEnabled
	if name == "chute" then
		ClawHud.tip(if pad then "Press A to let go" elseif touch then "Tap to let go" else "Click or press SPACE to let go")
	elseif name == "cards" then
		ClawHud.tip(if pad then "A for all cards at once, B for the prize" elseif touch then "Tap for all cards at once" else "Click for all cards at once. F skips to the prize.")
	else
		ClawHud.tip(if pad then "LB and RB nudge as the ring closes. B skips." elseif touch then "Nudge as the ring closes. Tap the machine to skip."
			else "A and D nudge as the ring closes. Click to skip.")
	end
end

-- a press by key, button, click or tap; moving the mouse or a stick is none, so it cannot flip the hint
function DropHud.pressed(input: Enum.UserInputType?)
	if not input then
		return
	end
	local pad = string.find(input.Name, "Gamepad") ~= nil
	if pad ~= onPad then
		onPad = pad
		if live and live.phase and live.phase ~= "land" then
			hint()
		end
	end
end

function DropHud.phase(name: string)
	if not live then
		return
	end
	live.stop.Visible = name == "chute"
	live.clockBox.Visible = name == "chute"
	live.skip.Visible = name == "cards" or name == "fall"
	live.pips.Visible = name == "fall"
	for _, button in live.pushes do
		button.Visible = name == "fall"
	end
	live.hoop.Visible = false
	live.phase = name
	if name == "land" then
		live.layer.Visible = false
		return
	end
	hint()
end

function DropHud.clock(seconds: number)
	local left = math.max(0, math.ceil(seconds))
	if live and live.left ~= left then
		live.left = left
		live.clock.Text = tostring(left)
		local tone = if left <= 4 then C.red else C.gold
		live.clock.TextColor3 = tone
		live.clockRim(tone)
	end
end

-- the chance of every cup, and the likeliest toy in the corner. `places` are in the world.
function DropHud.odds(odds: { number }, cups: { Drop.Cup }, places: { Vector3 }, below: Vector3, gold: number, stage: number, names: (string) -> string, value: number)
	if not live then
		return
	end
	local best = 1
	for cup, chance in odds do
		if chance > odds[best] + 1e-9 then
			best = cup
		end
	end
	for cup, slot in live.chances do
		put(slot.label, onPage(places[cup]))
		put(slot.tag, onPage(places[cup] + below))
		local chance = odds[cup]
		local text = if chance <= 0 then "0%" elseif chance < 0.01 then "<1%" else `{math.floor(chance * 100 + 0.5)}%`
		if slot.text ~= text then
			slot.text, slot.label.Text = text, text
		end
		slot.label.TextColor3 = if cup == best then C.gold elseif chance <= 0 then C.muted else C.text
		local trait = Traits.get(cups[cup].trait)
		local word = if trait then string.upper(trait.name) else ""
		if slot.tag.Text ~= word then
			slot.tag.Text = word
		end
	end
	local held = cups[best]
	live.kicker.Text = `{string.upper(live.setup.rarity)}{if gold > 1 then `  •  GOLD x{gold}` else ""}`
	live.name.Text = Traits.title(names(held.id), held.trait, held.size)
	live.worth.Text = `{math.floor(odds[best] * 100 + 0.5)}%  •  Worth {Ui.number(math.floor(value * gold * stage * Traits.value(held.trait, held.size) + 0.5))}`
end

-- the cards ----------------------------------------------------------------------------------------

function DropHud.cards()
	if not live then
		return
	end
	local size, gap = pick(58, 100), pick(8, 14)
	live.size = size
	local top = pick(82, 150)
	for i = 1, Economy.Drop.cards do
		local holder = Ui.clear({ Name = "Card" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = 4,
			Position = UDim2.fromOffset(pick(22, 36) + size / 2, top + size / 2 + (i - 1) * (size + gap)), Parent = live.layer })
		local plate, rim = Ui.card({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ClipsDescendants = true, Parent = holder }, C.edge)
		local reel = {}
		for _, card in Economy.Drop.deck do
			table.insert(reel, picture("drop_" .. card.id, size * 0.72, plate))
		end
		local word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, pick(-3, -5)), Size = UDim2.new(1, -4, 0, pick(11, 18)),
			FontFace = Theme.Fonts.button, TextSize = pick(8, 13), TextWrapped = false, TextColor3 = C.text, Text = "", ZIndex = 3, Parent = plate })
		live.slots[i] = { holder = holder, plate = plate, rim = rim, reel = reel, word = word, turn = i * 2 }
		Anim.open(holder)
	end
end

function DropHud.spin()
	for _, slot in if live then live.slots else {} do
		if not slot.locked then
			local turn = math.floor(os.clock() / FLIP) + slot.turn
			for i, icon in slot.reel do
				icon.Visible = turn % #slot.reel + 1 == i
			end
		end
	end
end

function DropHud.lock(i: number, id: string, quiet: boolean)
	local slot = live and live.slots[i]
	if not slot or slot.locked then
		return
	end
	slot.locked = true
	for _, icon in slot.reel do
		icon:Destroy()
	end
	local color = COLORS[id]
	picture("drop_" .. id, live.size * 0.76, slot.plate)
	slot.word.Text = string.upper(Drop.card(Economy, id).name)
	slot.word.TextColor3 = if id == "none" then C.muted else color:Lerp(C.text, 0.35)
	slot.rim(color)
	Anim.punch(slot.holder, if id == "gold" then 1.35 else 1.18)
	if not quiet then
		Fx.play(if id == "none" then "arrow_none" elseif id == "gold" then "arrow_gold" else "arrow_stop", 1 + (i - 1) * 0.07)
		if id ~= "none" then
			Particles.screen(if id == "gold" then "perfect" else "tap", live.layer, slot.holder.Position, { color = color, scale = pick(0.6, 1) })
		end
	end
end

-- the fall ------------------------------------------------------------------------------------------

function DropHud.floater(text: string, color: Color3, at: Vector3)
	if not live then
		return
	end
	local from = onPage(at)
	local label = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(300, 50), FontFace = Theme.Fonts.hit,
		TextSize = pick(22, 38), TextWrapped = false, TextColor3 = color, Text = text, ZIndex = 9, Parent = live.layer })
	put(label, from)
	Theme.outline(label, nil, 0.12)
	Anim.tween(label, 0.24, { Position = UDim2.fromOffset(from.X, from.Y - pick(24, 42)) }, Enum.EasingStyle.Back)
	task.delay(0.5, function()
		label:Destroy()
	end)
end

function DropHud.nudged(left: number)
	for i = 1, if live then Economy.Drop.nudges else 0 do
		live.pips["Pip" .. i].BackgroundColor3 = if i <= left then C.gold else C.well
	end
	if live and left == 0 then
		for _, button in live.pushes do
			button.Visible = false
		end
	end
end

-- the ring that closes on the capsule: `left` 1 to 0 until it bounces, `ready` once a nudge would count
function DropHud.hoop(at: Vector3?, left: number, ready: boolean)
	if not live then
		return
	end
	live.hoop.Visible = at ~= nil
	if at then
		local wide = live.hoopSize * (1 + HOOP * left)
		put(live.hoop, onPage(at))
		live.hoop.Size = UDim2.fromOffset(wide, wide)
		live.hoopStroke.Color = if ready then C.gold else C.text
	end
end

function DropHud.close()
	if live then
		live.layer:Destroy()
		live = nil
	end
end

return DropHud
