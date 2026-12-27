-- The roll on screen: the player's dice tumble, land one by one, then all fly into the claw right after each other and do what
-- their faces say; a rare roll gets a scene of its own (client/RollShow) first. The rules are in Shared/Drift
-- and the dice's looks in client/Dice; ClawGame owns the claw and the toys and hears of each hit through `onHit`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Claw = require(Shared:WaitForChild("Claw"))
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Drift"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Controls = require(script.Parent.Controls)
local Dice = require(script.Parent.Dice)
local DiceNotes = require(script.Parent.DiceNotes)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local RollShow = require(script.Parent.RollShow)
local StatRow = require(script.Parent.StatRow)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local K = Config.Claw
local PACE = K.Drift
local DEPTH, CLOSE = 7, 4.4 -- studs ahead of the camera the dice hang: in front of the whole machine, or of the toy in the claw
local SETTLE = 0.2 -- seconds a die takes to come to rest on its face
local DROP = 0.3 -- seconds the dice take to fall into their row
local TILT = CFrame.Angles(math.rad(7), math.rad(-8), 0) -- a resting die looks at the player; just enough to see it is a cube
-- Every other face's words are in DiceKinds. `shout` is over the claw when it hits, `rare` across the screen,
-- `word` under the die instead of the roll's own.
local LOOKS: { [string]: { word: string?, shout: string?, rare: string? } } = {
	-- Toy Drop
	gust_left = { shout = "GUST LEFT!" },
	gust_right = { shout = "GUST RIGHT!" },
	shift = { shout = "TOYS MOVED!" },
	pegs = { shout = "GOLD PEGS!" },
	nudge = { shout = "+1 PUSH!" },
	-- the Toy Cannon
	fuse = { shout = "FAST FUSE!" },
	bigball = { shout = "BIG BALL!" },
	slow = { shout = "SLOW TOYS!" },
	extra = { shout = "+1 BALL!" },
	none = {},
	star = {},
	change = { shout = `+{math.round(Economy.Drift.changeValue * 100)}%` },
	gold = { shout = `+{math.round(Economy.Drift.goldValue * 100)}% VALUE!` },
	twin = { word = "TWIN", rare = "TWO TOYS!" },
	trait = { word = "ALL %s", rare = "ALL %s!" },
	scramble = { word = "SCRAMBLE", rare = "SCRAMBLE!" },
}
-- the six pictures a die tumbles with, before its front takes the one it rolled
local TUMBLE = { "divine", "jackpot", "star", "vault", "enchant", "gold", "bigbang", "rankup", "change", "mythic", "sweet" }

local Drift = {}

export type Setup = {
	dice: Rules.Set, -- the player's
	tier: number,
	claw: () -> Vector3, -- where the dice fly to, in the world
	toys: { Claw.Prize },
	-- what the machine is like now that the first `count` cards have hit
	onHit: (state: Rules.State, card: Rules.Card, color: Color3, count: number) -> (),
	onSkip: () -> (),
	-- Toy Drop and the Toy Cannon, which have a SKIP button and a line of help of their own:
	hud: GuiObject?, -- their screen, out of sight during a huge roll. `toys` is not used then
	words: Vector2?, -- where on the screen the dice shout, clear of the toys
	quiet: boolean?, -- the claw's: the toy has the screen, so no title, no SKIP and no line of help
}

local live: any = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- the face a die shows for its card
local function faceOf(card: Rules.Card): string
	return if card.id == "none" then "hold"
		elseif DiceKinds.roll(card.id) then card.id else "star" -- its specials too
end

local function colorOf(card: Rules.Card): Color3
	if card.trait and card.id ~= "divine" then -- that one is always the color of a Divine
		local rgb = (Traits.get(card.trait) :: any).color
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	return Dice.color(faceOf(card))
end

-- the claw's place on the page
local function clawAt(): Vector2
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(live.claw())
	return Vector2.new(seen.X, seen.Y) / live.scale
