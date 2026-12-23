-- The arrow cards on screen: four cards spin and stop, then each arrow flies to the claw and pushes
-- it. A press as an arrow hits braces the claw. The rules are in Shared/Drift; ClawGame owns the
-- claw and hears where it should hang through `onPush`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Drift"))
local Economy = require(Shared:WaitForChild("Economy"))
local Grip = require(Shared:WaitForChild("Grip"))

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
local HOOP = 1.7 -- how much wider the hoop around the claw starts
local COLORS: { [string]: Color3 } = { up = C.blue, down = C.pink, left = C.green, right = Theme.hex("FF9A2E"), none = C.edge }

local Drift = {}

export type Setup = {
	level: number, -- of the claw upgrade
	tier: number,
	x: number, -- where the claw was let go
	z: number,
	claw: () -> Vector3, -- where it hangs now, in the world
	onPush: (x: number, z: number, card: Rules.Card, fresh: boolean) -> (), -- fresh: an arrow just hit
	onSkip: () -> (),
}

local live: any = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function iconOf(card: Rules.Card): string
	return if card.way == "none" then "drift_none" elseif card.gold then "gold_" .. card.way else "drift_" .. card.way
end

local function colorOf(card: Rules.Card): Color3
	return if card.gold then C.gold else COLORS[card.way]
end

Drift.color = colorOf

-- the claw's place on the page
-- where the claw is on the page, held low enough that the whole hoop round it shows
local function clawAt(): Vector2
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(live.claw())
	local at = Vector2.new(seen.X, seen.Y) / live.scale
	return Vector2.new(at.X, math.max(at.Y, (live.hoopSize or 0) * (1 + HOOP) / 2 + 6))
end

local function centred(name: string, size: number, layer: number, parent: Instance): Frame
	return Ui.clear({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = layer, Parent = parent })
end

