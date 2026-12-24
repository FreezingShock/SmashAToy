-- The rolled cards on screen: five cards spin and stop, then each one flies to the claw and does what it
-- says. The rules are in Shared/Drift; ClawGame owns the claw and the toys and hears of each hit through `onHit`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Claw = require(Shared:WaitForChild("Claw"))
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Drift"))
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

local K = Config.Claw
local PACE = K.Drift
local FLIP = 0.075 -- seconds each picture shows while a card spins
local ARROWS: { [string]: Color3 } = { up = C.blue, down = C.pink, left = C.green, right = Theme.hex("FF9A2E") }
-- `word` is on the card once it stops, `shout` over the claw when it hits, `rare` across the screen
local LOOKS: { [string]: { color: Color3?, word: string?, shout: string?, rare: string? } } = {
	push = {},
	none = { color = C.edge },
	big = { color = C.red, word = "BIG", shout = "BIG PUSH!" },
	gold = { color = C.gold, word = `+{math.round(Economy.Drift.goldValue * 100)}%%`, shout = `+{math.round(Economy.Drift.goldValue * 100)}% VALUE!` },
	magnet = { color = C.red, word = "MAGNET", shout = "LINED UP!" },
	twister = { color = Theme.hex("A98BFF"), word = "TWISTER", shout = "TWISTER!" },
	twin = { color = C.orange, word = "TWIN", rare = "TWO TOYS!" },
	trait = { word = "ALL %s", rare = "ALL %s!" },
	scramble = { color = C.pink, word = "SCRAMBLE", rare = "SCRAMBLE!" },
}

local Drift = {}

export type Setup = {
	level: number, -- of the claw upgrade
	tier: number,
	x: number, -- where the claw was let go
	z: number,
	claw: () -> Vector3, -- where it hangs now, in the world
	toys: { Claw.Prize },
	-- what the machine is like now that this card has hit
	onHit: (state: Rules.State, card: Rules.Card, color: Color3) -> (),
	onSkip: () -> (),
	first: boolean?, -- the player's first claw play: the cards are explained and cannot be skipped
}

local live: any = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function colorOf(card: Rules.Card): Color3
	if card.trait then
		local rgb = (Traits.get(card.trait) :: any).color
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	return LOOKS[card.id].color or ARROWS[card.way :: string]
end

-- the claw's place on the page
local function clawAt(): Vector2
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(live.claw())
	return Vector2.new(seen.X, seen.Y) / live.scale
end

local function centred(name: string, size: number, layer: number, parent: Instance): Frame
	return Ui.clear({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = layer, Parent = parent })
end

local function picture(name: string, size: number, parent: Instance): GuiObject
	local icon = Icons.new(name, size, parent)
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	return icon
end

-- the picture of a card, some of them put together from several
local function draw(card: Rules.Card, size: number, parent: Instance): Frame
	local holder = centred("Picture", size, 1, parent)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	if card.id == "big" then
		-- two arrows, one after the other
		local along = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } } :: any)[card.way]
		for i, back in { -0.17, 0.17 } do
			local icon = picture("drift_" .. card.way :: string, size * 0.78, holder)
			icon.Position, icon.ZIndex = UDim2.fromScale(0.5 + along[1] * back, 0.5 + along[2] * back), i
		end
	elseif card.id == "scramble" then
		for i, way in { "up", "right", "down", "left" } do
			local turn = math.rad(-135 + (i - 1) * 90)
			picture("drift_" .. way, size * 0.46, holder).Position = UDim2.fromScale(0.5 + math.cos(turn) * 0.33, 0.5 + math.sin(turn) * 0.33)
		end
	else
		picture(if card.id == "none" then "drift_none"
			elseif card.id == "gold" then "gold_" .. card.way :: string
			elseif card.id == "magnet" then "magnet"
			elseif card.id == "twister" then "teleport"
			elseif card.id == "twin" then "double"
			elseif card.id == "trait" then "trait_" .. card.trait :: string
			else "drift_" .. card.way :: string, size, holder)
	end
	return holder
end

-- what a spinning card shows, one after another: the usual ones, and the rare ones flashing by
local REEL: { Rules.Card } = { { id = "push", way = "up" }, { id = "gold", way = "right" }, { id = "push", way = "down" }, { id = "magnet" },
	{ id = "push", way = "left" }, { id = "trait", trait = "rainbow" }, { id = "none" }, { id = "big", way = "right" }, { id = "twister" } }