end

local function centred(name: string, size: number, layer: number, parent: Instance): Frame
	return Ui.clear({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = layer, Parent = parent })
end

-- what a die did, over the claw. The dice hit faster than words can be read, so a new one lifts those before it
local function floater(text: string, color: Color3, at: Vector2)
	local line = if live.compact then 26 else 42
	for _, old in live.said do
		old.up += line -- the claw has moved since: they stay one column
		old.label.Position = UDim2.fromOffset(at.X, at.Y - old.up)
	end
	local label = Ui.text({ Name = "Push", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(420, 60), FontFace = Theme.Fonts.hit, TextSize = if live.compact then 26 else 40, TextWrapped = false,
		TextColor3 = color, Text = text, ZIndex = 9, Parent = live.layer })
	Theme.outline(label, nil, 0.12)
	Anim.punch(label, 1.3)
	local one = { label = label, up = 0 }
	local words = live.said
	table.insert(words, one)
	if #words > 3 then
		table.remove(words, 1).label:Destroy()
	end
	task.delay(0.8, function()
		local i = table.find(words, one)
		if i then
			table.remove(words, i)
			label:Destroy()
		end
	end)
end

local RATTLE = 0.5 -- seconds between two starts of the rattle, which lasts a little longer

-- the dice tumble from the moment the claw is let go, before the server has said what they show
function Drift.open(setup: Setup)
	Drift.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	local count = setup.dice.count
	-- at the claw there is nothing but the toy and the dice, so they are as large as a row of them can be
	local gap = if compact then 12 else 26
	local size = if setup.quiet then (if compact then 62 else 116) elseif compact then 56 else 104
	live = setup :: any
	live.compact, live.scale, live.size = compact, scale, size
	live.landed, live.since, live.show = 0, os.clock(), nil
	live.depth, live.fly, live.rush = if setup.quiet then CLOSE else DEPTH, if setup.quiet then K.Chase.Fly else PACE.Fly, if setup.quiet then K.Chase.Rush else nil
	live.shoutAt = if setup.words then setup.words * Workspace.CurrentCamera.ViewportSize / scale else nil
	live.layer = Ui.clear({ Name = "Drift", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	live.folder = Instance.new("Folder")
	live.folder.Name = "ClawDice"
	live.folder.Parent = Workspace
	live.slots, live.said = {}, {}
	-- one row along the bottom, its name tags clear of the line of help (Controls.hint), centred unless the SKIP button is in the way.
	-- The title stands to its left, or above it when many dice leave no room
	local view = Workspace.CurrentCamera.ViewportSize / scale
	local wide = count * (size + gap) - gap
	local row = Vector2.new(
		if setup.quiet then view.X / 2 else math.min(view.X / 2, view.X - (if compact then 140 else 250) - wide / 2),
		view.Y - (if setup.quiet then (if compact then 34 else 58) elseif compact then 82 else 132) - size / 2
	)
	local left = row.X - wide / 2
	local above = left < (if compact then 145 else 260)
	local title = Ui.clear({ Name = "Title", AnchorPoint = if above then Vector2.new(0, 1) else Vector2.new(1, 0.5), Size = UDim2.fromOffset(if compact then 120 else 210, if compact then 34 else 56),
		Position = if above then UDim2.fromOffset(math.max(12, left - gap), row.Y - size * 0.85) else UDim2.fromOffset(left - gap, row.Y), Parent = live.layer })
	live.title = title
	local mark = Icons.new(if setup.hud then "luck" else "claw", if compact then 34 else 60, title)
	mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	local words = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.66, 1), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = if compact then 22 else 38, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = `{count} DICE!`, Parent = title })
	Theme.outline(words, nil, 0.1)
	Anim.slide(title, Vector2.new(-60, 0))
	local kind = DiceKinds.get(setup.dice.worn)
	for i = 1, count do
		local at = Vector2.new(left + size / 2 + (i - 1) * (size + gap), row.Y)
		local holder = centred("Die" .. i, size, 4, live.layer)
		holder.Position = UDim2.fromOffset(at.X, at.Y)
		local random = Random.new(i * 7 + math.floor(os.clock() * 100))
		local faces = {}
		for side = 1, 6 do
			faces[side] = TUMBLE[random:NextInteger(1, #TUMBLE)]
		end
		local die = Dice.new(setup.dice.worn, faces, live.folder)
		-- every other die leaves its kind's trail on a phone
		local aura = if Particles.phone() and i % 2 == 0 then nil else Particles.attach("dice_" .. kind.id, die.body, { scale = if compact then 0.8 else 1 })
		live.slots[i] = {
			holder = holder, at = at, die = die, aura = aura,
			spin = Vector3.new(random:NextNumber(5, 9), random:NextNumber(6, 11), random:NextNumber(2, 5)),
		}
	end
	if setup.quiet then
		title:Destroy()
		live.title = {} -- nothing to show or hide
	elseif setup.hud then
		live.skip = { root = setup.hud }
	else
		ClawHud.tip({ { "skip", "skip to the grab" } })
		live.skip = Ui.button({ parent = live.layer, face = "violet", text = "SKIP", size = if compact then UDim2.fromOffset(104, 50) else UDim2.fromOffset(150, 66),
			anchor = Vector2.new(1, 1), position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -22 else -44),
			textSize = if compact then 22 else 32 }, setup.onSkip)
		Controls.badge(live.skip, "skip")
	end
	Drift.step()
end

-- the server's cards and when each one hits
function Drift.deal(cards: { Rules.Card }, hits: { number })
	if live then
		live.cards, live.hits = cards, hits
	end
end

-- the trait a card gives, for its words
local function nameOf(card: Rules.Card): string
	local trait = Traits.get(card.trait)
	return if trait then string.upper(trait.name) else ""
end

-- at the claw: what a die did, on a plate at the side (client/DiceNotes)
local function note(i: number, card: Rules.Card)
	if not live.notes then
		local count = 0
		for _, one in live.cards do
			count += if one.id == "none" then 0 else 1
		end
		live.notes = DiceNotes.new(live.layer.Parent, live.compact, count)
	end
	local roll = DiceKinds.roll(faceOf(card)) :: DiceKinds.Roll
	local rare = Rules.rank(card) > 0
	local kind, value, icon = roll.name, roll.short, roll.icon
	if card.id == "star" then
		local stars = 0
		for k = 1, i do
			stars += if live.cards[k].star then 1 else 0
		end
		value = `{stars} OF 3`
	elseif card.id == "trait" then
		kind, value, icon = "Three stars", nameOf(card), "trait_" .. card.trait
	elseif card.id == "twin" then
		kind, value = "Three stars", "TWO TOYS"
	elseif card.id == "enchant" and card.trait then
		value, icon = nameOf(card), "trait_" .. card.trait
	elseif card.id == "grow" then
		value = "+1 SIZE"
	end
	live.notes.add({ icon = icon, kind = kind, value = value, color = colorOf(card), rare = rare or card.id == "trait" or card.id == "twin" }, clawAt())
end

local function screen(name: string, at: Vector2, options: any)
	Particles.screen(name, live.layer, UDim2.fromOffset(at.X, at.Y), options)
end

-- a die comes to rest showing its face
local function lock(i: number)
	local slot, card = live.slots[i], live.cards[i]
	local look, color, rank = LOOKS[card.id] or {}, colorOf(card), Rules.rank(card)
	local roll = DiceKinds.roll(faceOf(card)) :: DiceKinds.Roll
	local bad, plain = roll.group == "bad", card.id == "none"
	if slot.aura then
		slot.aura.rate(0.35) -- its result is what matters now
	end
	slot.locked, slot.rank = os.clock(), rank
	slot.die.land(faceOf(card))
	slot.from = slot.turned
	-- at the claw the toy hangs right over the dice, and strong lights bleach it
	slot.shine = (if rank > 0 or look.rare then 6 elseif plain then 1 else 3.5) * (if live.quiet then 0.4 else 1)
	slot.die.glow(color, slot.shine)
	Fx.play(if plain then "arrow_none" elseif bad then "arrow_stop" else "arrow_gold", (if rank > 0 or look.rare then 0.75 else 1) + (i - 1) * 0.07)
	-- a tag under it says it in words: red for a bad roll, grey when nothing happens, else in the roll's color
	local compact = live.compact
	local hue = if bad then C.red elseif plain then C.edge else color
	local wide, high = live.size + (if compact then 9 else 20), if compact then 21 else 38
	local tag = StatRow.frame({ Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, if compact then 5 else 8),
		Size = UDim2.fromOffset(wide, high), Parent = slot.holder }, hue, if compact then 1 else 2)
	local word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, if compact then -8 else -14, 1, if compact then -5 else -8),
		ZIndex = 3, FontFace = Theme.Fonts.button, TextWrapped = false, TextScaled = true, TextColor3 = if plain then C.soft else hue:Lerp(C.text, 0.55),
		Text = if look.word then string.format(look.word, nameOf(card)) else roll.short, Parent = tag })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 15 else 26, Parent = word })
	Theme.outline(word, nil, 0.12)
	Anim.punch(tag, if plain then 1.25 else 1.6)
	Particles.play(if bad then "dice_bad" elseif plain then "dice_land" else "dice_good", (slot.where or Vector3.zero) + Workspace.CurrentCamera.CFrame.LookVector * slot.side, -- behind it: its front stays clear
		
		{ color = color, accent = color:Lerp(C.text, 0.5), scale = (if live.compact then 0.8 else 1) * (if rank > 0 or look.rare then 1.7 else 1) })
	if rank > 0 or look.rare then
		screen("tierup", slot.at, { color = color, scale = if live.compact then 0.5 else 0.9 })
	end
