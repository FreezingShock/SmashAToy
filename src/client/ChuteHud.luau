-- The Worker Chute's screen, drawn on the claw game's page (ClawHud). One row at the top middle counts rarity,
-- stars, level and trait; what a door gives floats up to its label there. Under it the floors done and, for a
-- moment, what the floor brings. The fan is at the right thumb, SKIP in the corner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local WorkerRoll = require(Shared:WaitForChild("WorkerRoll"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local ChuteHud = {}

export type Tally = { rarity: number, stars: number, sparks: number, level: number }

local EVENT_COLORS: { [string]: Color3 } = { calm = C.edge, wind_left = C.blue, wind_right = C.blue, shift = C.pink, gold = C.gold, twin = Theme.Faces.violet[1] }

local FLIGHT = 0.42 -- seconds from the door to its label

local live: any = nil

local function pick(phone: any, wide: any): any
	return if live.compact then phone else wide
end

function ChuteHud.rarityColor(rarity: number): Color3
	return WorkerCard.rgb(Rarity.Info[Economy.ToyTiers[rarity].rarity].trim)
end

-- The four things a ride adds up, in a row at the top middle. `door` is the door that adds to it.
local TALLY = { { door = "up", title = "RARITY" }, { door = "star", title = "STARS" }, { door = "coffee", title = "LEVEL" }, { door = "spark", title = "TRAIT" } }

local function valueOf(door: string, ride: Tally): (string, Color3)
	if door == "up" then
		return string.upper(Economy.ToyTiers[ride.rarity].rarity), ChuteHud.rarityColor(ride.rarity)
	elseif door == "star" then
		return `{math.min(ride.stars, Workers.MaxStars)} OF {Workers.MaxStars}`, C.gold
	elseif door == "coffee" then
		return tostring(math.min(ride.level, Workers.MaxLevel)), C.blue
	end
	return if ride.sparks == 0 then "NONE" elseif ride.sparks == 1 then "YES" else `BEST OF {ride.sparks}`, C.pink
end

function ChuteHud.open(actions: { fan: () -> (), skip: () -> () })
	ChuteHud.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	live = { compact = compact, scale = scale, boxes = {} }
	local layer = Ui.clear({ Name = "Chute", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	live.layer = layer
	local top, high, gap = math.max(pick(8, 18), HudLayout.underBar(scale) - pick(30, 44)), pick(52, 90), pick(6, 12)
	local first, wide = pick(142, 240), pick(96, 172) -- the rarity's name is the longest word
	local row = Ui.clear({ Name = "RideTally", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top), Size = UDim2.fromOffset(first + (wide + gap) * 3, high), ZIndex = 4, Parent = layer })
	live.middle = top + high / 2
	for i, spec in TALLY do
		local w = if i == 1 then first else wide
		local x = if i == 1 then 0 else first + gap + (i - 2) * (wide + gap)
		-- the holder keeps the place, the card in it jumps
		local holder = Ui.clear({ Name = spec.door, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, x + w / 2, 0.5, 0), Size = UDim2.fromOffset(w, high), Parent = row })
		local card, rim = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Parent = holder }, C.edge)
		local art = pick(36, 62)
		local words = Ui.clear({ Position = UDim2.fromOffset(art + pick(6, 12), 0), Size = UDim2.new(1, -art - pick(12, 22), 1, 0), ZIndex = 2, Parent = card })
		Ui.text({ Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.26), FontFace = Theme.Fonts.button, TextSize = pick(11, 17), TextColor3 = C.soft, TextWrapped = false, Text = spec.title, Parent = words })
		local value = Ui.text({ Name = "Value", Position = UDim2.fromScale(0, 0.36), Size = UDim2.fromScale(1, 0.52), FontFace = Theme.Fonts.value, TextScaled = true, TextWrapped = false, Text = "", Parent = words })
		Ui.make("UITextSizeConstraint", { MaxTextSize = pick(23, 40), Parent = value })
		Theme.outline(value, nil, 0.08)
		live.boxes[spec.door] = { holder = holder, middle = x + w / 2 - (first + (wide + gap) * 3) / 2, card = card, rim = rim, value = value, art = art, icon = nil, pictured = "" }
	end
	-- how far down
	live.pips = Ui.clear({ Name = "Floors", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + high + pick(7, 12)), Size = UDim2.fromOffset(pick(150, 250), pick(14, 22)), ZIndex = 4, Parent = layer })
	live.pip = {}
	for i = 1, WorkerRoll.Floors do
		local size = pick(13, 20)
		local dot = Ui.box({ Name = "Pip" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((i - 0.5) / WorkerRoll.Floors, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.well, Parent = live.pips }, 999)
		live.pip[i] = { dot = dot, rim = Ui.border(dot, 3, C.edge) }
	end
	live.event = Ui.clear({ Name = "Event", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + high + pick(27, 44)), Size = UDim2.fromOffset(pick(250, 420), pick(42, 76)), ZIndex = 4, Parent = layer })
	live.skip = Ui.button({ parent = layer, face = "violet", text = "SKIP", size = pick(UDim2.fromOffset(96, 46), UDim2.fromOffset(150, 66)), anchor = Vector2.new(1, 0),
		position = pick(UDim2.new(1, -20, 0, 12), UDim2.new(1, -34, 0, 28)), textSize = pick(21, 32) }, actions.skip)
	live.fan = Ui.button({ parent = layer, face = "yellow", text = "FAN", icon = "fan", size = pick(UDim2.fromOffset(150, 70), UDim2.fromOffset(250, 104)), anchor = Vector2.new(1, 1),
		position = UDim2.new(1, pick(-26, -44), 1, pick(-22, -44)), textSize = pick(28, 46) }, actions.fan)
	live.fan.root.Name = "Fan"
	local _, set = Ui.bar(live.fan.body, UDim2.new(0, 10, 0, pick(-14, -22)), UDim2.new(1, -20, 0, pick(8, 14)), "cyan")
	live.time = set
	live.fan.root.Visible = false
