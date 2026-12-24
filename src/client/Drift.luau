-- The roll on screen: five 3D dice tumble, land one by one, then each flies into the claw and does what its
-- face says. The rules are in Shared/Drift and the dice's looks in client/Dice; ClawGame owns the claw and
-- the toys and hears of each hit through `onHit`.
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
local Dice = require(script.Parent.Dice)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local K = Config.Claw
local PACE = K.Drift
local DEPTH = 7 -- studs ahead of the camera the dice hang: in front of the whole machine
local SETTLE = 0.28 -- seconds a die takes to come to rest on its face
local DROP = 0.45 -- seconds the dice take to fall into their row
local TILT = CFrame.Angles(math.rad(16), math.rad(-18), 0) -- so three sides of a resting die show
-- `word` is under the die once it stops, `shout` over the claw when it hits, `rare` across the screen
local LOOKS: { [string]: { word: string?, shout: string?, rare: string? } } = {
	push = {},
	none = {},
	star = { word = "STAR" },
	gold = { word = `+{math.round(Economy.Drift.goldValue * 100)}%%`, shout = `+{math.round(Economy.Drift.goldValue * 100)}% VALUE!` },
	pull = { word = "PULL", shout = "PULLED BACK!" },
	twin = { word = "TWIN", rare = "TWO TOYS!" },
	trait = { word = "ALL %s", rare = "ALL %s!" },
	scramble = { word = "SCRAMBLE", rare = "SCRAMBLE!" },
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
	first: boolean?, -- the player's first claw play: the dice are explained and cannot be skipped
}

local live: any = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- the face a die shows for its card
local function faceOf(card: Rules.Card): string
	return if card.id == "push" then card.way :: string elseif card.id == "none" then "hold"
		elseif (card.id == "gold" or card.id == "pull") and not card.star then card.id else "star"
end

local function colorOf(card: Rules.Card): Color3
	if card.trait then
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

-- the dice tumble from the moment the claw is let go, before the server has said what they show
function Drift.open(setup: Setup)
	Drift.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	local count = Economy.Drift.cards
	local size, gap = if compact then 56 else 92, if compact then 16 else 34
	live = setup :: any
	live.compact, live.scale, live.size = compact, scale, size
	live.landed, live.since = 0, os.clock()
	live.layer = Ui.clear({ Name = "Drift", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	live.folder = Instance.new("Folder")
	live.folder.Name = "ClawDice"
	live.folder.Parent = Workspace
	live.slots = {}
	-- one row along the bottom, centred, above the line of help; the title stands to its left
	local view = Workspace.CurrentCamera.ViewportSize / scale
	local row = Vector2.new(view.X / 2, view.Y - (if compact then 62 else 108) - size / 2)
	local left = row.X - (count * (size + gap) - gap) / 2
	local title = Ui.clear({ Name = "Title", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(if compact then 120 else 210, if compact then 34 else 56),
		Position = UDim2.fromOffset(left - gap, row.Y), Parent = live.layer })
	local mark = Icons.new("claw", if compact then 34 else 60, title)
	mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	local words = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.66, 1), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = if compact then 22 else 38, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "DICE!", Parent = title })
	Theme.outline(words, nil, 0.1)
	Anim.slide(title, Vector2.new(-60, 0))
	for i, die in Rules.dice(Economy, setup.level) do
		local at = Vector2.new(left + size / 2 + (i - 1) * (size + gap), row.Y)
		local holder = centred("Die" .. i, size, 4, live.layer)
		holder.Position = UDim2.fromOffset(at.X, at.Y)
		local random = Random.new(i * 7 + math.floor(os.clock() * 100))
		live.slots[i] = {
			holder = holder, at = at, die = Dice.new(die.faces, Dice.Rims[die.id], live.folder),
			spin = Vector3.new(random:NextNumber(5, 9), random:NextNumber(6, 11), random:NextNumber(2, 5)),
		}
	end
	local last = UserInputService:GetLastInputType()
	local pad = last ~= nil and string.find(last.Name, "Gamepad") ~= nil
	if setup.first then
		ClawHud.tip("The dice push the claw. You win the toy it ends on.")
	else
		ClawHud.tip(if pad then "B skips to the grab" elseif UserInputService.TouchEnabled then "Tap to skip to the grab" else "Click or press F to skip to the grab")
		Ui.button({ parent = live.layer, face = "violet", text = "SKIP", size = if compact then UDim2.fromOffset(104, 50) else UDim2.fromOffset(150, 66),
			anchor = Vector2.new(1, 1), position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -22 else -44),
			textSize = if compact then 22 else 32 }, setup.onSkip)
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

local function screen(name: string, at: Vector2, options: any)
	Particles.screen(name, live.layer, UDim2.fromOffset(at.X, at.Y), options)
end