end

-- a used die
local function spend(slot: any)
	slot.spent = true
	if slot.aura then
		slot.aura:stop()
	end
	slot.die.destroy()
	slot.holder.Visible = false
end

local function state(count: number): Rules.State
	if live.hud then
		return { toys = {}, twin = false } -- these machines keep their own
	end
	return Rules.play(live.cards, count, live.toys)
end

-- a rare die's turn: its scene, which ends with the die in the claw
-- a huge roll has the screen to itself: the other dice, SKIP and the line of help step aside
local function clear(on: boolean)
	for i, slot in live.slots do
		if not slot.spent then
			slot.holder.Visible = not on and not slot.shown
		end
	end
	if live.skip then
		live.skip.root.Visible = not on
	end
	ClawHud.quiet(on)
end

-- is a rare roll's scene on: the rings on the machine's floor are drawn over everything, so they hide for it
function Drift.showing(): boolean
	return live ~= nil and live.show ~= nil
end

-- seconds a card's own show takes: shorter once the player is in a hurry, a huge roll excepted
local function lasts(card: Rules.Card): number
	local roll = DiceKinds.roll(card.id)
	return Rules.show(K, card) * (if live.brisk and not (roll and roll.big) then K.Chase.Hurry else 1)
end

local function startShow(i: number)
	local slot, card = live.slots[i], live.cards[i]
	local alone, seconds = (DiceKinds.roll(card.id) :: DiceKinds.Roll).big == true, lasts(card)
	slot.holder.Visible, slot.shown = false, true
	live.title.Visible = false -- the scene has the screen
	for _, old in live.said do
		old.label:Destroy()
	end
	table.clear(live.said)
	if live.notes then
		live.notes.visible(false)
	end
	if slot.aura then
		slot.aura.rate(if live.quiet then 0.35 else 2) -- at the claw it would hang before the toy as mist
	end
	live.show = { at = now(), card = card, slot = slot, index = i, alone = alone, seconds = seconds,
		scene = RollShow.start({
			card = card, chance = Rules.chance(Economy, live.dice, card.id), seconds = seconds, die = slot.die,
			from = CFrame.new(slot.where or live.claw()), size = slot.side or 1, turn = slot.die.turn(1), claw = live.claw,
			layer = live.layer, folder = live.folder, compact = live.compact, crowded = not alone,
		}) }
	if alone then
		clear(true)
	end