local function picture(name: string, size: number, parent: Instance): GuiObject
	local icon = Icons.new(name, size, parent)
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	return icon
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
	live.opened, live.landed, live.results, live.braces = now(), 0, {}, table.create(count, 0)
	live.layer = Ui.clear({ Name = "Drift", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	live.slots = {}
	-- one row along the bottom, centred, above the line of help; the title stands to its left
	local view = Workspace.CurrentCamera.ViewportSize / scale
	local row = Vector2.new(view.X / 2, view.Y - (if compact then 44 else 74) - size / 2)
	local left = row.X - (count * (size + gap) - gap) / 2
	local title = Ui.clear({ Name = "Title", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(if compact then 140 else 248, if compact then 34 else 56),
		Position = UDim2.fromOffset(left - gap, row.Y), Parent = live.layer })
	local mark = Icons.new("brace", if compact then 34 else 60, title)
	mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	local words = Ui.text({ Position = UDim2.fromScale(0.28, 0), Size = UDim2.fromScale(0.72, 1), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = if compact then 20 else 36, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "HOLD ON!", Parent = title })
	Theme.outline(words, nil, 0.1)
	Anim.slide(title, Vector2.new(-60, 0))
	for i = 1, count do
		local at = Vector2.new(left + size / 2 + (i - 1) * (size + gap), row.Y)
		local holder = centred("Card" .. i, size, 4, live.layer)
		holder.Position = UDim2.fromOffset(at.X, at.Y)
		local plate, rim = Ui.card({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ClipsDescendants = true, Parent = holder }, C.edge)
		local reel = {}
		for _, way in Rules.Ways do
			table.insert(reel, picture("drift_" .. way, size * 0.84, plate))
		end
		table.insert(reel, picture("drift_none", size * 0.84, plate))
		live.slots[i] = { holder = holder, plate = plate, rim = rim, reel = reel, at = at, turn = i * 2 }
		Anim.open(holder)
	end
	local width = if compact then 58 else 96
	live.hoop = centred("Hoop", width, 5, live.layer)
	Ui.round(999, live.hoop)
	live.hoopStroke = Ui.border(live.hoop, if compact then 4 else 7, C.text)
	live.hoop.Visible = false
	live.hoopSize = width
	local last = UserInputService:GetLastInputType()
	local pad = last ~= nil and string.find(last.Name, "Gamepad") ~= nil
	ClawHud.tip(if pad then "Press A as an arrow hits to brace. B skips."
		elseif UserInputService.TouchEnabled then "Tap as an arrow hits to brace"
		else "Press SPACE or click as an arrow hits to brace. F skips.")
	Ui.button({ parent = live.layer, face = "violet", text = "SKIP", size = if compact then UDim2.fromOffset(104, 50) else UDim2.fromOffset(150, 66),
		anchor = Vector2.new(1, 1), position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -22 else -44),
		textSize = if compact then 22 else 32 }, setup.onSkip)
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

local function lock(i: number)
	local slot, card = live.slots[i], live.cards[i]
	for _, icon in slot.reel do
		icon:Destroy()
	end
	slot.locked = true
	slot.icon = picture(iconOf(card), live.size * 0.9, slot.plate)
	slot.rim(colorOf(card))
	Anim.punch(slot.holder, if card.gold then 1.4 else 1.2)
	Fx.play(if card.way == "none" then "arrow_none" elseif card.gold then "arrow_gold" else "arrow_stop", 1 + (i - 1) * 0.07)
	if card.way ~= "none" then
		Particles.screen(if card.gold then "perfect" else "tap", live.layer, slot.holder.Position, { color = colorOf(card), scale = if live.compact then 0.6 else 1 })
	end
end

-- a used card
local function leave(slot: any)
	Anim.fade(slot.holder, false, 0.3)
	task.delay(0.3, function()
		slot.holder.Visible = false
	end)
end

local function push(fresh: boolean)
	local card = live.cards[live.landed]
	local x, z = Rules.land(K, Economy, live.cards, live.results, live.landed, live.tier, live.level, live.x, live.z)
	live.onPush(x, z, card, fresh)
end

local function hit(i: number)
	local slot, card = live.slots[i], live.cards[i]
	live.landed = i
	if card.way == "none" then
		Anim.shake(slot.holder)
		Particles.screen("miss", live.layer, slot.holder.Position)
		Fx.play("arrow_fizzle")
		leave(slot)
		return
	end
	if slot.flying then
		slot.flying:Destroy()
		slot.flying = nil
	end
	live.hoop.Visible = false
	local at = clawAt()
	Particles.screen(if live.results[i] then "good" else "tap", live.layer, UDim2.fromOffset(at.X, at.Y), { color = colorOf(card) })
	if card.gold then
		floater(`+{math.round(Economy.Drift.goldValue * 100)}% VALUE!`, C.gold, at + Vector2.new(0, if live.compact then 44 else 84))
	end
	push(true)
end

local function fly(i: number, left: number)
	local slot, card = live.slots[i], live.cards[i]
	if not slot.flying then
		slot.flying = centred("Arrow" .. i, live.size, 7, live.layer)
		slot.icon:Destroy()
		picture(iconOf(card), live.size, slot.flying)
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
			if s.cards and time >= s.hits[1] - (if s.cards[1].way == "none" then PACE.Blank else PACE.Gap) - PACE.Wait - PACE.LockGap * (#s.slots - i) then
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
	if not card or card.way == "none" or not s.slots[i].locked then
		return
	end
	local left = s.hits[i] - time
	if left <= PACE.Fly then
		fly(i, left)
	end
	-- a hoop closes on the claw just as the arrow gets there
	local window = Economy.Drift.good * Grip.grow(Economy, s.level)
	local at, wide = clawAt(), s.hoopSize * (1 + HOOP * left / PACE.Gap)
	s.hoop.Visible = s.results[i] == nil and s.braces[i] == 0
	s.hoop.Position, s.hoop.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(wide, wide)
	s.hoopStroke.Color = if left <= window then C.gold else colorOf(card)
end

-- braces against the arrow nearest its hit; each arrow takes one press
function Drift.press()
	local s = live
	if not s or not s.cards then
		return
	end
	local time = now()
	local best, bestOff = nil, math.huge
	for i, card in s.cards do
		local off = time - s.hits[i]
		local late = Economy.Drift.good * Grip.grow(Economy, s.level)
		if card.way ~= "none" and s.braces[i] == 0 and off >= -PACE.Early and off <= late and math.abs(off) < bestOff then
			best, bestOff = i, math.abs(off)
		end
	end
	if not best then
		return
	end
	local result = Rules.judge(Economy, time - s.hits[best], s.level)
	s.braces[best], s.results[best] = time, result
	local at = clawAt() + Vector2.new(0, if s.compact then -44 else -84)
	if result then
		floater(if result == "Perfect" then "ROCK SOLID!" else "BRACED!", if result == "Perfect" then C.gold else C.green, at)
		Fx.play(if result == "Perfect" then "brace_perfect" else "brace_good")
		Particles.play("brace", s.claw(), { color = if result == "Perfect" then C.gold else C.green })
		if best <= s.landed then
			push(false) -- a little late: the claw is pulled back some of the way
		end
	else
		floater("TOO SOON!", C.red, at)
		Fx.play("brace_early")
	end
end

function Drift.done(): boolean
	return live == nil or (live.cards ~= nil and live.landed >= #live.cards and now() >= live.hits[#live.hits] + PACE.Settle)
end

-- when each arrow was braced, and where the claw ends up once every card has hit
function Drift.finish(): ({ number }, number, number)
	local s = live
	local x, z = Rules.land(K, Economy, s.cards, s.results, #s.cards, s.tier, s.level, s.x, s.z)
	return s.braces, x, z
end

function Drift.close()
	if live then
		live.layer:Destroy()
		live = nil
		ClawHud.endGrip()
	end
end

return Drift