end

function ChuteHud.close()
	if live then
		live.layer:Destroy()
		live = nil
	end
end

-- What the floor brings, for a moment under the row. A calm one says nothing.
function ChuteHud.event(id: string, floor: number)
	if not live then
		return
	end
	local holder = live.event
	holder:ClearAllChildren()
	if id == "calm" then
		return
	end
	local event = WorkerRoll.event(id)
	local color = EVENT_COLORS[id] or C.edge
	local card = Ui.card({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = holder }, color)
	Ui.make("UIGradient", { Color = ColorSequence.new(color:Lerp(C.window, 0.4), C.window), Parent = card })
	local art = pick(38, 64)
	local icon = Icons.new(event.icon, art, card)
	icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, pick(8, 12), 0.5, 0), 2
	local x = art + pick(16, 24)
	Ui.text({ Position = UDim2.new(0, x, 0.1, 0), Size = UDim2.new(1, -x - 8, 0.5, 0), FontFace = Theme.Fonts.heading, TextSize = pick(20, 34), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = string.upper(event.name), ZIndex = 2, Parent = card })
	Ui.text({ Position = UDim2.new(0, x, 0.6, 0), Size = UDim2.new(1, -x - 8, 0.28, 0), FontFace = Theme.Fonts.body, TextSize = pick(12, 18), TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false, Text = event.about, ZIndex = 2, Parent = card })
	Anim.open(card, { from = 0.7 })
	Fx.play(if id == "gold" then "arrow_gold" else "arrow_stop", 1 + floor * 0.05)
	task.delay(0.75, function()
		if card.Parent then
			Anim.hide(card)
		end
	end)
end

-- puts a value on its label; `loud` makes the label jump
local function write(door: string, text: string, color: Color3, picture: string, loud: boolean)
	local box = live.boxes[door]
	box.value.Text, box.value.TextColor3 = text, color:Lerp(C.text, 0.45)
	if box.pictured ~= picture then
		if box.icon then
			box.icon:Destroy()
		end
		box.pictured = picture
		box.icon = Icons.new(picture, box.art, box.card)
		box.icon.AnchorPoint, box.icon.Position, box.icon.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, pick(5, 9), 0.5, 0), 2
	end
	if loud then
		box.rim(color)
		box.card.BackgroundColor3 = color:Lerp(C.window, 0.25)
		Anim.tween(box.card, 0.5, { BackgroundColor3 = color:Lerp(C.window, 0.8) })
		Anim.punch(box.holder, 1.32)
		Particles.screen("good", box.holder, UDim2.fromScale(0.5, 0.5), { color = color })
	end
end

local function show(door: string, ride: Tally, loud: boolean)
	local text, color = valueOf(door, ride)
	local picture = if door == "up" then "shard_" .. string.lower(Economy.ToyTiers[ride.rarity].rarity) elseif door == "star" then "star" elseif door == "coffee" then "xp" else "shiny"
	write(door, text, color, picture, loud)
end

-- every label at once, without a jump
function ChuteHud.tally(ride: Tally)
	if live then
		for _, spec in TALLY do
			show(spec.door, ride, false)
		end
	end