end

local function endShow()
	local show = live.show
	live.show = nil
	show.scene.stop()
	if show.alone then
		clear(false)
	end
	live.title.Visible = show.index < #live.cards
	spend(show.slot)
	local color, at = colorOf(show.card), clawAt()
	if live.quiet then
		screen("hit_ring", at, { color = color, scale = if live.compact then 0.75 else 1.4 })
	else
		screen("tierup", at, { color = color, scale = 1.2 })
	end
	if live.quiet then
		if live.notes then
			live.notes.visible(true)
		end
		note(show.index, show.card)
	end
	live.onHit(state(show.index), show.card, color, show.index)
end

local function hit(i: number)
	local slot, card = live.slots[i], live.cards[i]
	live.landed = i
	if Rules.rank(card) > 0 then
		if live.show then
			endShow()
		end
		startShow(i)
		return
	end
	if not slot.spent then
		spend(slot)
	end
	if card.id == "none" then
		screen("miss", clawAt(), nil)
		Fx.play("arrow_fizzle")
		return
	end
	local look, color, at = LOOKS[card.id] or {}, colorOf(card), clawAt()
	if live.quiet then
		-- at the claw the toy is right there: a ring round it says it was hit, and it stays in sight
		screen("hit_ring", at, { color = color, scale = (if live.compact then 0.55 else 1) * (if look.rare then 1.3 else 1) })
	else
		screen(if look.rare then "tierup" elseif look.shout then "good" else "tap", at, { color = color, scale = 1.2 })
	end
	local shout = look.shout
	if live.quiet then
		note(i, card)
	elseif look.rare then
		ClawHud.pop(string.format(look.rare, nameOf(card)), color:Lerp(C.text, 0.25), math.max(0.9, Rules.show(K, card)))
	elseif shout then
		floater(
			shout,
			color,
			if live.shoutAt
				then live.shoutAt
				else at + Vector2.new(0, if live.compact then 44 else 84)
		)
	end
	if card.id ~= "star" or live.quiet then
		live.onHit(state(i), card, color, i)
	end