-- a die comes to rest showing its face
local function lock(i: number)
	local slot, card = live.slots[i], live.cards[i]
	local look, color = LOOKS[card.id], colorOf(card)
	slot.locked = os.clock()
	slot.face = faceOf(card)
	slot.from = slot.turned
	slot.die.glow(color, if look.rare then 6 elseif card.id == "none" then 1 else 3.5)
	Fx.play(if card.id == "none" then "arrow_none" elseif look.word then "arrow_gold" else "arrow_stop", (if look.rare then 0.75 else 1) + (i - 1) * 0.07)
	if look.word then
		local word = Ui.text({ Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), ZIndex = 6,
			Size = UDim2.fromOffset(live.size * 1.3, live.size * 0.3), FontFace = Theme.Fonts.button, TextWrapped = false,
			TextScaled = true, TextColor3 = color:Lerp(C.text, 0.45), Text = string.format(look.word, nameOf(card)), Parent = slot.holder })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if live.compact then 14 else 24, Parent = word })
		Theme.outline(word, nil, 0.14)
		Anim.punch(word, 1.6)
	end
	screen(if look.rare then "tierup" elseif look.word then "perfect" else "tap", slot.at,
		{ color = color, scale = (if live.compact then 0.55 else 0.9) * (if look.rare then 1.8 else 1) })
end

-- a used die
local function spend(slot: any)
	slot.spent = true
	slot.die.destroy()
	slot.holder.Visible = false
end

local function state(count: number): Rules.State
	return Rules.play(K, Economy, live.cards, count, live.x, live.z, live.toys)
end

local function hit(i: number)
	local slot, card = live.slots[i], live.cards[i]
	live.landed = i
	if card.id == "none" or card.id == "star" then
		-- it stays where it is, then fizzles away
		screen("miss", slot.at, nil)
		Fx.play("arrow_fizzle")
		spend(slot)
		if card.id == "none" then
			return
		end
	elseif not slot.spent then
		spend(slot)
	end
	local look, color, at = LOOKS[card.id], colorOf(card), clawAt()
	screen(if look.rare then "tierup" elseif look.shout then "good" else "tap", at, { color = color, scale = 1.2 })
	if look.rare then
		ClawHud.pop(string.format(look.rare, nameOf(card)), color:Lerp(C.text, 0.25), Rules.show(K, card))
	elseif look.shout then
		floater(look.shout, color, at + Vector2.new(0, if live.compact then 44 else 84))
	end
	if card.id ~= "star" then
		live.onHit(state(i), card, color)
	end
end

-- where die `i` is now: falling in, tumbling, settling on its face, or flying into the claw
local function move(i: number, left: number?)
	local slot = live.slots[i]
	if slot.spent then
		return
	end
	local clock = os.clock()
	local rest, pixel = Dice.at(slot.at.X * live.scale, slot.at.Y * live.scale, DEPTH)
	local size = live.size * live.scale * pixel
	local turn: CFrame
	local lift = 0
	if not slot.locked then
		local t = clock - live.since
		turn = CFrame.Angles(t * slot.spin.X, t * slot.spin.Y, t * slot.spin.Z)
		slot.turned = turn
		-- dropping in, then bouncing on the spot
		local f = math.clamp(t / DROP, 0, 1)
		lift = if Anim.reduced() then 0 else (1 - f * f) * 6 + f * math.abs(math.sin(clock * 9 + i)) * 0.35
	else
		local f = math.clamp((clock - slot.locked) / SETTLE, 0, 1)
		local eased = 1 - (1 - f) ^ 3
		local rested = TILT * slot.die.turn(slot.face)
		turn = slot.from:Lerp(rested, eased)
		-- a punch as it lands, then a slow breathing wobble
		size *= 1 + 0.35 * math.sin(f * math.pi)
		if f >= 1 then
			turn = CFrame.Angles(math.sin(clock * 2.4 + i) * 0.08, math.sin(clock * 1.7 + i * 2) * 0.12, 0) * rested
			lift = math.sin(clock * 3 + i) * 0.04
		end
	end
	local cf = (rest * CFrame.new(0, lift * size, 0)).Position
	local rotation = Workspace.CurrentCamera.CFrame.Rotation
	if left then
		local card = live.cards[i]
		if not slot.flew then
			slot.flew = true
			slot.holder.Visible = false
			Fx.play("arrow_fly")
		end
		local t = 1 - math.clamp(left / PACE.Fly, 0, 1)
		-- a small wind-up away from the claw, then in, spinning and shrinking
		local f = t * t * (2.6 * t - 1.6)
		cf = cf:Lerp(live.claw(), f)
		turn = CFrame.Angles(t * 7, t * 9, 0) * turn
		size *= 1 - 0.6 * t
		local seen = Workspace.CurrentCamera:WorldToViewportPoint(cf)
		screen("trail", Vector2.new(seen.X, seen.Y) / live.scale, { color = colorOf(card), amount = 0.8 })
	end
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
			if not slot.locked and time >= s.hits[1] - Rules.gap(K, s.cards[1]) - PACE.Wait - PACE.LockGap * (#s.slots - i) then
				lock(i)
			end
		end
		while s.hits[s.landed + 1] and time >= s.hits[s.landed + 1] do
			hit(s.landed + 1)
		end
	end
	local next = s.landed + 1
	for i, slot in s.slots do
		local left: number? = nil
		local card = s.cards and s.cards[i]
		if i == next and card and slot.locked and card.id ~= "none" and card.id ~= "star" and s.hits[i] - time <= PACE.Fly then
			left = s.hits[i] - time
		end
		move(i, left)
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
		live.folder:Destroy()
		live.layer:Destroy()
		live = nil
		ClawHud.tip("")
	end
end

return Drift