end

-- One picture floats out of the door at `at`, up to its label, and the label counts it. `ride` is the tally with it.
function ChuteHud.fly(door: string, at: Vector3, ride: Tally, wait: number)
	local own = live
	if not own then
		return
	end
	local box = own.boxes[door]
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(at)
	local from = Vector2.new(seen.X, seen.Y) / own.scale
	local size = pick(60, 104)
	task.spawn(function()
		Motion.over(wait, function() end)
		if live ~= own then
			return
		end
		local picture = Icons.new(WorkerRoll.DoorInfo[door].icon, size, own.layer)
		picture.Name = "Flying"
		picture.AnchorPoint, picture.ZIndex = Vector2.new(0.5, 0.5), 8
		local grow = Ui.make("UIScale", { Scale = 0.2, Parent = picture })
		local to = Vector2.new(Workspace.CurrentCamera.ViewportSize.X / own.scale / 2 + box.middle, own.middle)
		-- out to the side it is on, then up in a curve
		local bend = Vector2.new(from.X + (if from.X < to.X then -1 else 1) * pick(50, 90), (from.Y + to.Y) / 2)
		Motion.over(FLIGHT, function(t)
			if picture.Parent then
				local f = t * t * (3 - 2 * t)
				local place = from:Lerp(bend, f):Lerp(bend:Lerp(to, f), f)
				picture.Position = UDim2.fromOffset(place.X, place.Y)
				grow.Scale = if t < 0.3 then 0.2 + t / 0.3 else 1.2 - (t - 0.3) * 0.8
			end
		end)
		picture:Destroy()
		if live == own and not own.settled then
			show(door, ride, true)
			Fx.play(if door == "up" then "reveal_step" else "card_count", 1 + ride.rarity * 0.08 + ride.stars * 0.04)
		end
	end)
end

-- the whole result, label after label: what a skipped ride ends on. Returns one step for each label.
function ChuteHud.final(worker: Workers.Record): { () -> () }
	local kind = Workers.kind(worker.kind) :: any
	local trait = Workers.trait(worker.trait)
	local ride = { rarity = kind.rarity, stars = worker.stars, sparks = 0, level = worker.level }
	local steps = {}
	if live then
		live.settled = true -- a picture still on its way must not bring back an older count
	end
	for i, spec in TALLY do
		table.insert(steps, function()
			if not live then
				return
			end
			if spec.door == "spark" then
				write("spark", if trait then string.upper(trait.name) else "NONE", if trait then WorkerCard.rgb(trait.color) else C.edge, "shiny", trait ~= nil)
			else
				show(spec.door, ride, true)
			end
			Fx.play("card_in", 1 + i * 0.12)
		end)
	end
	return steps
end

function ChuteHud.pip(floor: number, color: Color3?)
	local pip = live and live.pip[floor]
	if pip then
		pip.dot.BackgroundColor3 = color or C.well
		pip.rim.Color = C.text
		if color then
			Anim.punch(pip.dot, 1.5)
		end
	end
end

-- the fan's button with the time left to use it, 1 to 0; nil hides it
function ChuteHud.fan(left: number?)
	if live then
		live.fan.root.Visible = left ~= nil
		if left then
			live.time(left)
		end
	end
end

function ChuteHud.hint(fan: boolean)
	local last = UserInputService:GetLastInputType()
	local pad = last ~= nil and string.find(last.Name, "Gamepad") ~= nil
	local touch = UserInputService.TouchEnabled
	local skip = if pad then "A to skip" elseif touch then "Tap to skip" else "Click to skip"
	ClawHud.tip(if not fan then skip elseif pad then "X: fall again, once.  " .. skip elseif touch then "FAN: fall again, once.  " .. skip else "F: fall again, once.  " .. skip)
end

-- a word that jumps up from a place in the world
function ChuteHud.floater(text: string, color: Color3, at: Vector3)
	if not live then
		return
	end
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(at)
	local x, y = seen.X / live.scale, seen.Y / live.scale
	local label = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(500, 60), FontFace = Theme.Fonts.hit,
		TextSize = pick(28, 50), TextWrapped = false, TextColor3 = color, Text = text, ZIndex = 9, Parent = live.layer })
	Theme.outline(label, nil, 0.12)
	Anim.tween(label, 0.26, { Position = UDim2.fromOffset(x, y - pick(30, 54)) }, Enum.EasingStyle.Back)
	task.delay(0.7, function()
		label:Destroy()
	end)
end

function ChuteHud.hide()
	if live then
		live.layer.Visible = false
	end
end

return ChuteHud