end

-- where die `i` is now: falling in, tumbling, settling on its face, or flying into the claw
local function move(i: number, left: number?)
	local slot = live.slots[i]
	if slot.spent or slot.shown then
		return
	end
	if live.show and live.show.alone then
		slot.die.set(Workspace.CurrentCamera.CFrame * CFrame.new(0, 0, 20), 0.5) -- behind the camera while a huge roll plays
		return
	end
	local clock = os.clock()
	local rest, pixel = Dice.at(slot.at.X * live.scale, slot.at.Y * live.scale, live.depth)
	local size = live.size * live.scale * pixel
	local turn: CFrame
	local lift = 0
	if not slot.locked then
		local t = clock - live.since
		turn = CFrame.Angles(t * slot.spin.X, t * slot.spin.Y, t * slot.spin.Z)
		slot.turned = turn
		-- dropping in, then bouncing on the spot
		local f = math.clamp(t / DROP, 0, 1)
		-- at the claw they come up from below, clear of the toy
		lift = if Anim.reduced() then 0 else (1 - f * f) * (if live.quiet then -2.6 else 6) + f * math.abs(math.sin(clock * 9 + i)) * 0.35
	else
		local f = math.clamp((clock - slot.locked) / SETTLE, 0, 1)
		local eased = 1 - (1 - f) ^ 3
		local rested = TILT * slot.die.turn(1)
		turn = slot.from:Lerp(rested, eased)
		-- a punch as it lands, then a slow breathing wobble
		size *= 1 + 0.35 * math.sin(f * math.pi)
		if f >= 1 then
			turn = CFrame.Angles(math.sin(clock * 2.4 + i) * 0.04, math.sin(clock * 1.7 + i * 2) * 0.05, 0) * rested
			lift = math.sin(clock * 3 + i) * 0.04
			-- the next one to go is a rare roll: it rattles harder and harder until it does
			local wait = if slot.rank > 0 and i == live.landed + 1 and not live.show then 1 - math.clamp((live.hits[i] - now()) / Rules.gap(K, live.cards[i], #live.cards, live.rush), 0, 1) else 0
			if wait > 0 and not Anim.reduced() then
				turn *= CFrame.Angles(math.sin(clock * 47) * 0.22 * wait, math.sin(clock * 39) * 0.22 * wait, math.cos(clock * 53) * 0.22 * wait)
				size *= 1 + 0.25 * wait
				lift += 0.35 * wait
			end
		end
	end
	local cf = (rest * CFrame.new(0, lift * size, 0)).Position
	-- it faces the player, wherever in the row it is
	local camera = Workspace.CurrentCamera.CFrame
	local rotation = CFrame.lookAt(Vector3.zero, cf - camera.Position, camera.UpVector).Rotation
	if left then
		local card = live.cards[i]
		if not slot.flew then
			slot.flew = true
			slot.holder.Visible = false
			if live.quiet and slot.aura then
				slot.aura.rate(0) -- its mist and glints would stay hanging before the toy
			end
			Fx.play("arrow_fly")
		end
		local t = 1 - math.clamp(left / live.fly, 0, 1)
		if live.quiet then
			-- into the toy in a bow from its own side, toward the player first: it crosses the screen in full view, and grows
			-- before it goes in
			local to = live.claw()
			local side = camera.RightVector * (if slot.at.X * live.scale < Workspace.CurrentCamera.ViewportSize.X / 2 then -1 else 1)
			local over = cf:Lerp(to, 0.45) + side * 0.95 - camera.LookVector * 0.5
			local f = t * t * (3 - 2 * t) * 0.65 + t * 0.35
			cf = cf:Lerp(over, f):Lerp(over:Lerp(to, f), f)
			turn = CFrame.Angles(f * 5.5, f * 7, 0) * turn
			slot.die.glow(colorOf(card), slot.shine * (1 - t)) -- out by the time it is at the toy
			size *= 1 + 0.3 * math.sin(math.min(1, t * 1.25) * math.pi) - 0.55 * math.max(0, t - 0.75) * 4 * 0.8
		else
			-- a small wind-up away from the claw, then in, spinning and shrinking
			cf = cf:Lerp(live.claw(), t * t * (2.6 * t - 1.6))
			turn = CFrame.Angles(t * 7, t * 9, 0) * turn
			size *= 1 - 0.6 * t
		end
		local seen = Workspace.CurrentCamera:WorldToViewportPoint(cf)
		if not live.quiet or t < 0.65 then -- none over the toy
			screen("trail", Vector2.new(seen.X, seen.Y) / live.scale, { color = colorOf(card), amount = 0.5 })
		end
	end
	slot.where, slot.side = cf, size
	slot.die.set(CFrame.new(cf) * rotation * turn, size)
end

function Drift.step()
	local s = live
	if not s then
		return
	end
	local time = now()
	if s.cards then
		for i, slot in s.slots do
			-- they stop one by one, the last a moment before the first one leaves
			if not slot.locked and time >= s.hits[1] - Rules.gap(K, s.cards[1], #s.cards, s.rush) - PACE.Wait - PACE.Stop * (#s.slots - i) / math.max(#s.slots - 1, 1) then
				lock(i)
			end
		end
		if s.show and time >= s.show.at + s.show.seconds then
			endShow()
		end
		while s.hits[s.landed + 1] and time >= s.hits[s.landed + 1] do
			hit(s.landed + 1)
		end
	end
	-- the rattle, for as long as one still tumbles
	local clock = os.clock()
	if clock >= (s.rattle or 0) and not s.slots[#s.slots].locked then
		s.rattle = clock + RATTLE
		Fx.play("dice_tumble", 0.95 + math.random() * 0.1)
	end
	for i, slot in s.slots do
		local left: number? = nil
		local card = s.cards and s.cards[i]
		if i > s.landed and card and slot.locked and slot.rank == 0 and s.hits[i] - time <= s.fly then
			left = s.hits[i] - time
		end
		move(i, left)
	end
	if s.show then
		s.show.scene.step(time - s.show.at)
	end
	Dice.flush()
end

-- A press: true when the rest may be skipped. A huge roll is always seen: with one still to come, the dice
-- before it are taken as read and its scene starts right away.
function Drift.skip(): boolean
	local s = live
	if not s or not s.cards then
		return false
	end
	local function big(card: Rules.Card): boolean
		local roll = DiceKinds.roll(card.id)
		return roll ~= nil and roll.big == true
	end
	if s.show and big(s.show.card) then
		return false
	end
	for i = s.landed + 1, #s.cards do
		if big(s.cards[i]) then
			local sooner = s.hits[i] - now() - 0.6
			if sooner <= 0 then
				return false
			end
			if s.show then
				endShow()
			end
			for k = s.landed + 1, i - 1 do
				if not s.slots[k].spent then
					spend(s.slots[k])
				end
			end
			for k = i, #s.cards do
				if not s.slots[k].locked then
					lock(k)
				end
			end
			s.landed = i - 1
			s.hits = table.clone(s.hits)
			for k = i, #s.hits do
				s.hits[k] -= sooner
			end
			if i > 1 then
				s.onHit(state(i - 1), s.cards[i - 1], colorOf(s.cards[i - 1]), i - 1)
			end
			return false
		end
	end
	return true
end

-- A press at the claw: nothing is left out, it only goes faster. The dice show what they rolled at once and fly in right after
-- each other; a huge roll keeps its time.
function Drift.hurry()
	local s = live
	if not s or not s.cards or s.brisk then
		return
	end
	s.brisk = true
	local at = now() + 0.12 + s.fly
	if s.show and not s.show.alone then
		s.show.seconds = math.min(s.show.seconds, now() - s.show.at + 0.25)
	elseif s.show then
		at = math.max(at, s.show.at + s.show.seconds)
	end
	s.hits = table.clone(s.hits)
	for k = s.landed + 1, #s.cards do
		if not s.slots[k].locked then
			lock(k)
		end
		at += if Rules.rank(s.cards[k]) > 0 then Rules.gap(K, s.cards[k], #s.cards, s.rush) else 0.08
		s.hits[k] = math.min(at, s.hits[k])
		at = s.hits[k] + lasts(s.cards[k])
	end
end

function Drift.done(): boolean
	return live == nil or (live.cards ~= nil and live.landed >= #live.cards and now() >= live.hits[#live.hits] + lasts(live.cards[#live.cards]) + PACE.Settle)
end

-- the machine once every card has hit
function Drift.finish(): Rules.State
	return state(#live.cards)
end

-- the whole throw, for a machine whose scene waits for it. False when the server's word never came
function Drift.run(lost: number): boolean
	local waited = os.clock()
	while live and not Drift.done() do
		if not live.cards and os.clock() - waited > lost then
			return false
		end
		Drift.step()
		RunService.RenderStepped:Wait()
	end
	return true
end

function Drift.close()
	if live then
		if live.show then
			live.show.scene.stop()
		end
		for _, slot in live.slots do
			if slot.aura and not slot.spent then
				slot.aura:stop()
			end
		end
		if live.notes then
			live.notes.leave()
		end
		live.folder:Destroy()
		live.layer:Destroy()
		live = nil
		ClawHud.quiet(false)
		ClawHud.tip("")
	end
end

return Drift