local function floater(text: string, color: Color3, at: Vector2)
	local label = Ui.text({ Name = "Push", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(420, 60), FontFace = Theme.Fonts.hit, TextSize = if live.compact then 28 else 46, TextWrapped = false,
		TextColor3 = color, Text = text, ZIndex = 9, Parent = live.layer })
	Theme.outline(label, nil, 0.12)
	Anim.tween(label, 0.26, { Position = UDim2.fromOffset(at.X, at.Y - (if live.compact then 26 else 44)) }, Enum.EasingStyle.Back)
	task.delay(0.6, function()
		label:Destroy()
	end)
end

-- the cards spin from the moment the claw is let go, before the server has said what they are
function Drift.open(setup: Setup)
	Drift.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	local count = Economy.Drift.cards
	local size, gap = if compact then 62 else 116, if compact then 8 else 16
	live = setup :: any
	live.compact, live.scale, live.size = compact, scale, size
	live.landed = 0
	live.layer = Ui.clear({ Name = "Drift", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	live.slots = {}
	-- one row along the bottom, centred, above the line of help; the title stands to its left
	local view = Workspace.CurrentCamera.ViewportSize / scale
	local row = Vector2.new(view.X / 2, view.Y - (if compact then 44 else 74) - size / 2)
	local left = row.X - (count * (size + gap) - gap) / 2
	local title = Ui.clear({ Name = "Title", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(if compact then 140 else 248, if compact then 34 else 56),
		Position = UDim2.fromOffset(left - gap, row.Y), Parent = live.layer })
	local mark = Icons.new("claw", if compact then 34 else 60, title)
	mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	local words = Ui.text({ Position = UDim2.fromScale(0.28, 0), Size = UDim2.fromScale(0.72, 1), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = if compact then 20 else 36, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "CARDS!", Parent = title })
	Theme.outline(words, nil, 0.1)
	Anim.slide(title, Vector2.new(-60, 0))
	for i = 1, count do
		local at = Vector2.new(left + size / 2 + (i - 1) * (size + gap), row.Y)
		local holder = centred("Card" .. i, size, 4, live.layer)
		holder.Position = UDim2.fromOffset(at.X, at.Y)
		local plate, rim = Ui.card({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ClipsDescendants = true, Parent = holder }, C.edge)
		local reel = {}
		for _, card in REEL do
			table.insert(reel, draw(card, size * 0.84, plate))
		end
		live.slots[i] = { holder = holder, plate = plate, rim = rim, reel = reel, at = at, turn = i * 2 }
		Anim.open(holder)
	end
	local last = UserInputService:GetLastInputType()
	local pad = last ~= nil and string.find(last.Name, "Gamepad") ~= nil
	if setup.first then
		ClawHud.tip("The cards push the claw. You win the toy it ends on.")
	else
		ClawHud.tip(if pad then "B skips to the grab" elseif UserInputService.TouchEnabled then "Tap to skip to the grab" else "Click or press F to skip to the grab")
		Ui.button({ parent = live.layer, face = "violet", text = "SKIP", size = if compact then UDim2.fromOffset(104, 50) else UDim2.fromOffset(150, 66),
			anchor = Vector2.new(1, 1), position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -22 else -44),
			textSize = if compact then 22 else 32 }, setup.onSkip)
	end
end

-- the server's cards and when each one hits
function Drift.deal(cards: { Rules.Card }, hits: { number })
	if live then
		live.cards, live.hits = cards, hits
	end
end

local function spin(slot: any)
	local turn = math.floor(os.clock() / FLIP) + slot.turn
	local part = if Anim.reduced() then 1 else (os.clock() / FLIP) % 1
	for i, icon in slot.reel do
		icon.Visible = (turn % #slot.reel) + 1 == i
		icon.Position = UDim2.fromScale(0.5, 0.5 - 0.5 * (1 - part))
	end
end

-- the trait a card gives, for its words
local function nameOf(card: Rules.Card): string
	local trait = Traits.get(card.trait)
	return if trait then string.upper(trait.name) else ""
end

local function lock(i: number)
	local slot, card = live.slots[i], live.cards[i]
	local look, color = LOOKS[card.id], colorOf(card)
	for _, icon in slot.reel do
		icon:Destroy()
	end
	slot.locked = true
	slot.icon = draw(card, live.size * 0.9, slot.plate)
	slot.rim(color)
	Anim.punch(slot.holder, if look.rare then 1.7 elseif look.word then 1.4 else 1.2)
	Fx.play(if card.id == "none" then "arrow_none" elseif look.word then "arrow_gold" else "arrow_stop", (if look.rare then 0.75 else 1) + (i - 1) * 0.07)
	if look.word then
		-- on its top edge, clear of the picture
		local word = Ui.text({ Name = "Name", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), ZIndex = 6,
			Size = UDim2.fromOffset(live.size * 1.2, live.size * 0.26), FontFace = Theme.Fonts.button, TextWrapped = false,
			TextScaled = true, TextColor3 = color:Lerp(C.text, 0.35), Text = string.format(look.word, nameOf(card)), Parent = slot.holder })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if live.compact then 13 else 22, Parent = word })
		Theme.outline(word, nil, 0.14)
	end
	if card.id ~= "none" then
		Particles.screen(if look.word then "perfect" else "tap", live.layer, slot.holder.Position,
			{ color = color, scale = (if live.compact then 0.6 else 1) * (if look.rare then 1.8 else 1) })
	end
end

-- a used card
local function leave(slot: any)
	Anim.fade(slot.holder, false, 0.3)
	task.delay(0.3, function()
		slot.holder.Visible = false
	end)
end

local function state(count: number): Rules.State
	return Rules.play(K, Economy, live.cards, count, live.tier, live.level, live.x, live.z, live.toys)
end

local function hit(i: number)
	local slot, card = live.slots[i], live.cards[i]
	live.landed = i
	if card.id == "none" then
		Anim.shake(slot.holder)
		Particles.screen("miss", live.layer, slot.holder.Position)
		Fx.play("arrow_fizzle")
		leave(slot)
		return
	end
	if slot.flying then
		slot.flying:Destroy()
		slot.flying = nil
	else
		leave(slot) -- a slow frame went past its whole flight
	end
	local look, color, at = LOOKS[card.id], colorOf(card), clawAt()
	Particles.screen(if look.rare then "tierup" elseif look.word then "good" else "tap", live.layer, UDim2.fromOffset(at.X, at.Y), { color = color })
	if look.rare then
		ClawHud.pop(string.format(look.rare, nameOf(card)), color:Lerp(C.text, 0.25), Rules.show(K, card))
	elseif look.shout then
		floater(look.shout, color, at + Vector2.new(0, if live.compact then 44 else 84))
	end
	live.onHit(state(i), card, color)
end

local function fly(i: number, left: number)
	local slot, card = live.slots[i], live.cards[i]
	if not slot.flying then
		slot.flying = centred("Arrow" .. i, live.size, 7, live.layer)
		slot.icon:Destroy()
		draw(card, live.size, slot.flying)
		leave(slot)
		Fx.play("arrow_fly")
	end
	local t = 1 - math.clamp(left / PACE.Fly, 0, 1)
	-- a small wind-up away from the claw, then in
	local f = t * t * (2.6 * t - 1.6)
	local at = slot.at:Lerp(clawAt(), f)
	slot.flying.Position = UDim2.fromOffset(at.X, at.Y)
	Particles.screen("trail", live.layer, slot.flying.Position, { color = colorOf(card), amount = 0.6 })
end

function Drift.step()
	local s = live
	if not s then
		return
	end
	local time = now()
	for i, slot in s.slots do
		if not slot.locked then
			-- they stop one by one, the last a moment before the first arrow leaves
			if s.cards and time >= s.hits[1] - Rules.gap(K, s.cards[1]) - PACE.Wait - PACE.LockGap * (#s.slots - i) then
				lock(i)
			else
				spin(slot)
			end
		end
	end
	if not s.cards then
		return
	end
	while s.hits[s.landed + 1] and time >= s.hits[s.landed + 1] do
		hit(s.landed + 1)
	end
	local i = s.landed + 1
	local card = s.cards[i]
	if not card or card.id == "none" or not s.slots[i].locked then
		return
	end
	local left = s.hits[i] - time
	if left <= PACE.Fly then
		fly(i, left)
	end
end

function Drift.done(): boolean
	return live == nil or (live.cards ~= nil and live.landed >= #live.cards and now() >= live.hits[#live.hits] + Rules.show(K, live.cards[#live.cards]) + PACE.Settle)
end

-- the machine once every card has hit
function Drift.finish(): Rules.State
	return state(#live.cards)
end

function Drift.close()
	if live then
		live.layer:Destroy()
		live = nil
		ClawHud.tip("")
	end
end

return Drift
